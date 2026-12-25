--!strict
-- Everything that happens to the town apart from its goods: quakes, floods, building sites, moving in and out, homes that
-- rise, mood, growth, culture, festivals, residents and the castle.
local Carve = require(script.Parent.Parent.Parent.Carve)
local CityConfig = require(script.Parent.Parent.Parent.Config.CityConfig)
local Core = require(script.Parent.Core)
local DiscoveryConfig = require(script.Parent.Parent.Parent.Config.DiscoveryConfig)
local Economy = require(script.Parent.Economy)
local FestivalConfig = require(script.Parent.Parent.Parent.Config.FestivalConfig)
local GolemConfig = require(script.Parent.Parent.Parent.Config.GolemConfig)
local Grid = require(script.Parent.Parent.Parent.Grid)
local GridConfig = require(script.Parent.Parent.Parent.Config.GridConfig)
local Inner = require(script.Parent.Parent.Parent.Inner)
local KingdomTypes = require(script.Parent.Parent.Parent.KingdomTypes)
local Layout = require(script.Parent.Layout)
local PeopleConfig = require(script.Parent.Parent.Parent.Config.PeopleConfig)
local ResidentConfig = require(script.Parent.Parent.Parent.Config.ResidentConfig)
local TownConfig = require(script.Parent.Parent.Parent.Config.TownConfig)
local Types = require(script.Parent.Parent.Parent.Types)

type KingdomState = KingdomTypes.KingdomState
type KingdomEvent = KingdomTypes.KingdomEvent
type Building = KingdomTypes.Building
type Sensors = Types.Sensors

local KINGDOM = TownConfig.Kingdom
local unit = Core.Unit

local Life = {}

local residentOrder = Core.Ordered(ResidentConfig)
local festivalOrder = Core.Ordered(FestivalConfig)
local golemOrder = Core.Ordered(GolemConfig.Kinds)

local SHAKE_NAMES = { "Great Shake", "Second Wobble", "Big Bump", "Teacup Tremble", "Tuesday Thud", "Giant Hiccup" }

local CULTURE_STORIES: { [string]: string } = {
	Sun = "We call ourselves Sun People now. We own forty hats.",
	Rain = "We are Rain People. Umbrellas are for tourists.",
	Sea = "We are Sea People. Even the bread is a bit salty.",
	Peak = "We are Peak People. We have nine words for brr.",
	Wind = "We are Wind People. Nobody's hat is their own.",
	Rest = "We are the Quiet People. Naps are the law.",
}

local BUILDING_STORIES: { [string]: string } = {
	House = "We built our first house. The floor is warm and breathes.",
	DripWell = "We dug a well in your chest. The water tastes of rain and rock.",
	MushroomCellar = "We planted mushrooms inside you. You said it tickles.",
	TreeNursery = "We planted a forest. It comes up to our knees.",
	Quarry = "We cut the first stone. We asked first. You nodded.",
	Market = "Market day! Somebody sold the mayor's hat twice.",
	Sawmill = "The sawmill runs when you run. The planks are quite bouncy.",
	Storehouse = "We built a storehouse. The cat got in before the wood did.",
	Sheepfold = "Sheep live on our giant now. They think you are a hill.",
	Weaver = "The weaver made a flag, a sail and one enormous sock.",
	GrainFarm = "We ploughed your shoulder. You said a bit to the left.",
	Windmill = "Our windmill turned for the first time. So did the miller.",
	Bakery = "The bakery opened at dawn and was empty at five past.",
	ClayPit = "We found clay. We also lost a boot. Two boots.",
	CoalPit = "We dug up coal. Everybody looks like a badger.",
	Brickworks = "The first brick came out crooked. We love it.",
	Tavern = "The tavern opened. The song about your nose has nine verses.",
	School = "The school opened. First lesson: what to do when the floor sneezes.",
	SoapMaker = "The soap maker opened. The whole street slipped in.",
	OreMine = "We went into your arm for ore, and waved from the inside.",
	HeartForge = "The Heart Forge is lit. The hammer keeps time with your heart.",
	Toolsmith = "The toolsmith made a hammer, and with it a better hammer.",
	FishingDock = "We built a dock. On a giant. The fish were confused.",
	Cookhouse = "The big pot is on. Nobody may say what is in it.",
	Brewery = "The brewery opened. The brewer tested everything. Twice.",
	Bathhouse = "The bathhouse is full of steam and very bad singing.",
	EchoHall = "The Echo Hall opened. We sang, and all of you sang back.",
	WayfarersHall = "The Wayfarers' Hall opened. The map says: here be you.",
	BridgeHouse = "The bridge house opened. Guests must wipe their feet twice.",
	Springs = "We put springs under the streets. Bedtime is chaos.",
	Lantern = "The first lantern was lit. A moth became mayor for a night.",
	Armory = "The armory opened. We mostly made very good spoons.",
	Barracks = "Six of us can march in step now. Seven can't.",
	Watchtower = "From the watchtower we saw our own house. We waved.",
	Gatehouse = "The gate opens at sunrise, or when somebody forgets a hat.",
	Jeweller = "The jeweller made a crown the size of a crumb.",
	Keep = "The Keep is done. We carried the last stone up together.",
	SunTemple = "The Sun Temple is done. The bread rose before we did.",
	RainOrgan = "The Rain Organ played its first song. It was a wet one.",
	CoralPalace = "The Coral Palace is done. An octopus holds all the keys.",
	StarDome = "The Star Dome opened. We found a star shaped like you.",
	KiteTower = "The Kite Tower is done. We only lost one uncle.",
	DreamGarden = "The Dream Garden opened. The opening speech is still asleep.",
	CaveLamp = "We hung a lamp inside you. Now you glow when you yawn.",
	Pond = "Admiral has a pond now. He inspects it daily.",
	Statue = "We put up a statue of you. The pigeons are very small.",
}

