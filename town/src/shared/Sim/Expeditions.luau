--!strict
-- Sending people out to gather (KINGDOM.md, "Expeditions"). Pure functions on KingdomState, for KingdomSim to call.
-- Everybody comes back. Who is out still lives in the town and keeps their bed, but does not work there.
local Shared = script.Parent.Parent
local CityConfig = require(Shared.Config.CityConfig)
local ExpeditionConfig = require(Shared.Config.ExpeditionConfig)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local KingdomTypes = require(Shared.KingdomTypes)
local Parties = require(script.Parent.Parties)
local PeopleConfig = require(Shared.Config.PeopleConfig)
local TownConfig = require(Shared.Config.TownConfig)

type Expedition = KingdomTypes.Expedition
type Goods = KingdomTypes.Goods
type KingdomEvent = KingdomTypes.KingdomEvent
type KingdomState = KingdomTypes.KingdomState

local Expeditions = {}

local NEAR = 1e-6 -- 0.1 + 0.2 is not quite 0.3

local function isWhole(value: any): boolean
	return type(value) == "number" and value == value and math.abs(value) < 1e9 and value % 1 == 0
end

-- What a trip brings on average, not rounded.
function Expeditions.Expected(place: string, people: number, seconds: number): Goods
	local worth = ExpeditionConfig.DeepWorthPerHour
		* ExpeditionConfig.Share
		* (people / ExpeditionConfig.MostPeople)
		* (seconds / 3600)
	local goods: Goods = {}
	for good, share in ExpeditionConfig.Places[place].Mix do
		goods[good] = worth * share / ExpeditionConfig.Worth[good]
	end
	return goods
end

-- A number from 0 to 1 that is always the same for the same three.
local function dice(townId: number, id: number, order: number): number
	local seed = (math.abs(townId) * 31 + id * 7919 + order * 104729) % 2147483646 + 1
	for _ = 1, 3 do
		seed = seed * 48271 % 2147483647
	end
	return seed / 2147483647
end

-- Whole goods. What is left over from rounding is a chance of one more, so that many short trips bring as much as a
-- long one. The dice are thrown from the town and the number of the trip: the same trip always brings the same.
local function pack(state: KingdomState, id: number, place: string, people: number, seconds: number): Goods
	local goods: Goods = {}
	for good, amount in Expeditions.Expected(place, people, seconds) do
		local whole = math.floor(amount + NEAR)
		if dice(state.TownId, id, GoodsConfig[good].Order) < amount - whole then
			whole += 1
		end
		if whole > 0 then
			goods[good] = whole
		end
	end
	return goods
end

-- How many people are out right now.
function Expeditions.Out(state: KingdomState): number
	local out = 0
	for _, expedition in state.Expeditions do
		if expedition.Left > 0 then
			out += expedition.People
		end
	end
	return out
end

-- The same by rank, for counting workers: first those the town has no work for, Settlers before the others.
function Expeditions.OutByRank(state: KingdomState): { [KingdomTypes.Rank]: number }
	local left = Expeditions.Out(state) + Parties.Resting(state, "Settlers")
	local out: { [KingdomTypes.Rank]: number } = {}
	local ranks = PeopleConfig.Order :: { any }
	for _, rank in ranks do
		local workers = state.Workers[rank]
		local idle = math.floor(state.People[rank] or 0) - (if workers then math.ceil(workers.Needed) else 0)
		out[rank] = math.clamp(idle, 0, left)
		left -= out[rank]
	end
	for _, rank in ranks do
		local more = math.clamp(math.floor(state.People[rank] or 0) - out[rank], 0, left)
		out[rank] += more
		left -= more
	end
	return out
end

-- People without work, who could go.
function Expeditions.Free(state: KingdomState): number
	local free = 0
	for _, workers in state.Workers :: { [any]: { Free: number } } do
		free += math.max(0, math.floor(workers.Free + NEAR))
	end
	return free
end

-- The most that one more party can have. Below LeastPeople nobody can go.
function Expeditions.MostPeople(state: KingdomState): number
	return math.max(0, math.min(Expeditions.Free(state), ExpeditionConfig.MostPeople - Expeditions.Out(state)))
end

