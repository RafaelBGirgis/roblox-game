--!strict
-- The whole town, as numbers. Pure Luau: no services, no Instances, no randomness, no clock but the `dt` it is given,
-- so the same inputs always make the same town and the `luau` CLI can test it.
--
-- `TownState` is exactly what clients receive. The few things only the simulation needs (cooldowns, which requests
-- are done, which stories were told) live in `Memory`, held beside the state in a weak table. If towns are ever
-- saved, Memory must be saved with them, or the first requests will be asked again.
local BuildingConfig = require(script.Parent.Parent.Config.BuildingConfig)
local DistrictConfig = require(script.Parent.Parent.Config.DistrictConfig)
local RequestConfig = require(script.Parent.Parent.Config.RequestConfig)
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
	Pending: { TownEvent }, -- from Repair, sent with the next step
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

local requestOrder: { string } = {}
for kind in RequestConfig do
	table.insert(requestOrder, kind)
end
table.sort(requestOrder, function(a, b)
	return RequestConfig[a].Order < RequestConfig[b].Order
end)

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

local function tell(state: TownState, events: { TownEvent }, text: string)
	table.insert(state.Legends, text)
	while #state.Legends > TownConfig.MaxLegends do
		table.remove(state.Legends, 1)
	end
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
	table.insert(events, { Kind = "Quake", Amount = impact })

	-- Each set of springs removes its share of what is left. Read before any damage is done.
	local passes: { [DistrictId]: number } = {}
	for _, building in state.Buildings do
		local guard = BuildingConfig[building.Kind].QuakeGuard
		if guard and isWorking(building) then
			passes[building.District] = (passes[building.District] or 1) * (1 - guard * building.Health)
		end
	end

	local strength = (impact - TownConfig.QuakeFrom) / (1 - TownConfig.QuakeFrom)
	local broken: Building? = nil
	for _, building in state.Buildings do
		local damage = TownConfig.QuakeDamage
			* strength
			* DistrictConfig[building.District].QuakeShare
			* BuildingConfig[building.Kind].Fragile
			* (passes[building.District] or 1)
		if isFinished(building) and damage > 0 and building.Health > 0 then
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
			end
			gained[makes.Resource] += makes.Rate * strength * building.Health * dt
		end
	end

	if not rainCaught then
		gained.Water += TownConfig.BareRainRate * unit(sensors.Rain) * dt
	end
	local gathering = sensors.Gathering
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
		gained[scarcest] += tradeRate * dt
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
			if isFinished(building) then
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
			building.Health = math.min(1, building.Health + TownConfig.SelfRepair * dt)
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

	local missing, finished, cheer = 0, 0, 0
	for _, building in state.Buildings do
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
	target += math.min(cheer, weights.MaxFromBuildings)
	if resting then
		target += weights.Rest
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
		state.Population =
			math.min(state.Housing, state.Population + dt * (0.4 + state.Mood) / TownConfig.ArrivalSeconds)
	end
	local now = people(state)
	if now > before then
		table.insert(events, { Kind = "Arrived", Amount = now - before })
	elseif now < before then
		table.insert(events, { Kind = "Left", Amount = before - now })
		tellOnce(state, events, "Left", "Some of us packed up and moved to a quieter giant.")
	end
end

local function grow(state: TownState, events: { TownEvent })
	local count = people(state)
	-- Land and size are never taken back.
	for _, id in districtOrder do
		local district = DistrictConfig[id]
		if not state.Unlocked[id] and count >= district.UnlockPopulation then
			state.Unlocked[id] = true
			table.insert(events, { Kind = "DistrictUnlocked", District = id })
			tellOnce(state, events, id, `Brave explorers reached the {string.lower(district.Name)} and planted a flag.`)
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

-- Requests -------------------------------------------------------------------------------------------

local function splitGoal(goal: string): (string, string)
	local name, argument = string.match(goal, "^(%a+):(%a+)$")
	return name or goal, argument or ""
end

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

-- False when the giant could not do this now, whatever they tried.
local function isPossible(state: TownState, kind: string): boolean
	local request = RequestConfig[kind]
	local goal, argument = splitGoal(request.Goal)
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
	if people(state) < config.UnlockPopulation then
		return false
	end
	for resource, amount in config.Cost do
		if amount > state.Capacity[resource] then
			return false
		end
	end
	local free = -#state.Buildings
	for _, id in districtOrder do
		if state.Unlocked[id] then
			free += #DistrictConfig[id].Plots
		end
	end
	return total + free >= request.Amount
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
	if impact > TownConfig.QuakeFrom and memory.QuakeWait <= 0 then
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
	ask(state, memory, sensors, gained, dt, events)
	return events
end

-- Whether it can be built there now; if not, a reason to show the player.
function TownSim.CanBuild(state: TownState, kind: string, district: DistrictId, plot: number): (boolean, string?)
	local config = BuildingConfig[kind]
	local land = DistrictConfig[district]
	if config == nil or land == nil or land.Plots[plot] == nil then
		return false, "We can't build that there."
	end
	if people(state) < config.UnlockPopulation then
		return false, `We need {config.UnlockPopulation} people to build that.`
	end
	if not state.Unlocked[district] then
		return false, `We need {land.UnlockPopulation} people to settle there.`
	end
	if buildingAt(state, district, plot) then
		return false, "Something already stands there."
	end
	for _, resource in RESOURCES do
		local missing = (config.Cost[resource] or 0) - state.Resources[resource]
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
	for resource, amount in BuildingConfig[kind].Cost do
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
	give(state, "Wood", math.floor((BuildingConfig[building.Kind].Cost.Wood or 0) / 2))
	return true, nil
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

return table.freeze(TownSim)