local RANK_STORIES: { [string]: string } = {
	Crafters = "The first of us became Crafters. We bought a second hammer.",
	Guildfolk = "Some of us are Guildfolk now. They have a rule about rules.",
	Courtiers = "A court lives on our giant! It bows whenever you stumble.",
}

-- Quakes and floods ----------------------------------------------------------------------------------------------

local function shake(state: KingdomState, memory: Core.Memory, impact: number, events: { KingdomEvent })
	memory.QuakeWait = TownConfig.QuakeCooldown
	state.Totals.Quakes += 1
	table.insert(events, { Kind = "Quake", Amount = impact })

	-- Each set of springs removes its share of what is left. Read before any damage is done.
	local passes: { [string]: number } = {}
	for _, building in state.Buildings do
		local guard = CityConfig[building.Kind].QuakeGuard
		if guard and Core.Standing(building) then
			passes[building.Grid] = (passes[building.Grid] or 1) * (1 - guard * building.Health)
		end
	end
	local strength = (impact - TownConfig.QuakeFrom)
		/ (1 - TownConfig.QuakeFrom)
		* (1 - unit(Core.Gifts(state, "QuakeGuard")))
	local broken: Building? = nil
	for _, building in state.Buildings do
		local config = CityConfig[building.Kind]
		local damage = TownConfig.QuakeDamage
			* strength
			* GridConfig.Grids[building.Grid].Quake
			* config.Fragile
			* (passes[building.Grid] or 1)
		if not config.Decor and Core.Finished(building) and damage > 0 and building.Health > 0 then
			local stood = Core.Standing(building)
			building.Health = math.max(0, building.Health - damage)
			if stood and not Core.Standing(building) then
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
		Core.Tell(state, events, `The {name} broke our {string.lower(CityConfig[broken.Kind].Name)}.`)
	end
end

-- Whether the town was shaken in this step
function Life.Quake(
	state: KingdomState,
	memory: Core.Memory,
	sensors: Sensors,
	dt: number,
	events: { KingdomEvent }
): boolean
	memory.QuakeWait -= dt
	local impact = unit(sensors.Impact)
	local shaken = impact > TownConfig.QuakeFrom and memory.QuakeWait <= 0
	if shaken then
		shake(state, memory, impact, events)
	end
	return shaken
end

