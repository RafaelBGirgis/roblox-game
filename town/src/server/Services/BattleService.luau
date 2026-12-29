--!strict
-- Battle Isle: who fights, in which round, and what every move does. Clients send a move and an aim; range, timing,
-- hits and points are decided here, with the arithmetic of Shared/Sim/BattleSim.
--
-- Everyone who fights is an Entry, player or stone giant. Only entries can be hit, so whoever stayed on the peaceful
-- island is safe from everything here. An entry's body is reached through its Actor.
--
-- The soldiers of the fighters are in BoardingService. It is told what happens here, and says when a gemstone is taken.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local BattleConfig = require(Shared.Config.BattleConfig)
local BattleSim = require(Shared.Sim.BattleSim)
local Body = require(Shared.Body)
local Grid = require(Shared.Grid)
local KingdomTypes = require(Shared.KingdomTypes)
local Models = require(Shared.Models)
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Util.Signal)
local TownConfig = require(Shared.Config.TownConfig)
local Types = require(Shared.Types)
local Validate = require(Shared.Util.Validate)

local RULES = BattleConfig.Rules
local UP = Vector3.yAxis
local MOVES: { [string]: boolean } = { Shove = true, Stomp = true, Volley = true, Dash = true, Brace = true }

export type Actor = {
	Host: () -> Model?, -- nil while there is no body
	Push: (velocity: Vector3) -> (),
	Teleport: (place: CFrame) -> (),
	SetSpeedShare: (share: number) -> (),
}

export type Entry = {
	View: Types.Fighter, -- what clients see
	State: KingdomTypes.KingdomState, -- the copy that fights
	Loadout: BattleSim.Loadout,
	Actor: Actor,
	Player: Player?,
	Power: number, -- multiplies the damage they do
	-- body, read once per step
	Host: Model?,
	Position: Vector3, -- middle of the upper torso
	Look: Vector3, -- level
	Scale: number,
	SettledAt: number,
	Speed: number, -- share that was last set
	-- times, workspace:GetServerTimeNow()
	SafeUntil: number,
	BackAt: number,
	BraceUntil: number,
	StompAt: number?,
	MendAt: number, -- when the repair crews are next counted
	LeaveAt: number?,
	-- this round
	HitBy: Entry?,
	HitAt: number,
	Dealt: number,
	WholeRound: boolean,
	-- players only
	Home: CFrame,
}

type Flying = {
	From: Entry,
	Shot: BattleSim.Shot,
	Start: Vector3,
	Velocity: Vector3,
	Gravity: number,
	FiredAt: number,
	Seconds: number,
	Last: Vector3,
}

local BattleService = {
	Priority = 60,
	-- For boarding: (a: Entry, b: Entry, close: boolean). Fires when two fighters who are both up come near enough for
	-- ropes, and once more when that ends. Only while a round runs. Connect in Init.
	Close = Signal.new(),
}

local services: { [string]: any } = {}
local entries: { Entry } = {}
local byTown: { [number]: Entry } = {}
local entering: { [Player]: boolean } = {}
local shots: { Flying } = {}
local events: { Types.BattleEvent } = {}

local phase: "Waiting" | "Round" | "Break" = "Waiting"
local endsAt = 0
local winner: number? = nil
local stateDue = true -- something changed that clients should see soon
local lastSent = 0
local close: { [string]: { A: Entry, B: Entry } } = {} -- pairs that are close now
local random = Random.new()

local function clock(): number
	return workspace:GetServerTimeNow()
end

local function report(event: Types.BattleEvent)
	table.insert(events, event)
end

-- One service's trouble must never keep a player from getting their town or their place back.
local function try(what: string, action: () -> ())
	local ok, problem = pcall(action)
	if not ok then
		warn(`[BattleService] {what}: {problem}`)
	end
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function unitOr(vector: Vector3, fallback: Vector3): Vector3
	return if vector.Magnitude > 1e-3 then vector.Unit else fallback
end

local function notify(player: Player, text: string, kind: "Info" | "Good" | "Bad")
	Remotes.FireClient("Notify", player, text, kind)
end

local function playerCount(): number
	local count = 0
	for _, entry in entries do
		count += if entry.Player then 1 else 0
	end
	return count
end

-- Bodies ------------------------------------------------------------------------------------------------------

local function isDead(host: Model): boolean
	local humanoid = host:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health <= 0
end

local function sense(entry: Entry)
	local host = entry.Actor.Host()
	local torso = if host then host:FindFirstChild("UpperTorso") else nil
	if host == nil or torso == nil or not torso:IsA("BasePart") or isDead(host) then
		entry.Host = nil
		return
	end
	entry.Host = host
	entry.Position = torso.Position
	entry.Look = unitOr(flat(torso.CFrame.LookVector), entry.Look)
	entry.Scale = Body.Scale(host)
end

local function place(entry: Entry, spot: CFrame, now: number)
	entry.SettledAt = now + RULES.SettleSeconds
	entry.Position = spot.Position
	entry.Actor.Teleport(spot)
