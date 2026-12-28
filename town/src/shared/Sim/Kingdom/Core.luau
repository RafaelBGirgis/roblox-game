--!strict
-- What all parts of KingdomSim share: the memory beside a state, the stores, gifts of residents, stories and fixed orders.
-- Pure: no services, no Instances, no randomness, no clock.
local Cliffs = require(script.Parent.Parent.Parent.Cliffs)
local CityConfig = require(script.Parent.Parent.Parent.Config.CityConfig)
local GoodsConfig = require(script.Parent.Parent.Parent.Config.GoodsConfig)
local GridConfig = require(script.Parent.Parent.Parent.Config.GridConfig)
local LinkConfig = require(script.Parent.Parent.Parent.Config.LinkConfig)
local KingdomTypes = require(script.Parent.Parent.Parent.KingdomTypes)
local PeopleConfig = require(script.Parent.Parent.Parent.Config.PeopleConfig)
local ResidentConfig = require(script.Parent.Parent.Parent.Config.ResidentConfig)
local TownConfig = require(script.Parent.Parent.Parent.Config.TownConfig)

type KingdomState = KingdomTypes.KingdomState
type KingdomEvent = KingdomTypes.KingdomEvent
type Building = KingdomTypes.Building
type GridId = KingdomTypes.GridId

-- What follows from land and buildings alone; made anew when Grid.Reach is another table.
export type Layout = {
	Reach: { [number]: number }, -- building id → steps to the nearest store; nil when cut off
	Crews: { Building }, -- everything with workers, in the order in which they get them
	Near: { [number]: { [string]: { Building } } }, -- house id → service → those in range
	Shore: { [number]: number }, -- dock id → 0..1
	Around: { [number]: { [number]: number } }, -- service id → building id → steps, as last looked up
	Stale: { Building }, -- services whose `Around` is from before the last change
	Walls: number,
	WallCells: number,
	Moat: number,
}

-- What a free stroke in a cavern did, for taking it back (Kingdom/Carving): nooks
export type Stroke = {
	Marked: { number }, -- marked to be dug
	Raising: { number }, -- marked to be raised
	Filled: { number },
	Unmarked: { number }, -- had been marked to be dug
	Lowered: { number }, -- had been marked to be raised
}

export type Memory = {
	Layout: Layout?,
	Spot: { X: number, Z: number }?, -- where the golem stands above ground, for the caravans
	Pending: { KingdomEvent }, -- from actions and Away, sent with the next step
	QuakeWait: number,
	Flooded: boolean,
	Short: { [string]: boolean }, -- shortages already reported
	RequestWait: number,
	Finished: { [string]: number }, -- request → how many were done when it was last done
	FinishedCount: number,
	Later: { [string]: boolean }, -- requests that the player let lie; they come back when nothing else is left
	RequestAge: number,
	Told: { [string]: boolean },
	QuakeStories: number,
	NextQuakeStory: number,
	ResidentWait: number,
	Together: boolean,
	Painted: { [string]: number }, -- tool → cells since the last step
	Gained: { [string]: number }, -- good → amount in this step, counted even when the stores are full
	Stored: { [string]: number }, -- what of it fitted
	Used: { [string]: number },
	Paid: number, -- share of the upkeep that was paid in the last step
	Best: { [string]: number }, -- "Castle" and each rank: the most there ever was
	Look: number, -- seconds until the slow checks (residents, wonders) run again
	Crew: { [number]: number }, -- building id → share of its workers that are there
	Base: { [number]: number }, -- building id → work before goods
	DigWork: number, -- cells they have dug the rock of but not opened yet
	DigLook: number, -- seconds until they open the next ones
	Strokes: { [GridId]: { Stroke } }, -- the last ones in each cavern
	LowRoofs: { [number]: number }, -- houses that have said that the ceiling is too low, and their level then
}

local Core = {}

local KINGDOM = TownConfig.Kingdom

-- Fixed orders, because the order of a dictionary is nobody's promise.
function Core.Ordered(config: { [string]: any }): { string }
	local list: { string } = {}
	for key in config do
		table.insert(list, key)
	end
	table.sort(list, function(a, b)
		return if config[a].Order == config[b].Order then a < b else config[a].Order < config[b].Order
	end)
	return list
end

Core.Goods = Core.Ordered(GoodsConfig)
Core.Kinds = Core.Ordered(CityConfig)
Core.Grids = Core.Ordered(GridConfig.Grids :: any)
Core.Ranks = PeopleConfig.Order :: { string }
Core.Cultures = { "Rain", "Sea", "Peak", "Wind", "Sun", "Rest" }

-- The first version knew four goods; residents and buried finds still speak of them.
Core.OldGoods = { Water = "Water", Food = "Mushrooms", Wood = "Wood", Ore = "Stone" } :: { [string]: string }
-- What a resident's gift for one of those is good for now
local GIFT_GOODS: { [string]: string } = {
	Water = "Water",
	Wood = "Wood",
	Planks = "Wood",
	Mushrooms = "Food",
	Fish = "Food",
	Grain = "Food",
	Flour = "Food",
	Bread = "Food",
	Stew = "Food",
	Stone = "Ore",
	Ore = "Ore",
	Coal = "Ore",
	Iron = "Ore",
}
Core.GiftGoods = GIFT_GOODS

