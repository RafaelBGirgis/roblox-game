--!strict
-- Workers, weather and goods: how well every building works in this step, what it makes and uses, what people take from
-- the stores, and coins. Building.Work and Building.Lacks are set here and say truthfully what is missing.
local CityConfig = require(script.Parent.Parent.Parent.Config.CityConfig)
local Cliffs = require(script.Parent.Parent.Parent.Cliffs)
local Core = require(script.Parent.Core)
local Expeditions = require(script.Parent.Parent.Expeditions)
local GoodsConfig = require(script.Parent.Parent.Parent.Config.GoodsConfig)
local GridConfig = require(script.Parent.Parent.Parent.Config.GridConfig)
local HamletRules = require(script.Parent.Parent.Parent.HamletRules)
local Inner = require(script.Parent.Parent.Parent.Inner)
local KingdomTypes = require(script.Parent.Parent.Parent.KingdomTypes)
local Layout = require(script.Parent.Layout)
local PeopleConfig = require(script.Parent.Parent.Parent.Config.PeopleConfig)
local RuneConfig = require(script.Parent.Parent.Parent.Config.RuneConfig)
local TownConfig = require(script.Parent.Parent.Parent.Config.TownConfig)
local Types = require(script.Parent.Parent.Parent.Types)

type KingdomState = KingdomTypes.KingdomState
type KingdomEvent = KingdomTypes.KingdomEvent
type Building = KingdomTypes.Building

local KINGDOM = TownConfig.Kingdom
local unit = Core.Unit
local FULL = 0.99 -- work above this lacks nothing

local Economy = {}

local SHORTAGE_STORIES: { [string]: string } = {
	Water = "The Long Thirst: we licked the morning dew.",
	Food = "The Hungry Days: we made soup out of soup spoons.",
}

-- Who works where. Whoever is out on an expedition does not.
local function crew(state: KingdomState, memory: Core.Memory, layout: Core.Layout)
	local gone: { [string]: number } = Expeditions.OutByRank(state) :: any
	local free: { [string]: number } = {}
	local needed: { [string]: number } = {}
	for _, rank in Core.Ranks do
		local here = math.floor((state.People :: any)[rank] + 1e-6)
		free[rank], needed[rank] = math.max(0, here - (gone[rank] or 0)), 0
	end
	table.clear(memory.Crew)
	for _, building in layout.Crews do
		local config = CityConfig[building.Kind]
		if Core.Standing(building) and layout.Reach[building.Id] and config.Tier then
			local got = math.min(config.Workers, free[config.Tier])
			free[config.Tier] -= got
			needed[config.Tier] += config.Workers
			memory.Crew[building.Id] = got / config.Workers
		end
	end
	-- Where hands are missing, idle people of a higher rank roll up their sleeves. They are slower at it.
	for _, building in layout.Crews do
		local config = CityConfig[building.Kind]
		local here = memory.Crew[building.Id]
		if here and here < 1 then
			local missing = config.Workers * (1 - here)
			local helped = 0
			for index = (table.find(Core.Ranks, config.Tier :: string) or 1) + 1, #Core.Ranks do
				local rank = Core.Ranks[index]
				local got = math.min(missing - helped, free[rank])
				free[rank] -= got
				helped += got
			end
			memory.Crew[building.Id] = here + helped / config.Workers * KINGDOM.HelpShare
		end
	end
	for _, rank in Core.Ranks do
		local workers = (state.Workers :: any)[rank]
		workers.Free, workers.Needed = free[rank], needed[rank]
	end
end

-- 1, or more when a deed of Giants' Rest has woken this rune: read from what is saved (state.Discoveries), nothing else
local function runed(state: KingdomState, id: string): number
	local rune = RuneConfig[id]
	return if rune and rune.Ready and state.Discoveries[rune.Discovery] == true then 1 + rune.Share else 1
end

-- 0..1: how much the weather, the body and the place let it work. `rain`: how much stronger rain counts (the Rune of the Rain)
local function weather(
	building: Building,
	from: string,
	sensors: Types.Sensors,
	layout: Core.Layout,
	rain: number
): number
	local land = GridConfig.Grids[building.Grid]
	local least = (KINGDOM.Least :: any)[from] or 1
	local strength = 1
	if from == "Sun" then
		strength = unit(sensors.Sun / 0.9) * land.Sun
	elseif from == "Rain" then
		strength = unit(sensors.Rain) * land.Rain * rain
	elseif from == "Wind" then
		strength = math.max(land.Wind * KINGDOM.Breeze, unit(sensors.Speed), unit(sensors.Wind or 0))
	elseif from == "Motion" or from == "Heart" then
		strength = unit(sensors.Speed)
	elseif from == "Water" then
		-- A swim brings the lake to the dock
		strength = math.max(layout.Shore[building.Id] or 0, unit(sensors.Submerged))
	end
	return unit(least + (1 - least) * strength)