function Life.Flood(state: KingdomState, memory: Core.Memory, sensors: Sensors, dt: number, events: { KingdomEvent })
	local rain = unit(sensors.Rain)
	local change = 0
	if rain <= 0 then
		change -= TownConfig.FloodDrain
	elseif state.Goods.Water >= state.Limits.Water - 0.5 then
		change += TownConfig.FloodFromRain * rain
	end
	for _, building in state.Buildings do
		local drain = CityConfig[building.Kind].FloodDrain
		if drain and Core.Standing(building) then
			change -= drain * building.Health
		end
	end
	state.Flood = unit(state.Flood + change * dt)

	if not memory.Flooded and state.Flood >= TownConfig.FloodStartAt then
		memory.Flooded = true
		table.insert(events, { Kind = "FloodStart" })
		Core.TellOnce(state, events, "Flood", "The Wet Week: the baker delivered by bathtub.")
	elseif memory.Flooded and state.Flood <= TownConfig.FloodEndAt then
		memory.Flooded = false
		table.insert(events, { Kind = "FloodEnd" })
	end
	if state.Flood > TownConfig.FloodDamageAbove then
		for _, building in state.Buildings do
			-- No water gets into the caves
			if Core.Finished(building) and GridConfig.Grids[building.Grid].Rain > 0 then
				local stood = Core.Standing(building)
				building.Health = math.max(0, building.Health - TownConfig.FloodDamage * dt)
				if stood and not Core.Standing(building) then
					table.insert(events, { Kind = "Broken", BuildingId = building.Id })
				end
			end
		end
	end
end

-- Buildings go up, and mend themselves while the giant rests.
function Life.Construct(state: KingdomState, resting: boolean, dt: number, events: { KingdomEvent })
	local mending = TownConfig.SelfRepair * (1 + Core.Gifts(state, "Repair")) * dt
	for _, building in state.Buildings do
		if building.Progress < 1 then
			local seconds = (KINGDOM.BuildSeconds :: any)[CityConfig[building.Kind].Group]
			building.Progress = math.min(1, building.Progress + dt / seconds)
			if building.Progress >= 1 then
				if building.Kind == "Keep" then
					Layout.Forget(state)
				end
				table.insert(events, { Kind = "Built", BuildingId = building.Id })
				local story = BUILDING_STORIES[building.Kind]
				if story then
					Core.TellOnce(state, events, "Built" .. building.Kind, story)
				end
			end
		elseif resting and building.Health < 1 then
			local stood = Core.Standing(building)
			building.Health = math.min(1, building.Health + mending)
			if not stood and Core.Standing(building) then
				table.insert(events, { Kind = "Repaired", BuildingId = building.Id })
			end
		end
	end
end

-- People ---------------------------------------------------------------------------------------------------------

local function moodTarget(state: KingdomState, resting: boolean): number
	local weights = KINGDOM.Mood
	local count, content, beds = 0, 0, 0
	for _, rank in Core.Ranks do
		local people = (state.People :: any)[rank]
		count += people
		content += people * Core.Content(state, rank)
		beds += (state.Homes :: any)[rank]
	end
	local target = weights.Base
	if count > 0 then
		target += weights.Content * content / count
		target -= weights.Homeless * unit(1 - beds / count)
	end
	target -= weights.Flood * state.Flood

	local missing, finished, cheer, decor = 0, 0, 0, 0
	for _, building in state.Buildings do
		local config = CityConfig[building.Kind]
		if config.Decor then
			decor += if Core.Finished(building) then config.Mood or 0 else 0
		elseif Core.Finished(building) then
			finished += 1
			missing += 1 - building.Health
			cheer += (config.Mood or 0) * building.Work
		end
	end
	if finished > 0 then
		target -= weights.Damage * missing / finished
	end
	target += math.min(cheer, weights.MaxFromBuildings) + math.min(decor, weights.MaxFromDecor)
	target += if resting then weights.Rest else 0
	target += Core.Gifts(state, "Mood") + KINGDOM.CastleMood * state.Castle.Rank + Inner.Cheer(state)
	if state.Festival then
		target += FestivalConfig[state.Festival].Mood
	end
	return unit(target)
end

