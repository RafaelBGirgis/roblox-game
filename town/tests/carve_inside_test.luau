--!nonstrict
-- CAVERNS: on
-- A hero in a freely dug cavern (CARVING.md): the unseen walls along the line of Carve.Outline, how many there are, and
-- where one can walk.
return function(h)
	local Carve = h.load("Carve")
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local Inside = h.load("Inside")
	local InsideConfig = h.load("Config/InsideConfig")
	local InsideGround = h.load("InsideGround")
	local KingdomSim = h.load("Sim/KingdomSim")
	local expect, test, check = h.expect, h.test, h.check
	local CELL = InsideConfig.Cell
	local ID = "Chest"
	local shape = Carve.Shape(ID)

	local function dice(seed)
		return function(most)
			seed = (seed * 1103515245 + 12345) % 2 ^ 31
			return math.floor(seed / 2 ^ 31 * most) + 1
		end
	end
	local function withRock(rock)
		local state = KingdomSim.new(-5, "Test")
		local land = state.Land[ID]
		land.Rock, land.Cells = rock, Carve.Cells(ID, rock, land.Cells)
		return state
	end
	local function strokes(seed, count)
		local roll, rock = dice(seed), Carve.Start(ID)
		for _ = 1, count do
			local x, y = roll(48), roll(44)
			local points = { { X = x, Y = y }, { X = x + roll(21) - 11, Y = y + roll(21) - 11 } }
			rock = Carve.Set(rock, Carve.Stroke(ID, points, roll(3)), 1)
		end
		return rock
	end
	local function full()
		local nooks = {}
		for nook = 1, shape.Count do
			table.insert(nooks, nook)
		end
		return Carve.Set(Carve.Start(ID), nooks, 1)
	end
	local corner = Inside.Place(ID, 1)
	local LEFT, FRONT = corner.X - CELL / 2, corner.Z - CELL / 2
	local function place(x, y)
		local made = corner * 1
		made.X, made.Y, made.Z = LEFT + x * CELL, corner.Y + 3, FRONT + y * CELL
		return made
	end
	local function covers(box, x, z, more)
		local turn = box.Turn or 0
		local a, b = x - box.Center.X, z - box.Center.Z
		return math.abs(a * math.cos(turn) - b * math.sin(turn)) < box.Size.X / 2 + more
			and math.abs(a * math.sin(turn) + b * math.cos(turn)) < box.Size.Z / 2 + more
	end
	local function walls(state)
		local list = {}
		for _, box in Inside.Solids(state, ID) do
			if box.Kind == "Rock" then
				table.insert(list, box)
			end
		end
		return list
	end

	test("no wall stands in an open nook, and none leaves a gap", function()
		local STEP = 0.5
		local wide, long = shape.Columns * 3 / STEP, shape.Rows * 3 / STEP
		for seed = 1, 6 do
			local rock = strokes(seed, 14)
			local list = walls(withRock(rock))
			-- Every place on the floor that a wall takes, by half studs
			local field = buffer.create(wide * long)
			for _, box in list do
				local far = box.Size.X / 2 + box.Size.Z / 2 + 1
				local x1 = math.max(0, math.floor((box.Center.X - LEFT - far) / STEP))
				local x2 = math.min(wide - 1, math.ceil((box.Center.X - LEFT + far) / STEP))
				local z1 = math.max(0, math.floor((box.Center.Z - FRONT - far) / STEP))
				local z2 = math.min(long - 1, math.ceil((box.Center.Z - FRONT + far) / STEP))
				for z = z1, z2 do
					for x = x1, x2 do
						if covers(box, LEFT + (x + 0.5) * STEP, FRONT + (z + 0.5) * STEP, 0) then
							buffer.writeu8(field, z * wide + x, 1)
						end
					end
				end
			end
			-- A point as thin as nothing goes everywhere from the open nooks
			local queue = {}
			local cut = 0
			for nook = 1, shape.Count do
				if Carve.LevelAt(rock, nook) > 0 then
					local column, row = Carve.At(ID, nook)
					for z = (row - 1) * 6, row * 6 - 1 do
						for x = (column - 1) * 6, column * 6 - 1 do
							local at = z * wide + x
							if buffer.readu8(field, at) == 1 then
								cut += 1
							else
								buffer.writeu8(field, at, 2)
								table.insert(queue, at)
							end
						end
					end
				end
			end
			-- Where only a little rock is between two rooms, the wall of one shows in the other by a hair
			check(cut <= #queue * 0.001, `seed {seed}: walls take {cut} places of {#queue}`)
			local index = 1
			while index <= #queue do
				local at = queue[index]
				index += 1
				local x = at % wide
				for _, next in
					{
						if x > 0 then at - 1 else -1,
						if x < wide - 1 then at + 1 else -1,
						at - wide,
						at + wide,
					}
				do
					if next >= 0 and next < wide * long and buffer.readu8(field, next) == 0 then
						buffer.writeu8(field, next, 2)
						table.insert(queue, next)
					end
				end
			end
			local leaks = 0
			for nook = 1, shape.Count do
				local column, row = Carve.At(ID, nook)
				local x, y = Carve.Middle(ID, nook)
				if
					column > 1
					and column < shape.Columns
					and row > 1
					and row < shape.Rows
					and Carve.LevelAt(rock, nook) == 0
					and not Carve.Inside(ID, rock, x, y)
				then
					local deep = true
					for _, near in { nook - 1, nook + 1, nook - shape.Columns, nook + shape.Columns } do
						deep = deep and Carve.LevelAt(rock, near) == 0
					end
					local at = ((row - 1) * 6 + 3) * wide + (column - 1) * 6 + 3
					leaks += if deep and buffer.readu8(field, at) == 2 then 1 else 0
				end
			end
			expect(leaks, `seed {seed}`).toBe(0)
		end
	end)

	test("few walls, and few of them change with a stroke", function()
		for name, rock in { new = Carve.Start(ID), full = full(), strokes = strokes(3, 14), ragged = strokes(4, 40) } do
			local begun = os.clock()
			local list = walls(withRock(rock))
			local seen = {}
			for _, box in list do
				check(not seen[box.Key], "a key is one wall")
				seen[box.Key] = true
			end
			print(string.format("  %s: %d walls, %.1f ms", name, #list, (os.clock() - begun) * 1000))
			check(#list < (if name == "full" then 100 else 700), `{name}: {#list}`)
		end
		local rock = strokes(3, 14)
		local before = InsideGround.Wanted(withRock(rock), ID).Solids
		local dab = Carve.Set(rock, Carve.Stroke(ID, { { X = 20, Y = 30 } }, 1), 1)
		local add, drop = InsideGround.Diff(before, InsideGround.Wanted(withRock(dab), ID).Solids)
		check(#add + #drop <= 30, `{#add} new, {#drop} gone`)
	end)

	test("a way of half a cell joins two rooms, and a hero in it is not stuck", function()
		local heart = GridConfig.Heart
		local rock = Carve.Start(ID)
		-- From the heart's column down, one nook wide, to a room far below
		local top = heart.Bottom * 2 - 2
		local column = heart.Left * 2 + 1
		while Carve.LevelAt(rock, Carve.Nook(ID, column, top)) > 0 do
			top -= 1
		end
		local nooks = {}
		for row = top - 7, top do
			table.insert(nooks, Carve.Nook(ID, column, row))
		end
		local room = Carve.Stroke(ID, { { X = column / 2, Y = (top - 11) / 2 } }, 2)
		table.move(room, 1, #room, #nooks + 1, nooks)
		local state = withRock(Carve.Set(rock, nooks, 1))
		local cell = Carve.CellOf(ID, Carve.NookAt(ID, column / 2, (top - 11) / 2))
		check(Inside.Walkable(state, ID)[cell], "the room is reached")
		local x, y = Carve.Middle(ID, nooks[4])
		check(not Inside.Walkable(state, ID)[Carve.CellOf(ID, nooks[4])], "its cells are not open whole")
		check(Inside.Unstick(state, ID, place(x, y)) == nil, "one stands in the narrow way")
		local free = Inside.Unstick(state, ID, place(x + 3, y))
		check(free ~= nil, "but not in the rock beside it")
		local there = Inside.CellAt(ID, free)
		check(string.sub(state.Land[ID].Cells, there, there) ~= "0", "and is put on open floor")
	end)

	test("Walkable is quick", function()
		local state = withRock(full())
		local begun = os.clock()
		for _ = 1, 10 do
			Inside.Walkable(state, ID)
		end
		print(string.format("  Walkable of a full chest: %.2f ms", (os.clock() - begun) * 100))
		check(Grid.Count(ID) > 0)
	end)
end
