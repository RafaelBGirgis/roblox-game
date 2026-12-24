-- A kingdom to look at: KingdomState as the simulation makes it, laid out by the rules of Shared/Grid. For people.luau
-- (pictures) and people_smoke.luau (checks).
local Rig = require("./golem_rig")
local Loader = Rig.Loader

local Grid = Loader.Require("src/shared/Grid.luau")
local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local CityConfig = Loader.Require("src/shared/Config/CityConfig.luau")
local GoodsConfig = Loader.Require("src/shared/Config/GoodsConfig.luau")

local Sample = { Grid = Grid, GridConfig = GridConfig, CityConfig = CityConfig }

function Sample.Empty(id)
	local state = {
		Version = 2,
		TownId = id,
		Name = "Test",
		Land = Grid.NewLand(),
		Open = {},
		Buildings = {},
		Goods = {},
		Limits = {},
		Rates = {},
		Coins = 100,
		CoinsPerMinute = 0,
		People = { Settlers = 4, Crafters = 0, Guildfolk = 0, Courtiers = 0 },
		Homes = {},
		Workers = {},
		Needs = {},
		Mood = 0.7,
		Castle = { Rank = 0, Walls = 0, Moat = 0 },
		Power = {},
		Expeditions = {},
		Tier = 1,
		Culture = {},
		Flood = 0,
		Legends = {},
		NextId = 1,
		Clock = 0,
		Residents = {},
		Festivals = {},
		Discoveries = {},
		Golem = "Fieldstone",
		MostPeople = 0,
		Totals = {},
	}
	for grid in GridConfig.Grids do
		state.Open[grid] = GridConfig.Grids[grid].People == 0
	end
	return state
end

function Sample.Paint(state, id, character, left, right, bottom, top)
	local cells = state.Land[id].Cells
	for row = bottom, top do
		for column = left, right do
			local cell = Grid.Cell(id, column, row)
			if not Grid.IsWay(id, cell) and not Grid.IsHeart(id, cell) and string.sub(cells, cell, cell) ~= "x" then
				cells = Grid.Set(cells, cell, character)
			end
		end
	end
	state.Land[id].Cells = cells
end

function Sample.Put(state, id, kind, column, row, turn, more)
	local plot = Grid.Cell(id, column, row)
	local ok, why = Grid.Fits(state, id, kind, plot, turn or 0)
	assert(ok, `{kind} on {id} at {column}, {row}: {why}`)
	local building = {
		Id = state.NextId,
		Kind = kind,
		Grid = id,
		Plot = plot,
		Turn = turn or 0,
		Level = 1,
		Health = 1,
		Progress = 1,
		Work = 1,
	}
	for key, value in more or {} do
		building[key] = value
	end
	state.NextId += 1
	table.insert(state.Buildings, building)
	return building
end

