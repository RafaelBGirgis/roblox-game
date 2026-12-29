--!nonstrict
-- CAVERNS: on
-- Digging freely (CARVING.md): nooks, strokes, the cells that follow from them, ceilings, and the line round open ground.
return function(h)
	local Carve = h.load("Carve")
	local CarveConfig = h.load("Config/CarveConfig")
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local expect, test, check = h.expect, h.test, h.check
	local CAVERNS = { "Chest", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Skull" }

	local function point(x, y)
		return { X = x, Y = y }
	end
	local function vec(...)
		local list = {}
		for index, pair in { ... } do
			list[index] = point(pair[1], pair[2])
		end
		return list
	end
	-- The same numbers every time
	local function dice(seed)
		return function(most)
			seed = (seed * 1103515245 + 12345) % 2 ^ 31
			return math.floor(seed / 2 ^ 31 * most) + 1
		end
	end
	local function openNooks(rock)
		return select(2, string.gsub(rock, "[1-4]", ""))
	end
	-- Rock with some strokes in it, all at the first level
	local function carved(id, roll, strokes)
		local rock = Carve.Start(id)
		local shape = Grid.Shape(id)
		for _ = 1, strokes do
			local points = {}
			local x, y = roll(shape.Columns * 8) / 8, roll(shape.Rows * 8) / 8
			for _ = 1, roll(6) do
				table.insert(points, point(x, y))
				x += roll(9) - 5
				y += roll(9) - 5
			end
			local fresh = {}
			for _, nook in Carve.Stroke(id, points, roll(3)) do
				if string.byte(rock, nook) == 48 then
					table.insert(fresh, nook)
				end
			end
			rock = Carve.Set(rock, fresh, 1)
		end
		return rock
	end
	-- Even and odd, over all lines
	local function within(lines, x, y)
		local inside = false
		for _, line in lines do
			local before = line.Points[#line.Points]
			for _, now in line.Points do
				if
					(now.Y > y) ~= (before.Y > y)
					and x < (before.X - now.X) * (y - now.Y) / (before.Y - now.Y) + now.X
				then
					inside = not inside
				end
				before = now
			end
		end
		return inside
	end

	test("nooks: four to a cell, and every one knows its cell", function()
		for _, id in CAVERNS do
			local shape, cells = Carve.Shape(id), Grid.Shape(id)
			expect(shape.Count).toBe(cells.Count * 4)
			for cell = 1, cells.Count do
				local column, row = Grid.At(id, cell)
				for _, nook in { Carve.NooksOf(id, cell) } do
					expect(Carve.CellOf(id, nook)).toBe(cell)
					local x, y = Carve.Middle(id, nook)
					check(x > column - 1 and x < column and y > row - 1 and y < row, `nook {nook} of {id}`)
					expect(Carve.NookAt(id, x, y)).toBe(nook)
				end
			end
			check(not Carve.IsNook(id, 0) and not Carve.IsNook(id, shape.Count + 1) and not Carve.IsNook(id, 1.5))
		end
		check(not Carve.Is("Crown") and not Carve.IsNook("Crown", 1) and Carve.Shape("Crown") == nil, "no deck")
	end)

	test("a new golem: cells follow from its rock, ceilings at the level it is born with", function()
		for _, id in CAVERNS do
			local rock = Carve.Start(id)
			check(Carve.Valid(id, rock))
			expect(Carve.Cells(id, rock, Grid.Start(id))).toBe(Grid.Start(id))
			for cell = 1, Grid.Count(id) do
				local dug = Grid.IsDug(Grid.Start(id), cell)
				expect(Carve.CeilingAt(id, rock, cell)).toBe(if dug then CarveConfig.Born else 0)
			end
		end
	end)

	test("a cell is open when its four nooks are; roads and pools stay what they are", function()
		local cell = Grid.Cell("Chest", 5, 5)
		local rock, cells = Carve.Start("Chest"), Grid.Start("Chest")
		local nooks = { Carve.NooksOf("Chest", cell) }
		for index, nook in nooks do
			rock = Carve.Set(rock, { nook }, 1)
			cells = Carve.Cells("Chest", rock, cells)
			expect(string.sub(cells, cell, cell)).toBe(if index == 4 then "." else "0")
		end
		local road = Grid.Set(cells, cell, "r")
		expect(Carve.Cells("Chest", rock, road)).toBe(road)
		rock = Carve.Set(rock, { nooks[2] }, 0)
		expect(string.sub(Carve.Cells("Chest", rock, road), cell, cell)).toBe("0")
		-- The lowest nook tells the ceiling
		rock = Carve.Set(rock, nooks, 3)
		rock = Carve.Set(rock, { nooks[3] }, 2)
		expect(Carve.CeilingAt("Chest", rock, cell)).toBe(2)
		expect(Carve.CeilingAt("Chest", Carve.Lift("Chest", rock, { cell }, 3), cell)).toBe(3)
		expect(Carve.Lift("Chest", rock, { cell, cell + 1 }, 2)).toBe(rock)
	end)

	test("Rock: made from cells where there is none, and right where cells were changed by hand", function()
		local land = { Cells = Grid.Start("Chest"), Found = "" }
		expect(Carve.Rock("Chest", land)).toBe(Carve.Start("Chest"))
		local cell = Grid.Cell("Chest", 5, 5)
		local rock = Carve.Set(Carve.Start("Chest"), { (Carve.NooksOf("Chest", cell)) }, 1)
		land = { Cells = Grid.Start("Chest"), Found = "", Rock = rock }
		expect(Carve.Rock("Chest", land)).toBe(rock) -- one open nook is no open cell
		land.Cells = Grid.Set(land.Cells, cell, ".")
		local now = Carve.Rock("Chest", land)
		expect(land.Rock).toBe(rock)
		expect(openNooks(now)).toBe(openNooks(rock) + 3)
		expect(Carve.CeilingAt("Chest", now, cell)).toBe(1)
		land.Cells = Grid.Set(land.Cells, cell, "0")
		expect(openNooks(Carve.Rock("Chest", { Cells = land.Cells, Found = "", Rock = now }))).toBe(openNooks(rock) - 1)
		-- Packed, damaged, of another size
		land.Rock = Carve.Pack(rock)
		expect(Carve.Rock("Chest", land)).toBe(rock)
		for _, bad in { "", "0", string.rep("7", #rock), "a99999a99999", "z", string.sub(rock, 2) } do
			expect(Carve.Rock("Chest", { Cells = land.Cells, Found = "", Rock = bad })).toBe(Carve.Start("Chest"))
		end
	end)

	test("Stroke: all nooks near the line and no others, each once, in the order the brush comes to them", function()
		local points = vec({ 5, 5 }, { 12, 5 }, { 12, 14 }, { 6, 9 })
		for radius, reach in CarveConfig.Radius do
			local nooks = Carve.Stroke("Chest", points, radius)
			local seen = {}
			for _, nook in nooks do
				check(not seen[nook], "twice")
				seen[nook] = true
			end
			for nook = 1, Carve.Shape("Chest").Count do
				local x, y = Carve.Middle("Chest", nook)
				local near = math.huge
				for index = 2, #points do
					local a, b = points[index - 1], points[index]
					local dx, dy = b.X - a.X, b.Y - a.Y
					local t = math.clamp(((x - a.X) * dx + (y - a.Y) * dy) / (dx * dx + dy * dy), 0, 1)
					near = math.min(near, (x - a.X - t * dx) ^ 2 + (y - a.Y - t * dy) ^ 2)
				end
				if math.abs(near - reach * reach) > 1e-6 then
					expect(seen[nook] == true, `{radius}: nook {nook}`).toBe(near < reach * reach)
				end
			end
			-- The first lies at the first point, the last near the last
			local x, y = Carve.Middle("Chest", nooks[1])
			check(math.abs(x - 5) <= 0.5 and math.abs(y - 5) <= 0.5, `begins at {x}, {y}`)
			x, y = Carve.Middle("Chest", nooks[#nooks])
			check((x - 6) ^ 2 + (y - 9) ^ 2 <= (reach + 0.01) ^ 2, `ends at {x}, {y}`)
			expect(table.concat(Carve.Stroke("Chest", points, radius), " ")).toBe(table.concat(nooks, " "))
		end
		-- One point is a dab; the smallest brush opens whole cells along a street
		check(#Carve.Stroke("Chest", vec({ 5, 5 }), 1) >= 4)
		local rock = Carve.Set(Carve.Start("Chest"), Carve.Stroke("Chest", vec({ 3.5, 4 }, { 15.5, 4 }), 1), 1)
		local cells = Carve.Cells("Chest", rock, Grid.Start("Chest"))
		for column = 5, 15 do
			check(Grid.IsDug(cells, Grid.Cell("Chest", column, 4)) or Grid.IsDug(cells, Grid.Cell("Chest", column, 5)))
		end
		-- Outside the grid, too long, nonsense
		for _, nook in Carve.Stroke("Skull", vec({ -3, -3 }, { 40, 40 }), 3) do
			check(Carve.IsNook("Skull", nook))
		end
		local far = {}
		for index = 1, 48 do
			far[index] = point(if index % 2 == 0 then 47 else 1, index * 0.9)
		end
		local long = Carve.Stroke("Chest", far, 1)
		check(#long < CarveConfig.MostLength * 2 * 4, `{#long} nooks in a stroke that never ends`)
		expect(#Carve.Stroke("Chest", {}, 1)).toBe(0)
		expect(#Carve.Stroke("Chest", vec({ 5, 5 }), 9)).toBe(0)
		expect(#Carve.Stroke("Crown", vec({ 5, 5 }), 1)).toBe(0)
	end)

	test("as text: rock and nooks come back as they were, and nonsense is left out", function()
		local roll = dice(5)
		for round = 1, 12 do
			local id = CAVERNS[round % #CAVERNS + 1]
			local rock = carved(id, roll, 8)
			rock = Carve.Set(rock, { roll(#rock), roll(#rock) }, roll(5) - 1)
			local text = Carve.Pack(rock)
			expect(Carve.Unpack(id, text)).toBe(rock)
			check(#text < #rock / 2, `{#text} of {#rock}`)
			expect(Carve.Unpack(id, string.sub(text, 2))).toBe(nil)
			expect(Carve.Unpack(id, text .. "b")).toBe(nil)
		end
		for _, bad in { 5, "", "a", "a0", "x9", "a99999999999", "a-5", string.rep("a", 50000) } do
			expect(Carve.Unpack("Chest", bad)).toBe(nil)
		end
		local nooks = { 1, 93, 94, 8448, 4000 }
		local text = Carve.Write(nooks)
		expect(#text).toBe(10)
		check(not string.find(text, '["\\]'), "nothing that JSON has to mark")
		expect(table.concat(Carve.Read("Chest", text), " ")).toBe(table.concat(nooks, " "))
		expect(table.concat(Carve.Read("Chest", Carve.Write(nooks, 4)), " ")).toBe("8448 4000")
		expect(#Carve.Read("Skull", Carve.Write({ 8448 }))).toBe(0)
		expect(#Carve.Read("Chest", '\\"\n\255')).toBe(0)
		expect(#Carve.Read("Chest", nil)).toBe(0)
	end)

	-- The line -----------------------------------------------------------------------------------------------------------

	-- What must hold for any rock: closed, no open nook cut, no line over another or itself
	local function sound(id, rock, what)
		local lines = Carve.Outline(id, rock)
		local shape = Carve.Shape(id)
		for nook = 1, shape.Count do
			if string.byte(rock, nook) ~= 48 then
				local x, y = Carve.Middle(id, nook)
				for _, corner in { { 0, 0 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
					check(
						within(lines, x + corner[1] * 0.2499, y + corner[2] * 0.2499),
						`{what}: the wall cuts nook {nook}`
					)
				end
			end
		end
		-- By squares of two cells, so that only what is near is tried
		local near = {}
		local count, crossed = 0, 0
		for number, line in lines do
			check(#line.Points >= 3, `{what}: a line of {#line.Points} points`)
			for index, now in line.Points do
				local next = line.Points[index % #line.Points + 1]
				check(now.X ~= next.X or now.Y ~= next.Y, "a point twice")
				count += 1
				local piece = { now, next, number }
				for a = math.floor(math.min(now.X, next.X) / 2), math.floor(math.max(now.X, next.X) / 2) do
					for b = math.floor(math.min(now.Y, next.Y) / 2), math.floor(math.max(now.Y, next.Y) / 2) do
						local key = a * 1000 + b
						near[key] = near[key] or {}
						table.insert(near[key], piece)
					end
				end
			end
		end
		local function side(a, b, c)
			local value = (b.X - a.X) * (c.Y - a.Y) - (b.Y - a.Y) * (c.X - a.X)
			return if value > 1e-9 then 1 elseif value < -1e-9 then -1 else 0
		end
		local where
		for _, list in near do
			for one = 1, #list do
				for other = one + 1, #list do
					local p, q = list[one], list[other]
					if
						side(p[1], p[2], q[1]) * side(p[1], p[2], q[2]) < 0
						and side(q[1], q[2], p[1]) * side(q[1], q[2], p[2]) < 0
					then
						crossed += 1
						where = p[1]
					end
				end
			end
		end
		check(crossed == 0, `{what}: {crossed} crossings, one at {where and where.X}, {where and where.Y}`)
		return lines, count
	end

	test("Outline: closed lines that cut no open nook and never cross, whatever was dug", function()
		for _, id in CAVERNS do
			sound(id, Carve.Start(id), `new {id}`)
		end
		local roll = dice(1)
		for round = 1, 30 do
			local id = CAVERNS[round % #CAVERNS + 1]
			sound(id, carved(id, roll, 1 + round % 12), `strokes {round}`)
		end
		-- Nooks at random, the worst there can be
		for round = 1, 20 do
			local rock = Carve.Start("Skull")
			local nooks = {}
			for nook = 1, #rock do
				if string.byte(rock, nook) == 48 and roll(100) <= round * 5 then
					table.insert(nooks, nook)
				end
			end
			sound("Skull", Carve.Set(rock, nooks, 1), `sand {round}`)
		end
	end)

	test("Outline: pillars are holes, ways lead out, and a slanting wall is no staircase", function()
		local id = "Skull"
		local lines = Carve.Outline(id, Carve.Start(id))
		expect(#lines).toBe(2) -- its two mouths
		local lowest, highest = 0, 0
		for _, line in lines do
			check(not line.Hole)
			for _, now in line.Points do
				lowest, highest = math.min(lowest, now.Y), math.max(highest, now.Y)
			end
		end
		check(lowest < -2.9 and highest > Grid.Shape(id).Rows + 2.9, `the passages: {lowest} to {highest}`)
		-- A room with a pillar of one cell
		local nooks = {}
		for column = 11, 30 do
			for row = 11, 30 do
				if not (column >= 19 and column <= 20 and row >= 19 and row <= 20) then
					table.insert(nooks, Carve.Nook(id, column, row))
				end
			end
		end
		local rock = Carve.Set(Carve.Start(id), nooks, 1)
		lines = Carve.Outline(id, rock)
		local holes = 0
		for _, line in lines do
			holes += if line.Hole then 1 else 0
		end
		expect(#lines).toBe(4)
		expect(holes).toBe(1)
		check(not within(lines, 9.5, 9.5), "the middle of the pillar is rock")
		check(Carve.Inside(id, rock, 9.75, 7) and not Carve.Inside(id, rock, 9.5, 9.5))
		check(Carve.Inside(id, rock, 4.9, 9), "just before the wall")
		check(not Carve.Inside(id, rock, 4.5, 9) and not Carve.Inside(id, rock, 4.9, 4.9), "behind it")
		-- A slanting street: its walls turn little from piece to piece
		local street = Carve.Stroke("Chest", vec({ 4, 4 }, { 14, 14 }), 2)
		lines = Carve.Outline("Chest", Carve.Set(Carve.Start("Chest"), street, 1))
		local points = 0
		for _, line in lines do
			for _, now in line.Points do
				if now.X > 6 and now.X < 12 and now.Y > 6 and now.Y < 12 then
					points += 1
				end
			end
		end
		check(points <= 4, `{points} points along two straight slanting walls`)
	end)

	test("Outline: the same rock gives the same line, and what is far from a change stays", function()
		local roll = dice(9)
		local rock = carved("Chest", roll, 10)
		local before = {}
		for _, line in Carve.Outline("Chest", rock) do
			for _, now in line.Points do
				before[`{now.X} {now.Y}`] = true
			end
		end
		local dab = Carve.Stroke("Chest", vec({ 10, 12 }, { 11, 13 }), 2)
		local changed = Carve.Set(rock, dab, 1)
		for _, line in Carve.Outline("Chest", changed) do
			for _, now in line.Points do
				if (now.X - 10.5) ^ 2 + (now.Y - 12.5) ^ 2 > 36 then
					check(before[`{now.X} {now.Y}`], `a new point at {now.X}, {now.Y}`)
				end
			end
		end
		check(Carve.Outline("Chest", rock) == Carve.Outline("Chest", rock), "kept")
	end)

	test("Outline of a full Chest is quick", function()
		local roll = dice(3)
		local rock = Carve.Start("Chest")
		local nooks = {}
		for nook = 1, #rock do
			table.insert(nooks, nook)
		end
		local all = Carve.Set(rock, nooks, 1)
		local ragged = carved("Chest", roll, 24)
		for name, one in { all = all, ragged = ragged } do
			local times = {}
			for round = 1, 12 do
				local fresh = Carve.Set(one, { round * 100 + 7 }, 3) -- another string each time
				local begun = os.clock()
				Carve.Outline("Chest", fresh)
				times[round] = (os.clock() - begun) * 1000
			end
			table.sort(times)
			local count = 0
			for _, line in Carve.Outline("Chest", one) do
				count += #line.Points
			end
			print(
				string.format(
					"  %s: %d of %d nooks open, %d points, %.2f ms",
					name,
					openNooks(one),
					#one,
					count,
					times[6]
				)
			)
			check(times[1] < 20, `{times[1]} ms`)
		end
	end)
end
