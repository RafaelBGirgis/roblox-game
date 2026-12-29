--!strict
-- One raid on its battlefield (CARAVANS.md), pure: the wagons roll along the road to get through, a foe beside them stops them, and
-- what falls off a broken one lies there for whoever stands beside it alone. X and Z are counted from the middle of the field.
local Shared = script.Parent.Parent.Parent
local CaravansConfig = require(Shared.Config.Modes.Caravans)

local RAID = CaravansConfig.Raid

export type Wagon = { Id: number, Gold: number, Z: number, HeldUntil: number }
export type Sack = { Id: number, X: number, Z: number, Gold: number, Until: number, Taker: number?, Taken: number }
-- Who can fight now: every squad, and every golem that stands
export type Unit = { Team: number, X: number, Z: number }
-- "Held" (the wagons are stopped), "Through" (Wagon got away), "Broken" (Wagon, Gold), "Taken" (Team has the Gold of a sack), "Over"
export type Event = { Kind: string, Wagon: number?, Team: number?, Gold: number? }
export type State = {
	Clock: number,
	Over: boolean,
	Owner: number, -- team of the wagons
	Raider: number,
	Wagons: { Wagon }, -- that still roll here, the first ahead
	Sacks: { Sack },
	Broken: { number },
	Taken: number,
	Saved: number,
	IsHeld: boolean,
	NextId: number,
}

local Raid = {}

function Raid.New(owner: number, raider: number, wagons: { { Id: number, Gold: number } }): State
	local list: { Wagon } = {}
	for index, wagon in wagons do
		list[index] = {
			Id = wagon.Id,
			Gold = wagon.Gold,
			Z = RAID.First - (index - 1) * RAID.Apart,
			HeldUntil = 0,
		}
	end
	return {
		Clock = 0,
		Over = false,
		Owner = owner,
		Raider = raider,
		Wagons = list,
		Sacks = {},
		Broken = {},
		Taken = 0,
		Saved = 0,
		IsHeld = false,
		NextId = 1,
	}
end

local function roll(state: State, units: { Unit }, dt: number, events: { Event })
	local isHeld = false
	local ahead = math.huge
	for _, wagon in table.clone(state.Wagons) do
		for _, unit in units do
			if
				unit.Team ~= state.Owner
				and math.abs(unit.Z - wagon.Z) <= RAID.Hold
				and unit.X * unit.X + (unit.Z - wagon.Z) ^ 2 <= RAID.Hold * RAID.Hold
			then
				wagon.HeldUntil = state.Clock + RAID.HoldAfter
				break
			end
		end
		if state.Clock < wagon.HeldUntil then
			isHeld = true
		else
			wagon.Z = math.max(wagon.Z, math.min(wagon.Z + RAID.Pace * dt, ahead - RAID.Apart))
		end
		ahead = wagon.Z
		if wagon.Z >= RAID.Through then
			table.remove(state.Wagons, table.find(state.Wagons, wagon))
			table.insert(events, { Kind = "Through", Wagon = wagon.Id, Team = state.Owner, Gold = wagon.Gold })
		end
	end
	if isHeld and not state.IsHeld then
		table.insert(events, { Kind = "Held", Team = state.Owner })
	end
	state.IsHeld = isHeld
end

-- Whether the sack is gone now. While both teams stand beside it, nobody gets it.
local function pickUp(state: State, sack: Sack, units: { Unit }, dt: number, events: { Event }): boolean
	local taker: number?, contested = nil, false
	for _, unit in units do
		if (unit.X - sack.X) ^ 2 + (unit.Z - sack.Z) ^ 2 <= RAID.Sack.Reach * RAID.Sack.Reach then
			contested = contested or (taker ~= nil and taker ~= unit.Team)
			taker = unit.Team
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
	if sack.Taken < RAID.Sack.Seconds then
		return false
	end
	if taker == state.Owner then
		state.Saved += sack.Gold
	else
		state.Taken += sack.Gold
	end
	table.insert(events, { Kind = "Taken", Team = taker, Gold = sack.Gold })
	return true
end

-- A wagon was beaten
function Raid.Break(state: State, wagonId: number): { Event }
	for index, wagon in state.Wagons do
		if wagon.Id == wagonId then
			table.remove(state.Wagons, index)
			table.insert(state.Broken, wagon.Id)
			table.insert(state.Sacks, {
				Id = state.NextId,
				X = 0,
				Z = wagon.Z,
				Gold = wagon.Gold,
				Until = state.Clock + RAID.Sack.Stay,
				Taker = nil,
				Taken = 0,
			})
			state.NextId += 1
			return { { Kind = "Broken", Wagon = wagon.Id, Team = state.Raider, Gold = wagon.Gold } }
		end
	end
	return {}
end

-- `isBeaten`: the raiders have nobody left who fights, and nobody who could still come
function Raid.Step(state: State, units: { Unit }, isBeaten: boolean, dt: number): { Event }
	local events: { Event } = {}
	if state.Over or not (dt > 0) then
		return events
	end
	state.Clock += dt
	roll(state, units, dt, events)
	for index = #state.Sacks, 1, -1 do
		if pickUp(state, state.Sacks[index], units, dt, events) then
			table.remove(state.Sacks, index)
		end
	end
	if isBeaten then
		-- Nobody is there to dispute it
		for _, sack in state.Sacks do
			state.Saved += sack.Gold
		end
		table.clear(state.Sacks)
	end
	if isBeaten or state.Clock >= RAID.Seconds or (#state.Wagons == 0 and #state.Sacks == 0) then
		state.Over = true
		table.insert(events, { Kind = "Over", Team = if state.Taken > 0 then state.Raider else state.Owner })
	end
	return events
end

return table.freeze(Raid)