end

-- How much more a building makes in this place, 1 = as its card says
function Economy.Bonus(kind: string, grid: string): number
	local makes = CityConfig[kind].Makes
	local riches = (KINGDOM.Riches :: any)[grid]
	return if makes and riches then riches[makes.Good] or 1 else 1
end

local function lack(building: Building, work: number, least: number, name: string?)
	local shown = math.floor(work * 100 + 0.5) / 100
	building.Work = shown
	building.Lacks = if least < FULL then name else nil
end

local function add(memory: Core.Memory, good: string, amount: number)
	memory.Gained[good] = (memory.Gained[good] or 0) + amount
end

-- What really got into the stores; `Gained` also counts what did not fit, so that a request can always be done.
local function bring(state: KingdomState, memory: Core.Memory, good: string, amount: number)
	add(memory, good, amount)
	memory.Stored[good] = (memory.Stored[good] or 0) + Core.Give(state, good, amount)
end

local function use(state: KingdomState, memory: Core.Memory, good: string, amount: number)
	memory.Used[good] = (memory.Used[good] or 0) + amount
	state.Goods[good] = math.max(0, state.Goods[good] - amount)
end

-- What comes in without any building: finds by hand, rain in cups, a friend's goods
local function gather(state: KingdomState, memory: Core.Memory, sensors: Types.Sensors, minutes: number)
	local rain = KINGDOM.BareRain * unit(sensors.Rain) * minutes
	if rain > 0 then
		bring(state, memory, "Water", rain)
	end
	-- Springs, glow gardens and root halls that were dug into (INNER.md)
	for good, amount in Inner.Yields(state) do
		bring(state, memory, good, amount * minutes)
	end
	for good, amount in Cliffs.Makes(state.Cliffs) do
		bring(state, memory, good, amount * minutes)
	end
	local gathering: any = sensors.Gathering
	local by = if gathering then (KINGDOM.Gather :: any)[gathering] else nil
	if by then
		local share = runed(state, "Gatherer") * HamletRules.SafeShare(sensors.GatherShare)
		for good, amount in by :: { [string]: number } do
			bring(state, memory, good, amount * minutes * share)
		end
	end
	if sensors.Friend then
		local scarcest: string? = nil
		local lowest = math.huge
		for _, good in Core.Goods do
			-- Friends share what grows; gems and made things they keep
			if GoodsConfig[good].Group == "Raw" and good ~= "Gems" then
				local share = state.Goods[good] / state.Limits[good]
				if share < lowest then
					scarcest, lowest = good, share
				end
			end
		end
		if scarcest then
			local amount = KINGDOM.Trade * (1 + Core.Gifts(state, "Trade")) * minutes
			bring(state, memory, scarcest, amount)
		end
	end
	for _, good in Core.Goods do
		local wild = GoodsConfig[good].Wild
		if wild and state.Goods[good] < wild.Below then
			local amount = math.min(wild.PerMinute * minutes, wild.Below - state.Goods[good])
			bring(state, memory, good, amount)
		end
	end
end

-- What people eat, drink and wear. They come before the workshops.
local function live(state: KingdomState, memory: Core.Memory, dt: number, events: { KingdomEvent })
	local minutes = dt / 60
	local wanted: { [string]: number } = {}
	for _, rank in Core.Ranks do
		local count = (state.People :: any)[rank]
		if count > 0 then
			for _, need in Core.NeedsOf[rank] do
				if need.PerPerson and Core.Asks(state, need.Id) then
					wanted[need.Id] = (wanted[need.Id] or 0) + count * need.PerPerson * minutes
				end
			end
		end
	end
	local met: { [string]: number } = {}
	for good, amount in wanted do
		if good == "Food" then
			local stock = 0
			for _, food in PeopleConfig.Food do
				stock += state.Goods[food]
			end
			met.Food = math.min(1, stock / amount)
			for _, food in PeopleConfig.Food do
				if stock > 0 then
					use(state, memory, food, amount * met.Food * state.Goods[food] / stock)
				end
			end
		else
			met[good] = math.min(1, state.Goods[good] / amount)
			use(state, memory, good, amount * met[good])
		end
	end

	local layout = Layout.Of(state)
	local follow = math.min(1, dt / KINGDOM.NeedSeconds)
	for level, rank in Core.Ranks do
		local needs = (state.Needs :: any)[rank]
		if (state.People :: any)[rank] < 0.5 then
			table.clear(needs)
			continue
		end
		for _, need in Core.NeedsOf[rank] do
			local now: number? = nil
			if not Core.Asks(state, need.Id) then
				needs[need.Id] = nil
				continue
			elseif need.Service then
				local homes, sum = 0, 0
				for _, building in state.Buildings do
					if building.Kind == "House" and building.Level == level and Core.Standing(building) then
						homes += 1
						sum += Economy.Served(layout, building, need.Id)
					end
				end
				now = if homes > 0 then sum / homes else 0
			else
				now = met[need.Id] or 1
			end
			local before = needs[need.Id]
			needs[need.Id] = if before == nil then now else before + ((now :: number) - before) * follow
		end
	end

	for good, story in SHORTAGE_STORIES do
		local share = met[good] or 1
		if share < 0.5 and not memory.Short[good] then
			memory.Short[good] = true
			table.insert(events, { Kind = "Shortage", Good = good })
			Core.TellOnce(state, events, "Short" .. good, story)
		elseif share >= 1 then
			local stock = if good == "Food" then state.Goods.Mushrooms + state.Goods.Fish else state.Goods[good]
			if stock > 10 then
				memory.Short[good] = nil
			end
		end
	end