function Life.People(state: KingdomState, memory: Core.Memory, resting: boolean, dt: number, events: { KingdomEvent })
	local target = moodTarget(state, resting)
	local move = TownConfig.MoodSpeed * dt
	state.Mood = unit(state.Mood + math.clamp(target - state.Mood, -move, move))

	local people: { [string]: number } = state.People :: any
	local homes: { [string]: number } = state.Homes :: any
	local before = Core.People(state)
	local all = 0
	for _, count in people do
		all += count
	end
	-- Sad towns grow slowly, but they grow: somebody always needs a bed.
	local pace = math.max(KINGDOM.SettleSlowest, 0.4 + state.Mood)
		* (1 + Core.Gifts(state, "Arrivals"))
		* (if all < state.MostPeople - 1 then KINGDOM.ComeBack else 1)
	if state.Mood < 0.35 then
		pace = KINGDOM.SettleSlowest
	end
	for _, rank in Core.Ranks do
		local beds, count = homes[rank], people[rank]
		local least = if rank == "Settlers" then KINGDOM.StartPeople else 0
		if count < beds then
			local content = Core.Content(state, rank)
			if content < KINGDOM.LeaveBelow and count > math.max(least, beds * KINGDOM.StayShare) then
				people[rank] = math.max(least, beds * KINGDOM.StayShare, count - dt / KINGDOM.LeaveSeconds)
			elseif content >= KINGDOM.LeaveBelow or count < beds * KINGDOM.StayShare then
				local rush = 1 + (beds - count) / KINGDOM.SettleBeds
				people[rank] = math.min(beds, count + dt * pace * rush / KINGDOM.SettleSeconds)
			end
		elseif count > beds and count > least then
			people[rank] = math.max(beds, least, count - dt / KINGDOM.HomelessSeconds)
		elseif count > 0 and Core.Content(state, rank) < KINGDOM.LeaveBelow then
			people[rank] = math.max(least, math.min(count, beds * KINGDOM.StayShare), count - dt / KINGDOM.LeaveSeconds)
		end
	end
	local now = Core.People(state)
	state.MostPeople = math.max(state.MostPeople, now)
	if now > before then
		table.insert(events, { Kind = "Arrived", Amount = now - before })
	elseif now < before then
		table.insert(events, { Kind = "Left", Amount = before - now })
		Core.TellOnce(state, events, "Left", "Some of us packed up and moved to a quieter giant.")
	end
	for _, rank in Core.Ranks do
		local count = math.floor(people[rank] + 1e-6)
		if count >= 1 and count > (memory.Best[rank] or 0) then
			if memory.Best[rank] == nil and rank ~= "Settlers" then
				table.insert(events, { Kind = "RankUp", Id = rank })
				Core.TellOnce(state, events, "Rank" .. rank, RANK_STORIES[rank])
			end
			memory.Best[rank] = count
		end
	end
end

-- As far as a house gets while the ceiling over it hangs too low for its next level (CARVING.md)
local HELD = 0.999

-- Whether a house that is ready has to wait for a higher ceiling; that is told once.
local function isHeld(state: KingdomState, building: Building, events: { KingdomEvent }): boolean
	if Carve.CavernOf(building.Grid) == nil then
		return false
	end
	local told = Core.Memory(state).LowRoofs
	local land = state.Land[building.Grid]
	local low, level =
		Carve.TooLow(building.Grid, land, building.Kind, building.Level + 1, building.Plot, building.Turn, state)
	if low == nil then
		told[building.Id] = nil
		return false
	end
	if told[building.Id] ~= building.Level then
		told[building.Id] = building.Level
		table.insert(events, {
			Kind = "LowRoof",
			Building = building.Id,
			Grid = building.Grid,
			Plot = building.Plot,
			Level = level,
			Text = low,
		})
	end
	return true
end

-- Houses whose people have all they need slowly get ready to rise.
function Life.Rise(state: KingdomState, dt: number, events: { KingdomEvent })
	local layout = Layout.Of(state)
	local ready: { [string]: boolean } = {}
	for _, rank in Core.Ranks do
		local fine = (state.People :: any)[rank] >= (state.Homes :: any)[rank] * 0.75
		for _, need in Core.NeedsOf[rank] do
			if not need.Service and Core.Asks(state, need.Id) then
				fine = fine and ((state.Needs :: any)[rank][need.Id] or 0) >= KINGDOM.MetFrom
			end
		end
		ready[rank] = fine
	end
	for _, building in state.Buildings do
		if building.Kind ~= "House" then
			continue
		end
		local rank = Core.Ranks[building.Level]
		local rise = PeopleConfig.Ranks[rank].Rise
		if rise == nil then
			building.Rise = nil
			continue
		end
		local now = building.Rise or 0
		if now >= 1 and isHeld(state, building, events) then
			building.Rise = HELD
			continue
		elseif now >= 1 then
			continue -- they have asked; that stays until the player answers
		end
		local fine = ready[rank] and Core.Standing(building)
		if fine then
			for _, need in Core.NeedsOf[rank] do
				if need.Service and Core.Asks(state, need.Id) then
					fine = fine and Economy.Served(layout, building, need.Id) >= KINGDOM.MetFrom
				end
			end
		end
		if fine then
			now = math.min(1, now + dt / rise.Seconds)
			if now >= HELD and isHeld(state, building, events) then
				now = HELD
			end
		else
			now = math.max(0, now - dt / rise.Seconds * KINGDOM.RiseFade)
		end
		building.Rise = now
		if now >= 1 then
			table.insert(events, { Kind = "WantsRise", BuildingId = building.Id })
		end
	end
