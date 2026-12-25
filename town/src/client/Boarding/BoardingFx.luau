--!strict
-- Everything boarding looks like: soldiers on other golems, the ropes they come on, who tumbles off, and the gemstone
-- they are after. BoardingController feeds it with the server's snapshots and events; it decides nothing.
--
-- `clock` is seconds of drawing, so everything stands still together when no frame is drawn.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BoardingFxConfig = require(Shared.Config.BoardingFxConfig)
local BoardingSim = require(Shared.Sim.BoardingSim)
local Body = require(Shared.Body)
local Golem = require(Shared.Golem)
local GolemConfig = require(Shared.Config.GolemConfig)
local GridConfig = require(Shared.Config.GridConfig)
local Gem = require(script.Parent.Gem)
local PartStore = require(script.Parent.PartStore)
local Places = require(script.Parent.BoardingPlaces)
local SoldierParts = require(script.Parent.SoldierParts)

type Spot = Places.Way
type Drawn = { Part: BasePart, Piece: SoldierParts.Piece }
type Actor = {
	Id: number,
	Owner: number,
	On: number,
	Kind: string,
	Seed: number,
	From: Spot,
	Goal: Spot,
	Since: number, -- clock of the last snapshot
	Span: number, -- seconds to get from From to Goal
	Health: number,
	Fighting: boolean,
	Dazed: boolean,
	HurtAt: number,
	Yaw: number, -- in the space of the body part
	At: Vector3, -- where they were drawn last
	Foe: Vector3?,
	Draw: number, -- 0 not at all, 1 coat and head, 2 in full
	Shown: number, -- what Parts were made for
	Parts: { Drawn },
	Star: BasePart?,
}
-- Something with a beginning and an end. Step moves its parts and gives false when it is over.
type Thing = {
	Parts: { BasePart },
	Born: number,
	Flying: boolean?,
	From: number?,
	To: number?,
	Step: (thing: Thing, age: number, dt: number) -> boolean,
}
type Ranked = { Actor: Actor, Score: number, Away: number }
type Held = { Gem: Gem.Gem, Share: number, Goal: number, Owner: number, Contested: boolean, Beat: number }

local BoardingFx = {}

local FX = BoardingFxConfig
local COLORS = FX.Colors
local GEM = FX.Gem
local UP = Vector3.yAxis
local HEART = Vector3.new(0, 0.36, -0.05) -- as in GolemShape, from the middle of the upper torso

local SHOWN = HEART + Vector3.new(0, GEM.Up, -GEM.Out) -- where the gem is while somebody holds it

local quality: BoardingFxConfig.Quality = FX.Quality.Medium
local random = Random.new()
local clock = 0
local rankAt = 0
local hostOf: (number) -> Model? = function(_townId: number): Model?
	return nil
end
local mine: () -> number = function()
	return 0
end

local actors: { [number]: Actor } = {}
local kinds: { [number]: string } = {} -- of every soldier seen so far
local things: { Thing } = {}
local gems: { [number]: Held } = {}
local hidden: { [number]: BasePart } = {} -- hearts that were taken out

-- Small helpers -------------------------------------------------------------------------------------------------------

local function glowOf(townId: number): Color3
	local host = hostOf(townId)
	local kind = if host then host:GetAttribute("GolemKind") else nil
	local look = GolemConfig.Kinds[if type(kind) == "string" then kind else GolemConfig.Default]
	return (look or GolemConfig.Kinds[GolemConfig.Default]).Glow
end

-- Blue is always the viewer's side. Red is whoever is on the viewer's golem, or defends the one they board.
local function teamColor(owner: number, on: number): Color3
	local me = mine()
	if owner == me then
		return FX.Teams.Mine
	end
	local against = on == me
	if not against then
		for _, actor in actors do
			if actor.Owner == me and actor.On == on then
				against = true
				break
			end
		end
	end
	return if against then FX.Teams.Foe else glowOf(owner):Lerp(Color3.new(0, 0, 0), FX.OtherDeep)
end

local function take(shape: PartStore.Shape, size: Vector3, color: Color3, neon: boolean?): BasePart?
	return PartStore.Take(shape, size, color, neon == true, quality.Parts)
end

local function start(thing: Thing)
	table.insert(things, thing)
end

local function flying(): number
	local count = 0
	for _, thing in things do
		count += if thing.Flying then 1 else 0
	end
	return count
end

local function cubic(share: number): number
	return share * share * (3 - 2 * share)
end

local function scaleOn(townId: number): number
	local host = hostOf(townId)
	return if host then Body.Scale(host) else 4
end

-- Soldiers ------------------------------------------------------------------------------------------------------------

