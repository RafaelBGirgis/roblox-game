--!strict
-- Stone giants with towns of their own. They keep Battle Isle lively while there are few players, and step out when
-- more come. They use the same moves as players, through BattleService:Act, and give warning first: glowing eyes and
-- raised arms before a shove or volley. How good they are follows the size of the players' towns.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BattleConfig = require(Shared.Config.BattleConfig)
local BattleSim = require(Shared.Sim.BattleSim)
local BoardingConfig = require(Shared.Config.BoardingConfig)
local BodyConfig = require(Shared.Config.BodyConfig)
local GolemConfig = require(Shared.Config.GolemConfig)
local KingdomMaker = require(Shared.Sim.KingdomMaker)
local KingdomTypes = require(Shared.KingdomTypes)
local TownConfig = require(Shared.Config.TownConfig)
local Types = require(Shared.Types)
local WorldConfig = require(Shared.Config.WorldConfig)

local RivalBody = require(script.Parent.Parent.World.RivalBody)

local RULES = BattleConfig.Rules
local TUNE = RULES.Rivals
local UP = Vector3.yAxis
local GIANTS = "Giants" -- see BodyService

local EYES = {
	Warning = Color3.fromRGB(255, 86, 40),
	Out = Color3.fromRGB(90, 92, 96),
}

type Entry = any -- BattleService.Entry; requiring the service here would tie the two in a knot

type Rival = {
	TownId: number,
	State: KingdomTypes.KingdomState,
	Body: RivalBody.RivalBody,
	Entry: Entry,
	Scale: number,
	Level: number, -- 0 gentle .. 1 fierce
	Likes: "Near" | "Far",
	-- body
	Walk: Vector3,
	Knock: Vector3,
	Rise: number,
	InAir: boolean,
	SpeedShare: number,
	Yaw: number,
	Pose: string,
	Stride: number,
	-- mind
	Wish: Vector3, -- where to walk; length 0..1
	Target: Entry?,
	RetargetAt: number,
	ThinkAt: number,
	MoveAt: number, -- no new move before this
	Pending: { Move: Types.BattleMove, At: number, Shots: number? }?,
	Kind: string, -- of stone, a key of GolemConfig.Kinds
	BraceUntil: number,
	SeenStomp: number, -- the wind-up already thought about
	Side: number,
}

local RivalService = { Priority = 55 }

local services: { [string]: any } = {}
local rivals: { Rival } = {}
local claims: { [number]: BattleSim.Claim } = {} -- by the TownId of a player, see BattleSim.MayGoFor
local volleyAt: { [number]: number } = {} -- when stone giants last threw at a player
local lastEntries: { Entry } = {} -- of the last step
local lastNow = 0
local random = Random.new()
local checkAt = 0
local breakSince: number? = nil
local renewed = false

local groundParams = RaycastParams.new()
groundParams.IgnoreWater = true
groundParams.RespectCanCollide = true
groundParams.CollisionGroup = GIANTS -- so that no giant is ground

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

local function unitOr(vector: Vector3, fallback: Vector3): Vector3
	return if vector.Magnitude > 1e-3 then vector.Unit else fallback
end

local function byLevel(pair: { number }, level: number): number
	return pair[1] + (pair[2] - pair[1]) * level
end

local function ahead(rival: Rival): Vector3
	return Vector3.new(-math.sin(rival.Yaw), 0, -math.cos(rival.Yaw))
end

local function yawOf(direction: Vector3): number
	return math.atan2(-direction.X, -direction.Z)
end

-- Body --------------------------------------------------------------------------------------------------------

local function push(rival: Rival, velocity: Vector3)
	local knock = rival.Knock + flat(velocity)
	rival.Knock = if knock.Magnitude > TUNE.KnockLimit then knock.Unit * TUNE.KnockLimit else knock
	if velocity.Y > 1 then
		rival.Rise = math.max(rival.Rise, velocity.Y)
		rival.InAir = true
	end
end