-- Whether a party can set out at all, whatever the place.
function Expeditions.CanSend(state: KingdomState): (boolean, string?)
	local name = CityConfig[ExpeditionConfig.Hall].Name
	local reason: string? = `Build a {name} first.`
	for _, building in state.Buildings do
		if building.Kind == ExpeditionConfig.Hall then
			if building.Progress < 1 then
				reason = `The {name} isn't finished yet.`
			elseif building.Health < TownConfig.BrokenBelow then
				reason = `Repair the {name} first.`
			elseif building.Lacks == "Road" then
				reason = `The {name} needs a road.`
			else
				reason = nil
				break
			end
		end
	end
	if reason then
		return false, reason
	end
	if #state.Expeditions >= ExpeditionConfig.MostParties then
		for _, expedition in state.Expeditions do
			if expedition.Left <= 0 then
				return false, "Unpack a party that is back first."
			end
		end
		return false, "All your parties are out."
	elseif ExpeditionConfig.MostPeople - Expeditions.Out(state) < ExpeditionConfig.LeastPeople then
		return false, "Enough people are out already."
	elseif Expeditions.Free(state) < ExpeditionConfig.LeastPeople then
		return false, "Everybody has work here. Nobody is free to go."
	end
	return true, nil
end

function Expeditions.Send(state: KingdomState, place: string, people: number, seconds: number): (boolean, string?)
	local config = if type(place) == "string" then ExpeditionConfig.Places[place] else nil
	if config == nil then
		return false, "Nobody knows that place."
	elseif not isWhole(people) or people < ExpeditionConfig.LeastPeople then
		return false, `Send at least {ExpeditionConfig.LeastPeople} people.`
	elseif not isWhole(seconds) or table.find(ExpeditionConfig.Seconds, seconds) == nil then
		return false, "Pick how long they stay out."
	elseif state.MostPeople < config.People then
		return false, `They find the way once {config.People} people live here.`
	end
	local can, reason = Expeditions.CanSend(state)
	if not can then
		return false, reason
	end
	local most = Expeditions.MostPeople(state)
	if people > most then
		return false, `Only {most} people can go now.`
	end

	local id = state.NextId
	state.NextId += 1
	table.insert(state.Expeditions, {
		Id = id,
		Place = place,
		People = people,
		Seconds = seconds,
		Left = seconds,
		Brings = pack(state, id, place, people, seconds),
	})
	-- The workers are counted anew with the next step. Until then nobody may be sent twice.
	local left = people
	for _, rank in PeopleConfig.Order :: { any } do
		local workers = state.Workers[rank]
		if workers then
			local going = math.clamp(math.floor(workers.Free + NEAR), 0, left)
			workers.Free -= going
			left -= going
		end
	end
	return true, nil
end

-- Brings the goods into the stores. What has no room stays packed until there is some, so nothing is lost.
function Expeditions.Unpack(state: KingdomState, expeditionId: number): (boolean, string?)
	for index, expedition in state.Expeditions do
		if expedition.Id ~= expeditionId then
			continue
		elseif expedition.Left > 0 then
			return false, "They are still on their way."
		end
		local moved, stays = false, false
		for good, amount in table.clone(expedition.Brings) do
			local config = GoodsConfig[good]
			if config == nil then -- a good the game no longer has
				expedition.Brings[good] = nil
				continue
			end
			local have = state.Goods[good] or 0
			local fits = math.clamp((state.Limits[good] or config.Limit) - have, 0, amount)
			if fits > NEAR then
				moved = true
				state.Goods[good] = have + fits
			end
			if amount - fits > NEAR then
				stays = true
				expedition.Brings[good] = amount - fits
			else
				expedition.Brings[good] = nil
			end
		end
		if not stays then
			table.remove(state.Expeditions, index)
			return true, nil
		elseif moved then
			return true, "Your stores are full. The rest waits here."
		end
		return false, "Your stores are full. Use something up or build a Storehouse."
	end
	return false, "That party is unpacked already."
end

-- `dt` in seconds. "ExpeditionBack" (Id = place, Amount = people) for every party that comes home.
function Expeditions.Step(state: KingdomState, dt: number): { KingdomEvent }
	local events: { KingdomEvent } = {}
	if not (dt > 0) then
		return events
	end
	Parties.Step(state, dt) -- first: whoever comes home hurt now has not rested yet
	for _, expedition in state.Expeditions do
		if expedition.Left > 0 and not expedition.Led then
			expedition.Left = math.max(0, expedition.Left - dt)
			if expedition.Left < NEAR then
				expedition.Left = 0
				Parties.Back(state, expedition)
				state.Totals.Expeditions = (state.Totals.Expeditions or 0) + 1
				table.insert(events, { Kind = "ExpeditionBack", Id = expedition.Place, Amount = expedition.People })
			end
		end
	end
	return events
end

-- The time the player was gone. A trip never takes longer than 8 hours, so it needs no limit of its own.
function Expeditions.Away(state: KingdomState, seconds: number): { KingdomEvent }
	return Expeditions.Step(state, seconds)
end

return Expeditions
