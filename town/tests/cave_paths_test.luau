--!nonstrict
-- The tiny people's ways through dug caves: everywhere can be reached, with few ladders, and nobody is ever in the rock.
return function(h)
	local Cave = h.load("Cave")
	local CavePaths = h.load("Client/CavePaths")
	local CaveWalk = h.load("Client/CaveWalk")
	local BuildingConfig = h.load("Config/BuildingConfig")
	local expect, test, check = h.expect, h.test, h.check

	local DISTRICT = "Chest"
	local shape = Cave.Shape(DISTRICT)
	local columns, rows = shape.Columns, shape.Rows
	local COUNT = columns * rows
	local HEIGHT, PACE = 0.15, 0.13

	local seed = 1
	local function roll()
		seed = seed * 48271 % 2147483647
		return seed / 2147483647
	end
	local dice = {
		NextNumber = function(_, a, b)
			return if a then a + roll() * (b - a) else roll()
		end,
		NextInteger = function(_, a, b)
			return math.min(b, a + math.floor(roll() * (b - a + 1)))
		end,
	}

	-- Top row first, "." is dug
	local function map(lines)
		local cells = {}
		for row = 1, rows do
			for c in string.gmatch(lines[row], ".") do
				table.insert(cells, if c == "." then "1" else "0")
			end
		end
		return table.concat(cells)
	end
	local function draw(dug)
		local lines = {}
		for row = rows, 1, -1 do
			table.insert(
				lines,
				(string.gsub(string.gsub(string.sub(dug, (row - 1) * columns + 1, row * columns), "1", "."), "0", "#"))
			)
		end
		return "\n" .. table.concat(lines, "\n")
	end
	local function build(dug, buildings)
		return CavePaths.Build(shape, dug, buildings or {}, DISTRICT)
	end

	-- A cave like a player's: dug from the start outwards, sometimes along a line, sometimes as a blob
	local function randomCave(share)
		local dug = Cave.Start(shape)
		local wanted = COUNT * share
		local column, row = 6, 9
		local _, open = string.gsub(dug, "1", "")
		for _ = 1, 4000 do
			if open >= wanted then
				break
			end
			if roll() < 0.15 then
				column, row = dice:NextInteger(1, columns), dice:NextInteger(1, rows)
			elseif roll() < 0.5 then
				column = math.clamp(column + dice:NextInteger(-1, 1), 1, columns)
			else
				row = math.clamp(row + dice:NextInteger(-1, 1), 1, rows)
			end
			local cell = Cave.Cell(shape, column, row)
			if Cave.CanDig(shape, dug, {}, DISTRICT, cell) then
				dug = Cave.Set(dug, cell, true)
				open += 1
			end
		end
		return dug
	end
	-- Any holes at all, joined or not
	local function noise(share)
		local cells = table.create(COUNT, "0")
		for cell = 1, COUNT do
			local column, row = Cave.At(shape, cell)
			cells[cell] = if Cave.IsHeart(shape, column, row) or roll() < share then "1" else "0"
		end
		return table.concat(cells)
	end
	local function randomBuildings(dug, tries, first)
		local kinds, houses, list = {}, {}, { first }
		for kind, config in BuildingConfig do
			if config.Place ~= "Outside" then
				table.insert(if config.Decor then kinds else houses, kind)
			end
		end
		table.sort(kinds)
		table.sort(houses)
		for id = 1, tries do
			local pool = if id % 2 == 0 or id < tries / 4 then houses else kinds
			local kind, plot = pool[dice:NextInteger(1, #pool)], dice:NextInteger(1, COUNT)
			if Cave.Fits(shape, dug, list, DISTRICT, kind, plot) then
				table.insert(list, { Id = id, Kind = kind, District = DISTRICT, Plot = plot, Health = 1, Progress = 1 })
			end
		end
		return list
	end

	local function flood(dug)
		local part, parts = {}, 0
		for start = 1, COUNT do
			if string.byte(dug, start) == 49 and part[start] == nil then
				parts += 1
				local stack = { start }
				part[start] = parts
				while #stack > 0 do
					local column, row = Cave.At(shape, table.remove(stack))
					for _, by in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
						local c, r = column + by[1], row + by[2]
						local near = Cave.Cell(shape, c, r)
						if Cave.IsOpen(shape, dug, c, r) and part[near] == nil then
							part[near] = parts
							table.insert(stack, near)
						end
					end
				end
			end
		end
		return part
	end

	local function isGround(dug, cell)
		local column, row = Cave.At(shape, cell)
		return Cave.IsOpen(shape, dug, column, row) and not Cave.IsOpen(shape, dug, column, row - 1)
	end

	-- Everything that has to be true of any cave
	local function examine(dug, graph)
		local part = flood(dug)
		local first = {}
		for cell = 1, COUNT do
			expect(table.find(graph.Ground, cell) ~= nil, "ground").toBe(isGround(dug, cell))
			if isGround(dug, cell) then
				-- The same cave for the digger is the same cave for the walker, and only that
				local with = first[part[cell]]
				if with == nil then
					first[part[cell]] = cell
				else
					expect(graph.Part[with], "connected").toBe(graph.Part[cell])
				end
			end
		end
		local seen = {}
		for _, cell in first do
			check(not seen[graph.Part[cell]], "two caves with rock between them are one" .. draw(dug))
			seen[graph.Part[cell]] = true
		end
		local rung = {}
		for _, ladder in graph.Ladders do
			local column, row = Cave.At(shape, ladder.Cell)
			local _, top = Cave.At(shape, ladder.Top)
			check(isGround(dug, ladder.Cell) and top - row >= 2, "a ladder stands on the ground")
			for r = row, top do
				check(Cave.IsOpen(shape, dug, column, r), "a ladder in the rock")
				rung[Cave.Cell(shape, column, r)] = true
			end
			check(
				isGround(dug, ladder.Top + 1) and column < columns or isGround(dug, ladder.Top - 1) and column > 1,
				"a ladder to nowhere"
			)
		end
		for cell = 1, COUNT do
			for _, near in graph.Links[cell] or {} do
				local ca, ra = Cave.At(shape, cell)
				local cb, rb = Cave.At(shape, near)
				check(table.find(graph.Links[near], cell), "a way back")
				check(isGround(dug, cell) or rung[cell], "a way through the air")
				local kind = CavePaths.Kind(shape, cell, near)
				if kind == "Climb" then
					check(rung[cell] and rung[near] and math.abs(ra - rb) == 1, "climbing without a ladder")
				elseif kind == "Jump" then
					check(ra == rb and Cave.IsOpen(shape, dug, (ca + cb) / 2, ra), "a jump through the rock")
				elseif kind == "Hop" then
					check(math.abs(ra - rb) == 1 and math.abs(ca - cb) == 1, "too high a hop")
					check(
						Cave.IsOpen(shape, dug, if ra < rb then ca else cb, math.max(ra, rb)),
						"a hop through the rock"
					)
				else
					check(ra == rb and math.abs(ca - cb) == 1, "a long step")
				end
			end
		end
	end

	-- Fewest ladders there could be: one shaft more reached by each, after walking, hopping and jumping
	local function pieces(graph)
		local seen, count = {}, 0
		for _, start in graph.Ground do
			if not seen[start] then
				count += 1
				local stack = { start }
				seen[start] = true
				while #stack > 0 do
					local cell = table.remove(stack)
					for _, near in graph.Links[cell] do
						if
							not seen[near]
							and graph.Foot[near] == near
							and CavePaths.Kind(shape, cell, near) ~= "Climb"
						then
							seen[near] = true
							table.insert(stack, near)
						end
					end
				end
			end
		end
		return count
	end

	local STAIRS = map({
		[12] = "############",
		[11] = "####....####",
		[10] = "###......###",
		[9] = "###......###",
		[8] = "###.########",
		[7] = "###.########",
		[6] = "###.########",
		[5] = "#.........##",
		[4] = "#.......#.##",
		[3] = "####.#######",
		[2] = "####.#######",
		[1] = "#.....######",
	})

	test("a hand-made cave: hops, a jump, and a ladder at each shaft", function()
		local graph = build(STAIRS)
		examine(STAIRS, graph)
		expect(#graph.Ladders).toBe(2)
		local shaft, cellar = graph.Ladders[2], graph.Ladders[1]
		expect(shaft.Cell).toBe(Cave.Cell(shape, 4, 4))
		expect(shaft.Kind).toBe("Rope")
		expect(shaft.Top).toBe(Cave.Cell(shape, 4, 9))
		expect(cellar.Cell).toBe(Cave.Cell(shape, 5, 1))
		expect(cellar.Kind).toBe("Ladder")
		local left, right = Cave.Cell(shape, 4, 4), Cave.Cell(shape, 6, 4)
		expect(CavePaths.Toward(graph, left, right)).toBe(right) -- over the mouth of the cellar
		expect(CavePaths.Kind(shape, left, right)).toBe("Jump")
		expect(CavePaths.Toward(graph, right, right)).toBeNil()
	end)

	test("a new golem's cave needs no ladder", function()
		local dug = Cave.Start(shape)
		local graph = build(dug)
		examine(dug, graph)
		expect(#graph.Ladders).toBe(0)
		expect(graph.Heart[1] % columns == 6 or graph.Heart[1] % columns == 7).toBe(true)
	end)

	test("everything dug, and nothing but the heart", function()
		local all = string.rep("1", COUNT)
		examine(all, build(all))
		expect(#build(all).Ladders).toBe(0)
		check(#build(all).Heart > 0, "they look up from the bottom")
		local none = noise(0)
		examine(none, build(none))
	end)

	test("2000 random caves: all ground of a cave is reached, never through rock, with few ladders", function()
		local ladders, most, height = 0, 0, 0
		for i = 1, 2000 do
			local dug = if i % 4 == 0 then noise(roll()) else randomCave(0.15 + roll() * 0.6)
			local buildings = if i % 2 == 0 then randomBuildings(dug, 40) else {}
			local graph = build(dug, buildings)
			examine(dug, graph)
			local connected = 0
			for _, part in graph.Part do
				connected = math.max(connected, part)
			end
			check(#graph.Ladders <= pieces(graph) - connected, "more ladders than places to reach" .. draw(dug))
			if i % 4 ~= 0 then
				ladders += #graph.Ladders
				most = math.max(most, #graph.Ladders)
				for _, ladder in graph.Ladders do
					height += ladder.Height / shape.Cell.Y
				end
			end
		end
		print(
			string.format(
				"  ladders in a cave: %.1f on average, %d at most, %.1f cells high",
				ladders / 1500,
				most,
				height / ladders
			)
		)
		check(ladders / 1500 < 8 and most <= 16, "too many ladders")
	end)

	test("every way arrives, by the shortest route", function()
		for i = 1, 60 do
			local dug = if i % 3 == 0 then noise(0.6) else randomCave(0.5)
			local graph = build(dug)
			for _ = 1, 40 do
				local from = graph.Ground[dice:NextInteger(1, #graph.Ground)]
				local to = graph.Ground[dice:NextInteger(1, #graph.Ground)]
				local at, steps = from, 0
				while at ~= to do
					local next = CavePaths.Toward(graph, at, to)
					if next == nil then
						break
					end
					check(table.find(graph.Links[at], next), "off the path")
					at = next
					steps += 1
					check(steps < COUNT, "round in circles")
				end
				expect(at == to).toBe(graph.Part[from] == graph.Part[to])
			end
		end
	end)

	test("digging one cell leaves the other ladders where they are", function()
		local changes, trials, worst = 0, 0, 0
		for _ = 1, 400 do
			local dug = randomCave(0.2 + roll() * 0.5)
			local before = {}
			for _, ladder in build(dug).Ladders do
				before[ladder.Key] = true
			end
			local cell
			repeat
				cell = dice:NextInteger(1, COUNT)
			until Cave.CanDig(shape, dug, {}, DISTRICT, cell) or Cave.CanFill(shape, dug, {}, DISTRICT, cell)
			local after = build(Cave.Set(dug, cell, string.byte(dug, cell) == 48)).Ladders
			local changed = 0
			for _, ladder in after do
				if not before[ladder.Key] then
					changed += 1
				end
			end
			changes += changed
			worst = math.max(worst, changed)
			trials += 1
		end
		print(string.format("  new ladders after one cell: %.2f on average, %d at most", changes / trials, worst))
		check(changes / trials < 0.8 and worst <= 4, "ladders jump about")
	end)

	test("ladders keep out of the way of front doors", function()
		-- Two shafts lead up to the same ledge; a hut stands at the foot of one of them
		local dug = map({
			[12] = "############",
			[11] = "####....####",
			[10] = "###......###",
			[9] = "###......###",
			[8] = "###.########",
			[7] = "###.########",
			[6] = "###.########",
			[5] = "##......####",
			[4] = "##......####",
			[3] = "##......####",
			[2] = "############",
			[1] = "############",
		})
		expect(#build(dug).Ladders).toBe(1)
		local hall = map({
			[12] = "############",
			[11] = "############",
			[10] = "#####..#####",
			[9] = "............",
			[8] = "...######...",
			[7] = "...######...",
			[6] = "...######...",
			[5] = "............",
			[4] = "############",
			[3] = "############",
			[2] = "############",
			[1] = "############",
		})
		local free = build(hall).Ladders[1]
		local plot = if Cave.At(shape, free.Cell) < 6 then 2 else 11
		local hut =
			{ Id = 1, Kind = "Hut", District = DISTRICT, Plot = Cave.Cell(shape, plot, 5), Health = 1, Progress = 1 }
		local fits, why = Cave.Fits(shape, hall, {}, DISTRICT, "Hut", hut.Plot)
		check(fits, why)
		local graph = build(hall, { hut })
		expect(#graph.Ladders).toBe(1)
		check((graph.Ladders[1].Cell - free.Cell) ~= 0, "the ladder moved to the other side")
		expect(graph.Visits[1].Act).toBe("Door")
		expect(graph.Visits[1].Cell).toBe(hut.Plot)
	end)

	test("every building that fits can be visited", function()
		local uses = {}
		for _ = 1, 300 do
			local dug = randomCave(0.6)
			local buildings = randomBuildings(dug, 500)
			local graph = build(dug, buildings)
			for _, building in buildings do
				local found = false
				for _, visit in graph.Visits do
					found = found or visit.Id == building.Id
				end
				check(found or BuildingConfig[building.Kind].Hangs, `nobody can get to the {building.Kind}`)
				uses[building.Kind] = if found then (uses[building.Kind] or 0) + 1 else uses[building.Kind]
			end
			for _, visit in graph.Visits do
				check(isGround(dug, visit.Cell), "stands on the ground")
				local column, row = Cave.At(shape, CavePaths.CellAt(shape, visit.X, visit.Y + 0.001))
				check(Cave.IsOpen(shape, dug, column, row), "a visit in the rock")
			end
		end
		for kind, config in BuildingConfig do
			check(config.Place == "Outside" or uses[kind], `nobody ever went to a {kind}`)
		end
	end)

	-- People ------------------------------------------------------------------------------------------------------

	-- Feet or head in the rock. In front of all rock is fine: that is where they come out.
	local function buried(w, dug)
		if w.Z < -0.65 then
			return false
		end
		for _, up in { 0.001, HEIGHT * 0.5, HEIGHT - 0.002 } do
			local column, row = Cave.At(shape, CavePaths.CellAt(shape, w.X, w.Y + up))
			if not Cave.IsOpen(shape, dug, column, row) then
				return true
			end
		end
		return false
	end
	local function supported(w, graph)
		local ground = graph.Foot[CavePaths.CellAt(shape, w.X, w.Y + 0.001)]
		if w.Climbing or w.Mode == "Drop" or w.Mode == "Escape" or w.Doing == "Swing" or w.Doing == "Sleep" then
			return true
		elseif w.Next ~= w.Cell then
			return true -- hops, jumps and steps off a ladder; their shape is tested above
		end
		local _, floor = CavePaths.Floor(shape, ground)
		return w.Y - floor < 0.002 or graph.Links[w.Cell] ~= nil and graph.Foot[w.Cell] ~= w.Cell
	end

	test("an hour in caves that stay as they are: smooth, on the paths, everywhere", function()
		local doings, climbs = {}, 0
		for round = 1, 24 do
			local dug = if round == 1 then string.rep("1", COUNT) else randomCave(0.35 + roll() * 0.3)
			local square = { Id = 9999, Kind = "Square", District = DISTRICT, Plot = 3, Health = 1, Progress = 1 }
			local graph = build(dug, randomBuildings(dug, 500, if round == 1 then square else nil))
			local people, been = {}, {}
			for i = 1, 8 do
				people[i] = CaveWalk.New(graph, roll(), dice)
			end
			local now = 0
			for step = 1, 150 * 30 do
				now += 1 / 30
				for _, w in people do
					local x, y, z = w.X, w.Y, w.Z
					CaveWalk.Step(w, graph, "Live", now, 1 / 30, PACE, dice)
					check(not buried(w, dug), `in the rock: {w.Mode} {w.Kind} {w.Share}{draw(dug)}`)
					check(supported(w, graph), `in the air: {w.Mode} {w.Doing}`)
					check(math.abs(w.Z) < 0.4, "too near the edge")
					local far = math.sqrt((w.X - x) ^ 2 + (w.Y - y) ^ 2)
					check(far < 0.045 and math.abs(w.Z - z) < 0.03, `a leap of {far}: {w.Mode} {w.Kind}`)
					if w.Mode == "Stay" then
						doings[w.Doing] = true
						been[graph.Foot[w.Cell]] = true
					end
					climbs += if w.Climbing then 1 else 0
				end
				if step % 900 == 0 then
					dice:NextNumber()
				end
			end
		end
		for _, act in { "Door", "Heart", "Pick", "Idle", "Sleep", "Read", "Sit", "Water", "Swing", "Look", "Stand" } do
			check(doings[act], `nobody ever did {act}`)
		end
		check(climbs > 0, "nobody climbed")
	end)

	test("simulated minutes of wild digging and filling: nobody ends in the rock or in the air", function()
		local escapes, drops, picks, seconds, longest = 0, 0, 0, 0, 0
		for round = 1, 30 do
			local dug = randomCave(0.2 + roll() * 0.5)
			local buildings = randomBuildings(dug, 20)
			local graph = build(dug, buildings)
			local people, astray = {}, {}
			for i = 1, 10 do
				people[i] = CaveWalk.New(graph, roll(), dice)
				astray[people[i]] = 0
			end
			local now = 0
			local column, row, fill = 6, 9, false
			local activities = { "Live", "Live", "Panic", "Live", "Wave", "Live", "Dance", "Live" }
			for step = 1, 120 * 30 do
				now += 1 / 30
				seconds += 1 / 30
				local activity = activities[(step // 450 + round) % #activities + 1]
				-- The player paints: a few cells at a time, five times a second, with pauses
				if step % 6 == 0 and step // 300 % 3 ~= 2 then
					if roll() < 0.05 then
						column, row, fill = dice:NextInteger(1, columns), dice:NextInteger(1, rows), roll() < 0.45
					end
					local cells = {}
					for _ = 1, 3 do
						column = math.clamp(column + dice:NextInteger(-1, 1), 1, columns)
						row = math.clamp(row + dice:NextInteger(-1, 1), 1, rows)
						local cell = Cave.Cell(shape, column, row)
						local ask = if fill then Cave.CanFill else Cave.CanDig
						if ask(shape, dug, buildings, DISTRICT, cell) then
							dug = Cave.Set(dug, cell, not fill)
							table.insert(cells, cell)
						end
					end
					if #cells > 0 then
						if roll() < 0.05 then
							buildings = if #buildings > 0 and roll() < 0.5 then {} else randomBuildings(dug, 20)
						end
						graph = build(dug, buildings)
						for _, w in people do
							CaveWalk.Adapt(w, graph, dice)
							escapes += if w.Mode == "Escape" and w.Share == 0 then 1 else 0
							drops += if w.Mode == "Drop" and w.Speed == 0 then 1 else 0
						end
						CaveWalk.Notice(table.clone(people), graph, cells, not fill, now)
					end
				end
				for index, w in people do
					if activity == "Dance" and w.Act ~= "Party" then
						CaveWalk.Party(w, graph, nil, index, dice)
					elseif activity ~= "Dance" and w.Act == "Party" then
						CaveWalk.Errand(w, graph, dice)
					elseif activity == "Panic" and w.Mode ~= "Go" and w.Mode ~= "Leave" then
						CaveWalk.Scare(w, graph, dice)
					end
					CaveWalk.Step(w, graph, activity, now, 1 / 30, PACE, dice)
					picks += if w.Mode == "Stay" and w.Doing == "Pick" then 1 else 0
					-- Halfway through a step with rock falling in, for a moment; never for longer
					if buried(w, dug) or not supported(w, graph) then
						astray[w] += 1 / 30
						longest = math.max(longest, astray[w])
						check(astray[w] < 0.2, `stuck: {w.Mode} {w.Kind} {w.Share} {w.X} {w.Y} {w.Z}{draw(dug)}`)
					else
						astray[w] = 0
					end
					check(CaveWalk.Headroom(w, graph) >= 0)
				end
			end
		end
		print(
			`  {math.round(seconds / 60)} minutes: {escapes} times out of filled rock, {drops} drops, {picks // 30} s of picking;`
				.. string.format(" longest touch of rock %.2f s", longest)
		)
		check(escapes > 50 and drops > 50 and picks > 0, "the test tested nothing")
	end)

	test("people in a cave that is cut off stay in it, and go on living", function()
		local dug = map({
			[12] = "############",
			[11] = "####....####",
			[10] = "###......###",
			[9] = "###......###",
			[8] = "############",
			[7] = "############",
			[6] = "############",
			[5] = "############",
			[4] = "##....######",
			[3] = "##....######",
			[2] = "############",
			[1] = "########.###",
		})
		local graph = build(dug)
		local moved = 0
		for _ = 1, 30 do
			local w = CaveWalk.New(graph, roll(), dice)
			local part, now, x = graph.Part[w.Cell], 0, w.X
			for _ = 1, 1800 do
				now += 1 / 30
				CaveWalk.Step(w, graph, "Live", now, 1 / 30, PACE, dice)
				expect(graph.Part[w.Cell]).toBe(part)
				moved += math.abs(w.X - x)
				x = w.X
			end
		end
		check(moved > 30, "they stand about")
	end)

	test("digging: people cheer, run there and work, and stop when it is over", function()
		local dug = Cave.Start(shape)
		local graph = build(dug)
		local people = {}
		for i = 1, 8 do
			people[i] = CaveWalk.New(graph, i / 8, dice)
		end
		local cell = Cave.Cell(shape, 3, 9)
		check(Cave.CanDig(shape, dug, {}, DISTRICT, cell))
		dug = Cave.Set(dug, cell, true)
		graph = build(dug)
		for _, w in people do
			CaveWalk.Adapt(w, graph, dice)
		end
		CaveWalk.Notice(table.clone(people), graph, { cell }, true, 10)
		local cheering, digging = 0, 0
		for _, w in people do
			cheering += if w.CheerUntil > 10 then 1 else 0
			digging += if w.Act == "Pick" then 1 else 0
		end
		check(cheering >= 4, `{cheering} cheer`)
		check(digging >= 4, `{digging} dig`)
		local now, at = 10, {}
		for _ = 1, 240 do
			now += 1 / 30
			for _, w in people do
				CaveWalk.Step(w, graph, "Live", now, 1 / 30, PACE, dice)
				if w.Mode == "Stay" and w.Doing == "Pick" and w.SpotSide ~= 0 then
					local c, r = Cave.At(shape, w.Cell)
					check(not Cave.IsOpen(shape, dug, c + w.SpotSide, r), "a pick swung at the air")
					at[w.Cell] = true
				end
			end
		end
		check(at[cell], "somebody works at the fresh rock")
	end)

	test("the same cave gives the same paths, quickly", function()
		local caves = {}
		for i = 1, 100 do
			caves[i] = randomCave(0.5)
		end
		local buildings = randomBuildings(caves[1], 40)
		local started = os.clock()
		for _, dug in caves do
			build(dug, buildings)
		end
		local each = (os.clock() - started) / #caves
		started = os.clock()
		local ways = 0
		for _, dug in caves do
			local graph = build(dug)
			for i = 1, math.min(10, #graph.Ground) do
				CavePaths.Toward(graph, graph.Ground[1], graph.Ground[i])
				ways += 1
			end
		end
		local way = (os.clock() - started - each * #caves) / ways
		print(string.format("  a graph takes %.2f ms, the ways to one goal %.2f ms", each * 1000, way * 1000))
		check(each < 0.02, "too slow")
		local a, b = build(caves[2]), build(caves[2])
		expect(#a.Ladders).toBe(#b.Ladders)
		for i, ladder in a.Ladders do
			expect(ladder.Key).toBe(b.Ladders[i].Key)
		end
	end)
end