local function dropParts(actor: Actor)
	for _, one in actor.Parts do
		PartStore.Give(one.Part)
	end
	table.clear(actor.Parts)
	if actor.Star then
		PartStore.Give(actor.Star)
		actor.Star = nil
	end
	actor.Shown = 0
end

local function figure(kind: string, color: Color3, seed: number, full: boolean, height: number): { Drawn }
	local list: { Drawn } = {}
	for _, piece in SoldierParts.List(kind, color, seed, full) do
		local part = take(piece.Shape, piece.Size * height, piece.Color, piece.Neon)
		if part then
			table.insert(list, { Part = part, Piece = piece })
		end
	end
	return list
end

-- `lunge` 0..1 pushes the arms forward.
local function pose(list: { Drawn }, frame: CFrame, height: number, lunge: number)
	for _, one in list do
		local at = one.Piece.At
		local forward = if one.Piece.Arm then Vector3.new(0, 0, -FX.Lunge * lunge) else Vector3.zero
		PartStore.Move(one.Part, frame * (at.Rotation + (at.Position + forward) * height))
	end
end

local function worldOf(host: Model, spot: Spot, scale: number): CFrame?
	if spot.To then
		return Places.Between(host, spot.Node, spot.To, spot.Share, scale)
	end
	return Places.Frame(host, spot.Node, scale)
end

