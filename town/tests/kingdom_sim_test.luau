--!nonstrict
return function(h)
	local KingdomSim = h.load("Sim/KingdomSim")
	local TownSim = h.load("Sim/TownSim")
	local Core = h.load("Sim/Kingdom/Core")
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local TownConfig = h.load("Config/TownConfig")
	local CityConfig = h.load("Config/CityConfig")
	local GoodsConfig = h.load("Config/GoodsConfig")
	local BoardingConfig = h.load("Config/BoardingConfig")
	local DeepSim = h.load("Sim/DeepSim")
	local KingdomPatch = h.load("KingdomPatch")
	local PeopleConfig = h.load("Config/PeopleConfig")
	local PowerConfig = h.load("Config/PowerConfig")
	local ResidentConfig = h.load("Config/ResidentConfig")
	local RequestConfig = h.load("Config/KingdomRequestConfig")
	local assertStorable = require("./server_sim").assertStorable
	local expect, test, check = h.expect, h.test, h.check
	local DT = TownConfig.StepSeconds
	local KINGDOM = TownConfig.Kingdom

	-- Within half of the last of `digits` decimals
	local function close(value, wanted, digits)
		check(math.abs(value - wanted) <= 0.5 * 10 ^ -digits, `{value} is not {wanted}`)
	end

	local function feel(changes)
		local sensors = {
			Speed = 0,
			Impact = 0,
			Rain = 0,
			Sun = 0.9,
			Cold = 0,
			Submerged = 0,
			StillSeconds = 0,
			Night = false,
			Friend = false,
		}
		for key, value in changes or {} do
			sensors[key] = value
		end
		return sensors
	end

	local function run(state, seconds, changes, dt)
		local events = {}
		local sensors = feel(changes)
		for _ = 1, math.ceil(seconds / (dt or DT)) do
			for _, event in KingdomSim.Step(state, sensors, dt or DT) do
				table.insert(events, event)
			end
		end
		return events
	end

	local function count(events, kind, id)
		local n = 0
		for _, event in events do
			n += if event.Kind == kind and (id == nil or event.Id == id) then 1 else 0
		end
		return n
	end

	local function rich(state)
		for good in GoodsConfig do
			state.Goods[good] = 5000
		end
		state.Coins = 100000
		return state
	end

	local function fresh(townId)
		return KingdomSim.new(townId or -5, "Test")
	end

	-- A finished building with the tunnels or roads it needs, for free
	local function place(state, kind, grid, unjoined)
		local plot, turn, cells = Grid.FindRoom(state, grid, kind)
		check(plot, `no room for a {kind} in {grid}`)
		if not unjoined then
			for _, cell in cells do
				local land = state.Land[grid]
				land.Cells = Grid.Set(land.Cells, cell, if Grid.Of(grid).Kind == "Deck" then "r" else "1")
			end
		end
		local building = {
			Id = state.NextId,
			Kind = kind,
			Grid = grid,
			Plot = plot,
			Turn = turn,
			Level = 1,
			Health = 1,
			Progress = 1,
			Work = 0,
			Rise = if kind == "House" then 0 else nil,
		}
		state.NextId += 1
		table.insert(state.Buildings, building)
		return building
	end

	-- The tunnel from the heart to the left shoulder
	local function toShoulder(state)
		for _, way in GridConfig.Ways do
			if way.B == "LeftShoulder" then
				local cells = {}
				for column = GridConfig.Heart.Left, 1, -1 do
					table.insert(cells, Grid.Cell("Chest", column, way.RowA))
				end
				for row = GridConfig.Heart.Top + 1, way.RowA do
					table.insert(cells, Grid.Cell("Chest", GridConfig.Heart.Left, row))
				end
				KingdomSim.DigNow(state, "Chest", cells)
			end
		end
		check(Grid.Reached(state).LeftShoulder, "the shoulder is not joined")
	end

	-- A block of rock right under the start cave
	local function underHeart(rows, columns)
		local cells = {}
		for row = GridConfig.Heart.Bottom - 1, GridConfig.Heart.Bottom - rows, -1 do
			for column = GridConfig.Heart.Left, GridConfig.Heart.Left + columns - 1 do
				table.insert(cells, Grid.Cell("Chest", column, row))
			end
		end
		return cells
	end

	-- Config ---------------------------------------------------------------------------------------------------------

	test("every price, need and request can be met", function()
		local made = {}
		for kind, config in CityConfig do
			if config.Makes then
				made[config.Makes.Good] = math.min(made[config.Makes.Good] or 1e9, config.People)
			end
			if config.Finds then
				made[config.Finds.Good] = math.min(made[config.Finds.Good] or 1e9, config.People)
			end
			check(config.Workers == 0 or config.Tier, `{kind} has workers but no tier`)
		end
		for kind, config in CityConfig do
			for good in config.Cost do
				check(GoodsConfig[good], `{kind} costs {good}`)
				local start = GoodsConfig[good].Start >= config.Cost[good]
				check(start or (made[good] and made[good] <= config.People), `{kind} needs {good} too early`)
			end
			for good in config.Uses or {} do
				check(made[good] and made[good] <= config.People, `{kind} uses {good}, which nobody can make yet`)
			end
		end
		for rank, config in PeopleConfig.Ranks do
			for good in config.Goods do
				check(good == "Food" or made[good], `{rank} want {good}`)
			end
			for _, service in config.Services do
				check(CityConfig[service] and CityConfig[service].Serves == service, `{rank} want {service}`)
			end
			for good in config.Rise and config.Rise.Cost or {} do
				check(made[good], `{rank} rise with {good}`)
			end
		end
		local people, locked = 0, {}
		local order = Core.Ordered(RequestConfig)
		for _, id in order do
			local request = RequestConfig[id]
			check(#request.Text <= 62 and #request.Done <= 62, `{id} is too long`)
			for good in request.Reward do
				check(GoodsConfig[good], `{id} gives {good}`)
			end
			local goal, argument = string.match(request.Goal, "^(%a+):?(%w*)$")
			if goal == "People" then
				check(request.Amount > people, `{id} asks for fewer people than before`)
				people = request.Amount
			elseif goal == "Build" then
				check(CityConfig[argument], `{id} builds {argument}`)
				locked[id] = CityConfig[argument].People
			end
		end
		-- One that is still locked is passed over until its people are there
		for id, needed in locked do
			check(needed <= people, `{id} needs {needed} people, and nobody asks for so many`)
		end
	end)

	-- The first minutes -------------------------------------------------------------------------------------------------

	test("a new town asks for the next thing at once and gives a present when it is done", function()
		local state = fresh(5)
		local events = run(state, 1)
		expect(count(events, "RequestNew", "FirstDig")).toBe(1)
		local cells = underHeart(6, 5)
		local marked, reason = KingdomSim.Paint(state, "Chest", cells, "Dig")
		check(marked >= 9, `{marked} {reason}`)
		local coins = state.Coins
		events = run(state, 5)
		check(count(events, "Painted", "Dig") > 1, "all at once")
		expect(count(events, "RequestDone", "FirstDig")).toBe(1)
		check(state.Coins > coins)
		expect(state.Request and state.Request.Kind).toBe("FirstHouse")
	end)

	test("building costs goods, takes time and gives beds; people come", function()
		local state = fresh()
		local plot, turn, cells = Grid.FindRoom(state, "Chest", "House")
		KingdomSim.DigNow(state, "Chest", cells)
		local wood = state.Goods.Wood
		expect(KingdomSim.Build(state, "House", "Chest", plot, turn)).toBe(true)
		expect(state.Goods.Wood).toBe(wood - CityConfig.House.Cost.Wood)
		expect(KingdomSim.Build(state, "House", "Chest", plot, turn)).toBe(false)
		expect(state.Homes.Settlers).toBe(0)
		local events = run(state, KINGDOM.BuildSeconds.Homes + 1)
		expect(count(events, "Built")).toBe(1)
		expect(state.Homes.Settlers).toBe(PeopleConfig.Ranks.Settlers.PerHouse)
		events = run(state, 300)
		expect(KingdomSim.People(state)).toBe(PeopleConfig.Ranks.Settlers.PerHouse)
		check(count(events, "Arrived") >= 1)
	end)

	test("CanBuild and CanAfford refuse with a reason", function()
		local state = fresh()
		for _, try in
			{
				{ "Palace", "Chest", 5, 0 },
				{ "House", "Elbow", 5, 0 },
				{ "House", "Chest", 0, 0 },
				{ "House", "Chest", 5.5, 0 },
				{ "House", "Chest", 5, 7 },
				{ "House", "Crown", 100, 0 },
				{ "Quarry", "Chest", 5, 0 },
				{ "House", "Chest", 1, 0 },
			}
		do
			local allowed, reason = KingdomSim.CanBuild(state, table.unpack(try))
			expect(allowed, table.concat(try, " ")).toBe(false)
			check(type(reason) == "string" and #reason > 0)
		end
		local allowed, reason = KingdomSim.CanAfford(state, "Keep")
		check(not allowed and string.find(reason, "people"))
		state.MostPeople = 1000
		_, reason = KingdomSim.CanAfford(state, "Bakery")
		check(string.find(reason, "planks"), reason)
		_, reason = KingdomSim.CanAfford(state, "SunTemple")
		check(string.find(reason, "in the sun"), reason)
	end)

	-- Work and what it lacks -----------------------------------------------------------------------------------------

	test("Work and Lacks tell what is missing", function()
		local state = rich(fresh())
		state.MostPeople = 100
		toShoulder(state)
		local mill = place(state, "Sawmill", "LeftShoulder")
		state.Goods.Planks = 0
		state.People.Settlers = 0
		run(state, 1, { Speed = 1 })
		expect(mill.Lacks).toBe("Workers")
		expect(mill.Work).toBe(0)
		state.People.Settlers = 40
		run(state, 1, { Speed = 1 })
		expect(mill.Lacks).toBe(nil)
		expect(mill.Work).toBe(1)
		expect(state.Workers.Settlers.Needed).toBe(CityConfig.Sawmill.Workers)
		check(math.abs(state.Workers.Settlers.Free - 40 + CityConfig.Sawmill.Workers) <= 1)
		run(state, 1)
		expect(mill.Lacks).toBe("Weather")
		close(mill.Work, KINGDOM.Least.Motion, 2)
		state.Goods.Wood = 0
		run(state, 1, { Speed = 1 })
		expect(mill.Lacks).toBe("Wood")
		state.Goods.Wood = 100
		state.Goods.Planks = 100000
		run(state, 1, { Speed = 1 })
		expect(mill.Lacks).toBe("Room")
		state.Goods.Planks = 0
		mill.Health = 0.2
		run(state, 1, { Speed = 1 })
		expect(mill.Lacks).toBe("Repair")
		expect(KingdomSim.Repair(state, mill.Id)).toBe(true)
		-- Cut the road
		local land = state.Land.LeftShoulder
		local whole = land.Cells
		land.Cells = string.gsub(whole, "r", ".")
		local wayless = Grid.Start("LeftShoulder")
		for cell = 1, #wayless do
			if Grid.IsWay("LeftShoulder", cell) then
				land.Cells = Grid.Set(land.Cells, cell, "r")
			end
		end
		if Grid.Reach(state)[mill.Id] == nil then
			run(state, 1, { Speed = 1 })
			expect(mill.Lacks).toBe("Road")
			expect(mill.Work).toBe(0)
		end
		land.Cells = whole
		run(state, 1, { Speed = 1 })
		expect(mill.Lacks).toBe(nil)
	end)

	test("a workshop short of goods works as fast as they come in, and never makes something from nothing", function()
		local state = fresh()
		state.MostPeople = 100
		toShoulder(state)
		state.People.Settlers = 30
		place(state, "TreeNursery", "LeftShoulder")
		place(state, "Sawmill", "LeftShoulder")
		place(state, "Sawmill", "LeftShoulder")
		state.Goods.Wood = 0
		state.Goods.Planks = 0
		for _ = 1, 40 do
			state.Goods.Water, state.Goods.Mushrooms = 50, 50
			run(state, 3, { Speed = 1 })
		end
		local wood = (CityConfig.TreeNursery.Makes.PerMinute + GoodsConfig.Wood.Wild.PerMinute) * 2
		local uses = CityConfig.Sawmill.Uses.Wood / CityConfig.Sawmill.Makes.PerMinute
		check(state.Goods.Planks * uses <= wood + 0.5, `{state.Goods.Planks} planks from {wood} wood`)
		check(state.Goods.Planks * uses >= wood * 0.8, `only {state.Goods.Planks} planks from {wood} wood`)
	end)

	test("each producer follows its own weather, and none stops for it", function()
		local function made(kind, grid, sensors)
			local state = fresh()
			state.MostPeople = 1000
			state.People.Settlers, state.People.Crafters = 30, 30
			if grid ~= "Chest" then
				toShoulder(state)
			end
			if CityConfig[kind].Makes.From == "Water" then
				-- A broad river in the valley across the shoulder: there is no water on the hills
				for cell = 1, Grid.Count(grid) do
					local row = select(2, Grid.At(grid, cell))
					if row >= 15 and row <= 17 and Grid.CanPaint(state, grid, cell, "Water") then
						state.Land[grid].Cells = Grid.Set(state.Land[grid].Cells, cell, "w")
					end
				end
			end
			local building = place(state, kind, grid)
			for good in CityConfig[kind].Uses or {} do
				state.Goods[good] = 80
			end
			state.Goods[CityConfig[kind].Makes.Good] = 20
			run(state, 1, sensors)
			return building.Work, building.Lacks
		end
		for kind, best in
			{
				TreeNursery = { Sun = 0.9 },
				RainBarrel = { Rain = 1, Sun = 0 },
				Windmill = { Speed = 1 },
				Sawmill = { Speed = 1 },
				GrainFarm = { Sun = 0.9 },
			}
		do
			local work = made(kind, "LeftShoulder", best)
			check(work >= 0.99, `{kind} works {work} at its best`)
			local worst, lacks = made(kind, "LeftShoulder", { Sun = 0 })
			check(worst > 0.1 and worst < 0.8, `{kind} works {worst} at its worst`)
			expect(lacks).toBe("Weather")
		end
		for _, try in
			{
				{ "DripWell", "Chest", {} },
				{ "HeartForge", "Chest", { Speed = 1 } },
				{ "FishingDock", "LeftShoulder", {} },
			}
		do
			local work, lacks = made(table.unpack(try))
			check(work >= 0.9 and lacks ~= "Weather", `{try[1]} works {work}: {lacks}`)
		end
	end)

	test("people of a higher rank help out, slower", function()
		local state = rich(fresh())
		state.People.Settlers, state.People.Crafters = 2, 20
		local quarry = place(state, "Quarry", "Chest")
		local cellar = place(state, "MushroomCellar", "Chest")
		state.Goods.Mushrooms, state.Goods.Stone = 10, 10
		run(state, 1)
		expect(cellar.Work).toBe(1) -- food comes first
		check(quarry.Work > 0.3 and quarry.Work < 0.7, `{quarry.Work}`)
		expect(quarry.Lacks).toBe("Workers")
	end)

	test("rates show what comes in and goes out", function()
		local state = fresh()
		place(state, "House", "Chest")
		place(state, "House", "Chest")
		state.People.Settlers = 10
		place(state, "DripWell", "Chest")
		state.Goods.Water = 40
		run(state, 60)
		close(state.Rates.Water.In, CityConfig.DripWell.Makes.PerMinute, 1)
		close(state.Rates.Water.Out, 10 * PeopleConfig.Ranks.Settlers.Goods.Water, 1)
	end)

	-- People ----------------------------------------------------------------------------------------------------------

	local function village()
		local state = rich(fresh())
		state.MostPeople = 12
		local house = place(state, "House", "Chest")
		place(state, "Market", "Chest")
		state.People.Settlers = 5
		return state, house
	end

	test("a house with all it needs asks to rise, and its people rise with it", function()
		local state, house = village()
		local allowed, reason = KingdomSim.CanRise(state, house.Id)
		check(not allowed and reason)
		local events = run(state, PeopleConfig.Ranks.Settlers.Rise.Seconds + 40)
		expect(count(events, "WantsRise")).toBe(1)
		expect(house.Rise).toBe(1)
		expect(#KingdomSim.Missing(state, house.Id)).toBe(0)
		local cost = KingdomSim.RiseCost(state, house.Id)
		local planks, people = state.Goods.Planks, KingdomSim.People(state)
		expect(KingdomSim.Rise(state, house.Id)).toBe(true)
		expect(state.Goods.Planks).toBe(planks - cost.Planks)
		expect(house.Level).toBe(2)
		expect(KingdomSim.People(state)).toBe(people)
		close(state.People.Crafters, 5, 2)
		expect(state.Homes.Crafters).toBe(PeopleConfig.Ranks.Crafters.PerHouse)
		events = run(state, 2)
		expect(count(events, "RankUp", "Crafters")).toBe(1)
		expect(count(events, "Rose")).toBe(1)
	end)

	test("a house without a market says so and does not rise", function()
		local state = rich(fresh())
		state.MostPeople = 12
		local house = place(state, "House", "Chest")
		run(state, 200)
		expect(house.Rise).toBe(0)
		expect(house.Lacks).toBe("Market")
		expect(KingdomSim.Missing(state, house.Id)[1]).toBe("Market")
		local _, reason = KingdomSim.CanRise(state, house.Id)
		check(string.find(reason, "market"), reason)
	end)

	test("shortages make people sad and few leave, but no town collapses", function()
		local state = village()
		for good in GoodsConfig do
			state.Goods[good] = 0
		end
		for _ = 1, 4 do
			place(state, "House", "Chest")
		end
		state.People.Settlers = 60
		local events = run(state, 1800)
		check(count(events, "Shortage") >= 1, "no shortage was told")
		check(state.Mood < 0.6, `mood {state.Mood}`)
		check(KingdomSim.People(state) >= 2, `{KingdomSim.People(state)} left`)
		for good in GoodsConfig do
			check(state.Goods[good] >= 0, good)
		end
	end)

	test("a town that spent everything recovers, even if nobody does anything", function()
		local state = fresh(9)
		state.MostPeople = 300
		toShoulder(state)
		local kinds = { "House", "House", "House", "Market", "School", "Bathhouse", "Tavern" }
		for _, kind in kinds do
			place(state, kind, if #state.Buildings < 4 then "Chest" else "LeftShoulder")
		end
		state.People.Settlers = 12
		for good in GoodsConfig do
			state.Goods[good] = 0
		end
		state.Coins = 0
		run(state, 600)
		check(state.Coins >= 10, `{state.Coins} coins`)
		check(state.CoinsPerMinute > 0 or state.Coins >= KINGDOM.PoorBelow - 2, `{state.CoinsPerMinute}`)
		check(state.Goods.Wood >= CityConfig.House.Cost.Wood, `{state.Goods.Wood} wood`)
		check(state.Goods.Stone >= 6, `{state.Goods.Stone} stone`)
		check(KingdomSim.CanAfford(state, "DripWell"))
	end)

	test("unpaid upkeep slows the work and is named", function()
		local state = fresh()
		state.MostPeople = 300
		toShoulder(state)
		for _ = 1, 2 do
			place(state, "Storehouse", "LeftShoulder")
		end
		local quarry = place(state, "Quarry", "Chest")
		state.Coins = 0
		state.People.Settlers = 3
		run(state, 4)
		check(quarry.Work < 1 and quarry.Work >= 0.55, `{quarry.Work}`)
		expect(quarry.Lacks).toBe("Coins")
	end)

	-- Land -------------------------------------------------------------------------------------------------------------

	test("filling buries nobody, from whichever end, and a stroke of 600 cells is cheap", function()
		local function hall(state, left, right, bottom, top)
			local land = state.Land.Chest
			for row = bottom, top do
				for column = left, right do
					land.Cells = Grid.Set(land.Cells, Grid.Cell("Chest", column, row), "1")
				end
			end
		end
		local function house(state, column, row)
			local building = {
				Id = state.NextId,
				Kind = "House",
				Grid = "Chest",
				Plot = Grid.Cell("Chest", column, row),
				Turn = 0,
				Level = 1,
				Health = 1,
				Progress = 1,
				Work = 0,
				Rise = 0,
			}
			state.NextId += 1
			table.insert(state.Buildings, building)
			return building
		end
		-- A hall of 38 x 16 under the first cave, with a house at its far end
		local state = fresh()
		hall(state, 22, 22, 19, 26)
		hall(state, 2, 39, 3, 18)
		local home = house(state, 4, 3)
		check(Grid.Reach(state)[home.Id], "people get to the house")
		local all = {}
		for row = 3, 18 do
			for column = 2, 39 do
				table.insert(all, Grid.Cell("Chest", column, row))
			end
		end
		check(#all >= 600, "a stroke of 600 cells or more")
		local began = os.clock()
		local filled, reason = KingdomSim.Paint(state, "Chest", all, "Fill")
		local took = os.clock() - began
		check(filled > 400 and filled <= #all - 9, `most of the hall is rock again: {filled} {reason}`)
		check(Grid.Reach(state)[home.Id], "and people still get to the house")
		print(`  Fill, {#all} cells of a hall: {math.round(took * 1e4) / 10} ms`)
		check(took < 0.5, `a stroke of 600 cells took {took} seconds`)
		for _, cell in Grid.Footprint("Chest", "House", home.Plot, 0) do
			check(Grid.IsDug(state.Land.Chest.Cells, cell), "the house keeps its room")
		end
		-- Without the house all of it goes, whichever end the stroke begins at
		for _, backwards in { false, true } do
			state = fresh()
			hall(state, 22, 22, 19, 26)
			hall(state, 2, 39, 3, 18)
			local cells = table.clone(all)
			if backwards then
				for index = 1, #cells // 2 do
					cells[index], cells[#cells + 1 - index] = cells[#cells + 1 - index], cells[index]
				end
			end
			expect((KingdomSim.Paint(state, "Chest", cells, "Fill"))).toBe(#all)
		end
		-- A winding tunnel, one cell wide, filled from its mouth: every cell but the last is somebody's only way at first
		state = fresh()
		local tunnel = {}
		for row = 26, 6, -1 do
			table.insert(tunnel, Grid.Cell("Chest", 22, row))
		end
		for column = 23, 34 do
			table.insert(tunnel, Grid.Cell("Chest", column, 6))
		end
		for row = 7, 20 do
			table.insert(tunnel, Grid.Cell("Chest", 34, row))
		end
		for _, cell in tunnel do
			state.Land.Chest.Cells = Grid.Set(state.Land.Chest.Cells, cell, "1")
		end
		local ok, why = KingdomSim.CanPaint(state, "Chest", tunnel[1], "Fill")
		check(not ok and string.find(why, "only way in there"), `the mouth alone may not be filled: {why}`)
		began = os.clock()
		expect((KingdomSim.Paint(state, "Chest", tunnel, "Fill"))).toBe(#tunnel)
		took = os.clock() - began
		print(`  Fill, a tunnel of {#tunnel} cells from its mouth: {math.round(took * 1e4) / 10} ms`)
		check(took < 0.5, `a tunnel of {#tunnel} cells took {took} seconds`)
		expect(state.Land.Chest.Cells).toBe(Grid.Start("Chest"))
		-- With somebody living at its end it stays open, all of it
		for _, cell in tunnel do
			state.Land.Chest.Cells = Grid.Set(state.Land.Chest.Cells, cell, "1")
		end
		hall(state, 33, 35, 21, 23)
		home = house(state, 34, 21)
		check(Grid.Reach(state)[home.Id], "people get to the house at the end")
		local none, word = KingdomSim.Paint(state, "Chest", tunnel, "Fill")
		expect(none).toBe(0)
		check(word == "People live behind there.", word)
		check(Grid.Reach(state)[home.Id], "and still do")
	end)

	test("painting costs what it should and stops when the goods run out", function()
		local state = fresh()
		toShoulder(state)
		state.Goods.Bricks = 3
		local row = {}
		for column = 5, 12 do
			table.insert(row, Grid.Cell("LeftShoulder", column, 17)) -- level ground, where water may be painted too
		end
		local walls, reason = KingdomSim.Paint(state, "LeftShoulder", row, "Wall")
		expect(walls).toBe(3)
		check(string.find(reason, "bricks"), reason)
		expect(state.Goods.Bricks).toBe(0)
		expect(KingdomSim.Paint(state, "LeftShoulder", row, "Clear")).toBe(3)
		close(state.Goods.Bricks, 3 * KINGDOM.Paint.Wall.Bricks * KINGDOM.PaintBack, 3)
		expect(KingdomSim.Paint(state, "LeftShoulder", row, "Water")).toBe(8)
		local none, why = KingdomSim.Paint(state, "Crown", { 20 }, "Road")
		check(none == 0 and why)
		expect(KingdomSim.Paint(state, "Chest", { 0, -1, 1.5, 9999 }, "Dig")).toBe(0)
		expect((KingdomSim.Paint(state, "Nowhere", { 1 }, "Dig"))).toBe(0)
		expect((KingdomSim.Paint(state, "Chest", { 1 }, "Paint"))).toBe(0)
	end)

	-- All goods, to see that nothing came or went
	local function goodsOf(state)
		return table.clone(state.Goods)
	end
	local function sameGoods(state, before, what)
		for good, amount in before do
			check(state.Goods[good] == amount, `{what}: {good} is {state.Goods[good]}, was {amount}`)
		end
	end
	local function shoulderRow(row, first, last)
		local cells = {}
		for column = first, last do
			table.insert(cells, Grid.Cell("LeftShoulder", column, row))
		end
		return cells
	end

	test("what is cleared or painted over gives its price back: undo and redo cost nothing", function()
		expect(KINGDOM.PaintBack).toBe(1)
		local state = fresh()
		toShoulder(state)
		local road, wall = KINGDOM.Paint.Road.Wood, KINGDOM.Paint.Wall.Bricks
		check(state.Limits.Wood >= 40 and state.Limits.Bricks >= 20, "room in the stores")
		state.Goods.Wood, state.Goods.Bricks = 40, 20
		local before = goodsOf(state)
		local row = shoulderRow(17, 9, 14) -- level ground, where water may be painted too
		-- Paint, undo, redo, undo: as the Undo and Redo keys do it
		for round = 1, 3 do
			expect(KingdomSim.Paint(state, "LeftShoulder", row, "Road")).toBe(6)
			expect(state.Goods.Wood).toBe(40 - 6 * road)
			expect(KingdomSim.Paint(state, "LeftShoulder", row, "Clear")).toBe(6)
			sameGoods(state, before, `round {round}`)
		end
		-- Painted over: the road's wood comes back for the wall, and the wall's bricks for the road
		expect(KingdomSim.Paint(state, "LeftShoulder", row, "Road")).toBe(6)
		expect(KingdomSim.Paint(state, "LeftShoulder", row, "Wall")).toBe(6)
		expect(state.Goods.Wood).toBe(40)
		expect(state.Goods.Bricks).toBe(20 - 6 * wall)
		expect(KingdomSim.Paint(state, "LeftShoulder", row, "Water")).toBe(6)
		sameGoods(state, before, "water over walls")
		expect(KingdomSim.Paint(state, "LeftShoulder", row, "Wall")).toBe(6)
		expect(KingdomSim.Paint(state, "LeftShoulder", row, "Road")).toBe(6)
		expect(state.Goods.Bricks).toBe(20)
		expect(state.Goods.Wood).toBe(40 - 6 * road)
		expect(KingdomSim.Paint(state, "LeftShoulder", row, "Clear")).toBe(6)
		sameGoods(state, before, "all of it away")
		expect(KingdomSim.Paint(state, "LeftShoulder", row, "Clear")).toBe(0)
		sameGoods(state, before, "nothing for free ground")
		-- Uneven amounts stay what they were, too
		state.Goods.Wood, state.Goods.Bricks = 12.3, 7.7
		for _ = 1, 20 do
			KingdomSim.Paint(state, "LeftShoulder", row, "Road")
			KingdomSim.Paint(state, "LeftShoulder", row, "Wall")
			KingdomSim.Paint(state, "LeftShoulder", row, "Clear")
		end
		close(state.Goods.Wood, 12.3, 9)
		close(state.Goods.Bricks, 7.7, 9)
		check(state.Goods.Wood <= 12.3 + 1e-12 and state.Goods.Bricks <= 7.7 + 1e-12, "not a crumb more")
	end)

	test("a road that is moved is paid out of what the old one gives back", function()
		local state = fresh()
		toShoulder(state)
		local road = KINGDOM.Paint.Road.Wood
		local old, new = shoulderRow(4, 3, 6), shoulderRow(6, 3, 6)
		state.Goods.Wood = 4 * road
		expect(KingdomSim.Paint(state, "LeftShoulder", old, "Road")).toBe(4)
		expect(state.Goods.Wood).toBe(0)
		local none, why = KingdomSim.Paint(state, "LeftShoulder", new, "Road")
		check(none == 0 and string.find(why, "wood"), why)
		expect(KingdomSim.CanPaint(state, "LeftShoulder", new[1], "Road")).toBe(false)
		expect(KingdomSim.Paint(state, "LeftShoulder", old, "Clear")).toBe(4)
		expect(state.Goods.Wood).toBe(4 * road)
		expect(KingdomSim.CanPaint(state, "LeftShoulder", new[1], "Road")).toBe(true)
		expect(KingdomSim.Paint(state, "LeftShoulder", new, "Road")).toBe(4)
		expect(state.Goods.Wood).toBe(0)
		-- A wall over it without wood: the road's wood comes back
		state.Goods.Bricks = 4
		expect(KingdomSim.Paint(state, "LeftShoulder", new, "Wall")).toBe(4)
		expect(state.Goods.Wood).toBe(4 * road)
		expect(state.Goods.Bricks).toBe(0)
	end)

	test("full stores take no more than they hold when a road is cleared", function()
		local state = fresh()
		toShoulder(state)
		local row = shoulderRow(4, 3, 8)
		local limit = state.Limits.Wood
		state.Goods.Wood = limit
		expect(KingdomSim.Paint(state, "LeftShoulder", row, "Road")).toBe(6)
		state.Goods.Wood = limit - 1
		expect(KingdomSim.Paint(state, "LeftShoulder", row, "Clear")).toBe(6)
		expect(state.Goods.Wood).toBe(limit)
		-- More than the stores hold stays as it is
		expect(KingdomSim.Paint(state, "LeftShoulder", row, "Road")).toBe(6)
		state.Goods.Wood = limit + 50
		expect(KingdomSim.Paint(state, "LeftShoulder", row, "Clear")).toBe(6)
		expect(state.Goods.Wood).toBe(limit + 50)
	end)

	test("what was there at birth is never worth anything", function()
		local state = fresh()
		toShoulder(state)
		-- The first street: free roads, with the way into the chest at its end
		local street, way = {}, nil
		for _, path in GridConfig.Paths do
			if path.Grid == "LeftShoulder" then
				for row = path.Bottom, path.Top do
					for column = path.Left, path.Right do
						local cell = Grid.Cell("LeftShoulder", column, row)
						if Grid.IsWay("LeftShoulder", cell) then
							way = cell
						else
							table.insert(street, cell)
						end
					end
				end
			end
		end
		check(#street >= 5 and way, "the first street")
		for _, cell in street do
			expect(string.sub(Grid.Start("LeftShoulder"), cell, cell)).toBe("r")
			expect(next(KingdomSim.PaintCost("Road", "LeftShoulder", cell))).toBe(nil)
			expect(next(KingdomSim.PaintBack("LeftShoulder", cell, "r"))).toBe(nil)
		end
		expect(KingdomSim.PaintCost("Road", "LeftShoulder", Grid.Cell("LeftShoulder", 3, 4)).Wood).toBe(
			KINGDOM.Paint.Road.Wood
		)
		state.Goods.Wood, state.Goods.Bricks = 0, #street
		local before = goodsOf(state)
		for round = 1, 3 do
			expect(KingdomSim.Paint(state, "LeftShoulder", street, "Clear")).toBe(#street)
			sameGoods(state, before, `round {round}: cleared`)
			-- Laid again without wood: it costs nothing either
			expect(KingdomSim.Paint(state, "LeftShoulder", street, "Road")).toBe(#street)
			sameGoods(state, before, `round {round}: laid again`)
		end
		-- A wall over it is paid for and comes back; the road under it never does
		expect(KingdomSim.Paint(state, "LeftShoulder", street, "Wall")).toBe(#street)
		expect(state.Goods.Wood).toBe(0)
		expect(state.Goods.Bricks).toBe(0)
		expect(KingdomSim.Paint(state, "LeftShoulder", street, "Water")).toBe(#street)
		expect(KingdomSim.Paint(state, "LeftShoulder", street, "Road")).toBe(#street)
		expect(KingdomSim.Paint(state, "LeftShoulder", street, "Clear")).toBe(#street)
		expect(KingdomSim.Paint(state, "LeftShoulder", street, "Road")).toBe(#street)
		sameGoods(state, before, "after walls and water")
		expect(Grid.Start("LeftShoulder")).toBe(state.Land.LeftShoulder.Cells)
		-- The way itself cannot be touched
		expect(KingdomSim.Paint(state, "LeftShoulder", { way }, "Clear")).toBe(0)
		sameGoods(state, before, "the way")
	end)

	test("a floor gives its wood back once, and the cave under it is worth nothing", function()
		local state = fresh()
		local floor = KINGDOM.Paint.Floor.Wood
		-- Open ground of the first cave, beside the heart
		local cells = {}
		for column = GridConfig.Heart.Left - 3, GridConfig.Heart.Left - 1 do
			local cell = Grid.Cell("Chest", column, GridConfig.Start.Row)
			check(string.sub(state.Land.Chest.Cells, cell, cell) == "1" and not Grid.IsHeart("Chest", cell), "open")
			table.insert(cells, cell)
		end
		state.Goods.Wood = 10
		local before = goodsOf(state)
		for round = 1, 3 do
			expect(KingdomSim.Paint(state, "Chest", cells, "Floor")).toBe(3)
			expect(state.Goods.Wood).toBe(10 - 3 * floor)
			expect(KingdomSim.Paint(state, "Chest", cells, "Clear")).toBe(3)
			sameGoods(state, before, `round {round}`)
			expect(KingdomSim.Paint(state, "Chest", cells, "Clear")).toBe(0)
			sameGoods(state, before, `round {round}: open ground`)
		end
		for _, cell in cells do
			expect(string.sub(state.Land.Chest.Cells, cell, cell)).toBe("1")
			expect(next(KingdomSim.PaintBack("Chest", cell, "1"))).toBe(nil)
			expect(next(KingdomSim.PaintBack("Chest", cell, "0"))).toBe(nil)
			expect(KingdomSim.PaintBack("Chest", cell, "2").Wood).toBe(floor * KINGDOM.PaintBack)
		end
		-- Filled with the floor in it: the wood comes back, and filling open ground gives nothing
		expect(KingdomSim.Paint(state, "Chest", cells, "Floor")).toBe(3)
		expect(KingdomSim.Paint(state, "Chest", { cells[1] }, "Fill")).toBe(1)
		expect(state.Goods.Wood).toBe(10 - 2 * floor)
		expect(KingdomSim.Paint(state, "Chest", { cells[2], cells[3] }, "Clear")).toBe(2)
		expect(KingdomSim.Paint(state, "Chest", { cells[2] }, "Fill")).toBe(1)
		sameGoods(state, before, "filled")
	end)

	test("late coins raise buildings: more room, a longer reach, more upkeep, and half of it back", function()
		local state = rich(fresh())
		state.MostPeople = 1000
		local store = place(state, "Storehouse", "Chest")
		local market = place(state, "Market", "Chest")
		run(state, 1)
		local limit, coins, wood = state.Limits.Wood, state.Coins, CityConfig.Storehouse.Levels[1]
		expect(KingdomSim.Rise(state, store.Id)).toBe(true)
		expect(store.Level).toBe(2)
		expect(state.Coins).toBe(coins - wood.Coins)
		check(state.Limits.Wood > limit, "no more room")
		expect(KingdomSim.Rise(state, market.Id)).toBe(true)
		run(state, 1)
		expect(KingdomSim.Rise(state, store.Id)).toBe(true)
		local allowed, reason = KingdomSim.CanRise(state, store.Id)
		check(not allowed and type(reason) == "string", "there is no fourth level")
		local copy = KingdomSim.Import(KingdomSim.Export(state), -5, "Test")
		expect(copy.Buildings[1].Level).toBe(3)
		local _, back = KingdomSim.RemoveGives(state, store.Id)
		local paid = CityConfig.Storehouse.Coins + wood.Coins + CityConfig.Storehouse.Levels[2].Coins
		expect(back).toBe(math.floor(paid * KINGDOM.RemoveShare))
	end)

	test("walls and soldiers cost upkeep", function()
		local state = rich(fresh())
		run(state, 1)
		local before = state.CoinsPerMinute
		state.Army = { Spears = 10 }
		run(state, 1)
		local paid = before - state.CoinsPerMinute
		check(paid >= 10 * KINGDOM.SoldierPay - 1 and paid <= 10 * KINGDOM.SoldierPay + 1, `{paid} coins`)
	end)

	test("rock pays once, however often it is dug", function()
		local state = fresh(77)
		local cells = underHeart(8, 7)
		local dug = KingdomSim.DigNow(state, "Chest", cells)
		check(dug > 10)
		local after = table.clone(state.Goods)
		KingdomSim.Paint(state, "Chest", cells, "Fill")
		KingdomSim.DigNow(state, "Chest", cells)
		for good, amount in after do
			expect(state.Goods[good], good).toBe(amount)
		end
	end)

	test("walls and moat close round the Keep, with a gate and a bridge", function()
		local state = rich(fresh())
		state.MostPeople = 1000
		for id in state.Open do
			state.Open[id] = true
		end
		-- On the summit of the shoulder's mountain: walls and a moat round it, up and down on the slope
		local mountain = GridConfig.Mountains.RightShoulder
		local x, y = math.floor(mountain.Column), math.ceil(mountain.Row) + 1
		local middle = Grid.Cell("RightShoulder", x, y)
		expect(Grid.Tier("RightShoulder", middle)).toBe(#mountain.Tiers)
		state.Land.RightShoulder.Cells = Grid.Start("RightShoulder")
		local done, reason = KingdomSim.Build(state, "Keep", "RightShoulder", middle, 1)
		check(done, reason)
		state.Buildings[1].Progress = 1
		run(state, 2)
		expect(KingdomSim.CastleOf(state).Rank).toBe(1)
		local function ring(far)
			local cells = {}
			for cell = 1, Grid.Count("RightShoulder") do
				local column, row = Grid.At("RightShoulder", cell)
				if math.max(math.abs(column - x), math.abs(row - y)) == far then
					table.insert(cells, cell)
				end
			end
			return cells
		end
		local walls = ring(4)
		local gate = table.find(walls, Grid.Cell("RightShoulder", x - 4, y))
		KingdomSim.Paint(state, "RightShoulder", { walls[gate] }, "Road")
		table.remove(walls, gate)
		local half = {}
		for index = 1, #walls // 2 do
			table.insert(half, walls[index])
		end
		KingdomSim.Paint(state, "RightShoulder", half, "Wall")
		local share = KingdomSim.CastleOf(state).Walls
		check(share > 0.2 and share < 0.9, `half a wall counts {share}`)
		KingdomSim.Paint(state, "RightShoulder", walls, "Wall")
		expect(KingdomSim.CastleOf(state).Walls).toBe(1)
		-- A ring with a hole is no moat
		local moat = ring(5)
		local low, high = math.huge, 0
		for _, cell in moat do
			local up = Grid.Rise("RightShoulder", Grid.At("RightShoulder", cell))
			low, high = math.min(low, up), math.max(high, up)
		end
		check(high - low > 0.05, "the moat runs up and down the slope")
		local last = table.remove(moat, #moat // 2) -- in a side, not at a corner
		expect(KingdomSim.Paint(state, "RightShoulder", moat, "Water")).toBe(#moat)
		check(KingdomSim.CastleOf(state).Moat < 1, "a moat with a hole")
		-- Closed, though it is not level: on a slope the water runs
		expect(KingdomSim.Paint(state, "RightShoulder", { last }, "Water")).toBe(1)
		local castle = KingdomSim.CastleOf(state)
		expect(castle.Moat, "water round the summit makes a moat").toBe(1)
		expect(castle.Rank).toBe(3)
		local coins = state.Coins
		local events = run(state, 3)
		expect(count(events, "CastleUp")).toBe(2)
		check(state.Coins > coins + 400)
		-- A hole
		KingdomSim.Paint(state, "RightShoulder", { walls[1], walls[2] }, "Clear")
		KingdomSim.Paint(state, "RightShoulder", { walls[5] }, "Clear")
		check(KingdomSim.CastleOf(state).Walls < 1)
	end)

	test("removing gives back half, all of a building site, and all of a Keep", function()
		local state = rich(fresh())
		state.MostPeople = 1000
		local market = place(state, "Market", "Chest")
		local goods, coins = KingdomSim.RemoveGives(state, market.Id)
		expect(goods.Wood).toBe(CityConfig.Market.Cost.Wood / 2)
		expect(coins).toBe(CityConfig.Market.Coins / 2)
		market.Progress = 0.5
		expect((KingdomSim.RemoveGives(state, market.Id)).Wood).toBe(CityConfig.Market.Cost.Wood)
		expect(KingdomSim.Remove(state, market.Id)).toBe(true)
		expect(KingdomSim.Remove(state, market.Id)).toBe(false)
	end)

	-- Weather of the body ---------------------------------------------------------------------------------------------

	test("quakes break, rest and wood mend, springs help", function()
		local state = rich(fresh())
		toShoulder(state)
		local house = place(state, "House", "LeftShoulder")
		local events = KingdomSim.Step(state, feel({ Impact = 1 }), DT)
		expect(count(events, "Quake")).toBe(1)
		local bare = 1 - house.Health
		check(bare > 0.05, `{bare}`)
		local cost = KingdomSim.RepairCost(state, house.Id)
		check(cost and cost >= 1)
		run(state, 5, { StillSeconds = 100 })
		check(house.Health > 1 - bare)
		house.Health = 1
		place(state, "Springs", "LeftShoulder")
		run(state, 3)
		KingdomSim.Step(state, feel({ Impact = 1 }), DT)
		check(1 - house.Health < bare, "springs do not help")
		for _ = 1, 40 do
			run(state, 2, { Impact = 1 })
		end
		check(house.Health >= 0 and count(run(state, 1), "Broken") == 0)
	end)

	test("too much rain floods the decks and drains again", function()
		local state = fresh()
		toShoulder(state)
		local outside = place(state, "House", "LeftShoulder")
		local inside = place(state, "House", "Chest")
		state.Goods.Water = 1000
		local events = run(state, 60, { Rain = 1, Sun = 0 })
		expect(count(events, "FloodStart")).toBe(1)
		check(outside.Health < 1 and inside.Health == 1)
		events = run(state, 120)
		expect(count(events, "FloodEnd")).toBe(1)
		expect(state.Flood).toBe(0)
	end)

	test("culture, wonders, discoveries, residents and stones", function()
		local state = rich(fresh(3))
		toShoulder(state)
		state.MostPeople = 150
		check(not KingdomSim.CanAfford(state, "SunTemple"))
		state.Culture.Sun = 1000
		expect(KingdomSim.MainCulture(state)).toBe("Sun")
		check(KingdomSim.CanAfford(state, "SunTemple"))
		local events = run(state, 2, { At = "OldBoot" })
		expect(count(events, "Discovery", "OldBoot")).toBe(1)
		expect(state.Discoveries.OldBoot).toBe(true)
		-- A kingdom, and quietly the stair to the Deep: once, no hidden places, kept in the save
		events = run(state, 2, { At = "Harrowmead" })
		expect(count(events, "SiteFound", "Harrowmead")).toBe(1)
		expect(count(events, "Discovery")).toBe(0)
		expect(count(run(state, 2, { At = "Harrowmead" }), "SiteFound")).toBe(0)
		expect(count(run(state, 2, { At = "DeepDoor" }), "SiteFound")).toBe(0)
		local back = KingdomSim.Import(KingdomSim.Export(state), 3, "Back")
		expect(back.Discoveries.Harrowmead).toBe(true)
		expect(back.Discoveries.DeepDoor).toBe(true)
		state.Totals.Quakes = 3
		state.Culture.Wind = 100
		events = run(state, 90)
		check(count(events, "Resident") >= 2, "nobody moved in")
		expect(KingdomSim.PickGolem(state, "Slate")).toBe(true)
		expect(state.Golem).toBe("Slate")
		expect(KingdomSim.PickGolem(state, "Cheese")).toBe(false)
	end)

	-- Requests -------------------------------------------------------------------------------------------------------

	test("nobody is stuck on a request to go somewhere", function()
		local state = fresh(5)
		Core.Memory(state).Finished = {}
		for id, request in RequestConfig do
			if request.Order < RequestConfig.GatherWood.Order then
				Core.Memory(state).Finished[id] = 1
			end
		end
		run(state, 4)
		expect(state.Request.Kind).toBe("GatherWood")
		run(state, KINGDOM.PutOffSeconds + 6)
		expect(state.Request.Kind).toBe("ThirdHouse")
	end)

	test("there is always a request, whatever is finished", function()
		local state = rich(fresh(5))
		state.MostPeople = 1000
		run(state, 1)
		local seen, finished = {}, 0
		for _ = 1, 400 do
			local request = state.Request
			if request then
				seen[request.Kind] = true
				Core.Memory(state).Finished[request.Kind] = finished + 1
				finished += 1
				state.Request = nil
				Core.Memory(state).RequestWait = -TownConfig.RepeatGapSeconds
			end
			run(state, 1)
		end
		check(finished > 60, `only {finished}`)
		check(state.Request or Core.Memory(state).RequestWait <= 0)
	end)

	test(
		"what has opened is asked for, and only then: caravans, Battle Isle, rock on the golem, the endless depths",
		function()
			local state = fresh(5)
			local function next(id)
				local memory = Core.Memory(state)
				for other, request in RequestConfig do
					memory.Finished[other] = if other ~= id then 1 else nil
				end
				memory.Later = {}
				memory.RequestWait = 0
				state.Request = nil
				run(state, 1)
				return state.Request ~= nil and state.Request.Kind == id
			end
			for _, id in { "FirstCaravan", "FirstFight", "FirstRock", "EndlessStart" } do
				expect(next(id), id).toBe(false)
			end
			state.MostPeople = 60
			expect(next("FirstCaravan"), "a caravan without a market").toBe(false)
			expect(next("FirstFight"), "a fight without a town").toBe(false)
			expect(next("FirstRock"), "rock").toBe(true)
			expect((KingdomSim.PackMass(rich(state), "Belly", true)), "packing").toBe(true)
			check(count(run(state, 1), "RequestDone", "FirstRock") == 1, "the rock doesn't count")
			for id = 1, 3 do
				table.insert(state.Buildings, {
					Id = 900 + id,
					Kind = "House",
					Grid = "Chest",
					Plot = 1,
					Turn = 0,
					Level = 1,
					Health = 1,
					Progress = 1,
					Work = 1,
				})
			end
			expect(next("FirstFight"), "fight").toBe(true)
			state.Totals.Fights = 1
			check(count(run(state, 1), "RequestDone", "FirstFight") == 1, "the round doesn't count")
			state.Totals.Deepest = 5
			expect(next("EndlessStart"), "endless").toBe(true)
		end
	)

	-- The Deep, power, expeditions ---------------------------------------------------------------------------------------

	test("deposits fill the stores up to the limit", function()
		local state = fresh()
		local fitted =
			KingdomSim.Deposit(state, { Ore = 30, Gems = 1000, Coins = 5, Cheese = 4, Stone = -3, Coal = 0 / 0 })
		expect(fitted.Ore).toBe(30)
		expect(fitted.Gems).toBe(GoodsConfig.Gems.Limit)
		expect(state.Goods.Gems).toBe(GoodsConfig.Gems.Limit)
		expect(fitted.Cheese).toBe(nil)
		expect(state.Goods.Stone).toBe(GoodsConfig.Stone.Start)
	end)

	test("power grows dearer and ends", function()
		local state = rich(fresh())
		local first = KingdomSim.PowerCost(state, "Skin")
		expect(first.Ore).toBe(PowerConfig.Skin.Cost.Ore)
		expect(KingdomSim.BuyPower(state, "Skin")).toBe(true)
		expect(state.Power.Skin).toBe(1)
		check(KingdomSim.PowerCost(state, "Skin").Ore > first.Ore)
		expect(count(run(state, 1), "Powered", "Skin")).toBe(1)
		state.Power.Skin = PowerConfig.Skin.MostLevel
		expect(KingdomSim.PowerCost(state, "Skin")).toBe(nil)
		expect(KingdomSim.BuyPower(state, "Skin")).toBe(false)
		expect(KingdomSim.BuyPower(state, "Wings")).toBe(false)
	end)

	test("both price lists of the anvil are one, and golden things join in later", function()
		local state = fresh()
		for id, config in PowerConfig do
			for level = 0, config.MostLevel do
				state.Power[id] = level
				expect(KingdomSim.PowerCost(state, id)).toEqual(DeepSim.PowerCost(id, level))
				for good in KingdomSim.PowerCost(state, id) or {} do
					check(GoodsConfig[good], `{id} costs {good}`)
				end
			end
		end
		state.Power.Skin = 0
		expect(KingdomSim.PowerCost(state, "Skin").Iron).toBe(nil)
	end)

	-- Leaving the town -------------------------------------------------------------------------------------------------

	test("a party sets out, is missed at work, comes home and is unpacked", function()
		local state = fresh()
		state.MostPeople = 30
		toShoulder(state)
		local sent, reason = KingdomSim.Send(state, "Wood", 2, 900)
		check(not sent and string.find(reason, "Hall"), reason)
		place(state, "WayfarersHall", "LeftShoulder")
		for _ = 1, 3 do
			place(state, "House", "Chest")
		end
		state.People.Settlers = 10
		run(state, 1)
		expect(state.Workers.Settlers.Free).toBe(10)
		expect(KingdomSim.Send(state, "Wood", 4, 900)).toBe(true)
		run(state, 1)
		expect(state.Workers.Settlers.Free).toBe(6)
		check(state.People.Settlers >= 10, "they still live here")
		check(not KingdomSim.Unpack(state, state.Expeditions[1].Id), "unpacked on the way")
		state.Goods.Wood = 0
		local events = run(state, 900, nil, 1)
		expect(count(events, "ExpeditionBack", "Wood")).toBe(1)
		expect(state.Totals.Expeditions).toBe(1)
		expect(KingdomSim.Unpack(state, state.Expeditions[1].Id)).toBe(true)
		expect(#state.Expeditions).toBe(0)
		check(state.Goods.Wood > 0)
	end)

	test("a party walks on while the player is away, also for a short time", function()
		local state = fresh()
		table.insert(
			state.Expeditions,
			{ Id = 1, Place = "Wood", People = 4, Seconds = 900, Left = 30, Brings = { Wood = 5 } }
		)
		KingdomSim.Away(state, 20)
		expect(state.Expeditions[1].Left).toBe(10)
		KingdomSim.Away(state, 20)
		expect(state.Expeditions[1].Left).toBe(0)
		expect(count(run(state, 1), "ExpeditionBack")).toBe(1)
	end)

	test("only news about a party makes a patch, not every step on its way", function()
		local state = fresh()
		state.Expeditions = {
			{ Id = 1, Place = "Wood", People = 4, Seconds = 900, Left = 900, Brings = { Wood = 30 } },
		}
		local base = KingdomPatch.Base(state, "Mine", 0)
		local function patch(now)
			local found = KingdomPatch.Diff(base, state, now)
			return if found then found.Expeditions else nil
		end
		state.Expeditions[1].Left = 300
		expect(patch(100)).toBe(nil)
		table.insert(
			state.Expeditions,
			{ Id = 2, Place = "Shore", People = 2, Seconds = 900, Left = 900, Brings = { Fish = 3 } }
		)
		expect(#patch(200)).toBe(2)
		state.Expeditions[1].Left = 0
		expect(patch(300)[1].Left).toBe(0)
		state.Expeditions[1].Brings.Wood = 29
		expect(patch(400)[1].Brings.Wood).toBe(29)
		table.remove(state.Expeditions, 1)
		expect(#patch(500)).toBe(1)
		state.Expeditions[1].Left = 5
		expect(patch(600)).toBe(nil)
		state.Army.Spears = 1
		expect(KingdomPatch.Diff(base, state, 700).Army).toEqual({ Spears = 1 })
	end)

	test("soldiers cost goods that somebody can make, and a save can't bring too many", function()
		for _, kind in BoardingConfig.Trained do
			for good in BoardingConfig.Kinds[kind].Cost do
				check(GoodsConfig[good], `{kind} cost {good}`)
			end
		end
		local state = rich(fresh())
		check(not KingdomSim.Train(state, "Spears"), "without barracks")
		toShoulder(state)
		place(state, "Barracks", "LeftShoulder")
		run(state, 1)
		expect(KingdomSim.Train(state, "Spears")).toBe(true)
		expect(state.Army).toEqual({ Spears = 1 })
		local data = KingdomSim.Export(state)
		assertStorable(data)
		expect(KingdomSim.Import(data, -5, "Test").Army).toEqual({ Spears = 1 })
		data.State.Army = { Spears = 1e9, Militia = 5, Archers = "many" }
		local army = KingdomSim.Import(data, -5, "Test").Army
		expect(army).toEqual({ Spears = BoardingConfig.MostSoldiers })
		data.State.Army = nil
		expect(KingdomSim.Import(data, -5, "Test").Army).toEqual({})
	end)

	test("they ask for the first trip, the Deep and soldiers, one step after the other", function()
		local state = rich(fresh(7))
		state.MostPeople = 1000
		toShoulder(state)
		local memory = Core.Memory(state)
		local function ask(kind)
			-- As if everything before it were done
			table.clear(memory.Finished)
			for id, request in RequestConfig do
				if request.Order < RequestConfig[kind].Order then
					memory.Finished[id] = 1
				end
			end
			state.Request = nil
			memory.RequestWait = 0
			run(state, 1)
			return state.Request and state.Request.Kind
		end
		local function finished(kind)
			run(state, 1)
			return memory.Finished[kind] ~= nil
		end

		check(ask("FirstExpedition") ~= "FirstExpedition", "a trip without a hall")
		place(state, "WayfarersHall", "LeftShoulder")
		state.People.Settlers = 12
		run(state, 1)
		expect(ask("FirstExpedition")).toBe("FirstExpedition")
		check(not finished("FirstExpedition"))
		expect(KingdomSim.Send(state, "Wood", 2, 900)).toBe(true)
		check(finished("FirstExpedition"), "done as soon as they set out")

		check(ask("FirstHaul") ~= "FirstHaul", "asks for a haul before the first visit")
		expect(ask("FirstDeep")).toBe("FirstDeep")
		check(not finished("FirstDeep"))
		KingdomSim.CountDeep(state, { Deepest = 1 })
		check(finished("FirstDeep"))
		expect(ask("FirstHaul")).toBe("FirstHaul")
		KingdomSim.CountDeep(state, { Mined = 12 })
		check(not finished("FirstHaul"))
		KingdomSim.CountDeep(state, { Mined = 8, MobsBeaten = 2 })
		check(finished("FirstHaul"))
		expect(ask("FirstPower")).toBe("FirstPower")
		expect(KingdomSim.BuyPower(state, "Skin")).toBe(true)
		check(finished("FirstPower"))

		check(ask("FirstSoldiers") ~= "FirstSoldiers", "soldiers without barracks")
		place(state, "Barracks", "LeftShoulder")
		expect(ask("FirstSoldiers")).toBe("FirstSoldiers")
		for _ = 1, 3 do
			check(not finished("FirstSoldiers"))
			expect(KingdomSim.Train(state, "Archers")).toBe(true)
		end
		check(finished("FirstSoldiers"))
		-- Everything that has to be there first is asked for first
		for _, pair in
			{
				{ "FirstHall", "FirstExpedition" },
				{ "FirstDeep", "FirstHaul" },
				{ "FirstHaul", "FirstPower" },
				{ "FirstPower", "SecondLevel" },
				{ "FirstForge", "FirstArmory" },
				{ "FirstBakery", "FirstSoldiers" },
				{ "FirstArmory", "FirstBarracks" },
				{ "FirstBarracks", "FirstSoldiers" },
			}
		do
			check(RequestConfig[pair[1]].Order < RequestConfig[pair[2]].Order, `{pair[2]} before {pair[1]}`)
		end
	end)

	-- Saving -----------------------------------------------------------------------------------------------------------

	local function same(a, b, path)
		if type(a) == "table" and type(b) == "table" then
			for key, value in a do
				same(value, b[key], `{path}.{key}`)
			end
			for key in b do
				check(a[key] ~= nil, `{path}.{key} is new`)
			end
		elseif type(a) == "number" and type(b) == "number" then
			check(math.abs(a - b) < 1e-6, `{path}: {a} is not {b}`)
		else
			check(a == b, `{path}: {a} is not {b}`)
		end
	end

	test("a kingdom that was played comes back from its save as it was, and plays on the same", function()
		local play = require("./kingdom_bot")(h)
		local state = play({ minutes = 45, jumpEvery = 60, jump = 0.5 }).State
		table.insert(state.Expeditions, {
			Id = state.NextId,
			Place = "Forest",
			People = 2,
			Seconds = 900,
			Left = 400,
			Brings = { Wood = 20 },
		})
		state.NextId += 1
		state.Power.Pick = 3
		local data = KingdomSim.Export(state)
		assertStorable(data)
		local back = KingdomSim.Import(data, state.TownId, state.Name)
		same(data, KingdomSim.Export(back), "save")
		expect(#back.Buildings).toBe(#state.Buildings)
		run(state, 60)
		run(back, 60)
		expect(KingdomSim.People(back)).toBe(KingdomSim.People(state))
		for good, amount in state.Goods do
			check(math.abs(back.Goods[good] - amount) < 3, `{good}: {back.Goods[good]} is not {amount}`)
		end
	end)

	-- Saves from before the mountains: what stood on level ground stands on a slope now, and nothing may be taken down
	test("a save with anything anywhere on the decks loads unchanged on the mountains", function()
		local kinds = {}
		for kind, config in CityConfig do
			if config.Place ~= "Cave" and not config.OnlyOne and kind ~= "Gatehouse" then
				table.insert(kinds, kind)
			end
		end
		table.sort(kinds)
		local across = {} -- how many buildings stand on a base of so many cells' height, rounded down
		for seed = 1, 4 do
			local roll = 7919 * seed
			local function dice(sides)
				roll = roll * 48271 % 2147483647
				return roll % sides + 1
			end
			local state = fresh(4)
			for id in state.Open do
				state.Open[id] = true
			end
			for _, id in Grid.Ids do
				if Grid.Of(id).Kind == "Deck" then
					local cells = string.split(Grid.Start(id), "")
					for cell, now in cells do
						if now == "." and not Grid.IsWay(id, cell) then
							-- Every cell is painted the first time, so that nothing can be built, then fewer and fewer
							local side = dice(3 * 8 ^ (seed - 1))
							cells[cell] = if side <= 3 then string.sub("rw#", side, side) else "."
						end
					end
					state.Land[id].Cells = table.concat(cells)
					for cell = 1, Grid.Count(id) do
						local kind, turn = kinds[dice(#kinds)], dice(4) - 1
						if #state.Buildings < 380 and Grid.Fits(state, id, kind, cell, turn) then
							table.insert(state.Buildings, {
								Id = state.NextId,
								Kind = kind,
								Grid = id,
								Plot = cell,
								Turn = turn,
								Level = 1,
								Health = 1,
								Progress = 1,
								Work = 0,
								Stock = 0,
								Rise = if kind == "House" then 0 else nil,
							})
							state.NextId += 1
							local foot = Grid.Foot(id, kind, cell, turn) // GridConfig.Cell
							across[foot] = (across[foot] or 0) + 1
						end
					end
				end
			end
			local data = KingdomSim.Export(state)
			assertStorable(data)
			local back = KingdomSim.Import(data, 4, "Test")
			expect(#back.Buildings).toBe(#state.Buildings)
			local again = KingdomSim.Export(back)
			same(data.State.Land, again.State.Land, "land")
			same(data.State.Buildings, again.State.Buildings, "buildings")
			same(data.State.Goods, again.State.Goods, "goods") -- nothing was paid back
			for _, id in Grid.Ids do
				expect(back.Land[id].Cells).toBe(state.Land[id].Cells)
			end
			run(back, 5)
			expect(#back.Buildings).toBe(#state.Buildings)
		end
		-- On level ground, on gentle and on steep slopes: only the biggest have a base more than two cells high
		for cells, least in { [0] = 20, [1] = 20, [2] = 10 } do
			check((across[cells] or 0) >= least, `{across[cells]} buildings on a base of {cells} cells`)
		end
		print(`    on a base of 0, 1, 2 cells: {across[0]}, {across[1]}, {across[2]} buildings`)
	end)

	test("damaged saves never crash and never give a broken kingdom", function()
		local good = rich(fresh(4))
		place(good, "House", "Chest")
		local data = KingdomSim.Export(good)
		expect(KingdomSim.Import(nil, 1, "A")).toBe(nil)
		expect(KingdomSim.Import({}, 1, "A")).toBe(nil)
		expect(KingdomSim.Import({ Version = 99, State = {} }, 1, "A")).toBe(nil)
		local bad = { -5, 0 / 0, math.huge, "x", {}, true, { { 1 } } }
		local function spoil(value, pick)
			if type(value) ~= "table" then
				return value
			end
			local copy = {}
			for key, child in value do
				pick.At += 1
				copy[key] = if pick.At % 7 == pick.Of then bad[pick.At % #bad + 1] else spoil(child, pick)
			end
			return copy
		end
		for of = 0, 6 do
			local state = KingdomSim.Import({
				Version = 2,
				State = spoil(data.State, { At = 0, Of = of }),
				Memory = spoil(data.Memory, { At = 3, Of = of }),
			}, 4, "A")
			check(state)
			run(state, 20, { Rain = 0.5, Impact = 0.6 })
			assertStorable(KingdomSim.Export(state))
			for id, amount in state.Goods do
				check(amount == amount and amount >= 0, id)
			end
		end
	end)

	test("a town of the first version keeps its people and is paid for its houses", function()
		local old = TownSim.new(8, "Old")
		old.Population, old.MostPeople = 72, 80
		old.Resources = { Water = 20, Food = 12, Wood = 33, Ore = 9 }
		old.Culture.Rain = 90
		old.Discoveries.OldBoot = true
		old.Residents = { "Pim", "Bram" }
		old.Golem = "Slate"
		(old :: any).Festivals = { RainDance = 2 } -- there were festivals once
		table.insert(
			old.Buildings,
			{ Id = 1, Kind = "Hut", District = "LeftShoulder", Plot = 1, Health = 1, Progress = 1 }
		)
		table.insert(old.Buildings, { Id = 2, Kind = "Cottage", District = "Back", Plot = 1, Health = 1, Progress = 1 })
		local state = KingdomSim.Import(TownSim.Export(old), 8, "Old")
		expect(state.MostPeople).toBe(80)
		expect(KingdomSim.People(state)).toBe(KINGDOM.ImportPeople)
		check(state.Goods.Wood > GoodsConfig.Wood.Start + 33, `{state.Goods.Wood} wood`)
		expect(state.Culture.Rain).toBe(90)
		expect(state.Golem).toBe("Slate")
		expect(#state.Residents).toBe(2)
		expect((state :: any).Festivals).toBe(nil)
		expect(state.Discoveries.OldBoot).toBe(true)
		expect(#state.Buildings).toBe(0)
		expect(state.Open.RightShoulder).toBe(true)
		run(state, 30)
		expect(state.Request.Kind).toBe("FirstDig")
		check(KingdomSim.People(state) >= KINGDOM.ImportPeople - 2)
		same(KingdomSim.Export(state), KingdomSim.Export(KingdomSim.Import(KingdomSim.Export(state), 8, "Old")), "save")
	end)

	test("sleep mends, fills and never takes", function()
		local state = village()
		for good in GoodsConfig do
			state.Goods[good] = 0
		end
		state.Buildings[1].Health = 0.3
		state.Flood = 1
		state.CoinsPerMinute = 10
		local coins = state.Coins
		KingdomSim.Away(state, 10)
		expect(state.Buildings[1].Health).toBe(0.3)
		KingdomSim.Away(state, 8 * 3600)
		expect(state.Buildings[1].Health).toBe(1)
		expect(state.Flood).toBe(0)
		check(state.Goods.Wood > 50 and state.Goods.Jewels == 0)
		expect(state.Coins).toBe(coins + 10 * KINGDOM.AwayCoinMinutes)
		expect(count(run(state, 1), "Away")).toBe(1)
	end)

	test("damage of a fight is carried over in part", function()
		local state = village()
		local fought = KingdomSim.Import(KingdomSim.Export(state), -5, "Copy")
		fought.Buildings[1].Health = 0
		KingdomSim.KeepDamage(state, fought, 0.5)
		expect(state.Buildings[1].Health).toBe(0.5)
	end)

	test("houses soon know of a road that joins or parts them from the market", function()
		local state = village()
		toShoulder(state)
		local house = place(state, "House", "LeftShoulder")
		run(state, 1)
		check(not table.find(KingdomSim.Missing(state, house.Id), "Market"), "the market is out of reach")
		local cells = state.Land.Chest.Cells
		for row = 1, Grid.Of("Chest").Rows do
			state.Land.Chest.Cells = Grid.Set(state.Land.Chest.Cells, Grid.Cell("Chest", 5, row), "0")
		end
		run(state, 60)
		check(table.find(KingdomSim.Missing(state, house.Id), "Market"), "the market is still in reach")
		state.Land.Chest.Cells = cells
		run(state, 60)
		check(not table.find(KingdomSim.Missing(state, house.Id), "Market"), "the market is out of reach")
	end)

	-- Speed -----------------------------------------------------------------------------------------------------------

	test("a kingdom of 150 buildings steps in under a millisecond", function()
		local state = rich(fresh(6))
		state.MostPeople = 1000
		for id in state.Open do
			state.Open[id] = true
		end
		for _, id in Grid.Ids do
			if Grid.Of(id).Kind == "Cave" then
				state.Land[id].Cells = string.gsub(state.Land[id].Cells, "0", "1")
			else
				local cells = string.gsub(state.Land[id].Cells, "%.", "r")
				state.Land[id].Cells = cells
			end
		end
		state.People.Settlers, state.People.Crafters, state.People.Guildfolk, state.People.Courtiers = 120, 120, 90, 30
		local kinds = {}
		for kind, config in CityConfig do
			if not config.Decor and not config.OnlyOne and config.Fit.W <= 5 and config.Place ~= "Deck" then
				table.insert(kinds, kind)
			end
		end
		table.sort(kinds)
		-- Not one of these would fit where it stands; that costs the same
		for index = 1, 150 do
			local id = Grid.Ids[index % #Grid.Ids + 1]
			local kind = if index % 3 == 0 then "House" else kinds[index % #kinds + 1]
			table.insert(state.Buildings, {
				Id = index,
				Kind = kind,
				Grid = id,
				Plot = 20 + index * 7 % (Grid.Count(id) - 30),
				Turn = 0,
				Level = if kind == "House" then index % 4 + 1 else 1,
				Health = 1,
				Progress = 1,
				Work = 0,
				Rise = if kind == "House" then 0 else nil,
			})
		end
		state.NextId = 200
		run(state, 5)
		local best, changed = math.huge, math.huge
		for _ = 1, 20 do
			local begun = os.clock()
			for _ = 1, 20 do
				KingdomSim.Step(state, feel(), DT)
			end
			best = math.min(best, (os.clock() - begun) / 20)
		end
		for index = 1, 10 do
			local cell = Grid.Cell("Crown", 6 + index % 5, 6)
			state.Land.Crown.Cells = Grid.Set(
				state.Land.Crown.Cells,
				cell,
				if string.sub(state.Land.Crown.Cells, cell, cell) == "r" then "." else "r"
			)
			local begun = os.clock()
			KingdomSim.Step(state, feel(), DT)
			changed = math.min(changed, os.clock() - begun)
		end
		print(
			string.format(
				"  150 buildings: %.3f ms a step; %.2f ms when land or buildings changed",
				best * 1000,
				changed * 1000
			)
		)
		check(best < 0.001, `{best * 1000} ms`)
	end)

	test("a save with three terraces on the back keeps what lies on today's rows, and pays back the rest", function()
		local state = KingdomSim.new(9, "Test")
		state.MostPeople = 300
		state.Coins = 50
		local saved = KingdomSim.Export(state)
		-- 42 x 30 cells; row 12 of them is row 8 of today
		local cells = {}
		for cell = 1, 42 * 30 do
			local column, row = (cell - 1) % 42 + 1, (cell - 1) // 42 + 1
			cells[cell] = if row == 12
					or row == 2
					or row == 25
				then "r"
				elseif row == 16 and column < 20 then "w"
				else "."
		end
		saved.State.Land.Back = { Cells = table.concat(cells) }
		local function house(id, column, row)
			return {
				Id = id,
				Kind = "House",
				Grid = "Back",
				Plot = (row - 1) * 42 + column,
				Turn = 0,
				Level = 1,
				Health = 1,
				Progress = 1,
			}
		end
		saved.State.Buildings = {
			house(801, 10, 10), -- by the street, on ground that stays
			house(802, 10, 4), -- on the rows behind his head, half of it
			house(803, 10, 2),
			house(804, 10, 23), -- on the lowest terrace
			house(805, 41, 17), -- beyond the uneven rim
		}
		saved.State.Plans = {
			{ Id = 811, Kind = "House", Grid = "Back", Plot = (10 - 1) * 42 + 20, Turn = 0 },
			{ Id = 812, Kind = "House", Grid = "Back", Plot = (26 - 1) * 42 + 20, Turn = 0 },
		}
		saved.State.NextId = 900
		local wood = saved.State.Goods.Wood
		local before = table.clone(saved.State.Land.Back)
		local again = KingdomSim.Import(saved, 9, "Test")
		local land = again.Land.Back.Cells
		check(Grid.Valid("Back", land), "its land is sound")
		expect(string.sub(land, 7 * 42 + 1, 8 * 42)).toBe(string.rep("r", 42))
		expect(string.sub(land, 11 * 42 + 1, 12 * 42)).toBe(
			"xxx" .. string.rep("w", 16) .. string.rep(".", 17) .. "xxxxxx"
		)
		expect(#again.Buildings).toBe(1)
		expect(again.Buildings[1].Id).toBe(801)
		expect(again.Buildings[1].Plot).toBe(Grid.Cell("Back", 10, 6))
		expect(again.Goods.Wood).toBe(wood + 4 * CityConfig.House.Cost.Wood)
		expect(again.Coins).toBe(50 + 4 * CityConfig.House.Coins)
		expect(#again.Plans).toBe(1)
		expect(again.Plans[1].Plot).toBe(Grid.Cell("Back", 20, 6))
		-- What was handed over is left as it was, and the new save comes back the same
		expect(saved.State.Land.Back.Cells).toBe(before.Cells)
		local third = KingdomSim.Import(KingdomSim.Export(again), 9, "Test")
		expect(third.Land.Back.Cells).toBe(land)
		expect(#third.Buildings).toBe(1)
		expect(third.Goods.Wood).toBe(again.Goods.Wood)
	end)

	test("the same inputs make the same kingdom", function()
		local play = require("./kingdom_bot")(h)
		local a = play({ minutes = 20, jumpEvery = 60, jump = 0.5 }).State
		local b = play({ minutes = 20, jumpEvery = 60, jump = 0.5 }).State
		same(KingdomSim.Export(a), KingdomSim.Export(b), "kingdom")
	end)
	check(ResidentConfig)
end
