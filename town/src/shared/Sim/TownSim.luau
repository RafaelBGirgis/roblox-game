--!strict
-- The whole town, as numbers. Pure Luau: no services, no Instances, no randomness, no clock but the `dt` it is given,
-- so the same inputs always make the same town and the `luau` CLI can test it.
--
-- `TownState` is exactly what clients receive. The few things only the simulation needs (cooldowns, which requests
-- are done, which stories were told) live in `Memory`, held beside the state in a weak table. Export saves both.
local Cave = require(script.Parent.Parent.Cave)
local BuildingConfig = require(script.Parent.Parent.Config.BuildingConfig)
local DiscoveryConfig = require(script.Parent.Parent.Config.DiscoveryConfig)
local DistrictConfig = require(script.Parent.Parent.Config.DistrictConfig)
local FestivalConfig = require(script.Parent.Parent.Config.FestivalConfig)
local GolemConfig = require(script.Parent.Parent.Config.GolemConfig)
local RequestConfig = require(script.Parent.Parent.Config.RequestConfig)
local ResidentConfig = require(script.Parent.Parent.Config.ResidentConfig)
local SaveConfig = require(script.Parent.Parent.Config.SaveConfig)
local SecretConfig = require(script.Parent.Parent.Config.SecretConfig)
local TownConfig = require(script.Parent.Parent.Config.TownConfig)
local Types = require(script.Parent.Parent.Types)

type TownState = Types.TownState
type TownEvent = Types.TownEvent
type Sensors = Types.Sensors
type Building = Types.Building
type ResourceId = Types.ResourceId
type DistrictId = Types.DistrictId
type CultureId = Types.CultureId

type Memory = {
	QuakeWait: number, -- seconds until the next landing can shake the town
	Flooded: boolean, -- "FloodStart" was sent and "FloodEnd" was not
	Short: { [ResourceId]: boolean }, -- shortages already reported
	RequestWait: number, -- seconds until the next request; goes on below 0 while there is nothing new to ask
	Finished: { [string]: number }, -- request kind → how many requests were done when it was last done
	FinishedCount: number,
	Told: { [string]: boolean }, -- stories that are only told once
	QuakeStories: number,
	NextQuakeStory: number, -- town clock
	Pending: { TownEvent }, -- from Repair and Away, sent with the next step
	ResidentWait: number, -- seconds until another resident may move in, so that they come one by one
	Held: { [string]: number }, -- festival → seconds its recipe has held
	FestivalLeft: number, -- seconds left of the one going on
	FestivalFrom: { [string]: number }, -- festival → town clock from which it can come back
	Together: boolean, -- a bridge was open in the last step
	Digging: number, -- cells dug since the last step; not saved
}

local TownSim = {}

-- Fixed orders, because the order of a dictionary is nobody's promise.
local RESOURCES: { ResourceId } = { "Water", "Food", "Wood", "Ore" }
local CULTURES: { CultureId } = { "Rain", "Sea", "Peak", "Wind", "Sun", "Rest" }

local districtOrder: { DistrictId } = {}
for id in DistrictConfig do
	table.insert(districtOrder, id)
end
table.sort(districtOrder, function(a, b)
	return DistrictConfig[a].Order < DistrictConfig[b].Order
end)

local function ordered(config: { [string]: any }): { string }
	local list: { string } = {}
	for key in config do
		table.insert(list, key)
	end
	table.sort(list, function(a, b)
		return config[a].Order < config[b].Order
	end)
	return list
end

local requestOrder = ordered(RequestConfig)
local residentOrder = ordered(ResidentConfig)
local festivalOrder = ordered(FestivalConfig)
local golemOrder = ordered(GolemConfig.Kinds)
local wonderOrder: { string } = {}
for _, kind in ordered(BuildingConfig) do
	if BuildingConfig[kind].Culture then
		table.insert(wonderOrder, kind)
	end
end

local BASE_CAPACITY = TownConfig.BaseCapacity :: { [ResourceId]: number }
local RESOURCE_NAMES: { [ResourceId]: string } = { Water = "water", Food = "food", Wood = "wood", Ore = "ore" }

local SHAKE_NAMES = { "Great Shake", "Second Wobble", "Big Bump", "Teacup Tremble", "Tuesday Thud", "Giant Hiccup" }

local CULTURE_STORIES: { [CultureId]: string } = {
	Sun = "We call ourselves Sun People now. We own forty hats.",
	Rain = "We are Rain People. Umbrellas are for tourists.",
	Sea = "We are Sea People. Even the bread is a bit salty.",
	Peak = "We are Peak People. We have nine words for brr.",
	Wind = "We are Wind People. Nobody's hat is their own.",
	Rest = "We are the Quiet People. Naps are the law.",
}

-- How to live that way; finishes "needs more days ..."
local CULTURE_WAYS: { [CultureId]: string } = {
	Sun = "in the sun",
	Rain = "in the rain",
	Sea = "in the water",
	Peak = "in the snow",
	Wind = "of running",
	Rest = "of rest",
}

local BUILDING_STORIES: { [string]: string } = {
	Hut = "We built our first hut. The floor is warm and breathes.",
	Windmill = "Our windmill turned for the first time. So did the miller.",
	Springs = "We put springs under the houses. Bedtime is chaos.",
	Dock = "We built a dock. On a giant. The fish were confused.",
	Square = "The town square opened and we danced till the soup got cold.",
	Cottage = "We built a tall house. Everyone wants the top bunk.",
	IceMine = "We dug an ice mine and found mostly ice.",
	Lantern = "The first lantern was lit. A moth became mayor for a night.",
	BridgeHouse = "The bridge house opened. Guests must wipe their feet twice.",
	SunTemple = "The Sun Temple is done. The bread rose before we did.",
	RainOrgan = "The Rain Organ played its first song. It was a wet one.",
	CoralPalace = "The Coral Palace is done. An octopus holds all the keys.",
	StarDome = "The Star Dome opened. We found a star shaped like you.",
	KiteTower = "The Kite Tower is done. We only lost one uncle.",
	DreamGarden = "The Dream Garden opened. The opening speech is still asleep.",
	MushroomCellar = "We planted mushrooms inside you. You said it tickles.",
	DripWell = "We dug a well in your chest. The water tastes of rain and rock.",
	Burrow = "Somebody lives right under your heart now. They sleep very well.",
	HeartForge = "The Heart Forge is lit. The hammer keeps time with your heart.",
	EchoHall = "The Echo Hall opened. We sang, and all of you sang back.",
	CaveLamp = "We hung a lamp inside you. Now you glow when you yawn.",
	Pond = "Admiral has a pond now. He inspects it daily.",
	Statue = "We put up a statue of you. The pigeons are very small.",
}

local SHORTAGE_STORIES: { [ResourceId]: string } = {
	Water = "The Long Thirst: we licked the morning dew.",
	Food = "The Hungry Days: we made soup out of soup spoons.",
}

local memories: { [TownState]: Memory } = setmetatable({}, { __mode = "k" }) :: any

local function memoryOf(state: TownState): Memory
	local memory = memories[state]
	if memory == nil then
		memory = {
			QuakeWait = 0,
			Flooded = false,
			Short = {},
			RequestWait = 0,
			Finished = {},
			FinishedCount = 0,
			Told = {},
			QuakeStories = 0,
			NextQuakeStory = 0,
			Pending = {},
			ResidentWait = 0,
			Held = {},
			FestivalLeft = 0,
			FestivalFrom = {},
			Together = false,
			Digging = 0,
		}
		memories[state] = memory
	end
	return memory
end

-- Clamps to 0..1; NaN becomes 0.
local function unit(value: number): number
	return if value > 0 then math.min(value, 1) else 0
end

local function isFinished(building: Building): boolean
	return building.Progress >= 1
end

local function isWorking(building: Building): boolean
	return isFinished(building) and building.Health >= TownConfig.BrokenBelow
end

local function people(state: TownState): number
	return math.floor(state.Population + 1e-6)
end

-- What the residents who live here add up to for one kind of gift.
local function gifts(state: TownState, kind: string, resource: ResourceId?): number
	local total = 0
	for _, id in state.Residents do
		local gift = ResidentConfig[id].Gift
		if gift.Kind == kind and gift.Resource == resource then
			total += gift.Amount
		end
	end
	return total