local memories: { [KingdomState]: Memory } = setmetatable({}, { __mode = "k" }) :: any

function Core.Memory(state: KingdomState): Memory
	local memory: Memory? = memories[state]
	if memory == nil then
		local made: Memory = {
			Layout = nil :: Layout?,
			Pending = {},
			QuakeWait = 0,
			Flooded = false,
			Short = {},
			RequestWait = 0,
			Finished = {},
			FinishedCount = 0,
			Later = {},
			RequestAge = 0,
			Told = {},
			QuakeStories = 0,
			NextQuakeStory = 0,
			ResidentWait = 0,
			Together = false,
			Painted = {},
			Gained = {},
			Stored = {},
			Used = {},
			Paid = 1,
			Best = {},
			Look = 0,
			Crew = {},
			Base = {},
			DigWork = 0,
			DigLook = 0,
			Strokes = {},
			LowRoofs = {},
		}
		memories[state] = made
		return made
	end
	return memory
end

-- Clamps to 0..1; NaN becomes 0.
function Core.Unit(value: number): number
	return if value > 0 then math.min(value, 1) else 0
end
local unit = Core.Unit

function Core.Finished(building: Building): boolean
	return building.Progress >= 1
end

-- How much more of what its card says a building of a higher level gives. A House's level says who lives there instead.
function Core.Worth(building: Building): number
	return if building.Kind == "House" then 1 else 1 + KINGDOM.LevelGain * (building.Level - 1)
end

function Core.Standing(building: Building): boolean
	return building.Progress >= 1 and building.Health >= TownConfig.BrokenBelow
end

-- Everyone who lives here, whatever their rank; whole people.
function Core.People(state: KingdomState): number
	local total = 0
	for _, count in state.People :: { [any]: number } do
		total += count
	end
	return math.floor(total + 1e-6)
end

function Core.Find(state: KingdomState, buildingId: number): (Building?, number?)
	for index, building in state.Buildings do
		if building.Id == buildingId then
			return building, index
		end
	end
	return nil, nil
end

-- How many of a kind are finished, and how many stand in all.
function Core.Count(state: KingdomState, kind: string): (number, number)
	local finished, total = 0, 0
	for _, building in state.Buildings do
		if building.Kind == kind then
			total += 1
			finished += if building.Progress >= 1 then 1 else 0
		end
	end
	return finished, total
end

-- What the residents who live here add up to for one kind of gift.
function Core.Gifts(state: KingdomState, kind: string, resource: string?): number
	local total = 0
	for _, id in state.Residents do
		local gift = ResidentConfig[id].Gift
		if gift.Kind == kind and gift.Resource == resource then
			total += gift.Amount
		end
	end
	return total
end

-- Never lifts a good over its limit, but keeps what was already there. Returns what fitted.
function Core.Give(state: KingdomState, good: string, amount: number): number
	local have = state.Goods[good]
	local now = math.max(have, math.min(have + amount, state.Limits[good]))
	state.Goods[good] = now
	return now - have
end

-- "3 more planks", "1 more plank": rounded up
function Core.More(good: string, amount: number): string
	local count = math.ceil(amount - 1e-6)
	local name = if good == "Coins" then "coins" else string.lower(GoodsConfig[good].Name)
	return `{count} more {if count == 1 then string.gsub(name, "s$", "") else name}`
end

-- Whether the stores hold a price; if not, a reason to show the player.
function Core.CanPay(state: KingdomState, cost: { [string]: number }, coins: number): (boolean, string?)
	for _, good in Core.Goods do
		local missing = (cost[good] or 0) - state.Goods[good]
		if missing > 1e-6 then
			if cost[good] > state.Limits[good] then
				return false,
					`We can't store {cost[good]} {string.lower(GoodsConfig[good].Name)} yet. Build a storehouse.`
			end
			return false, `We need {Core.More(good, missing)}.`
		end
	end
	if coins - state.Coins > 1e-6 then
		return false, `We need {Core.More("Coins", coins - state.Coins)}.`
	end
	return true, nil
end

function Core.Pay(state: KingdomState, cost: { [string]: number }, coins: number)
	for good, amount in cost do
		state.Goods[good] = math.max(0, state.Goods[good] - amount)
	end
	state.Coins = math.max(0, state.Coins - coins)
end

