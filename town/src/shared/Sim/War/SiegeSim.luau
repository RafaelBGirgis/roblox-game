--!strict
-- The rules of the golem siege: one colossus, up to three siegers, five glowing stones. Pure: no Roblox, no clock of its own.
--
-- Two knees and two shoulders have to be broken, then the crown opens; with the crown it falls. A sieger is on the ground (his
-- golem walks by itself, Place tells where) or on the body, on one of the ways of Config/Modes/SiegeRoutes. The colossus does
-- one move at a time and always shows it first: Act has the time it began, and Shared/Colossus the lengths.
--
-- SiegeMind plays the colossus and SiegeCrew the empty places; both only call what a player can call.
local Shared = script.Parent.Parent.Parent
local Colossus = require(Shared.Colossus)
local CONFIG = require(Shared.Config.Modes.Siege)
local WAYS = require(Shared.Config.Modes.SiegeRoutes)

export type Side = "Left" | "Right"
export type Spot = { Way: number, Share: number } -- 0 at the way's From .. 1 at its To
export type Act = {
	Move: string,
	Began: number, -- on the siege's clock
	Side: Side?,
	X: number?, -- where it comes down
	Z: number?,
	Spot: Spot?, -- Swat
	Hold: number?,
	Landed: boolean,
}
export type Sieger = {
	Id: number,
	Name: string,
	Bot: boolean,
	X: number,
	Z: number,
	State: "Ground" | "Climb" | "Down" | "Out",
	Until: number, -- Down, Out: when it ends
	Safe: number, -- cannot be hit before this
	Spot: Spot?,
	Toward: string?, -- the node he climbs to
	Grip: number,
	Hearts: number,
	Held: boolean, -- holds on tight
	Hammering: boolean, -- goes on hitting as long as he can
	Swung: number, -- his last blow with the hammer
	Shouted: number,
	Damage: number, -- done to the stones, for the result
}
export type Giant = {
	X: number,
	Z: number,
	Turn: number, -- it looks along (-sin, -cos)
	Walked: number, -- units
	Pace: number,
	Goal: { X: number, Z: number }?, -- it turns to this, and goes there
	Act: Act?,
	Ready: number, -- it can begin its next move
	Player: number?, -- the sieger's id of who plays it, nil: SiegeMind does
	Stones: { [string]: number },
	Limp: { [string]: number }, -- Left, Right: since when
	Shook: number?, -- when it last shook itself
	Knelt: number?,
	Fell: number?,
}
export type Event = {
	Kind: string, -- Act, Landed, Hit, Fell, Out, Back, Hammer, Stone, Crown, RopeOut, Won, Lost, Shout
	Sieger: number?,
	Stone: string?,
	Rope: string?,
	Move: string?,
	Side: Side?,
	X: number?,
	Z: number?,
	Text: string?,
}
export type Siege = {
	Clock: number,
	Random: () -> number,
	Giant: Giant,
	Siegers: { [number]: Sieger },
	Falls: number, -- left
	Ropes: { [string]: boolean }, -- held; the server tells
	Squads: { { X: number, Z: number } }, -- soldiers around, for SiegeMind; the server tells
	Order: "Auto" | "Climb" | "Draw", -- for the computer players
	Events: { Event },
	Over: "Won" | "Lost" | nil,
}

local NONE: { Event } = table.freeze({}) :: any
local SCALE = CONFIG.Scale
local STEP = 0.1
local OTHER: { [Side]: Side } = { Left = "Right", Right = "Left" }

-- The ways at each node: { other end, way }
local AROUND: { [string]: { { To: string, Way: number } } } = {}
for name in CONFIG.Nodes do
	AROUND[name] = {}
end
for index, way in WAYS do
	table.insert(AROUND[way.From], { To = way.To, Way = index })
	table.insert(AROUND[way.To], { To = way.From, Way = index })
end

local SiegeSim = { Around = AROUND }