end

-- The spawn that is furthest from everybody else.
local function quietSpawn(entry: Entry): CFrame
	local best: CFrame? = nil
	local most = -1
	for index = 1, RULES.MaxFighters do
		local spot: CFrame = services.WorldService:IsleSpawn(index)
		local nearest = math.huge
		for _, other in entries do
			if other ~= entry then
				nearest = math.min(nearest, flat(other.Position - spot.Position).Magnitude)
			end
		end
		if nearest > most then
			best, most = spot, nearest
		end
	end
	return best :: CFrame
end

local function applySpeed(entry: Entry, now: number)
	local share = 1
	if entry.View.Status == "Down" then
		share = 0
	elseif entry.View.Bracing then
		share = RULES.Brace.SpeedShare
	elseif entry.StompAt then
		share = RULES.WindUpShare
	elseif entry.View.SlowUntil > now then
		share = RULES.SlowShare
	end
	if share ~= entry.Speed then
		entry.Speed = share
		entry.Actor.SetSpeedShare(share * RULES.WalkShare)
	end
end

local function endBrace(entry: Entry, now: number)
	if entry.View.Bracing then
		entry.View.Bracing = false
		entry.View.ReadyAt.Brace = now + BattleSim.Cooldown(entry.Loadout, "Brace")
		report({ Kind = "BraceOff", From = entry.View.TownId })
		stateDue = true
	end
end

-- Whole again, and safe for a moment.
local function refit(entry: Entry, now: number)
	endBrace(entry, now)
	entry.Loadout = BattleSim.Restore(entry.State, entry.View)
	entry.View.Status = "Safe"
	entry.View.SlowUntil = 0
	entry.View.ReadyAt = { Shove = now, Stomp = now, Volley = now, Dash = now, Brace = now }
	entry.SafeUntil = now + RULES.SpawnSafeSeconds
	entry.StompAt = nil
	entry.HitBy = nil
	stateDue = true
end

-- Hits --------------------------------------------------------------------------------------------------------

local function goDown(entry: Entry, now: number)
	endBrace(entry, now)
	entry.View.Courage = 0
	entry.View.Status = "Down"
	entry.StompAt = nil
	local seconds = RULES.DownSeconds * entry.Loadout.Down
	entry.BackAt = now + seconds
	stateDue = true
	try("soldiers", function()
		services.BoardingService:Knockdown(entry.View.TownId, seconds)
	end)
end

local function score(entry: Entry, points: number)
	entry.View.Points += points
	stateDue = true
end

-- `source`: from the one who is hit towards where it came from. `push` is what a giant of the same size would feel.
local function strike(from: Entry, to: Entry, damage: number, source: Vector3, push: Vector3, slow: number, at: Vector3)
	if phase ~= "Round" or to.View.Status ~= "Fighting" or to.Host == nil then
		return
	end
	local now = clock()
	local right = to.Look:Cross(UP)
	local direction = Vector3.new(source:Dot(right), source.Y, -source:Dot(to.Look))
	local grid = BattleSim.HitGrid(to.State, direction)
	local bracing = to.View.Bracing
	local balance = BattleSim.Underdog(BattleSim.FinishedCount(from.State), BattleSim.FinishedCount(to.State))
	local hit = BattleSim.ApplyHit(to.State, to.View, damage * from.Power * balance, grid, bracing, direction)
	to.HitBy, to.HitAt = from, now
	from.Dealt += hit.Amount
	report({
		Kind = "Hit",
		From = from.View.TownId,
		To = to.View.TownId,
		Amount = hit.Amount,
		Grid = grid,
		BuildingId = hit.BuildingId,
		Position = at,
	})
	to.Loadout = BattleSim.Refresh(to.State, to.View)
	try("soldiers", function()
		services.BoardingService:Hit(to.View.TownId, grid, hit.Amount)
	end)
	if hit.Broken then
		score(from, RULES.Points.Broken)
		report({ Kind = "BuildingBroken", To = to.View.TownId, BuildingId = hit.BuildingId })
	end
	if push.Magnitude > 0.1 then
		to.Actor.Push(push * BattleSim.PushFactor(from.Scale, to.Scale, bracing) / to.Loadout.Steady)
	end
	if slow > 0 and not bracing then
		to.View.SlowUntil = math.max(to.View.SlowUntil, now + slow)
	end
	if hit.Down then
		score(from, RULES.Points.Knockout)
		report({ Kind = "Down", From = from.View.TownId, To = to.View.TownId })
		goDown(to, now)
	end
end

-- Whoever hit this fighter last, if it was not long ago and they are still here.
local function culprit(entry: Entry, now: number): Entry?
	local by = entry.HitBy
	if by and now - entry.HitAt <= RULES.CreditSeconds and byTown[by.View.TownId] == by then
		return by
	end
	return nil
end

-- Over the edge, or without a body.
local function fall(entry: Entry, now: number)
	local by = culprit(entry, now)
	if by then
		score(by, RULES.Points.Fall)
	end
	report({ Kind = "Fell", From = if by then by.View.TownId else nil, To = entry.View.TownId })
	goDown(entry, now)