-- Beds and limits follow from the standing buildings.
function Core.Refresh(state: KingdomState)
	local stock = 0
	local homes: { [string]: number } = { Settlers = 0, Crafters = 0, Guildfolk = 0, Courtiers = 0 }
	for _, building in state.Buildings do
		if Core.Standing(building) then
			stock += (CityConfig[building.Kind].Stock or 0) * Core.Worth(building)
			if building.Kind == "House" then
				local rank = Core.Ranks[building.Level]
				homes[rank] += PeopleConfig.Ranks[rank].PerHouse
			end
		end
	end
	homes.Settlers += Cliffs.Beds(state.Cliffs)
	for id, level in state.Links or {} do
		if LinkConfig.Links[id] and LinkConfig.Levels[level] then
			stock += LinkConfig.Levels[level].Stock
		end
	end
	for _, good in Core.Goods do
		-- Rare things take less room, and get less
		local limit = GoodsConfig[good].Limit
		state.Limits[good] = limit + math.floor(stock * math.min(1, limit / 80))
	end
	for rank, beds in homes do
		(state.Homes :: any)[rank] = beds
	end
end

function Core.Legend(state: KingdomState, text: string)
	table.insert(state.Legends, text)
	while #state.Legends > TownConfig.MaxLegends do
		table.remove(state.Legends, 1)
	end
end

function Core.Tell(state: KingdomState, events: { KingdomEvent }, text: string)
	Core.Legend(state, text)
	table.insert(events, { Kind = "Legend", Text = text })
end

function Core.TellOnce(state: KingdomState, events: { KingdomEvent }, key: string, text: string)
	local told = Core.Memory(state).Told
	if not told[key] then
		told[key] = true
		Core.Tell(state, events, text)
	end
end

function Core.MainCulture(state: KingdomState): string?
	local best: string? = nil
	local most = 0
	for _, culture in Core.Cultures do
		local points = state.Culture[culture] or 0
		if points >= TownConfig.CultureFrom and points > most then
			best, most = culture, points
		end
	end
	return best
end

-- 0..1 towards the culture points a wonder asks for; 1 for a building that asks for none.
function Core.CultureProgress(state: KingdomState, kind: string): number
	local config = CityConfig[kind]
	if config == nil or config.Culture == nil or config.CulturePoints == nil then
		return 1
	end
	return unit((state.Culture[config.Culture] or 0) / config.CulturePoints)
end

-- How to live that way; finishes "needs more days ..."
local CULTURE_WAYS: { [string]: string } = {
	Sun = "in the sun",
	Rain = "in the rain",
	Sea = "in the water",
	Peak = "in the snow",
	Wind = "of running",
	Rest = "of rest",
}

-- Whether this town knows how to build a kind by now: enough people ever lived here, and its culture is far enough. Not
-- whether there may be another one, or whether it can be paid.
function Core.Unlocked(state: KingdomState, kind: string): (boolean, string?)
	local config = CityConfig[kind]
	if config == nil then
		return false, "Nobody knows how to build that."
	elseif state.MostPeople < config.People then
		return false, `We need {config.People} people to build that.`
	elseif config.Culture and Core.CultureProgress(state, kind) < 1 then
		return false, `The {config.Name} needs more days {CULTURE_WAYS[config.Culture]}.`
	end
	return true, nil
end

-- What a building costs this town today, goods and coins.
function Core.CostOf(state: KingdomState, kind: string): ({ [string]: number }, number)
	local config = CityConfig[kind]
	local cost = table.clone(config.Cost)
	local off = unit(Core.Gifts(state, "Cost"))
	if cost.Wood and off > 0 then
		cost.Wood = math.ceil(cost.Wood * (1 - off) - 1e-6)
	end
	return cost, config.Coins
end

-- From how many people on a need can be met at all, because its building can be built. Below that nobody asks for it.
local needFrom: { [string]: number } = {}
for _, building in CityConfig do
	for _, need in { if building.Makes then building.Makes.Good else nil, building.Serves } :: { string } do
		needFrom[need] = math.min(needFrom[need] or math.huge, building.People)
	end
end
needFrom.Food = 0

export type Need = { Id: string, PerPerson: number?, Service: boolean, Weight: number }
local needs: { [string]: { Need } } = {}
for _, rank in Core.Ranks do
	local list: { Need } = {}
	local config = PeopleConfig.Ranks[rank]
	for id, amount in config.Goods do
		table.insert(list, { Id = id, PerPerson = amount, Service = false, Weight = (KINGDOM.Vital :: any)[id] or 1 })
	end
	table.sort(list, function(a: Need, b: Need): boolean
		return a.Id < b.Id
	end)
	for _, id in config.Services do
		table.insert(list, { Id = id, Service = true, Weight = 1 })
	end
	needs[rank] = list
end
Core.NeedsOf = needs

function Core.Asks(state: KingdomState, need: string): boolean
	return state.MostPeople >= (needFrom[need] or 0)
end

-- How well a rank lives, 0..1. An empty rank is content.
function Core.Content(state: KingdomState, rank: string): number
	local met = (state.Needs :: any)[rank]
	local sum, weights = 0, 0
	for _, need in needs[rank] do
		if met[need.Id] then
			sum += met[need.Id] * need.Weight
			weights += need.Weight
		end
	end
	return if weights > 0 then sum / weights else 1
end

return table.freeze(Core)