function SiegeSim.New(random: () -> number, falls: number?): Siege
	local stones = {}
	for id, stone in CONFIG.Stones do
		stones[id] = stone.Health
	end
	return {
		Clock = 0,
		Random = random,
		Giant = {
			X = CONFIG.Home.X,
			Z = CONFIG.Home.Z,
			Turn = 0,
			Walked = 0,
			Pace = 0,
			Ready = 3,
			Stones = stones,
			Limp = {},
		},
		Siegers = {},
		Falls = falls or CONFIG.Falls,
		Ropes = {},
		Squads = {},
		Order = "Auto",
		Events = {},
	}
end

local function say(siege: Siege, event: Event)
	table.insert(siege.Events, event)
end

function SiegeSim.AddSieger(siege: Siege, id: number, name: string, bot: boolean, x: number, z: number): Sieger
	local sieger: Sieger = {
		Id = id,
		Name = name,
		Bot = bot,
		X = x,
		Z = z,
		State = "Ground",
		Until = 0,
		Safe = siege.Clock + CONFIG.SafeFor,
		Grip = CONFIG.Grip,
		Hearts = CONFIG.Hearts,
		Held = false,
		Hammering = false,
		Swung = -10,
		Shouted = -100,
		Damage = 0,
	}
	siege.Siegers[id] = sieger
	return sieger
end

function SiegeSim.RemoveSieger(siege: Siege, id: number)
	siege.Siegers[id] = nil
end

-- Where things are ----------------------------------------------------------------------------------------------

-- A point of the ground as the colossus sees it: units, X to its right, Z behind it
function SiegeSim.ToBody(giant: Giant, x: number, z: number): (number, number)
	local dx, dz = (x - giant.X) / SCALE, (z - giant.Z) / SCALE
	local c, s = math.cos(giant.Turn), math.sin(giant.Turn)
	return dx * c - dz * s, dx * s + dz * c
end

function SiegeSim.ToWorld(giant: Giant, x: number, z: number): (number, number)
	local c, s = math.cos(giant.Turn), math.sin(giant.Turn)
	return giant.X + (x * c + z * s) * SCALE, giant.Z + (-x * s + z * c) * SCALE
end