end

local function findBuilding(state: TownState, buildingId: number): (Building?, number?)
	for index, building in state.Buildings do
		if building.Id == buildingId then
			return building, index
		end
	end
	return nil, nil
end

local function buildingAt(state: TownState, district: DistrictId, plot: number): Building?
	for _, building in state.Buildings do
		if building.District == district and building.Plot == plot then
			return building
		end
	end
	return nil
end

-- How many of a kind are finished, and how many stand in all.
local function countKind(state: TownState, kind: string): (number, number)
	local finished, total = 0, 0
	for _, building in state.Buildings do
		if building.Kind == kind then
			total += 1
			if isFinished(building) then
				finished += 1
			end
		end
	end
	return finished, total
end

-- Whether this kind of building can stand in this district at all: weather outside, a roof of stone inside.
function TownSim.CanStand(kind: string, district: DistrictId): boolean
	local place = BuildingConfig[kind].Place
	return place == nil or (place == "Inside") == (DistrictConfig[district].Inside == true)
end

-- Housing and Capacity follow from the working buildings.
local function refresh(state: TownState)
	local housing = 0
	for _, resource in RESOURCES do
		state.Capacity[resource] = BASE_CAPACITY[resource]
	end
	for _, building in state.Buildings do
		if isWorking(building) then
			local config = BuildingConfig[building.Kind]
			housing += config.Housing or 0
			if config.Capacity then
				for resource, amount in config.Capacity do
					state.Capacity[resource] += amount
				end
			end
		end
	end
	state.Housing = housing
end

-- Never lifts a resource over its capacity, but keeps what was already there when a store breaks.
local function give(state: TownState, resource: ResourceId, amount: number)
	local have = state.Resources[resource]
	state.Resources[resource] = math.max(have, math.min(have + amount, state.Capacity[resource]))
end

local function addLegend(state: TownState, text: string)
	table.insert(state.Legends, text)
	while #state.Legends > TownConfig.MaxLegends do
		table.remove(state.Legends, 1)
	end
end

local function tell(state: TownState, events: { TownEvent }, text: string)
	addLegend(state, text)
	table.insert(events, { Kind = "Legend", Text = text })
end

local function tellOnce(state: TownState, events: { TownEvent }, key: string, text: string)
	local told = memoryOf(state).Told
	if not told[key] then
		told[key] = true
		tell(state, events, text)
	end
end

-- Quakes ---------------------------------------------------------------------------------------------

