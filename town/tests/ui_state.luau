-- Kingdoms of three ages for the tests and previews of the screens: a newborn one, a village and a full kingdom.
return function(Loader: any)
	local Grid = Loader.Require("src/shared/Grid.luau")
	local GoodsConfig = Loader.Require("src/shared/Config/GoodsConfig.luau")

	local function base()
		local land, open = {}, {}
		for _, id in Grid.Ids do
			land[id] = { Cells = Grid.Start(id), Found = Grid.Start(id) }
			open[id] = Grid.Of(id).People == 0
		end
		local goods, limits, rates = {}, {}, {}
		for id, good in GoodsConfig do
			goods[id], limits[id], rates[id] = good.Start, good.Limit, { In = 0, Out = 0 }
		end
		return {
			Version = 2,
			TownId = 1,
			Name = "Test",
			Land = land,
			Open = open,
			Buildings = {},
			Goods = goods,
			Limits = limits,
			Rates = rates,
			Coins = 60,
			CoinsPerMinute = 0,
			People = { Settlers = 2, Crafters = 0, Guildfolk = 0, Courtiers = 0 },
			Homes = { Settlers = 0, Crafters = 0, Guildfolk = 0, Courtiers = 0 },
			Workers = {
				Settlers = { Free = 2, Needed = 0 },
				Crafters = { Free = 0, Needed = 0 },
				Guildfolk = { Free = 0, Needed = 0 },
				Courtiers = { Free = 0, Needed = 0 },
			},
			Needs = { Settlers = { Water = 1, Food = 1 }, Crafters = {}, Guildfolk = {}, Courtiers = {} },
			Mood = 0.6,
			Castle = { Rank = 0, Walls = 0, Moat = 0 },
			Power = {},
			Mass = {},
			Cliffs = {},
			Expeditions = {},
			Tier = 1,
			Culture = {},
			Request = { Id = 1, Kind = "FirstDig", Progress = 0.33 },
			Flood = 0,
			Legends = {},
			NextId = 100,
			Clock = 0,
			Residents = {},
			Festivals = {},
			Discoveries = {},
			Golem = "Granite",
			MostPeople = 2,
			Totals = {},
		}
	end

	local function building(state, kind, grid, column, row, more)
		state.NextId += 1
		local made = {
			Id = state.NextId,
			Kind = kind,
			Grid = grid,
			Plot = Grid.Cell(grid, column, row),
			Turn = 0,
			Level = 1,
			Health = 1,
			Progress = 1,
			Work = 1,
		}
		for key, value in more or {} do
			made[key] = value
		end
		table.insert(state.Buildings, made)
		return made
	end

	local function village()
		local state = base()
		state.People.Settlers, state.People.Crafters = 21, 7
		state.Homes.Settlers, state.Homes.Crafters = 24, 7
		state.MostPeople, state.Coins, state.CoinsPerMinute = 34, 214, 9
		state.Workers.Settlers = { Free = 0, Needed = 3 }
		state.Workers.Crafters = { Free = 2, Needed = 0 }
		state.Needs.Settlers = { Water = 1, Food = 0.8, Market = 0.5 }
		state.Needs.Crafters = { Water = 1, Food = 0.8, Bread = 0.2, Cloth = 0.9, Market = 1, Tavern = 0 }
		state.Open.RightShoulder = true
		state.Goods.Planks, state.Goods.Wool, state.Goods.Cloth, state.Goods.Grain = 18, 22, 6, 31
		state.Goods.Water, state.Goods.Wood = 9, 74
		state.Rates.Water, state.Rates.Wood = { In = 4, Out = 9.5 }, { In = 11, Out = 6 }
		state.Rates.Planks, state.Rates.Mushrooms = { In = 3.2, Out = 1 }, { In = 6, Out = 6.1 }
		state.Request = { Id = 9, Kind = "FirstBakery", Progress = 0 }
		state.Tier, state.Mood = 2, 0.52
		building(state, "House", "LeftShoulder", 4, 5, { Rise = 0.4 })
		building(state, "House", "LeftShoulder", 8, 5, { Rise = 1 })
		building(state, "RainBarrel", "LeftShoulder", 12, 5, { Work = 0.25, Lacks = "Weather" })
		building(state, "Sawmill", "LeftShoulder", 5, 13, { Work = 0.6, Lacks = "Workers" })
		building(state, "Weaver", "LeftShoulder", 10, 13, { Work = 0, Lacks = "Road" })
		building(state, "Market", "RightShoulder", 8, 5)
		building(state, "MushroomCellar", "Chest", 10, 10)
		return state
	end

	local function kingdom()
		local state = village()
		state.People = { Settlers = 120, Crafters = 140, Guildfolk = 90, Courtiers = 14 }
		state.Homes = { Settlers = 124, Crafters = 147, Guildfolk = 100, Courtiers = 28 }
		state.MostPeople, state.Coins, state.CoinsPerMinute = 372, 12840, 64
		for id in state.Open do
			state.Open[id] = true
		end
		for id, good in GoodsConfig do
			state.Limits[id] = good.Limit + 240
			state.Goods[id] = math.floor(state.Limits[id] * ((good.Order * 37 % 90) + 5) / 100)
			state.Rates[id] = { In = good.Order * 7 % 23, Out = good.Order * 5 % 19 }
		end
		local met = { Water = 1, Food = 1, Bread = 0.9, Cloth = 1, Soap = 0.5, Market = 1, Tavern = 1, School = 0.7 }
		state.Needs.Crafters = met
		state.Needs.Guildfolk = {
			Water = 1,
			Bread = 1,
			Cloth = 1,
			Soap = 0.6,
			Stew = 0.2,
			Ale = 1,
			Tools = 1,
			Market = 1,
			Tavern = 1,
			School = 1,
			Bathhouse = 0.4,
			EchoHall = 1,
		}
		state.Needs.Courtiers = {
			Water = 1,
			Bread = 1,
			Cloth = 1,
			Soap = 0.6,
			Stew = 0.2,
			Ale = 1,
			Tools = 1,
			Jewels = 0.1,
			Market = 1,
			Tavern = 1,
			School = 1,
			Bathhouse = 0.4,
			EchoHall = 1,
			Keep = 1,
		}
		state.Castle = { Rank = 2, Walls = 1, Moat = 0.62 }
		state.Tier, state.Mood = 5, 0.8
		building(state, "Keep", "Crown", 9, 8, { Level = 2 })
		building(state, "Gatehouse", "Crown", 9, 14)
		building(state, "House", "RightShoulder", 4, 13, { Level = 4 })
		return state
	end

	return { New = base, Village = village, Kingdom = kingdom, Building = building }
end