end

-- Moves -------------------------------------------------------------------------------------------------------

local function canBeHit(from: Entry, to: Entry): boolean
	return from ~= to and to.Host ~= nil and to.View.Status == "Fighting"
end

-- Whether this move against that player would be a big blow now, see BattleSim.BigBlow. `mostShots`: of a volley.
local function isBig(from: Entry, to: Entry, move: Types.BattleMove, mostShots: number?): boolean
	if phase ~= "Round" or to.Player == nil or not canBeHit(from, to) then
		return false
	end
	local distance = flat(to.Position - from.Position).Magnitude
	local damage, push = 0, 0
	if move == "Shove" then
		damage, push = BattleSim.ShoveDamage(from.Loadout), RULES.Shove.Push * from.Loadout.Shove
	elseif move == "Stomp" then
		local reach = BattleSim.Reach(RULES.Stomp.Range, from.Scale, to.Scale)
		if distance > reach then
			return false
		end
		damage, push = BattleSim.StompDamage(from.Loadout, distance / reach), RULES.Stomp.Push
	elseif move == "Volley" then
		for index, shot in from.Loadout.Shots do
			if mostShots and index > mostShots then
				break
			end
			damage += shot.Damage
			push = math.max(push, shot.Push)
		end
	else
		return false
	end
	local balance = BattleSim.Underdog(BattleSim.FinishedCount(from.State), BattleSim.FinishedCount(to.State))
	damage *= from.Power * balance
	push *= BattleSim.PushFactor(from.Scale, to.Scale, false) / to.Loadout.Steady
	return BattleSim.BigBlow(damage, push, to.View.Courage)
end

-- Tells a player that a big blow is coming. `seconds` until it lands.
local function warnOf(from: Entry, to: Entry, move: Types.BattleMove, seconds: number, mostShots: number?)
	if isBig(from, to, move, mostShots) then
		report({ Kind = "Warn", From = from.View.TownId, To = to.View.TownId, Reason = move, Seconds = seconds })
	end
end

-- Share of the damage of a rock or a shove for this fighter, see BattleSim.RockShare.
local function rockShare(from: Entry, to: Entry): number
	local rivals = services.RivalService
	local goesFor = from.Player == nil
		and to.Player ~= nil
		and rivals ~= nil
		and rivals:GoesFor(from.View.TownId, to.View.TownId) == true
	return BattleSim.RockShare(from.Player == nil, to.Player ~= nil, goesFor)
end

local function shove(entry: Entry, aim: Vector3)
	local rule = RULES.Shove
	report({ Kind = "Shove", From = entry.View.TownId })
	local others: { Entry } = {}
	local reached: { { Distance: number, Share: number } } = {}
	for _, other in entries do
		if not canBeHit(entry, other) then
			continue
		end
		local way = other.Position - entry.Position
		local distance = flat(way).Magnitude
		if
			distance <= BattleSim.Reach(rule.Range, entry.Scale, other.Scale)
			and math.abs(way.Y) <= rule.Range * math.max(entry.Scale, other.Scale)
			and unitOr(flat(way), aim):Dot(aim) >= math.cos(math.rad(rule.Angle))
		then
			table.insert(others, other)
			table.insert(reached, { Distance = distance, Share = rockShare(entry, other) })
		end
	end
	local index = BattleSim.ShoveHits(reached)
	if index then
		local best, share = others[index], reached[index].Share
		local way = unitOr(flat(best.Position - entry.Position), aim)
		local push = (way * rule.Push * entry.Loadout.Shove + UP * rule.Lift) * share
		local damage = BattleSim.ShoveDamage(entry.Loadout) * share
		strike(entry, best, damage, -way, push, 0, best.Position - way * RULES.Torso.Radius * best.Scale)
	end
end

local function stomp(entry: Entry)
	local rule = RULES.Stomp
	try("soldiers", function()
		services.BoardingService:Stomp(entry.View.TownId)
	end)
	local ground = entry.Position.Y - RULES.Torso.Feet * entry.Scale
	for _, other in table.clone(entries) do
		if not canBeHit(entry, other) then
			continue
		end
		local way = flat(other.Position - entry.Position)
		local reach = BattleSim.Reach(rule.Range, entry.Scale, other.Scale)
		local feet = other.Position.Y - RULES.Torso.Feet * other.Scale
		if way.Magnitude <= reach and feet <= ground + rule.JumpOver then
			local out = unitOr(way, entry.Look)
			strike(
				entry,
				other,
				BattleSim.StompDamage(entry.Loadout, way.Magnitude / reach),
				(-out - UP).Unit, -- it comes through the ground
				out * rule.Push + UP * rule.Lift,
				0,
				Vector3.new(other.Position.X, feet, other.Position.Z)
			)
		end
	end
end