local function quake(state: TownState, memory: Memory, impact: number, events: { TownEvent })
	memory.QuakeWait = TownConfig.QuakeCooldown
	state.Totals.Quakes += 1
	table.insert(events, { Kind = "Quake", Amount = impact })

	-- Each set of springs removes its share of what is left. Read before any damage is done.
	local passes: { [DistrictId]: number } = {}
	for _, building in state.Buildings do
		local guard = BuildingConfig[building.Kind].QuakeGuard
		if guard and isWorking(building) then
			passes[building.District] = (passes[building.District] or 1) * (1 - guard * building.Health)
		end
	end

	local strength = (impact - TownConfig.QuakeFrom)
		/ (1 - TownConfig.QuakeFrom)
		* (1 - unit(gifts(state, "QuakeGuard")))
	local broken: Building? = nil
	for _, building in state.Buildings do
		local damage = TownConfig.QuakeDamage
			* strength
			* DistrictConfig[building.District].QuakeShare
			* BuildingConfig[building.Kind].Fragile
			* (passes[building.District] or 1)
		local sturdy = BuildingConfig[building.Kind].Decor == true
		if not sturdy and isFinished(building) and damage > 0 and building.Health > 0 then
			local worked = isWorking(building)
			building.Health = math.max(0, building.Health - damage)
			if worked and not isWorking(building) then
				broken = broken or building
				table.insert(events, { Kind = "Broken", BuildingId = building.Id })
			else
				table.insert(events, { Kind = "Damaged", BuildingId = building.Id })
			end
		end
	end

	if broken and state.Clock >= memory.NextQuakeStory then
		memory.NextQuakeStory = state.Clock + TownConfig.QuakeLegendSeconds
		local name = SHAKE_NAMES[memory.QuakeStories % #SHAKE_NAMES + 1]
		memory.QuakeStories += 1
		tell(state, events, `The {name} broke our {string.lower(BuildingConfig[broken.Kind].Name)}.`)
	end
end

-- Goods ----------------------------------------------------------------------------------------------

-- What came in this step, counted even when the stores are full, so "Gain:" requests can always be finished.
local function produce(state: TownState, sensors: Sensors, dt: number): { [ResourceId]: number }
	local gained: { [ResourceId]: number } = { Water = 0, Food = 0, Wood = 0, Ore = 0 }
	local rainCaught = false
	local tradeRate = TownConfig.TradeRate

	for _, building in state.Buildings do
		if not isWorking(building) then
			continue
		end
		local config = BuildingConfig[building.Kind]
		local district = DistrictConfig[building.District]
		tradeRate += (config.TradeBonus or 0) * building.Health
		local makes = config.Makes
		if makes then
			local strength = 1
			if makes.From == "Sun" then
				strength = unit(sensors.Sun) * district.SunShare
			elseif makes.From == "Rain" then
				strength = unit(sensors.Rain) * district.RainShare
				rainCaught = true
			elseif makes.From == "Speed" then
				strength = unit(sensors.Speed) * district.WindShare
			elseif makes.From == "Submerged" then
				strength = unit(sensors.Submerged)
			elseif makes.From == "Cold" then
				strength = unit(sensors.Cold)
			elseif makes.From == "Heart" then
				strength = TownConfig.HeartAtRest + (1 - TownConfig.HeartAtRest) * unit(sensors.Speed)
			end
			gained[makes.Resource] += makes.Rate * strength * building.Health * (1 + gifts(
				state,
				"Make",
				makes.Resource
			)) * dt
		end
	end

	if not rainCaught then
		gained.Water += TownConfig.BareRainRate * unit(sensors.Rain) * dt
	end
	local gathering: any = sensors.Gathering
	if gathering and gained[gathering] then
		gained[gathering] += TownConfig.GatherRate * dt
	end
	if sensors.Friend then
		local scarcest: ResourceId = "Water"
		local lowest = math.huge
		for _, resource in RESOURCES do
			local share = state.Resources[resource] / state.Capacity[resource]
			if share < lowest then
				scarcest, lowest = resource, share
			end
		end
		gained[scarcest] += tradeRate * (1 + gifts(state, "Trade")) * dt
	end

	for _, resource in RESOURCES do
		give(state, resource, gained[resource])
	end
	return gained
end

local function consume(state: TownState, memory: Memory, dt: number, events: { TownEvent })
	local needs: { [ResourceId]: number } = { Water = TownConfig.WaterPerPerson, Food = TownConfig.FoodPerPerson }
	for _, resource in RESOURCES do
		local rate = needs[resource]
		if rate == nil then
			continue
		end
		local left = math.max(0, state.Resources[resource] - rate * state.Population * dt)
		state.Resources[resource] = left
		if left <= 0 and not memory.Short[resource] then
			memory.Short[resource] = true
			table.insert(events, { Kind = "Shortage", Resource = resource })
			tellOnce(state, events, "Short" .. resource, SHORTAGE_STORIES[resource])
		elseif left > BASE_CAPACITY[resource] * 0.2 then
			memory.Short[resource] = nil
		end
	end
end

local function flood(state: TownState, memory: Memory, sensors: Sensors, dt: number, events: { TownEvent })
	local rain = unit(sensors.Rain)
	local change = 0
	if rain <= 0 then
		change -= TownConfig.FloodDrain
	elseif state.Resources.Water >= state.Capacity.Water then
		change += TownConfig.FloodFromRain * rain
	end
	for _, building in state.Buildings do
		if isWorking(building) then
			change -= (BuildingConfig[building.Kind].FloodDrain or 0) * building.Health
		end
	end
	state.Flood = unit(state.Flood + change * dt)

	if not memory.Flooded and state.Flood >= TownConfig.FloodStartAt then
		memory.Flooded = true
		table.insert(events, { Kind = "FloodStart" })
		tellOnce(state, events, "Flood", "The Wet Week: the baker delivered by bathtub.")
	elseif memory.Flooded and state.Flood <= TownConfig.FloodEndAt then
		memory.Flooded = false
		table.insert(events, { Kind = "FloodEnd" })
	end

	if state.Flood > TownConfig.FloodDamageAbove then
		for _, building in state.Buildings do
			-- No water gets into the chest
			if isFinished(building) and not DistrictConfig[building.District].Inside then
				local worked = isWorking(building)
				building.Health = math.max(0, building.Health - TownConfig.FloodDamage * dt)
				if worked and not isWorking(building) then
					table.insert(events, { Kind = "Broken", BuildingId = building.Id })
				end
			end
		end
	end
end

-- Buildings go up, and mend themselves while the giant rests.
local function construct(state: TownState, resting: boolean, dt: number, events: { TownEvent })
	local mending = TownConfig.SelfRepair * (1 + gifts(state, "Repair")) * dt
	for _, building in state.Buildings do
		if not isFinished(building) then
			building.Progress = math.min(1, building.Progress + dt / BuildingConfig[building.Kind].BuildSeconds)
			if isFinished(building) then
				table.insert(events, { Kind = "Built", BuildingId = building.Id })
				local story = BUILDING_STORIES[building.Kind]
				if story then
					tellOnce(state, events, "Built" .. building.Kind, story)
				end
			end
		elseif resting and building.Health < 1 then
			local worked = isWorking(building)
			building.Health = math.min(1, building.Health + mending)
			if not worked and isWorking(building) then
				table.insert(events, { Kind = "Repaired", BuildingId = building.Id })
			end
		end
	end
end

-- People ---------------------------------------------------------------------------------------------

local function moodTarget(state: TownState, resting: boolean): number
	local weights = TownConfig.Mood
	local target = weights.Base
	if state.Resources.Water <= 0 then
		target -= weights.NoWater
	end
	if state.Resources.Food <= 0 then
		target -= weights.NoFood
	end
	target -= weights.Homeless * unit(1 - state.Housing / state.Population)
	target -= weights.Flood * state.Flood

	local missing, finished, cheer, decor = 0, 0, 0, 0
	for _, building in state.Buildings do
		if BuildingConfig[building.Kind].Decor then
			decor += if isWorking(building) then BuildingConfig[building.Kind].Mood or 0 else 0
			continue
		end
		if isFinished(building) then
			finished += 1
			missing += 1 - building.Health
		end
		if isWorking(building) then
			local config = BuildingConfig[building.Kind]
			cheer += (config.Mood or 0) * building.Health
			if resting then
				cheer += (config.RestMood or 0) * building.Health
			end
		end
	end
	if finished > 0 then
		target -= weights.Damage * missing / finished
	end
	target += math.min(cheer, weights.MaxFromBuildings) + math.min(decor, weights.MaxFromDecor)
	if resting then
		target += weights.Rest
	end
	target += gifts(state, "Mood")
	if state.Festival then
		target += FestivalConfig[state.Festival].Mood
	end
	return unit(target)
end

local function live(state: TownState, resting: boolean, dt: number, events: { TownEvent })
	local target = moodTarget(state, resting)
	local move = TownConfig.MoodSpeed * dt
	state.Mood = unit(state.Mood + math.clamp(target - state.Mood, -move, move))

	local before = people(state)
	if state.Mood < TownConfig.LeaveMood then
		state.Population = math.max(TownConfig.MinPopulation, state.Population - dt / TownConfig.LeaveSeconds)
	elseif
		state.Mood >= TownConfig.ArrivalMood
		and state.Population < state.Housing
		and state.Resources.Water > 0
		and state.Resources.Food > 0
	then
		local pace = (0.4 + state.Mood) * (1 + gifts(state, "Arrivals")) / TownConfig.ArrivalSeconds
		state.Population = math.min(state.Housing, state.Population + dt * pace)
	end
	local now = people(state)
	state.MostPeople = math.max(state.MostPeople, now)
	if now > before then
		table.insert(events, { Kind = "Arrived", Amount = now - before })
	elseif now < before then
		table.insert(events, { Kind = "Left", Amount = before - now })
		tellOnce(state, events, "Left", "Some of us packed up and moved to a quieter giant.")
	end
end

local function grow(state: TownState, events: { TownEvent })
	local count = state.MostPeople
	-- Land and size are never taken back.
	for _, id in districtOrder do
		local district = DistrictConfig[id]
		if not state.Unlocked[id] and count >= district.UnlockPopulation then
			state.Unlocked[id] = true
			table.insert(events, { Kind = "DistrictUnlocked", District = id })
			local where = string.lower(district.Name)
			tellOnce(state, events, id, `Brave explorers reached the {where} and planted a flag.`)
		end
	end
	while state.Tier < #TownConfig.Tiers and count >= TownConfig.Tiers[state.Tier + 1].Population do
		state.Tier += 1
		table.insert(events, { Kind = "TierUp", Amount = state.Tier })
		local name = string.lower(TownConfig.Tiers[state.Tier].Name)
		tellOnce(state, events, "Tier" .. state.Tier, `We are a {name} now! Our giant grew with pride.`)
	end
end

local function remember(state: TownState, sensors: Sensors, resting: boolean, dt: number, events: { TownEvent })
	local rates = TownConfig.CultureRates
	local before = TownSim.MainCulture(state)
	local culture = state.Culture
	culture.Sun += rates.Sun * unit(sensors.Sun) * dt
	culture.Rain += rates.Rain * unit(sensors.Rain) * dt
	culture.Sea += rates.Sea * unit(sensors.Submerged) * dt
	culture.Peak += rates.Peak * unit(sensors.Cold) * dt
	culture.Wind += rates.Wind * unit(sensors.Speed) * dt
	culture.Rest += if resting then rates.Rest * dt else 0

	local now = TownSim.MainCulture(state)
	if now and now ~= before then
		tellOnce(state, events, "Culture" .. now, CULTURE_STORIES[now])
	end
	if sensors.Submerged > TownConfig.FeelAbove then
		tellOnce(state, events, "Swim", "The day we swam, a fish moved in upstairs.")
	end
	if sensors.Cold > TownConfig.FeelAbove then
		tellOnce(state, events, "Snow", "We touched snow. Grandpa put some in his pocket for later.")
	end
	if sensors.Friend then
		tellOnce(state, events, "Friend", "We met neighbours on another giant and swapped hats.")
	end
end

-- Discoveries, festivals and residents ---------------------------------------------------------------

local function explore(state: TownState, memory: Memory, sensors: Sensors, dt: number, events: { TownEvent })
	local totals = state.Totals
	if sensors.Night then
		totals.NightSeconds += dt
	end
	if sensors.Friend then
		totals.FriendSeconds += dt
		if not memory.Together then
			totals.Visitors += 1
		end
	end
	memory.Together = sensors.Friend

	local place = sensors.At
	local discovery = if place then DiscoveryConfig[place] else nil
	if place and discovery and not state.Discoveries[place] and (sensors.Night or not discovery.NightOnly) then
		state.Discoveries[place] = true
		-- The event carries the story, so no "Legend" event repeats it.
		addLegend(state, discovery.Story)
		table.insert(events, { Kind = "Discovery", Id = place, Text = discovery.Story })
	end
end

local function feelsLike(sensors: Sensors, need: { [string]: number }): boolean
	for name, least in need do
		local value: any = if name == "Still" then sensors.StillSeconds else (sensors :: any)[name]
		if type(value) == "boolean" then
			value = if value then 1 else 0
		end
		if type(value) ~= "number" or not (value >= least) then
			return false
		end
	end
	return true
end

-- Whoever stays to the end gets the whole reward; a feast that is cut short leaves its share of it.
local function endFestival(state: TownState, memory: Memory, id: string, events: { TownEvent })
	local config = FestivalConfig[id]
	local share = 1 - unit(memory.FestivalLeft / config.Seconds)
	state.Festival = nil
	memory.FestivalLeft = 0
	memory.FestivalFrom[id] = state.Clock + TownConfig.FestivalRestSeconds
	for resource, amount in config.Reward do
		give(state, resource :: ResourceId, amount * share)
	end
	table.insert(events, { Kind = "FestivalEnd", Id = id })
end

local function celebrate(
	state: TownState,
	memory: Memory,
	sensors: Sensors,
	shaken: boolean,
	dt: number,
	events: { TownEvent }
)
	local disturbed = shaken or sensors.Speed > TownConfig.FestivalBreakSpeed
	local current = state.Festival
	if current then
		if not disturbed then
			memory.FestivalLeft -= dt
		end
		if disturbed or memory.FestivalLeft <= 1e-6 then
			endFestival(state, memory, current, events)
		end
		return
	end

	local working: { [string]: boolean } = {}
	for _, building in state.Buildings do
		if isWorking(building) then
			working[building.Kind] = true
		end
	end
	-- Of two that are ready together, the later in the book asks for more and is the rarer one.
	local ready: string? = nil
	for _, id in festivalOrder do
		local config = FestivalConfig[id]
		if
			working.Square
			and (config.Building == nil or working[config.Building])
			and not disturbed
			and state.Clock >= (memory.FestivalFrom[id] or 0)
			and feelsLike(sensors, config.Need)
		then
			local held = (memory.Held[id] or 0) + dt
			memory.Held[id] = held
			if held >= config.HoldSeconds - 1e-6 then
				ready = id
			end
		else
			memory.Held[id] = nil
		end
	end
	if ready then
		table.clear(memory.Held)
		state.Festival = ready
		memory.FestivalLeft = FestivalConfig[ready].Seconds
		state.Festivals[ready] = (state.Festivals[ready] or 0) + 1
		table.insert(events, { Kind = "FestivalStart", Id = ready })
		tellOnce(state, events, "Festival" .. ready, FestivalConfig[ready].Story)
	end
end

local function hasReason(state: TownState, resident: ResidentConfig.Resident): boolean
	local when = resident.When
	local amount = 0
	if when.Kind == "Population" then
		amount = people(state)
	elseif when.Kind == "Culture" then
		amount = state.Culture[when.Id :: CultureId] or 0
	elseif when.Kind == "Building" then
		amount = countKind(state, when.Id or "")
	elseif when.Kind == "Discovery" then
		for _ in state.Discoveries do
			amount += 1
		end
	elseif when.Kind == "Festivals" then
		for _, times in state.Festivals do
			amount += times
		end
	elseif when.Kind == "Quakes" then
		amount = state.Totals.Quakes
	elseif when.Kind == "Friends" then
		amount = state.Totals.FriendSeconds
	elseif when.Kind == "Night" then
		amount = state.Totals.NightSeconds
	elseif when.Kind == "Age" then
		amount = state.Clock
	elseif when.Kind == "Dug" then
		for id, cave in state.Caves do
			local shape = Cave.Shape(id)
			if shape then
				local _, found = string.gsub(cave.Found, "1", "")
				local _, born = string.gsub(Cave.Start(shape), "1", "")
				amount += found - born
			end
		end
	elseif when.Kind == "Decor" then
		for _, building in state.Buildings do
			amount += if BuildingConfig[building.Kind].Decor and isFinished(building) then 1 else 0
		end
	end
	return amount >= when.Amount
end

local function welcome(state: TownState, memory: Memory, dt: number, events: { TownEvent })
	memory.ResidentWait = math.max(0, memory.ResidentWait - dt)
	if memory.ResidentWait > 0 then
		return
	end
	for _, id in residentOrder do
		local resident = ResidentConfig[id]
		if not table.find(state.Residents, id) and hasReason(state, resident) then
			table.insert(state.Residents, id)
			memory.ResidentWait = TownConfig.ResidentGapSeconds
			table.insert(events, { Kind = "Resident", Id = id, Text = resident.Hello })
			return
		end
	end
end

-- Says so once when a wonder or a new stone comes within reach. A giant without a player can choose neither.
local function dream(state: TownState, events: { TownEvent })
	if state.TownId < 0 then
		return
	end
	for _, kind in wonderOrder do
		local config = BuildingConfig[kind]
		if people(state) >= config.UnlockPopulation and TownSim.CultureProgress(state, kind) >= 1 then
			tellOnce(state, events, "Dream" .. kind, `We dreamed up a {config.Name}. We know how to build it now!`)
		end
	end
	for _, kind in golemOrder do
		local config = GolemConfig.Kinds[kind]
		if config.UnlockPopulation > 0 and state.MostPeople >= config.UnlockPopulation then
			tellOnce(state, events, "Golem" .. kind, `You could be made of {config.Name} now. We had a vote.`)
		end
	end
end

-- Requests -------------------------------------------------------------------------------------------

local function splitGoal(goal: string): (string, string)
	local name, argument = string.match(goal, "^(%a+):(%a+)$")
	return name or goal, argument or ""
end

-- How many rows below the cave of birth the deepest cave of the town reaches.
local function depth(state: TownState): number
	local deepest = 0
	for id, cave in state.Caves do
		local shape = Cave.Shape(id)
		local first = if shape then string.find(cave.Dug, "1", 1, true) else nil
		local start = if shape then string.find(Cave.Start(shape), "1", 1, true) else nil
		if shape and first and start then
			local _, row = Cave.At(shape, first)
			local _, from = Cave.At(shape, start)
			deepest = math.max(deepest, from - row)
		end
	end
	return deepest
end

-- How much rock can still be dug, without taking anything down, and the lowest row that digging gets to.
local function rockLeft(state: TownState): (number, number)
	local count, lowest = 0, math.huge
	for id, cave in state.Caves do
		local shape = Cave.Shape(id)
		if shape and state.Unlocked[id] then
			for cell, steps in Cave.Survey(shape, cave.Dug, state.Buildings, id).Steps do
				count += if steps > 0 then 1 else 0
				local _, row = Cave.At(shape, cell)
				lowest = math.min(lowest, row)
			end
		end
	end
	return count, lowest
end

-- Whether `wanted` more of a kind find a place, in the open or in a cave that can still be dug.
local function hasRoom(state: TownState, kind: string, wanted: number): boolean
	for _, id in districtOrder do
		if state.Unlocked[id] and state.Caves[id] == nil and TownSim.CanStand(kind, id) then
			wanted -= #DistrictConfig[id].Plots
			for _, building in state.Buildings do
				wanted += if building.District == id then 1 else 0
			end
		end
	end
	for id, cave in state.Caves do
		local shape = Cave.Shape(id)
		if shape == nil or not state.Unlocked[id] or not TownSim.CanStand(kind, id) then
			continue
		end
		local dug, buildings = cave.Dug, table.clone(state.Buildings)
		while wanted > 0 do
			local plot, cells = Cave.FindRoom(shape, dug, buildings, id, kind)
			if plot == nil then
				break
			end
			for _, cell in cells do
				dug = Cave.Set(dug, cell, true)
			end
			table.insert(buildings, { Id = 0, Kind = kind, District = id, Plot = plot, Health = 1, Progress = 0 })
			wanted -= 1
		end
	end
	return wanted <= 0
end

-- False when the giant could not do this now, whatever they tried.
local function isPossible(state: TownState, kind: string): boolean
	local request = RequestConfig[kind]
	local goal, argument = splitGoal(request.Goal)
	if goal == "Dig" then
		local open = state.Request
		local done = if open and open.Kind == kind then open.Progress else 0
		local left = rockLeft(state) + memoryOf(state).Digging -- what was just dug is counted later in this step
		return left >= request.Amount * (1 - done) - 1e-6
	elseif goal == "Deep" then
		local _, lowest = rockLeft(state)
		return depth(state) >= request.Amount or lowest == 1
	end
	if goal ~= "Build" then
		return true
	end
	local config = BuildingConfig[argument]
	if config == nil then
		return false
	end
	local _, total = countKind(state, argument)
	if total >= request.Amount then
		return true
	end
	if people(state) < config.UnlockPopulation or TownSim.CultureProgress(state, argument) < 1 then
		return false
	end
	for resource, amount in TownSim.CostOf(state, argument) do
		if amount > state.Capacity[resource] then
			return false
		end
	end
	return hasRoom(state, argument, request.Amount - total)
end

local function pickRequest(state: TownState, memory: Memory): string?
	for _, kind in requestOrder do
		if memory.Finished[kind] == nil and isPossible(state, kind) then
			return kind
		end
	end
	if memory.RequestWait > -TownConfig.RepeatGapSeconds then
		return nil
	end
	-- Everything new is done or out of reach: the one they have not asked for the longest.
	local best: string? = nil
	local oldest = math.huge
	for _, kind in requestOrder do
		local finished = memory.Finished[kind]
		if finished and RequestConfig[kind].Repeat and finished < oldest and isPossible(state, kind) then
			best, oldest = kind, finished
		end
	end
	return best
end

local function requestGain(
	state: TownState,
	goalText: string,
	sensors: Sensors,
	gained: { [ResourceId]: number },
	dt: number
): (number, boolean)
	local goal, argument = splitGoal(goalText)
	if goal == "Build" then
		return countKind(state, argument), true
	elseif goal == "Dig" then
		return memoryOf(state).Digging, false
	elseif goal == "Deep" then
		return depth(state), true
	elseif goal == "Gain" then
		return gained[argument :: ResourceId] or 0, false
	elseif goal == "Feel" then
		local value = (sensors :: any)[argument]
		return if type(value) == "number" and value > TownConfig.FeelAbove then dt else 0, false
	elseif goal == "Rest" then
		return if sensors.StillSeconds > 0 then math.min(dt, sensors.StillSeconds) else 0, false
	elseif goal == "Friend" then
		return if sensors.Friend then dt else 0, false
	end
	return 0, false
end

local function ask(
	state: TownState,
	memory: Memory,
	sensors: Sensors,
	gained: { [ResourceId]: number },
	dt: number,
	events: { TownEvent }
)
	-- A giant without a player cannot go anywhere, so nobody asks.
	if state.TownId < 0 then
		return
	end

	local open = state.Request
	if open and not isPossible(state, open.Kind) then
		state.Request = nil
		open = nil
	end
	if open == nil then
		memory.RequestWait -= dt
		if memory.RequestWait <= 0 then
			local kind = pickRequest(state, memory)
			if kind then
				state.Request = { Id = state.NextRequestId, Kind = kind, Progress = 0 }
				state.NextRequestId += 1
				table.insert(events, { Kind = "RequestNew", Text = RequestConfig[kind].Text })
			end
		end
		return
	end

	local config = RequestConfig[open.Kind]
	local amount, isTotal = requestGain(state, config.Goal, sensors, gained, dt)
	open.Progress = unit((if isTotal then 0 else open.Progress) + amount / config.Amount)
	if open.Progress >= 1 - 1e-6 then
		memory.FinishedCount += 1
		memory.Finished[open.Kind] = memory.FinishedCount
		memory.RequestWait = TownConfig.RequestGapSeconds
		state.Request = nil
		for resource, reward in config.Reward do
			give(state, resource, reward)
		end
		table.insert(events, { Kind = "RequestDone", Text = config.Done })
		if open.Kind == "HoldStill" then
			tellOnce(state, events, "Festival", "The Still Festival: not one plate was dropped.")
		end
	end
end

-- Public ---------------------------------------------------------------------------------------------

function TownSim.new(townId: number, name: string): TownState
	local unlocked = {} :: { [DistrictId]: boolean }
	for _, id in districtOrder do
		unlocked[id] = DistrictConfig[id].UnlockPopulation <= TownConfig.StartPopulation
	end
	local caves: { [DistrictId]: { Dug: string, Found: string } } = {}
	for _, id in districtOrder do
		local shape = Cave.Shape(id)
		if shape then
			-- What is open from birth holds no secrets
			caves[id] = { Dug = Cave.Start(shape), Found = Cave.Start(shape) }
		end
	end
	local state: TownState = {
		TownId = townId,
		Name = name,
		Population = TownConfig.StartPopulation,
		Housing = 0,
		Mood = TownConfig.Mood.Base,
		Resources = table.clone(TownConfig.StartResources) :: any,
		Capacity = table.clone(TownConfig.BaseCapacity) :: any,
		Buildings = {},
		Unlocked = unlocked,
		Culture = { Sun = 0, Rain = 0, Sea = 0, Peak = 0, Wind = 0, Rest = 0 } :: any,
		Tier = 1,
		Request = nil,
		Flood = 0,
		Legends = {},
		NextBuildingId = 1,
		NextRequestId = 1,
		Clock = 0,
		Residents = {},
		Festivals = {},
		Festival = nil,
		Discoveries = {},
		Caves = caves,
		Golem = GolemConfig.Default,
		MostPeople = TownConfig.StartPopulation,
		Totals = { Quakes = 0, FriendSeconds = 0, NightSeconds = 0, Visitors = 0 },
	}
	return state
end

-- Moves the town `dt` seconds on. Returns what happened, in order.
function TownSim.Step(state: TownState, sensors: Sensors, dt: number): { TownEvent }
	local memory = memoryOf(state)
	local events = memory.Pending
	memory.Pending = {}
	if not (dt > 0 and dt < math.huge) then
		return events
	end
	state.Clock += dt
	local resting = sensors.StillSeconds >= TownConfig.RestSeconds

	memory.QuakeWait -= dt
	local impact = unit(sensors.Impact)
	local shaken = impact > TownConfig.QuakeFrom and memory.QuakeWait <= 0
	if shaken then
		quake(state, memory, impact, events)
	end
	construct(state, resting, dt, events)
	refresh(state)
	local gained = produce(state, sensors, dt)
	flood(state, memory, sensors, dt, events)
	consume(state, memory, dt, events)
	refresh(state)
	live(state, resting, dt, events)
	grow(state, events)
	remember(state, sensors, resting, dt, events)
	explore(state, memory, sensors, dt, events)
	celebrate(state, memory, sensors, shaken, dt, events)
	welcome(state, memory, dt, events)
	dream(state, events)
	ask(state, memory, sensors, gained, dt, events)
	memory.Digging = 0
	return events
end

-- What a building costs this town today.
function TownSim.CostOf(state: TownState, kind: string): { [ResourceId]: number }
	local cost = table.clone(BuildingConfig[kind].Cost)
	local off = unit(gifts(state, "Cost"))
	if cost.Wood and off > 0 then
		cost.Wood = math.ceil(cost.Wood * (1 - off) - 1e-6)
	end
	return cost
end

-- 0..1 towards the culture points a wonder asks for; 1 for a building that asks for none.
function TownSim.CultureProgress(state: TownState, kind: string): number
	local config = BuildingConfig[kind]
	if config == nil or config.Culture == nil or config.CulturePoints == nil then
		return 1
	end
	return unit((state.Culture[config.Culture] or 0) / config.CulturePoints)
end

-- Whether it can be built there now; if not, a reason to show the player.
function TownSim.CanBuild(state: TownState, kind: string, district: DistrictId, plot: number): (boolean, string?)
	local config = BuildingConfig[kind]
	local land = DistrictConfig[district]
	if config == nil or land == nil or land.Plots[plot] == nil then
		return false, "We can't build that there."
	end
	if not TownSim.CanStand(kind, district) then
		return false,
			if config.Place == "Inside"
				then `The {config.Name} belongs inside you, in the chest.`
				else `The {config.Name} needs the open sky.`
	end
	if people(state) < config.UnlockPopulation then
		return false, `We need {config.UnlockPopulation} people to build that.`
	end
	local culture = config.Culture
	if culture then
		local _, total = countKind(state, kind)
		if total > 0 then
			return false, `One {config.Name} is plenty.`
		end
		if TownSim.CultureProgress(state, kind) < 1 then
			return false, `The {config.Name} needs more days {CULTURE_WAYS[culture]}.`
		end
	end
	if not state.Unlocked[district] then
		return false, `We need {land.UnlockPopulation} people to settle there.`
	end
	local shape, cave = Cave.Shape(district), state.Caves[district]
	if shape and cave then
		local fits, problem = Cave.Fits(shape, cave.Dug, state.Buildings, district, kind, plot)
		if not fits then
			return false, problem
		end
	elseif buildingAt(state, district, plot) then
		return false, "Something already stands there."
	end
	local cost = TownSim.CostOf(state, kind)
	for _, resource in RESOURCES do
		local missing = (cost[resource] or 0) - state.Resources[resource]
		if missing > 0 then
			return false, `We need {math.ceil(missing)} more {RESOURCE_NAMES[resource]}.`
		end
	end
	return true, nil
end

function TownSim.Build(state: TownState, kind: string, district: DistrictId, plot: number): (boolean, string?)
	local allowed, reason = TownSim.CanBuild(state, kind, district, plot)
	if not allowed then
		return false, reason
	end
	for resource, amount in TownSim.CostOf(state, kind) do
		state.Resources[resource] -= amount
	end
	table.insert(state.Buildings, {
		Id = state.NextBuildingId,
		Kind = kind,
		District = district,
		Plot = plot,
		Health = 1,
		Progress = 0,
	})
	state.NextBuildingId += 1
	return true, nil
end

-- What was buried in a cell, if it has not been found yet.
local function unearth(state: TownState, district: DistrictId, cell: number, events: { TownEvent })
	local cave = state.Caves[district]
	if string.sub(cave.Found, cell, cell) == "1" then
		return
	end
	cave.Found = Cave.Set(cave.Found, cell, true)
	local id = Cave.Secret(state.TownId, district, cell)
	if id == nil then
		return
	end
	local secret = SecretConfig[id]
	for resource, amount in secret.Gives do
		state.Resources[resource] += amount -- more than the stores hold, if need be: it never comes back
	end
	state.Mood = unit(state.Mood + (secret.Mood or 0))
	local text = secret.Texts[cell % #secret.Texts + 1]
	-- The event carries the text, so no "Legend" event repeats it.
	local told = memoryOf(state).Told
	if secret.Legend == "Always" or (secret.Legend == "First" and not told["Secret" .. id]) then
		told["Secret" .. id] = true
		addLegend(state, text)
	end
	table.insert(events, { Kind = "Secret", District = district, Amount = cell, Id = id, Text = text })
end

-- Digs out cells of a cave, or fills them with rock again, as many of them as can be, in whatever order works. Returns
-- how many cells changed; if none did, a reason to show the player, or nil when there was nothing to do. The events
-- come with the next step.
function TownSim.Dig(state: TownState, district: DistrictId, cells: { number }, fill: boolean): (number, string?)
	local shape, cave = Cave.Shape(district), state.Caves[district]
	if shape == nil or cave == nil then
		return 0, "There is no rock to dig there."
	elseif not state.Unlocked[district] then
		return 0, `We need {DistrictConfig[district].UnlockPopulation} people to settle there.`
	end
	local left: { number } = {}
	local seen: { [number]: boolean } = {}
	for _, cell in cells do
		if
			type(cell) == "number"
			and cell >= 1
			and cell <= shape.Columns * shape.Rows
			and cell == math.floor(cell)
			and not seen[cell]
		then
			seen[cell] = true
			table.insert(left, cell)
		end
	end

	local events = memoryOf(state).Pending
	local changed: { number } = {}
	local reason: string? = nil
	local before = -1
	-- A cell that can't be dug yet may touch a cave once the others are gone
	while #left > 0 and #changed > before do
		before = #changed
		reason = nil
		local waiting: { number } = {}
		for _, cell in left do
			local allowed, problem = (if fill then Cave.CanFill else Cave.CanDig)(
				shape,
				cave.Dug,
				state.Buildings,
				district,
				cell
			)
			if allowed then
				cave.Dug = Cave.Set(cave.Dug, cell, not fill)
				table.insert(changed, cell)
			else
				reason = reason or problem
				table.insert(waiting, cell)
			end
		end
		left = waiting
	end
	if #changed == 0 then
		return 0, reason
	end
	table.insert(events, { Kind = "Dug", District = district, Cells = changed, Amount = if fill then 0 else 1 })
	if not fill then
		memoryOf(state).Digging += #changed
		tellOnce(state, events, "Dig", "Our first dig! You giggled, and we all held on.")
		for _, cell in changed do
			unearth(state, district, cell, events)
		end
	end
	return #changed, nil
end

-- Wood for a full repair; nil when there is nothing to repair.
function TownSim.RepairCost(state: TownState, buildingId: number): number?
	local building = findBuilding(state, buildingId)
	if building == nil or not isFinished(building) or building.Health >= 1 then
		return nil
	end
	local wood = BuildingConfig[building.Kind].Cost.Wood or 0
	return math.ceil(wood * TownConfig.RepairWoodShare * (1 - building.Health))
end

function TownSim.Repair(state: TownState, buildingId: number): (boolean, string?)
	local building = findBuilding(state, buildingId)
	local cost = TownSim.RepairCost(state, buildingId)
	if building == nil or cost == nil then
		return false, "Nothing to repair here."
	end
	if state.Resources.Wood < cost then
		return false, `We need {math.ceil(cost - state.Resources.Wood)} more wood. Resting mends things too.`
	end
	state.Resources.Wood -= cost
	building.Health = 1
	refresh(state)
	table.insert(memoryOf(state).Pending, { Kind = "Repaired", BuildingId = buildingId })
	return true, nil
end

function TownSim.Remove(state: TownState, buildingId: number): (boolean, string?)
	local building, index = findBuilding(state, buildingId)
	if building == nil or index == nil then
		return false, "Nothing stands here."
	end
	table.remove(state.Buildings, index)
	refresh(state)
	give(state, "Wood", math.floor((TownSim.CostOf(state, building.Kind).Wood or 0) / 2))
	return true, nil
end

-- A present from outside the town, such as the spoils of a fight. Never lifts the stores over their capacity.
function TownSim.Give(state: TownState, resource: ResourceId, amount: number)
	if state.Resources[resource] and amount > 0 and amount < math.huge then
		give(state, resource, amount)
	end
end

-- Carries `share` of the damage that `fought`, a copy of this town, took in a fight over to the town itself.
function TownSim.KeepDamage(state: TownState, fought: TownState, share: number)
	share = unit(share)
	for _, building in state.Buildings do
		local copy = findBuilding(fought, building.Id)
		if copy and copy.Kind == building.Kind then
			local lost = math.max(0, building.Health - unit(copy.Health))
			building.Health = unit(building.Health - lost * share)
		end
	end
	refresh(state)
end

-- Whether the giant may be made of this stone; if not, a reason to show the player.
function TownSim.CanPickGolem(state: TownState, kind: string): (boolean, string?)
	local config = GolemConfig.Kinds[kind]
	if config == nil then
		return false, "Nobody knows that stone."
	elseif state.MostPeople < config.UnlockPopulation then
		return false, `{config.Name} comes with {config.UnlockPopulation} people.`
	end
	return true, nil
end

function TownSim.PickGolem(state: TownState, kind: string): (boolean, string?)
	local allowed, reason = TownSim.CanPickGolem(state, kind)
	if allowed then
		state.Golem = kind
	end
	return allowed, reason
end

-- The culture with the most points, once it has enough to count.
function TownSim.MainCulture(state: TownState): CultureId?
	local best: CultureId? = nil
	local most = 0
	for _, culture in CULTURES do
		local points = state.Culture[culture] or 0
		if points >= TownConfig.CultureFrom and points > most then
			best, most = culture, points
		end
	end
	return best
end

-- Saving ---------------------------------------------------------------------------------------------

local SAVE_VERSION = 1 -- raise it only when Import must treat older saves differently; new fields don't need that

-- Limits for what is read back, far beyond any real town.
local MOST = 1e9
local MOST_PEOPLE = 1000
local MOST_GOODS = 1e5
local MOST_STORIES = 300 -- in Memory.Told
local LONGEST_TEXT = 200

-- Data stores refuse NaN, and infinity comes back as something else.
local function plain(value: number): number
	return if value == value then math.clamp(value, -1e15, 1e15) else 0
end

local function plainMap(map: { [any]: number }): { [string]: number }
	local copy = {}
	for key, value in map do
		copy[key] = plain(value)
	end
	return copy
end

-- Everything worth keeping, as a new table that a data store accepts: text keys or lists, never both in one table.
-- Housing and Capacity follow from the buildings; events not yet sent are for the clients of this visit only.
function TownSim.Export(state: TownState): any
	local memory = memoryOf(state)
	local buildings = {}
	for index, building in state.Buildings do
		buildings[index] = {
			Id = plain(building.Id),
			Kind = building.Kind,
			District = building.District,
			Plot = plain(building.Plot),
			Health = plain(building.Health),
			Progress = plain(building.Progress),
		}
	end
	local caves = {}
	for id, cave in state.Caves do
		caves[id] = { Dug = cave.Dug, Found = cave.Found }
	end
	local request = state.Request
	return {
		Version = SAVE_VERSION,
		State = {
			Population = plain(state.Population),
			Mood = plain(state.Mood),
			Resources = plainMap(state.Resources),
			Buildings = buildings,
			Unlocked = table.clone(state.Unlocked),
			Culture = plainMap(state.Culture),
			Tier = plain(state.Tier),
			Request = if request
				then { Id = plain(request.Id), Kind = request.Kind, Progress = plain(request.Progress) }
				else nil,
			Flood = plain(state.Flood),
			Legends = table.clone(state.Legends),
			NextBuildingId = plain(state.NextBuildingId),
			NextRequestId = plain(state.NextRequestId),
			Clock = plain(state.Clock),
			Residents = table.clone(state.Residents),
			Festivals = plainMap(state.Festivals),
			Festival = state.Festival,
			Discoveries = table.clone(state.Discoveries),
			Caves = caves,
			Golem = state.Golem,
			MostPeople = plain(state.MostPeople),
			Totals = plainMap(state.Totals :: any),
		},
		Memory = {
			QuakeWait = plain(memory.QuakeWait),
			Flooded = memory.Flooded,
			Short = table.clone(memory.Short),
			RequestWait = plain(memory.RequestWait),
			Finished = plainMap(memory.Finished),
			FinishedCount = plain(memory.FinishedCount),
			Told = table.clone(memory.Told),
			QuakeStories = plain(memory.QuakeStories),
			NextQuakeStory = plain(memory.NextQuakeStory),
			ResidentWait = plain(memory.ResidentWait),
			Held = plainMap(memory.Held),
			FestivalLeft = plain(memory.FestivalLeft),
			FestivalFrom = plainMap(memory.FestivalFrom),
			Together = memory.Together,
		},
	}
end

local function asTable(value: any): { [any]: any }
	return if type(value) == "table" then value else {}
end

local function asNumber(value: any, default: number, least: number, most: number): number
	if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		return default
	end
	return math.clamp(value, least, most)
end

local function asWhole(value: any, default: number, least: number, most: number): number
	return math.floor(asNumber(value, default, least, most))
end

local function asKey(value: any, config: { [any]: any }): string?
	return if type(value) == "string" and config[value] ~= nil then value else nil
end

-- The caves of a save. Returns the districts whose cave it does not have, or not in one piece: those keep the cave of
-- birth, and importBuildings digs rooms for whoever lived there.
local function importCaves(state: TownState, saved: { [any]: any }): { [DistrictId]: boolean }
	local lost: { [DistrictId]: boolean } = {}
	for id, cave in state.Caves do
		local shape = Cave.Shape(id) :: Cave.Shape
		local entry = asTable(saved[id])
		local found = if Cave.Valid(shape, entry.Found) then entry.Found :: string else cave.Found
		if Cave.Valid(shape, entry.Dug) then
			cave.Dug = entry.Dug
		else
			lost[id] = true
		end
		for cell = 1, shape.Columns * shape.Rows do
			if Cave.IsHeart(shape, Cave.At(shape, cell)) then
				cave.Dug = Cave.Set(cave.Dug, cell, true)
			end
			-- What lies open has been looked at
			if string.sub(cave.Dug, cell, cell) == "1" then
				found = Cave.Set(found, cell, true)
			end
		end
		cave.Found = found
	end
	return lost
end

-- Opens a room for a building in a cave, with a way there. nil when there is no room left.
local function digRoom(state: TownState, kind: string, district: DistrictId): number?
	local shape, cave = Cave.Shape(district) :: Cave.Shape, state.Caves[district]
	local plot, cells = Cave.FindRoom(shape, cave.Dug, state.Buildings, district, kind)
	if plot then
		for _, cell in cells do
			cave.Dug = Cave.Set(cave.Dug, cell, true)
			cave.Found = Cave.Set(cave.Found, cell, true)
		end
	end
	return plot
end

type Saved = { Entry: { [any]: any }, Index: number, Height: number }

-- One building per plot, one wonder of each kind. A wonder that stands stays, even if its price in culture has gone up
-- since: that is asked when building. Anything wrong with an Id only costs the Id. A building that can no longer stand
-- where it is, because the rules changed or its cave has no room or ground for it, is taken down; the result is its
-- full price, to give back. `lost`: districts whose cave is not in the save. Their plots mean nothing, so new rooms
-- are dug, for the tallest first.
local function importBuildings(
	state: TownState,
	saved: { [any]: any },
	lost: { [DistrictId]: boolean }
): { [ResourceId]: number }
	local refund: { [ResourceId]: number } = {}
	local cleared: { [string]: boolean } = {}
	local plots = 0
	for _, district in DistrictConfig do
		plots += #district.Plots
	end
	local used: { [number]: boolean } = {}
	local unnamed: { Building } = {}
	local highest = 0
	local entries: { Saved } = {}
	-- Looks a little further than there are plots, in case some entries are bad.
	for index = 1, math.min(#saved, plots * 4) do
		local entry = asTable(saved[index])
		local kind = asKey(entry.Kind, BuildingConfig)
		local fit = if kind then BuildingConfig[kind].Fit else nil
		local moves = type(entry.District) == "string" and lost[entry.District :: DistrictId]
		table.insert(entries, {
			Entry = entry,
			Index = index,
			Height = if not moves then math.huge elseif fit then fit.H else 3,
		})
	end
	table.sort(entries, function(a: Saved, b: Saved)
		return if a.Height == b.Height then a.Index < b.Index else a.Height > b.Height
	end)
	for _, item in entries do
		local entry = item.Entry
		local kind = asKey(entry.Kind, BuildingConfig)
		local district = asKey(entry.District, DistrictConfig) :: DistrictId?
		local plot = asWhole(entry.Plot, 0, 0, plots)
		if
			kind == nil
			or district == nil
			or DistrictConfig[district].Plots[plot] == nil
			or cleared[`{district} {plot}`]
			or (not lost[district] and buildingAt(state, district, plot))
		then
			continue
		end
		local _, total = countKind(state, kind)
		if BuildingConfig[kind].Culture and total > 0 then
			continue
		end
		local stands = TownSim.CanStand(kind, district)
		local shape, cave = Cave.Shape(district), state.Caves[district]
		if lost[district] then
			cleared[`{district} {plot}`] = true
		end
		if stands and lost[district] then
			local room = digRoom(state, kind, district)
			stands, plot = room ~= nil, room or plot
		elseif stands and shape and cave then
			stands = Cave.Fits(shape, cave.Dug, state.Buildings, district, kind, plot)
		end
		if not stands then
			cleared[`{district} {plot}`] = true
			for resource, amount in BuildingConfig[kind].Cost do
				refund[resource] = (refund[resource] or 0) + amount
			end
			continue
		end
		local id = asWhole(entry.Id, 0, 0, MOST)
		local building: Building = {
			Id = id,
			Kind = kind,
			District = district,
			Plot = plot,
			Health = asNumber(entry.Health, 1, 0, 1),
			Progress = asNumber(entry.Progress, 1, 0, 1),
		}
		if id >= 1 and id < MOST / 2 and not used[id] then
			used[id] = true
			highest = math.max(highest, id)
		else
			table.insert(unnamed, building)
		end
		table.insert(state.Buildings, building)
		state.Unlocked[district] = true
	end
	for _, building in unnamed do
		highest += 1
		building.Id = highest
	end
	state.NextBuildingId = math.max(highest + 1, state.NextBuildingId)
	return refund
end

local function importMemory(state: TownState, saved: { [any]: any })
	local memory = memoryOf(state)
	local clock = state.Clock
	memory.QuakeWait = asNumber(saved.QuakeWait, 0, -MOST, TownConfig.QuakeCooldown)
	memory.Flooded = saved.Flooded == true
	memory.RequestWait = asNumber(saved.RequestWait, 0, -MOST, TownConfig.RequestGapSeconds)
	memory.QuakeStories = asWhole(saved.QuakeStories, 0, 0, MOST)
	memory.NextQuakeStory = asNumber(saved.NextQuakeStory, 0, 0, clock + TownConfig.QuakeLegendSeconds)
	memory.ResidentWait = asNumber(saved.ResidentWait, 0, 0, TownConfig.ResidentGapSeconds)
	memory.Together = saved.Together == true

	local short = asTable(saved.Short)
	for resource in SHORTAGE_STORIES do
		if short[resource] == true then
			memory.Short[resource] = true
		end
	end
	local finished = asTable(saved.Finished)
	memory.FinishedCount = asWhole(saved.FinishedCount, 0, 0, MOST)
	for kind in RequestConfig do
		local count = asWhole(finished[kind], 0, 0, MOST)
		if count > 0 then
			memory.Finished[kind] = count
			memory.FinishedCount = math.max(memory.FinishedCount, count)
		end
	end
	local stories = 0
	for key, told in asTable(saved.Told) do
		if type(key) == "string" and #key <= LONGEST_TEXT and utf8.len(key) and told == true then
			memory.Told[key] = true
			stories += 1
			if stories >= MOST_STORIES then
				break
			end
		end
	end
	local held, from = asTable(saved.Held), asTable(saved.FestivalFrom)
	for id, festival in FestivalConfig do
		local seconds = asNumber(held[id], 0, 0, festival.HoldSeconds)
		if seconds > 0 then
			memory.Held[id] = seconds
		end
		local back = asNumber(from[id], 0, 0, clock + TownConfig.FestivalRestSeconds)
		if back > 0 then
			memory.FestivalFrom[id] = back
		end
	end
	local festival = state.Festival
	if festival then
		memory.FestivalLeft = asNumber(saved.FestivalLeft, 0, 0, FestivalConfig[festival].Seconds)
	end
end

-- Builds a town from what Export made, however old or damaged. Nothing in `data` is trusted, changed or kept.
-- nil means that this is no town, or one from a newer game: then the save must be left alone.
function TownSim.Import(data: any, townId: number, name: string): TownState?
	if type(data) ~= "table" or type(data.State) ~= "table" then
		return nil
	end
	local version = data.Version
	if type(version) ~= "number" or not (version >= 1 and version <= SAVE_VERSION) then
		return nil
	end
	local saved: { [any]: any } = data.State
	local state = TownSim.new(townId, name)

	state.Population = asNumber(saved.Population, state.Population, TownConfig.MinPopulation, MOST_PEOPLE)
	state.Mood = asNumber(saved.Mood, state.Mood, 0, 1)
	state.Flood = asNumber(saved.Flood, 0, 0, 1)
	state.Clock = asNumber(saved.Clock, 0, 0, MOST)
	state.NextBuildingId = asWhole(saved.NextBuildingId, 1, 1, MOST / 2)
	state.NextRequestId = asWhole(saved.NextRequestId, 1, 1, MOST)
	local resources, culture = asTable(saved.Resources), asTable(saved.Culture)
	for _, resource in RESOURCES do
		state.Resources[resource] = asNumber(resources[resource], state.Resources[resource], 0, MOST_GOODS)
	end
	for _, id in CULTURES do
		state.Culture[id] = asNumber(culture[id], 0, 0, MOST)
	end

	-- A save from before MostPeople was kept still knows how big the town once was.
	local savedTier = asWhole(saved.Tier, 1, 1, #TownConfig.Tiers)
	local count = math.max(people(state), TownConfig.Tiers[savedTier].Population)
	count = math.max(count, asWhole(saved.MostPeople, 0, 0, MOST_PEOPLE))
	state.MostPeople = count
	local golem = asKey(saved.Golem, GolemConfig.Kinds)
	if golem and TownSim.CanPickGolem(state, golem) then
		state.Golem = golem
	end
	-- Land and size that the people have earned anyway are not announced again. Land that the save has never heard of
	-- is new to them: the next step unlocks it with all the fuss.
	local hasLand = type(saved.Unlocked) == "table"
	local unlocked = asTable(saved.Unlocked)
	for _, id in districtOrder do
		local known = not hasLand or unlocked[id] ~= nil
		local earned = known and count >= DistrictConfig[id].UnlockPopulation
		state.Unlocked[id] = state.Unlocked[id] or earned or unlocked[id] == true
	end
	for tier, config in TownConfig.Tiers do
		if count >= config.Population then
			state.Tier = tier
		end
	end
	local lost = importCaves(state, asTable(saved.Caves))
	local refund = importBuildings(state, asTable(saved.Buildings), lost)
	for resource, amount in refund do
		state.Resources[resource] += amount -- more than the stores hold, if need be
	end

	local request = asTable(saved.Request)
	local requestKind = asKey(request.Kind, RequestConfig)
	if requestKind then
		local id = asWhole(request.Id, state.NextRequestId, 1, MOST)
		state.Request = { Id = id, Kind = requestKind, Progress = asNumber(request.Progress, 0, 0, 1) }
		state.NextRequestId = math.max(state.NextRequestId, id + 1)
	end

	local legends = asTable(saved.Legends)
	for index = math.max(1, #legends - TownConfig.MaxLegends + 1), #legends do
		local text = legends[index]
		if type(text) == "string" and #text <= LONGEST_TEXT and utf8.len(text) then
			table.insert(state.Legends, text)
		end
	end
	local residents = asTable(saved.Residents)
	for index = 1, math.min(#residents, #residentOrder * 4) do
		local id = asKey(residents[index], ResidentConfig)
		if id and not table.find(state.Residents, id) then
			table.insert(state.Residents, id)
		end
	end
	local festivals, discoveries = asTable(saved.Festivals), asTable(saved.Discoveries)
	for id in FestivalConfig do
		local times = asWhole(festivals[id], 0, 0, MOST)
		if times > 0 then
			state.Festivals[id] = times
		end
	end
	for id in DiscoveryConfig do
		if discoveries[id] == true then
			state.Discoveries[id] = true
		end
	end
	local totals = asTable(saved.Totals)
	state.Totals = {
		Quakes = asWhole(totals.Quakes, 0, 0, MOST),
		FriendSeconds = asNumber(totals.FriendSeconds, 0, 0, MOST),
		NightSeconds = asNumber(totals.NightSeconds, 0, 0, MOST),
		Visitors = asWhole(totals.Visitors, 0, 0, MOST),
	}
	state.Festival = asKey(saved.Festival, FestivalConfig)

	importMemory(state, asTable(data.Memory))
	if memoryOf(state).FestivalLeft <= 0 then
		state.Festival = nil
	end
	refresh(state)
	return state
end

-- The giant slept for `seconds`: roofs are mended, streets are dry and a little is put aside. Nobody starves or leaves.
function TownSim.Away(state: TownState, seconds: number)
	if not (seconds >= SaveConfig.AwayFromSeconds and seconds < math.huge) then
		return
	end
	local memory = memoryOf(state)
	local mended = false
	for _, building in state.Buildings do
		if isFinished(building) then
			mended = mended or building.Health < 1
			building.Health = 1
		else
			building.Progress = math.max(building.Progress, 0.99) -- the next step finishes it and tells everyone
		end
	end
	state.Flood = 0
	state.Mood = math.max(state.Mood, TownConfig.Mood.Base)
	state.Festival = nil
	memory.FestivalLeft = 0
	table.clear(memory.Held)
	table.clear(memory.FestivalFrom)
	refresh(state)
	local share = math.min(seconds / SaveConfig.AwayFullSeconds, 1)
	for _, resource in RESOURCES do
		local most = state.Capacity[resource] * SaveConfig.AwayStoreShare
		local have = state.Resources[resource]
		state.Resources[resource] = math.max(have, math.min(have + most * share, most))
	end
	table.insert(memory.Pending, {
		Kind = "Away",
		Amount = seconds,
		Text = if mended
			then "You slept so well! We mended the roofs and filled the stores a bit."
			else "You slept so well! We tidied up and filled the stores a bit.",
	})
end

return table.freeze(TownSim)