function Sample.Full()
	local state = Sample.Empty(7)
	for grid in GridConfig.Grids do
		state.Open[grid] = true
	end
	state.People = { Settlers = 90, Crafters = 80, Guildfolk = 50, Courtiers = 24 }
	state.Tier = 4
	for good in GoodsConfig do
		state.Goods[good] = 20
	end
	state.Needs = {
		Settlers = { Water = 1, Food = 1, Market = 1 },
		Crafters = { Water = 1, Bread = 0.2, Tavern = 1 },
		Guildfolk = { Ale = 0.4, Bathhouse = 0.1 },
		Courtiers = { Jewels = 0.3 },
	}
	state.Residents = { "Pim", "Odda" }
	local paint, auto = Sample.Paint, Sample.Auto

	-- Chest: three halls under the heart, joined by shafts, and tunnels to every way
	for _, row in { 1, 5, 9 } do
		paint(state, "Chest", "1", 2, 19, row, row + 2)
	end
	paint(state, "Chest", "1", 5, 5, 1, 3)
	paint(state, "Chest", "1", 3, 3, 1, 9)
	paint(state, "Chest", "1", 18, 18, 5, 18)
	paint(state, "Chest", "1", 1, 8, 18, 18)
	paint(state, "Chest", "1", 13, 20, 18, 18)
	paint(state, "Chest", "1", 3, 3, 9, 18)
	paint(state, "Chest", "1", 3, 6, 14, 16)
	paint(state, "Chest", "1", 10, 10, 18, 20)
	auto(
		state,
		"Chest",
		{
			"Storehouse",
			"MushroomCellar",
			"Bakery",
			"House",
			"House",
			"HeartForge",
			"Tavern",
			"Cookhouse",
			"LongTable",
			"House",
			"Toolsmith",
			"GlowCaps",
			"Bunk",
			"Bench",
			"Swing",
			"Bookshelf",
			"House",
			"Fern",
		},
		{ 1, 2, 3, 4 }
	)

	paint(state, "LeftShoulder", "r", 1, 15, 9, 9)
	paint(state, "LeftShoulder", "r", 1, 15, 4, 4)
	paint(state, "LeftShoulder", "r", 1, 1, 4, 15)
	paint(state, "LeftShoulder", "r", 9, 9, 4, 15)
	paint(state, "LeftShoulder", "r", 1, 15, 15, 15)
	paint(state, "LeftShoulder", "w", 10, 10, 1, 1)
	auto(
		state,
		"LeftShoulder",
		{
			"WayfarersHall",
			"Sheepfold",
			"GrainFarm",
			"Market",
			"Windmill",
			"House",
			"House",
			"House",
			"TreeNursery",
			"Sawmill",
			"Flowerbed",
			"Tree",
			"Bench",
			"Bench",
			"Tree",
		},
		{ 1, 1, 2, 2 }
	)

	paint(state, "RightShoulder", "w", 1, 15, 10, 10)
	paint(state, "RightShoulder", "r", 1, 15, 9, 9)
	paint(state, "RightShoulder", "r", 1, 15, 4, 4)
	paint(state, "RightShoulder", "r", 7, 7, 4, 15)
	paint(state, "RightShoulder", "r", 1, 15, 14, 14)
	paint(state, "RightShoulder", "r", 15, 15, 4, 14)
	auto(
		state,
		"RightShoulder",
		{
			"Barracks",
			"School",
			"Fountain",
			"House",
			"House",
			"Brewery",
			"HerbGarden",
			"Weaver",
			"SoapMaker",
			"House",
			"House",
			"RainBarrel",
			"Tree",
			"Statue",
			"Flowerbed",
		},
		{ 2, 3, 2, 3 }
	)

	for _, id in { "LeftArm", "RightArm", "LeftLeg", "RightLeg" } do
		local top = GridConfig.Grids[id].Rows
		paint(state, id, "1", 5, 5, 1, top)
		paint(state, id, "1", 1, 9, 1, 4)
		paint(state, id, "1", 1, 9, 6, 7)
		auto(state, id, { if string.find(id, "Arm") then "OreMine" else "Quarry", "House", "CaveLamp", "Bench" }, { 1 })
	end

	for row = 1, 15 do
		if row % 5 == 1 then
			paint(state, "Back", "r", 1, 21, row, row)
		end
	end
	paint(state, "Back", "r", 11, 11, 1, 15)
	paint(state, "Back", "r", 1, 21, 15, 15)
	auto(
		state,
		"Back",
		{
			"House",
			"Bathhouse",
			"House",
			"Storehouse",
			"Brickworks",
			"ClayPit",
			"House",
			"House",
			"Bakery",
			"House",
			"Bench",
			"Tree",
		},
		{ 2, 3, 4 }
	)

	paint(state, "Skull", "1", 2, 10, 1, 4)
	paint(state, "Skull", "1", 6, 6, 1, 9)
	paint(state, "Skull", "1", 1, 11, 6, 8)
	auto(state, "Skull", { "School", "House", "Jeweller", "Bookshelf", "Fern" }, { 4 })

	-- The castle on the crown: moat, walls with a gate, the keep
	paint(state, "Crown", "w", 1, 17, 1, 14)
	paint(state, "Crown", ".", 3, 15, 2, 17)
	paint(state, "Crown", "#", 3, 15, 2, 2)
	paint(state, "Crown", "#", 3, 3, 2, 12)
	paint(state, "Crown", "#", 15, 15, 2, 12)
	paint(state, "Crown", "#", 3, 15, 12, 12)
	paint(state, "Crown", ".", 5, 13, 3, 10)
	paint(state, "Crown", "r", 9, 9, 11, 14)
	paint(state, "Crown", "r", 4, 14, 11, 11)
	paint(state, "Crown", "r", 4, 14, 14, 14)
	Sample.Put(state, "Crown", "Gatehouse", 9, 12, 2)
	Sample.Put(state, "Crown", "Keep", 9, 7, 2, { Level = 3 })
	auto(state, "Crown", { "House", "Jeweller", "House", "Watchtower" }, { 4 })
	return state
end

-- Finds places at a road for these, in the order given
function Sample.Auto(state, id, kinds, levels)
	local houses = 0
	for _, kind in kinds do
		local found = false
		for plot = 1, Grid.Count(id) do
			for turn = 0, if GridConfig.Grids[id].Kind == "Deck" then 3 else 0 do
				if found or not Grid.Fits(state, id, kind, plot, turn) then
					continue
				end
				local road = GridConfig.Grids[id].Kind == "Cave"
				for _, cell in Grid.Front(id, kind, plot, turn) do
					road = road or string.sub(state.Land[id].Cells, cell, cell) == "r"
				end
				if road then
					found = true
					local column, row = Grid.At(id, plot)
					local level = 1
					if kind == "House" then
						houses += 1
						level = levels[(houses - 1) % #levels + 1]
					end
					Sample.Put(state, id, kind, column, row, turn, { Level = level })
				end
			end
		end
		if not found then
			Sample.Left = (Sample.Left or "") .. ` {id}:{kind}`
		end
	end
end

-- A picture of a district in characters, top (cave) or front (deck) first
function Sample.Map(state, id)
	local grid = GridConfig.Grids[id]
	local owner = Grid.Owner(id, state.Buildings)
	local lines = {}
	for row = 1, grid.Rows do
		local line = {}
		for column = 1, grid.Columns do
			local cell = Grid.Cell(id, column, row)
			local own = owner[cell]
			table.insert(line, if own then string.sub(own.Kind, 1, 1) else string.sub(state.Land[id].Cells, cell, cell))
		end
		table.insert(lines, if grid.Kind == "Cave" then 1 else #lines + 1, table.concat(line))
	end
	return table.concat(lines, "\n")
end

return Sample