-- The place a volley meets: along the aim, as far as the fighter nearest to the aim.
local function volleyGoal(entry: Entry, aim: Vector3, pitch: number): Vector3
	local rule = RULES.Volley
	local best: Entry? = nil
	local closest = math.cos(math.rad(rule.AssistAngle))
	for _, other in entries do
		local way = flat(other.Position - entry.Position)
		if canBeHit(entry, other) and way.Magnitude <= rule.Range then
			local dot = unitOr(way, aim):Dot(aim)
			if dot >= closest then
				best, closest = other, dot
			end
		end
	end
	if best then
		local distance = flat(best.Position - entry.Position).Magnitude
		local spot = entry.Position + aim * distance
		return Vector3.new(spot.X, best.Position.Y, spot.Z)
	end
	local distance = rule.Range * 0.6
	return entry.Position + aim * distance + UP * math.clamp(pitch, -0.3, 0.6) * distance
end

-- `most`: no more shots than this, the strongest first.
local function volley(entry: Entry, aim: Vector3, pitch: number, now: number, most: number?)
	local rule = RULES.Volley
	local host = entry.Host
	if host == nil then
		return
	end
	local goal = volleyGoal(entry, aim, pitch)
	local spread = rule.Spread * flat(goal - entry.Position).Magnitude
	for index, shot in entry.Loadout.Shots do
		if most and index > most then
			break
		end
		local building = shot.Building
		local ground = if building
			then Grid.Mouth(host, building.Grid) or Grid.Look(
				host,
				building.Grid,
				building.Plot,
				building.Turn,
				building.Kind
			)
			else nil
		local start = if ground
			then ground.Position + UP * 0.35 * entry.Scale
			else entry.Position + aim * RULES.Torso.Radius * entry.Scale
		local way = goal + random:NextUnitVector() * spread * random:NextNumber() - start
		local path = BattleSim.Path(flat(way).Magnitude, way.Y, shot.Speed, shot.Arc)
		-- t seconds after the event a shot is at Start + Velocity * t - (0, Gravity, 0) * t² / 2, on the client too
		local velocity = unitOr(flat(way), aim) * shot.Speed + UP * path.Rise
		local drop = math.max(0, start.Y - RULES.Isle.Center.Y)
		local seconds = BattleSim.FlightSeconds(path.Rise, path.Gravity, drop, rule.Range * 1.1 / shot.Speed)
		table.insert(shots, {
			From = entry,
			Shot = shot,
			Start = start,
			Velocity = velocity,
			Gravity = path.Gravity,
			FiredAt = now,
			Seconds = seconds,
			Last = start,
		})
		report({
			Kind = "Shot",
			From = entry.View.TownId,
			BuildingId = if building then building.Id else nil,
			Look = shot.Look,
			Start = start,
			Velocity = velocity,
			Gravity = path.Gravity,
			Seconds = seconds,
		})
	end
end

-- Carries out a move if it is allowed now. `aim` must be a unit vector.
local function act(entry: Entry, move: Types.BattleMove, aim: Vector3, holding: boolean, mostShots: number?): boolean
	local now = clock()
	local view = entry.View
	if move == "Brace" and not holding then
		endBrace(entry, now)
		return true
	end
	if
		phase ~= "Round"
		or view.Status == "Down"
		or entry.Host == nil
		or entry.StompAt
		or now < (view.ReadyAt[move] or 0) - RULES.EarlySeconds
	then
		return false
	end
	if move == "Brace" then
		if not view.Bracing then
			view.Bracing = true
			entry.BraceUntil = now + RULES.Brace.MaxSeconds
			report({ Kind = "BraceOn", From = view.TownId })
			stateDue = true
		end
		return true
	end

	endBrace(entry, now)
	view.ReadyAt[move] = now + BattleSim.Cooldown(entry.Loadout, move)
	stateDue = true
	local level = unitOr(flat(aim), entry.Look)
	if move == "Dash" then
		report({ Kind = "Dash", From = view.TownId })
		entry.Actor.Push(level * RULES.Dash.Speed * entry.Loadout.Dash)
		return true
	end
	-- Whoever attacks gives up being safe
	view.Status = "Fighting"
	if move == "Shove" then
		shove(entry, level)
	elseif move == "Stomp" then
		entry.StompAt = now + RULES.Stomp.WindUp
		report({ Kind = "Stomp", From = view.TownId })
		for _, other in entries do
			-- Stone giants have told the players they are after already, see RivalService
			if other.Player and entry.Player and canBeHit(entry, other) then
				warnOf(entry, other, "Stomp", RULES.Stomp.WindUp)
			end
		end
	else
		volley(entry, level, aim.Y, now, mostShots)
	end
	return true
end

-- Shots -------------------------------------------------------------------------------------------------------

local function gapTo(entry: Entry, from: Vector3, to: Vector3): (number, number)
	local body = RULES.Torso
	local at = entry.Position
	local low, high = at.Y - body.Feet * entry.Scale, at.Y + body.Crown * entry.Scale
	return BattleSim.Closest(from, to, at.X, at.Z, low, high)
end