local function teleport(rival: Rival, spot: CFrame)
	local stand = RivalBody.RootHeight * rival.Scale
	local above = spot.Position + UP * stand * 2
	local hit = workspace:Raycast(above, -UP * stand * 8, groundParams)
	local ground = if hit then hit.Position.Y else spot.Position.Y
	rival.Yaw = yawOf(spot.LookVector)
	rival.Walk, rival.Knock, rival.Rise, rival.InAir = Vector3.zero, Vector3.zero, 0, false
	rival.Pending = nil
	local place = CFrame.new(spot.Position.X, ground + stand, spot.Position.Z) * CFrame.Angles(0, rival.Yaw, 0)
	rival.Body.Turn.CFrame = place.Rotation
	rival.Body.Root.AssemblyLinearVelocity = Vector3.zero
	rival.Body.Root.AssemblyAngularVelocity = Vector3.zero
	rival.Body.Model:PivotTo(place)
end

-- Left arm, right arm, left leg, right leg. Arms stay under 1.45, or they would reach into the shoulder towns.
local POSES: { [string]: { number } } = {
	Stand = { 0, 0, 0, 0 },
	StrideA = { 0.55, -0.55, -0.5, 0.5 },
	StrideB = { -0.55, 0.55, 0.5, -0.5 },
	Shove = { 1.4, 1.4, 0.2, -0.2 },
	Volley = { 1.42, -0.5, 0, 0 },
	Stomp = { -0.9, -0.9, 0, 1.1 },
	Brace = { 1.2, 1.2, 0.25, -0.25 },
	Down = { 0.7, 0.7, 1.4, 1.4 },
}

local function pose(rival: Rival, name: string)
	if rival.Pose == name then
		return
	end
	rival.Pose = name
	local limbs, angles = rival.Body.Limbs, POSES[name]
	limbs.LeftArm.DesiredAngle = angles[1]
	limbs.RightArm.DesiredAngle = angles[2]
	limbs.LeftLeg.DesiredAngle = angles[3]
	limbs.RightLeg.DesiredAngle = angles[4]
end

local function showMood(rival: Rival, dt: number)
	local entry = rival.Entry
	local eyes = rival.Body.EyeColor
	if entry.View.Status == "Down" then
		eyes = EYES.Out
		pose(rival, "Down")
	elseif entry.StompAt then
		eyes = EYES.Warning
		pose(rival, "Stomp")
	elseif rival.Pending then
		eyes = EYES.Warning
		pose(rival, rival.Pending.Move)
	elseif entry.View.Bracing then
		pose(rival, "Brace")
	elseif rival.Walk.Magnitude > 4 then
		rival.Stride += dt * rival.Walk.Magnitude / rival.Scale
		pose(rival, if rival.Stride % 5 < 2.5 then "StrideA" else "StrideB")
	else
		pose(rival, "Stand")
	end
	-- The doors of the chest fall open when he is out, and all the way when enemies are inside
	local doors = if services.BoardingService:IsChestBoarded(rival.TownId)
		then GolemConfig.DoorOpen
		elseif entry.View.Status == "Down" then GolemConfig.DoorAjar
		else GolemConfig.DoorShut
	if rival.Body.Model:GetAttribute("ChestDoor") ~= doors then
		rival.Body.Model:SetAttribute("ChestDoor", doors)
	end
	if #rival.Body.Eyes > 0 and rival.Body.Eyes[1].Color ~= eyes then
		for _, eye in rival.Body.Eyes do
			eye.Color = eyes
		end
	end
end

local function moveBody(rival: Rival, dt: number)
	local root = rival.Body.Root
	local at = root.Position
	local down = rival.Entry.View.Status == "Down"
	-- Out of courage: he sits down with a thump
	local stand = (RivalBody.RootHeight - if down then 1.2 else 0) * rival.Scale

	local top = WorldConfig.WalkSpeed
		* (rival.Scale / TownConfig.Tiers[1].Scale) ^ BodyConfig.SpeedPower
		* byLevel(TUNE.SpeedShare, rival.Level)
		* rival.SpeedShare -- with BattleConfig.Rules.WalkShare in it
	local change = rival.Wish * top - rival.Walk
	local most = TUNE.Accelerate * dt
	rival.Walk += if change.Magnitude > most then change.Unit * most else change

	-- Legs find the ground up to one unit further down than they stand, and only while not flying up
	local reach = (RivalBody.RootHeight + 1) * rival.Scale
	local hit = if rival.Rise <= 0 then workspace:Raycast(at, -UP * reach, groundParams) else nil
	local lift: number
	if hit and at.Y - hit.Position.Y <= stand + rival.Scale + math.max(0, -rival.Rise * dt) then
		rival.InAir = false
		rival.Rise = 0
		lift = math.clamp((hit.Position.Y + stand - at.Y) * 10, -160, 160)
	else
		rival.InAir = true
		rival.Rise -= workspace.Gravity * dt
		lift = rival.Rise
	end
	rival.Knock *= math.exp(-TUNE.Grip * dt * if rival.InAir then 0.4 else 1)
	local walk = if rival.InAir then rival.Walk * 0.5 else rival.Walk
	root.AssemblyLinearVelocity = walk + rival.Knock + UP * lift
	rival.Body.Turn.CFrame = CFrame.Angles(0, rival.Yaw, 0)