end

-- Growing --------------------------------------------------------------------------------------------------------

function Life.Grow(state: KingdomState, events: { KingdomEvent })
	local count = state.MostPeople
	-- Land and size are never taken back.
	for _, id in Grid.Ids do
		local config = GridConfig.Grids[id]
		if not state.Open[id] and count >= config.People and config.Kind ~= "Storey" then
			state.Open[id] = true
			table.insert(events, { Kind = "DistrictUnlocked", Grid = id })
			local where = string.lower(config.Name)
			Core.TellOnce(state, events, id, `Brave explorers reached the {where} and planted a flag.`)
		end
	end
	while state.Tier < #KINGDOM.Tiers and count >= KINGDOM.Tiers[state.Tier + 1].People do
		state.Tier += 1
		table.insert(events, { Kind = "TierUp", Amount = state.Tier })
		local name = string.lower(KINGDOM.Tiers[state.Tier].Name)
		Core.TellOnce(state, events, "Tier" .. state.Tier, `We are a {name} now! Our giant grew with pride.`)
	end
end

function Life.Castle(state: KingdomState, memory: Core.Memory, events: { KingdomEvent })
	local castle = Layout.Castle(state)
	state.Castle.Rank, state.Castle.Walls, state.Castle.Moat = castle.Rank, castle.Walls, castle.Moat
	local best = memory.Best.Castle or 0
	while castle.Rank > best do
		best += 1
		memory.Best.Castle = best
		state.Coins += KINGDOM.CastleGifts[best]
		table.insert(events, { Kind = "CastleUp", Amount = best })
		if best == 2 then
			Core.TellOnce(state, events, "Castle", "Our castle has a middle and an outside now. We take turns.")
		elseif best == 5 then
			Core.TellOnce(state, events, "GreatCastle", "It is the finest castle on any giant. We asked some giants.")
		end
	end
end

function Life.Remember(state: KingdomState, sensors: Sensors, resting: boolean, dt: number, events: { KingdomEvent })
	local rates = TownConfig.CultureRates
	local before = Core.MainCulture(state)
	local culture = state.Culture
	culture.Sun += rates.Sun * unit(sensors.Sun) * dt
	culture.Rain += rates.Rain * unit(sensors.Rain) * dt
	culture.Sea += rates.Sea * unit(sensors.Submerged) * dt
	culture.Peak += rates.Peak * unit(sensors.Cold) * dt
	culture.Wind += rates.Wind * math.max(unit(sensors.Speed), unit(sensors.Wind or 0)) * dt
	culture.Rest += if resting then rates.Rest * dt else 0
	local now = Core.MainCulture(state)
	if now and now ~= before then
		Core.TellOnce(state, events, "Culture" .. now, CULTURE_STORIES[now])
	end
	if sensors.Submerged > TownConfig.FeelAbove then
		Core.TellOnce(state, events, "Swim", "The day we swam, a fish moved in upstairs.")
	end
	if sensors.Cold > TownConfig.FeelAbove then
		Core.TellOnce(state, events, "Snow", "We touched snow. Grandpa put some in his pocket for later.")
	end
	if sensors.Friend then
		Core.TellOnce(state, events, "Friend", "We met neighbours on another giant and swapped hats.")
	end
end

