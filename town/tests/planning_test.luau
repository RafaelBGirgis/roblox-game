--!nonstrict
-- City planning (KINGDOM.md, "City planning"): plans and how they are built, rows, moving, and what a place is worth.
return function(h)
	local KingdomSim = h.load("Sim/KingdomSim")
	local KingdomMaker = h.load("Sim/KingdomMaker")
	local KingdomPatch = h.load("KingdomPatch")
	local Layout = h.load("Sim/Kingdom/Layout")
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local TownConfig = h.load("Config/TownConfig")
	local CityConfig = h.load("Config/CityConfig")
	local GoodsConfig = h.load("Config/GoodsConfig")
	local SaveConfig = h.load("Config/SaveConfig")
	local assertStorable = require("./server_sim").assertStorable
	local expect, test, check = h.expect, h.test, h.check
	local DT = TownConfig.StepSeconds
	local KINGDOM = TownConfig.Kingdom
	local PLANNING = KINGDOM.Planning
	local SHOULDER = "LeftShoulder"
	local STREET = 18 -- the row of the shoulder's first road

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

	local function run(state, seconds, dt)
		local events = {}
		local sensors = feel()
		for _ = 1, math.ceil(seconds / (dt or DT) - 1e-9) do
			for _, event in KingdomSim.Step(state, sensors, dt or DT) do
				table.insert(events, event)
			end
		end
		return events
	end

	local function named(events, kind)
		local found = {}
		for _, event in events do
			if event.Kind == kind then
				table.insert(found, event)
			end
		end
		return found
	end

	local function copy(value)
		if type(value) ~= "table" then
			return value
		end
		local result = {}
		for key, item in value do
			result[key] = copy(item)
		end
		return result
	end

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

	local function rich(state)
		for good in GoodsConfig do
			state.Goods[good] = 5000
		end
		state.Coins = 100000
		return state
	end

	-- Only so much of each good, and nothing of all the others
	local function purse(state, goods, coins)
		for good in GoodsConfig do
			state.Goods[good] = goods[good] or 0
		end
		state.Coins = coins or 0
	end

	local function dice(seed)
		local state = seed * 7919 + 13
		return function()
			state = (state * 48271) % 2147483647
			return state / 2147483647
		end
	end

	local function at(column, row)
		return Grid.Cell(SHOULDER, column, row)
	end
	-- Plots for houses along the street: `north` with the door to the south (turn 0), `south` the other way (turn 2)
	local function north(index)
		return at(3 + index * 3, STREET + 2)
	end
	local function south(index)
		return at(3 + index * 3, STREET - 2)
	end

	-- A town that knows every building and has every district, with a tunnel to the left shoulder and a street right
	-- across it
	local function town(townId)
		local state = rich(KingdomSim.new(townId or -5, "Test"))
		state.MostPeople = 1000
		state.Tier = #KINGDOM.Tiers
		for id in state.Open do
			state.Open[id] = not Grid.Of(id).Pack -- those need packed rock
		end
		for _, way in GridConfig.Ways do
			if way.B == SHOULDER then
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
		local land = state.Land[SHOULDER]
		for column = 5, 29 do
			land.Cells = Grid.Set(land.Cells, at(column, STREET), "r")
		end
		check(Grid.Reached(state)[SHOULDER], "the shoulder is not joined")
		return state
	end

	local function find(state, id)
		for _, building in state.Buildings do
			if building.Id == id then
				return building
			end
		end
		return nil
	end

	local function kindsOf(state)
		local kinds = {}
		for index, building in state.Buildings do
			kinds[index] = building.Kind
		end
		return kinds
	end

	local function goodsOf(state)
		local goods = table.clone(state.Goods)
		goods.Coins = state.Coins
		return goods
	end

	-- A finished building, for free
	local function stand(state, kind, plot, turn, grid)
		local building = {
			Id = state.NextId,
			Kind = kind,
			Grid = grid or SHOULDER,
			Plot = plot,
			Turn = turn,
			Level = 1,
			Health = 1,
			Progress = 1,
			Work = 0,
			Rise = if kind == "House" then 0 else nil,
		}
		check(Grid.Fits(state, building.Grid, kind, plot, turn), `no room for a {kind}`)
		state.NextId += 1
		table.insert(state.Buildings, building)
		return building
	end

	-- The ids in a set of buildings, in rising order
	local function ids(set)
		local list = {}
		for id in set do
			table.insert(list, id)
		end
		table.sort(list)
		return list
	end

	local function keys(set)
		local list = {}
		for key in set or {} do
			table.insert(list, key)
		end
		table.sort(list)
		return list
	end

	-- Plans ----------------------------------------------------------------------------------------------------------

	test("the numbers of planning are where the contract says", function()
		expect(PLANNING.MostPlans).toBe(60)
		expect(PLANNING.MostRow).toBe(12)
	end)

	test("a plan costs nothing, and plans are built in the order they were made, one a second", function()
		local state = town()
		local before = goodsOf(state)
		local first = state.NextId
		local built, planned, reason =
			KingdomSim.Plan(state, "House", SHOULDER, { north(1), north(2), north(3), north(4) }, 0, false)
		expect(built).toBe(0)
		expect(planned).toBe(4)
		expect(reason).toBeNil()
		expect(goodsOf(state)).toEqual(before)
		expect(#state.Buildings).toBe(0)
		expect(#state.Plans).toBe(4)
		for index, plan in state.Plans do
			expect(plan).toEqual({
				Id = first + index - 1,
				Kind = "House",
				Grid = SHOULDER,
				Plot = north(index),
				Turn = 0,
			})
		end
		expect(state.NextId).toBe(first + 4)
		-- The first at once, then one each second
		run(state, DT)
		expect(#state.Buildings).toBe(1)
		expect(state.Buildings[1].Id).toBe(first)
		expect(state.Buildings[1].Plot).toBe(north(1))
		expect(state.Buildings[1].Progress < 1).toBe(true)
		expect(state.Goods.Wood).toBe(before.Wood - CityConfig.House.Cost.Wood)
		run(state, PLANNING.Seconds - DT)
		expect(#state.Buildings).toBe(1)
		run(state, DT)
		expect(#state.Buildings).toBe(2)
		expect(#state.Plans).toBe(2)
		local events = run(state, 2 * PLANNING.Seconds)
		expect(#state.Buildings).toBe(4)
		expect(state.Plans).toBeNil()
		for index, building in state.Buildings do
			expect(building.Id).toBe(first + index - 1)
			expect(building.Plot).toBe(north(index))
			expect(building.Turn).toBe(0)
		end
		expect(state.Goods.Wood).toBe(before.Wood - 4 * CityConfig.House.Cost.Wood)
		expect(#named(events, "PlanLost")).toBe(0)
		events = run(state, KINGDOM.BuildSeconds.Homes + 1)
		expect(#named(events, "Built")).toBe(4)
		expect(state.Buildings[4].Progress).toBe(1)
		expect(state.NextId).toBe(first + 4) -- the building keeps the plan's Id
	end)

	test("a plan that can't be paid keeps its turn: nothing later takes what it waits for", function()
		local state = town()
		local tavern, store, house = CityConfig.Tavern, CityConfig.Storehouse, CityConfig.House
		check(tavern.Cost.Planks and not tavern.Cost.Wood and tavern.Coins > 0, "a tavern is made of planks and coins")
		check(
			store.Cost.Wood and store.Coins > 0 and house.Coins == 0,
			"a storehouse costs wood and coins, a house wood"
		)
		-- A tavern first, then a storehouse, then a house
		expect(select(2, KingdomSim.Plan(state, "Tavern", SHOULDER, { north(1) }, 0, false))).toBe(1)
		expect(select(2, KingdomSim.Plan(state, "Storehouse", SHOULDER, { at(14, STREET + 2) }, 0, false))).toBe(1)
		expect(select(2, KingdomSim.Plan(state, "House", SHOULDER, { north(6) }, 0, false))).toBe(1)
		-- No planks: the tavern waits, and its coins wait with it. So the storehouse can't be paid either, and its wood
		-- waits too: there is one piece too little for the house
		purse(state, { Wood = store.Cost.Wood + house.Cost.Wood - 1 }, tavern.Coins + store.Coins - 5)
		run(state, 2)
		expect(#state.Buildings).toBe(0)
		expect(#state.Plans).toBe(3)
		-- One piece more: the house fits beside what the storehouse needs
		purse(state, { Wood = store.Cost.Wood + house.Cost.Wood }, tavern.Coins + store.Coins - 5)
		run(state, 2)
		expect(kindsOf(state)).toEqual({ "House" })
		expect(state.Goods.Wood).toBe(store.Cost.Wood)
		-- Coins for both: the storehouse goes before the tavern, and leaves the tavern's coins
		state.Coins = tavern.Coins + store.Coins
		run(state, 1)
		expect(kindsOf(state)).toEqual({ "House", "Storehouse" })
		check(state.Goods.Wood < 1, `{state.Goods.Wood} wood is left`) -- but for a twig somebody picked up
		check(state.Coins >= tavern.Coins and state.Coins < tavern.Coins + 2, `{state.Coins} coins are left`)
		expect(#state.Plans).toBe(1)
		state.Goods.Planks = tavern.Cost.Planks
		run(state, 1)
		expect(kindsOf(state)).toEqual({ "House", "Storehouse", "Tavern" })
		expect(state.Goods.Planks).toBe(0)
		check(state.Coins < 2, `{state.Coins} coins are left`)
		expect(state.Plans).toBeNil()
	end)

	test("a later plan that needs other goods does not wait", function()
		local state = town()
		check(CityConfig.Tavern.Cost.Planks and not CityConfig.Tavern.Cost.Wood, "a tavern is made of planks")
		KingdomSim.Plan(state, "Tavern", SHOULDER, { north(1) }, 0, false)
		KingdomSim.Plan(state, "House", SHOULDER, { north(2), north(3) }, 0, false)
		purse(state, { Wood = 2 * CityConfig.House.Cost.Wood }, 1000)
		run(state, 3)
		expect(kindsOf(state)).toEqual({ "House", "House" })
		expect(#state.Plans).toBe(1)
		expect(state.Plans[1].Kind).toBe("Tavern")
	end)

	test("a plan that the stores can never pay for holds nothing back", function()
		local state = town()
		KingdomSim.Plan(state, "Keep", SHOULDER, { at(10, STREET + 6) }, 0, false)
		expect(#state.Plans).toBe(1)
		KingdomSim.Plan(state, "Storehouse", SHOULDER, { at(14, STREET - 2) }, 2, false)
		purse(state, { Wood = CityConfig.Storehouse.Cost.Wood, Stone = 10, Bricks = 10 }, 100000)
		local tooMuch = false
		for good, amount in CityConfig.Keep.Cost do
			tooMuch = tooMuch or amount > state.Limits[good]
		end
		check(tooMuch, "a new town can store what a Keep costs")
		run(state, 2)
		expect(kindsOf(state)).toEqual({ "Storehouse" })
		expect(state.Plans[1].Kind).toBe("Keep")
	end)

	test("plans that wait are laid out only; building by hand never waits", function()
		local state = town()
		KingdomSim.SetPlansWait(state, true)
		expect(state.PlansWait).toBe(true)
		KingdomSim.Plan(state, "House", SHOULDER, { north(1), north(2) }, 0, false)
		run(state, 10)
		expect(#state.Buildings).toBe(0)
		expect(#state.Plans).toBe(2)
		-- By hand, and a row with `now`, are built all the same
		expect(KingdomSim.Build(state, "House", SHOULDER, north(3), 0)).toBe(true)
		expect((KingdomSim.Plan(state, "House", SHOULDER, { north(4) }, 0, true))).toBe(1)
		expect(#state.Buildings).toBe(2)
		expect(#state.Plans).toBe(2)
		KingdomSim.SetPlansWait(state, false)
		expect(state.PlansWait).toBeNil()
		run(state, 3)
		expect(#state.Buildings).toBe(4)
		expect(state.Plans).toBeNil()
	end)

	test("what the player builds or paints by hand does not wait for a plan that saves up", function()
		local state = town()
		local market, house = CityConfig.Market.Cost.Wood, CityConfig.House.Cost.Wood
		KingdomSim.Plan(state, "Market", SHOULDER, { at(8, STREET + 2) }, 0, false)
		KingdomSim.Plan(state, "House", SHOULDER, { north(6) }, 0, false)
		purse(state, { Wood = market + 2 }, 0)
		run(state, 3)
		expect(#state.Buildings).toBe(0)
		expect(KingdomSim.Build(state, "House", SHOULDER, north(7), 0)).toBe(true)
		expect(state.Goods.Wood).toBe(market + 2 - house)
		local painted = KingdomSim.Paint(state, SHOULDER, { at(2, 3), at(3, 3) }, "Road")
		expect(painted).toBe(2)
		expect((KingdomSim.Plan(state, "House", SHOULDER, { north(8) }, 0, true))).toBe(1)
		expect(#state.Buildings).toBe(2)
		expect(#state.Plans).toBe(2)
	end)

	test("a plan that lost its room goes away and says so", function()
		local state = town()
		local before = state.NextId
		KingdomSim.Plan(state, "House", SHOULDER, { north(1), north(2), north(3) }, 0, false)
		KingdomSim.Plan(state, "Keep", SHOULDER, { at(10, STREET + 8) }, 0, false)
		KingdomSim.SetPlansWait(state, true)
		expect(#state.Plans).toBe(4)
		expect(state.Plans[4].Kind).toBe("Keep")
		local goods = goodsOf(state)
		-- Built over by hand: plans are not in the way of the player
		expect(KingdomSim.CanBuild(state, "House", SHOULDER, north(1) - 1, 0)).toBe(true)
		expect(KingdomSim.Build(state, "House", SHOULDER, north(1) - 1, 0)).toBe(true)
		local events = named(run(state, DT), "PlanLost")
		expect(#events).toBe(1)
		expect(events[1]).toEqual({
			Kind = "PlanLost",
			Id = "House",
			Grid = SHOULDER,
			Cells = { north(1) },
			Amount = before,
		})
		expect(#state.Plans).toBe(3)
		-- Painted over
		expect(KingdomSim.Paint(state, SHOULDER, { north(2) }, "Road")).toBe(1)
		events = named(run(state, DT), "PlanLost")
		expect(#events).toBe(1)
		expect(events[1].Cells).toEqual({ north(2) })
		-- The only Keep there may be was built elsewhere
		expect(KingdomSim.Build(state, "Keep", SHOULDER, at(20, STREET + 8), 0)).toBe(true)
		events = named(run(state, DT), "PlanLost")
		expect(#events).toBe(1)
		expect(events[1].Id).toBe("Keep")
		expect(#state.Plans).toBe(1)
		expect(state.Plans[1].Plot).toBe(north(3))
		-- Losing a plan pays nothing and costs nothing
		local now = goodsOf(state)
		expect(now.Wood).toBe(
			goods.Wood - CityConfig.House.Cost.Wood - KingdomSim.PaintCost("Road", SHOULDER, north(2)).Wood
		)
		-- The people pay a few coins meanwhile
		check(math.abs(now.Coins - (goods.Coins - CityConfig.Keep.Coins)) < 1, `{now.Coins} coins`)
		expect(#named(run(state, 5), "PlanLost")).toBe(0)
	end)

	test("a row is built where it can be paid now and planned where not", function()
		local state = town()
		local house = CityConfig.House.Cost.Wood
		purse(state, { Wood = 2 * house + 3 }, 0)
		local row = { north(1), north(2), north(3), north(4), north(5) }
		local built, planned, reason = KingdomSim.Plan(state, "House", SHOULDER, row, 0, true)
		expect(built).toBe(2)
		expect(planned).toBe(3)
		expect(reason).toBeNil()
		expect(state.Goods.Wood).toBe(3)
		expect(state.Buildings[1].Plot).toBe(north(1))
		expect(state.Buildings[2].Plot).toBe(north(2))
		expect(state.Plans[1].Plot).toBe(north(3))
		expect(state.Plans[3].Plot).toBe(north(5))
		-- Some of a row have no room: the others are laid out, and the player hears why not all
		rich(state)
		built, planned, reason =
			KingdomSim.Plan(state, "House", SHOULDER, { south(1), north(2), north(3), south(2), south(2), 0 }, 2, false)
		expect(built).toBe(0)
		expect(planned).toBe(2)
		check(type(reason) == "string" and #reason > 5, "no reason")
		expect(#state.Plans).toBe(5)
		expect(state.Plans[4].Turn).toBe(2)
		-- Too long a row is nothing at all
		local long = {}
		for index = 1, PLANNING.MostRow + 1 do
			long[index] = at(index * 2, 30)
		end
		local nextId = state.NextId
		built, planned, reason = KingdomSim.Plan(state, "Tree", SHOULDER, long, 0, true)
		expect(built + planned).toBe(0)
		check(type(reason) == "string", "no reason")
		expect(state.NextId).toBe(nextId)
		table.remove(long)
		built, planned, reason = KingdomSim.Plan(state, "Tree", SHOULDER, long, 0, true)
		expect(built).toBe(PLANNING.MostRow)
		expect(planned).toBe(0)
		expect(reason).toBeNil()
	end)

	test("CanPlan asks for room and an open kind, not for goods", function()
		local state = town()
		purse(state, {}, 0)
		expect(KingdomSim.CanPlan(state, "Market", SHOULDER, at(8, STREET + 2), 0)).toBe(true)
		expect(KingdomSim.CanBuild(state, "Market", SHOULDER, at(8, STREET + 2), 0)).toBe(false)
		KingdomSim.Plan(state, "House", SHOULDER, { north(5) }, 0, false)
		stand(state, "House", north(7), 0)
		for _, try in
			{
				{ "Palace", SHOULDER, north(1), 0, "build" },
				{ "House", "Elbow", north(1), 0, "build" },
				{ "House", SHOULDER, 0, 0, "build" },
				{ "House", SHOULDER, north(1) + 0.5, 0, "build" },
				{ "House", SHOULDER, north(1), 4, "build" },
				{ "House", SHOULDER, north(1), 1.5, "build" },
				{ "House", SHOULDER, at(1, 1), 0, "ground" },
				{ "House", SHOULDER, at(10, STREET), 0, "road" },
				{ "House", SHOULDER, north(7), 0, "stands" },
				{ "House", SHOULDER, north(5), 0, "planned" },
				{ "House", SHOULDER, north(5) + 2, 0, "planned" },
				{ "Quarry", SHOULDER, north(1), 0, "rock" },
				{ "SunTemple", SHOULDER, at(10, STREET + 8), 0, "in the sun" },
			}
		do
			local allowed, reason = KingdomSim.CanPlan(state, try[1], try[2], try[3], try[4])
			expect(allowed, table.concat(try, " ")).toBe(false)
			check(
				type(reason) == "string" and string.find(reason, try[5], 1, true),
				`{table.concat(try, " ")}: {reason}`
			)
		end
		-- A kind that needs more people than ever lived here
		local small = KingdomSim.new(-6, "Small")
		local allowed, reason = KingdomSim.CanPlan(small, "Market", SHOULDER, at(8, STREET + 2), 0)
		expect(allowed).toBe(false)
		check(string.find(reason, "people"), reason)
		expect(KingdomSim.Plan(small, "Market", SHOULDER, { at(8, STREET + 2) }, 0, false)).toBe(0)
		-- A district that is still closed
		check(not small.Open.RightShoulder, "the right shoulder is open from the start")
		allowed, reason = KingdomSim.CanPlan(small, "House", "RightShoulder", north(1), 0)
		expect(allowed).toBe(false)
		check(string.find(reason, "opens"), reason)
		expect(small.Plans).toBeNil()
	end)

	test("what there is only one of is planned only once", function()
		local state = town()
		local built, planned, reason =
			KingdomSim.Plan(state, "Keep", SHOULDER, { at(8, STREET + 8), at(20, STREET + 8) }, 0, false)
		expect(built + planned).toBe(1)
		check(string.find(reason, "plenty"), reason)
		local allowed, why = KingdomSim.CanPlan(state, "Keep", SHOULDER, at(20, STREET + 8), 0)
		expect(allowed).toBe(false)
		check(string.find(why, "plenty"), why)
		built, planned = KingdomSim.Plan(state, "Keep", SHOULDER, { at(20, STREET + 8) }, 0, true)
		expect(built + planned).toBe(0)
		-- And not beside one that stands
		KingdomSim.Unplan(state)
		expect(KingdomSim.Build(state, "Keep", SHOULDER, at(8, STREET + 8), 0)).toBe(true)
		expect(KingdomSim.CanPlan(state, "Keep", SHOULDER, at(20, STREET + 8), 0)).toBe(false)
		run(state, 3)
		local keeps = 0
		for _, building in state.Buildings do
			keeps += if building.Kind == "Keep" then 1 else 0
		end
		expect(keeps).toBe(1)
	end)

	test("at most sixty plans, and Unplan takes some or all of them away", function()
		local state = town()
		KingdomSim.SetPlansWait(state, true)
		local goods = goodsOf(state)
		local plots = {}
		for row = 24, 32, 2 do
			for column = 2, 24, 2 do
				table.insert(plots, at(column, row))
			end
		end
		expect(#plots).toBe(PLANNING.MostPlans)
		for first = 1, #plots, PLANNING.MostRow do
			local built, planned, reason = KingdomSim.Plan(
				state,
				"Tree",
				SHOULDER,
				table.move(plots, first, first + PLANNING.MostRow - 1, 1, {}),
				0,
				false
			)
			expect(built).toBe(0)
			expect(planned).toBe(PLANNING.MostRow)
			expect(reason).toBeNil()
		end
		expect(#state.Plans).toBe(PLANNING.MostPlans)
		local allowed, why = KingdomSim.CanPlan(state, "Tree", SHOULDER, at(28, 30), 0)
		expect(allowed).toBe(false)
		check(string.find(why, tostring(PLANNING.MostPlans)), why)
		local built, planned, reason = KingdomSim.Plan(state, "Tree", SHOULDER, { at(28, 30), at(28, 32) }, 0, false)
		expect(built + planned).toBe(0)
		check(string.find(reason, tostring(PLANNING.MostPlans)), reason)
		expect(#state.Plans).toBe(PLANNING.MostPlans)
		-- What can be paid now needs no plan
		built, planned = KingdomSim.Plan(state, "Tree", SHOULDER, { at(28, 30) }, 0, true)
		expect(built).toBe(1)
		expect(planned).toBe(0)
		-- Some of them, by Id; ids that are no plan's count for nothing
		local second, last = state.Plans[2].Id, state.Plans[60].Id
		expect(KingdomSim.Unplan(state, { second, last, last, 999999, -1 })).toBe(2)
		expect(#state.Plans).toBe(PLANNING.MostPlans - 2)
		expect(state.Plans[2].Plot).toBe(plots[3])
		expect(KingdomSim.Unplan(state, {})).toBe(0)
		expect(KingdomSim.Unplan(state)).toBe(PLANNING.MostPlans - 2)
		expect(state.Plans).toBeNil()
		expect(KingdomSim.Unplan(state)).toBe(0)
		expect(KingdomSim.Unplan(state, { second })).toBe(0)
		expect(goodsOf(state).Wood).toBe(goods.Wood - CityConfig.Tree.Cost.Wood)
		expect(state.PlansWait).toBe(true)
	end)

	-- Saving and sending ------------------------------------------------------------------------------------------------

	test("plans come back from a save as they were, and are built on", function()
		local state = town()
		stand(state, "House", north(1), 0)
		KingdomSim.Plan(state, "House", SHOULDER, { north(2), north(3) }, 0, false)
		KingdomSim.Plan(state, "Market", SHOULDER, { at(14, STREET - 2) }, 2, false)
		KingdomSim.SetPlansWait(state, true)
		local data = KingdomSim.Export(state)
		assertStorable(data)
		local back = KingdomSim.Import(data, state.TownId, state.Name)
		expect(back.Plans).toEqual(state.Plans)
		expect(back.PlansWait).toBe(true)
		expect(back.NextId).toBe(state.NextId)
		same(data, KingdomSim.Export(back), "save")
		run(back, 5)
		expect(#back.Buildings).toBe(1)
		KingdomSim.SetPlansWait(back, false)
		run(back, 5)
		expect(#back.Buildings).toBe(4)
		expect(back.Plans).toBeNil()
		-- A town without plans has none after its save either
		local plain = KingdomSim.Import(KingdomSim.Export(back), 1, "A")
		expect(plain.Plans).toBeNil()
		expect(plain.PlansWait).toBeNil()
		assertStorable(KingdomSim.Export(plain))
	end)

	test("broken plans in a save are dropped, the others stay", function()
		local state = town()
		local house = stand(state, "House", north(1), 0)
		KingdomSim.Plan(state, "House", SHOULDER, { north(2), north(3) }, 0, false)
		local data = KingdomSim.Export(state)
		local good = data.State.Plans
		expect(#good).toBe(2)
		local function with(plans, wait)
			local changed = copy(data)
			changed.State.Plans = plans
			changed.State.PlansWait = wait
			local back = KingdomSim.Import(changed, state.TownId, state.Name)
			check(back, "the town is gone")
			assertStorable(KingdomSim.Export(back))
			return back
		end
		local function plan(changes)
			local entry = { Id = 900, Kind = "House", Grid = SHOULDER, Plot = north(5), Turn = 0 }
			for key, value in changes do
				entry[key] = value
			end
			return entry
		end
		for _, nonsense in { "x", 5, true, { A = 1 }, { Plans = good } } do
			local back = with(nonsense, "yes")
			expect(back.Plans).toBeNil()
			expect(back.PlansWait).toBeNil()
			expect(#back.Buildings).toBe(1)
		end
		local back = with({
			"x",
			7,
			{},
			plan({ Kind = "Castle" }),
			plan({ Kind = 5 }),
			plan({ Grid = "Elbow" }),
			plan({ Grid = {} }),
			plan({ Plot = 0 }),
			plan({ Plot = 1e9 }),
			plan({ Plot = north(5) + 0.5 }),
			plan({ Plot = 0 / 0 }),
			plan({ Plot = "12" }),
			plan({ Turn = 9 }),
			plan({ Turn = 0.5 }),
			plan({ Turn = -1 }),
			plan({ Plot = north(1) }), -- a house stands there
			plan({ Plot = at(10, STREET) }), -- on the road
			plan({ Kind = "SunTemple", Plot = at(10, STREET + 8) }), -- nobody here knows how
			good[1],
			plan({ Plot = good[1].Plot + 1 }), -- overlaps the plan before
			good[1], -- twice the same
			plan({ Id = house.Id, Plot = north(4) }), -- the Id of a building
			plan({ Id = good[1].Id, Plot = north(5) }), -- the Id of another plan
			plan({ Id = "one", Plot = north(6) }),
			plan({ Id = 1e12, Plot = north(7) }),
			plan({ Id = nil, Plot = north(8), Turn = 3 }),
		}, true)
		expect(back.PlansWait).toBe(true)
		expect(#back.Buildings).toBe(1)
		local plots, seen = {}, { [house.Id] = true }
		for index, entry in back.Plans do
			plots[index] = entry.Plot
			check(not seen[entry.Id], `the Id {entry.Id} is there twice`)
			seen[entry.Id] = true
			check(entry.Id < back.NextId, "NextId is behind")
			expect(entry.Kind).toBe("House")
		end
		expect(plots).toEqual({ good[1].Plot, north(4), north(5), north(6), north(7), north(8) })
		expect(back.Plans[1].Id).toBe(good[1].Id)
		expect(back.Plans[6].Turn).toBe(3)
		-- What was read can be planned on, and built
		expect(KingdomSim.CanPlan(back, "House", SHOULDER, north(4), 0)).toBe(false)
		KingdomSim.SetPlansWait(back, false)
		run(back, 8)
		expect(#back.Buildings).toBe(7)
		-- More than there may be
		local many = {}
		for index = 1, 500 do
			many[index] =
				plan({ Id = 2000 + index, Kind = "Tree", Plot = at(1 + (index - 1) % 30, 22 + (index - 1) // 30) })
		end
		expect(#with(many, false).Plans).toBe(PLANNING.MostPlans)
		-- A district that is closed has no plans
		local small = KingdomSim.new(-6, "Small")
		local closed = KingdomSim.Export(small)
		closed.State.Plans = { plan({ Grid = "RightShoulder" }), plan({ Plot = north(2) }) }
		local opened = KingdomSim.Import(closed, -6, "Small")
		expect(#opened.Plans).toBe(1)
		expect(opened.Plans[1].Grid).toBe(SHOULDER)
		-- A town on the small grid of before starts again without its plans
		local old = copy(data)
		old.Version = 2
		expect(KingdomSim.Import(old, 1, "A").Plans).toBeNil()
	end)

	test("a save that was damaged anywhere never crashes and never leaves a plan without room", function()
		local state = town(4)
		stand(state, "House", north(1), 0)
		KingdomSim.Plan(state, "House", SHOULDER, { north(2), north(3), north(4) }, 0, false)
		KingdomSim.Plan(state, "Market", SHOULDER, { at(14, STREET - 2) }, 2, false)
		local data = KingdomSim.Export(state)
		local bad = { -5, 0 / 0, math.huge, "x", {}, true, { { 1 } } }
		local function spoil(value, pick)
			if type(value) ~= "table" then
				return value
			end
			local result = {}
			for key, child in value do
				pick.At += 1
				result[key] = if pick.At % 7 == pick.Of then bad[pick.At % #bad + 1] else spoil(child, pick)
			end
			return result
		end
		for of = 0, 6 do
			for from = 0, 3 do
				local changed = copy(data)
				changed.State.Plans = spoil(data.State.Plans, { At = from, Of = of })
				changed.State.Buildings = spoil(data.State.Buildings, { At = from + 2, Of = of })
				local back = KingdomSim.Import(changed, 4, "A")
				check(back, "the town is gone")
				local seen = {}
				for _, building in back.Buildings do
					seen[building.Id] = true
				end
				for index, entry in back.Plans or {} do
					check(not seen[entry.Id], "an Id twice")
					seen[entry.Id] = true
					table.remove(back.Plans, index)
					check(
						KingdomSim.CanPlan(back, entry.Kind, entry.Grid, entry.Plot, entry.Turn),
						"a plan without room"
					)
					table.insert(back.Plans, index, entry)
				end
				run(back, 8)
				assertStorable(KingdomSim.Export(back))
			end
		end
	end)

	test("the people go on building plans while the golem sleeps", function()
		local state = town()
		local house = CityConfig.House.Cost.Wood
		KingdomSim.Plan(state, "House", SHOULDER, { north(1) }, 0, false)
		KingdomSim.Plan(state, "Tavern", SHOULDER, { south(1) }, 2, false)
		KingdomSim.Plan(state, "House", SHOULDER, { north(2), north(3) }, 0, false)
		-- A short nap: the first step after it builds
		KingdomSim.Away(state, SaveConfig.AwayFromSeconds / 2)
		expect(#state.Buildings).toBe(0)
		run(state, DT)
		expect(#state.Buildings).toBe(1)
		-- A long sleep: what the stores pay for is nearly done, in order; what they don't pay for waits
		state.Goods.Planks = 0
		local wood = state.Goods.Wood
		local full = SaveConfig.AwayFullSeconds
		KingdomSim.Away(state, full)
		expect(kindsOf(state)).toEqual({ "House", "House", "House" })
		expect(state.Buildings[2].Plot).toBe(north(2))
		expect(state.Buildings[3].Plot).toBe(north(3))
		expect(state.Buildings[2].Progress).toBe(0.99)
		expect(state.Buildings[3].Progress).toBe(0.99)
		expect(state.Goods.Wood).toBe(wood - 2 * house)
		expect(#state.Plans).toBe(1)
		expect(state.Plans[1].Kind).toBe("Tavern")
		-- Not while the plans are told to wait
		rich(state)
		KingdomSim.SetPlansWait(state, true)
		KingdomSim.Away(state, full)
		expect(#state.Buildings).toBe(3)
		expect(#state.Plans).toBe(1)
		KingdomSim.SetPlansWait(state, false)
		KingdomSim.Away(state, full)
		expect(#state.Buildings).toBe(4)
		expect(state.Plans).toBeNil()
		expect(#named(run(state, DT), "Built")).toBe(4)
	end)

	test("plans go to their own player only, and are cleared when the last one is gone", function()
		local state = town()
		local mine = KingdomPatch.Base(state, "Mine", 0)
		local theirs = KingdomPatch.Base(state, "Theirs", 0)
		local client, other = copy(state), copy(KingdomPatch.Outside(state))
		local now = 0
		local function send(hurry)
			now += 30
			local patch = KingdomPatch.Diff(mine, state, now, hurry)
			if patch then
				KingdomPatch.Apply(client, copy(patch))
			end
			local outside = KingdomPatch.Diff(theirs, state, now)
			if outside then
				check(outside.Plans == nil and outside.PlansWait == nil, "the others were sent plans")
				for _, key in outside.Cleared or {} do
					check(key ~= "Plans" and key ~= "PlansWait", "the others were told that plans are gone")
				end
				KingdomPatch.Apply(other, copy(outside))
			end
			check(other.Plans == nil and other.PlansWait == nil, "the others know of plans")
			return patch or {}
		end
		expect(KingdomPatch.Outside(state)).toBe(state) -- nothing to hide, nothing to copy
		KingdomSim.Plan(state, "House", SHOULDER, { north(1), north(2) }, 0, false)
		KingdomSim.SetPlansWait(state, true)
		local patch = send(true)
		expect(patch.Plans).toEqual(state.Plans)
		expect(patch.PlansWait).toBe(true)
		expect(client.Plans).toEqual(state.Plans)
		expect(send(true).Plans).toBeNil() -- nothing new
		-- The whole state for the others has no plans in it, and the town itself keeps them
		local outside = KingdomPatch.Outside(state)
		check(outside ~= state, "the state itself is sent to everybody")
		expect(outside.Plans).toBeNil()
		expect(outside.PlansWait).toBeNil()
		expect(outside.Buildings).toBe(state.Buildings)
		expect(#state.Plans).toBe(2)
		local base = KingdomPatch.Base(state, "Theirs", now)
		expect(base.Values.Plans).toBeNil()
		expect(base.Values.PlansWait).toBeNil()
		-- One is built: the list gets shorter, without waiting for a turn
		KingdomSim.SetPlansWait(state, false)
		run(state, DT)
		now -= 30 -- the very next moment
		patch = send(false)
		expect(#patch.Plans).toBe(1)
		expect(patch.Cleared).toEqual({ "PlansWait" })
		expect(client.Plans).toEqual(state.Plans)
		expect(client.PlansWait).toBeNil()
		expect(#client.Buildings).toBe(1)
		expect(#other.Buildings).toBe(1)
		-- The last one is taken away
		expect(KingdomSim.Unplan(state)).toBe(1)
		patch = send(true)
		expect(patch.Plans).toBeNil()
		expect(patch.Cleared).toEqual({ "Plans" })
		expect(client.Plans).toBeNil()
		expect(send(true).Cleared).toBeNil()
		-- And new ones come through again
		KingdomSim.Plan(state, "House", SHOULDER, { north(3) }, 0, false)
		send(true)
		expect(client.Plans).toEqual(state.Plans)
	end)

	-- Moving -------------------------------------------------------------------------------------------------------------

	test("a move is free and changes nothing but the place", function()
		local state = town()
		local house = stand(state, "House", north(1), 0)
		house.Level, house.Health, house.Rise, house.Work = 2, 0.8, 0.4, 0.7
		expect(KingdomSim.Build(state, "Market", SHOULDER, at(14, STREET + 2), 0)).toBe(true)
		local site = state.Buildings[2]
		site.Progress = 0.5
		local goods, nextId = goodsOf(state), state.NextId
		local houseWas, siteWas = copy(house), copy(site)
		expect(KingdomSim.CanMove(state, house.Id, SHOULDER, south(3), 2)).toBe(true)
		expect(KingdomSim.Move(state, house.Id, SHOULDER, south(3), 2)).toBe(true)
		expect(KingdomSim.Move(state, site.Id, SHOULDER, at(20, STREET - 2), 2)).toBe(true)
		houseWas.Plot, houseWas.Turn = south(3), 2
		siteWas.Plot, siteWas.Turn = at(20, STREET - 2), 2
		expect(house).toEqual(houseWas)
		expect(site).toEqual(siteWas)
		expect(state.Buildings[1]).toBe(house)
		expect(state.Buildings[2]).toBe(site)
		expect(goodsOf(state)).toEqual(goods)
		expect(state.NextId).toBe(nextId)
		local moved = named(run(state, DT), "Moved")
		expect(moved).toEqual({
			{ Kind = "Moved", BuildingId = house.Id, Grid = SHOULDER },
			{ Kind = "Moved", BuildingId = site.Id, Grid = SHOULDER },
		})
		-- The site goes on from where it was
		check(site.Progress > 0.5 and site.Progress < 0.6, `progress {site.Progress}`)
		expect(house.Level).toBe(2)
		expect(house.Health).toBe(0.8)
	end)

	test("a building is not in its own way, but everything else is", function()
		local state = town()
		local house = stand(state, "House", north(2), 0)
		local other = stand(state, "House", north(4), 0)
		-- One cell to the side, onto its own ground
		expect(KingdomSim.CanBuild(state, "House", SHOULDER, north(2) + 1, 0)).toBe(false)
		expect(KingdomSim.Move(state, house.Id, SHOULDER, north(2) + 1, 0)).toBe(true)
		expect(house.Plot).toBe(north(2) + 1)
		-- Turned on the spot
		expect(KingdomSim.Move(state, house.Id, SHOULDER, north(2) + 1, 3)).toBe(true)
		expect(house.Turn).toBe(3)
		local goods = goodsOf(state)
		local was = copy(state.Buildings)
		for _, try in
			{
				{ 999, SHOULDER, north(6), 0, "Nothing" },
				{ house.Id, SHOULDER, north(2) + 1, 3, "already" },
				{ house.Id, SHOULDER, north(4), 0, "stands" },
				{ house.Id, SHOULDER, north(4) - 2, 0, "stands" },
				{ house.Id, SHOULDER, at(10, STREET), 0, "road" },
				{ house.Id, SHOULDER, at(1, 1), 0, "ground" },
				{ house.Id, SHOULDER, 0, 0, "can't" },
				{ house.Id, SHOULDER, north(6) + 0.5, 0, "can't" },
				{ house.Id, SHOULDER, north(6), 4, "can't" },
				{ house.Id, SHOULDER, north(6), -1, "can't" },
				{ house.Id, "Elbow", north(6), 0, "can't" },
				{ house.Id, "Chest", Grid.Cell("Chest", 3, 3), 0, "Dig" }, -- rock: no digging by moving
				{ other.Id, SHOULDER, north(2) + 2, 0, "stands" },
			}
		do
			local can, why = KingdomSim.CanMove(state, try[1], try[2], try[3], try[4])
			local allowed, reason = KingdomSim.Move(state, try[1], try[2], try[3], try[4])
			expect(can, table.concat(try, " ")).toBe(false)
			expect(allowed, table.concat(try, " ")).toBe(false)
			expect(reason).toBe(why)
			check(
				type(reason) == "string" and string.find(reason, try[5], 1, true),
				`{table.concat(try, " ")}: {reason}`
			)
		end
		expect(state.Buildings).toEqual(was)
		expect(goodsOf(state)).toEqual(goods)
		expect(#named(run(state, DT), "Moved")).toBe(2)
		-- A district that is still closed
		local small = KingdomSim.new(-6, "Small")
		local hut = stand(small, "House", north(1), 0)
		check(not small.Open.RightShoulder, "the right shoulder is open from the start")
		local allowed, reason = KingdomSim.Move(small, hut.Id, "RightShoulder", north(6), 0)
		expect(allowed).toBe(false)
		check(string.find(reason, "opens"), reason)
		expect(hut.Grid).toBe(SHOULDER)
	end)

	test("nothing may be moved to where it could not be built", function()
		local state = town()
		-- What needs the sky stays out of caves, what needs rock off the decks
		local keep = stand(state, "Keep", at(25, STREET + 10), 0)
		local heart = GridConfig.Heart
		local inside = Grid.Cell("Chest", heart.Left + 1, heart.Top + 3)
		local allowed, reason = KingdomSim.Move(state, keep.Id, "Chest", inside, 0)
		expect(allowed).toBe(false)
		check(string.find(reason, "sky"), reason)
		local plot, _, cells = Grid.FindRoom(state, "Chest", "Quarry")
		KingdomSim.DigNow(state, "Chest", cells)
		local quarry = stand(state, "Quarry", plot, 0, "Chest")
		allowed, reason = KingdomSim.Move(state, quarry.Id, SHOULDER, north(3), 0)
		expect(allowed).toBe(false)
		check(string.find(reason, "rock"), reason)
		-- A gate needs its road and a tower may stand on the wall, as when they are built
		local gate = at(12, 28)
		for column = 9, 15 do
			state.Land[SHOULDER].Cells = Grid.Set(state.Land[SHOULDER].Cells, at(column, 28), "#")
		end
		state.Land[SHOULDER].Cells = Grid.Set(state.Land[SHOULDER].Cells, gate, "r")
		expect(KingdomSim.Build(state, "Gatehouse", SHOULDER, gate, 0)).toBe(true)
		local gatehouse = state.Buildings[#state.Buildings]
		allowed, reason = KingdomSim.Move(state, gatehouse.Id, SHOULDER, at(20, 28), 0)
		expect(allowed).toBe(false)
		check(string.find(reason, "gate"), reason)
		local house = stand(state, "House", north(1), 0)
		allowed, reason = KingdomSim.Move(state, house.Id, SHOULDER, at(14, 28), 0)
		expect(allowed).toBe(false)
		check(string.find(reason, "wall"), reason)
		expect(KingdomSim.Build(state, "Watchtower", SHOULDER, at(20, 30), 0)).toBe(true)
		local tower = state.Buildings[#state.Buildings]
		expect(KingdomSim.CanMove(state, tower.Id, SHOULDER, at(15, 28), 0)).toBe(
			(KingdomSim.CanBuild(state, "Watchtower", SHOULDER, at(15, 28), 0))
		)
		expect(KingdomSim.Move(state, tower.Id, SHOULDER, at(15, 28), 0)).toBe(true)
		-- A dock needs water beside it wherever it goes
		for column = 20, 24 do
			state.Land[SHOULDER].Cells = Grid.Set(state.Land[SHOULDER].Cells, at(column, 6), "w")
		end
		local dock
		for column = 20, 24 do
			for turn = 0, 3 do
				if not dock and KingdomSim.CanBuild(state, "FishingDock", SHOULDER, at(column, 8), turn) then
					KingdomSim.Build(state, "FishingDock", SHOULDER, at(column, 8), turn)
					dock = state.Buildings[#state.Buildings]
				end
			end
		end
		check(dock, "no room for a dock")
		allowed, reason = KingdomSim.Move(state, dock.Id, SHOULDER, north(6), 0)
		expect(allowed).toBe(false)
		check(string.find(reason, "water"), reason)
		-- Everywhere: Move says what Build would say, as long as nothing of its own is in the way
		for _, building in { keep, house, tower, dock } do
			for to = 1, Grid.Count(SHOULDER), 7 do
				local can = KingdomSim.CanMove(state, building.Id, SHOULDER, to, 1)
				local index = table.find(state.Buildings, building)
				table.remove(state.Buildings, index)
				local fits = Grid.Fits(state, SHOULDER, building.Kind, to, 1)
				table.insert(state.Buildings, index, building)
				local stays = building.Plot == to and building.Turn == 1
				expect(can, `{building.Kind} to {to}`).toBe(fits and not stays)
			end
		end
	end)

	test("a building moves to another district and back, and into a cave without a turn", function()
		local state = town()
		local house = stand(state, "House", north(2), 0)
		house.Rise = 0.3
		local plot, _, cells = Grid.FindRoom(state, "Chest", "House")
		-- Only where it fits without digging first
		if #cells > 0 then
			expect(KingdomSim.CanMove(state, house.Id, "Chest", plot, 0)).toBe(false)
		end
		KingdomSim.DigNow(state, "Chest", cells)
		expect(KingdomSim.CanMove(state, house.Id, "Chest", plot, 3)).toBe(true)
		expect(KingdomSim.Move(state, house.Id, "Chest", plot, 3)).toBe(true)
		expect(house.Grid).toBe("Chest")
		expect(house.Plot).toBe(plot)
		expect(house.Turn).toBe(0)
		expect(house.Rise).toBe(0.3)
		expect(named(run(state, DT), "Moved")[1].Grid).toBe("Chest")
		check(Grid.Reach(state)[house.Id], "it is cut off in the cave")
		-- The same place with another turn is no move in a cave
		expect(KingdomSim.CanMove(state, house.Id, "Chest", plot, 1)).toBe(false)
		expect(KingdomSim.Move(state, house.Id, SHOULDER, north(2), 1)).toBe(true)
		expect(house.Grid).toBe(SHOULDER)
		expect(house.Turn).toBe(1)
		expect(#state.Buildings).toBe(1)
	end)

	test("a plan under a building that was moved there is lost", function()
		local state = town()
		local house = stand(state, "House", north(1), 0)
		KingdomSim.SetPlansWait(state, true)
		KingdomSim.Plan(state, "House", SHOULDER, { north(3), north(5) }, 0, false)
		expect(KingdomSim.Move(state, house.Id, SHOULDER, north(3) + 1, 0)).toBe(true)
		local events = run(state, DT)
		expect(#named(events, "PlanLost")).toBe(1)
		expect(#state.Plans).toBe(1)
		expect(state.Plans[1].Plot).toBe(north(5))
		-- And where it stood there is room for a plan again
		expect(KingdomSim.CanPlan(state, "House", SHOULDER, north(1), 0)).toBe(true)
	end)

	-- Whom every service reaches, by Id: as the town has it now
	local function reaches(state)
		local found = {}
		for id, near in Layout.Of(state).Near do
			found[id] = {}
			for service, list in near do
				local there = {}
				for _, building in list do
					there[building.Id] = true
				end
				found[id][service] = ids(there)
			end
		end
		return found
	end

	test("roads and services are looked up again where a moved building stands now", function()
		local state = town()
		local market = stand(state, "Market", at(8, STREET + 2), 0)
		local house = stand(state, "House", north(5), 0)
		local far = stand(state, "House", north(7), 0)
		run(state, 2)
		expect(keys(Layout.Of(state).Near[house.Id])).toEqual({ "Market" })
		check(not table.find(KingdomSim.Missing(state, house.Id), "Market"), "the market is out of reach")
		-- Away from every road: no market, no road
		expect(KingdomSim.Move(state, house.Id, SHOULDER, at(10, 30), 0)).toBe(true)
		run(state, DT)
		expect(Grid.Reach(state)[house.Id]).toBeNil()
		expect(keys(Layout.Of(state).Near[house.Id])).toEqual({})
		check(table.find(KingdomSim.Missing(state, house.Id), "Market"), "the market is still in reach")
		check(table.find(KingdomSim.Missing(state, house.Id), "Road"), "it still has a road")
		expect(keys(Layout.Of(state).Near[far.Id])).toEqual({ "Market" })
		-- Back to the street, on its other side
		expect(KingdomSim.Move(state, house.Id, SHOULDER, south(5), 2)).toBe(true)
		run(state, DT)
		check(Grid.Reach(state)[house.Id], "no road")
		expect(keys(Layout.Of(state).Near[house.Id])).toEqual({ "Market" })
		-- The market itself goes where no road is: both houses lose it at once
		expect(KingdomSim.Move(state, market.Id, SHOULDER, at(10, 30), 0)).toBe(true)
		run(state, DT)
		expect(keys(Layout.Of(state).Near[house.Id])).toEqual({})
		expect(keys(Layout.Of(state).Near[far.Id])).toEqual({})
		check(market.Lacks == "Road", `the market lacks {market.Lacks}`)
		expect(KingdomSim.Move(state, market.Id, SHOULDER, at(11, STREET - 2), 2)).toBe(true)
		run(state, DT)
		expect(keys(Layout.Of(state).Near[house.Id])).toEqual({ "Market" })
		expect(keys(Layout.Of(state).Near[far.Id])).toEqual({ "Market" })
	end)

	-- Places in a made town where one of this kind could be built, spread over all of it
	local function places(state, kind, most)
		local found = {}
		for _, id in Grid.Ids do
			if state.Open[id] then
				local here = 0
				for plot = 1, Grid.Count(id), 3 do
					local turn = plot % 4
					if here < most and KingdomSim.CanPlan(state, kind, id, plot, turn) then
						table.insert(found, { Grid = id, Plot = plot, Turn = turn })
						here += 1
					end
				end
			end
		end
		return found
	end

	test("in a grown town every move leaves the same reach as looking everything up anew", function()
		local state = rich(KingdomMaker.Rival(-7, "Grown", 130, dice(3)))
		run(state, 6)
		local roll = dice(11)
		local moves = 0
		for _, kind in { "House", "Market", "Tavern", "House", "School", "House", "Bathhouse", "House" } do
			local candidates = {}
			for _, building in state.Buildings do
				if building.Kind == kind then
					table.insert(candidates, building)
				end
			end
			if #candidates == 0 then
				continue
			end
			local building = candidates[1 + math.floor(roll() * #candidates)]
			local spots = places(state, kind, 6)
			check(#spots > 0, `nowhere to put a {kind}`)
			local spot = spots[1 + math.floor(roll() * #spots)]
			expect(KingdomSim.Move(state, building.Id, spot.Grid, spot.Plot, spot.Turn)).toBe(true)
			moves += 1
			run(state, DT)
			-- A copy knows nothing from before the move
			local anew = copy(state)
			expect(reaches(state), `after moving a {kind}`).toEqual(reaches(anew))
			expect(Grid.Reach(state)).toEqual(Grid.Reach(anew))
		end
		check(moves >= 6, "too few moves")
	end)

	-- What a place is worth ------------------------------------------------------------------------------------------

	test("Cover and Around on a street: who is reached, and who has no market yet", function()
		local state = town()
		local a = stand(state, "House", north(4), 0)
		local b = stand(state, "House", north(6), 0)
		local c = stand(state, "House", at(10, 30), 0) -- no road
		local spot = at(8, STREET + 2)
		local before = KingdomSim.Export(state)
		local reach = Grid.Reach(state)
		local cover = KingdomSim.Cover(state, "Market", SHOULDER, spot, 0)
		expect(cover).toEqual({ Homes = { a.Id, b.Id }, Fresh = 2 })
		expect(KingdomSim.Around(state, SHOULDER, north(8), 0)).toEqual({})
		same(before, KingdomSim.Export(state), "state")
		expect(Grid.Reach(state)).toBe(reach)
		-- A market that stands already: nobody is new to it, and a house there would have it
		local market = stand(state, "Market", at(22, STREET - 2), 2)
		before, reach = KingdomSim.Export(state), Grid.Reach(state)
		expect(KingdomSim.Cover(state, "Market", SHOULDER, spot, 0)).toEqual({ Homes = { a.Id, b.Id }, Fresh = 0 })
		expect(KingdomSim.Around(state, SHOULDER, north(8), 0)).toEqual({ Market = true })
		expect(KingdomSim.Around(state, SHOULDER, at(20, 30), 0)).toEqual({})
		-- Carrying that very market: it does not count as already serving
		expect(KingdomSim.Cover(state, "Market", SHOULDER, spot, 0, market.Id)).toEqual({
			Homes = { a.Id, b.Id },
			Fresh = 2,
		})
		-- Another kind of service is new to them
		expect(KingdomSim.Cover(state, "Tavern", SHOULDER, north(1), 0)).toEqual({ Homes = { a.Id, b.Id }, Fresh = 2 })
		-- With its door away from the street it reaches them as well
		expect(KingdomSim.Cover(state, "Market", SHOULDER, spot, 2)).toEqual({ Homes = { a.Id, b.Id }, Fresh = 0 })
		-- What stands apart from the street reaches nobody; neither does what serves nobody, or nonsense
		local empty = { Homes = {}, Fresh = 0 }
		expect(KingdomSim.Cover(state, "Market", SHOULDER, at(20, 30), 0)).toEqual(empty)
		expect(KingdomSim.Cover(state, "House", SHOULDER, spot, 0)).toEqual(empty)
		expect(KingdomSim.Cover(state, "Palace", SHOULDER, spot, 0)).toEqual(empty)
		expect(KingdomSim.Cover(state, "Market", "Elbow", spot, 0)).toEqual(empty)
		expect(KingdomSim.Cover(state, "Market", SHOULDER, 0, 0)).toEqual(empty)
		expect(KingdomSim.Cover(state, "Market", SHOULDER, spot, 7)).toEqual(empty)
		expect(KingdomSim.Around(state, "Elbow", spot, 0)).toEqual({})
		expect(KingdomSim.Around(state, SHOULDER, 1e9, 0)).toEqual({})
		expect(KingdomSim.Around(state, SHOULDER, spot, 0.5)).toEqual({})
		-- Asking changes nothing
		same(before, KingdomSim.Export(state), "state")
		expect(Grid.Reach(state)).toBe(reach)
		check(c.Id > 0)
	end)

	test("Cover says whom the real building reaches once it is built", function()
		local state = rich(KingdomMaker.Rival(-8, "Grown", 150, dice(5)))
		local tried, reached, fresh, old = 0, 0, 0, 0
		for _, kind in { "Market", "Tavern", "School", "EchoHall" } do
			for _, spot in places(state, kind, 4) do
				local cover = KingdomSim.Cover(state, kind, spot.Grid, spot.Plot, spot.Turn)
				local real = copy(state)
				expect(KingdomSim.Build(real, kind, spot.Grid, spot.Plot, spot.Turn)).toBe(true)
				local built = real.Buildings[#real.Buildings]
				local layout = Layout.Of(real)
				local homes, new = {}, 0
				for id in layout.Around[built.Id] or {} do
					local home = find(real, id)
					if home.Kind == "House" then
						homes[id] = true
						local alone = true
						for _, service in layout.Near[id][CityConfig[kind].Serves] do
							alone = alone and service == built
						end
						new += if alone then 1 else 0
					end
				end
				local where = `{kind} at {spot.Grid} {spot.Plot}`
				expect(cover.Homes, where).toEqual(ids(homes))
				expect(cover.Fresh, where).toBe(new)
				tried += 1
				reached += #cover.Homes
				fresh += cover.Fresh
				old += #cover.Homes - cover.Fresh
			end
		end
		check(tried >= 20, `only {tried} places`)
		check(reached > 100, `only {reached} homes were reached`)
		check(fresh > 0 and old > 0, `{fresh} new and {old} old: one of both is never seen`)
	end)

	test("Cover for a building in the hand says whom it reaches once it is moved", function()
		local state = rich(KingdomMaker.Rival(-8, "Grown", 150, dice(6)))
		local tried = 0
		for _, building in copy(state.Buildings) do
			local config = CityConfig[building.Kind]
			if config.Serves and config.Range and tried < 12 then
				local spots = places(state, building.Kind, 2)
				if #spots == 0 then
					continue
				end
				local spot = spots[1 + tried % #spots]
				local cover = KingdomSim.Cover(state, building.Kind, spot.Grid, spot.Plot, spot.Turn, building.Id)
				local real = copy(state)
				if not KingdomSim.Move(real, building.Id, spot.Grid, spot.Plot, spot.Turn) then
					continue
				end
				local layout = Layout.Of(real)
				local moved = find(real, building.Id)
				local homes, new = {}, 0
				for id in layout.Around[building.Id] or {} do
					if find(real, id).Kind == "House" then
						homes[id] = true
						local alone = true
						for _, service in layout.Near[id][config.Serves] do
							alone = alone and service == moved
						end
						new += if alone then 1 else 0
					end
				end
				expect(cover.Homes, building.Kind).toEqual(ids(homes))
				expect(cover.Fresh, building.Kind).toBe(new)
				tried += 1
			end
		end
		check(tried >= 8, `only {tried} moves`)
	end)

	test("Around says which services the real house gets once it is built", function()
		local state = rich(KingdomMaker.Rival(-9, "Grown", 150, dice(7)))
		local tried, sets = 0, {}
		for _, spot in places(state, "House", 6) do
			local around = KingdomSim.Around(state, spot.Grid, spot.Plot, spot.Turn)
			local real = copy(state)
			expect(KingdomSim.Build(real, "House", spot.Grid, spot.Plot, spot.Turn)).toBe(true)
			local built = real.Buildings[#real.Buildings]
			local near = Layout.Of(real).Near[built.Id]
			expect(keys(around), `{spot.Grid} {spot.Plot}`).toEqual(keys(near))
			for _, value in around do
				expect(value).toBe(true)
			end
			-- And after a while of living there
			run(real, 3)
			expect(keys(around), `{spot.Grid} {spot.Plot} later`).toEqual(keys(Layout.Of(real).Near[built.Id]))
			if next(around) then
				check(not table.find(KingdomSim.Missing(real, built.Id), "Road"), "served without a road")
			end
			sets[table.concat(keys(around), " ")] = true
			tried += 1
		end
		check(tried >= 20, `only {tried} places`)
		check(#keys(sets) >= 2, "every place has the same services: this town shows nothing")
	end)

	test("Cover and Around take under three milliseconds in a full town", function()
		local state = KingdomMaker.Rival(-9, "Full", 400, dice(5))
		check(#state.Buildings >= 280, `only {#state.Buildings} buildings`)
		local function measure(ask)
			local worst, sum, count = 0, 0, 0
			for _, id in Grid.Ids do
				for plot = 1, Grid.Count(id), 9 do
					-- The best of a few: other programs on this machine are not what is measured
					local took = math.huge
					for try = 1, 25 do
						local begun = os.clock()
						ask(id, plot)
						took = math.min(took, os.clock() - begun)
						if took < 0.002 and try >= 2 then
							break
						end
					end
					worst = math.max(worst, took)
					sum += took
					count += 1
				end
			end
			return sum / count * 1000, worst * 1000
		end
		local lines, slowest = {}, 0
		for _, kind in { "Market", "EchoHall", "Keep" } do
			local mean, worst = measure(function(id, plot)
				KingdomSim.Cover(state, kind, id, plot, 0)
			end)
			table.insert(lines, string.format("Cover %s %.2f ms (worst %.2f)", kind, mean, worst))
			slowest = math.max(slowest, worst)
		end
		local mean, worst = measure(function(id, plot)
			KingdomSim.Around(state, id, plot, 0)
		end)
		table.insert(lines, string.format("Around %.2f ms (worst %.2f)", mean, worst))
		slowest = math.max(slowest, worst)
		-- The first time after the land changed, when Grid looks at all roads again
		local cells = state.Land[SHOULDER].Cells
		local first = math.huge
		for index = 1, 6 do
			state.Land[SHOULDER].Cells = Grid.Set(cells, 1, if index % 2 == 0 then "." else "r")
			local begun = os.clock()
			KingdomSim.Cover(state, "EchoHall", SHOULDER, at(15, 20), 0)
			first = math.min(first, os.clock() - begun)
		end
		state.Land[SHOULDER].Cells = cells
		table.insert(lines, string.format("first Cover after a stroke %.2f ms", first * 1000))
		local plan = math.huge
		for _ = 1, 5 do
			local begun = os.clock()
			for plot = 1, 200 do
				KingdomSim.CanPlan(state, "House", SHOULDER, plot, 0)
			end
			plan = math.min(plan, (os.clock() - begun) / 200)
		end
		table.insert(lines, string.format("CanPlan %.3f ms", plan * 1000))
		print("  " .. #state.Buildings .. " buildings: " .. table.concat(lines, "; "))
		check(slowest < 3, `the slowest took {slowest} ms`)
	end)

	test("sixty plans cost a full town next to nothing each step", function()
		local function town400()
			local state = rich(KingdomMaker.Rival(-9, "Full", 400, dice(5)))
			run(state, 10)
			return state
		end
		local function stepTime(state)
			local best = math.huge
			for _ = 1, 12 do
				local begun = os.clock()
				for _ = 1, 8 do
					KingdomSim.Step(state, feel(), DT)
				end
				best = math.min(best, (os.clock() - begun) / 8)
			end
			return best * 1000
		end
		local plain, planned = town400(), town400()
		KingdomSim.SetPlansWait(planned, true)
		for _, spot in places(planned, "Tree", 30) do
			KingdomSim.Plan(planned, "Tree", spot.Grid, { spot.Plot }, spot.Turn, false)
		end
		check(#planned.Plans >= 30, `only {#planned.Plans} plans`)
		local without, with = stepTime(plain), stepTime(planned)
		print(string.format("  a step of a full town: %.2f ms, with %d plans %.2f ms", without, #planned.Plans, with))
		check(with < without * 1.25 + 0.1, `{with} ms with plans, {without} ms without`)
	end)

	-- Nothing for free -------------------------------------------------------------------------------------------------

	test("planning, unplanning and moving in circles gains nothing", function()
		local state = town()
		local house = stand(state, "House", north(1), 0)
		house.Health, house.Rise = 0.5, 0.25
		expect(KingdomSim.Build(state, "Market", SHOULDER, at(8, STREET - 2), 2)).toBe(true)
		local site = state.Buildings[2]
		site.Progress = 0.4
		local goods, buildings = goodsOf(state), copy(state.Buildings)
		for round = 1, 40 do
			local built, planned = KingdomSim.Plan(state, "House", SHOULDER, { north(3), north(4), north(5) }, 0, false)
			expect(built).toBe(0)
			expect(planned).toBe(3)
			KingdomSim.SetPlansWait(state, round % 2 == 0)
			expect(KingdomSim.Unplan(state, { state.Plans[2].Id })).toBe(1)
			expect(KingdomSim.Unplan(state)).toBe(2)
			expect(KingdomSim.Move(state, house.Id, SHOULDER, north(6), 0)).toBe(true)
			expect(
				KingdomSim.Move(
					state,
					house.Id,
					"Chest",
					Grid.Cell("Chest", GridConfig.Heart.Left - 2, GridConfig.Heart.Top + 3),
					0
				)
			).toBe(false)
			expect(KingdomSim.Move(state, house.Id, SHOULDER, north(1), 0)).toBe(true)
			expect(KingdomSim.Move(state, site.Id, SHOULDER, at(20, STREET + 2), 0)).toBe(true)
			expect(KingdomSim.Move(state, site.Id, SHOULDER, at(8, STREET - 2), 2)).toBe(true)
		end
		KingdomSim.SetPlansWait(state, false)
		same(goods, goodsOf(state), "goods")
		same(buildings, state.Buildings, "buildings")
		expect(state.Plans).toBeNil()
		-- A building paid for with `now` and taken down again is worth what one built by hand is
		purse(state, { Wood = 50 }, 100)
		goods = goodsOf(state)
		local built = KingdomSim.Plan(state, "House", SHOULDER, { north(5) }, 0, true)
		expect(built).toBe(1)
		expect(KingdomSim.Remove(state, state.Buildings[#state.Buildings].Id)).toBe(true)
		expect(goodsOf(state)).toEqual(goods)
	end)

	test("a site that is carried around is finished no sooner, and a town that fiddles is no richer", function()
		local function begin()
			local state = town()
			purse(state, { Wood = 100, Water = 60, Mushrooms = 60 }, 500)
			local house = stand(state, "House", north(1), 0)
			house.Rise = 0.2
			stand(state, "Market", at(14, STREET - 2), 2)
			expect(KingdomSim.Build(state, "House", SHOULDER, north(3), 0)).toBe(true)
			expect(KingdomSim.Build(state, "Storehouse", SHOULDER, at(25, STREET + 2), 0)).toBe(true)
			return state, house, state.Buildings[3], state.Buildings[4]
		end
		local calm, calmHouse, calmSite, calmStore = begin()
		local busy, house, site, store = begin()
		local sensors = feel()
		local finished = { Calm = {}, Busy = {} }
		for step = 1, math.ceil((KINGDOM.BuildSeconds.Services + 4) / DT) do
			-- Every step: the sites go somewhere else and come back, and plans come and go
			local away = step % 2 == 1
			expect(KingdomSim.Move(busy, site.Id, SHOULDER, if away then north(5) else north(3), 0)).toBe(true)
			expect(KingdomSim.Move(busy, store.Id, SHOULDER, at(25, STREET + (if away then 6 else 2)), 0)).toBe(true)
			KingdomSim.Plan(busy, "Tavern", SHOULDER, { south(1), south(2) }, 2, false)
			KingdomSim.Unplan(busy)
			for _, event in KingdomSim.Step(calm, sensors, DT) do
				if event.Kind == "Built" then
					finished.Calm[event.BuildingId] = step
				end
			end
			for _, event in KingdomSim.Step(busy, sensors, DT) do
				if event.Kind == "Built" then
					finished.Busy[event.BuildingId] = step
				end
			end
			check(site.Progress <= calmSite.Progress + 1e-9, "the carried house is ahead")
			check(store.Progress <= calmStore.Progress + 1e-9, "the carried storehouse is ahead")
			check(house.Rise <= calmHouse.Rise + 1e-9, "the house of the busy town rises faster")
			for good, amount in calm.Goods do
				check(busy.Goods[good] <= amount + 1e-6, `{good}: {busy.Goods[good]} against {amount} at step {step}`)
			end
			check(busy.Coins <= calm.Coins + 1e-6, `coins: {busy.Coins} against {calm.Coins}`)
		end
		expect(site.Progress).toBe(1)
		expect(finished.Busy[site.Id]).toBe(finished.Calm[calmSite.Id])
		expect(finished.Busy[store.Id]).toBe(finished.Calm[calmStore.Id])
		check(finished.Calm[calmStore.Id], "the storehouse was never finished")
		expect(busy.NextId > calm.NextId).toBe(true)
		expect(busy.Plans).toBeNil()
	end)

	test("no fiddling makes the people build plans faster than one a second", function()
		local state = town()
		local plots = { north(1), north(2), north(3), north(4), north(5), north(6), north(7), north(8) }
		local seconds = 3
		for step = 1, seconds / DT do
			-- Take everything back and lay it out again, stop and go, every step
			KingdomSim.Unplan(state)
			KingdomSim.Plan(state, "House", SHOULDER, plots, 0, false)
			KingdomSim.SetPlansWait(state, true)
			KingdomSim.SetPlansWait(state, false)
			run(state, DT)
			check(
				#state.Buildings <= 1 + math.floor((step - 1) * DT / PLANNING.Seconds + 1e-9),
				`{#state.Buildings} after step {step}`
			)
		end
		expect(#state.Buildings).toBe(seconds / PLANNING.Seconds)
		-- Nor does a save and its return, more than once
		local back = KingdomSim.Import(KingdomSim.Export(state), state.TownId, state.Name)
		local before = #back.Buildings
		run(back, DT)
		expect(#back.Buildings).toBe(before + 1)
		run(back, DT)
		expect(#back.Buildings).toBe(before + 1)
	end)

	test("the same plans and moves make the same kingdom", function()
		local function play()
			local state = town(-3)
			KingdomSim.Plan(state, "House", SHOULDER, { north(1), north(2), north(3) }, 0, true)
			KingdomSim.Plan(state, "Market", SHOULDER, { at(14, STREET - 2) }, 2, false)
			purse(state, { Wood = 20, Water = 50, Mushrooms = 50 }, 100)
			KingdomSim.Plan(state, "House", SHOULDER, { north(6), north(7) }, 0, true)
			run(state, 4)
			KingdomSim.Move(state, state.Buildings[1].Id, SHOULDER, south(7), 2)
			rich(state)
			run(state, 30)
			return KingdomSim.Export(state)
		end
		same(play(), play(), "kingdom")
	end)
end
