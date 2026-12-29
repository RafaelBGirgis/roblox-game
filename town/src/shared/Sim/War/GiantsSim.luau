--!strict
-- The giants wake (WAR.md): what a giant does who walks in his sleep. On top of Sim/WarSim, where he is a body like others and
-- the walls of a kingdom are one too. Pure: the server steps it, and clients draw what `View` says.
--
-- On a battlefield: Wake, March over it to the castle, Siege; Kneel in between whenever he has lost a quarter; at the end Sleep
-- (he is tired out) or Gone (the walls have fallen).
local Shared = script.Parent.Parent.Parent
local Colossus = require(Shared.Colossus)
local GiantsConfig = require(Shared.Config.Modes.Giants)
local GiantsField = require(script.Parent.GiantsField)
local RealmConfig = require(Shared.Config.RealmConfig)
local WarSim = require(script.Parent.Parent.WarSim)

export type Phase = "Wake" | "March" | "Siege" | "Kneel" | "Sleep" | "Gone"
export type Spot = {
	X: number,
	Z: number,
	Radius: number,
	From: number, -- the ground shows it from here on
	At: number, -- it lands
	Look: string, -- a key of GiantsConfig.Colors
	Golems: number,
	Squads: number,
	Walls: number,
}
export type Act = { Move: string, Side: Colossus.Side?, X: number?, Z: number?, Began: number }
export type Wall = { Realm: string, Body: number, X: number, Z: number, Side: number, Fallen: boolean }
export type Fight = {
	War: WarSim.War,
	Id: string, -- a key of GiantsConfig.Giants
	Field: GiantsField.Field,
	Giant: GiantsConfig.Giant,
	Side: number,
	Body: number,
	Players: number,
	Phase: Phase,
	Since: number, -- the war's clock when it began
	Before: Phase, -- what goes on after he knelt
	Wall: Wall, -- of the castle
	Turn: number, -- as WarSim: atan2(-dx, -dz)
	Moving: boolean,
	Act: Act?,
	Spots: { Spot },
	NextBlow: number,
	NextPower: number,
	Knelt: number,
	NextFresh: number, -- squads for the golems
	Fresh: number, -- how many times they came
	Health: number, -- at the end of the last step
	Told: { [string]: boolean },
	Over: boolean,
}
-- What the server says aloud and shows: { Kind, ... }
export type Note = { Kind: string, Realm: string?, Text: string?, Tone: string? }

local RULES = GiantsConfig
local GiantsSim = {}