local function burst(flying: Flying, at: Vector3, direct: Entry?)
	local shot = flying.Shot
	local whole = if direct then rockShare(flying.From, direct) else 0
	if direct and whole > 0 then
		local travel = flying.Velocity.Unit
		local level = unitOr(flat(flying.Velocity), Vector3.xAxis)
		-- Where on the body it struck: low shots come from the side they flew from, high ones from above
		local height = (at.Y - direct.Position.Y) / (RULES.Torso.Radius * direct.Scale)
		local source = (-level + UP * math.max(height, -travel.Y)).Unit
		strike(flying.From, direct, shot.Damage * whole, source, level * shot.Push * whole, shot.Slow * whole, at)
	end
	if shot.Splash <= 0 then
		return
	end
	for _, other in table.clone(entries) do
		if other == direct or not canBeHit(flying.From, other) then
			continue
		end
		local gap = math.max(0, (gapTo(other, at, at)) - RULES.Torso.Radius * other.Scale)
		local part = rockShare(flying.From, other)
		if gap < shot.Splash and part > 0 then
			local out = unitOr(flat(other.Position - at), other.Look)
			local share = RULES.Volley.SplashShare * (1 - gap / shot.Splash * 0.5) * part
			strike(flying.From, other, shot.Damage * share, -out, out * shot.Push * share, shot.Slow * share, at)
		end
	end
end

local function stepShots(now: number)
	for index = #shots, 1, -1 do
		local flying = shots[index]
		local time = math.min(now - flying.FiredAt, flying.Seconds)
		local to = flying.Start + flying.Velocity * time - UP * (flying.Gravity * time * time / 2)
		local struck: Entry? = nil
		local soonest = math.huge
		for _, other in entries do
			if canBeHit(flying.From, other) then
				local gap, at = gapTo(other, flying.Last, to)
				if gap <= RULES.Torso.Radius * other.Scale and at < soonest then
					struck, soonest = other, at
				end
			end
		end
		if struck then
			table.remove(shots, index)
			burst(flying, flying.Last:Lerp(to, soonest), struck)
		elseif time >= flying.Seconds then
			table.remove(shots, index)
			burst(flying, to, nil)
		else
			flying.Last = to
		end
	end
end

-- Coming and going --------------------------------------------------------------------------------------------

local function newEntry(
	state: KingdomTypes.KingdomState,
	actor: Actor,
	player: Player?,
	power: number,
	home: CFrame
): Entry
	local view: Types.Fighter = {
		TownId = state.TownId,
		Name = state.Name,
		Courage = 0,
		MaxCourage = 0,
		Points = 0,
		Status = "Safe",
		Bracing = false,
		SlowUntil = 0,
		ReadyAt = {} :: any,
	}
	return {
		View = view,
		State = state,
		Loadout = BattleSim.Restore(state, view),
		Actor = actor,
		Player = player,
		Power = power,
		Host = nil,
		Position = home.Position,
		Look = Vector3.new(0, 0, -1),
		Scale = 1,
		SettledAt = 0,
		Speed = -1,
		SafeUntil = 0,
		BackAt = 0,
		BraceUntil = 0,
		StompAt = nil,
		MendAt = 0,
		LeaveAt = nil,
		HitBy = nil,
		HitAt = 0,
		Dealt = 0,
		WholeRound = false,
		Home = home,
	}
end

local function join(entry: Entry)
	local now = clock()
	table.insert(entries, entry)
	byTown[entry.View.TownId] = entry
	refit(entry, now)
	place(entry, quietSpawn(entry), now)
	sense(entry)
	try("soldiers", function()
		services.BoardingService:Join(entry)
	end)
end

local function remove(entry: Entry)
	local index = table.find(entries, entry)
	if index then
		table.remove(entries, index)
	end
	byTown[entry.View.TownId] = nil
	stateDue = true
	try("soldiers", function()
		services.BoardingService:Leave(entry.View.TownId)
	end)
end

-- Gives a player everything back: town, speed, and the place they came from.
local function release(entry: Entry)
	local player = entry.Player
	if player == nil or byTown[entry.View.TownId] ~= entry then
		return
	end
	remove(entry)
	if player.Parent == Players then
		try("speed", function()
			entry.Actor.SetSpeedShare(1)
		end)
		try("size", function()
			services.BodyService:HoldScale(player, nil, true)
		end)
		try("way home", function()
			-- Without a body there is nothing to move: the next one wakes up on the meadow anyway
			if services.BodyService:GetHost(player) then
				entry.Actor.Teleport(entry.Home)
			end
		end)
		try("body", function()
			services.BodyService:SetFighting(player, false)
		end)
	end
	try("town", function()
		services.TownService:EndBattle(player)
	end)
end

local function playerActor(player: Player): Actor
	local bodies = services.BodyService
	return {
		Host = function()
			return (bodies:GetHost(player))
		end,
		Push = function(velocity: Vector3)
			bodies:Push(player, velocity)
		end,
		Teleport = function(spot: CFrame)
			bodies:Teleport(player, spot)
		end,
		SetSpeedShare = function(share: number)
			bodies:SetSpeedShare(player, share)
		end,
	}