end

-- Mind --------------------------------------------------------------------------------------------------------

-- Players are gone for by one stone giant at a time.
local function canTarget(rival: Rival, other: Entry, now: number): boolean
	return other ~= rival.Entry
		and other.Host ~= nil
		and other.View.Status ~= "Down"
		and (other.Player == nil or BattleSim.MayGoFor(claims[other.View.TownId], rival.TownId, now))
end

-- This stone giant no longer goes for the player it went for, if it did: the pause before the next one starts.
local function letGo(rival: Rival, now: number)
	local target = rival.Target
	if target and target.Player then
		local id = target.View.TownId
		claims[id] = BattleSim.LetGo(claims[id], rival.TownId, now)
	end
end

local function pickTarget(rival: Rival, entries: { Entry }, now: number): Entry?
	local best: Entry? = nil
	local least = math.huge
	for _, other in entries do
		if not canTarget(rival, other, now) then
			continue
		end
		local crowd = 0
		for _, friend in rivals do
			if friend ~= rival and friend.Target == other then
				crowd += 1
			end
		end
		-- Nearest first, but not all on one, and players a little rather than each other
		local score = flat(other.Position - rival.Entry.Position).Magnitude + 40
		score *= (1 + 0.6 * crowd) * (if other.Player then 1 else 1.25) * random:NextNumber(0.8, 1.2)
		if score < least then
			best, least = other, score
		end
	end
	return best
end

local function aimAt(rival: Rival, target: Entry): Vector3
	local way = unitOr(flat(target.Position - rival.Entry.Position), ahead(rival))
	local error = math.rad(byLevel(TUNE.AimError, rival.Level))
	return (CFrame.Angles(0, random:NextNumber(-error, error), 0):VectorToWorldSpace(way))
end

local function act(
	rival: Rival,
	move: Types.BattleMove,
	aim: Vector3,
	holding: boolean,
	now: number,
	shots: number?
): boolean
	local done = services.BattleService:Act(rival.TownId, move, aim, holding, shots)
	if done and move ~= "Brace" then
		rival.MoveAt = now + byLevel(TUNE.Pause, rival.Level) * random:NextNumber(0.7, 1.4)
	end
	return done
end

-- Keeps away from the edge: inwards when far out, and never a step into nothing.
local function safeWish(rival: Rival, wish: Vector3): Vector3
	local at = rival.Entry.Position
	local inwards = flat(RULES.Isle.Center - at)
	local home = unitOr(inwards, Vector3.zero)
	local out = inwards.Magnitude / RULES.Isle.Radius
	if out > TUNE.EdgeShare then
		wish += home * 3 * (out - TUNE.EdgeShare) / (1 - TUNE.EdgeShare)
	end
	if wish.Magnitude > 1 then
		wish = wish.Unit
	end
	if wish.Magnitude > 0.05 then
		local fast = (rival.Scale / TownConfig.Tiers[1].Scale) ^ BodyConfig.SpeedPower * RULES.WalkShare
		local step = WorldConfig.WalkSpeed * fast * TUNE.LookAhead + rival.Scale
		if not services.WorldService:IsOnIsle(at + wish.Unit * step) then
			wish = if services.WorldService:IsOnIsle(at + home * step) then home else Vector3.zero
		end
	end
	return wish
end