end

-- How well a service reaches a house, 0..1. Half a crew serves as well as a full one.
function Economy.Served(layout: Core.Layout, home: Building, service: string): number
	local near = layout.Near[home.Id]
	local list = if near then near[service] else nil
	local best = 0
	if list and layout.Reach[home.Id] then
		for _, building in list do
			if Core.Standing(building) then
				best = math.max(best, math.min(1, building.Work * 2))
			end
		end
	end
	return best
end

local function coins(state: KingdomState, memory: Core.Memory, minutes: number)
	local income, upkeep = 0, 0
	for _, rank in Core.Ranks do
		local content = Core.Content(state, rank)
		income += (state.People :: any)[rank] * PeopleConfig.Ranks[rank].Coins * (KINGDOM.LeastPay + (1 - KINGDOM.LeastPay) * content)
	end
	income *= 1 + KINGDOM.CastleCoins * state.Castle.Rank
	for _, building in state.Buildings do
		if Core.Standing(building) then
			local level = if building.Kind == "House" then 1 else building.Level
			upkeep += CityConfig[building.Kind].Upkeep * level
		end
	end
	upkeep += Layout.Of(state).WallCells * KINGDOM.WallUpkeep
	for _, soldiers in state.Army do
		upkeep += soldiers * KINGDOM.SoldierPay
	end
	local paid = upkeep
	if state.Coins < KINGDOM.PoorBelow then
		paid = math.min(upkeep, income * KINGDOM.PoorShare)
	end
	memory.Paid = if upkeep > 0 then paid / upkeep else 1
	state.Coins = math.max(0, state.Coins + (income - paid) * minutes)
	state.CoinsPerMinute = math.floor((income - paid) * 10 + 0.5) / 10
end

