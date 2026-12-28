--!strict
-- The caravan war (CARAVANS.md). Each side sends convoys from its depot to a market and back; what comes home, and what is picked
-- up from broken wagons, counts. Pure rules about roads and gold: who is on the field is told to Step, and all fighting is
-- WarSim's, where each wagon is a body. When one falls, the mode calls Break.
local Shared = script.Parent.Parent.Parent
local CaravansConfig = require(Shared.Config.Modes.Caravans)
local RealmConfig = require(Shared.Config.RealmConfig)
local TradeRoute = require(Shared.World.TradeRoute)

export type Side = {
	Id: number, -- of the war's side
	Name: string,
	X: number, -- its depot
	Z: number,
	Markets: { string },
	Gold: number,
	Raided: number, -- gold taken from others, part of Gold
	Lost: number, -- wagons
	ReadyAt: number, -- no convoy sets out before
}
export type Wagon = { Id: number, Gold: number } -- Gold: when it comes home
export type Leg = "Out" | "Market" | "Home"
export type Convoy = {
	Id: number,
	Side: number,
	Realm: string,
	Leg: Leg,
	Studs: number, -- of the first wagon from the market's gate
	Wagons: { Wagon }, -- the first one walks ahead
	Wait: number, -- seconds left at the market
	HeldUntil: number,
	Pace: number, -- studs a second now
}
export type Sack = {
	Id: number,
	X: number,
	Z: number,
	Gold: number,
	From: number,
	Until: number,
	Taker: number?,
	Taken: number, -- seconds the taker has stood there
}
export type Unit = { Id: number, Side: number, X: number, Z: number, Golem: boolean? }
-- "Sent", "Held" (a convoy is stopped), "Sold" (at the market), "Home" (Gold), "Broken" (Side did it, From lost it), "Taken" (a
-- sack: Side took it, From lost it), "Over" (Side won; nil when nobody did)
export type Event = {
	Kind: string,
	Side: number?,
	From: number?,
	Convoy: number?,
	Gold: number?,
	X: number?,
	Z: number?,
}
export type State = {
	Clock: number,
	Over: boolean,
	Winner: number?,
	Sides: { Side },
	Convoys: { Convoy },
	Sacks: { Sack },
	NextId: number,
}
-- What the captain wants of a squad: go to X, Z, or for this wagon
export type Wish = { Squad: number, X: number, Z: number, Attack: number?, Guard: number? }

local Caravans = {}