-- Decides who is drawn, and how well: those near the camera, near a heart, or on the player's own golem first.
local function rank()
	local camera = workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	local list: { Ranked } = {}
	local me = mine()
	for _, actor in actors do
		local host = hostOf(actor.On)
		local frame = if host then worldOf(host, actor.Goal, Body.Scale(host)) else nil
		if frame == nil then
			actor.Draw = 0
			continue
		end
		local away = (frame.Position - eye).Magnitude
		local id = BoardingSim.Place(actor.Goal.Node)
		table.insert(list, {
			Actor = actor,
			Away = away,
			Score = away
				- (if id == "Chest" then FX.HeartBonus else 0)
				- (if actor.On == me then FX.OwnBonus else 0)
				- (if actor.Shown == 2 then 6 else 0), -- no flicker between two who are equally near
		})
	end
	table.sort(list, function(a: Ranked, b: Ranked)
		return if a.Score == b.Score then a.Actor.Id < b.Actor.Id else a.Score < b.Score
	end)
	-- Everybody gets two parts as far as they go round; what is left makes the nearest complete
	local spare = quality.Soldiers - math.min(#list, quality.Soldiers // 2) * 2
	for index, one in list do
		if one.Away > FX.FarStuds or index * 2 > quality.Soldiers then
			one.Actor.Draw = 0
		elseif index <= quality.Near and one.Away <= quality.NearStuds and spare >= 4 then
			one.Actor.Draw = 2
			spare -= 4
		else
			one.Actor.Draw = 1
		end
	end
	-- First give back, then take
	for _, one in list do
		if one.Actor.Draw ~= one.Actor.Shown then
			dropParts(one.Actor)
		end
	end
end

local function dress(actor: Actor, height: number)
	if actor.Draw == actor.Shown then
		return
	end
	dropParts(actor)
	actor.Shown = actor.Draw
	if actor.Draw > 0 then
		actor.Parts = figure(actor.Kind, teamColor(actor.Owner, actor.On), actor.Seed, actor.Draw == 2, height)
	end
end

-- Whom they strike: the nearest enemy that was drawn on the same golem.
local function findFoe(actor: Actor): Vector3?
	local best: Vector3? = nil
	local nearest = math.huge
	for _, other in actors do
		if other.On == actor.On and other.Owner ~= actor.Owner then
			local away = (other.At - actor.At).Magnitude
			if away < nearest then
				best, nearest = other.At, away
			end
		end
	end
	return best
end

local function stepActor(actor: Actor, dt: number)
	local host = hostOf(actor.On)
	if host == nil then
		dropParts(actor)
		return
	end
	local scale = Body.Scale(host)
	local height = FX.SoldierUnits * scale
	dress(actor, height)
	if actor.Shown == 0 then
		local frame = worldOf(host, actor.Goal, scale)
		actor.At = if frame then frame.Position else actor.At
		return
	end
	local blend = math.clamp((clock - actor.Since) / actor.Span, 0, 1)
	local before, after = worldOf(host, actor.From, scale), worldOf(host, actor.Goal, scale)
	if before == nil or after == nil then
		return
	end
	local base = before:Lerp(after, blend)
	local spot = Places.Spot(actor.Goal.Node, host)

	-- Everybody a little beside the middle of the cell
	local cell = GridConfig.Cell * scale
	local turn, far = actor.Seed * 2.4, math.sqrt((actor.Seed * 0.618) % 1) -- evenly over a disc
	if spot.Front == 0 then
		base *= CFrame.new(
			math.sin(turn) * far * FX.Scatter.Deck * cell,
			0,
			math.cos(turn) * far * FX.Scatter.Deck * cell
		)
		-- With their feet on the slope there, unless they are between two districts
		if Places.Together(actor.From, actor.Goal) then
			base = Places.Settle(host, actor.Goal.Node, base, scale)
		end
	else
		local side = math.sin(turn) * FX.Scatter.Side
		if BoardingSim.IsHeart(actor.Goal.Node) then
			-- Whoever holds the gemstone leaves the view of it free
			local near, wide = FX.Scatter.Heart[1], FX.Scatter.Heart[2]
			side = (if actor.Seed % 2 == 0 then 1 else -1) * (near + (wide - near) * far)
		end
		base *= CFrame.new(side * cell, 0, -spot.Front * far * FX.Scatter.Depth * cell)
	end

	-- Which way they look: at the enemy, or where they go
	local way = after.Position - before.Position
	local walking = way.Magnitude > 0.03 * scale * actor.Span and not actor.Fighting and not actor.Dazed
	local look = if actor.Fighting and actor.Foe then (actor.Foe :: Vector3) - actor.At elseif walking then way else nil
	if look then
		local flat = base:VectorToObjectSpace(look)
		-- In a cave they are seen from the side; turned a bit towards the opening their gear shows
		local out = if spot.Front == 0 then 0 else spot.Front * math.max(0.45 * math.abs(flat.X), 0.05)
		local level = Vector3.new(flat.X, 0, flat.Z + out)
		if level.Magnitude > 1e-3 then
			local goal = math.atan2(-level.X, -level.Z)
			local by = (goal - actor.Yaw + math.pi) % (2 * math.pi) - math.pi
			actor.Yaw += by * math.min(1, dt * FX.TurnSpeed)
		end
	end

	local lift, back, lean, tilt, lunge = 0, 0, 0, 0, 0
	local beat = clock + actor.Seed * 0.37
	if actor.Dazed then
		tilt = math.sin(beat * 7) * FX.Daze
		lean = math.cos(beat * 5) * FX.Daze * 0.5
	elseif actor.Fighting then
		lunge = math.max(0, math.sin(beat * FX.LungeRate))
		lean = -14 * lunge
		back = -0.12 * lunge
	elseif walking then
		lift = math.abs(math.sin(beat * FX.WalkRate)) * FX.WalkBob
		tilt = math.sin(beat * FX.WalkRate) * 6
	end
	local hurt = clock - actor.HurtAt
	if hurt < FX.HurtSeconds then
		local jump = math.sin(hurt / FX.HurtSeconds * math.pi) * FX.HurtLeap
		lift += jump
		back += jump
	end
	local frame = base
		* CFrame.Angles(0, actor.Yaw, 0)
		* CFrame.new(0, lift * height, back * height)
		* CFrame.Angles(math.rad(lean), 0, math.rad(tilt))
	actor.At = base.Position
	pose(actor.Parts, frame, height, lunge)

	-- One star goes round the head of whoever sees stars
	if actor.Dazed and actor.Star == nil and actor.Shown == 2 then
		actor.Star = take("Block", Vector3.one * height * 0.2, COLORS.Star, true)
	elseif not actor.Dazed and actor.Star then
		PartStore.Give(actor.Star)
		actor.Star = nil
	end
	if actor.Star then
		local round = clock * 6
		PartStore.Move(
			actor.Star,
			base
				* CFrame.new(math.cos(round) * height * 0.38, height * 1.22, math.sin(round) * height * 0.38)
				* CFrame.Angles(0, round, math.rad(45))
		)
	end
end

function BoardingFx.Seen(units: { BoardingSim.Seen }, _now: number)
	local here: { [number]: boolean } = {}
	for _, unit in units do
		here[unit.Id] = true
		kinds[unit.Id] = unit.Kind
		local goal: Spot = { Node = unit.Node, To = unit.To, Share = unit.Share }
		local actor = actors[unit.Id]
		if actor and (actor.On ~= unit.On or actor.Kind ~= unit.Kind or actor.Owner ~= unit.Owner) then
			dropParts(actor)
			actor = nil :: any
		end
		if actor then
			actor.From = actor.Goal
			actor.Goal = goal
			actor.Span = math.clamp(clock - actor.Since, FX.StepSeconds * 0.5, FX.StepSeconds * 2)
			actor.Since = clock
			if unit.Health < actor.Health - 0.02 then
				actor.HurtAt = clock
			end
			actor.Health = unit.Health
			actor.Fighting = unit.Fighting
			actor.Dazed = unit.Dazed
		else
			actors[unit.Id] = {
				Id = unit.Id,
				Owner = unit.Owner,
				On = unit.On,
				Kind = unit.Kind,
				Seed = unit.Id,
				From = goal,
				Goal = goal,
				Since = clock,
				Span = FX.StepSeconds,
				Health = unit.Health,
				Fighting = unit.Fighting,
				Dazed = unit.Dazed,
				HurtAt = -1,
				Yaw = 0,
				At = Vector3.zero,
				Foe = nil,
				Draw = 0,
				Shown = 0,
				Parts = {},
				Star = nil,
			}
			rankAt = 0
		end
	end
	for id, actor in actors do
		if not here[id] then
			dropParts(actor)
			actors[id] = nil
		end
	end
	for _, actor in actors do
		actor.Foe = if actor.Fighting then findFoe(actor) else nil
	end
end

-- Short-lived things --------------------------------------------------------------------------------------------------

local function burst(at: Vector3, colors: { Color3 }, count: number, speed: number, size: number, neon: boolean)
	local parts: { BasePart }, ways: { Vector3 } = {}, {}
	for index = 1, count do
		local part = take("Block", Vector3.one * size, colors[index % #colors + 1], neon)
		if part then
			table.insert(parts, part)
			local way = random:NextUnitVector()
			table.insert(ways, Vector3.new(way.X, math.abs(way.Y) + 0.4, way.Z) * speed * random:NextNumber(0.6, 1.2))
		end
	end
	start({
		Parts = parts,
		Born = clock,
		Step = function(_, age: number): boolean
			for index, part in parts do
				local way = ways[index]
				part.Transparency = math.clamp(age / 0.7 - 0.3, 0, 1)
				PartStore.Move(
					part,
					CFrame.new(at + way * age - UP * speed * 1.2 * age * age) * CFrame.Angles(age * 5, index, age * 7)
				)
			end
			return age < 0.9
		end,
	})
end

-- Knocked out: a somersault with stars, then a parachute opens and carries them off.
local function tumble(owner: number, kind: string, seed: number, from: Vector3, out: Vector3, color: Color3)
	if flying() >= FX.MostFlying then
		return
	end
	local rule = FX.Out
	local scale = scaleOn(owner)
	local height = FX.SoldierUnits * scale
	local list = figure(kind, color, seed, quality.Near >= 14, height)
	local parts: { BasePart } = {}
	for _, one in list do
		table.insert(parts, one.Part)
	end
	local chute: BasePart? = nil
	local speed = out * rule.Side * scale + UP * rule.Up * scale
	local gravity = rule.Up * scale / rule.ChuteAfter
	local at = from
	start({
		Parts = parts,
		Born = clock,
		Flying = true,
		Step = function(thing: Thing, age: number, dt: number): boolean
			local spin = 0
			if age < rule.ChuteAfter then
				speed -= UP * gravity * dt
				spin = age * rule.Spin
			else
				speed = speed:Lerp(out * 0.35 * scale - UP * rule.Fall * scale, math.min(1, dt * 5))
				spin = math.sin(age * 3) * 0.25
				if chute == nil then
					local dome =
						take("Ellipsoid", Vector3.new(1.5, 0.75, 1.5) * height, COLORS.Chute[seed % #COLORS.Chute + 1])
					if dome then
						chute = dome
						table.insert(thing.Parts, dome)
					end
				end
			end
			at += speed * dt
			local frame = CFrame.lookAt(at, at + out)
			local middle = CFrame.new(0, height * 0.5, 0)
			pose(list, frame * middle * CFrame.Angles(spin, 0, 0) * middle:Inverse(), height, 0)
			if chute then
				local open = math.min(1, (age - rule.ChuteAfter) / 0.2)
				PartStore.Move(chute, frame * CFrame.new(0, height * (1 + 0.75 * open), 0))
			end
			local fade = math.clamp((age - rule.Seconds + 0.5) / 0.5, 0, 1)
			if fade > 0 then
				for _, part in thing.Parts do
					part.Transparency = fade
				end
			end
			return age < rule.Seconds
		end,
	})
end

-- Away from the middle of the body, level.
local function outwards(host: Model, from: Vector3): Vector3
	local torso = Places.Part(host, "UpperTorso")
	local way = if torso then from - torso.CFrame.Position else Vector3.xAxis
	local flat = Vector3.new(way.X, 0, way.Z)
	return if flat.Magnitude > 0.05 then flat.Unit else Vector3.xAxis
end

local function onOut(event: BoardingSim.Event)
	local host = hostOf(event.To or 0)
	local actor = actors[event.Unit or 0]
	local owner = event.From or 0
	if host == nil or event.Node == nil then
		return
	end
	local frame = Places.Frame(host, event.Node, Body.Scale(host))
	if frame == nil then
		return
	end
	local from = if actor and actor.Shown > 0 then actor.At else frame.Position
	local kind = kinds[event.Unit or 0] or "Spears"
	local color = teamColor(owner, event.To or 0)
	if actor then
		dropParts(actor)
		actors[actor.Id] = nil
	end
	-- In a cave the only way out is the front
	local front = Places.Spot(event.Node, host).Front
	local out = if front == 0 then outwards(host, from) else (frame.LookVector * -front)
	local height = FX.SoldierUnits * Body.Scale(host)
	burst(from + UP * height, { COLORS.Star }, math.max(2, quality.Sparks // 3), height * 4, height * 0.22, true)
	tumble(owner, kind, event.Unit or 0, from, out, color)
end

-- Called back: in a high bow from where they are to their own golem's shoulders.
local function onHome(event: BoardingSim.Event)
	local owner = event.From or 0
	for _, actor in actors do
		if actor.Owner ~= owner or actor.On == owner then
			continue
		end
		local from = actor.At
		local drawn = actor.Shown > 0
		local color = teamColor(owner, actor.On)
		dropParts(actor)
		actors[actor.Id] = nil
		if not drawn or flying() >= FX.MostFlying then
			continue
		end
		local height = FX.SoldierUnits * scaleOn(owner)
		local list = figure(actor.Kind, color, actor.Seed, quality.Near >= 14, height)
		local parts: { BasePart } = {}
		for _, one in list do
			table.insert(parts, one.Part)
		end
		local delay = (actor.Seed % 5) * 0.06
		start({
			Parts = parts,
			Born = clock,
			Flying = true,
			Step = function(_, age: number): boolean
				local home = hostOf(owner)
				local goal = if home then Places.On(home, "UpperTorso", Vector3.new(0, 1.2, 0)) else nil
				if goal == nil then
					return false
				end
				local share = math.clamp((age - delay) / FX.HomeSeconds, 0, 1)
				local way = goal.Position - from
				local at = from + way * share + UP * math.sin(share * math.pi) * (way.Magnitude * 0.3 + height * 2)
				local level = Vector3.new(way.X, 0, way.Z)
				local look = if level.Magnitude > 0.1 then level.Unit else Vector3.zAxis
				pose(list, CFrame.lookAt(at, at + look) * CFrame.Angles(math.rad(-30), 0, 0), height, 0)
				return share < 1
			end,
		})
	end
end

local function onArrow(event: BoardingSim.Event)
	local host = hostOf(event.To or 0)
	local target = actors[event.Target or 0]
	if host == nil or event.Node == nil or target == nil or target.Shown == 0 then
		return
	end
	local scale = Body.Scale(host)
	local frame = Places.Frame(host, event.Node, scale)
	local part = take("Block", Vector3.new(0.022, 0.022, FX.ArrowUnits) * scale, COLORS.Cloth)
	if frame == nil or part == nil then
		return
	end
	local height = FX.SoldierUnits * scale
	local from = frame.Position + frame.UpVector * height * 0.7
	local goal = target.At
	start({
		Parts = { part },
		Born = clock,
		Step = function(_, age: number): boolean
			goal = if target.Shown > 0 then target.At + UP * height * 0.5 else goal
			local share = math.min(1, age / FX.ArrowSeconds)
			local way = goal - from
			local bow = UP * way.Magnitude * 0.14
			local at = from + way * share + bow * math.sin(share * math.pi)
			local look = way + bow * math.pi * math.cos(share * math.pi)
			if look.Magnitude > 0.01 then
				PartStore.Move(part, CFrame.lookAt(at, at + look))
			end
			return share < 1
		end,
	})
end

-- Ropes ---------------------------------------------------------------------------------------------------------------

type Rope = { Bits: { BasePart }, Node: number, Side: number }

-- From the thrower's near shoulder.
local function hold(host: Model, towards: Vector3, side: number): Vector3?
	local torso = Places.Part(host, "UpperTorso")
	if torso == nil then
		return nil
	end
	local way = torso.CFrame:PointToObjectSpace(towards)
	local flat = Vector3.new(way.X, 0, way.Z)
	local out = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(0, 0, -1)
	local across = Vector3.new(-out.Z, 0, out.X)
	return torso.CFrame * ((Vector3.new(out.X * 1.95, 1.2, out.Z * 0.85) + across * side * 0.5) * Body.Scale(host))
end

local function onRope(event: BoardingSim.Event)
	local nodes, units = event.Nodes, event.Units
	local from, to = event.From or 0, event.To or 0
	if nodes == nil or units == nil or #nodes == 0 then
		return
	end
	local rule = FX.Rope
	local seconds = event.Seconds or 1.6
	local parts: { BasePart } = {}
	local ropes: { Rope } = {}
	local scale = scaleOn(to)
	local count = math.min(quality.Ropes, #nodes)
	for index = 1, count do
		local bits: { BasePart } = {}
		for _ = 1, quality.RopeBits do
			local bit = take("Cylinder", Vector3.one, COLORS.Rope)
			if bit then
				table.insert(bits, bit)
				table.insert(parts, bit)
			end
		end
		table.insert(ropes, {
			Bits = bits,
			Node = nodes[math.ceil((index - 0.5) / count * #nodes)],
			Side = if count > 1 then (index - 1) / (count - 1) * 2 - 1 else 0,
		})
	end
	-- Whoever crosses. The server may say what they are; otherwise it is remembered from earlier waves.
	local given: { string }? = (event :: any).Kinds
	local color = FX.Teams.Mine
	if from ~= mine() then
		color = if to == mine() then FX.Teams.Foe else teamColor(from, to)
	end
	type Rider = { Parts: { Drawn }, Rope: number, Delay: number }
	local riders: { Rider } = {}
	local height = FX.SoldierUnits * scale
	for index, id in units do
		local kind = if given then given[index] else kinds[id]
		if kind then
			kinds[id] = kind
		end
		local list = figure(kind or "Spears", color, id, quality.Near >= 14 and index <= quality.Near // 2, height)
		for _, one in list do
			table.insert(parts, one.Part)
		end
		table.insert(riders, { Parts = list, Rope = (index - 1) % count + 1, Delay = (index - 1) // count })
	end
	local rows = math.max(1, math.ceil(#units / count))
	local gone = false

	-- A point of a rope, 0 at the thrower .. 1 at the hook
	local function along(a: Vector3, b: Vector3, share: number, tight: number): Vector3
		return a:Lerp(b, share) - UP * math.sin(share * math.pi) * rule.SagUnits * scale * tight
	end

	start({
		Parts = parts,
		Born = clock,
		From = from,
		To = to,
		Step = function(_, age: number): boolean
			local thrower, target = hostOf(from), hostOf(to)
			if thrower == nil or target == nil then
				return false
			end
			local thrown = math.clamp(age / (seconds * rule.ThrowShare), 0, 1)
			local over = age - seconds
			local lines: { { A: Vector3, B: Vector3 } } = {}
			for index, rope in ropes do
				local hook = Places.Frame(target, rope.Node, scale)
				if hook == nil then
					return false
				end
				local a = hold(thrower, hook.Position, rope.Side)
				if a == nil then
					return false
				end
				local b = hook.Position + hook.UpVector * height * 0.25
				lines[index] = { A = a, B = b }
				-- In flight it bends upwards, then it hangs
				local bend = if thrown < 1 then -0.9 * (1 - thrown) - 0.1 else 1
				local bits = #rope.Bits
				for number, bit in rope.Bits do
					local first = along(a, b, (number - 1) / bits * thrown, bend)
					local last = along(a, b, number / bits * thrown, bend)
					local way = last - first
					if way.Magnitude > 0.01 then
						local thick = rule.Thick * scale
						if math.abs(bit.Size.X - way.Magnitude) > 0.05 then
							bit.Size = Vector3.new(way.Magnitude + thick * 1.5, thick, thick)
						end
						PartStore.Move(bit, CFrame.lookAt(first + way / 2, last) * CFrame.Angles(0, math.pi / 2, 0))
					end
					if over > 0 then
						bit.Transparency = math.clamp(over / rule.HoldSeconds, 0, 1)
					end
				end
			end
			-- One after the other down each rope, hanging below it
			local begin = seconds * rule.ThrowShare
			for _, rider in riders do
				local wait = begin + rider.Delay / rows * (seconds - begin) * 0.45
				local share = math.clamp((age - wait) / (seconds - begin) / 0.55, 0, 1)
				local line = lines[rider.Rope]
				local at = along(line.A, line.B, cubic(share), 1)
				local way = line.B - line.A
				local level = Vector3.new(way.X, 0, way.Z)
				local look = if level.Magnitude > 0.1 then level.Unit else Vector3.zAxis
				local swing = math.sin(age * 9 + rider.Rope) * 0.18
				pose(
					rider.Parts,
					CFrame.lookAt(at, at + look)
						* CFrame.Angles(0.25, 0, swing)
						* CFrame.new(0, -height * 1.05 * (1 - share), 0),
					height,
					0
				)
			end
			if over > 0 and not gone then
				gone = true -- from here on the snapshots draw them
				for _, rider in riders do
					for _, one in rider.Parts do
						-- No longer this thing's to give back: somebody else may have it by then
						table.remove(parts, table.find(parts, one.Part))
						PartStore.Give(one.Part)
					end
					table.clear(rider.Parts)
				end
			end
			return over < rule.HoldSeconds
		end,
	})
end

local function onSnap(event: BoardingSim.Event)
	for _, thing in things do
		if thing.From == event.From and thing.To == event.To and event.To ~= nil then
			-- Everything that was on the way falls and fades
			local base = clock - thing.Born
			local speeds: { Vector3 } = {}
			local places: { CFrame } = {}
			for index, part in thing.Parts do
				places[index] = part.CFrame
				speeds[index] = random:NextUnitVector() * 3
			end
			thing.From, thing.To = nil, nil
			thing.Step = function(_, age: number): boolean
				local time = age - base
				for index, part in thing.Parts do
					part.Transparency = math.clamp(time / FX.Rope.TearSeconds, 0, 1)
					PartStore.Move(part, places[index] + speeds[index] * time - UP * 30 * time * time)
				end
				return time < FX.Rope.TearSeconds
			end
		end
	end
end

-- The gemstone --------------------------------------------------------------------------------------------------------

local function heartOf(host: Model): BasePart?
	local shell = host:FindFirstChild(Golem.Folder)
	local heart = if shell then shell:FindFirstChild("Heart") else nil
	return if heart and heart:IsA("BasePart") then heart else nil
end

local function letGo(townId: number)
	local held = gems[townId]
	if held then
		Gem.Drop(held.Gem)
		gems[townId] = nil
	end
end

function BoardingFx.Sides(sides: { BoardingSim.SideView })
	local gripped: { [number]: boolean } = {}
	for _, side in sides do
		local grip = side.Grip
		if grip == nil or hostOf(side.TownId) == nil or hidden[side.TownId] then
			continue
		end
		gripped[side.TownId] = true
		local held = gems[side.TownId]
		if held == nil then
			held = {
				-- Beyond the usual limit: a gem in danger is what everybody has to see
				Gem = Gem.new(glowOf(side.TownId), quality.RingBits, quality.Parts + 30),
				Share = 0,
				Goal = 0,
				Owner = grip.Owner,
				Contested = false,
				Beat = 0,
			}
			gems[side.TownId] = held
		end
		held.Goal = grip.Share
		held.Owner = grip.Owner
		held.Contested = side.Contested
	end
	for townId in gems do
		if not gripped[townId] then
			letGo(townId)
		end
	end
end

local function stepGem(townId: number, held: Held, dt: number)
	local host = hostOf(townId)
	if host == nil then
		letGo(townId)
		return
	end
	local scale = Body.Scale(host)
	held.Share += (held.Goal - held.Share) * math.min(1, dt * 7)
	local swell = 0
	if not held.Contested then
		held.Beat += dt * (GEM.PulseSlow + (GEM.PulseFast - GEM.PulseSlow) * held.Share)
		swell = math.max(0, math.sin(held.Beat * math.pi * 2)) * GEM.Swell
	end
	local place = Places.On(host, "UpperTorso", SHOWN)
	if place == nil then
		return
	end
	local shake = if held.Contested then math.sin(clock * 40) * 0.05 else 0
	Gem.Move(held.Gem, place * CFrame.Angles(0, held.Beat * math.rad(GEM.Spin), shake), GEM.Units * scale * (1 + swell))
	local color = teamColor(held.Owner, townId)
	if held.Contested and math.sin(clock * 14) < 0 then
		color = COLORS.Cloth
	end
	Gem.MoveRing(held.Gem, place, GEM.RingUnits * scale, held.Share, color)
end

local function onTaken(event: BoardingSim.Event)
	local from, to = event.From or 0, event.To or 0
	local host = hostOf(to)
	local start0 = if host then Places.On(host, "UpperTorso", SHOWN) else nil
	if host == nil or start0 == nil or hidden[to] then
		return
	end
	local color = glowOf(to)
	local held = gems[to]
	gems[to] = nil
	local gem = if held then held.Gem else Gem.new(color, 0, quality.Parts + 30)
	Gem.DropRing(gem)
	local heart = heartOf(host)
	if heart then
		-- GolemController goes on beating it; it just can't be seen
		heart.LocalTransparencyModifier = 1
		hidden[to] = heart
		local light = heart:FindFirstChildOfClass("PointLight")
		if light then
			light.Enabled = false
		end
	end
	local scale = Body.Scale(host)
	burst(start0.Position, { color, COLORS.Star, COLORS.Cloth }, quality.Sparks * 2, scale * 2.6, scale * 0.09, true)
	local sparkAt = 0
	local parts: { BasePart } = {}
	for _, one in gem.Parts do
		table.insert(parts, one.Part)
	end
	local out = start0.LookVector
	start({
		Parts = parts,
		Born = clock,
		-- Ends with Clear
		Step = function(_, age: number): boolean
			local winner = hostOf(from)
			local head = if winner then Places.Part(winner, "Head") else nil
			if winner == nil or head == nil then
				return true
			end
			local big = Body.Scale(winner)
			local over = head.CFrame.Position + UP * (GEM.AboveUnits + math.sin(age * 2) * 0.06) * big
			local share = cubic(math.clamp(age / GEM.FlySeconds, 0, 1))
			-- First out of the chest, then up and over
			local bend = start0.Position + out * 2.5 * scale + UP * 3 * scale
			local at = start0.Position:Lerp(bend, share):Lerp(bend:Lerp(over, share), share)
			local height = (GEM.Units * scale) + (GEM.WonUnits * big - GEM.Units * scale) * share
			Gem.Move(gem, CFrame.new(at) * CFrame.Angles(0, age * math.rad(GEM.WonSpin), 0), height)
			if age > sparkAt then
				sparkAt = age + GEM.SparkEvery
				local way = random:NextUnitVector()
				local place = at + way * height * 0.75
				local spark = take(
					"Block",
					Vector3.one * height * 0.11,
					if random:NextNumber() < 0.5 then COLORS.Star else color,
					true
				)
				if spark then
					start({
						Parts = { spark },
						Born = clock,
						Step = function(_, old: number): boolean
							spark.Transparency = math.clamp(old / 0.7, 0, 1)
							PartStore.Move(
								spark,
								CFrame.new(place + way * old * height * 0.5) * CFrame.Angles(old * 4, 0, math.rad(45))
							)
							return old < 0.7
						end,
					})
				end
			end
			return true
		end,
	})
end

-- Public --------------------------------------------------------------------------------------------------------------

function BoardingFx.Event(event: BoardingSim.Event)
	local kind = event.Kind
	if kind == "Rope" then
		onRope(event)
	elseif kind == "Snap" then
		onSnap(event)
	elseif kind == "Out" then
		onOut(event)
	elseif kind == "Arrow" then
		onArrow(event)
	elseif kind == "Home" then
		onHome(event)
	elseif kind == "Taken" then
		onTaken(event)
	elseif kind == "Freed" then
		letGo(event.To or 0)
	elseif kind == "Landed" then
		-- Dust where they come down: the rope of this wave knows the place
		local host = hostOf(event.To or 0)
		for _, thing in things do
			local last = thing.Parts[#thing.Parts]
			if host and thing.From == event.From and thing.To == event.To and last then
				local size = Body.Scale(host) * 0.07
				local place = Places.On(host, "UpperTorso", Vector3.new(0, 1.1, 0))
				local grid = if event.Grid then GridConfig.Caves[event.Grid] or GridConfig.Grids[event.Grid] else nil
				if grid then
					place = Places.On(host, grid.BodyPart, grid.Center)
				end
				if place then
					burst(place.Position, { COLORS.Dust }, quality.Sparks // 2, size * 12, size, false)
				end
				break
			end
		end
	end
end

function BoardingFx.Step(dt: number)
	clock += dt
	if clock >= rankAt then
		rankAt = clock + FX.RankSeconds
		rank()
	end
	for _, actor in actors do
		stepActor(actor, dt)
	end
	for townId, held in gems do
		stepGem(townId, held, dt)
	end
	-- Things may start others while they step; those wait for the next frame
	for index = #things, 1, -1 do
		local thing = things[index]
		if not thing.Step(thing, clock - thing.Born, dt) then
			for _, part in thing.Parts do
				PartStore.Give(part)
			end
			table.remove(things, index)
		end
	end
	PartStore.Flush()
end

-- The end of a round or of the fight: everything away, every heart back in its place.
function BoardingFx.Clear()
	for _, actor in actors do
		dropParts(actor)
	end
	table.clear(actors)
	for _, thing in things do
		for _, part in thing.Parts do
			PartStore.Give(part)
		end
	end
	table.clear(things)
	for townId in gems do
		letGo(townId)
	end
	for _, heart in hidden do
		heart.LocalTransparencyModifier = 0
		local light = heart:FindFirstChildOfClass("PointLight")
		if light then
			light.Enabled = true
		end
	end
	table.clear(hidden)
	table.clear(kinds)
	PartStore.Flush()
end

-- "High", "Medium" or "Low"
function BoardingFx.SetQuality(name: string)
	local new = FX.Quality[name]
	if new and new ~= quality then
		quality = new
		for _, actor in actors do
			dropParts(actor)
		end
		rankAt = 0
	end
end

function BoardingFx.Start(host: (townId: number) -> Model?, me: () -> number)
	hostOf = host
	mine = me
end

return BoardingFx
