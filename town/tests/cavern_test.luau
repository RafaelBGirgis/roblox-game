--!nonstrict
-- CAVERNS: on
-- The six caves as caverns (CAVERNS.md): wide floors seen from above with rock in them. Runs with GridConfig.Caverns on.
return function(h)
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local CityConfig = h.load("Config/CityConfig")
	local expect, test, check = h.expect, h.test, h.check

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
		expect(Grid.Count("Back"), 42 * 30)
		local street = 0
		for cell = 1, Grid.Count("LeftShoulder") do
			street += if at("LeftShoulder", cell) == "r" then 1 else 0
		end
		expect(street, 11) -- ten cells of street and the way to the arm
		check(Grid.IsWay("LeftShoulder", Grid.Cell("LeftShoulder", 25, 18)), "the way into the chest")
		check(Grid.IsWay("LeftShoulder", Grid.Cell("LeftShoulder", 4, 18)), "the way into the arm")
		check(Grid.IsWay("Crown", Grid.Cell("Crown", 18, 28)), "the way into the skull")
		check(Grid.IsWay("Back", Grid.Cell("Back", 22, 12)), "the way into the chest")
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
		expect(#GridConfig.Ways, 9)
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
		-- A house at the first road, one at the hollow, and one with nothing at its door
		fill(state, "Chest", 25, 29, 8, 12, ".")
		local onRoad = add(state, "Chest", "House", 26, 10, 1)
		local atHeart = add(state, "Chest", "House", 19, 22, 3)
		fill(state, "Chest", 4, 10, 30, 36, ".")
		local alone = add(state, "Chest", "House", 7, 33, 0)
		local reach = Grid.Reach(state)
		expect(reach[onRoad.Id], 9)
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
end
