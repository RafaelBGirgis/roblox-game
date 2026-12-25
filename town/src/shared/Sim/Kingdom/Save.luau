--!strict
-- Writing a kingdom down for a data store and building it again from whatever comes back, however old or damaged.
local BoardingSim = require(script.Parent.Parent.BoardingSim)
local BuildingConfig = require(script.Parent.Parent.Parent.Config.BuildingConfig)
local Carve = require(script.Parent.Parent.Parent.Carve)
local Carving = require(script.Parent.Carving)
local CityConfig = require(script.Parent.Parent.Parent.Config.CityConfig)
local Core = require(script.Parent.Core)
local Inner = require(script.Parent.Parent.Parent.Inner)
local Digging = require(script.Parent.Digging)
local Gear = require(script.Parent.Parent.Gear)
local GearConfig = require(script.Parent.Parent.Parent.Config.GearConfig)
local DiscoveryConfig = require(script.Parent.Parent.Parent.Config.DiscoveryConfig)
local FestivalConfig = require(script.Parent.Parent.Parent.Config.FestivalConfig)
local GolemConfig = require(script.Parent.Parent.Parent.Config.GolemConfig)
local Grid = require(script.Parent.Parent.Parent.Grid)
local GridConfig = require(script.Parent.Parent.Parent.Config.GridConfig)
local HamletRules = require(script.Parent.Parent.Parent.HamletRules)
local KingdomRequestConfig = require(script.Parent.Parent.Parent.Config.KingdomRequestConfig)
local KingdomTypes = require(script.Parent.Parent.Parent.KingdomTypes)
local MarkCode = require(script.Parent.Parent.Parent.MarkCode)
local PartyConfig = require(script.Parent.Parent.Parent.Config.PartyConfig)
local Parties = require(script.Parent.Parent.Parties)
local Plans = require(script.Parent.Plans)
local CliffConfig = require(script.Parent.Parent.Parent.Config.CliffConfig)
local Cliffs = require(script.Parent.Parent.Parent.Cliffs)
local LinkConfig = require(script.Parent.Parent.Parent.Config.LinkConfig)
local MassConfig = require(script.Parent.Parent.Parent.Config.MassConfig)
local PowerConfig = require(script.Parent.Parent.Parent.Config.PowerConfig)
local RealmConfig = require(script.Parent.Parent.Parent.Config.RealmConfig)
local ResidentConfig = require(script.Parent.Parent.Parent.Config.ResidentConfig)
local Storeys = require(script.Parent.Storeys)
local StoreyConfig = require(script.Parent.Parent.Parent.Config.StoreyConfig)
local TownConfig = require(script.Parent.Parent.Parent.Config.TownConfig)
local TradeConfig = require(script.Parent.Parent.Parent.Config.TradeConfig)

type KingdomState = KingdomTypes.KingdomState
type Building = KingdomTypes.Building

local KINGDOM = TownConfig.Kingdom

local Save = {}

Save.Version = 3 -- 1 was TownSim, 2 had half as many cells each way; raise it only when Import must treat older saves differently

-- Limits for what is read back, far beyond any real town
local MOST = 1e9
local MOST_PEOPLE = 5000
local MOST_GOODS = 1e5
local MOST_STORIES = 400 -- in Memory.Told
local MOST_BUILDINGS = 1200
local MOST_EXPEDITIONS = 20
local MOST_HURT = 40 -- groups of people who rest
local MOST_CARAVANS = 9
local MOST_PAY = 100_000
local MOST_STUDS = 5000
local LONGEST_TEXT = 200