local function apart(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

function Caravans.New(): State
	return { Clock = 0, Over = false, Winner = nil, Sides = {}, Convoys = {}, Sacks = {}, NextId = 1 }
end

function Caravans.Side(state: State, id: number): Side?
	for _, side in state.Sides do
		if side.Id == id then
			return side
		end
	end
	return nil
end

function Caravans.Join(state: State, id: number, name: string, x: number, z: number, markets: { string }): Side
	local side: Side = {
		Id = id,
		Name = name,
		X = x,
		Z = z,
		Markets = markets,
		Gold = 0,
		Raided = 0,
		Lost = 0,
		ReadyAt = state.Clock,
	}
	table.insert(state.Sides, side)
	return side
end

function Caravans.JoinComputer(state: State, id: number): Side
	local computer = CaravansConfig.Computer
	local gate = RealmConfig.Realms[computer.Home].Gate
	return Caravans.Join(state, id, computer.Name, gate[1], gate[2], computer.Markets)
end

-- Its wagons go with it; the sacks stay.
function Caravans.Leave(state: State, id: number)
	for index = #state.Convoys, 1, -1 do
		if state.Convoys[index].Side == id then
			table.remove(state.Convoys, index)
		end
	end
	for index, side in state.Sides do
		if side.Id == id then
			table.remove(state.Sides, index)
			break
		end
	end
end

-- The way between a depot and a market. The same few are asked for all the time.
local routes: { [string]: TradeRoute.Route } = {}
function Caravans.Route(x: number, z: number, realm: string): TradeRoute.Route
	local key = `{realm} {x} {z}`
	local route = routes[key]
	if route == nil then
		route = TradeRoute.Find(realm, x, z)
		routes[key] = route
	end
	return route
end

-- When a war is over: in the next the depots are elsewhere
function Caravans.Forget()
	table.clear(routes)
end

local function routeOf(side: Side, realm: string): TradeRoute.Route
	return Caravans.Route(side.X, side.Z, realm)
end

-- Gold on one wagon that comes home from there
function Caravans.Worth(side: Side, realm: string): number
	local length = routeOf(side, realm).Length
	return math.floor(length * (CaravansConfig.PerStud + length * CaravansConfig.PerStudFar) + 0.5)
end

-- Seconds until a convoy to this market would be home, if nobody stops it
function Caravans.Seconds(side: Side, realm: string): number
	return routeOf(side, realm).Length / CaravansConfig.Pace * 2 + CaravansConfig.MarketSeconds
end

function Caravans.CountOf(state: State, id: number): number
	local count = 0
	for _, convoy in state.Convoys do
		if convoy.Side == id then
			count += 1
		end
	end
	return count
end

-- Why this side can send no convoy now; nil when it can
function Caravans.Refusal(state: State, id: number): string?
	local side = Caravans.Side(state, id)
	if side == nil or state.Over then
		return "There is no caravan war now."
	elseif Caravans.CountOf(state, id) >= CaravansConfig.Convoys then
		return "All your convoys are on the road."
	elseif state.Clock < side.ReadyAt then
		return "The next wagons are still loading."
	end
	return nil
end

function Caravans.Send(state: State, id: number, realm: string): (Convoy?, string?)
	local refusal = Caravans.Refusal(state, id)
	if refusal then
		return nil, refusal
	end
	local side = Caravans.Side(state, id) :: Side
	if table.find(side.Markets, realm) == nil then
		return nil, "Your wagons can't go there."
	end
	local worth = Caravans.Worth(side, realm)
	local wagons: { Wagon } = {}
	for index = 1, CaravansConfig.Wagons do
		wagons[index] = { Id = state.NextId + index, Gold = worth }
	end
	local convoy: Convoy = {
		Id = state.NextId,
		Side = id,
		Realm = realm,
		Leg = "Out",
		Studs = routeOf(side, realm).Length,
		Wagons = wagons,
		Wait = 0,
		HeldUntil = 0,
		Pace = CaravansConfig.Pace,
	}
	state.NextId += CaravansConfig.Wagons + 1
	side.ReadyAt = state.Clock + CaravansConfig.LoadSeconds
	table.insert(state.Convoys, convoy)
	return convoy, nil
end

-- Studs from the gate of a wagon in the row
function Caravans.StudsOf(leg: Leg, first: number, index: number, length: number): number
	local behind = (index - 1) * CaravansConfig.Gap
	return math.clamp(first + (if leg == "Out" then behind else -behind), 0, length)
end

function Caravans.PlaceOf(state: State, convoy: Convoy, index: number): (number, number)
	local route = routeOf(Caravans.Side(state, convoy.Side) :: Side, convoy.Realm)
	local x, z = TradeRoute.At(route, Caravans.StudsOf(convoy.Leg, convoy.Studs, index, route.Length))
	return x, z
end

-- What would fall off a wagon now
function Caravans.Load(convoy: Convoy, wagon: Wagon): number
	return if convoy.Leg == "Out" then math.floor(wagon.Gold * CaravansConfig.OutShare + 0.5) else wagon.Gold
end

-- A wagon was beaten by a side: its load lies on the road, and the others walk on.
function Caravans.Break(state: State, wagonId: number, by: number?): { Event }
	for at, convoy in state.Convoys do
		for index, wagon in convoy.Wagons do
			if wagon.Id ~= wagonId then
				continue
			end
			local x, z = Caravans.PlaceOf(state, convoy, index)
			local gold = Caravans.Load(convoy, wagon)
			table.insert(state.Sacks, {
				Id = state.NextId,
				X = x,
				Z = z,
				Gold = gold,
				From = convoy.Side,
				Until = state.Clock + CaravansConfig.Sack.Stay,
				Taker = nil,
				Taken = 0,
			})
			state.NextId += 1
			table.remove(convoy.Wagons, index)
			if index == 1 then
				-- The next one leads from where it stands. Studs may leave the road for a moment: StudsOf holds it on.
				convoy.Studs += if convoy.Leg == "Out" then CaravansConfig.Gap else -CaravansConfig.Gap
			end
			if #convoy.Wagons == 0 then
				table.remove(state.Convoys, at)
			end
			local side = Caravans.Side(state, convoy.Side)
			if side then
				side.Lost += 1
			end
			return { { Kind = "Broken", Side = by, From = convoy.Side, Convoy = convoy.Id, Gold = gold, X = x, Z = z } }
		end
	end
	return {}
end

-- Foes beside the wagons stop them, their own golem makes them walk faster
local function look(state: State, convoy: Convoy, units: { Unit }, events: { Event })
	local held, hurried = false, false
	for index in convoy.Wagons do
		local x, z = Caravans.PlaceOf(state, convoy, index)
		for _, unit in units do
			local far = apart(unit.X, unit.Z, x, z)
			if unit.Side ~= convoy.Side then
				held = held or far <= CaravansConfig.Hold
			elseif unit.Golem then
				hurried = hurried or far <= CaravansConfig.HurryReach
			end
		end
	end
	if held then
		if state.Clock >= convoy.HeldUntil then
			local x, z = Caravans.PlaceOf(state, convoy, 1)
			table.insert(events, { Kind = "Held", Side = convoy.Side, Convoy = convoy.Id, X = x, Z = z })
		end
		convoy.HeldUntil = state.Clock + CaravansConfig.HoldAfter
	end
	convoy.Pace = if state.Clock < convoy.HeldUntil
		then 0
		else CaravansConfig.Pace * (if hurried then CaravansConfig.Hurry else 1)
end

-- How far it may walk before it runs into the last wagon of its own side's other convoy, on the same way
local function room(state: State, convoy: Convoy): number
	local least = math.huge
	for _, other in state.Convoys do
		if
			other ~= convoy
			and other.Side == convoy.Side
			and other.Realm == convoy.Realm
			and other.Leg == convoy.Leg
			and #other.Wagons > 0
		then
			local ahead = if convoy.Leg == "Out" then convoy.Studs - other.Studs else other.Studs - convoy.Studs
			-- Where both are level, the older one goes first
			if ahead > 0 or (ahead == 0 and other.Id < convoy.Id) then
				least = math.min(least, math.max(0, ahead - #other.Wagons * CaravansConfig.Gap))
			end
		end
	end
	return least
end

local function walk(state: State, convoy: Convoy, dt: number, events: { Event })
	local side = Caravans.Side(state, convoy.Side) :: Side
	local far = math.min(convoy.Pace * dt, room(state, convoy))
	if convoy.Leg == "Out" then
		convoy.Studs -= far
		if convoy.Studs <= 0 then
			convoy.Studs, convoy.Leg, convoy.Wait = 0, "Market", CaravansConfig.MarketSeconds
			table.insert(events, { Kind = "Sold", Side = side.Id, Convoy = convoy.Id })
		end
	elseif convoy.Leg == "Market" then
		convoy.Wait -= dt
		if convoy.Wait <= 0 then
			convoy.Wait, convoy.Leg = 0, "Home"
		end
	else
		convoy.Studs += far
		if convoy.Studs >= routeOf(side, convoy.Realm).Length then
			local gold = 0
			for _, wagon in convoy.Wagons do
				gold += wagon.Gold
			end
			side.Gold += gold
			table.remove(state.Convoys, table.find(state.Convoys, convoy))
			table.insert(
				events,
				{ Kind = "Home", Side = side.Id, Convoy = convoy.Id, Gold = gold, X = side.X, Z = side.Z }
			)
		end
	end
end

-- Whether the sack is gone now. While two sides stand beside it, nobody gets it.
local function pickUp(state: State, sack: Sack, units: { Unit }, dt: number, events: { Event }): boolean
	local taker: number?, contested = nil, false
	for _, unit in units do
		if apart(unit.X, unit.Z, sack.X, sack.Z) <= CaravansConfig.Sack.Reach then
			contested = contested or (taker ~= nil and taker ~= unit.Side)
			taker = unit.Side
		end
	end
	if contested then
		return false
	elseif taker ~= sack.Taker then
		sack.Taker, sack.Taken = taker, 0
	end
	if taker == nil then
		return state.Clock >= sack.Until
	end
	sack.Taken += dt
	local side = Caravans.Side(state, taker)
	if side == nil or sack.Taken < CaravansConfig.Sack.Seconds then
		return false
	end
	side.Gold += sack.Gold
	if sack.From ~= taker then
		side.Raided += sack.Gold
	end
	table.insert(events, { Kind = "Taken", Side = taker, From = sack.From, Gold = sack.Gold, X = sack.X, Z = sack.Z })
	return true
end

-- The side with the most gold; nil when two have the same, or nobody has any
function Caravans.Leader(state: State): Side?
	local best: Side? = nil
	local tied = false
	for _, side in state.Sides do
		if best == nil or side.Gold > best.Gold then
			best, tied = side, false
		elseif side.Gold == best.Gold then
			tied = true
		end
	end
	return if tied or best == nil or best.Gold == 0 then nil else best
end

-- `units`: every squad and golem that can fight now
function Caravans.Step(state: State, units: { Unit }, dt: number): { Event }
	local events: { Event } = {}
	if state.Over or not (dt > 0) then
		return events
	end
	state.Clock += dt
	for _, convoy in table.clone(state.Convoys) do
		if convoy.Leg ~= "Market" then
			look(state, convoy, units, events)
		end
		walk(state, convoy, dt, events)
	end
	for index = #state.Sacks, 1, -1 do
		if pickUp(state, state.Sacks[index], units, dt, events) then
			table.remove(state.Sacks, index)
		end
	end
	local leader = Caravans.Leader(state)
	if state.Clock >= CaravansConfig.Length or (leader and leader.Gold >= CaravansConfig.Goal) then
		state.Over = true
		state.Winner = if leader then leader.Id else nil
		table.insert(events, { Kind = "Over", Side = state.Winner, Gold = if leader then leader.Gold else 0 })
	end
	return events
end

-- Where somebody at x, z who walks so fast gets in the way of a convoy soonest, and in how many seconds. When nobody can catch
-- it, the place where it will be after LookAhead.
function Caravans.CutOff(state: State, convoy: Convoy, x: number, z: number, speed: number): (number, number, number)
	local route = routeOf(Caravans.Side(state, convoy.Side) :: Side, convoy.Realm)
	local studs, leg, wait = convoy.Studs, convoy.Leg, convoy.Wait
	local px, pz = TradeRoute.At(route, studs)
	for seconds = 0, CaravansConfig.LookAhead do
		-- At the market nobody can touch it
		if leg ~= "Market" and apart(x, z, px, pz) <= speed * seconds + CaravansConfig.Hold / 2 then
			return px, pz, seconds
		end
		if leg == "Out" then
			studs -= CaravansConfig.Pace
			if studs <= 0 then
				studs, leg, wait = 0, "Market", CaravansConfig.MarketSeconds
			end
		elseif leg == "Market" then
			wait -= 1
			if wait <= 0 then
				leg = "Home"
			end
		else
			studs = math.min(route.Length, studs + CaravansConfig.Pace)
		end
		px, pz = TradeRoute.At(route, studs)
	end
	return px, pz, CaravansConfig.LookAhead
end

local function wishOf(squad: Unit, x: number, z: number, attack: number?, guard: number?): Wish
	return { Squad = squad.Id, X = x, Z = z, Attack = attack, Guard = guard }
end

local function nearestWagon(state: State, convoy: Convoy, x: number, z: number): (Wagon, number)
	local best, least = convoy.Wagons[1], math.huge
	for index, wagon in convoy.Wagons do
		local wx, wz = Caravans.PlaceOf(state, convoy, index)
		local far = apart(x, z, wx, wz)
		if far < least then
			best, least = wagon, far
		end
	end
	return best, least
end

-- Where raiders lie in wait when there is nothing they could catch: beside the road the richest foe's wagons take
local function ambush(state: State, id: number): (number?, number?)
	local victim: Side? = nil
	for _, side in state.Sides do
		if side.Id ~= id and (victim == nil or side.Gold > victim.Gold) then
			victim = side
		end
	end
	if victim == nil then
		return nil, nil
	end
	local realm = victim.Markets[1]
	for _, convoy in state.Convoys do
		if convoy.Side == victim.Id then
			realm = convoy.Realm
		end
	end
	local route = routeOf(victim, realm)
	local x, z = TradeRoute.At(route, route.Length * CaravansConfig.AmbushAt)
	return x, z
end

-- What a raider at x, z would best go for
local function prey(state: State, id: number, squad: Unit, speed: number): Wish?
	local wish: Wish?, best = nil, 0
	for _, convoy in state.Convoys do
		if convoy.Side == id then
			continue
		end
		local x, z, seconds = Caravans.CutOff(state, convoy, squad.X, squad.Z, speed)
		local gold = 0
		for _, wagon in convoy.Wagons do
			gold += Caravans.Load(convoy, wagon)
		end
		local worth = gold / (seconds + 10)
		if seconds < CaravansConfig.LookAhead and worth > best then
			local wagon, far = nearestWagon(state, convoy, squad.X, squad.Z)
			best = worth
			wish =
				wishOf(squad, x, z, if convoy.Leg ~= "Market" and far <= CaravansConfig.Pounce then wagon.Id else nil)
		end
	end
	if wish == nil then
		local x, z = ambush(state, id)
		if x and z then
			wish = wishOf(squad, x, z)
		end
	end
	return wish
end

-- The computer's captain: sends its convoys, and says where its squads go. `speed`: of its squads.
function Caravans.Think(state: State, id: number, squads: { Unit }, speed: number): ({ Wish }, Convoy?)
	local side = Caravans.Side(state, id)
	local wishes: { Wish } = {}
	if side == nil or state.Over then
		return wishes, nil
	end
	local sent: Convoy? = nil
	if Caravans.Refusal(state, id) == nil then
		sent = Caravans.Send(state, id, side.Markets[state.NextId % #side.Markets + 1])
	end
	local own: { Convoy } = {}
	for _, convoy in state.Convoys do
		if convoy.Side == id then
			table.insert(own, convoy)
		end
	end
	-- Those that are attacked first
	table.sort(own, function(a: Convoy, b: Convoy): boolean
		local first, second = state.Clock < a.HeldUntil, state.Clock < b.HeldUntil
		return if first ~= second then first else a.Id < b.Id
	end)
	local raiders = if state.Clock < CaravansConfig.RaidFrom then 0 else math.ceil(#squads * CaravansConfig.Bold)
	for index, squad in squads do
		local wish: Wish? = nil
		for _, sack in state.Sacks do
			if apart(squad.X, squad.Z, sack.X, sack.Z) <= CaravansConfig.Pounce then
				wish = wishOf(squad, sack.X, sack.Z)
			end
		end
		if wish == nil and index <= raiders then
			wish = prey(state, id, squad, speed)
		end
		if wish == nil and #own > 0 then
			local convoy = own[(index - 1) % #own + 1]
			local x, z = Caravans.PlaceOf(state, convoy, 1)
			wish = wishOf(squad, x, z, nil, convoy.Wagons[1].Id)
		end
		table.insert(wishes, wish or wishOf(squad, side.X, side.Z))
	end
	return wishes, sent
end

return table.freeze(Caravans)
