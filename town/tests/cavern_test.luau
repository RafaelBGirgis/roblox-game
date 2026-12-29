--!nonstrict
-- CAVERNS: on
-- The six caves as caverns (CAVERNS.md): wide floors seen from above with rock in them. Runs with GridConfig.Caverns on.
return function(h)
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local CityConfig = h.load("Config/CityConfig")
	local Inner = h.load("Inner")
	local InnerConfig = h.load("Config/InnerConfig")
	local KingdomSim = h.load("Sim/KingdomSim")
	local TownConfig = h.load("Config/TownConfig")
	local DIG = TownConfig.Kingdom.Digging
	local DT = TownConfig.StepSeconds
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
	local test, check = h.test, h.check

	-- Two values that must be the same
	local function expect(actual, expected)
		check(actual == expected, `expected {expected}, got {actual}`)
	end

	local CAVERNS = { "Chest", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Skull" }
	local DECKS = { "LeftShoulder", "RightShoulder", "Back", "Crown" }

	local function fresh()
		local open = {}
		for _, id in Grid.Ids do
			open[id] = true
		end
		return { TownId = 7, Land = Grid.NewLand(), Open = open, Buildings = {}, NextId = 1 }
	end

	local function put(state, id, column, row, character)
		local land = state.Land[id]
		land.Cells = Grid.Set(land.Cells, Grid.Cell(id, column, row), character)
	end

	local function fill(state, id, left, right, bottom, top, character)
		for row = bottom, top do
			for column = left, right do
				put(state, id, column, row, character)
			end
		end
	end

	local function add(state, id, kind, column, row, turn)
		local building = {
			Id = state.NextId,
			Kind = kind,
			Grid = id,
			Plot = Grid.Cell(id, column, row),
			Turn = turn or 0,
			Level = 1,
			Health = 1,
			Progress = 1,
			Work = 0,
		}
		state.NextId += 1
		table.insert(state.Buildings, building)
		return building
	end

	local function refused(word, ok, reason)
		check(not ok and reason and string.find(reason, word, 1, true), `{ok} {reason}, wanted {word}`)
	end

	-- Grid.CellAt reads X, Y and Z, whatever holds them
	local function vector(x, y, z)
		return { X = x, Y = y, Z = z }
	end

	local function at(id, cell)
		return string.sub(Grid.Start(id), cell, cell)
	end

	test("the switch is on, and the six caves are caverns of the sizes of the contract", function()
		check(GridConfig.Caverns == true, "this file runs with the switch on")
		local sizes = {
			Chest = { 48, 44 },
			LeftArm = { 22, 36 },
			RightArm = { 22, 36 },
			LeftLeg = { 22, 36 },
			RightLeg = { 22, 36 },
			Skull = { 32, 30 },
		}
		local all = 0
		for _, id in CAVERNS do
			local config, shape = Grid.Of(id), Grid.Shape(id)
			expect(config.Kind, "Cavern")
			expect(config.Columns, sizes[id][1])
			expect(config.Rows, sizes[id][2])
			check(shape.Deck and shape.Cavern, `{id} behaves as a deck and is a cavern`)
			expect(shape.Columns * shape.Rows, shape.Count)
			expect(Grid.Count(id), sizes[id][1] * sizes[id][2])
			expect(config.Sun + config.Rain + config.Wind, 0)
			check(config.Quake > 0, "it still quakes in there")
			all += Grid.Count(id)
		end
		expect(all, 6240)
		for _, id in DECKS do
			local shape = Grid.Shape(id)
			expect(Grid.Of(id).Kind, "Deck")
			check(shape.Deck and not shape.Cavern, `{id} is a deck`)
		end
		-- What shows on the body is still known
		for _, id in CAVERNS do
			check(GridConfig.Caves[id].Kind == "Cave", id)
			local low, high = Grid.Room(id)
			check(high.X - low.X < 2 and high.Y - low.Y < 2, `the mouth of {id} is as small as the cave was`)
		end
	end)

	test("the decks are what they were", function()
		expect(Grid.Count("LeftShoulder"), 30 * 34)
		expect(Grid.Count("Back"), 42 * 14)
		local street = 0
		for cell = 1, Grid.Count("LeftShoulder") do
			street += if at("LeftShoulder", cell) == "r" then 1 else 0
		end
		expect(street, 11) -- ten cells of street and the way to the arm
		check(Grid.IsWay("LeftShoulder", Grid.Cell("LeftShoulder", 25, 18)), "the way into the chest")
		check(Grid.IsWay("LeftShoulder", Grid.Cell("LeftShoulder", 4, 18)), "the way into the arm")
		check(Grid.IsWay("Crown", Grid.Cell("Crown", 18, 28)), "the way into the skull")
		check(Grid.IsWay("Back", Grid.Cell("Back", 22, 8)), "the way into the chest")
	end)

	test("the heart is a hollow of 8 x 8 in the middle of the chest", function()
		local heart = GridConfig.Heart
		expect(heart.Grid, "Chest")
		expect(heart.Right - heart.Left + 1, 8)
		expect(heart.Top - heart.Bottom + 1, 8)
		expect(heart.Left - 1, 48 - heart.Right)
		expect(heart.Bottom - 1, 44 - heart.Top)
		local count = 0
		for cell = 1, Grid.Count("Chest") do
			if Grid.IsHeart("Chest", cell) then
				count += 1
				expect(at("Chest", cell), ".")
			end
		end
		expect(count, 64)
	end)

	test("a new chest: a round cavern around the heart and a road to the mouth; the others are rock", function()
		local start = Grid.Start("Chest")
		local open, roads, least, most = 0, 0, 99, 0
		for cell = 1, Grid.Count("Chest") do
			local now = string.sub(start, cell, cell)
			check(now == "0" or now == "." or now == "r", `{now} in a new chest`)
			if now == "." then
				open += 1
				local column, row = Grid.At("Chest", cell)
				least, most = math.min(least, column), math.max(most, column)
				check(math.abs(row - 22.5) <= 6.5, `row {row} is open`)
			elseif now == "r" then
				roads += 1
			end
		end
		check(open >= 100 and open <= 160, `{open} cells of floor`)
		expect(most - least + 1, 12) -- 9 to 13 across: the hollow and a ring around it
		-- The road: from the mouth in the middle of the front edge to the hollow, and the other doors
		for row = 1, 18 do
			expect(at("Chest", Grid.Cell("Chest", 24, row)), "r")
		end
		expect(roads, 18 + 5)
		local mouth = Grid.WayTo("Chest", Grid.Cell("Chest", 24, 1))
		check(mouth and mouth.Grid == "LeftShoulder", "the mouth leads to the left shoulder")
		for _, id in { "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Skull" } do
			local ways = 0
			for cell = 1, Grid.Count(id) do
				local now = at(id, cell)
				if Grid.IsWay(id, cell) then
					ways += 1
					expect(now, "r")
				else
					expect(now, "0")
				end
			end
			expect(ways, if id == "Skull" then 2 else 1)
		end
	end)

	test("every cavern has its mouth on the front edge and the neighbours of the caves", function()
		local mouths = { Chest = 24, LeftArm = 11, RightArm = 11, LeftLeg = 11, RightLeg = 11, Skull = 16 }
		local towards = {
			Chest = "LeftShoulder",
			LeftArm = "LeftShoulder",
			RightArm = "RightShoulder",
			LeftLeg = "Chest",
			RightLeg = "Chest",
			Skull = "Chest",
		}
		for id, column in mouths do
			local way = Grid.WayTo(id, Grid.Cell(id, column, 1))
			check(way and way.Grid == towards[id], `the mouth of {id} leads to {way and way.Grid}`)
			local back = Grid.WayTo(way.Grid, way.Cell)
			check(back.Grid == id and back.Cell == Grid.Cell(id, column, 1), "and back")
		end
		local joined = {}
		for _, way in GridConfig.Ways do
			joined[way.A .. "-" .. way.B] = true
			check(
				Grid.Within(way.A, way.ColumnA, way.RowA) and Grid.Within(way.B, way.ColumnB, way.RowB),
				"in the grid"
			)
		end
		for _, pair in
			{
				"Chest-LeftShoulder",
				"Chest-RightShoulder",
				"LeftShoulder-LeftArm",
				"RightShoulder-RightArm",
				"Chest-Back",
				"Chest-LeftLeg",
				"Chest-RightLeg",
				"Chest-Skull",
				"Skull-Crown",
			}
		do
			check(joined[pair], pair)
		end
		local plain, stairs = 0, 0
		for _, way in GridConfig.Ways do
			if way.Stairs then
				stairs += 1
				check(Grid.Of(way.B).Kind == "Storey", way.B)
			else
				plain += 1
			end
		end
		expect(plain, 9)
		expect(stairs, 7) -- up to the storeys (STOREYS.md)
		-- The chest's other doors: one in each side, the legs at the back corners, stairs to the skull at the back
		local doors = {}
		for cell = 1, Grid.Count("Chest") do
			local way = Grid.WayTo("Chest", cell)
			if way then
				local column, row = Grid.At("Chest", cell)
				doors[way.Grid] = { column, row }
			end
		end
		expect(doors.RightShoulder[1], 48)
		expect(doors.Back[1], 1)
		expect(doors.LeftLeg[2], 44)
		expect(doors.RightLeg[2], 44)
		check(doors.LeftLeg[1] <= 3 and doors.RightLeg[1] >= 46, "legs at the back corners")
		expect(doors.Skull[2], 44)
	end)

	test("Valid: rock, floor, road and pool; ways are roads and the heart is open", function()
		for _, id in Grid.Ids do
			check(Grid.Valid(id, Grid.Start(id)), `the start of {id} is valid`)
		end
		local start = Grid.Start("Chest")
		local rock = Grid.Cell("Chest", 3, 3)
		check(Grid.Valid("Chest", Grid.Set(start, rock, ".")), "dug")
		check(Grid.Valid("Chest", Grid.Set(start, rock, "r")), "a road")
		check(Grid.Valid("Chest", Grid.Set(start, rock, "w")), "a pool")
		check(not Grid.Valid("Chest", Grid.Set(start, rock, "#")), "no kingdom wall in a cavern")
		check(not Grid.Valid("Chest", Grid.Set(start, rock, "1")), "no cave cells")
		check(not Grid.Valid("Chest", Grid.Set(start, rock, "2")), "no cave floors")
		check(not Grid.Valid("Chest", Grid.Set(start, Grid.Cell("Chest", 24, 1), ".")), "a way is a road")
		check(not Grid.Valid("Chest", Grid.Set(start, Grid.Cell("Chest", 24, 22), "0")), "the heart is open")
		check(not Grid.Valid("Chest", Grid.Set(start, Grid.Cell("Chest", 24, 22), "r")), "the heart is plain floor")
		check(not Grid.Valid("Chest", string.rep("0", 40 * 40)), "a cave's cells are no cavern")
		check(not Grid.Valid("Chest", string.sub(start, 2)), "too short")
		check(not Grid.Valid("LeftShoulder", Grid.Set(Grid.Start("LeftShoulder"), 5, "0")), "no rock on a deck")
		check(Grid.IsDug(start, Grid.Cell("Chest", 24, 22)), "the hollow is dug")
		check(Grid.IsDug(start, Grid.Cell("Chest", 24, 5)), "a road is dug")
		check(not Grid.IsDug(start, rock), "rock is not")
	end)

	test("Place: a flat floor around the cavern's own middle, and CellAt is its inverse", function()
		local cell = GridConfig.Cell
		for _, id in CAVERNS do
			local shape = Grid.Shape(id)
			local sumX, sumZ = 0, 0
			for index = 1, shape.Count do
				local place = Grid.Place(id, index)
				expect(place.Y, 0)
				sumX += place.X
				sumZ += place.Z
				expect(Grid.CellAt(id, place), index)
			end
			check(math.abs(sumX) < 1e-6 and math.abs(sumZ) < 1e-6, `{id} lies around its middle`)
			local first, last = Grid.Place(id, 1), Grid.Place(id, shape.Count)
			check(first.X < 0 and first.Z < 0, "cell 1 is at the left of the front (-Z)")
			check(math.abs(last.X - first.X - (shape.Columns - 1) * cell) < 1e-9, "columns along X")
			check(math.abs(last.Z - first.Z - (shape.Rows - 1) * cell) < 1e-9, "rows along Z")
			-- Anywhere in the cell, at any height; nothing beyond the edge
			local middle = Grid.Place(id, Grid.Cell(id, 5, 7))
			expect(Grid.CellAt(id, vector(middle.X + cell * 0.49, 3, middle.Z - cell * 0.49)), Grid.Cell(id, 5, 7))
			expect(Grid.CellAt(id, vector(first.X - cell * 0.51, 0, first.Z)), nil)
			expect(Grid.CellAt(id, vector(last.X, 0, last.Z + cell * 0.51)), nil)
			expect(Grid.Rise(id, 5, 7), 0)
		end
		-- Doors as on a deck
		expect(Grid.Facing("Chest", 0).Z, -1)
		expect(Grid.Facing("Chest", 1).X, -1)
		expect(Grid.Facing("Chest", 2).Z, 1)
		expect(Grid.Facing("Skull", 3).X, 1)
	end)

	test("Fits: by the rules of a deck, never on rock, never under the open sky", function()
		local state = fresh()
		fill(state, "Chest", 8, 16, 4, 12, ".")
		local plot = Grid.Cell("Chest", 12, 8)
		check(Grid.Fits(state, "Chest", "House", plot, 0), "a house on open floor")
		for turn = 1, 3 do
			check(Grid.Fits(state, "Chest", "House", plot, turn), `turned {turn}`)
		end
		expect(#Grid.Footprint("Chest", "House", plot, 0), 9)
		-- Its ground is W x D cells, its door before the front row
		local front = Grid.Front("Chest", "House", plot, 0)
		expect(#front, 3)
		expect(select(2, Grid.At("Chest", front[1])), 6)
		refused("Dig", Grid.Fits(state, "Chest", "House", Grid.Cell("Chest", 8, 8), 0))
		refused("Dig", Grid.Fits(state, "Chest", "House", Grid.Cell("Chest", 30, 35), 0))
		put(state, "Chest", 12, 9, "0")
		refused("Dig", Grid.Fits(state, "Chest", "House", plot, 0))
		put(state, "Chest", 12, 9, "r")
		refused("road", Grid.Fits(state, "Chest", "House", plot, 0))
		put(state, "Chest", 12, 9, "w")
		refused("wet", Grid.Fits(state, "Chest", "House", plot, 0))
		put(state, "Chest", 12, 9, ".")
		check(Grid.Fits(state, "Chest", "House", plot, 0), "free again")
		-- What a building needs
		for kind, config in CityConfig do
			local fits, reason = Grid.Fits(state, "Chest", kind, plot, 0)
			if config.Place == "Deck" then
				refused("sky", fits, reason)
			elseif config.Fit.W <= 7 and config.Fit.D <= 7 and not (config.Makes and config.Makes.From == "Water") then
				check(fits, `{kind} ({config.Place}) fits a cavern: {reason}`)
			end
		end
		check(Grid.Fits(state, "LeftShoulder", "GrainFarm", Grid.Cell("LeftShoulder", 10, 10), 0), "a field on a deck")
		refused("rock", Grid.Fits(state, "LeftShoulder", "MushroomCellar", Grid.Cell("LeftShoulder", 10, 10), 0))
		-- Not in the heart, not on a way, not on each other, not in a closed cavern
		refused("heart", Grid.Fits(state, "Chest", "Lantern", Grid.Cell("Chest", 24, 22), 0))
		refused("heart", Grid.Fits(state, "Chest", "House", Grid.Cell("Chest", 20, 22), 0))
		fill(state, "Chest", 23, 25, 1, 3, ".")
		put(state, "Chest", 24, 1, "r")
		refused("way", Grid.Fits(state, "Chest", "House", Grid.Cell("Chest", 24, 2), 0))
		add(state, "Chest", "House", 12, 8, 0)
		refused("already", Grid.Fits(state, "Chest", "House", Grid.Cell("Chest", 13, 9), 0))
		check(Grid.Fits(state, "Chest", "Lantern", Grid.Cell("Chest", 14, 8), 0), "beside it")
		state.Open.Skull = false
		refused("opens", Grid.Fits(state, "Skull", "Lantern", Grid.Cell("Skull", 16, 1), 0))
	end)

	test("roads: the hollow is where they begin, open floor alone joins nothing", function()
		local state = fresh()
		check(Grid.Walkable(state, "Chest", Grid.Cell("Chest", 24, 10)), "the first road")
		check(Grid.Walkable(state, "Chest", Grid.Cell("Chest", 24, 22)), "the hollow")
		check(not Grid.Walkable(state, "Chest", Grid.Cell("Chest", 19, 22)), "floor beside it is no road")
		check(not Grid.Walkable(state, "Chest", Grid.Cell("Chest", 3, 3)), "rock")
		local reached = Grid.Reached(state)
		check(reached.Chest and reached.LeftShoulder, "the road leads out to the left shoulder")
		check(not reached.Skull and not reached.LeftLeg and not reached.RightShoulder, "nothing else yet")
		-- A house at the first road, one at the hollow, and one with no road beside it
		fill(state, "Chest", 25, 29, 8, 12, ".")
		local onRoad = add(state, "Chest", "House", 26, 10, 1)
		local atHeart = add(state, "Chest", "House", 19, 22, 3)
		fill(state, "Chest", 4, 10, 30, 36, ".")
		local alone = add(state, "Chest", "House", 7, 33, 0)
		local reach = Grid.Reach(state)
		expect(reach[onRoad.Id], 7)
		expect(reach[atHeart.Id], 0)
		expect(reach[alone.Id], nil)
		-- A road from the hollow to the door in the right side opens the right shoulder
		fill(state, "Chest", 29, 48, 22, 22, "r")
		check(Grid.Reached(state).RightShoulder, "by road to the side door")
		local path =
			Grid.Path(state, "Chest", Grid.Cell("Chest", 24, 22), "RightShoulder", Grid.Cell("RightShoulder", 6, 18))
		check(path and path[#path].Grid == "RightShoulder", "people find the way")
		-- Stairs at the back lead up into the skull
		fill(state, "Chest", 24, 24, 27, 44, "r")
		check(Grid.Reached(state).Skull, "by road to the stairs")
	end)

	-- Digging and painting, through KingdomSim as a player does it -------------------------------------------------------

	local function kingdom(townId)
		local state = KingdomSim.new(townId or -5, "Test")
		for good in state.Goods do
			state.Goods[good] = math.max(state.Goods[good], state.Limits[good] * 0.5)
		end
		return state
	end

	local function run(state, seconds)
		local events = {}
		for _ = 1, math.ceil(seconds / DT) do
			for _, event in KingdomSim.Step(state, CALM, DT) do
				table.insert(events, event)
			end
		end
		return events
	end

	local function now(state, id, column, row)
		local cell = Grid.Cell(id, column, row)
		return string.sub(state.Land[id].Cells, cell, cell)
	end

	local function box(id, left, right, bottom, top)
		local cells = {}
		for row = bottom, top do
			for column = left, right do
				table.insert(cells, Grid.Cell(id, column, row))
			end
		end
		return cells
	end

	-- A town with a spring in its chest that no other place lies beside, and that spring
	local function withSpring()
		for townId = 1, 40 do
			for _, spot in Inner.Spots(townId, "Chest") do
				if spot.Id == "Spring" then
					return kingdom(townId), spot
				end
			end
		end
		error("no town with a spring")
	end

	test("a new kingdom has cavern land, and the tools of a cavern", function()
		local state = kingdom()
		expect(#state.Land.Chest.Cells, 48 * 44)
		expect(state.Land.Chest.Cells, Grid.Start("Chest"))
		expect(Grid.Leaves("Dig", "Chest"), ".")
		expect(Grid.Leaves("Fill", "Chest"), "0")
		expect(Grid.Leaves("Road", "Chest"), "r")
		expect(Grid.Leaves("Clear", "Chest"), ".")
		expect(Grid.Leaves("Floor", "Chest"), ".")
		expect(Grid.Leaves("Clear", "LeftShoulder"), ".")
		expect(Grid.Leaves("Wall", "LeftShoulder"), "#")
		-- No water and no kingdom wall in a cavern, by no stroke
		local floor = Grid.Cell("Chest", 19, 22)
		for _, tool in { "Water", "Wall" } do
			local can, reason = Grid.CanPaint(state, "Chest", floor, tool)
			check(not can and reason == nil, tool)
			expect((KingdomSim.Paint(state, "Chest", { floor }, tool)), 0)
		end
		expect(state.Land.Chest.Cells, Grid.Start("Chest"))
	end)

	test("Dig only marks; people dig what touches floor they can walk to, in time", function()
		local state = kingdom()
		local cells = box("Chest", 13, 18, 20, 25) -- west of the start cavern, some of it open already
		local rock = {}
		for _, cell in cells do
			if string.sub(state.Land.Chest.Cells, cell, cell) == "0" then
				table.insert(rock, cell)
			end
		end
		check(#rock >= 20, `{#rock} cells of rock`)
		local far = Grid.Cell("Chest", 4, 40)
		local before, stone = state.Land.Chest.Cells, state.Goods.Stone
		expect((KingdomSim.Paint(state, "Chest", cells, "Dig")), #rock)
		expect((KingdomSim.Paint(state, "Chest", { far }, "Dig")), 1) -- marked, though nothing touches it yet
		expect(state.Land.Chest.Cells, before)
		expect(#state.Marks.Chest, #rock + 1)
		check(KingdomSim.CanPaint(state, "Chest", far, "Dig"), "rock anywhere may be marked")
		check(not KingdomSim.CanPaint(state, "Chest", Grid.Cell("Chest", 19, 22), "Dig"), "floor is not marked")
		local can, reason = Grid.CanPaint(state, "Chest", far, "Dig")
		check(not can and reason and string.find(reason, "edge"), "it can't be dug before floor touches it")
		local events = run(state, 3)
		local told = 0
		for _, event in events do
			if event.Kind == "Painted" and event.Id == "Dig" then
				expect(event.Grid, "Chest")
				told += #event.Cells
				for _, cell in event.Cells do
					local dug = string.sub(state.Land.Chest.Cells, cell, cell)
					check(dug == "." or dug == "w", `a dug cell holds {dug}`)
				end
			end
		end
		check(
			told >= 12 and told < #rock + 1,
			`{told} cells after three seconds, {#events} events, dug {state.Totals.Dug}, marks {#state.Marks.Chest}`
		)
		expect(state.Totals.Dug, told)
		run(state, 120)
		for _, cell in rock do
			check(Grid.IsDug(state.Land.Chest.Cells, cell), "all of the room is dug")
		end
		expect(#state.Marks.Chest, 1)
		expect(string.sub(state.Land.Chest.Cells, far, far), "0")
		expect(state.Digging, nil)
		check(state.Goods.Stone > stone, "the rock gave stone")
		-- Slower once the first cells are done, and never quicker than the most
		state.Totals.Dug = 1000
		local more = box("Chest", 7, 12, 20, 25)
		KingdomSim.Paint(state, "Chest", more, "Dig")
		run(state, 10)
		local dug = 0
		for _, cell in more do
			dug += if Grid.IsDug(state.Land.Chest.Cells, cell) then 1 else 0
		end
		check(dug >= 2 and dug <= 10 * DIG.Most + 4, `{dug} cells in ten seconds`)
		check(state.DigRate >= DIG.Least and state.DigRate <= DIG.Most, `{state.DigRate} cells a second`)
	end)

	test("diggers walk on floor, roads and through pools, but not into a pocket that was shut off", function()
		local state = kingdom()
		local cells = state.Land.Chest.Cells
		-- A pocket of floor in the rock that touches nothing
		for _, cell in box("Chest", 5, 7, 5, 7) do
			cells = Grid.Set(cells, cell, ".")
		end
		state.Land.Chest.Cells = cells
		check(not Grid.IsTrodden(state, "Chest", Grid.Cell("Chest", 6, 6)), "nobody gets into the pocket")
		check(Grid.IsTrodden(state, "Chest", Grid.Cell("Chest", 19, 22)), "the start cavern")
		check(Grid.IsTrodden(state, "Chest", Grid.Cell("Chest", 24, 3)), "the first road")
		check(not Grid.IsTrodden(state, "Chest", Grid.Cell("Chest", 3, 3)), "rock")
		check(not Grid.IsTrodden(state, "LeftShoulder", 5), "a deck is not dug")
		local beside = Grid.Cell("Chest", 8, 6)
		local can, reason = Grid.CanPaint(state, "Chest", beside, "Dig")
		check(not can and reason ~= nil, "rock beside the pocket can't be dug")
		-- Rock beside a door of the chest can: people come in there
		check(Grid.CanPaint(state, "Chest", Grid.Cell("Chest", 2, 22), "Dig"), "from the door in the left side")
		check(Grid.CanPaint(state, "Chest", Grid.Cell("Chest", 23, 5), "Dig"), "from the first road")
		check(Grid.CanPaint(state, "LeftArm", Grid.Cell("LeftArm", 11, 2), "Dig") == false, "a closed cavern")
		state.Open.LeftArm = true
		check(Grid.CanPaint(state, "LeftArm", Grid.Cell("LeftArm", 11, 2), "Dig"), "from the mouth of the arm")
		check(not Grid.CanPaint(state, "LeftArm", Grid.Cell("LeftArm", 11, 3), "Dig"), "one cell at a time")
		-- A tunnel from the road reaches the pocket: then it is trodden, and what touches it can go
		local tunnel = box("Chest", 8, 23, 6, 6)
		expect(KingdomSim.DigNow(state, "Chest", tunnel), #tunnel)
		check(Grid.IsTrodden(state, "Chest", Grid.Cell("Chest", 6, 6)), "the pocket is joined")
		check(Grid.CanPaint(state, "Chest", Grid.Cell("Chest", 4, 6), "Dig"), "and dug from")
		-- Through a pool as well
		state.Land.Chest.Cells = Grid.Set(state.Land.Chest.Cells, Grid.Cell("Chest", 15, 6), "w")
		check(Grid.IsTrodden(state, "Chest", Grid.Cell("Chest", 6, 6)), "they wade")
		-- Filled in, it is cut off again
		expect((KingdomSim.Paint(state, "Chest", { Grid.Cell("Chest", 12, 6) }, "Fill")), 1)
		check(not Grid.IsTrodden(state, "Chest", Grid.Cell("Chest", 6, 6)), "shut off again")
		check(not Grid.CanPaint(state, "Chest", Grid.Cell("Chest", 4, 6), "Dig"), "nothing to dig from")
	end)

	test("Fill, Road and Clear: a mistake is repaired, a road costs wood and gives it back", function()
		local state = kingdom()
		local room = box("Chest", 12, 17, 28, 33)
		KingdomSim.DigNow(state, "Chest", box("Chest", 18, 18, 23, 30)) -- a passage from the start cavern
		KingdomSim.DigNow(state, "Chest", room)
		expect(now(state, "Chest", 14, 30), ".")
		local wood = state.Goods.Wood
		-- Roads
		local street = box("Chest", 12, 17, 30, 30)
		expect((KingdomSim.Paint(state, "Chest", street, "Road")), 6)
		expect(now(state, "Chest", 14, 30), "r")
		expect(state.Goods.Wood, wood - 6 * TownConfig.Kingdom.Paint.Road.Wood)
		expect((KingdomSim.Paint(state, "Chest", street, "Road")), 0)
		local can, reason = Grid.CanPaint(state, "Chest", Grid.Cell("Chest", 5, 5), "Road")
		check(not can and string.find(reason, "Dig"), "no road on rock")
		can, reason = Grid.CanPaint(state, "Chest", Grid.Cell("Chest", 24, 22), "Road")
		check(not can and string.find(reason, "heart"), "no road in the heart")
		-- Fill: floor with nothing on it, not a road, not a way, not the heart
		can, reason = Grid.CanPaint(state, "Chest", Grid.Cell("Chest", 14, 30), "Fill")
		check(not can and string.find(reason, "Clear"), "a road is cleared before it is filled")
		can, reason = Grid.CanPaint(state, "Chest", Grid.Cell("Chest", 24, 1), "Fill")
		check(not can and string.find(reason, "way"), "the mouth stays")
		can, reason = Grid.CanPaint(state, "Chest", Grid.Cell("Chest", 24, 22), "Fill")
		check(not can and string.find(reason, "heart"), "the heart stays")
		can, reason = Grid.CanPaint(state, "Chest", Grid.Cell("Chest", 5, 5), "Fill")
		check(not can and reason == nil, "rock is rock")
		expect((KingdomSim.Paint(state, "Chest", { Grid.Cell("Chest", 12, 28) }, "Fill")), 1)
		expect(now(state, "Chest", 12, 28), "0")
		-- and it can be dug again, without a second find
		local stone = state.Goods.Stone
		expect(KingdomSim.DigNow(state, "Chest", { Grid.Cell("Chest", 12, 28) }), 1)
		expect(now(state, "Chest", 12, 28), ".")
		expect(state.Goods.Stone, stone)
		-- Clear: the road comes up and the wood comes back; floor stays floor
		expect((KingdomSim.Paint(state, "Chest", street, "Clear")), 6)
		expect(now(state, "Chest", 14, 30), ".")
		expect(state.Goods.Wood, wood)
		can, reason = Grid.CanPaint(state, "Chest", Grid.Cell("Chest", 14, 30), "Clear")
		check(not can and reason == nil, "nothing to clear on plain floor")
		can, reason = Grid.CanPaint(state, "Chest", Grid.Cell("Chest", 24, 5), "Clear")
		check(can, "the first road can be cleared")
		can, reason = Grid.CanPaint(state, "Chest", Grid.Cell("Chest", 24, 1), "Clear")
		check(not can and string.find(reason, "way"), "but not the mouth")
		-- Floor is for pools only
		can, reason = Grid.CanPaint(state, "Chest", Grid.Cell("Chest", 14, 30), "Floor")
		check(not can and reason == nil, "no floor on floor")
		can, reason = Grid.CanPaint(state, "Chest", Grid.Cell("Chest", 5, 5), "Floor")
		check(not can and string.find(reason, "Dig"), "no floor on rock")
		-- Under a building nothing changes
		local built = KingdomSim.Build(state, "House", "Chest", Grid.Cell("Chest", 14, 32), 0)
		check(built, "a house in the room")
		for _, tool in { "Fill", "Road" } do
			can, reason = Grid.CanPaint(state, "Chest", Grid.Cell("Chest", 14, 32), tool)
			check(not can and string.find(reason, "in the way"), `{tool} under a house: {reason}`)
		end
	end)

	test("a spring found in the rock leaves a pool; a timber floor covers it and Clear gives it back", function()
		local state, spot = withSpring()
		-- Laid out rather than played: a tunnel straight to it from the start cavern
		local way = {}
		local c, r = 25, 22
		local below = spot.Bottom > r
		local column, row = spot.Left, if below then spot.Bottom else spot.Top
		while r ~= row - (if below then 1 else -1) do
			r += if row > r then 1 else -1
			table.insert(way, Grid.Cell("Chest", c, r))
		end
		while c ~= column do
			c += if column > c then 1 else -1
			table.insert(way, Grid.Cell("Chest", c, r))
		end
		table.insert(way, Grid.Cell("Chest", column, row))
		KingdomSim.DigNow(state, "Chest", way)
		check(Inner.IsFound(state, spot), "the spring is found")
		local first = Grid.Cell("Chest", column, row)
		expect(string.sub(state.Land.Chest.Cells, first, first), "w")
		check(Grid.IsFed(state, "Chest", first), "the spring feeds it")
		check(Grid.Valid("Chest", state.Land.Chest.Cells), "pools are valid land")
		-- The rest of the spring fills as it is dug
		KingdomSim.DigNow(state, "Chest", spot.Cells)
		for _, cell in spot.Cells do
			expect(string.sub(state.Land.Chest.Cells, cell, cell), "w")
		end
		check(Inner.Yields(state).Water > 0, "and it gives water for ever")
		-- No building, no road and no filling in a pool
		local can, reason = Grid.CanPaint(state, "Chest", first, "Road")
		check(not can and string.find(reason, "floor"), "no road through a pool")
		can, reason = Grid.CanPaint(state, "Chest", first, "Fill")
		check(not can and string.find(reason, "floor"), "a pool is not filled")
		local fits, why = Grid.Fits(state, "Chest", "Lantern", first, 0)
		check(not fits and string.find(why, "wet"), "nothing stands in a pool")
		-- A timber floor: costs a little wood, then it is floor like any other
		local wood = state.Goods.Wood
		expect((KingdomSim.Paint(state, "Chest", spot.Cells, "Floor")), #spot.Cells)
		expect(state.Goods.Wood, wood - #spot.Cells * TownConfig.Kingdom.Paint.Floor.Wood)
		for _, cell in spot.Cells do
			expect(string.sub(state.Land.Chest.Cells, cell, cell), ".")
		end
		check(Grid.Fits(state, "Chest", "Lantern", first, 0), "now a lantern stands there")
		expect((KingdomSim.Paint(state, "Chest", { first }, "Road")), 1)
		expect((KingdomSim.Paint(state, "Chest", { first }, "Clear")), 1) -- the road goes
		expect(string.sub(state.Land.Chest.Cells, first, first), ".")
		expect((KingdomSim.Paint(state, "Chest", { first }, "Clear")), 1) -- then the timber
		expect(string.sub(state.Land.Chest.Cells, first, first), "w")
		expect((KingdomSim.Paint(state, "Chest", { first }, "Clear")), 0)
		-- Not from under a building
		local other = spot.Cells[2]
		state.MostPeople = 100
		local built, whyNot = KingdomSim.Build(state, "Lantern", "Chest", other, 0)
		check(built, `a lantern on the timber: {whyNot}`)
		can, reason = Grid.CanPaint(state, "Chest", other, "Clear")
		check(not can and string.find(reason, "in the way"), "the timber stays under it")
		check(Inner.Yields(state).Water > 0, "the spring still gives")
	end)

	test("an old chamber opens whole as floor, also where a building is planned", function()
		local state, spot
		for townId = 1, 60 do
			for _, one in Inner.Spots(townId, "Chest") do
				if one.Id == "OldChamber" and not spot then
					state, spot = kingdom(townId), one
				end
			end
		end
		check(spot ~= nil, "a town with an old chamber in its chest")
		-- Laid out: floor from the start cavern to one cell beside the chamber
		local cells = state.Land.Chest.Cells
		-- From the heart towards its row first, so that the way never crosses the chamber itself
		local c, r = 25, 22
		local below = spot.Bottom > r
		local column, row = spot.Left, if below then spot.Bottom - 1 else spot.Top + 1
		local first = Grid.Cell("Chest", spot.Left, if below then spot.Bottom else spot.Top)
		while r ~= row do
			r += if row > r then 1 else -1
			cells = Grid.Set(cells, Grid.Cell("Chest", c, r), ".")
		end
		while c ~= column do
			c += if column > c then 1 else -1
			cells = Grid.Set(cells, Grid.Cell("Chest", c, r), ".")
		end
		state.Land.Chest.Cells = cells
		local coins = state.Coins
		state.Totals.Dug = 0
		local marked, whyNot = KingdomSim.Paint(state, "Chest", { first }, "Dig")
		check(
			marked == 1,
			`marked {marked}: {whyNot}; spot {spot.Left},{spot.Bottom}..{spot.Right},{spot.Top}, town {state.TownId}`
		)
		local events = run(state, 2)
		for _, cell in spot.Cells do
			expect(string.sub(state.Land.Chest.Cells, cell, cell), ".")
		end
		check(state.Coins > coins, "its coins are ours")
		local found = 0
		for _, event in events do
			found += if event.Kind == "Found" and event.Id == "OldChamber" then 1 else 0
		end
		local kinds = {}
		for _, event in events do
			table.insert(kinds, event.Kind .. ":" .. tostring(event.Id))
		end
		check(found == 1, table.concat(kinds, " "))
		expect(state.Totals.Dug, #spot.Cells)
		expect(#spot.Cells, InnerConfig.Places.OldChamber.Wide * InnerConfig.Places.OldChamber.High)
		local fits, whyNot = Grid.Fits(state, "Chest", "House", Grid.Cell("Chest", spot.Left + 1, spot.Bottom + 1), 0)
		check(fits, `a ready room: {whyNot}`)
	end)

	test("FindRoom: a place with a road to its door, and the rock to dig for it; towns grow by it", function()
		for seed = 1, 3 do
			local state = kingdom(seed)
			state.MostPeople = 2000
			for _, id in Grid.Ids do
				state.Open[id] = true
			end
			-- Roads from the hollow to the stairs into the skull and to the door of the left leg
			local chest = state.Land.Chest.Cells
			for row = 27, 43 do
				chest = Grid.Set(chest, Grid.Cell("Chest", 24, row), "r")
			end
			for column = 2, 23 do
				chest = Grid.Set(chest, Grid.Cell("Chest", column, 43), "r")
			end
			state.Land.Chest.Cells = chest
			check(Grid.Reached(state).Skull and Grid.Reached(state).LeftLeg, "the skull and the leg are joined")
			local kinds = { "House", "House", "Storehouse", "MushroomCellar", "House", "Lantern", "Tavern", "House" }
			local built = 0
			for round = 1, 40 do
				local kind = kinds[(round + seed) % #kinds + 1]
				local id = if round % 4 == 0 then "Skull" elseif round % 7 == 0 then "LeftLeg" else "Chest"
				local plot, turn, roads, dig = Grid.FindRoom(state, id, kind)
				check(plot ~= nil, `room for {kind} in {id}, round {round}`)
				if plot == nil then
					break
				end
				check(dig ~= nil, "a cavern says what to dig")
				local land = state.Land[id]
				for _, cell in dig do
					check(string.sub(land.Cells, cell, cell) == "0", "only rock is dug")
				end
				expect(KingdomSim.DigNow(state, id, dig), #dig)
				for good in state.Goods do
					state.Goods[good] = state.Limits[good]
				end
				state.Coins = 1e5
				-- A spring in the way leaves a pool: timber over it, as a player would
				local wet = {}
				for _, cell in dig do
					if string.sub(land.Cells, cell, cell) == "w" then
						table.insert(wet, cell)
					end
				end
				expect((KingdomSim.Paint(state, id, wet, "Floor")), #wet)
				expect((KingdomSim.Paint(state, id, roads, "Road")), #roads)
				local ok, reason = KingdomSim.Build(state, kind, id, plot, turn)
				check(ok, `{kind} in {id} at {plot}: {reason}`)
				built += if ok then 1 else 0
			end
			expect(built, 40)
			expect(#state.Buildings, 40)
			-- Every one of them is joined to the heart by road, and the far caverns are part of the town
			local reach = Grid.Reach(state)
			for _, building in state.Buildings do
				check(reach[building.Id] ~= nil, `{building.Kind} in {building.Grid} has a road to the heart`)
			end
			check(Grid.Valid("Chest", state.Land.Chest.Cells), "valid land")
		end
	end)

	test("FindRoom: a hall that is dug already comes before rock beside the road", function()
		local state = kingdom()
		state.MostPeople = 2000
		local cells = state.Land.Chest.Cells
		-- A tunnel out of the hollow, and an empty hall at its end
		for column = 24, 34 do
			cells = Grid.Set(cells, Grid.Cell("Chest", column, 22), ".")
		end
		local hall: { [number]: boolean } = {}
		for row = 19, 25 do
			for column = 34, 40 do
				cells = Grid.Set(cells, Grid.Cell("Chest", column, row), ".")
				hall[Grid.Cell("Chest", column, row)] = true
			end
		end
		state.Land.Chest.Cells = cells
		for _, kind in { "Weaver", "Storehouse", "Market" } do
			local plot, turn, _, dig = Grid.FindRoom(state, "Chest", kind)
			check(plot and hall[plot] and #dig == 0, `{kind} at {plot}, {#dig} cells to dig`)
			check(Grid.Fits(state, "Chest", kind, plot, turn), `{kind} stands there at once`)
		end
	end)

	test("FindRoom finds nothing for what needs the sky, nor in a closed cavern", function()
		local state = kingdom()
		expect((Grid.FindRoom(state, "Chest", "GrainFarm")), nil)
		expect((Grid.FindRoom(state, "Skull", "House")), nil)
		check(Grid.FindRoom(state, "LeftShoulder", "GrainFarm") ~= nil, "a field on the shoulder")
		expect((Grid.FindRoom(state, "LeftShoulder", "MushroomCellar")), nil)
	end)
end