local function far(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

-- The node a climber is at, if he is at one
function SiegeSim.NodeAt(spot: Spot): string?
	local way = WAYS[spot.Way]
	return if spot.Share <= 0.001 then way.From elseif spot.Share >= 0.999 then way.To else nil
end

function SiegeSim.NearNode(spot: Spot): string
	local way = WAYS[spot.Way]
	return if spot.Share < 0.5 then way.From else way.To
end

function SiegeSim.SpotOf(node: string): Spot
	local first = AROUND[node][1]
	return { Way = first.Way, Share = if WAYS[first.Way].From == node then 0 else 1 }
end

function SiegeSim.Height(spot: Spot): number
	local way = WAYS[spot.Way]
	local from, to = CONFIG.Nodes[way.From].Height, CONFIG.Nodes[way.To].Height
	return from + (to - from) * spot.Share
end

-- Units along the climb from one spot to another; far ones, more than a node apart, count as endless
function SiegeSim.Between(a: Spot, b: Spot): number
	local one, two = WAYS[a.Way], WAYS[b.Way]
	if a.Way == b.Way then
		return math.abs(a.Share - b.Share) * one.Length
	end
	local least = math.huge
	for _, nodeA in { one.From, one.To } do
		for _, nodeB in { two.From, two.To } do
			if nodeA == nodeB then
				local first = (if nodeA == one.From then a.Share else 1 - a.Share) * one.Length
				local second = (if nodeB == two.From then b.Share else 1 - b.Share) * two.Length
				least = math.min(least, first + second)
			end
		end
	end
	return least
end

-- The fist that is in the ground now
function SiegeSim.Stuck(siege: Siege): Side?
	local act = siege.Giant.Act
	if act and act.Move == "Slam" and act.Landed then
		local move = Colossus.Moves.Slam
		if siege.Clock < act.Began + move.WindUp + move.Strike + (act.Hold or move.Hold) then
			return act.Side
		end
	end
	return nil
end

function SiegeSim.HeldRopes(siege: Siege): number
	local count = 0
	for _, held in siege.Ropes do
		count += if held then 1 else 0
	end
	return count
end

function SiegeSim.Broken(siege: Siege): number
	local count = 0
	for _, health in siege.Giant.Stones do
		count += if health <= 0 then 1 else 0
	end
	return count
end

-- Whether a player is among the siegers
function SiegeSim.Led(siege: Siege): boolean
	for _, sieger in siege.Siegers do
		if not sieger.Bot then
			return true
		end
	end
	return false
end

-- Whether a stone can be hit now
function SiegeSim.Open(siege: Siege, stone: string): boolean
	return siege.Giant.Stones[stone] > 0 and SiegeSim.Broken(siege) >= CONFIG.Stones[stone].After
end

-- Where on the ground one takes hold of a node, in studs
local function holdAt(siege: Siege, node: string): (number, number)
	local giant = siege.Giant
	local act = giant.Act
	if CONFIG.Nodes[node].Grab == "Stuck" and act and act.X and act.Z then
		return act.X, act.Z
	end
	local side = if CONFIG.Nodes[node].Side == "Left" then -1 else 1
	return SiegeSim.ToWorld(giant, 0.62 * side, 0.55)
end

-- What somebody on the ground can take hold of from here; the nearest
function SiegeSim.CanGrab(siege: Siege, sieger: Sieger): string?
	if sieger.State ~= "Ground" or siege.Giant.Fell then
		return nil
	end
	local best, least = nil :: string?, CONFIG.GrabWithin :: number
	local stuck = SiegeSim.Stuck(siege)
	for name, node in CONFIG.Nodes do
		local open = node.Grab == "Always" and siege.Giant.Knelt == nil
			or node.Grab == "Kneels" and siege.Giant.Knelt ~= nil
			or node.Grab == "Stuck" and stuck == node.Side
		if open then
			local x, z = holdAt(siege, name)
			local reach = if node.Grab then CONFIG.GrabAlong[node.Grab] else nil
			if reach then
				-- A leg is long: before it, beside it and behind it, all the same
				local _, along = SiegeSim.ToBody(siege.Giant, sieger.X, sieger.Z)
				x, z = SiegeSim.ToWorld(
					siege.Giant,
					if node.Side == "Left" then -0.62 else 0.62,
					math.clamp(along, reach[1], reach[2])
				)
			end
			local away = far(x, z, sieger.X, sieger.Z)
			if away < least then
				best, least = name, away
			end
		end
	end
	return best
end

SiegeSim.HoldAt = holdAt

-- Where siegers begin, and come back to: out of reach, side by side
function SiegeSim.Camp(id: number): (number, number)
	local turn = (id % 5 - 2) * 0.16
	return CONFIG.Home.X + math.sin(turn) * CONFIG.Camp, CONFIG.Home.Z - math.cos(turn) * CONFIG.Camp
end

-- What a sieger can do ------------------------------------------------------------------------------------------

-- Where his golem walked to; only counts while it walks
function SiegeSim.Place(siege: Siege, id: number, x: number, z: number)
	local sieger = siege.Siegers[id]
	if sieger and (sieger.State == "Ground" or sieger.State == "Down") then
		sieger.X, sieger.Z = x, z
	end
end

function SiegeSim.Grab(siege: Siege, id: number): boolean
	local sieger = siege.Siegers[id]
	local node = sieger and SiegeSim.CanGrab(siege, sieger)
	if not sieger or not node then
		return false
	end
	sieger.State = "Climb"
	sieger.Spot = SiegeSim.SpotOf(node)
	sieger.Toward = nil
	sieger.Held = false
	return true
end

-- Climb to a node beside him; nil: stay, or take the last step
function SiegeSim.Go(siege: Siege, id: number, node: string?): boolean
	local sieger = siege.Siegers[id]
	local spot = sieger and sieger.Spot
	if not sieger or sieger.State ~= "Climb" or not spot then
		return false
	end
	if node == nil then
		-- Let go a hair before a hold: he takes that last step by himself, or he could neither rest nor hammer there
		local near = SiegeSim.NearNode(spot)
		local left = SiegeSim.Between(spot, SiegeSim.SpotOf(near))
		sieger.Toward = if sieger.Toward == near and left < CONFIG.LastStep then near else nil
		return true
	end
	local at = SiegeSim.NodeAt(spot)
	if at then
		for _, next in AROUND[at] do
			if next.To == node then
				sieger.Spot = { Way = next.Way, Share = if WAYS[next.Way].From == at then 0 else 1 }
				sieger.Toward = node
				sieger.Held = false
				return true
			end
		end
		return false
	end
	local way = WAYS[spot.Way]
	if node ~= way.From and node ~= way.To then
		return false
	end
	sieger.Toward = node
	sieger.Held = false
	return true
end

function SiegeSim.Hold(siege: Siege, id: number, on: boolean)
	local sieger = siege.Siegers[id]
	if sieger and sieger.State == "Climb" then
		sieger.Held = on
	end
end

local function fall(siege: Siege, sieger: Sieger, hit: boolean)
	local spot = sieger.Spot
	local high = if spot then SiegeSim.Height(spot) else 0
	if siege.Giant.Knelt then
		high -= 0.9
	end
	if sieger.State == "Climb" then
		-- He comes down behind it, or before it when he was on an arm
		local node = CONFIG.Nodes[SiegeSim.NearNode(spot :: Spot)]
		local side = if node.Side == "Left" then -1 elseif node.Side == "Right" then 1 else 0
		sieger.X, sieger.Z = SiegeSim.ToWorld(siege.Giant, side * 0.9, 1.7)
	end
	sieger.Spot, sieger.Toward, sieger.Held, sieger.Hammering = nil, nil, false, false
	sieger.Grip = CONFIG.Grip
	if hit or high > CONFIG.HighFall then
		sieger.Hearts -= 1
	end
	if sieger.Hearts <= 0 then
		-- With a player among them, computer players are carried away for free: nobody loses by his helpers
		if not (sieger.Bot and SiegeSim.Led(siege)) then
			siege.Falls -= 1
		end
		sieger.State = "Out"
		sieger.Until = siege.Clock + CONFIG.OutFor
		say(siege, { Kind = "Out", Sieger = sieger.Id, X = sieger.X, Z = sieger.Z })
		sieger.X, sieger.Z = SiegeSim.Camp(sieger.Id)
	else
		sieger.State = "Down"
		sieger.Until = siege.Clock + CONFIG.DownFor
		say(siege, { Kind = if hit then "Hit" else "Fell", Sieger = sieger.Id, X = sieger.X, Z = sieger.Z })
	end
end

-- Climbs down on purpose: costs nothing low on a leg, and a heart from high up like any fall
function SiegeSim.LetGo(siege: Siege, id: number): boolean
	local sieger = siege.Siegers[id]
	local spot = sieger and sieger.Spot
	if not sieger or sieger.State ~= "Climb" or not spot then
		return false
	end
	if SiegeSim.Height(spot) <= CONFIG.HighFall then
		sieger.X, sieger.Z = SiegeSim.ToWorld(siege.Giant, 0, 1.4)
		sieger.State, sieger.Spot, sieger.Toward, sieger.Held = "Ground", nil, nil, false
		sieger.Grip = CONFIG.Grip
	else
		fall(siege, sieger, false)
	end
	return true
end

-- The stone he could hit where he is
function SiegeSim.StoneAt(siege: Siege, sieger: Sieger): string?
	local node = if sieger.Spot then SiegeSim.NodeAt(sieger.Spot) else nil
	local stone = if node then CONFIG.Nodes[node].Stone else nil
	return if stone and SiegeSim.Open(siege, stone) then stone else nil
end

function SiegeSim.Hammer(siege: Siege, id: number): boolean
	local sieger = siege.Siegers[id]
	if not sieger or sieger.State ~= "Climb" or siege.Clock - sieger.Swung < CONFIG.HammerEvery - 1e-6 then
		return false
	end
	local stone = SiegeSim.StoneAt(siege, sieger)
	if not stone then
		return false
	end
	local giant = siege.Giant
	sieger.Swung, sieger.Held, sieger.Toward = siege.Clock, false, nil
	sieger.Grip -= CONFIG.GripHammer
	local damage = math.min(giant.Stones[stone], CONFIG.HammerDamage * (if sieger.Bot then CONFIG.BotDamage else 1))
	giant.Stones[stone] -= damage
	sieger.Damage += damage
	say(siege, { Kind = "Hammer", Sieger = id, Stone = stone })
	if giant.Stones[stone] > 0 then
		return true
	end
	giant.Stones[stone] = 0
	say(siege, { Kind = "Stone", Sieger = id, Stone = stone })
	if stone == "Crown" then
		giant.Fell, giant.Act = siege.Clock, nil
		siege.Over = "Won"
		say(siege, { Kind = "Won", Sieger = id })
		return true
	end
	if stone == "ShoulderL" or stone == "ShoulderR" then
		giant.Limp[if stone == "ShoulderL" then "Left" else "Right"] = siege.Clock
	elseif giant.Stones.KneeL <= 0 and giant.Stones.KneeR <= 0 then
		giant.Knelt = siege.Clock
	end
	giant.Act = { Move = "Stagger", Began = siege.Clock, Landed = true }
	giant.Ready = siege.Clock + CONFIG.KneelSpare
	if SiegeSim.Broken(siege) == CONFIG.Stones.Crown.After then
		say(siege, { Kind = "Crown" })
	end
	return true
end

-- Goes on hammering until told otherwise
function SiegeSim.KeepHammering(siege: Siege, id: number, on: boolean)
	local sieger = siege.Siegers[id]
	if sieger and sieger.State == "Climb" then
		sieger.Hammering = on
	end
end

-- Calls the colossus to himself
function SiegeSim.Shout(siege: Siege, id: number): boolean
	local sieger = siege.Siegers[id]
	if not sieger or sieger.State ~= "Ground" or siege.Clock - sieger.Shouted < CONFIG.ShoutEvery then
		return false
	end
	sieger.Shouted = siege.Clock
	say(siege, { Kind = "Shout", Sieger = id, X = sieger.X, Z = sieger.Z })
	return true
end

-- What the colossus can do --------------------------------------------------------------------------------------

function SiegeSim.Free(siege: Siege): boolean
	local giant = siege.Giant
	return giant.Act == nil and siege.Clock >= giant.Ready and giant.Fell == nil
end

local function begin(siege: Siege, act: Act): boolean
	siege.Giant.Act = act
	siege.Giant.Goal = nil
	say(siege, { Kind = "Act", Move = act.Move, Side = act.Side, X = act.X, Z = act.Z })
	return true
end

local function hangs(giant: Giant, side: Side): boolean
	return giant.Limp[side] ~= nil
end

-- A fist on a point of the ground, or on the nearest one it reaches. The arm on that side, or the other if that one hangs.
function SiegeSim.Slam(siege: Siege, x: number, z: number): boolean
	local giant = siege.Giant
	if not SiegeSim.Free(siege) or (hangs(giant, "Left") and hangs(giant, "Right")) then
		return false
	end
	local bx, bz = SiegeSim.ToBody(giant, x, z)
	local angle = math.clamp(math.atan2(-bx, -bz), -Colossus.SlamAside, Colossus.SlamAside)
	local side: Side = if angle > 0 then "Left" else "Right"
	if hangs(giant, side) then
		side = OTHER[side]
		-- Across its body it gets less far around
		angle = math.clamp(angle, -0.45, 0.45)
	end
	local away = math.clamp(math.sqrt(bx * bx + bz * bz), Colossus.ReachLeast, Colossus.ReachMost)
	local px, pz = SiegeSim.ToWorld(giant, -math.sin(angle) * away, -math.cos(angle) * away)
	return begin(siege, {
		Move = "Slam",
		Began = siege.Clock,
		Side = side,
		X = px,
		Z = pz,
		Hold = CONFIG.StuckFor + CONFIG.StuckPerRope * SiegeSim.HeldRopes(siege),
		Landed = false,
	})
end

function SiegeSim.Stomp(siege: Siege, x: number, z: number): boolean
	local giant = siege.Giant
	if not SiegeSim.Free(siege) or giant.Knelt then
		return false
	end
	local bx = SiegeSim.ToBody(giant, x, z)
	local side: Side = if bx < 0 then "Left" else "Right"
	local px, pz = SiegeSim.ToWorld(giant, if side == "Left" then -0.62 else 0.62, 0)
	return begin(siege, { Move = "Stomp", Began = siege.Clock, Side = side, X = px, Z = pz, Landed = false })
end

function SiegeSim.Shake(siege: Siege): boolean
	if SiegeSim.Free(siege) and begin(siege, { Move = "Shake", Began = siege.Clock, Landed = false }) then
		siege.Giant.Shook = siege.Clock
		return true
	end
	return false
end

-- Does nobody any harm: all it has left for those on the ground when both arms hang
function SiegeSim.Roar(siege: Siege): boolean
	return SiegeSim.Free(siege) and begin(siege, { Move = "Roar", Began = siege.Clock, Landed = false })
end

-- The hand that can get at a spot of its own body
function SiegeSim.SwatHand(siege: Siege, spot: Spot): Side?
	local node = CONFIG.Nodes[SiegeSim.NearNode(spot)]
	local limp = siege.Giant.Limp
	if not node.Swat then
		return nil
	end
	local other: Side = if node.Side == "Left" then "Right" else "Left"
	if node.Height > 2 and node.Side then
		-- No hand gets to its own arm
		local hurt: number? = limp[other]
		return if hurt == nil then other else nil
	end
	local own: Side = node.Side or "Right"
	local ownHurt: number?, otherHurt: number? = limp[own], limp[other]
	if ownHurt == nil then
		return own
	end
	return if otherHurt == nil then other else nil
end

function SiegeSim.Swat(siege: Siege, id: number): boolean
	local sieger = siege.Siegers[id]
	local spot = sieger and sieger.Spot
	if not SiegeSim.Free(siege) or not spot then
		return false
	end
	local side = SiegeSim.SwatHand(siege, spot)
	if not side then
		return false
	end
	return begin(siege, {
		Move = "Swat",
		Began = siege.Clock,
		Side = side,
		Spot = { Way = spot.Way, Share = spot.Share },
		Landed = false,
	})
end

function SiegeSim.Face(siege: Siege, x: number, z: number)
	siege.Giant.Goal = { X = x, Z = z }
end

-- Time ------------------------------------------------------------------------------------------------------------

local function land(siege: Siege, act: Act)
	local giant = siege.Giant
	act.Landed = true
	say(siege, { Kind = "Landed", Move = act.Move, Side = act.Side, X = act.X, Z = act.Z })
	local reach = if act.Move == "Slam" then CONFIG.SlamRadius elseif act.Move == "Stomp" then CONFIG.StompRadius else 0
	local x, z = act.X, act.Z
	if reach > 0 and x and z then
		for _, rope in CONFIG.Ropes do
			local rx, rz = CONFIG.Home.X + rope.X, CONFIG.Home.Z + rope.Z
			if siege.Ropes[rope.Id] and far(rx, rz, x, z) < reach then
				siege.Ropes[rope.Id] = false
				say(siege, { Kind = "RopeOut", Rope = rope.Id })
			end
		end
	end
	for _, sieger in siege.Siegers do
		local spot = sieger.Spot
		if siege.Clock < sieger.Safe then
			continue
		end
		if sieger.State == "Ground" and x and z and reach > 0 then
			if far(sieger.X, sieger.Z, x, z) < reach then
				fall(siege, sieger, true)
			end
		elseif sieger.State == "Climb" and spot then
			local node = CONFIG.Nodes[SiegeSim.NearNode(spot)]
			if act.Move == "Swat" and act.Spot and SiegeSim.Between(spot, act.Spot) < CONFIG.SwatReach then
				fall(siege, sieger, true)
			elseif
				act.Move == "Slam"
				and node.Side == act.Side
				and node.Height > 1.2
				and node.Height < 3
				and node.Grab ~= "Kneels"
			then
				sieger.Grip -= if sieger.Held then CONFIG.GripSlam / 4 else CONFIG.GripSlam
			end
		end
	end
	if act.Move == "Slam" and giant.Knelt == nil then
		giant.Pace = 0
	end
end

local function stepGiant(siege: Siege, dt: number)
	local giant = siege.Giant
	giant.Pace = math.max(0, giant.Pace - dt * 2)
	if giant.Fell then
		return
	end
	local act = giant.Act
	if act then
		local move = Colossus.Moves[act.Move]
		local since = siege.Clock - act.Began
		if not act.Landed and since >= move.WindUp + move.Strike then
			land(siege, act)
		end
		if since >= move.WindUp + move.Strike + (act.Hold or move.Hold) + move.Recover then
			giant.Act = nil
			local least, most = CONFIG.Rest[1], CONFIG.Rest[2]
			local rest = (least + (most - least) * siege.Random()) * (1 - CONFIG.RestLess * SiegeSim.Broken(siege))
			giant.Ready = math.max(giant.Ready, siege.Clock + (if giant.Player then CONFIG.RestAsPlayer else rest))
		end
		return
	end
	local goal = giant.Goal
	if not goal then
		return
	end
	local bx, bz = SiegeSim.ToBody(giant, goal.X, goal.Z)
	local angle = math.atan2(-bx, -bz)
	local most = CONFIG.TurnSpeed * dt * (if giant.Knelt then 0.6 else 1)
	giant.Turn = (giant.Turn + math.clamp(angle, -most, most)) % (math.pi * 2)
	local away = math.sqrt(bx * bx + bz * bz)
	if giant.Knelt == nil and away > Colossus.ReachMost and math.abs(angle) < 0.5 then
		local step = CONFIG.Pace * dt
		local x, z = giant.X - math.sin(giant.Turn) * step, giant.Z - math.cos(giant.Turn) * step
		if far(x, z, CONFIG.Home.X, CONFIG.Home.Z) <= CONFIG.Leash then
			giant.X, giant.Z = x, z
			giant.Walked += step / SCALE
			giant.Pace = math.min(1, giant.Pace + dt * 3)
		end
	end
end

-- 0 .. 1: how wildly it shakes itself now
function SiegeSim.Shaking(siege: Siege): boolean
	local act = siege.Giant.Act
	if not act or act.Move ~= "Shake" then
		return false
	end
	local move = Colossus.Moves.Shake
	local since = siege.Clock - act.Began
	return since >= move.WindUp and since < move.WindUp + move.Strike + move.Hold
end

local function stepSieger(siege: Siege, sieger: Sieger, dt: number)
	if sieger.State == "Down" or sieger.State == "Out" then
		if siege.Clock >= sieger.Until then
			if sieger.State == "Out" then
				sieger.Hearts = CONFIG.Hearts
				say(siege, { Kind = "Back", Sieger = sieger.Id })
			end
			sieger.State = "Ground"
			sieger.Safe = siege.Clock + CONFIG.SafeFor
		end
		return
	end
	local spot = sieger.Spot
	if sieger.State ~= "Climb" or not spot then
		return
	end
	local shaking = SiegeSim.Shaking(siege)
	local toward = sieger.Toward
	if toward and not sieger.Held then
		local way = WAYS[spot.Way]
		local step = CONFIG.Climb * dt / way.Length
		spot.Share = math.clamp(spot.Share + (if toward == way.To then step else -step), 0, 1)
		sieger.Grip -= CONFIG.GripMoving * dt
		if SiegeSim.NodeAt(spot) == toward then
			spot.Share = if toward == way.To then 1 else 0
			sieger.Toward = nil
		end
	end
	if shaking then
		local weaker = 1 - CONFIG.GripPerRope * SiegeSim.HeldRopes(siege)
		sieger.Grip -= (if sieger.Held then CONFIG.GripShakeHeld else CONFIG.GripShake) * weaker * dt
	elseif sieger.Toward == nil then
		local node = SiegeSim.NodeAt(spot)
		if node and CONFIG.Nodes[node].Ledge then
			sieger.Grip = math.min(CONFIG.Grip, sieger.Grip + CONFIG.GripLedge * dt)
		else
			sieger.Grip -= CONFIG.GripStill * dt
		end
	end
	if sieger.Grip <= 0 then
		fall(siege, sieger, false)
	elseif sieger.Hammering and sieger.Toward == nil and not sieger.Held then
		SiegeSim.Hammer(siege, sieger.Id)
	end
end

-- For the clients, five times a second: plain numbers and strings, and no empty places in lists
export type Shown = {
	Id: number,
	Name: string,
	Bot: boolean,
	X: number,
	Z: number,
	State: string,
	Way: number?,
	Share: number?,
	Toward: string?,
	Grip: number,
	Hearts: number,
	Held: boolean,
	Hammering: boolean,
	Swung: number,
	Shouted: number,
}
export type Packed = {
	Clock: number,
	Giant: Giant,
	Siegers: { Shown },
	Falls: number,
	Ropes: number,
	Order: string,
	Over: string?,
	Stuck: string?,
}

function SiegeSim.Pack(siege: Siege): Packed
	local list: { Shown } = {}
	for _, sieger in siege.Siegers do
		local spot = sieger.Spot
		table.insert(list, {
			Id = sieger.Id,
			Name = sieger.Name,
			Bot = sieger.Bot,
			X = sieger.X,
			Z = sieger.Z,
			State = sieger.State,
			Way = if spot then spot.Way else nil,
			Share = if spot then spot.Share else nil,
			Toward = sieger.Toward,
			Grip = sieger.Grip,
			Hearts = sieger.Hearts,
			Held = sieger.Held,
			Hammering = sieger.Hammering or siege.Clock - sieger.Swung < CONFIG.HammerEvery,
			Swung = sieger.Swung,
			Shouted = sieger.Shouted,
		})
	end
	table.sort(list, function(a: Shown, b: Shown)
		return a.Id > b.Id
	end)
	return {
		Clock = siege.Clock,
		Giant = siege.Giant,
		Siegers = list,
		Falls = siege.Falls,
		Ropes = SiegeSim.HeldRopes(siege),
		Order = siege.Order,
		Over = siege.Over,
		Stuck = SiegeSim.Stuck(siege),
	}
end

-- `think` is called before every small step: SiegeMind and SiegeCrew play in it
function SiegeSim.Step(siege: Siege, dt: number, think: ((siege: Siege, dt: number) -> ())?): { Event }
	if siege.Over then
		siege.Clock += dt
		return NONE
	end
	siege.Events = {}
	local left = dt
	while left > 1e-6 and siege.Over == nil do
		local step = math.min(STEP, left)
		left -= step
		siege.Clock += step
		if think then
			think(siege, step)
		end
		if siege.Over then
			break
		end
		stepGiant(siege, step)
		for _, sieger in siege.Siegers do
			stepSieger(siege, sieger, step)
		end
		if siege.Falls <= 0 then
			siege.Over = "Lost"
			say(siege, { Kind = "Lost", Text = "Falls" })
		elseif siege.Clock >= CONFIG.Seconds then
			siege.Over = "Lost"
			say(siege, { Kind = "Lost", Text = "Time" })
		end
	end
	return siege.Events
end

return SiegeSim