-- The back once had three terraces, 30 rows in all. Of these the 14 after the first 4 are its land today, as wide as before.
local OldBack = { Cells = 42 * 30, Before = 42 * 4 }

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
-- Beds, limits, workers, needs and rates follow from the rest; events not yet sent are for this visit only.
function Save.Export(state: KingdomState): any
	local memory = Core.Memory(state)
	local buildings = {}
	for index, building in state.Buildings do
		buildings[index] = {
			Id = plain(building.Id),
			Kind = building.Kind,
			Grid = building.Grid,
			Plot = plain(building.Plot),
			Turn = plain(building.Turn),
			Level = plain(building.Level),
			Health = plain(building.Health),
			Progress = plain(building.Progress),
			Rise = if building.Rise then plain(building.Rise) else nil,
		}
	end
	local land = {}
	for id, ground in state.Land do
		if Grid.Shape(id).Storey and not state.Open[id] then
			continue -- there is nothing of it yet
		end
		-- A cavern's rock by run lengths; its marks are of nooks, and the marked cells follow from them
		local rock = if Carve.Is(id) then Carve.Pack(Carve.Rock(id, ground)) else nil
		-- There is nothing to be found in the floor of a storey
		local found = if Grid.Shape(id).Storey then nil else ground.Found
		land[id] = { Cells = ground.Cells, Found = found, Rock = rock }
	end
	local marks, carving, raising = {}, {}, {}
	for id, cells in state.Marks or {} :: any do
		if not Carve.Is(id) then
			marks[id] = MarkCode.Write(cells)
		end
	end
	for id, nooks in state.Carving or {} :: any do
		carving[id] = Carve.Write(nooks)
	end
	for id, nooks in state.Raising or {} :: any do
		raising[id] = Carve.Write(nooks)
	end
	local expeditions = {}
	for _, expedition in state.Expeditions do
		if expedition.Led then
			continue -- a game that ends takes everybody home
		end
		table.insert(expeditions, {
			Id = plain(expedition.Id),
			Place = expedition.Place,
			People = plain(expedition.People),
			Seconds = plain(expedition.Seconds),
			Left = plain(expedition.Left),
			Brings = plainMap(expedition.Brings),
			Level = expedition.Level,
			Hero = expedition.Hero,
			Crew = if expedition.Crew then plainMap(expedition.Crew) else nil,
			Hurt = if expedition.Hurt then plainMap(expedition.Hurt) else nil,
			Learned = if expedition.Learned then plain(expedition.Learned) else nil,
		})
	end
	local worn: { [string]: any }? = nil
	if state.Worn then
		worn = {}
		for hero, pieces in state.Worn do
			(worn :: any)[hero] = table.clone(pieces)
		end
	end
	local hurt = {}
	for index, rest in state.Hurt or {} do
		hurt[index] = { Kind = rest.Kind, Count = plain(rest.Count), Left = plain(rest.Left) }
	end
	local cliffs = {}
	for part, settled in state.Cliffs do
		cliffs[part] = table.clone(settled)
	end
	local caravans, realms = {}, {}
	for index, caravan in state.Trade.Caravans do
		caravans[index] = {
			Realm = caravan.Realm,
			Good = caravan.Good,
			Amount = plain(caravan.Amount),
			Back = caravan.Back,
			Pay = plain(caravan.Pay),
			Wagons = plain(caravan.Wagons),
			X = plain(caravan.X),
			Z = plain(caravan.Z),
			Way = plain(caravan.Way),
			Left = plain(caravan.Left),
			Again = caravan.Again,
		}
	end
	for id, known in state.Trade.Realms do
		realms[id] = { Met = known.Met, Trips = plain(known.Trips), Fill = plain(known.Fill) }
	end
	local request = state.Request
	return {
		Version = Save.Version,
		State = {
			Land = land,
			Marks = marks,
			Carving = if next(carving) then carving else nil,
			Raising = if next(raising) then raising else nil,
			DigRate = plain(state.DigRate or 0),
			Open = table.clone(state.Open :: any),
			Buildings = buildings,
			Plans = Plans.Export(state),
			PlansWait = state.PlansWait == true,
			Goods = plainMap(state.Goods),
			Coins = plain(state.Coins),
			CoinsPerMinute = plain(state.CoinsPerMinute),
			People = plainMap(state.People :: any),
			Mood = plain(state.Mood),
			Power = plainMap(state.Power),
			Mass = plainMap(state.Mass),
			Cliffs = cliffs,
			Links = plainMap(state.Links or {}),
			Expeditions = expeditions,
			Heroes = if state.Heroes then plainMap(state.Heroes) else nil,
			Gear = if state.Gear then plainMap(state.Gear) else nil,
			Worn = worn,
			Spoils = if state.Spoils then plainMap(state.Spoils :: any) else nil,
			Hurt = if #hurt > 0 then hurt else nil,
			Trade = { Caravans = caravans, Realms = realms },
			Army = plainMap(state.Army),
			Tier = plain(state.Tier),
			Culture = plainMap(state.Culture),
			Request = if request
				then { Id = plain(request.Id), Kind = request.Kind, Progress = plain(request.Progress) }
				else nil,
			Flood = plain(state.Flood),
			Legends = table.clone(state.Legends),
			NextId = plain(state.NextId),
			Clock = plain(state.Clock),
			Residents = table.clone(state.Residents),
			Festivals = plainMap(state.Festivals),
			Festival = state.Festival,
			Discoveries = table.clone(state.Discoveries),
			Helped = HamletRules.Clean(state.Helped),
			Golem = state.Golem,
			MostPeople = plain(state.MostPeople),
			Totals = plainMap(state.Totals),
			Inner = Inner.Export(state),
		},
		Memory = {
			QuakeWait = plain(memory.QuakeWait),
			Flooded = memory.Flooded,
			Short = table.clone(memory.Short),
			RequestWait = plain(memory.RequestWait),
			Finished = plainMap(memory.Finished),
			FinishedCount = plain(memory.FinishedCount),
			Later = table.clone(memory.Later),
			Told = table.clone(memory.Told),
			QuakeStories = plain(memory.QuakeStories),
			NextQuakeStory = plain(memory.NextQuakeStory),
			ResidentWait = plain(memory.ResidentWait),
			Held = plainMap(memory.Held),
			FestivalLeft = plain(memory.FestivalLeft),
			FestivalFrom = plainMap(memory.FestivalFrom),
			Together = memory.Together,
			Best = plainMap(memory.Best),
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

-- Land that is not in one piece starts again as it was at birth; what stood there is paid back.
-- Returns the grids whose saved land has another size than the grid has today: a cave saved before it became a cavern,
-- or the other way round (CAVERNS.md). Nothing that was said about their cells means anything now.
-- Moves what was saved on the terraced back to the rows of today: its streets, water and walls, and where its buildings
-- and plans stand. What stood on a row that is gone gets a plot that no grid has, so that it is paid back.
local function moveBack(saved: { [any]: any }): { [any]: any }
	local land, start = asTable(saved.Land), Grid.Start("Back")
	local old = asTable(land.Back)
	if type(old.Cells) ~= "string" or #old.Cells ~= OldBack.Cells then
		return saved
	end
	local cells = string.split(string.sub(old.Cells, OldBack.Before + 1, OldBack.Before + #start), "")
	for cell in cells do
		local born = string.sub(start, cell, cell)
		if born == "x" or Grid.IsWay("Back", cell) then
			cells[cell] = born
		end
	end
	local function moved(list: any): { any }
		local all = {}
		for index, entry in asTable(list) do
			if type(entry) == "table" and entry.Grid == "Back" and type(entry.Plot) == "number" then
				entry = table.clone(entry)
				entry.Plot = math.max(0, entry.Plot - OldBack.Before)
			end
			all[index] = entry
		end
		return all
	end
	local back = table.clone(old)
	back.Cells = table.concat(cells)
	land = table.clone(land)
	land.Back = back
	saved = table.clone(saved)
	saved.Land, saved.Buildings = land, moved(saved.Buildings)
	saved.Plans = if type(saved.Plans) == "table" then moved(saved.Plans) else saved.Plans
	return saved
end

local function importLand(state: KingdomState, saved: { [any]: any }): { [any]: boolean }
	local resized: { [any]: boolean } = {}
	for _, id in Grid.Ids do
		local entry = asTable(saved[id])
		local land = state.Land[id]
		if Grid.Valid(id, entry.Cells) then
			land.Cells = entry.Cells
			if Carve.Is(id) then
				-- A cavern saved before it had nooks, or whose rock is damaged, is dug as its cells say
				land.Rock = Carve.Unpack(id, entry.Rock)
				land.Rock = Carve.Rock(id, land)
			end
		elseif type(entry.Cells) == "string" and #entry.Cells ~= #land.Cells then
			resized[id] = true
		end
		if GridConfig.Grids[id].Kind ~= "Deck" and not Grid.Shape(id).Storey then
			local found = if type(entry.Found) == "string"
					and #entry.Found == #land.Found
					and string.match(entry.Found, "^[01]+$")
				then entry.Found :: string
				else land.Found
			-- What lies open has been looked at
			local cells: { string } = {}
			for cell = 1, #found do
				local open = Grid.IsDug(land.Cells, cell) or string.sub(found, cell, cell) == "1"
				cells[cell] = if open then "1" else "0"
			end
			land.Found = table.concat(cells)
		end
	end
	return resized
end

local function payBack(state: KingdomState, kind: string, level: number)
	local config = CityConfig[kind]
	for good, amount in config.Cost do
		state.Goods[good] += amount -- more than the stores hold, if need be
	end
	state.Coins += config.Coins
	for index = 1, level - 1 do
		local step = if config.Levels then config.Levels[index] else nil
		if step then
			for good, amount in step.Cost do
				state.Goods[good] += amount
			end
			state.Coins += step.Coins
		end
	end
end

-- A town of the second version, on the smaller grid: everything it built is paid back, its caves start again.
local function moveOut(state: KingdomState, saved: { [any]: any })
	for index = 1, math.min(#saved, MOST_BUILDINGS) do
		local entry = asTable(saved[index])
		local kind = asKey(entry.Kind, CityConfig)
		if kind then
			payBack(state, kind, asWhole(entry.Level, 1, 1, CityConfig[kind].MaxLevel or 1))
		end
	end
	Core.Legend(state, "You grew so much overnight! We packed up everything and start again with all of it.")
end

-- Whatever can no longer stand where it is, because the rules or the land changed, is taken down and paid back.
-- A bridge or stairs whose ends are no road any more is gone
local function importLinks(state: KingdomState, saved: { [any]: any })
	local links: { [string]: number } = {}
	for id in LinkConfig.Links do
		local level = asWhole(saved[id], 0, 0, #LinkConfig.Levels)
		local a, b = Grid.LinkEnds(id)
		local stands = level > 0
		for _, place in { a, b } do
			stands = stands
				and state.Open[place.Grid] == true
				and string.sub(state.Land[place.Grid].Cells, place.Cell, place.Cell) == "r"
		end
		links[id] = if stands then level else nil
	end
	state.Links = links
end

local function importBuildings(state: KingdomState, saved: { [any]: any }, resized: { [any]: boolean })
	local used: { [number]: boolean } = {}
	local single: { [string]: boolean } = {}
	local unnamed: { Building } = {}
	local highest = 0
	-- Fits only asks for open districts; these are checked by where things stand
	local opened = state.Open
	local all: any = {}
	for _, id in Grid.Ids do
		-- Stairs and floors that are not there are in nobody's way, and nothing stands on them
		all[id] = if Grid.Shape(id).Storey then opened[id] else true
	end
	state.Open = all
	for index = 1, math.min(#saved, MOST_BUILDINGS) do
		local entry = asTable(saved[index])
		local kind = asKey(entry.Kind, CityConfig)
		local id = asKey(entry.Grid, GridConfig.Grids) :: any
		if kind and id == nil and type(entry.Grid) == "string" and StoreyConfig.Storeys[entry.Grid] then
			payBack(state, kind, asWhole(entry.Level, 1, 1, CityConfig[kind].MaxLevel or 1)) -- without caverns: no storeys
			continue
		elseif kind == nil or id == nil then
			continue
		end
		local config = CityConfig[kind]
		local level = asWhole(entry.Level, 1, 1, config.MaxLevel or 1)
		local plot = asWhole(entry.Plot, 0, 0, MOST)
		local turn = if GridConfig.Grids[id :: any].Kind ~= "Cave" then asWhole(entry.Turn, 0, 0, 3) else 0
		if config.OnlyOne and single[kind] then
			continue
		end
		local cavern, ceiling = Carve.CavernOf(id), Carve.LevelFor(id, kind, level)
		if cavern and ceiling and opened[id :: any] ~= nil and not resized[id] and Grid.IsCell(id, plot) then
			-- Nothing is lost because a ceiling hangs too low by the rules of today
			local under = Grid.Footprint(id, kind, plot, turn)
			local land = state.Land[cavern]
			land.Rock = Carve.Lift(cavern, Carve.Rock(cavern, land), under, ceiling)
		end
		if resized[id] or not Grid.IsCell(id, plot) or not Grid.Fits(state, id, kind, plot, turn) then
			payBack(state, kind, level)
			continue
		end
		single[kind] = true
		local number = asWhole(entry.Id, 0, 0, MOST)
		local building: Building = {
			Id = number,
			Kind = kind,
			Grid = id,
			Plot = plot,
			Turn = turn,
			Level = level,
			Health = asNumber(entry.Health, 1, 0, 1),
			Progress = asNumber(entry.Progress, 1, 0, 1),
			Work = 0,
			Rise = if kind == "House" and level < 4 then asNumber(entry.Rise, 0, 0, 1) else nil,
		}
		if number >= 1 and number < MOST / 2 and not used[number] then
			used[number] = true
			highest = math.max(highest, number)
		else
			table.insert(unnamed, building)
		end
		table.insert(state.Buildings, building)
		opened[id :: any] = true
	end
	state.Open = opened
	for _, building in unnamed do
		highest += 1
		building.Id = highest
	end
	state.NextId = math.max(highest + 1, state.NextId)
end

local function importExpeditions(state: KingdomState, saved: { [any]: any })
	for index = 1, math.min(#saved, MOST_EXPEDITIONS) do
		local entry = asTable(saved[index])
		if type(entry.Place) == "string" and string.match(entry.Place, "^%a+$") and #entry.Place <= 40 then
			local brings: { [string]: number } = {}
			local goods = asTable(entry.Brings)
			for _, good in Core.Goods do
				local amount = asNumber(goods[good], 0, 0, MOST_GOODS)
				if amount > 0 then
					brings[good] = amount
				end
			end
			local seconds = asNumber(entry.Seconds, 60, 1, 7 * 86400)
			local number = asWhole(entry.Id, state.NextId, 1, MOST / 2)
			state.NextId = math.max(state.NextId, number + 1)
			local party: KingdomTypes.Expedition = {
				Id = number,
				Place = entry.Place,
				People = asWhole(entry.People, 1, 0, MOST_PEOPLE),
				Seconds = seconds,
				Left = asNumber(entry.Left, 0, 0, seconds),
				Brings = brings,
			}
			local hero, level = asKey(entry.Hero, PartyConfig.Heroes), asWhole(entry.Level, 0, 0, #PartyConfig.Depths)
			if hero and level > 0 then
				party.Hero, party.Level = hero, level
				party.Crew = Parties.Clean(entry.Crew) or {}
				party.Hurt = Parties.Clean(entry.Hurt)
				party.Learned = asNumber(entry.Learned, 0, 0, MOST_GOODS)
			end
			table.insert(state.Expeditions, party)
		end
	end
end

-- What the heroes have found, and what they wear of it
local function importGear(state: KingdomState, gear: { [any]: any }, worn: { [any]: any }, spoils: { [any]: any })
	local all: { [string]: number } = {}
	for id in GearConfig.Pieces do
		local count = asWhole(gear[id], 0, 0, MOST_GOODS)
		if count > 0 then
			all[id] = count
		end
	end
	if next(all) == nil then
		return
	end
	state.Gear = all
	for hero in PartyConfig.Heroes do
		for slot, id in asTable(worn[hero]) do
			local known = asKey(id, GearConfig.Pieces)
			if known and all[known] and GearConfig.Pieces[known].Slot == slot and Gear.WornBy(state, known) == nil then
				Gear.Wear(state, hero, known)
			end
		end
	end
	state.Spoils = {
		Day = asWhole(spoils.Day, 0, 0, MOST),
		Bits = asWhole(spoils.Bits, 0, 0, 2 ^ (3 * #PartyConfig.Depths) - 1),
	}
end

local function importHeroes(state: KingdomState, heroes: { [any]: any }, hurt: { [any]: any })
	for hero in PartyConfig.Heroes do
		Parties.Teach(state, hero, asNumber(heroes[hero], 0, 0, MOST_GOODS))
	end
	local list = {}
	for index = 1, math.min(#hurt, MOST_HURT) do
		local entry = asTable(hurt[index])
		local kind = asKey(entry.Kind, PartyConfig.Kinds)
		local count = asWhole(entry.Count, 0, 0, PartyConfig.Most)
		if kind and count > 0 then
			table.insert(list, {
				Kind = kind,
				Count = count,
				Left = asNumber(entry.Left, 0, 0, PartyConfig.Hurt.RestSeconds),
			})
		end
	end
	state.Hurt = if #list > 0 then list else nil
end

-- A caravan to a kingdom or with a good that the game no longer has comes home as the coins it was to bring.
local function importTrade(state: KingdomState, saved: { [any]: any })
	local realms = asTable(saved.Realms)
	for id in RealmConfig.Realms do
		local known = asTable(realms[id])
		if next(known) ~= nil then
			state.Trade.Realms[id] = {
				Met = known.Met == true,
				Trips = asWhole(known.Trips, 0, 0, MOST),
				Fill = asNumber(known.Fill, 0, 0, 1),
			}
		end
	end
	local caravans = asTable(saved.Caravans)
	for index = 1, math.min(#caravans, MOST_CARAVANS) do
		local entry = asTable(caravans[index])
		local realm, good = asKey(entry.Realm, RealmConfig.Realms), asKey(entry.Good, TradeConfig.Worth)
		local back = if entry.Back == "Coins" then "Coins" else asKey(entry.Back, TradeConfig.Worth)
		local pay = asWhole(entry.Pay, 0, 0, MOST_PAY)
		if realm == nil or good == nil or back == nil then
			state.Coins += pay
			continue
		end
		local way = asNumber(entry.Way, TradeConfig.LeastSeconds, 1, 3600)
		local left = asNumber(entry.Left, 0, 0, way * 2 + TradeConfig.MarketSeconds)
		table.insert(state.Trade.Caravans, {
			Id = state.NextId,
			Realm = realm,
			Good = good,
			Amount = asWhole(entry.Amount, 0, 0, MOST_GOODS),
			Back = back,
			Pay = pay,
			Wagons = asWhole(entry.Wagons, 1, 1, 9),
			X = asNumber(entry.X, 0, -MOST_STUDS, MOST_STUDS),
			Z = asNumber(entry.Z, 0, -MOST_STUDS, MOST_STUDS),
			Way = way,
			Left = left,
			Again = entry.Again == true,
			Waits = if left <= 0 then true else nil,
		})
		state.NextId += 1
	end
end

local function importMemory(state: KingdomState, saved: { [any]: any }, isOld: boolean)
	local memory = Core.Memory(state)
	local clock = state.Clock
	memory.QuakeWait = asNumber(saved.QuakeWait, 0, -MOST, TownConfig.QuakeCooldown)
	memory.Flooded = saved.Flooded == true
	memory.QuakeStories = asWhole(saved.QuakeStories, 0, 0, MOST)
	memory.NextQuakeStory = asNumber(saved.NextQuakeStory, 0, 0, clock + TownConfig.QuakeLegendSeconds)
	memory.ResidentWait = asNumber(saved.ResidentWait, 0, 0, TownConfig.ResidentGapSeconds)
	memory.Together = saved.Together == true

	if not isOld then
		-- The first version asked for other things
		memory.RequestWait = asNumber(saved.RequestWait, 0, -MOST, TownConfig.RequestGapSeconds)
		local short = asTable(saved.Short)
		memory.Short.Water = if short.Water == true then true else nil
		memory.Short.Food = if short.Food == true then true else nil
		local finished, later = asTable(saved.Finished), asTable(saved.Later)
		memory.FinishedCount = asWhole(saved.FinishedCount, 0, 0, MOST)
		for kind in KingdomRequestConfig do
			memory.Later[kind] = if later[kind] == true then true else nil
			local count = asWhole(finished[kind], 0, 0, MOST)
			if count > 0 then
				memory.Finished[kind] = count
				memory.FinishedCount = math.max(memory.FinishedCount, count)
			end
		end
		local best = asTable(saved.Best)
		local castle = asWhole(best.Castle, 0, 0, #KINGDOM.CastleGifts)
		memory.Best.Castle = if castle > 0 then castle else nil
		for _, rank in Core.Ranks do
			local count = asWhole(best[rank], 0, 0, MOST_PEOPLE)
			memory.Best[rank] = if count > 0 then count else nil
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
		if memory.FestivalLeft <= 0 then
			state.Festival = nil
		end
	end
end

-- A town of the first version: its people come along, its buildings and goods are paid out as the goods of today.
local function importOld(state: KingdomState, saved: { [any]: any })
	local lived = asNumber(saved.Population, KINGDOM.StartPeople, KINGDOM.StartPeople, MOST_PEOPLE)
	state.People.Settlers = math.min(lived, KINGDOM.ImportPeople)
	local goods = asTable(saved.Resources)
	for old, good in Core.OldGoods do
		state.Goods[good] += asNumber(goods[old], 0, 0, MOST_GOODS)
	end
	local buildings = asTable(saved.Buildings)
	for index = 1, math.min(#buildings, MOST_BUILDINGS) do
		local kind = asKey(asTable(buildings[index]).Kind, BuildingConfig)
		if kind then
			for old, amount in BuildingConfig[kind].Cost do
				state.Goods[Core.OldGoods[old]] += amount
			end
			state.Coins += 5
		end
	end
end

-- Builds a kingdom from what Export (or TownSim.Export) made into the fresh `state`. Nothing in `data` is trusted, changed or
-- kept. False means that this is no town, or one from a newer game: then the save must be left alone.
function Save.Import(state: KingdomState, data: any): boolean
	if type(data) ~= "table" or type(data.State) ~= "table" then
		return false
	end
	local version = data.Version
	if type(version) ~= "number" or not (version >= 1 and version <= Save.Version) then
		return false
	end
	local isOld = version < 2
	local moved: { [any]: any }? = nil -- buildings of a town that has to move
	local resized: { [any]: boolean } = {}
	local saved: { [any]: any } = data.State

	state.Mood = asNumber(saved.Mood, state.Mood, 0, 1)
	state.Clock = asNumber(saved.Clock, 0, 0, MOST)
	local culture = asTable(saved.Culture)
	for _, id in Core.Cultures do
		state.Culture[id] = asNumber(culture[id], 0, 0, MOST)
	end

	if isOld then
		importOld(state, saved)
	else
		state.Flood = asNumber(saved.Flood, 0, 0, 1)
		state.Coins = asNumber(saved.Coins, state.Coins, 0, MOST)
		state.CoinsPerMinute = asNumber(saved.CoinsPerMinute, 0, -MOST, MOST)
		state.NextId = asWhole(saved.NextId, 1, 1, MOST / 2)
		local goods, people, power = asTable(saved.Goods), asTable(saved.People), asTable(saved.Power)
		for _, good in Core.Goods do
			state.Goods[good] = asNumber(goods[good], state.Goods[good], 0, MOST_GOODS)
		end
		for _, rank in Core.Ranks do
			local least = if rank == "Settlers" then KINGDOM.StartPeople else 0;
			(state.People :: any)[rank] = asNumber(people[rank], least, least, MOST_PEOPLE)
		end
		for id, config in PowerConfig do
			state.Power[id] = asWhole(power[id], 0, 0, config.MostLevel)
		end
		local mass = asTable(saved.Mass)
		for id in MassConfig.Parts do
			local level = asWhole(mass[id], 0, 0, MassConfig.MostLevel)
			state.Mass[id] = if level > 0 then level else nil
			-- Only what the rock can hold; the list ends at the first thing that is not known
			local list = {}
			local row = asTable(asTable(saved.Cliffs)[id])
			for index = 1, Cliffs.Open(id, level) do
				local kind = row[index]
				if type(kind) ~= "string" or CliffConfig.Kinds[kind] == nil then
					break
				end
				table.insert(list, kind)
			end
			state.Cliffs[id] = if #list > 0 then list else nil
		end
	end

	-- A save from before MostPeople was kept still knows how big the town once was.
	local count = math.max(Core.People(state), asWhole(saved.MostPeople, 0, 0, MOST_PEOPLE))
	if isOld then
		local savedTier = asWhole(saved.Tier, 1, 1, #TownConfig.Tiers)
		count = math.max(count, TownConfig.Tiers[savedTier].Population)
		count = math.max(count, asWhole(saved.Population, 0, 0, MOST_PEOPLE))
	end
	state.MostPeople = count
	local golem = asKey(saved.Golem, GolemConfig.Kinds)
	if golem and count >= GolemConfig.Kinds[golem].UnlockPopulation then
		state.Golem = golem
	end
	-- Land and size that the people have earned anyway are not announced again.
	local open = asTable(saved.Open)
	for _, id in Grid.Ids do
		local earned = count >= GridConfig.Grids[id].People and not Grid.Shape(id).Storey
		state.Open[id] = earned or (not isOld and open[id] == true)
	end
	for tier, config in KINGDOM.Tiers do
		if count >= config.People then
			state.Tier = tier
		end
	end
	if not isOld then
		if version < 3 then
			moved = asTable(saved.Buildings)
		else
			saved = moveBack(saved)
			resized = importLand(state, asTable(saved.Land))
			Storeys.Restore(state, resized)
			Storeys.PayBack(state, open, asTable(saved.Land))
			importBuildings(state, asTable(saved.Buildings), resized)
			importLinks(state, asTable(saved.Links))
			local marks, carving, raising = asTable(saved.Marks), asTable(saved.Carving), asTable(saved.Raising)
			for _, id in Grid.Ids do
				if resized[id] then
					continue
				end
				if Grid.Shape(id).Storey then
					Storeys.Mark(state, id, MarkCode.Read(marks[id]))
				elseif Carve.Is(id) and type(carving[id]) == "string" then
					Carving.Mark(state, id, Carve.Read(id, carving[id]))
				else
					Digging.Mark(state, id, MarkCode.Read(marks[id]))
				end
				if Carve.Is(id) then
					Carving.MarkRaise(state, id, Carve.Read(id, raising[id]))
				end
			end
			state.DigRate = asNumber(saved.DigRate, 0, 0, KINGDOM.Digging.QuickRate)
		end
		importGear(state, asTable(saved.Gear), asTable(saved.Worn), asTable(saved.Spoils)) -- before anybody is away
		importExpeditions(state, asTable(saved.Expeditions))
		importHeroes(state, asTable(saved.Heroes), asTable(saved.Hurt))
		importTrade(state, asTable(saved.Trade))
		state.Army = BoardingSim.CleanArmy(saved.Army)
		local request = asTable(saved.Request)
		local kind = asKey(request.Kind, KingdomRequestConfig)
		if kind then
			local id = asWhole(request.Id, state.NextId, 1, MOST / 2)
			state.Request = { Id = id, Kind = kind, Progress = asNumber(request.Progress, 0, 0, 1) }
			state.NextId = math.max(state.NextId, id + 1)
		end
		if version >= 3 then
			local plans = saved.Plans
			if next(resized) and type(plans) == "table" then
				local kept = {}
				for _, plan in plans do
					if type(plan) ~= "table" or not resized[plan.Grid] then
						table.insert(kept, plan)
					end
				end
				plans = kept
			end
			Plans.Import(state, plans, saved.PlansWait) -- last: a plan's Id must be nobody else's
		end
	end

	-- After the land: a place with an open cell is found, whatever the save says
	Inner.Import(state, saved.Inner)

	local legends = asTable(saved.Legends)
	for index = math.max(1, #legends - TownConfig.MaxLegends + 1), #legends do
		local text = legends[index]
		if type(text) == "string" and #text <= LONGEST_TEXT and utf8.len(text) then
			table.insert(state.Legends, text)
		end
	end
	if moved then
		moveOut(state, moved)
	elseif next(resized) then
		Core.Legend(state, "Your inside grew into wide halls! All we had built in there is packed up and paid back.")
	end
	local residents = asTable(saved.Residents)
	for index = 1, math.min(#residents, 200) do
		local id = asKey(residents[index], ResidentConfig)
		if id and not table.find(state.Residents, id) then
			table.insert(state.Residents, id)
		end
	end
	local festivals, discoveries = asTable(saved.Festivals), asTable(saved.Discoveries)
	for id in FestivalConfig do
		local times = asWhole(festivals[id], 0, 0, MOST)
		state.Festivals[id] = if times > 0 then times else nil
	end
	for id in DiscoveryConfig do
		state.Discoveries[id] = if discoveries[id] == true then true else nil
	end
	state.Helped = HamletRules.Clean(saved.Helped) -- old saves have none
	local totals = asTable(saved.Totals)
	for name in state.Totals do
		state.Totals[name] = asNumber(totals[name], 0, 0, MOST)
	end
	state.Festival = asKey(saved.Festival, FestivalConfig)

	importMemory(state, asTable(data.Memory), isOld)
	if isOld then
		state.Festival = nil
	end
	return true
end

return table.freeze(Save)