end

local function enter(player: Player)
	if playerCount() >= RULES.MaxFighters then
		notify(player, "Battle Isle is full right now. Try again soon.", "Bad")
		return
	end
	if services.DeepService and services.DeepService:IsDeep(player) then
		notify(player, "Come up from the Deep first.", "Bad")
		return
	end
	if services.ModeService and services.ModeService:IsIn(player) then
		notify(player, "Leave the war first.", "Bad")
		return
	end
	local town: KingdomTypes.KingdomState? = services.TownService:GetState(player.UserId)
	local host: Model? = services.BodyService:GetHost(player)
	if town == nil or host == nil or isDead(host) then
		notify(player, "Your giant is not ready yet.", "Bad")
		return
	end
	local unlocks: any = services.UnlockService
	local shut: string? = if unlocks then unlocks:Refusal(player, "Battle") else nil
	if shut then
		notify(player, shut, "Info")
		return
	end
	local ready, reason = BattleSim.CanEnter(town)
	if not ready then
		notify(player, reason or "Your town is not ready yet.", "Bad")
		return
	end
	-- The whole isle has its shapes before anybody stands there, or its rocks would block the way unseen. This may yield.
	local isle = { RULES.Isle.Center }
	for index = 1, RULES.MaxFighters do
		table.insert(isle, services.WorldService:IsleSpawn(index).Position)
	end
	Models.Dress(isle)
	if playerCount() >= RULES.MaxFighters or services.BodyService:GetHost(player) ~= host or isDead(host) then
		notify(player, "Your giant is not ready yet.", "Bad")
		return
	end
	services.BodyService:SetSitting(player, false)
	local home = host:GetPivot()
	local copy: KingdomTypes.KingdomState? = services.TownService:BeginBattle(player)
	if copy == nil then
		notify(player, "Your town is not ready yet.", "Bad")
		return
	end
	if player.Parent ~= Players then
		services.TownService:EndBattle(player)
		return
	end
	local entry = newEntry(copy, playerActor(player), player, 1, home)
	local ok, problem = pcall(function()
		services.BodyService:SetFighting(player, true)
		services.BodyService:HoldScale(player, BattleSim.BodySize(TownConfig.Kingdom.Tiers[town.Tier].Scale), true)
		join(entry)
	end)
	if not ok then
		warn(`[BattleService] {player.Name} could not enter: {problem}`)
		byTown[entry.View.TownId] = entry
		release(entry)
	end
end

local function onEnter(player: Player, wants: unknown)
	if not Validate.Boolean(wants) or entering[player] then
		return
	end
	local entry = byTown[player.UserId]
	if wants then
		if entry then
			entry.LeaveAt = nil
			return
		end
		entering[player] = true
		try(`{player.Name} entering`, function()
			enter(player)
		end)
		entering[player] = nil
	elseif entry and entry.LeaveAt == nil then
		entry.LeaveAt = clock() + RULES.LeaveSeconds
		notify(player, `Going home in {RULES.LeaveSeconds} seconds...`, "Info")
	end
end

local function onMove(player: Player, move: unknown, aim: unknown, holding: unknown)
	local entry = byTown[player.UserId]
	if entry == nil or not Validate.Key(move, MOVES) or typeof(aim) ~= "Vector3" then
		return
	end
	local direction = aim :: Vector3
	local length = direction.Magnitude
	-- Written so that NaN fails too
	if not (length > 0.95 and length < 1.05) or (move == "Brace" and not Validate.Boolean(holding)) then
		return
	end
	act(entry, move :: Types.BattleMove, direction.Unit, holding == true)
end

-- Rounds ------------------------------------------------------------------------------------------------------

local function startRound(now: number)
	phase = "Round"
	endsAt = now + RULES.RoundSeconds
	winner = nil
	table.clear(shots)
	for index, entry in entries do
		entry.View.Points = 0
		entry.Dealt = 0
		entry.WholeRound = true
		refit(entry, now)
		place(entry, services.WorldService:IsleSpawn((index - 1) % RULES.MaxFighters + 1), now)
	end
	try("soldiers", function()
		services.BoardingService:Restart()
	end)
	report({ Kind = "RoundStart" })
end

-- Spoils go to those who took part from the first second and hit somebody; standing around earns nothing.
local function giveSpoils()
	for _, entry in entries do
		local player = entry.Player
		local won = entry.View.TownId == winner
		if player == nil or not entry.WholeRound or (entry.Dealt <= 0 and not won) then
			continue
		end
		local wood, ore = RULES.SpoilsWood, 0
		if won then
			wood += RULES.SpoilsWinner.Wood
			ore += RULES.SpoilsWinner.Ore
		end
		-- At once, so that no way of leaving can lose them
		local fitted: { [string]: number } = {}
		try("spoils", function()
			fitted = services.TownService:GiveSpoils(player, { Wood = wood, Ore = ore }) or {}
		end)
		notify(player, BattleSim.SpoilsText({ Wood = wood, Ore = ore }, fitted), "Good")
	end