local function braceForStomp(rival: Rival, entries: { Entry }, now: number)
	local entry = rival.Entry
	for _, other in entries do
		local stompAt = other.StompAt
		if other == entry or not stompAt or stompAt == rival.SeenStomp then
			continue
		end
		local distance = flat(other.Position - entry.Position).Magnitude
		if distance <= BattleSim.Reach(RULES.Stomp.Range, other.Scale, entry.Scale) then
			rival.SeenStomp = stompAt
			if
				random:NextNumber() < byLevel(TUNE.BraceChance, rival.Level)
				and act(rival, "Brace", ahead(rival), true, now)
			then
				rival.BraceUntil = stompAt + 0.25
				rival.Pending = nil
			end
			return
		end
	end
end

local function chooseMove(rival: Rival, target: Entry, now: number)
	local entry = rival.Entry
	local ready = entry.View.ReadyAt
	local way = flat(target.Position - entry.Position)
	local distance = way.Magnitude
	local shoveReach = BattleSim.Reach(RULES.Shove.Range, entry.Scale, target.Scale)
	local stompReach = BattleSim.Reach(RULES.Stomp.Range, entry.Scale, target.Scale)
	local battle = services.BattleService
	local id, atPlayer = target.View.TownId, target.Player ~= nil
	-- A blow goes by its warning: `big` ones at a player come later, and the player is told
	local function announce(move: Types.BattleMove, shots: number?)
		local big = battle:IsBig(rival.TownId, id, move, shots)
		local warning = BattleSim.RivalWarning(rival.Level, big, atPlayer)
		rival.Pending = { Move = move, At = now + warning, Shots = shots }
		battle:Warn(rival.TownId, id, move, warning, shots)
	end
	local stompChance = if distance <= stompReach * 0.75 then 0.4 else 0
	if services.BoardingService:Boarders(rival.TownId) > 0 then
		stompChance = math.max(stompChance, BoardingConfig.Rivals.StompChance) -- shakes them off
	end

	if flat(entry.Position - RULES.Isle.Center).Magnitude > RULES.Isle.Radius * 0.88 and now >= ready.Dash then
		act(rival, "Dash", unitOr(flat(RULES.Isle.Center - entry.Position), ahead(rival)), false, now)
	elseif now >= ready.Stomp and random:NextNumber() < stompChance then
		if atPlayer and battle:IsBig(rival.TownId, id, "Stomp") then
			-- The wind-up is part of the warning
			local warning = math.max(0, BattleSim.RivalWarning(rival.Level, true, true) - RULES.Stomp.WindUp)
			rival.Pending = { Move = "Stomp", At = now + warning }
			battle:Warn(rival.TownId, id, "Stomp", warning + RULES.Stomp.WindUp)
		else
			act(rival, "Stomp", ahead(rival), false, now)
		end
	elseif distance <= shoveReach * 0.95 and now >= ready.Shove then
		announce("Shove")
	elseif
		distance > shoveReach
		and distance < RULES.Volley.Range * 0.9
		and now >= ready.Volley
		and (not atPlayer or BattleSim.MayVolleyAtPlayer(volleyAt[id], now))
	then
		if atPlayer then
			volleyAt[id] = now
		end
		announce("Volley", if atPlayer then TUNE.PlayerShots else nil)
	elseif
		rival.Likes == "Near"
		and distance > rival.Scale * 9
		and now >= ready.Dash
		and random:NextNumber() < 0.25
		and services.WorldService:IsOnIsle(entry.Position + way.Unit * RULES.Dash.Speed / TUNE.Grip)
	then
		act(rival, "Dash", way.Unit, false, now)
	end
end

