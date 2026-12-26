--!nonstrict
-- CAVERNS: on
-- Free digging in a kingdom (CARVING.md): strokes, work over time, ceilings, filling and undo, room for buildings, and how
-- all of it is saved and sent.
return function(h)
	local Carve = h.load("Carve")
	local CarveConfig = h.load("Config/CarveConfig")
	local CityConfig = h.load("Config/CityConfig")
	local Grid = h.load("Grid")
	local Inner = h.load("Inner")
	local KingdomPatch = h.load("KingdomPatch")
	local KingdomSim = h.load("Sim/KingdomSim")
	local MarkCode = h.load("MarkCode")
	local TownConfig = h.load("Config/TownConfig")
	local assertStorable = require("./server_sim").assertStorable
	local expect, test, check = h.expect, h.test, h.check
	local CAVERNS = { "Chest", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Skull" }
	local LOW = "The ceiling must be 3 higher here. Raise it first."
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

	local function vec(...)
		local list = {}
		for index, pair in { ... } do
			list[index] = { X = pair[1], Y = pair[2] }
		end
		return list
	end
	local function dice(seed)
		return function(most)
			seed = (seed * 1103515245 + 12345) % 2 ^ 31
			return math.floor(seed / 2 ^ 31 * most) + 1
		end
	end
	local function fresh(townId)
		local state = KingdomSim.new(townId or 7, "Test")
		for _, id in Grid.Ids do
			state.Open[id] = not Grid.Shape(id).Storey and not Grid.Of(id).Pack -- those open by their stairs (STOREYS.md) and by rock
		end
		return state
	end
	local function run(state, seconds)
		local all = {}
		for _ = 1, seconds / TownConfig.StepSeconds do
			for _, event in KingdomSim.Step(state, CALM, TownConfig.StepSeconds) do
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
	local function rock(state, id)
		return Carve.Rock(id or "Chest", state.Land[id or "Chest"])
	end
	-- Everything about the caverns agrees with everything else
	local function sound(state)
		for _, id in CAVERNS do
			local now = rock(state, id)
			check(Carve.Valid(id, now), "the rock is whole")
			expect(state.Land[id].Cells).toBe(Carve.Cells(id, now, state.Land[id].Cells))
			check(Grid.Valid(id, state.Land[id].Cells), "the cells are whole")
			for _, nook in state.Carving and state.Carving[id] or {} do
				expect(Carve.LevelAt(now, nook)).toBe(0)
			end
			for _, nook in state.Raising and state.Raising[id] or {} do
				check(Carve.LevelAt(now, nook) > 0, "only a ceiling is raised")
			end
			local cells = Carve.CellsOf(id, state.Carving and state.Carving[id] or {})
			expect(table.concat(state.Marks and state.Marks[id] or {}, " ")).toBe(table.concat(cells, " "))
		end
	end
	-- A stroke down from the first cavern into the rock of the chest
	local heart = h.load("Config/GridConfig").Heart
	local X, Y = (heart.Left + heart.Right) / 2, heart.Bottom - 1
	local DOWN = vec({ X, Y }, { X, Y - 9 })

	-- A site of these many cells that is open to the first level only, joined to the heart
	local function hall(state, level)
		local points = vec({ X - 6, Y }, { X - 6, Y - 12 })
		local nooks = {}
		for _, nook in Carve.Stroke("Chest", points, 3) do
			if Carve.LevelAt(rock(state), nook) == 0 then
				table.insert(nooks, nook)
			end
		end
		local land = state.Land.Chest
		land.Rock = Carve.Set(rock(state), nooks, level)
		land.Cells = Carve.Cells("Chest", land.Rock, land.Cells)
		state.MostPeople = 5000
		state.Coins = 1e5
		for good in state.Goods do
			state.Goods[good] = 1e4
		end
	end
	-- Where a building fits the ground but its ceiling is at the first level
	local function lowPlot(state, kind)
		for plot = 1, Grid.Count("Chest") do
			local fits, reason = Grid.Fits(state, "Chest", kind, plot, 0)
			if not fits and reason and string.find(reason, "ceiling") then
				return plot, reason
			end
		end
		return nil
	end

	test("a stroke marks nooks, and people dig them one by one", function()
		local state = fresh()
		local before = rock(state)
		local count, reason = KingdomSim.Carve(state, "Chest", "Dig", DOWN, 1)
		check(count > 20 and reason == nil, `{count} nooks, {reason}`)
		expect(#state.Carving.Chest).toBe(count)
		expect(rock(state)).toBe(before)
		sound(state)
		local marked = table.clone(state.Carving.Chest)
		local events = run(state, 0.5)
		check(#(state.Carving and state.Carving.Chest or {}) > 0, "not all at once")
		sound(state)
		table.move(run(state, 120), 1, 1e4, #events + 1, events)
		expect(state.Carving).toBeNil()
		expect(state.Marks).toBeNil()
		expect(state.Digging).toBeNil()
		sound(state)
		for _, nook in marked do
			check(Carve.LevelAt(rock(state), nook) >= 1, "dug")
		end
		local told, cells = {}, 0
		for _, event in of(events, "Carved", "Dig") do
			for _, nook in event.Nooks do
				check(not told[nook], "each is told once")
				told[nook] = true
			end
		end
		for _, event in of(events, "Painted", "Dig") do
			cells += #event.Cells
		end
		for nook = 1, #before do
			local now = Carve.LevelAt(rock(state), nook)
			expect(told[nook] == true).toBe(now ~= Carve.LevelAt(before, nook))
		end
		expect(state.Totals.Dug).toBe(cells)
	end)

	test("partly open cells stay rock for everything that goes by cells, and give nothing yet", function()
		local state = fresh()
		local cell
		for try = 1, Grid.Count("Chest") do
			local ok = Grid.CanPaint(state, "Chest", try, "Dig")
			if ok and Inner.SpotAt(7, "Chest", try) == nil then
				cell = try
				break
			end
		end
		local a, b, c, d = Carve.NooksOf("Chest", cell)
		local touching
		for _, nook in { a, b, c, d } do
			local x, y = Carve.Middle("Chest", nook)
			local other = fresh()
			local land = other.Land.Chest
			KingdomSim.Carve(other, "Chest", "Dig", vec({ x, y }), 1)
			other.Carving.Chest = { nook }
			run(other, 5)
			if land.Rock and Carve.LevelAt(land.Rock, nook) == 1 then
				touching = other
				break
			end
		end
		check(touching ~= nil, "one of its nooks touches open ground")
		expect(string.sub(touching.Land.Chest.Cells, cell, cell)).toBe("0")
		expect(string.sub(touching.Land.Chest.Found, cell, cell)).toBe("0")
		expect(touching.Totals.Dug).toBe(0)
	end)

	test("raising goes up by one level for each stroke, and stops at the highest", function()
		local state = fresh()
		local spot = vec({ X + 0.25, Y - 0.25 })
		local nook = Carve.NookAt("Chest", X + 0.25, Y - 0.25)
		expect(Carve.LevelAt(rock(state), nook)).toBe(2)
		for level = 3, 4 do
			local count = KingdomSim.Carve(state, "Chest", "Raise", spot, 1)
			check(count > 0, "marked")
			expect((KingdomSim.Carve(state, "Chest", "Raise", spot, 1))).toBe(0)
			local events = run(state, 60)
			expect(Carve.LevelAt(rock(state), nook)).toBe(level)
			check(#of(events, "Carved", "Raise") > 0, "told")
			sound(state)
		end
		local count, reason = KingdomSim.Carve(state, "Chest", "Raise", spot, 1)
		expect(count).toBe(0)
		check(string.find(reason, "as high"), reason)
		count, reason = KingdomSim.Carve(state, "Chest", "Raise", vec({ 1, 1 }), 1)
		expect(count).toBe(0)
		check(string.find(reason, "Dig there"), reason)
	end)

	test("Fill brings the rock back, but not under roads, beside buildings, at the heart and in the ways", function()
		local state = fresh()
		KingdomSim.Carve(state, "Chest", "Dig", DOWN, 2)
		run(state, 200)
		local whole = rock(state)
		local count = KingdomSim.Carve(state, "Chest", "Fill", vec({ X, Y - 8 }), 2)
		check(count > 0, "filled")
		check(rock(state) ~= whole, "rock again")
		sound(state)
		-- A road and a building on the way keep their ground
		local road = Grid.Cell("Chest", math.floor(X) + 1, math.floor(Y - 3))
		expect((KingdomSim.Paint(state, "Chest", { road }, "Road"))).toBe(1)
		local none, reason =
			KingdomSim.Carve(state, "Chest", "Fill", vec({ math.floor(X) + 0.5, math.floor(Y - 3) - 0.5 }), 1)
		check(Carve.CeilingAt("Chest", rock(state), road) > 0, `the road stays: {none} {reason}`)
		local middle = vec({ (heart.Left + heart.Right) / 2 - 0.5, (heart.Bottom + heart.Top) / 2 - 0.5 })
		none, reason = KingdomSim.Carve(state, "Chest", "Fill", middle, 1)
		expect(none).toBe(0)
		check(string.find(reason, "heart"), reason)
		sound(state)
	end)

	test("a stroke of rock never closes a street, and a raised ceiling takes its time also at the start", function()
		local state = fresh()
		local middle = (heart.Bottom + heart.Top) / 2
		KingdomSim.Carve(state, "Chest", "Dig", vec({ heart.Left - 2, middle }, { heart.Left - 14, middle }), 2)
		run(state, 300)
		local far = Grid.Cell("Chest", heart.Left - 13, math.floor(middle))
		check(string.byte(state.Land.Chest.Cells, far) ~= 48, "a tunnel to the side")
		-- A street in it is somebody's way: rock comes up to it from both sides and never onto it
		for column = heart.Left - 13, heart.Left - 1 do
			check(
				KingdomSim.Paint(state, "Chest", { Grid.Cell("Chest", column, math.floor(middle)) }, "Road") == 1,
				"a road"
			)
		end
		KingdomSim.Carve(state, "Chest", "Fill", vec({ heart.Left - 8, middle - 4 }, { heart.Left - 8, middle + 4 }), 2)
		for column = heart.Left - 13, heart.Left - 1 do
			local cell = Grid.Cell("Chest", column, math.floor(middle))
			expect(string.sub(state.Land.Chest.Cells, cell, cell)).toBe("r")
		end
		sound(state)
		-- The end of it is nobody's way
		check(KingdomSim.Carve(state, "Chest", "Fill", vec({ heart.Left - 14, middle }), 2) > 0, "a dead end fills")
		sound(state)

		local new = fresh()
		check(KingdomSim.Carve(new, "Chest", "Raise", vec({ heart.Left - 2, middle }), 2) > 0, "marked")
		run(new, 5)
		check(new.Raising ~= nil, "not done in five seconds")
	end)

	test("nothing is filled under or right beside a building", function()
		local state = fresh()
		hall(state, 2)
		local plot
		for try = 1, Grid.Count("Chest") do
			if KingdomSim.CanBuild(state, "House", "Chest", try, 0) then
				plot = try
				break
			end
		end
		check(KingdomSim.Build(state, "House", "Chest", plot, 0), "built")
		local column, row = Grid.At("Chest", plot)
		local count = KingdomSim.Carve(state, "Chest", "Fill", vec({ column - 0.5, row - 0.5 }), 1)
		expect(count).toBe(0)
		KingdomSim.Carve(state, "Chest", "Fill", vec({ column - 4, row }, { column + 4, row }), 3)
		sound(state)
		for _, cell in Grid.Footprint("Chest", "House", plot, 0) do
			check(Carve.CeilingAt("Chest", rock(state), cell) > 0, "its ground is there")
		end
		expect(#state.Buildings).toBe(1)
	end)

	test("Unmark and Undo", function()
		local state = fresh()
		local before = rock(state)
		local none, reason = KingdomSim.Carve(state, "Chest", "Undo", {}, 1)
		expect(none).toBe(0)
		check(reason ~= nil, "says so")
		local count = KingdomSim.Carve(state, "Chest", "Dig", DOWN, 1)
		expect((KingdomSim.Carve(state, "Chest", "Undo", {}, 1))).toBe(count)
		expect(state.Carving).toBeNil()
		KingdomSim.Carve(state, "Chest", "Dig", DOWN, 1)
		local gone = KingdomSim.Carve(state, "Chest", "Unmark", DOWN, 1)
		expect(gone).toBe(count)
		expect((KingdomSim.Carve(state, "Chest", "Undo", {}, 1))).toBe(count)
		expect(#state.Carving.Chest).toBe(count)
		-- What is dug already becomes rock again
		run(state, 200)
		check(rock(state) ~= before, "dug")
		KingdomSim.Carve(state, "Chest", "Undo", {}, 1)
		sound(state)
		for _, nook in Carve.Stroke("Chest", DOWN, 1) do
			local held = Carve.LevelAt(rock(state), nook) > 0 and Carve.LevelAt(before, nook) == 0
			check(not held, "rock again")
		end
		for _ = 1, CarveConfig.UndoStrokes + 5 do
			KingdomSim.Carve(state, "Chest", "Undo", {}, 1)
		end
		sound(state)
	end)

	test("no more marks than there may be, and nonsense does nothing", function()
		local state = fresh()
		local reason
		for row = 2, 46, 3 do
			local _, why = KingdomSim.Carve(state, "Chest", "Dig", vec({ 0, row }, { 44, row }), 3)
			reason = reason or why
		end
		check(reason and string.find(reason, "plenty"), "says that it is enough")
		expect(#state.Carving.Chest).toBe(CarveConfig.MostMarks)
		state = fresh()
		expect((KingdomSim.Carve(state, "LeftShoulder", "Dig", DOWN, 1))).toBe(0)
		expect((KingdomSim.Carve(state, "Chest", "Explode", DOWN, 1))).toBe(0)
		expect((KingdomSim.Carve(state, "Chest", "Dig", DOWN, 9))).toBe(0)
		expect((KingdomSim.Carve(state, "Chest", "Dig", {}, 1))).toBe(0)
		state.Open.Skull = nil
		local count, why = KingdomSim.Carve(state, "Skull", "Dig", vec({ 5, 5 }, { 20, 20 }), 2)
		expect(count).toBe(0)
		check(why and string.find(why, "opens when"), "closed")
	end)

	test("an old chamber opens whole at its level with the first nook", function()
		local seen = 0
		for townId = 1, 12 do
			for cell = 1, Grid.Count("Chest") do
				local spot = Inner.SpotAt(townId, "Chest", cell)
				if spot == nil or spot.Id ~= "OldChamber" or seen >= 3 then
					continue
				end
				local state = fresh(townId)
				local column, row = Grid.At("Chest", spot.Cells[1])
				KingdomSim.Carve(state, "Chest", "Dig", vec({ X, Y }, { column - 0.5, row - 0.5 }), 1)
				local events = run(state, 900)
				if #of(events, "Found", spot.Id) == 0 then
					break
				end
				sound(state)
				expect(#of(events, "Found", spot.Id)).toBe(1)
				local opened = 0
				for _, one in spot.Cells do
					opened += if Carve.CeilingAt("Chest", rock(state), one) >= CarveConfig.Chamber then 1 else 0
				end
				if opened == #spot.Cells then
					seen += 1
				end
				break
			end
		end
		check(seen >= 1, `{seen} chambers`)
	end)

	test("away: what was marked is dug, no more than the time allows", function()
		local state = fresh()
		KingdomSim.Carve(state, "Chest", "Dig", DOWN, 3)
		run(state, 1)
		local left = #state.Carving.Chest
		local back = KingdomSim.Import(KingdomSim.Export(state), 7, "Test")
		KingdomSim.Away(back, 5)
		check(#(back.Carving and back.Carving.Chest or {}) < left, "some")
		KingdomSim.Away(back, 86400)
		expect(back.Carving).toBeNil()
		sound(back)
	end)

	-- Room ---------------------------------------------------------------------------------------------------------------

	test("CarveConfig.Tall follows from the heights of the models", function()
		local highest = {}
		for _, group in h.load("Config/CityMeshes/Types").Buildings do
			for _, asset in h.load(`Config/CityMeshes/{group}`) do
				local top = 0
				for _, piece in asset.Pieces do
					top = math.max(top, piece.At.Y + piece.Size.Y / 2)
				end
				for _, smoke in asset.Smoke do
					top = math.max(top, smoke.Y)
				end
				local levels = highest[asset.Kind] or {}
				highest[asset.Kind] = levels
				levels[asset.Level] = math.max(levels[asset.Level] or 0, top)
			end
		end
		for kind, config in CityConfig do
			if config.Place == "Deck" then
				expect(CarveConfig.Tall[kind]).toBeNil()
				continue
			end
			local top = 0
			for level = 1, if kind == "House" then 4 else config.MaxLevel or 1 do
				top = math.max(top, highest[kind] and highest[kind][level] or 0)
				local needed = 1
				while CarveConfig.Ceilings[needed] < top + CarveConfig.Air do
					needed += 1
				end
				check(
					Carve.Tall(kind, level) == needed,
					`{kind} {level} is {top} high: it needs {needed}, not {Carve.Tall(kind, level)}`
				)
			end
		end
		for kind in CarveConfig.Tall do
			check(CityConfig[kind] ~= nil, kind)
		end
	end)

	test("a tall building is refused under a low ceiling with the number, and stands once it is raised", function()
		local state = fresh()
		hall(state, 1)
		check(lowPlot(state, "House") == nil, "a hut fits")
		local plot, reason = lowPlot(state, "Tavern")
		expect(plot).toBeNil()
		plot, reason = lowPlot(state, "School")
		expect(reason).toBe(LOW)
		local built, why = KingdomSim.Build(state, "School", "Chest", plot, 0)
		check(not built)
		expect(why).toBe(LOW)
		local b, planned, no = KingdomSim.Plan(state, "School", "Chest", { plot }, 0, false)
		expect(b + planned).toBe(0)
		expect(no).toBe(LOW)
		local column, row = Grid.At("Chest", plot)
		check(KingdomSim.Carve(state, "Chest", "Raise", vec({ column - 0.5, row - 0.5 }), 3) > 0, "marked")
		run(state, 200)
		built, why = KingdomSim.Build(state, "School", "Chest", plot, 0)
		check(built, why)
	end)

	test("a finer building needs its room to rise and to move", function()
		local state = fresh()
		hall(state, 1)
		local plot
		for try = 1, Grid.Count("Chest") do
			if KingdomSim.CanBuild(state, "Storehouse", "Chest", try, 0) then
				plot = try
				break
			end
		end
		check(KingdomSim.Build(state, "Storehouse", "Chest", plot, 0), "built")
		local store = state.Buildings[1]
		store.Progress = 1
		local can, reason = KingdomSim.CanRise(state, store.Id)
		check(not can)
		expect(reason).toBe(LOW)
		store.Level = 2 -- it stands there by some older rule; moved, it needs the room
		local moved, why
		for try = 1, Grid.Count("Chest") do
			moved, why = KingdomSim.CanMove(state, store.Id, "Chest", try, 0)
			if why == LOW then
				break
			end
		end
		expect(why).toBe(LOW)
		local back = KingdomSim.Import(KingdomSim.Export(state), 7, "Test")
		expect(#back.Buildings).toBe(1)
		expect(back.Buildings[1].Level).toBe(2)
		local under = Grid.Footprint("Chest", "Storehouse", plot, 0)
		expect(Carve.Lowest("Chest", rock(back), under)).toBe(2)
	end)

	test("a house that is ready waits under a low ceiling, says so once, and asks when it is raised", function()
		local state = fresh()
		hall(state, 1)
		local plot
		for try = 1, Grid.Count("Chest") do
			local fits = KingdomSim.CanBuild(state, "House", "Chest", try, 0)
			if fits and Carve.Lowest("Chest", rock(state), Grid.Footprint("Chest", "House", try, 0)) == 1 then
				plot = try
				break
			end
		end
		check(KingdomSim.Build(state, "House", "Chest", plot, 0), "built")
		local house = state.Buildings[1]
		house.Progress, house.Level, house.Rise = 1, 2, 1
		local events = run(state, 3)
		expect(#of(events, "LowRoof")).toBe(1)
		local low = of(events, "LowRoof")[1]
		expect(low.Building).toBe(house.Id)
		expect(low.Grid).toBe("Chest")
		expect(low.Plot).toBe(plot)
		expect(low.Level).toBe(2)
		expect(#of(events, "WantsRise")).toBe(0)
		check(house.Rise < 1 and house.Rise > 0.9, "it waits")
		local under = Grid.Footprint("Chest", "House", plot, 0)
		state.Land.Chest.Rock = Carve.Lift("Chest", rock(state), under, 2)
		house.Rise = 1
		local can, reason = KingdomSim.CanRise(state, house.Id)
		check(can or not string.find(reason, "ceiling"), reason)
		events = run(state, 1)
		expect(#of(events, "LowRoof")).toBe(0)
		expect(house.Rise).toBe(1)
	end)

	-- Saving --------------------------------------------------------------------------------------------------------------

	local function busy(seed)
		local state = fresh()
		local roll = dice(seed)
		for _ = 1, 12 do
			local id = CAVERNS[roll(#CAVERNS)]
			local shape = Grid.Shape(id)
			local x, y = roll(shape.Columns), roll(shape.Rows)
			local points = { { X = x, Y = y }, { X = roll(shape.Columns), Y = roll(shape.Rows) } }
			KingdomSim.Carve(state, id, ({ "Dig", "Raise", "Fill" })[roll(3)], points, roll(3))
			run(state, 4)
		end
		return state
	end

	test("a save keeps rock, ceilings and marks in their order", function()
		for seed = 1, 4 do
			local state = busy(seed)
			local saved = KingdomSim.Export(state)
			assertStorable(saved)
			local back = KingdomSim.Import(saved, 7, "Test")
			sound(back)
			for _, id in CAVERNS do
				expect(rock(back, id)).toBe(rock(state, id))
				expect(back.Land[id].Found).toBe(state.Land[id].Found)
				for _, key in { "Carving", "Raising" } do
					local is = table.concat(back[key] and back[key][id] or {}, " ")
					expect(is).toBe(table.concat(state[key] and state[key][id] or {}, " "))
				end
			end
		end
	end)

	test("a save from before is dug as its cells say, at the second level, and its marks are marks", function()
		local state = busy(9)
		local saved = KingdomSim.Export(state)
		saved.State.Carving, saved.State.Raising = nil, nil
		for _, land in saved.State.Land do
			land.Rock = nil
		end
		local marked = {}
		for cell = 1, Grid.Count("Chest") do
			if #marked < 5 and string.sub(state.Land.Chest.Cells, cell, cell) == "0" then
				table.insert(marked, cell)
			end
		end
		saved.State.Marks.Chest = MarkCode.Write(marked)
		local back = KingdomSim.Import(saved, 7, "Test")
		sound(back)
		for _, id in CAVERNS do
			expect(back.Land[id].Cells).toBe(state.Land[id].Cells)
			expect(rock(back, id)).toBe(Carve.FromCells(id, state.Land[id].Cells, 2))
		end
		expect(table.concat(back.Marks.Chest, " ")).toBe(table.concat(marked, " "))
		expect(#back.Carving.Chest).toBe(20)
	end)

	test("damaged saves load", function()
		local roll = dice(77)
		local whole = KingdomSim.Export(busy(5))
		local bad = { 0, true, "", "zzz", "a99999999", "e", {}, { 1, 2 }, string.rep("b", 9000), "\255\254", -1 / 0 }
		for round = 1, 60 do
			local saved = KingdomSim.Export(KingdomSim.Import(whole, 7, "Test"))
			for _ = 1, 3 do
				local id = CAVERNS[roll(#CAVERNS)]
				local value = bad[roll(#bad)]
				local where = roll(5)
				if where == 1 then
					saved.State.Land[id].Rock = value
				elseif where == 2 then
					saved.State.Carving = if roll(2) == 1 then value else { [id] = value }
				elseif where == 3 then
					saved.State.Raising = if roll(2) == 1 then value else { [id] = value }
				elseif where == 4 then
					saved.State.Land[id].Cells = value
				else
					-- A piece of the text is lost or changed
					local text = tostring(saved.State.Land[id].Rock)
					local at = roll(math.max(1, #text))
					saved.State.Land[id].Rock = string.sub(text, 1, at - 1) .. "c" .. string.sub(text, at + roll(3))
				end
			end
			local back = KingdomSim.Import(saved, 7, "Test")
			check(back ~= nil, `round {round}`)
			sound(back)
			run(back, 1)
		end
	end)

	test("how big a save of a wholly dug golem is", function()
		local state = fresh()
		local plain = 0
		for _, id in CAVERNS do
			local now, nooks = rock(state, id), {}
			for nook = 1, #now do
				if string.byte(now, nook) == 48 then
					table.insert(nooks, nook)
				end
			end
			state.Land[id].Rock = Carve.Set(now, nooks, 1)
			state.Land[id].Cells = Carve.Cells(id, state.Land[id].Rock, state.Land[id].Cells)
		end
		local ragged, worst = 0, 0
		local roll = dice(5)
		for _, land in KingdomSim.Export(state).State.Land do
			plain += #(land.Rock or "")
		end
		for _, id in CAVERNS do
			local now = Carve.Start(id)
			local shape = Grid.Shape(id)
			for _ = 1, 40 do
				local points = vec({ roll(shape.Columns), roll(shape.Rows) }, { roll(shape.Columns), roll(shape.Rows) })
				now = Carve.Set(now, Carve.Stroke(id, points, roll(3)), roll(4))
			end
			ragged += #Carve.Pack(now)
			local any = {}
			for nook = 1, #now do
				any[nook] = tostring(roll(5) - 1)
			end
			worst += #Carve.Pack(table.concat(any))
		end
		print(
			`  Rock of all six: dug whole {plain} letters, 40 strokes of all heights in each {ragged}, at random {worst}`
		)
		check(plain < 2000 and ragged < 40000, "small")
	end)

	-- Sending ---------------------------------------------------------------------------------------------------------------

	test("patches keep both kinds of clients right, for little", function()
		for seed = 1, 3 do
			local state = fresh()
			local mine = h.load("KingdomPatch") and KingdomSim.Import(KingdomSim.Export(state), 7, "Test")
			local theirs = KingdomSim.Import(KingdomSim.Export(state), 7, "Test")
			local bases = { Mine = KingdomPatch.Base(state, "Mine", 0), Theirs = KingdomPatch.Base(state, "Theirs", 0) }
			local roll = dice(seed)
			local now, letters, changed = 0, 0, 0
			local function size(value)
				if type(value) ~= "table" then
					return #tostring(value)
				end
				local sum = 0
				for key, item in value do
					sum += #tostring(key) + size(item)
				end
				return sum
			end
			local before = rock(state)
			for _ = 1, 40 do
				local x, y = X + roll(24) - 12, Y + roll(20) - 14
				local points = { { X = x, Y = y }, { X = X, Y = Y } }
				local tool = ({ "Dig", "Dig", "Raise", "Fill", "Unmark", "Undo" })[roll(6)]
				KingdomSim.Carve(state, "Chest", tool, points, roll(2))
				run(state, 1)
				now += 2
				for view, client in { Mine = mine, Theirs = theirs } do
					local patch = KingdomPatch.Diff(bases[view], state, now, true)
					if patch then
						if view == "Theirs" then
							check(
								patch.Carving == nil and patch.Raising == nil and patch.Marks == nil,
								"marks are private"
							)
						else
							letters += size(patch.Land or {}) + size(patch.Carving or {}) + size(patch.Raising or {})
						end
						KingdomPatch.Apply(client, table.clone(patch))
					end
					expect(rock(client)).toBe(rock(state))
					expect(client.Land.Chest.Cells).toBe(state.Land.Chest.Cells)
				end
				for _, key in { "Carving", "Raising", "Marks" } do
					local is = table.concat(mine[key] and mine[key].Chest or {}, " ")
					expect(is).toBe(table.concat(state[key] and state[key].Chest or {}, " "))
				end
				for nook = 1, #before do
					changed += if string.byte(before, nook) ~= string.byte(rock(state), nook) then 1 else 0
				end
				before = rock(state)
			end
			print(`  {letters} letters for 40 strokes, {changed} nooks changed`)
			check(letters < 40 * 300, `{letters} letters for {changed} nooks`)
			-- A whole state and the ground put back read the same
			local whole = KingdomPatch.Whole(state)
			expect(rock(whole)).toBe(rock(state))
			check(#whole.Land.Chest.Rock < 4000, "packed")
			check(state.Land.Chest.Rock ~= whole.Land.Chest.Rock, "the state itself is untouched")
			KingdomPatch.Apply(mine, KingdomPatch.Ground(state, "Chest"))
			expect(rock(mine)).toBe(rock(state))
		end
	end)
end