end

local function setClose(key: string, pair: { A: Entry, B: Entry }, isClose: boolean)
	if (close[key] ~= nil) == isClose then
		return -- a listener ended the round meanwhile
	end
	close[key] = if isClose then pair else nil
	BattleService.Close:Fire(pair.A, pair.B, isClose)
end

local function endAllClose()
	for key, pair in table.clone(close) do
		setClose(key, pair, false)
	end
end

local function canClose(entry: Entry): boolean
	return phase == "Round"
		and byTown[entry.View.TownId] == entry
		and entry.Host ~= nil
		and entry.View.Status == "Fighting"
end

local function stepClose()
	for key, pair in table.clone(close) do
		local a, b = pair.A, pair.B
		local range = BattleSim.Reach(RULES.Shove.Range, a.Scale, b.Scale) * RULES.CloseEndRange
		if not canClose(a) or not canClose(b) or (a.Position - b.Position).Magnitude > range then
			setClose(key, pair, false)
		end
	end
	for index, a in entries do
		for other = index + 1, #entries do
			local b = entries[other]
			local first, second = a.View.TownId, b.View.TownId
			local key = `{math.min(first, second)} {math.max(first, second)}`
			if
				close[key] == nil
				and canClose(a)
				and canClose(b)
				and (a.Position - b.Position).Magnitude
					<= BattleSim.Reach(RULES.Shove.Range, a.Scale, b.Scale) * RULES.CloseRange
			then
				setClose(key, { A = a, B = b }, true)
			end
		end
	end
end

-- `champion` wins whatever the points say, see BattleService:Win.
local function endRound(now: number, champion: Entry?, reason: string?)
	local results = {}
	for _, entry in entries do
		table.insert(results, { TownId = entry.View.TownId, Points = entry.View.Points, Dealt = entry.Dealt })
	end
	winner = if champion then champion.View.TownId else BattleSim.Winner(results)
	phase = "Break"
	endsAt = now + RULES.BreakSeconds
	table.clear(shots)
	try("soldiers", function()
		services.BoardingService:Finish()
	end)
	endAllClose()
	for _, entry in entries do
		entry.StompAt = nil
		endBrace(entry, now)
	end
	giveSpoils()
	report({ Kind = "RoundEnd", To = winner, Reason = reason })
	stateDue = true
end