local function think(rival: Rival, entries: { Entry }, now: number)
	local entry = rival.Entry
	local target = rival.Target
	if
		target == nil
		or now >= rival.RetargetAt
		or not table.find(entries, target)
		or not canTarget(rival, target, now)
	then
		local before = target
		target = pickTarget(rival, entries, now)
		if target ~= before then
			letGo(rival, now)
			if target and target.Player then
				rival.Pending = nil -- a blow meant for another giant: this player was not warned of it
			end
		end
		if target and target.Player then
			claims[target.View.TownId] = BattleSim.GoFor(claims[target.View.TownId], rival.TownId, now)
		end
		rival.Target = target
		rival.RetargetAt = now + TUNE.RetargetSeconds * random:NextNumber(0.7, 1.3)
		rival.Side = if random:NextNumber() < 0.5 then -1 else 1
	end
	if target == nil then
		rival.Wish = safeWish(rival, Vector3.zero)
		return
	end

	local way = flat(target.Position - entry.Position)
	local toward = unitOr(way, ahead(rival))
	local want = if rival.Likes ~= "Far"
		then BattleSim.Reach(RULES.Shove.Range, entry.Scale, target.Scale) * 0.7
		elseif services.BoardingService:WantsClose(rival.TownId) then BoardingConfig.Rivals.CloseUnits * rival.Scale
		else TUNE.FarUnits * rival.Scale
	local sideways = toward:Cross(UP) * rival.Side
	local distance = way.Magnitude
	local wish: Vector3
	if distance > want * 1.15 then
		wish = toward + sideways * 0.25
	elseif distance < want * 0.6 then
		wish = -toward * 0.7 + sideways * 0.4
	else
		wish = sideways * 0.45
	end
	rival.Wish = safeWish(rival, wish)
	if rival.Pending == nil and now >= rival.MoveAt and not entry.View.Bracing and not entry.StompAt then
		chooseMove(rival, target, now)
	end
end

local function stepMind(rival: Rival, entries: { Entry }, phase: string, now: number, dt: number)
	local entry = rival.Entry
	if phase ~= "Round" or entry.View.Status == "Down" then
		rival.Wish = Vector3.zero
		rival.Pending = nil
		letGo(rival, now)
		rival.Target = nil
		return
	end
	if entry.View.Bracing and now >= rival.BraceUntil then
		act(rival, "Brace", ahead(rival), false, now)
	end
	braceForStomp(rival, entries, now)
	if now >= rival.ThinkAt then
		rival.ThinkAt = now + TUNE.ThinkSeconds * random:NextNumber(0.8, 1.2)
		think(rival, entries, now)
	end
	local target = rival.Target
	if target then
		local goal = yawOf(unitOr(flat(target.Position - entry.Position), ahead(rival)))
		local turn = (goal - rival.Yaw + math.pi) % (2 * math.pi) - math.pi
		local most = TUNE.TurnSpeed * dt
		rival.Yaw += math.clamp(turn, -most, most)
	end
	local pending = rival.Pending
	if pending and now >= pending.At then
		rival.Pending = nil
		if target then
			local aim = if pending.Move == "Stomp" then ahead(rival) else aimAt(rival, target)
			act(rival, pending.Move, aim, false, now, pending.Shots)
		end
	end
end

-- Coming and going --------------------------------------------------------------------------------------------

local function freeSlot(): number
	for slot = 0, RULES.MaxFighters do
		local taken = false
		for _, rival in rivals do
			taken = taken or rival.TownId == TUNE.FirstTownId - slot
		end
		if not taken then
			return slot
		end
	end
	return RULES.MaxFighters
end