function Economy.Step(
	state: KingdomState,
	memory: Core.Memory,
	sensors: Types.Sensors,
	dt: number,
	events: { KingdomEvent }
)
	local minutes = dt / 60
	local layout = Layout.Of(state)
	table.clear(memory.Gained)
	table.clear(memory.Used)
	table.clear(memory.Stored)
	crew(state, memory, layout)
	gather(state, memory, sensors, minutes)

	-- Work before goods, and what the workshops want
	local happy: { [string]: number } = {}
	for _, rank in Core.Ranks do
		happy[rank] = KINGDOM.HappyWork.Least
			+ (1 - KINGDOM.HappyWork.Least) * unit(Core.Content(state, rank) / KINGDOM.HappyWork.From)
	end
	local paid = KINGDOM.UnpaidWork + (1 - KINGDOM.UnpaidWork) * memory.Paid
	local gifts: { [string]: number } = {}
	for _, gift in { "Water", "Food", "Wood", "Ore" } do
		gifts[gift] = 1 + Core.Gifts(state, "Make", gift)
	end
	local wanted: { [string]: number } = {}
	local base = memory.Base
	table.clear(base)
	for _, building in state.Buildings do
		local config = CityConfig[building.Kind]
		if building.Progress < 1 then
			building.Work, building.Lacks = 0, nil
			continue
		elseif config.Decor then
			building.Work, building.Lacks = 1, nil
			continue
		elseif building.Health < TownConfig.BrokenBelow then
			lack(building, 0, 0, "Repair")
			continue
		elseif layout.Reach[building.Id] == nil then
			lack(building, 0, 0, "Road")
			continue
		elseif building.Kind == "House" then
			continue -- see Economy.Homes
		end
		-- The weakest part is the one to name
		local work, least, name = building.Health, building.Health, "Repair" :: string?
		if config.Workers > 0 then
			local here = memory.Crew[building.Id] or 0
			work *= here
			if here < least then
				least, name = here, "Workers"
			end
			local mood = happy[config.Tier :: string]
			work *= mood
			if mood < least then
				least, name = mood, "Mood"
			end
		end
		local makes = config.Makes
		if makes and makes.From then
			local sky = weather(building, makes.From, sensors, layout, runed(state, "Rain"))
			work *= sky
			if sky < least then
				least, name = sky, if makes.From == "Water" then "Shore" else "Weather"
			end
		end
		if config.Upkeep > 0 then
			work *= paid
			if paid < least then
				least, name = paid, "Coins"
			end
		end
		if makes then
			local good = makes.Good
			local bonus = Economy.Bonus(building.Kind, building.Grid)
				* Inner.WorkAt(state, building.Kind, building.Grid, building.Plot)
				* (gifts[Core.GiftGoods[good]] or 1)
			local rate = makes.PerMinute * bonus * minutes
			local room = math.max(0, state.Limits[good] - state.Goods[good])
			if config.Uses == nil then
				-- Raw goods come in right away, as much as there is room for
				local fits = if work > 0 then math.min(1, room / (rate * work)) else 1
				bring(state, memory, good, rate * work)
				work *= fits
				if fits < least then
					least, name = fits, "Room"
				end
				local finds = config.Finds
				if finds then
					local found = finds.PerMinute * work * minutes
					bring(state, memory, finds.Good, found)
				end
			else
				local fits = if work > 0 then math.min(1, room / (rate * work)) else 1
				work *= fits
				if fits < least then
					least, name = fits, "Room"
				end
			end
		end
		lack(building, work, least, name)
		if config.Uses then
			base[building.Id] = work
			for good, amount in config.Uses do
				wanted[good] = (wanted[good] or 0) + amount * work * minutes
			end
		end
	end

	live(state, memory, dt, events)

	-- Workshops share what the people leave.
	local share: { [string]: number } = {}
	for good, amount in wanted do
		share[good] = if amount > 0 then unit(state.Goods[good] / amount) else 1
	end
	for _, building in state.Buildings do
		local config = CityConfig[building.Kind]
		local work = base[building.Id]
		if work == nil or config.Uses == nil then
			continue
		end
		local got, short = 1, nil :: string?
		for good in config.Uses do
			if share[good] < got or (share[good] == got and got < 1 and short and good < short) then
				got, short = share[good], good
			end
		end
		for good, amount in config.Uses do
			use(state, memory, good, amount * work * got * minutes)
		end
		if got < FULL then
			local before = building.Work
			if got < before or building.Lacks == nil then
				building.Lacks = short
			end
		end
		building.Work = math.floor(work * got * 100 + 0.5) / 100
		local makes = config.Makes
		if makes then
			local bonus = Economy.Bonus(building.Kind, building.Grid)
				* Inner.WorkAt(state, building.Kind, building.Grid, building.Plot)
				* (gifts[Core.GiftGoods[makes.Good]] or 1)
			local made = makes.PerMinute * bonus * work * got * minutes
			bring(state, memory, makes.Good, made)
		end
	end
	coins(state, memory, minutes)

	-- In and Out per minute, smoothed over a few seconds
	local follow = math.min(1, dt / 8)
	for _, good in Core.Goods do
		local rate = state.Rates[good]
		local into, out = (memory.Stored[good] or 0) / minutes, (memory.Used[good] or 0) / minutes
		rate.In += (into - rate.In) * follow
		rate.Out += (out - rate.Out) * follow
	end
end

-- What a house has and lacks: Work is how well its people live, Lacks the need that is met worst.
function Economy.Homes(state: KingdomState)
	local layout = Layout.Of(state)
	for _, building in state.Buildings do
		if building.Kind ~= "House" or not Core.Standing(building) or layout.Reach[building.Id] == nil then
			continue
		end
		local rank = Core.Ranks[building.Level]
		local needs = (state.Needs :: any)[rank]
		local sum, weights = 0, 0
		local least, name = FULL, nil :: string?
		for _, need in Core.NeedsOf[rank] do
			if Core.Asks(state, need.Id) then
				local met = if need.Service then Economy.Served(layout, building, need.Id) else needs[need.Id] or 1
				sum += met * need.Weight
				weights += need.Weight
				if met < least then
					least, name = met, need.Id
				end
			end
		end
		building.Work = if weights > 0 then math.floor(sum / weights * 100 + 0.5) / 100 else 1
		building.Lacks = name
	end
end

return table.freeze(Economy)