function Life.Explore(state: KingdomState, memory: Core.Memory, sensors: Sensors, dt: number, events: { KingdomEvent })
	local totals = state.Totals
	totals.NightSeconds += if sensors.Night then dt else 0
	if sensors.Friend then
		totals.FriendSeconds += dt
		totals.Visitors += if memory.Together then 0 else 1
	end
	memory.Together = sensors.Friend
	local place = sensors.At
	local discovery = if place then DiscoveryConfig[place] else nil
	if place and discovery and not state.Discoveries[place] and (sensors.Night or not discovery.NightOnly) then
		state.Discoveries[place] = true
		-- The event carries the story, so no "Legend" event repeats it.
		Core.Legend(state, discovery.Story)
		table.insert(events, { Kind = "Discovery", Id = place, Text = discovery.Story })
	end
end

-- Festivals ------------------------------------------------------------------------------------------------------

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
local function endFestival(state: KingdomState, memory: Core.Memory, id: string, events: { KingdomEvent })
	local config = FestivalConfig[id]
	local share = 1 - unit(memory.FestivalLeft / config.Seconds)
	state.Festival = nil
	memory.FestivalLeft = 0
	memory.FestivalFrom[id] = state.Clock + TownConfig.FestivalRestSeconds
	for good, amount in config.Reward do
		Core.Give(state, Core.OldGoods[good] or good, amount * share)
	end
	table.insert(events, { Kind = "FestivalEnd", Id = id })
end

function Life.Celebrate(
	state: KingdomState,
	memory: Core.Memory,
	sensors: Sensors,
	shaken: boolean,
	dt: number,
	events: { KingdomEvent }
)
	local disturbed = shaken or sensors.Speed > TownConfig.FestivalBreakSpeed
	local current = state.Festival
	if current then
		memory.FestivalLeft -= if disturbed then 0 else dt
		if disturbed or memory.FestivalLeft <= 1e-6 then
			endFestival(state, memory, current, events)
		end
		return
	end
	if disturbed or sensors.StillSeconds <= 0 then
		table.clear(memory.Held)
		return
	end
	-- Festivals are held on the market. Of two that are ready together, the later in the book is the rarer one.
	local working: { [string]: boolean } = {}
	for _, building in state.Buildings do
		if Core.Standing(building) then
			working[building.Kind] = true
		end
	end
	local ready: string? = nil
	for _, id in festivalOrder do
		local config = FestivalConfig[id]
		if
			working.Market
			and (config.Building == nil or working[config.Building])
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
		Core.TellOnce(state, events, "Festival" .. ready, FestivalConfig[ready].Story)
	end
end

-- Residents and dreams -------------------------------------------------------------------------------------------

-- Cells of rock that were ever dug out
local function dugOut(state: KingdomState): number
	local amount = 0
	for _, id in Grid.Ids do
		if GridConfig.Grids[id].Kind ~= "Deck" then
			local _, found = string.gsub(state.Land[id].Found, "1", "")
			local _, born = string.gsub(Grid.Searched(id), "1", "")
			amount += found - born
		end
	end
	return amount
end

local function hasReason(state: KingdomState, resident: ResidentConfig.Resident): boolean
	local when = resident.When
	local amount = 0
	if when.Kind == "Population" then
		amount = Core.People(state)
	elseif when.Kind == "Culture" then
		amount = state.Culture[when.Id or ""] or 0
	elseif when.Kind == "Building" then
		amount = Core.Count(state, when.Id or "")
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
		amount = dugOut(state)
	elseif when.Kind == "Decor" then
		for _, building in state.Buildings do
			amount += if CityConfig[building.Kind].Decor and Core.Finished(building) then 1 else 0
		end
	end
	return amount >= when.Amount
end

function Life.Welcome(state: KingdomState, memory: Core.Memory, dt: number, events: { KingdomEvent })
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
function Life.Dream(state: KingdomState, events: { KingdomEvent })
	if state.TownId < 0 then
		return
	end
	for _, kind in Core.Kinds do
		local config = CityConfig[kind]
		if config.Culture and state.MostPeople >= config.People and Core.CultureProgress(state, kind) >= 1 then
			Core.TellOnce(state, events, "Dream" .. kind, `We dreamed up a {config.Name}. We know how to build it now!`)
		end
	end
	for _, kind in golemOrder do
		local config = GolemConfig.Kinds[kind]
		if config.UnlockPopulation > 0 and state.MostPeople >= config.UnlockPopulation then
			Core.TellOnce(state, events, "Golem" .. kind, `You could be made of {config.Name} now. We had a vote.`)
		end
	end
end

return table.freeze(Life)