local function pickName(): string
	local free: { string } = {}
	for _, name in TUNE.Names do
		local taken = false
		for _, rival in rivals do
			taken = taken or rival.State.Name == name
		end
		if not taken then
			table.insert(free, name)
		end
	end
	return free[random:NextInteger(1, #free)]
end

local function stoneKinds(): { string }
	local kinds: { string } = {}
	for kind in GolemConfig.Kinds do
		table.insert(kinds, kind)
	end
	return kinds
end

local function playerKinds(): { string }
	local kinds: { string } = {}
	for _, entry in lastEntries do
		local host = entry.Host
		local kind = if entry.Player and host then host:GetAttribute("GolemKind") else nil
		if type(kind) == "string" then
			table.insert(kinds, kind)
		end
	end
	return kinds
end

-- The kinds of stone that fight here now. Every golem of a round has its own; players keep theirs.
local function takenKinds(): { string }
	local kinds = playerKinds()
	for _, rival in rivals do
		table.insert(kinds, rival.Kind)
	end
	return kinds
end

local function add(size: number)
	local townId = TUNE.FirstTownId - freeSlot()
	local state = KingdomMaker.Rival(townId, pickName(), size, function()
		return random:NextNumber()
	end)
	local scale = BattleSim.BodySize(TownConfig.Kingdom.Tiers[state.Tier].Scale)
	local kind = BattleSim.FreeKind(stoneKinds(), takenKinds(), random:NextNumber())
	local body = RivalBody.Build(state.Name, townId, scale, random:NextInteger(1, 1000), kind)
	local level = BattleSim.Level(size)
	local rival: Rival = {
		TownId = townId,
		State = state,
		Body = body,
		Entry = nil,
		Scale = scale,
		Level = level,
		Likes = if #BattleSim.Loadout(state).Shots >= 3 and random:NextNumber() < 0.6 then "Far" else "Near",
		Walk = Vector3.zero,
		Knock = Vector3.zero,
		Rise = 0,
		InAir = false,
		SpeedShare = 1,
		Yaw = 0,
		Pose = "Stand",
		Stride = 0,
		Wish = Vector3.zero,
		Target = nil,
		RetargetAt = 0,
		ThinkAt = 0,
		MoveAt = 0,
		Pending = nil,
		Kind = kind,
		BraceUntil = 0,
		SeenStomp = 0,
		Side = 1,
	}
	rival.Entry = services.BattleService:Join(state, {
		Host = function()
			return if body.Model.Parent then body.Model else nil
		end,
		Push = function(velocity: Vector3)
			push(rival, velocity)
		end,
		Teleport = function(spot: CFrame)
			teleport(rival, spot)
		end,
		SetSpeedShare = function(share: number)
			rival.SpeedShare = share
		end,
	}, byLevel(TUNE.Power, level))
	table.insert(rivals, rival)
	services.StateService:Show(state)
	-- Tagged last: from here on clients put the town on this body
	CollectionService:AddTag(body.Model, "TownHost")
end

local function drop(rival: Rival)
	letGo(rival, lastNow)
	local index = table.find(rivals, rival)
	if index then
		table.remove(rivals, index)
	end
	services.BattleService:Leave(rival.TownId)
	rival.Body.Model:Destroy()
	services.StateService:Hide(rival.TownId)
end

-- Buildings of the average player here, a little less; and how many players there are.
local function measure(entries: { Entry }): (number, number)
	local players, buildings = 0, 0
	for _, entry in entries do
		if entry.Player then
			players += 1
			buildings += BattleSim.FinishedCount(entry.State)
		end
	end
	local size = if players > 0 then math.floor(buildings / players * TUNE.TownShare + 0.5) else 0
	return math.clamp(size, TUNE.MinBuildings, TUNE.MaxBuildings), players
end

local function fill(entries: { Entry }, phase: string, now: number)
	local size, players = measure(entries)
	local wanted = if RULES.FillWithRivals and players > 0 then math.max(0, RULES.MinFighters - players) else 0
	if players == 0 then
		for _, rival in table.clone(rivals) do
			drop(rival)
		end
		table.clear(claims)
		table.clear(volleyAt)
		return
	end

	if phase ~= "Break" then
		breakSince, renewed = nil, false
	elseif breakSince == nil then
		breakSince = now
	elseif not renewed and now - breakSince >= TUNE.RenewAfter then
		renewed = true
		for _, rival in table.clone(rivals) do
			if math.abs(BattleSim.FinishedCount(rival.State) - size) > TUNE.RenewSteps then
				drop(rival)
			end
		end
		-- A player who came later may be of the same stone as a giant: the giant makes room, the next one differs
		local theirs = playerKinds()
		for _, rival in table.clone(rivals) do
			if table.find(theirs, rival.Kind) then
				drop(rival)
			end
		end
	end

	if #rivals > wanted then
		-- One at a time, and not while somebody is busy with them
		for _, rival in rivals do
			if phase ~= "Round" or now - rival.Entry.HitAt > TUNE.StayAfterHit then
				drop(rival)
				break
			end
		end
	end
	while #rivals < wanted do
		add(size)
	end
end

-- Called by BattleService in every step of the fight, with everyone who is in it.
function RivalService:Step(entries: { Entry }, phase: string, now: number, dt: number)
	lastEntries, lastNow = entries, now
	if now >= checkAt then
		checkAt = now + 1
		fill(entries, phase, now)
	end
	for _, rival in rivals do
		stepMind(rival, entries, phase, now, dt)
		moveBody(rival, dt)
		showMood(rival, dt)
	end
end

-- Whether this stone giant is the one who goes for that player now.
function RivalService:GoesFor(townId: number, player: number): boolean
	local claim = claims[player]
	return claim ~= nil and claim.By == townId and lastNow < claim.Until
end

function RivalService:Init(loaded: { [string]: any })
	services = loaded
end

return RivalService