local function stepPhase(now: number)
	if phase ~= "Waiting" and #entries < 2 then
		phase = "Waiting"
		endsAt = now
		winner = nil
		table.clear(shots)
		try("soldiers", function()
			services.BoardingService:Finish()
		end)
		stateDue = true
	elseif phase == "Round" and now >= endsAt then
		endRound(now)
	elseif (phase == "Waiting" and #entries >= 2) or (phase == "Break" and now >= endsAt) then
		startRound(now)
	end
end

local function stepEntry(entry: Entry, now: number, dt: number)
	local view = entry.View
	local player = entry.Player
	if player and entry.LeaveAt and now >= entry.LeaveAt then
		release(entry)
		return
	end

	local before = entry.Host
	sense(entry)
	local host = entry.Host
	if host == nil then
		-- Reset or lost their body: that is a fall, not a way out
		if before and view.Status ~= "Down" then
			if phase == "Round" then
				fall(entry, now)
			else
				goDown(entry, now)
			end
		end
		return
	end
	if before ~= host and player then
		-- A new body wakes up on the meadow, at full speed
		services.BodyService:SetFighting(player, true)
		entry.Speed = -1
		place(entry, quietSpawn(entry), now)
	elseif now >= entry.SettledAt then
		local away = flat(entry.Position - RULES.Isle.Center).Magnitude
		if entry.Position.Y < RULES.Isle.FallBelow then
			if phase == "Round" and view.Status ~= "Down" then
				fall(entry, now)
			end
			place(entry, quietSpawn(entry), now)
		elseif away > RULES.Isle.Radius + RULES.StrayDistance then
			place(entry, quietSpawn(entry), now)
		end
	end

	if view.Status == "Down" and now >= entry.BackAt then
		refit(entry, now)
		place(entry, quietSpawn(entry), now)
		report({ Kind = "Back", To = view.TownId })
	elseif view.Status == "Safe" and now >= entry.SafeUntil then
		view.Status = "Fighting"
		stateDue = true
	end
	if view.Bracing and now >= entry.BraceUntil then
		endBrace(entry, now)
	end
	if entry.StompAt and now >= entry.StompAt then
		entry.StompAt = nil
		stomp(entry)
	end
	if phase == "Round" and entry.Loadout.Mend > 0 and view.Status ~= "Down" then
		BattleSim.Mend(entry.State, entry.Loadout.Mend * dt)
		-- Counting a whole kingdom takes a while, so not in every step
		if now >= entry.MendAt then
			entry.MendAt = now + RULES.MendCountSeconds
			entry.Loadout = BattleSim.Refresh(entry.State, view)
		end
	end
	applySpeed(entry, now)
end

local function send(now: number)
	if #events > 0 then
		Remotes.FireAllClients("BattleEvents", events)
		events = {}
	end
	local gap = if stateDue
		then RULES.StateLeastSeconds
		elseif #entries > 0 then RULES.StateSeconds
		else RULES.IdleStateSeconds
	if now - lastSent < gap then
		return
	end
	stateDue = false
	lastSent = now
	local views: { Types.Fighter } = {}
	for _, entry in entries do
		table.insert(views, entry.View)
	end
	local state: Types.BattleState = { Phase = phase, EndsAt = endsAt, Fighters = views, Winner = winner }
	Remotes.FireAllClients("BattleState", state)
end

local function step(dt: number)
	local now = clock()
	for _, entry in table.clone(entries) do
		-- One fighter's trouble must not stop the others
		if byTown[entry.View.TownId] == entry then
			try(entry.View.Name, function()
				stepEntry(entry, now, dt)
			end)
		end
	end
	try("shots", function()
		stepShots(now)
	end)
	try("rivals", function()
		services.RivalService:Step(entries, phase, now, dt)
	end)
	try("close fighters", stepClose)
	if phase == "Round" then
		try("soldiers", function()
			local taker = services.BoardingService:Step(dt)
			if taker then
				BattleService:Win(taker, "Gemstone")
			end
		end)
	end
	try("round", function()
		stepPhase(now)
	end)
	send(now)
end

-- Public ------------------------------------------------------------------------------------------------------

function BattleService:IsFighting(townId: number): boolean
	return byTown[townId] ~= nil
end

-- For RivalService: a stone giant joins, acts and leaves like anybody else.
function BattleService:Join(state: KingdomTypes.KingdomState, actor: Actor, power: number): Entry
	local entry = newEntry(state, actor, nil, power, CFrame.new(RULES.Isle.Center))
	join(entry)
	return entry
end

function BattleService:Leave(townId: number)
	local entry = byTown[townId]
	if entry and entry.Player == nil then
		remove(entry)
	end
end

-- `mostShots`: of a volley, for stone giants who go easy on somebody.
function BattleService:Act(
	townId: number,
	move: Types.BattleMove,
	aim: Vector3,
	holding: boolean,
	mostShots: number?
): boolean
	local entry = byTown[townId]
	return entry ~= nil and act(entry, move, unitOr(aim, entry.Look), holding, mostShots)
end

-- The one who fights for a town, if anybody does. Entry.State is the kingdom that fights: change it, and call
-- BattleService:Changed afterwards.
function BattleService:Fighter(townId: number): Entry?
	return byTown[townId]
end

-- Everyone who is close to this fighter now.
function BattleService:CloseTo(townId: number): { Entry }
	local found: { Entry } = {}
	for _, pair in close do
		if pair.A.View.TownId == townId then
			table.insert(found, pair.B)
		elseif pair.B.View.TownId == townId then
			table.insert(found, pair.A)
		end
	end
	return found
end

-- Counts a fighter's buildings and people again.
function BattleService:Changed(townId: number)
	local entry = byTown[townId]
	if entry then
		entry.Loadout = BattleSim.Refresh(entry.State, entry.View)
		stateDue = true
	end
end

-- For RivalService: whether `move` of this stone giant against that fighter would be a big blow for a player now.
function BattleService:IsBig(townId: number, target: number, move: Types.BattleMove, mostShots: number?): boolean
	local from, to = byTown[townId], byTown[target]
	return from ~= nil and to ~= nil and isBig(from, to, move, mostShots)
end

-- For RivalService: this stone giant will make `move` against that fighter in `seconds`. Players get a warning when
-- it is a big blow.
function BattleService:Warn(townId: number, target: number, move: Types.BattleMove, seconds: number, mostShots: number?)
	local from, to = byTown[townId], byTown[target]
	if from and to then
		warnOf(from, to, move, seconds, mostShots)
	end
end

-- Ends the round at once with this town as its winner, spoils and all. `reason` goes to clients with "RoundEnd", for
-- example "Gemstone". False when no round runs or the town does not fight.
function BattleService:Win(townId: number, reason: string): boolean
	local entry = byTown[townId]
	if entry == nil or phase ~= "Round" then
		return false
	end
	endRound(clock(), entry, reason)
	return true
end

function BattleService:Init(loaded: { [string]: any })
	services = loaded
end

function BattleService:Start()
	Remotes.OnServerEvent("BattleEnter", onEnter)
	Remotes.OnServerEvent("BattleMove", onMove)
	Players.PlayerRemoving:Connect(function(player: Player)
		local entry = byTown[player.UserId]
		if entry then
			release(entry)
		end
	end)
	game:BindToClose(function()
		for _, entry in table.clone(entries) do
			release(entry)
		end
	end)

	local waited = 0
	RunService.Heartbeat:Connect(function(dt: number)
		waited += dt
		if waited >= 1 / RULES.StepRate then
			step(math.min(waited, 0.25))
			waited = 0
		end
	end)
end

return BattleService
