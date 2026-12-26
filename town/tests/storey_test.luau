--!nonstrict
-- CAVERNS: on
-- Floors above each other in a cavern (STOREYS.md): the stairs, floor laid cell by cell, the room under and over it, the
-- ways up, taking floor away, saves, and what clients are sent.
local Sim = require("./server_sim")

return function(h)
	local BoardingSim = h.load("Sim/BoardingSim")
	local BattleSim = h.load("Sim/BattleSim")
	local Carve = h.load("Carve")
	local CarveConfig = h.load("Config/CarveConfig")
	local CityConfig = h.load("Config/CityConfig")
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local Inner = h.load("Inner")
	local KingdomPatch = h.load("KingdomPatch")
	local KingdomSim = h.load("Sim/KingdomSim")
	local RemoteConfig = h.load("Config/RemoteConfig")
	local StoreyConfig = h.load("Config/StoreyConfig")
	local TownConfig = h.load("Config/TownConfig")
	local Unlocks = h.load("Unlocks")
	local expect, check = h.expect, h.check

	local sources = {}
	for path, source in require("./sources") do
		sources[if string.sub(path, 1, 7) == "Server/" then path else `Shared/{path}`] = source
	end
	Sim.configure(sources)
	local function test(name, fn)
		h.test(name, function()
			Sim.reset()
			fn()
		end)
	end

	local STOREYS = { "Chest2", "Chest3", "LeftArm2", "RightArm2", "LeftLeg2", "RightLeg2", "Skull2" }
	local CALM = {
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
	local STEP = TownConfig.StepSeconds
	local function run(state, seconds)
		local all = {}
		for _ = 1, math.ceil(seconds / STEP) do
			for _, event in KingdomSim.Step(state, CALM, STEP) do
				table.insert(all, event)
			end
		end
		return all
	end
	local function of(events, kind, id)
		local found = {}
		for _, event in events do
			if event.Kind == kind and (id == nil or event.Id == id) then
				table.insert(found, event)
			end
		end
		return found
	end
	local function letter(state, id, column, row)
		local cell = Grid.Cell(id, column, row)
		return string.sub(state.Land[id].Cells, cell, cell)
	end
	local function box(id, left, right, front, back)
		local cells = {}
		for row = front, back do
			for column = left, right do
				table.insert(cells, Grid.Cell(id, column, row))
			end
		end
		return cells
	end
	-- A cavern all dug out, with its ceiling at a level
	local function hollow(state, id, level)
		local cells = string.gsub(state.Land[id].Cells, "0", ".")
		state.Land[id].Cells = cells
		state.Land[id].Rock = Carve.FromCells(id, cells, level)
	end
	local function rich(state)
		for good in state.Goods do
			state.Goods[good] = 1000
			state.Limits[good] = 1000
		end
		state.Coins = 1e5
	end
	local function fresh(level)
		local state = KingdomSim.new(7, "Test")
		for _, id in Grid.Ids do
			if not Grid.Shape(id).Storey and not Grid.Of(id).Pack then
				state.Open[id] = true
			end
		end
		if level then
			hollow(state, "Chest", level)
		end
		rich(state)
		return state
	end
	local function open(state, id)
		local done, why = KingdomSim.OpenStorey(state, id)
		check(done, `{id} opens: {why}`)
	end
	-- Floor at once, for tests that are not about laying it
	local function lay(state, id, cells)
		for _, cell in cells do
			if string.sub(state.Land[id].Cells, cell, cell) == "x" and not Grid.IsWell(id, cell) then
				state.Land[id].Cells = Grid.Set(state.Land[id].Cells, cell, ".")
			end
		end
	end
	local function stand(state, kind, id, column, row, turn)
		rich(state)
		state.MostPeople = 2000
		local done, why = KingdomSim.Build(state, kind, id, Grid.Cell(id, column, row), turn or 0)
		check(done, `{kind} on {id}: {why}`)
		local building = state.Buildings[#state.Buildings]
		building.Progress = 1
		return building
	end

	test("every storey lies over its cavern, cell over cell", function()
		for _, id in STOREYS do
			local config, shape = Grid.Of(id), Grid.Shape(id)
			local over = Grid.Of(config.Over)
			expect(config.Kind, id).toBe("Storey")
			check(shape.Deck and shape.Storey and not shape.Cavern, id)
			expect(shape.Count, id).toBe(Grid.Count(config.Over))
			for _, key in { "Columns", "Rows", "People", "Sun", "Rain", "Wind", "Quake", "BodyPart" } do
				expect(config[key], `{id} {key}`).toBe(over[key])
			end
			expect(Grid.HighOf(id)).toBe(StoreyConfig.High[config.Storey])
			check(
				CarveConfig.Ceilings[StoreyConfig.Needs[config.Storey]] - Grid.HighOf(id) >= CarveConfig.Ceilings[1],
				id
			)
			for _, cell in { 1, 100, shape.Count } do
				local below, above = Grid.Place(config.Over, cell), Grid.Place(id, cell)
				expect(above.X).toBe(below.X)
				expect(above.Z).toBe(below.Z)
				check(math.abs(above.Y - Grid.HighOf(id) * GridConfig.Cell) < 1e-6, "as high as it says")
				expect(Grid.CellAt(id, above)).toBe(cell)
			end
			check(Grid.Valid(id, Grid.Start(id)), id)
			check(not Carve.Is(id), "no rock of its own")
			expect(Unlocks.Step(id)).toBeNil()
		end
		expect(Grid.Storeys("Chest")).toEqual({ "Chest", "Chest2", "Chest3" })
		expect(Grid.Storeys("Chest3")).toEqual({ "Chest", "Chest2", "Chest3" })
		expect(Grid.Storeys("Skull2")).toEqual({ "Skull", "Skull2" })
		expect(Grid.Storeys("Back")).toEqual({ "Back" })
		expect(Grid.HighOf("Chest")).toBe(0)
		expect(#Inner.Caves).toBe(6)
	end)

	test(
		"the places of the stairs: open from birth in the chest, beside the mouth elsewhere, and in nobody's way",
		function()
			for _, id in STOREYS do
				local at = StoreyConfig.Storeys[id].Stairs
				local over = Grid.Of(id).Over
				local start = Grid.Start(over)
				local found = false
				for _, way in GridConfig.Ways do
					if way.B == id then
						found = way.A == at.From
							and way.ColumnA == way.ColumnB
							and way.RowA == way.RowB
							and way.Stairs == true
					end
				end
				check(found, `{id} has its way`)
				local well = box(id, at.Left, at.Right, at.Front, at.Back)
				local landing = box(id, at.Landing.Left, at.Landing.Right, at.Landing.Front, at.Landing.Back)
				for _, cell in well do
					check(not Grid.IsHeart(over, cell) and not Grid.IsWay(over, cell), `{id}: heart and ways stay free`)
					expect(Grid.StairsAt(at.From, cell)).toBe(id)
					if over == "Chest" then
						expect(string.sub(start, cell, cell), `{id} open from birth, and no road`).toBe(".")
					end
				end
				for _, cell in landing do
					check(not table.find(well, cell), id)
					check(over ~= "Chest" or string.sub(start, cell, cell) ~= "0", "open below the landing")
				end
			end
			-- As if the stairs' place were rock: the town still hangs together
			local state = fresh()
			for _, id in { "Chest2", "Chest3" } do
				local at = StoreyConfig.Storeys[id].Stairs
				for _, cell in box("Chest", at.Left, at.Right, at.Front, at.Back) do
					state.Land.Chest.Cells = Grid.Set(state.Land.Chest.Cells, cell, "0")
				end
			end
			check(Grid.Reached(state).LeftShoulder, "the road to the mouth is free")
		end
	)

	test("opening asks for one thing after the other, then for its price", function()
		local state = KingdomSim.new(7, "Test")
		local function why(id)
			local before = state.Open[id]
			local done, reason = KingdomSim.OpenStorey(state, id)
			check(not done and state.Open[id] == before, `{id} stays shut`)
			local can, same = KingdomSim.CanOpenStorey(state, id)
			check(not can and same == reason, "both say the same")
			return reason
		end
		for good in state.Goods do
			state.Goods[good] = 0
		end
		state.Coins = 0
		expect(why("LeftArm2")).toBe("The Left Arm opens when 45 people live here.")
		expect(why("Chest3")).toBe("Build the stairs to the floor below it first.")
		expect(why("Chest2")).toBe("The ceiling must be 4 higher here. Raise it first.")
		for _, bad in { "Chest", "Crown", "Nowhere", "" } do
			expect(why(bad)).toBe("There is no floor like that.")
		end
		check(
			not KingdomSim.OpenStorey(state, nil) and not KingdomSim.OpenStorey(state, 5),
			"no floor like that either"
		)
		hollow(state, "Chest", 2)
		state.Buildings[1] = {
			Id = 1,
			Kind = "House",
			Grid = "Chest",
			Plot = Grid.Cell("Chest", 27, 17),
			Turn = 0,
			Level = 1,
			Health = 1,
			Progress = 1,
			Work = 0,
		}
		expect(why("Chest2")).toBe("The House stands where the stairs go. Move it first.")
		state.Buildings = {}
		state.Land.Chest.Cells = Grid.Set(state.Land.Chest.Cells, Grid.Cell("Chest", 26, 17), "r")
		expect(why("Chest2")).toBe("Clear the road where the stairs go first.")
		state.Land.Chest.Cells = Grid.Set(state.Land.Chest.Cells, Grid.Cell("Chest", 26, 17), "0")
		expect(why("Chest2")).toBe("Dig out the place for the stairs first.")
		hollow(state, "Chest", 3)
		local goods, coins = KingdomSim.StoreyCost("Chest2")
		check(string.find(why("Chest2"), "^We need %d+ more"), "the price comes last")
		for good, amount in goods do
			state.Goods[good] = amount + 1
		end
		state.Coins = coins - 1
		expect(why("Chest2")).toBe("We need 1 more coins.")
		state.Coins = coins + 5
		open(state, "Chest2")
		expect(state.Coins).toBe(5)
		for good in goods do
			expect(state.Goods[good], good).toBe(1)
		end
		expect(why("Chest2")).toBe("The stairs are there already.")
		local events = run(state, STEP)
		expect(#of(events, "StoreyOpened")).toBe(1)
		expect(of(events, "StoreyOpened")[1].Grid).toBe("Chest2")
		-- The third floor needs floor for its stairs, a higher ceiling, and more goods
		rich(state)
		expect(why("Chest3")).toBe("Lay a floor for the stairs first.")
		lay(state, "Chest2", box("Chest2", 22, 23, 17, 18))
		expect(why("Chest3")).toBe("The ceiling must be 5 higher here. Raise it first.")
		hollow(state, "Chest", 4)
		state.Land.Chest.Rock = Carve.FromCells("Chest", state.Land.Chest.Cells, 4)
		open(state, "Chest3")
		check(Grid.Reached(state).Chest2 and Grid.Reached(state).Chest3, "one walks up from floor to floor")
	end)

	test("they ask for the first stairs once the town can pay, and raising the ceiling makes room", function()
		local state = KingdomSim.new(7, "Tester")
		local config = h.load("Config/KingdomRequestConfig")
		local function asks()
			for _ = 1, 40 do
				run(state, 30)
				local request = state.Request
				if request and request.Kind == "SecondFloor" then
					return true
				end
				if request then
					-- Everything else counts as done
					request.Progress = 1
					local goal = config[request.Kind].Goal
					state.Request = nil
					h.load("Sim/Kingdom/Core").Memory(state).Finished[request.Kind] = 1
					check(goal ~= nil)
				end
			end
			return false
		end
		state.MostPeople = StoreyConfig.AskFrom
		state.Goods.Wood, state.Goods.Stone, state.Coins = 0, 0, 0
		check(not asks(), "nobody asks for what can't be paid")
		local goods, coins = KingdomSim.StoreyCost("Chest2")
		h.load("Sim/Kingdom/Core").Memory(state).Finished = {}
		for good, amount in goods do
			state.Goods[good] = amount
		end
		state.Coins = coins
		check(asks(), "they ask for stairs")
		local low = KingdomSim.LowForStorey(state, "Chest2")
		check(#low > 0, "the ceiling is low at first")
		local rock = Carve.Rock("Chest", state.Land.Chest)
		Carve.Put("Chest", state.Land.Chest, Carve.Lift("Chest", rock, low, 3))
		check(#KingdomSim.LowForStorey(state, "Chest2") == 0, "and is high enough then")
		for good, amount in goods do
			state.Goods[good] = amount
		end
		state.Coins = coins
		local open, why = KingdomSim.OpenStorey(state, "Chest2")
		check(open, `{why}`)
		run(state, 5)
		check(state.Request == nil or state.Request.Kind ~= "SecondFloor", "and are happy with them")
	end)

	test("a town of forty has room for the price of the second floor; the third costs more", function()
		local state = KingdomSim.new(7, "Test")
		local second, coins = KingdomSim.StoreyCost("Chest2")
		for good, amount in second do
			check(amount <= state.Limits[good], `{good}: a new town's stores hold {amount}`)
		end
		local third, more = KingdomSim.StoreyCost("Chest3")
		check(more > coins and (third.Wood or 0) > second.Wood, "more for the third")
	end)

	test("people never open a storey, however many they are", function()
		local state = KingdomSim.new(7, "Test")
		state.MostPeople = 3000
		run(state, 2)
		check(state.Open.Crown, "the crown opens")
		for _, id in STOREYS do
			check(not state.Open[id], id)
		end
	end)

	test("stairs of a limb stand beside its mouth and join it to the town", function()
		local state = fresh()
		expect(select(2, KingdomSim.OpenStorey(state, "LeftArm2"))).toBe("Dig out the place for the stairs first.")
		hollow(state, "LeftArm", 3)
		open(state, "LeftArm2")
		expect(letter(state, "LeftArm", 12, 1)).toBe("r")
		-- The street of a new shoulder ends short of the arm: laid on, the arm and its upper floor are reached
		for column = 4, 16 do
			state.Land.LeftShoulder.Cells =
				Grid.Set(state.Land.LeftShoulder.Cells, Grid.Cell("LeftShoulder", column, 18), "r")
		end
		check(Grid.Reached(state).LeftArm and Grid.Reached(state).LeftArm2, "reached")
	end)

	test("floor is laid cell by cell, in the order it was marked, for wood", function()
		local state = fresh(3)
		open(state, "Chest2")
		state.Totals.Dug = 1000
		state.Goods.Wood = 100
		-- The farthest first: it has to wait until floor lies beside it
		local cells = { Grid.Cell("Chest2", 22, 18), Grid.Cell("Chest2", 23, 18), Grid.Cell("Chest2", 23, 17) }
		check(not Grid.CanPaint(state, "Chest2", cells[1], "Floor"), "nothing to stand on yet")
		check(KingdomSim.CanPaint(state, "Chest2", cells[1], "Floor"), "but it may be marked")
		expect(KingdomSim.Paint(state, "Chest2", cells, "Floor")).toBe(3)
		expect(KingdomSim.Paint(state, "Chest2", cells, "Floor")).toBe(0)
		expect(state.Marks.Chest2).toEqual(cells)
		expect(state.Goods.Wood).toBe(100)
		expect(KingdomSim.MarkCount(state)).toBe(0) -- nothing to dig
		expect(letter(state, "Chest2", 23, 18)).toBe("x")
		local order, seconds, shares = {}, 0, 0
		while state.Marks and seconds < 60 do
			local events = KingdomSim.Step(state, CALM, STEP)
			seconds += STEP
			for _, event in of(events, "Painted", "Floor") do
				expect(event.Grid).toBe("Chest2")
				table.move(event.Cells, 1, #event.Cells, #order + 1, order)
			end
			if state.Digging then
				expect(state.Digging.Grid).toBe("Chest2")
				check(state.Digging.Nook == nil and state.Digging.Share >= 0 and state.Digging.Share <= 1)
				shares += 1
			end
		end
		expect(order).toEqual({ cells[2], cells[1], cells[3] }) -- the oldest mark as soon as it can be got at
		check(seconds >= 3 / TownConfig.Kingdom.Digging.Most, `it takes time: {seconds} s`)
		check(shares > 0, "one sees them at it")
		check(state.Goods.Wood < 98 + 5 and state.Marks == nil)
		expect(letter(state, "Chest2", 22, 18)).toBe(".")
		check(Grid.Valid("Chest2", state.Land.Chest2.Cells))
	end)

	test("without wood the floor waits, and the digging goes on", function()
		local state = fresh()
		state.Land.Chest.Rock = Carve.FromCells("Chest", state.Land.Chest.Cells, 3)
		open(state, "Chest2")
		state.Totals.Dug = 1000
		local cell = Grid.Cell("Chest2", 23, 18)
		state.Goods.Wood = 0
		local count, why = KingdomSim.Paint(state, "Chest2", { cell }, "Floor")
		expect(count).toBe(1)
		expect(why).toBe("We need 1 more wood.")
		KingdomSim.Paint(state, "Chest", { Grid.Cell("Chest", 25, 16) }, "Dig")
		for _ = 1, 40 do
			state.Goods.Wood = 0
			KingdomSim.Step(state, CALM, STEP)
		end
		expect(letter(state, "Chest2", 23, 18)).toBe("x")
		expect(state.Marks.Chest2).toEqual({ cell })
		check(letter(state, "Chest", 25, 16) ~= "0", "dug meanwhile")
		state.Goods.Wood = 10
		run(state, 20)
		expect(letter(state, "Chest2", 23, 18)).toBe(".")
	end)

	test("they lay floor while the player is away; a mark is rubbed out by Unmark and by Clear", function()
		local state = fresh(3)
		open(state, "Chest2")
		state.DigRate = 1
		KingdomSim.Paint(state, "Chest2", box("Chest2", 18, 23, 16, 18), "Floor")
		expect(#state.Marks.Chest2).toBe(18)
		expect(KingdomSim.Paint(state, "Chest2", { Grid.Cell("Chest2", 18, 16) }, "Unmark")).toBe(1)
		expect(KingdomSim.Paint(state, "Chest2", { Grid.Cell("Chest2", 18, 17) }, "Clear")).toBe(1)
		expect(#state.Marks.Chest2).toBe(16)
		KingdomSim.Away(state, 10)
		expect(#state.Marks.Chest2).toBe(6)
		KingdomSim.Away(state, 600)
		check(state.Marks == nil, "all laid")
	end)

	test("where floor can't be: over rock, a low ceiling, the heart, the stairwell, something tall", function()
		local state = fresh()
		state.Land.Chest.Rock = Carve.FromCells("Chest", state.Land.Chest.Cells, 3)
		local function why(column, row, id)
			local can, reason = KingdomSim.CanPaint(state, id or "Chest2", Grid.Cell("Chest2", column, row), "Floor")
			check(not can, `{column}, {row}`)
			return reason
		end
		expect(why(23, 18)).toBe("Build the stairs up there first.")
		open(state, "Chest2")
		expect(why(10, 10)).toBe("Dig out the cavern below first.")
		expect(why(24, 20)).toBe("Your heart needs that space.")
		expect(why(26, 17)).toBe("The stairs come up there.")
		expect(why(24, 18)).toBeNil() -- there is floor
		local low = Grid.Cell("Chest", 22, 18)
		state.Land.Chest.Rock = Carve.Set(state.Land.Chest.Rock, { (Carve.NooksOf("Chest", low)) }, 1)
		expect(why(22, 18)).toBe("The ceiling must be 7 higher here. Raise it first.")
		state = fresh(4)
		open(state, "Chest2")
		local tower = stand(state, "Watchtower", "Chest", 10, 10)
		check(KingdomSim.CanPaint(state, "Chest2", tower.Plot, "Floor"), "seven cells are enough for it")
		local house = stand(state, "House", "Chest", 15, 10)
		house.Level = 3
		check(KingdomSim.CanPaint(state, "Chest2", house.Plot, "Floor"), "and for the finest house")
		lay(state, "Chest2", box("Chest2", 8, 23, 8, 18))
		open(state, "Chest3")
		local high = stand(state, "House", "Chest2", 20, 14)
		high.Level = 3
		expect(why(20, 14, "Chest3")).toBe("The House is too tall for a floor there.")
		high.Level = 1
		check(KingdomSim.CanPaint(state, "Chest3", high.Plot, "Floor"), "a low house has room")
		for tool, reason in { Water = "heavy", Wall = "heavy" } do
			local can, said = KingdomSim.CanPaint(state, "Chest2", Grid.Cell("Chest2", 10, 14), tool)
			check(not can and string.find(said, reason), tool)
		end
		expect(KingdomSim.Paint(state, "Chest2", { 1 }, "Dig")).toBe(0)
		expect(KingdomSim.Paint(state, "Chest2", { Grid.Cell("Chest2", 10, 14) }, "Fill")).toBe(0)
	end)

	test("a building has the height up to the next floor, or to the ceiling", function()
		local state = fresh(3)
		open(state, "Chest2")
		lay(state, "Chest2", box("Chest2", 8, 23, 8, 18))
		local plot = Grid.Cell("Chest2", 20, 14)
		local function low(id, kind, level, at)
			return Carve.TooLow(id, state.Land[id], kind, level, at or plot, 0, state)
		end
		expect(low("Chest2", "House", 1)).toBeNil()
		-- 7 + 7 over the cavern's floor: the ceiling at 11 must go up to 16
		local why, level = low("Chest2", "House", 3)
		expect(why).toBe("The ceiling must be 5 higher here. Raise it first.")
		expect(level).toBe(4)
		expect(low("Chest", "House", 3)).toBeNil() -- seven cells under the second floor
		local house = stand(state, "House", "Chest2", 20, 14)
		house.Level = 2
		expect(KingdomSim.LowRoof(state, house)).toBe("The ceiling must be 5 higher here. Raise it first.")
		state.Land.Chest.Rock = Carve.FromCells("Chest", state.Land.Chest.Cells, 4)
		expect(KingdomSim.LowRoof(state, house)).toBeNil()
		open(state, "Chest3")
		expect(KingdomSim.LowRoof(state, house)).toBeNil()
		state.Land.Chest3.Cells = Grid.Set(state.Land.Chest3.Cells, plot, ".")
		expect(KingdomSim.LowRoof(state, house)).toBe("The floor above is in the way.")
		-- A tall kind is refused on the building card with the same words
		local fits, reason = Grid.Fits(state, "Chest2", "School", Grid.Cell("Chest2", 20, 14), 0)
		check(not fits, reason)
		state.Buildings = {}
		fits, reason = Grid.Fits(state, "Chest2", "School", plot, 0)
		expect(reason).toBe("The floor above is in the way.")
		lay(state, "Chest3", box("Chest3", 14, 23, 10, 18))
		local up = stand(state, "House", "Chest3", 20, 14)
		up.Level = 2
		expect(KingdomSim.LowRoof(state, up)).toBe("It is too tall for a floor this high up.")
	end)

	test("a house that wants to rise under a floor waits and says why", function()
		local state = fresh(4)
		open(state, "Chest2")
		lay(state, "Chest2", box("Chest2", 14, 23, 10, 18))
		open(state, "Chest3")
		lay(state, "Chest3", box("Chest3", 14, 23, 10, 18))
		local house = stand(state, "House", "Chest2", 20, 14)
		house.Level, house.Rise = 2, 1
		local told = of(run(state, 3), "LowRoof")
		expect(#told).toBe(1)
		expect(told[1].Text).toBe("The floor above is in the way.")
		expect(told[1].Grid).toBe("Chest2")
	end)

	test("which buildings: those of a cavern, but nothing that needs rock, ore or a spring", function()
		local state = fresh(4)
		open(state, "Chest2")
		lay(state, "Chest2", box("Chest2", 4, 23, 4, 18))
		for kind, config in CityConfig do
			local fits, why = Grid.Fits(state, "Chest2", kind, Grid.Cell("Chest2", 12, 10), 0)
			if config.Place == "Deck" then
				expect(why, kind).toBe("It needs the open sky.")
			elseif StoreyConfig.Grounded[kind] then
				check(not fits and string.find(why, "solid ground"), kind)
			elseif kind ~= "Gatehouse" then
				check(fits, `{kind}: {why}`)
			end
		end
		local plot, _, roads = Grid.FindRoom(state, "Chest2", "MushroomCellar")
		check(plot ~= nil and #roads >= 0, "and there is room to be found")
		expect((Grid.FindRoom(state, "Chest2", "Quarry"))).toBeNil()
	end)

	test("the stairs are the way: roads up there join a house to the town", function()
		local state = fresh(3)
		open(state, "Chest2")
		lay(state, "Chest2", box("Chest2", 14, 23, 10, 18))
		-- Its door looks to the front, at row 12
		local house = stand(state, "House", "Chest2", 20, 14, 0)
		expect(Grid.Reach(state)[house.Id]).toBeNil()
		KingdomSim.Paint(state, "Chest2", box("Chest2", 19, 23, 12, 12), "Road")
		KingdomSim.Paint(state, "Chest2", box("Chest2", 23, 23, 13, 18), "Road")
		local steps = Grid.Reach(state)[house.Id]
		check(steps ~= nil and steps > 8, `{steps} steps`)
		local at = StoreyConfig.Storeys.Chest2.Stairs
		local way = Grid.Cell("Chest", at.Column, at.Row)
		local path = Grid.Path(state, "Chest2", house.Plot, "Chest", Grid.Cell("Chest", 24, 10))
		local climbed = false
		for index = 2, #path do
			if path[index].Grid ~= path[index - 1].Grid then
				climbed = path[index].Cell == way and path[index - 1].Cell == way
			end
		end
		check(climbed, "up and down the stairs, on the same spot")
		-- Without the storey nobody gets there
		state.Open.Chest2 = false
		expect(Grid.Reach(state)[house.Id]).toBeNil()
		state.Open.Chest2 = true
		check(Grid.NearFrom(state, "Chest2", "Market", house.Plot, 0, 40)[house.Id] ~= nil, "services reach up there")
	end)

	test("Clear takes floor away and gives its wood back, but never somebody's way", function()
		local state = fresh(3)
		open(state, "Chest2")
		local strip = box("Chest2", 18, 23, 18, 18)
		lay(state, "Chest2", strip)
		local function why(cell)
			local can, reason = KingdomSim.CanPaint(state, "Chest2", cell, "Clear")
			check(not can, `{cell}`)
			return reason
		end
		state.Goods.Wood = 10
		expect(why(strip[4])).toBe("That is the only way in there.")
		expect(why(Grid.Cell("Chest2", 25, 18))).toBe("People need that way.")
		-- A road first becomes floor again: a landing's costs nothing and stays
		expect(KingdomSim.Paint(state, "Chest2", { Grid.Cell("Chest2", 24, 17) }, "Clear")).toBe(1)
		expect(letter(state, "Chest2", 24, 17)).toBe(".")
		expect(state.Goods.Wood).toBe(10)
		expect(why(Grid.Cell("Chest2", 24, 17))).toBe("The stairs end there.")
		KingdomSim.Paint(state, "Chest2", { strip[1] }, "Road")
		expect(state.Goods.Wood).toBe(9.5) -- the road alone: the floor under it stays
		KingdomSim.Paint(state, "Chest2", { strip[1] }, "Clear")
		expect(letter(state, "Chest2", 18, 18)).toBe(".")
		expect(state.Goods.Wood).toBe(10)
		-- All of a strip in one stroke, from whichever end
		expect(KingdomSim.Paint(state, "Chest2", { strip[5], strip[4], strip[3], strip[2], strip[1] }, "Clear")).toBe(5)
		expect(state.Goods.Wood).toBe(15)
		expect(letter(state, "Chest2", 23, 18)).toBe(".")
		check(Grid.Valid("Chest2", state.Land.Chest2.Cells))
		-- Not from under a house, nor from under the next stairs
		lay(state, "Chest2", box("Chest2", 14, 23, 10, 18))
		local house = stand(state, "House", "Chest2", 16, 12)
		expect(why(house.Plot)).toBe("The House is in the way.")
		state.Land.Chest.Rock = Carve.FromCells("Chest", state.Land.Chest.Cells, 4)
		open(state, "Chest3")
		expect(why(Grid.Cell("Chest2", 22, 17))).toBe("The stairs stand there.")
		expect(select(2, Grid.Fits(state, "Chest2", "Lantern", Grid.Cell("Chest2", 22, 17), 0))).toBe(
			"The stairs stand there."
		)
	end)

	test("rock does not come back under a floor or into the stairs", function()
		local state = fresh(3)
		open(state, "Chest2")
		local spot = Grid.Cell("Chest2", 23, 18)
		lay(state, "Chest2", { spot })
		local count, why = KingdomSim.Paint(state, "Chest", { spot }, "Fill")
		expect(count).toBe(0)
		expect(why).toBe("That holds up the floor above.")
		count, why = KingdomSim.Paint(state, "Chest", { Grid.Cell("Chest", 26, 17) }, "Fill")
		expect(count).toBe(0)
		expect(why).toBe("The stairs stand there.")
		count, why = KingdomSim.Carve(state, "Chest", "Fill", { { X = 22.5, Y = 17.5 } }, 1)
		expect(count).toBe(0)
		expect(why).toBe("That holds up the floor above.")
		for _, nook in { Carve.NooksOf("Chest", spot) } do
			expect(Carve.LevelAt(Carve.Rock("Chest", state.Land.Chest), nook)).toBe(3)
		end
		expect((KingdomSim.Carve(state, "Chest2", "Raise", { { X = 22.5, Y = 17.5 } }, 1))).toBe(0)
		expect(select(2, Grid.Fits(state, "Chest", "House", Grid.Cell("Chest", 27, 17), 0))).toBe(
			"The stairs stand there."
		)
		-- Beside it, and once the floor is gone, it may
		check(KingdomSim.Paint(state, "Chest", { Grid.Cell("Chest", 10, 10) }, "Fill") == 1)
		KingdomSim.Paint(state, "Chest2", { spot }, "Clear")
		expect((KingdomSim.Paint(state, "Chest", { spot }, "Fill"))).toBe(1)
	end)

	-- A town with both floors of the chest, houses on them, marks and a plan
	local function city()
		local state = fresh(4)
		open(state, "Chest2")
		lay(state, "Chest2", box("Chest2", 12, 23, 10, 18))
		open(state, "Chest3")
		lay(state, "Chest3", box("Chest3", 14, 24, 12, 18)) -- past the stairs, on to their landing
		stand(state, "House", "Chest", 8, 30)
		stand(state, "House", "Chest2", 16, 14).Level = 2
		stand(state, "House", "Chest3", 18, 15)
		KingdomSim.Paint(state, "Chest2", box("Chest2", 23, 23, 10, 17), "Road")
		KingdomSim.Paint(state, "Chest2", box("Chest2", 8, 11, 14, 14), "Floor")
		KingdomSim.Plan(state, "MushroomCellar", "Chest2", { Grid.Cell("Chest2", 20, 12) }, 0, false)
		return state
	end

	test("a save keeps the storeys, their floor, marks, buildings and plans", function()
		local state = city()
		local saved = KingdomSim.Export(state)
		Sim.assertStorable(saved)
		local back = KingdomSim.Import(saved, 7, "Test")
		expect(back.Open).toEqual(state.Open)
		for _, id in Grid.Ids do
			expect(back.Land[id].Cells, id).toBe(state.Land[id].Cells)
		end
		expect(Carve.Rock("Chest", back.Land.Chest)).toBe(Carve.Rock("Chest", state.Land.Chest))
		expect(back.Marks).toEqual(state.Marks)
		expect(#back.Buildings).toBe(#state.Buildings)
		for index, building in state.Buildings do
			for _, key in { "Id", "Kind", "Grid", "Plot", "Turn", "Level" } do
				expect(back.Buildings[index][key]).toBe(building[key])
			end
		end
		expect(#back.Plans).toBe(1)
		expect(back.Plans[1].Grid).toBe("Chest2")
		expect(back.Goods.Wood).toBe(state.Goods.Wood)
	end)

	test("an old save, without a word of storeys, loses nothing", function()
		local state = fresh(2)
		-- Right where the stairs would go
		local house = stand(state, "House", "Chest", 26, 16)
		local saved = KingdomSim.Export(state)
		for _, id in STOREYS do
			check(saved.State.Land[id] == nil, "what is not there is not written down")
			saved.State.Open[id] = nil
		end
		local back = KingdomSim.Import(saved, 7, "Test")
		expect(#back.Buildings).toBe(1)
		expect(back.Buildings[1].Plot).toBe(house.Plot)
		expect(back.Land.Chest.Cells).toBe(state.Land.Chest.Cells)
		for _, id in STOREYS do
			check(back.Open[id] == false and back.Land[id].Cells == Grid.Start(id), id)
		end
		expect(select(2, KingdomSim.OpenStorey(back, "Chest2"))).toBe(
			"The House stands where the stairs go. Move it first."
		)
		check(KingdomSim.Move(back, house.Id, "Chest", Grid.Cell("Chest", 10, 10), 0), "moving is free")
		expect(select(2, KingdomSim.OpenStorey(back, "Chest2"))).toBe(
			"The ceiling must be 4 higher here. Raise it first."
		)
	end)

	test("a damaged save: a storey is put right, or taken down and paid back", function()
		local state = city()
		local saved = KingdomSim.Export(state)
		saved.State.Land.Chest.Rock = nil -- the ceiling at level 2 everywhere
		local back = KingdomSim.Import(saved, 7, "Test")
		expect(back.Land.Chest2.Cells).toBe(state.Land.Chest2.Cells)
		expect(#back.Buildings).toBe(#state.Buildings)
		expect(Carve.CeilingAt("Chest", back.Land.Chest.Rock, Grid.Cell("Chest", 16, 14))).toBe(4)
		-- The third floor cannot be without the second
		saved = KingdomSim.Export(state)
		saved.State.Open.Chest2 = false
		saved.State.Land.Chest2 = nil
		back = KingdomSim.Import(saved, 7, "Test")
		check(not back.Open.Chest2 and not back.Open.Chest3)
		expect(#back.Buildings).toBe(1)
		check(back.Goods.Bricks >= state.Goods.Bricks + StoreyConfig.Price[3].Goods.Bricks, "its stairs are paid back")
		check(back.Goods.Wood > state.Goods.Wood, "and its floor")
		-- Nonsense for cells
		for _, bad in
			{ "", "x", string.rep("0", Grid.Count("Chest2")), string.rep(".", Grid.Count("Chest2")), 5, false }
		do
			saved = KingdomSim.Export(state)
			saved.State.Land.Chest2.Cells = bad
			back = KingdomSim.Import(saved, 7, "Test")
			for _, id in STOREYS do
				check(Grid.Valid(id, back.Land[id].Cells), id)
			end
			run(back, 3)
		end
	end)

	test("both kinds of patch: the player hears all of it, the others see the floor grow", function()
		local state = fresh(3)
		state.Totals.Dug = 1000
		local mine, theirs = Sim.copy(KingdomPatch.Whole(state)), Sim.copy(KingdomPatch.Whole(state))
		check(mine.Land.Chest2 == nil, "a storey that is not there is not sent")
		KingdomPatch.Fill(mine)
		KingdomPatch.Fill(theirs)
		expect(mine.Land.Chest2.Cells).toBe(Grid.Start("Chest2"))
		local bases = { KingdomPatch.Base(state, "Mine", 0), KingdomPatch.Base(state, "Theirs", 0) }
		local now, largest = 0, 0
		local function send()
			now += 10
			for index, client in { mine, theirs } do
				local patch = KingdomPatch.Diff(bases[index], state, now, index == 1)
				if patch then
					patch = Sim.copy(patch)
					if patch.Land and patch.Land.Chest2 then
						largest = math.max(largest, Sim.bytes(patch.Land.Chest2))
					end
					check(index == 1 or patch.Marks == nil, "marks are nobody else's business")
					KingdomPatch.Apply(client, patch)
				end
				expect(client.Land.Chest2.Cells).toBe(state.Land.Chest2.Cells)
				expect(client.Land.Chest.Cells).toBe(state.Land.Chest.Cells)
				expect(client.Open.Chest2).toBe(state.Open.Chest2)
			end
			expect(mine.Marks and mine.Marks.Chest2).toEqual(state.Marks and state.Marks.Chest2)
		end
		open(state, "Chest2")
		send()
		KingdomSim.Paint(state, "Chest2", box("Chest2", 14, 23, 12, 18), "Floor")
		send()
		check(#mine.Marks.Chest2 == 70, "marked")
		for _ = 1, 30 do
			run(state, 4)
			send()
		end
		check(state.Marks == nil, "all laid")
		KingdomSim.Paint(state, "Chest2", box("Chest2", 23, 23, 12, 18), "Road")
		send()
		KingdomSim.Paint(state, "Chest2", box("Chest2", 14, 15, 12, 13), "Clear")
		send()
		check(largest < 700, `{largest} bytes for the floor at the most`)
		-- A client that showed something else is put right
		mine.Land.Chest2.Cells = Grid.Start("Chest2")
		KingdomPatch.Apply(mine, Sim.copy(KingdomPatch.Ground(state, "Chest2")))
		expect(mine.Land.Chest2.Cells).toBe(state.Land.Chest2.Cells)
	end)

	test("the remote: stairs for good input, nothing at all for bad", function()
		local server = Sim.server()
		local ann, bob = server:join(1), server:join(2)
		Sim.advance(2)
		local state = server.Services.TownService:GetState(1)
		hollow(state, "Chest", 3)
		rich(state)
		local before = Sim.copy(state.Open)
		for index, try in
			{
				{},
				{ 5 },
				{ "Nowhere" },
				{ "Chest" },
				{ "LeftShoulder" },
				{ {} },
				{ true },
				{ 0 / 0 },
				{ "chest2" },
				{ "Chest2\0" },
			}
		do
			server:send("OpenStorey", ann, table.unpack(try))
			expect(state.Open, `try {index}`).toEqual(before)
		end
		expect(#server.Notes + #server.Warnings).toBe(0)
		server:send("OpenStorey", ann, "Chest3")
		expect(server.Notes[1]).toBe("Build the stairs to the floor below it first.")
		server:send("OpenStorey", ann, "Chest2")
		check(state.Open.Chest2, "built")
		server:send("Paint", ann, "Chest2", box("Chest2", 20, 23, 17, 18), "Floor")
		expect(#state.Marks.Chest2).toBe(8)
		server:send("Paint", ann, "Chest2", { Grid.Count("Chest2") + 1 }, "Floor")
		server:send("Carve", ann, "Chest2", "Raise", { Sim.Vector2(22, 17) }, 1)
		expect(#state.Marks.Chest2).toBe(8)
		check(state.Raising == nil, "no ceiling of its own")
		Sim.advance(60)
		for _, player in { ann, bob } do
			local town = server.Clients[player].Towns[1]
			check(town.Open.Chest2, "both see it")
			expect(town.Land.Chest2.Cells).toBe(state.Land.Chest2.Cells)
		end
		expect(letter(state, "Chest2", 20, 17)).toBe(".")
		-- Not in a fight; and it is there again after a visit elsewhere
		server.Services.TownService:BeginBattle(ann)
		hollow(state, "LeftArm", 3)
		state.Open.LeftArm = true
		server:send("OpenStorey", ann, "LeftArm2")
		check(not state.Open.LeftArm2, "not in a fight")
		server.Services.TownService:EndBattle(ann)
		local cells = state.Land.Chest2.Cells
		server:leave(ann)
		Sim.advance(5)
		server:join(1)
		Sim.advance(3)
		expect(server.Services.TownService:GetState(1).Land.Chest2.Cells).toBe(cells)
		expect(#server.Warnings).toBe(0)
		local rule = RemoteConfig.OpenStorey
		expect(rule.Direction).toBe("ToServer")
		check(rule.MaxCalls and rule.WindowSeconds, "and it has a limit")
	end)

	test("boarding and battle know the storeys", function()
		local state = city()
		-- Soldiers find the way down from the third floor to the heart, and arrows fly on a floor
		local field = BoardingSim.Field(state, h.load("Config/BoardingConfig").Ground)
		for _, id in { "Chest2", "Chest3" } do
			check(field.Left[BoardingSim.Node(id, Grid.Cell(id, 18, 13))] ~= nil, `{id}: a way to the heart`)
		end
		check(field.Left[BoardingSim.Node("Skull2", 1)] == nil, "none where nothing is")
		BattleSim.ApplyHit(state, { Courage = 100, MaxCourage = 100 }, 30, "Chest2", false, { X = 0, Y = 0, Z = -1 })
		local hurt = 0
		for _, building in state.Buildings do
			hurt += if building.Health < 1 then 1 else 0
		end
		check(hurt >= 1, "a hit there hurts what stands there")
		-- Upstairs is no hiding place: a hit on the chest finds the houses there as well
		for index = #state.Buildings, 1, -1 do
			if state.Buildings[index].Grid == "Chest" then
				table.remove(state.Buildings, index)
			end
		end
		local hit = BattleSim.ApplyHit(
			state,
			{ Courage = 100, MaxCourage = 100 },
			30,
			"Chest",
			false,
			{ X = 0, Y = 0, Z = -1 }
		)
		check(hit.BuildingId ~= nil, "it takes a house of a floor above")
	end)
end