local function far(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

local function between(war: WarSim.War, pair: { number }): number
	return pair[1] + (pair[2] - pair[1]) * war.Random()
end

local function towards(x: number, z: number, toX: number, toZ: number): number
	return math.atan2(-(toX - x), -(toZ - z))
end

local function apartTurns(a: number, b: number): number
	return (b - a + math.pi) % (2 * math.pi) - math.pi
end

-- The most he can take, for so many players
function GiantsSim.HealthFor(players: number): number
	return RULES.Health * (1 + RULES.PerPlayer * (math.max(1, players) - 1))
end

function GiantsSim.New(war: WarSim.War, id: string, players: number, field: GiantsField.Field): Fight
	local giant = RULES.Giants[id]
	assert(giant, `no such giant: {id}`)
	local castle = field.Castle
	assert(castle, "he needs a castle to walk at")
	local wakeX, wakeZ = GiantsField.WakeOf(field)
	local side = WarSim.WildId(war)
	WarSim.AddSide(war, side, { Name = giant.Name, Team = RULES.Giant, Color = "Dark" })
	local health = GiantsSim.HealthFor(players)
	local body = WarSim.AddBody(war, {
		Side = side,
		Kind = "Giant",
		Name = giant.Name,
		X = wakeX,
		Z = wakeZ,
		Radius = RULES.Radius * giant.Scale,
		Health = health,
	})
	assert(body, "no room for a giant")
	body.Safe = true

	local realm = RealmConfig.Realms[giant.Realm]
	local own = WarSim.WildId(war)
	WarSim.AddSide(war, own, { Name = realm.Name, Team = RULES.Players, Color = "Gold" })
	local wall = WarSim.AddBody(war, {
		Side = own,
		Kind = "Walls",
		Name = realm.Name,
		X = castle.X,
		Z = castle.Z,
		Radius = castle.Radius,
		Health = RULES.Walls.Health,
	})
	assert(wall, "no room for a castle")

	local fight: Fight = {
		War = war,
		Id = id,
		Field = field,
		Giant = giant,
		Side = side,
		Body = body.Id,
		Players = players,
		Phase = "Wake",
		Since = war.Clock,
		Before = "March",
		Wall = { Realm = giant.Realm, Body = wall.Id, X = castle.X, Z = castle.Z, Side = own, Fallen = false },
		Turn = towards(wakeX, wakeZ, castle.X, castle.Z),
		Moving = false,
		Act = nil,
		Spots = {},
		NextBlow = 0,
		NextPower = 0,
		Knelt = 0,
		NextFresh = 0,
		Fresh = 0,
		Health = health,
		Told = {},
		Over = false,
	}
	return fight
end

-- Somebody came or went: he is as tired as before, but there is more or less of him
function GiantsSim.SetPlayers(fight: Fight, players: number)
	local body = fight.War.Bodies[fight.Body]
	if body == nil or players == fight.Players then
		return
	end
	fight.Players = players
	local share = body.Health / body.Most
	body.Most = GiantsSim.HealthFor(players)
	body.Health = share * body.Most
	fight.Health = body.Health
end

local function enter(fight: Fight, phase: Phase)
	fight.Phase, fight.Since = phase, fight.War.Clock
	fight.Moving = false
end

-- The kind of squad a kingdom has
function GiantsSim.KindOf(war: WarSim.War, realm: string): string?
	for id, kind in war.Kinds do
		if kind.Realm == realm then
			return id
		end
	end
	return nil
end

-- Squads of the kingdom he goes for: its own before the gate, and some for every player
local function callUp(fight: Fight, notes: { Note })
	local war, wall, castle = fight.War, fight.Wall, fight.Field.Castle
	local kind = GiantsSim.KindOf(war, wall.Realm)
	table.insert(notes, { Kind = "Comes", Realm = wall.Realm })
	if kind == nil or castle == nil then
		return
	end
	local gx, gz = castle.GateX, castle.GateZ
	for index = 1, RULES.Militia do
		local squad = WarSim.AddSquad(war, wall.Side, kind, gx, gz + index * 14)
		if squad then
			WarSim.Order(war, wall.Side, { squad.Id }, { Do = "Defend", Body = wall.Body })
		end
	end
	local golems: { number } = {}
	for _, body in war.Bodies do
		if body.Kind == "Golem" then
			table.insert(golems, body.Side)
		end
	end
	table.sort(golems)
	for index, side in golems do
		for more = 1, RULES.Gift do
			WarSim.AddSquad(war, side, kind, gx - more * 16, gz - index * 14)
		end
	end
end

-- One more squad gets ready in every golem that stands
local function refresh(fight: Fight, notes: { Note })
	local war, rules = fight.War, RULES.Fresh
	if war.Clock < fight.NextFresh then
		return
	end
	fight.NextFresh = war.Clock + rules.Every
	fight.Fresh += 1
	local kind = rules.Kinds[(fight.Fresh - 1) % #rules.Kinds + 1]
	for _, body in war.Bodies do
		local own = if body.Kind == "Golem" and not body.Down then war.Sides[body.Side] else nil
		if own and own.Troops and WarSim.CountTroops(war, body.Side) < rules.Most then
			own.Troops[kind] = (own.Troops[kind] or 0) + war.Kinds[kind].Men
			if not fight.Told.Fresh then
				fight.Told.Fresh = true
				table.insert(notes, {
					Kind = "Say",
					Text = "Fresh soldiers wait in your golem. Call them out!",
					Tone = "Good",
				})
			end
		end
	end
end

-- Squads run out of the rings they stand in
local function dodge(fight: Fight, dt: number)
	local war, field = fight.War, fight.Field
	for _, squad in war.Squads do
		local worst: Spot? = nil
		for _, one in fight.Spots do
			if
				one.Squads > 0
				and war.Clock >= one.From + RULES.Dodge.After
				and far(squad.X, squad.Z, one.X, one.Z) < one.Radius
				and (worst == nil or one.At < worst.At)
			then
				worst = one
			end
		end
		if worst == nil then
			continue
		end
		local dx, dz = squad.X - worst.X, squad.Z - worst.Z
		local long = math.sqrt(dx * dx + dz * dz)
		if long < 0.5 then
			dx, dz, long = math.cos(squad.Id), math.sin(squad.Id), 1 -- right in the middle: anywhere, but not all the same way
		end
		local step = war.Kinds[squad.Kind].Speed * RULES.Dodge.Speed * dt
		local x, z = squad.X + dx / long * step, squad.Z + dz / long * step
		if field.IsInside(x, z) then
			squad.X, squad.Z = x, z
		end
	end
end

-- Blows ---------------------------------------------------------------------------------------------------------------------

-- A point ahead of him: `ahead` studs, and `aside` to his right
local function before(fight: Fight, body: WarSim.Body, ahead: number, turn: number): (number, number)
	return body.X - math.sin(fight.Turn + turn) * ahead, body.Z - math.cos(fight.Turn + turn) * ahead
end

local function spot(fight: Fight, x: number, z: number, radius: number, at: number, look: string, harm: any)
	table.insert(fight.Spots, {
		X = math.round(x * 10) / 10,
		Z = math.round(z * 10) / 10,
		Radius = radius,
		From = fight.War.Clock,
		At = at,
		Look = look,
		Golems = harm.Golems,
		Squads = harm.Squads,
		Walls = harm.Walls,
	})
end

type Target = { X: number, Z: number, Wall: boolean, Weight: number }

local function targets(fight: Fight, body: WarSim.Body, reach: number): { Target }
	local list: { Target } = {}
	local squads, bodies = WarSim.Near(fight.War, body.X, body.Z, reach, RULES.Giant)
	for _, squad in squads do
		table.insert(list, { X = squad.X, Z = squad.Z, Wall = false, Weight = RULES.Likes.Squad })
	end
	for _, other in bodies do
		if other.Kind == "Golem" and not other.Down and not other.Safe then
			table.insert(list, { X = other.X, Z = other.Z, Wall = false, Weight = RULES.Likes.Golem })
		end
	end
	-- Always in the same order, whatever the tables' own is
	table.sort(list, function(a: Target, b: Target)
		return if a.X ~= b.X then a.X < b.X else a.Z < b.Z
	end)
	return list
end

local function pick(war: WarSim.War, list: { Target }): Target?
	local all = 0
	for _, one in list do
		all += one.Weight
	end
	local left = war.Random() * all
	for _, one in list do
		left -= one.Weight
		if left <= 0 then
			return one
		end
	end
	return list[#list]
end

-- Where the ground is as seen from him: for Colossus, in body units
local function seen(fight: Fight, body: WarSim.Body, x: number, z: number): Vector3
	local dx, dz = x - body.X, z - body.Z
	local sin, cos = math.sin(fight.Turn), math.cos(fight.Turn)
	local scale = fight.Giant.Scale
	return Vector3.new((dx * cos - dz * sin) / scale, 0, (dx * sin + dz * cos) / scale)
end

local function begin(fight: Fight, move: string, side: Colossus.Side?, x: number?, z: number?): number
	local began = fight.War.Clock + RULES.Lead
	fight.Act = { Move = move, Side = side, X = x, Z = z, Began = began }
	fight.NextBlow = began
		+ Colossus.Length({ Move = move })
		+ between(fight.War, if fight.Phase == "Siege" then RULES.PauseSiege else RULES.PauseMarch)
	return began + Colossus.LandsAt(move)
end

local function strike(fight: Fight, body: WarSim.Body, target: Target)
	local scale = fight.Giant.Scale
	local at = seen(fight, body, target.X, target.Z)
	local units = math.sqrt(at.X * at.X + at.Z * at.Z)
	local behind = at.Z > 0.2
	if not target.Wall and (units < 1.3 or behind) then
		local blow = RULES.Blows.Stomp
		local lands = begin(fight, "Stomp", if at.X < 0 then "Left" else "Right")
		spot(fight, body.X, body.Z, blow.Radius * scale, lands, "Blow", blow)
	elseif not target.Wall and units < 2.6 and fight.War.Random() < 0.4 then
		local blow = RULES.Blows.Sweep
		local lands = begin(fight, "Sweep", if at.X < 0 then "Left" else "Right")
		local x, z = before(fight, body, blow.Ahead * scale, 0)
		spot(fight, x, z, blow.Radius * scale, lands, "Blow", blow)
	else
		local blow = RULES.Blows.Slam
		local point, side = Colossus.Aim(at)
		local reach = math.sqrt(point.X * point.X + point.Z * point.Z) * scale
		local x, z = before(fight, body, reach, math.atan2(-point.X, -point.Z))
		local lands = begin(fight, "Slam", side :: Colossus.Side, x, z)
		spot(fight, x, z, blow.Radius * scale, lands, "Blow", blow)
	end
end

local function power(fight: Fight, body: WarSim.Body, near: { Target }, notes: { Note })
	local what, war = fight.Giant.Power, fight.War
	local target = pick(war, near) :: Target
	local turn = apartTurns(fight.Turn, towards(body.X, body.Z, target.X, target.Z))
	local ahead = math.clamp(turn, -Colossus.SlamAside, Colossus.SlamAside)
	local side: Colossus.Side = if ahead > 0 then "Left" else "Right"
	local ax, az = before(fight, body, 2 * fight.Giant.Scale, ahead)
	local lands = begin(fight, what.Move, side, ax, az)
	for index = 1, what.Spots do
		local x, z, radius = body.X, body.Z, what.Radius
		if what.Shape == "Rain" then
			-- The first ones on somebody, the others where they might run to
			local one = near[(index - 1) % #near + 1]
			local stray = if index <= #near then 0 else radius * between(war, { 1.6, 3 })
			local angle = war.Random() * math.pi * 2
			x, z = one.X + math.cos(angle) * stray, one.Z + math.sin(angle) * stray
		elseif what.Shape == "Line" then
			local out = fight.Giant.Scale + (what.Reach - fight.Giant.Scale) * index / what.Spots
			x, z = body.X - math.sin(fight.Turn + turn) * out, body.Z - math.cos(fight.Turn + turn) * out
		elseif what.Shape == "Ring" then
			local angle = index / what.Spots * math.pi * 2
			x, z = body.X + math.cos(angle) * (what.Reach - radius), body.Z + math.sin(angle) * (what.Reach - radius)
		else -- Fan: one, two, three ... beside each other
			local row = if index == 1 then 1 elseif index <= 3 then 2 else 3
			local place = if row == 1 then 0 elseif row == 2 then index - 2.5 else index - 5
			local out = what.Reach * row / 3
			radius *= 0.8 + 0.2 * row
			local aside = ahead + place * radius * 1.7 / out
			x, z = before(fight, body, out, aside)
		end
		spot(fight, x, z, radius, lands + (index - 1) * what.Later, what.Look, what)
	end
	fight.NextPower = war.Clock + between(war, RULES.PowerEvery)
	if not fight.Told.Power then
		fight.Told.Power = true
		table.insert(notes, { Kind = "Say", Text = what.Text, Tone = "Bad" })
	end
end

local function landSpots(fight: Fight)
	local war = fight.War
	for index = #fight.Spots, 1, -1 do
		local one = fight.Spots[index]
		if war.Clock < one.At then
			continue
		end
		table.remove(fight.Spots, index)
		if one.Squads > 0 then
			WarSim.Strike(war, fight.Side, one.X, one.Z, one.Radius, one.Squads, "Squads")
		end
		local _, bodies = WarSim.Near(war, one.X, one.Z, one.Radius, RULES.Giant)
		for _, body in bodies do
			if body.Down or body.Safe then
				continue
			end
			local harm = if body.Kind == "Walls" then one.Walls else one.Golems
			if body.Kind ~= "Walls" and far(body.X, body.Z, one.X, one.Z) > one.Radius + body.Radius * 0.35 then
				continue -- the golem's own middle counts, so that stepping out of the ring helps
			end
			WarSim.HurtBody(war, body.Id, harm, fight.Side)
		end
	end
end

-- The way ----------------------------------------------------------------------------------------------------------------------

-- How far from the middle of a kingdom he stops
function GiantsSim.StandOff(fight: Fight): number
	local castle = fight.Field.Castle
	return (if castle then castle.Radius else 0) + RULES.StandOff * fight.Giant.Scale
end

local function turnTo(fight: Fight, goal: number, dt: number): number
	local left = apartTurns(fight.Turn, goal)
	local most = RULES.TurnSpeed * dt
	fight.Turn = (fight.Turn + math.clamp(left, -most, most) + math.pi) % (2 * math.pi) - math.pi
	return math.abs(left)
end

local function isBusy(fight: Fight): boolean
	local act = fight.Act
	if act == nil then
		return false
	end
	if fight.War.Clock >= act.Began + Colossus.Length({ Move = act.Move }) then
		fight.Act = nil
		return false
	end
	return true
end

-- His fist sticks in the ground
local function isStuck(fight: Fight): boolean
	local act = fight.Act
	if act == nil or act.Move ~= "Slam" then
		return false
	end
	local since = fight.War.Clock - act.Began - Colossus.LandsAt("Slam")
	return since >= 0 and since <= Colossus.Moves.Slam.Hold
end

local function march(fight: Fight, body: WarSim.Body, dt: number): boolean
	local wall = fight.Wall
	if far(body.X, body.Z, wall.X, wall.Z) <= GiantsSim.StandOff(fight) then
		return true
	end
	local off = turnTo(fight, towards(body.X, body.Z, wall.X, wall.Z), dt)
	local pace = RULES.Speed * fight.Giant.Scale * math.max(0, math.cos(off))
	if fight.War.Clock - body.HurtAt < RULES.SlowedFor then
		pace *= RULES.SlowedShare
	end
	fight.Moving = pace > 0.5
	WarSim.MoveBody(
		fight.War,
		body.Id,
		body.X - math.sin(fight.Turn) * pace * dt,
		body.Z - math.cos(fight.Turn) * pace * dt
	)
	return false
end

-- A step -----------------------------------------------------------------------------------------------------------------------

-- Blows at him count for more while he kneels or his fist sticks. What the core took off him already is known from the last step.
local function weigh(fight: Fight, body: WarSim.Body)
	local lost = fight.Health - body.Health
	local times = if fight.Phase == "Kneel" then RULES.Kneel.Hurt elseif isStuck(fight) then RULES.StuckHurt else 1
	if lost > 0 and times > 1 and not body.Down then
		WarSim.HurtBody(fight.War, body.Id, lost * (times - 1))
	end
end

-- After WarSim.Step. `notes`: what there is to tell
function GiantsSim.Step(fight: Fight, dt: number): { Note }
	local notes: { Note } = {}
	local war = fight.War
	local body = war.Bodies[fight.Body]
	if fight.Over or body == nil then
		return notes
	end
	local now = war.Clock
	local since = now - fight.Since
	fight.Moving = false
	weigh(fight, body)
	landSpots(fight)

	if fight.Phase == "Sleep" or fight.Phase == "Gone" then
		if since >= RULES.LieSeconds then
			fight.Over = true
			table.insert(notes, { Kind = if fight.Phase == "Sleep" then "Won" else "Lost" })
		end
		return notes
	end
	if body.Down then
		enter(fight, "Sleep")
		fight.Act = nil
		table.clear(fight.Spots)
		table.insert(notes, { Kind = "Sleeps" })
		return notes
	end

	-- The walls gave way: nothing holds him any more
	local stones = war.Bodies[fight.Wall.Body]
	if stones == nil or stones.Down then
		fight.Wall.Fallen = true
		table.insert(notes, { Kind = "Falls", Realm = fight.Wall.Realm })
		enter(fight, "Gone")
		body.Safe = true
		fight.Act = nil
		table.clear(fight.Spots)
		return notes
	end

	if fight.Phase == "Wake" then
		if since >= RULES.WakeSeconds then
			body.Safe = false
			enter(fight, "March")
			fight.NextBlow, fight.NextPower = now + 5, now + 14
			fight.NextFresh = now + RULES.Fresh.Every
			callUp(fight, notes)
		end
		fight.Health = body.Health
		return notes
	end

	refresh(fight, notes)
	dodge(fight, dt)

	-- To his knees
	local mark = RULES.KneelsAt[fight.Knelt + 1]
	if mark and body.Health <= mark * body.Most and fight.Phase ~= "Kneel" then
		fight.Knelt += 1
		fight.Before = fight.Phase
		enter(fight, "Kneel")
		fight.Act = nil
		table.clear(fight.Spots) -- what he was about to do does not come any more
		table.insert(notes, { Kind = "Kneels" })
	elseif fight.Phase == "Kneel" then
		if since >= RULES.Kneel.Seconds then
			enter(fight, fight.Before)
			-- He gets up with a stomp that clears the ground round him
			local blow = RULES.Blows.Stomp
			local lands = begin(fight, "Stomp", "Right")
			spot(fight, body.X, body.Z, blow.Radius * fight.Giant.Scale, lands, "Blow", blow)
			table.insert(notes, { Kind = "GetsUp" })
		end
	elseif not isBusy(fight) then
		local near = targets(fight, body, RULES.NearUnits * fight.Giant.Scale)
		local wall = fight.Wall
		if fight.Phase == "Siege" then
			turnTo(fight, towards(body.X, body.Z, wall.X, wall.Z), dt)
		end
		if #near > 0 and now >= fight.NextPower then
			power(fight, body, near, notes)
		elseif now >= fight.NextBlow and (#near > 0 or fight.Phase == "Siege") then
			if fight.Phase == "Siege" then
				table.insert(near, { X = wall.X, Z = wall.Z, Wall = true, Weight = RULES.Likes.Wall })
			end
			strike(fight, body, pick(war, near) :: Target)
		elseif fight.Phase == "March" and march(fight, body, dt) then
			enter(fight, "Siege")
			fight.NextBlow = now + 1.5
			table.insert(notes, { Kind = "Reaches", Realm = wall.Realm })
		end
	end
	fight.Health = body.Health
	return notes
end

-- Coins for a player who was there
function GiantsSim.CoinsFor(fight: Fight): number
	if fight.Phase ~= "Sleep" then
		return RULES.Coins.Lost
	end
	return RULES.Coins.Won + if fight.Wall.Fallen then 0 else RULES.Coins.PerWall
end

-- What clients get. Times are the war's clock
export type View = {
	Giant: string,
	Body: number,
	Phase: Phase,
	Since: number,
	Turn: number,
	Act: Act?,
	Spots: { { number | string } }, -- x, z, radius, from, at, look
	Wall: { Realm: string, Body: number, X: number, Z: number, Fallen: boolean },
}

function GiantsSim.View(fight: Fight): View
	local spots, wall = {}, fight.Wall
	for index, one in fight.Spots do
		spots[index] = { one.X, one.Z, one.Radius, one.From, one.At, one.Look } :: { number | string }
	end
	return {
		Giant = fight.Id,
		Body = fight.Body,
		Phase = fight.Phase,
		Since = fight.Since,
		Turn = math.round(fight.Turn * 100) / 100,
		Act = if fight.Act then table.clone(fight.Act) else nil,
		Spots = spots,
		Wall = { Realm = wall.Realm, Body = wall.Body, X = wall.X, Z = wall.Z, Fallen = wall.Fallen },
	}
end

return table.freeze(GiantsSim)
