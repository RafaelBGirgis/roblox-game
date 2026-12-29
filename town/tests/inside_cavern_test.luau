--!nonstrict
-- CAVERNS: on
-- The six caverns on the stage a hero walks on (HERO.md and CAVERNS.md together): where their floors lie, that a hero gets
-- to every open cell and to nothing else, and that all doors lead both ways.
return function(h)
	local CavernStyle = h.load("Config/CavernStyle")
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local Inside = h.load("Inside")
	local InsideConfig = h.load("Config/InsideConfig")
	local InsideGround = h.load("InsideGround")
	local KingdomMaker = h.load("Sim/KingdomMaker")
	local KingdomSim = h.load("Sim/KingdomSim")
	local expect, test, check = h.expect, h.test, h.check

	local CELL = InsideConfig.Cell
	local CAVERNS = { "Chest", "LeftArm", "RightArm", "LeftLeg", "RightLeg", "Skull" }
	local HALF, STEP = 1.2, 2 -- of a hero's body, and between two places it is tried at

	local function vec(x, y, z)
		local made = Inside.Frame("Chest") * 1
		made.X, made.Y, made.Z = x, y, z
		return made
	end
	local function fresh()
		return KingdomSim.new(-5, "Test")
	end
	local moss = KingdomMaker.OldMoss(-1, "Old Moss", 5)
	-- Solid rock dug by hand: rooms, tunnels one cell wide, a pool across a tunnel, a pocket nobody gets to
	local function dugByHand()
		local state = fresh()
		for _, id in Grid.Ids do
			state.Open[id] = true
		end
		local cells = state.Land.Chest.Cells
		local function draw(byte, c1, r1, c2, r2)
			for row = r1, r2 do
				for column = c1, c2 do
					cells = Grid.Set(cells, Grid.Cell("Chest", column, row), byte)
				end
			end
		end
		draw(".", 1, 22, 48, 22)
		draw(".", 2, 22, 2, 44)
		draw(".", 24, 22, 24, 44)
		draw(".", 47, 22, 47, 44)
		draw(".", 30, 30, 40, 40)
		draw(".", 30, 22, 30, 30)
		draw("w", 30, 26, 30, 27)
		draw("w", 34, 33, 36, 36)
		draw(".", 6, 6, 8, 8) -- the pocket
		state.Land.Chest.Cells = cells
		return state
	end

	-- What stands on a place: the highest top of the blocks a body there would touch, and whether it can be on it at all
	local function raster(state, id)
		local low, high = Inside.Room(id)
		local around = CavernStyle.Margin * CELL
		local x0, z0 = low.X - around + STEP / 2, low.Z - around + STEP / 2
		local wide = math.floor((high.X - low.X + 2 * around) / STEP + 0.5)
		local long = math.floor((high.Z - low.Z + 2 * around) / STEP + 0.5)
		local shut, tops = table.create(wide * long, true), table.create(wide * long, -math.huge)
		for _, box in Inside.Solids(state, id) do
			local reach = if box.Kind == "Ground" then 0 else HALF
			-- A wall that lies aslant: its two axes, and how far it goes along the axes of the stage
			local turn = box.Turn or 0
			local cos, sin = math.cos(turn), math.sin(turn)
			local halfX, halfZ = box.Size.X / 2, box.Size.Z / 2
			local farX = math.abs(cos) * halfX + math.abs(sin) * halfZ
			local farZ = math.abs(sin) * halfX + math.abs(cos) * halfZ
			local x1 = math.max(0, math.ceil((box.Center.X - farX - reach - x0) / STEP + 1e-6))
			local x2 = math.min(wide - 1, math.floor((box.Center.X + farX + reach - x0) / STEP - 1e-6))
			local z1 = math.max(0, math.ceil((box.Center.Z - farZ - reach - z0) / STEP + 1e-6))
			local z2 = math.min(long - 1, math.floor((box.Center.Z + farZ + reach - z0) / STEP - 1e-6))
			for z = z1, z2 do
				for x = x1, x2 do
					if box.Turn then
						-- The body is a square: apart from the wall if it is along one of the wall's axes
						local a, b = x0 + x * STEP - box.Center.X, z0 + z * STEP - box.Center.Z
						local body = reach * (math.abs(cos) + math.abs(sin))
						if
							math.abs(a * cos - b * sin) >= halfX + body
							or math.abs(a * sin + b * cos) >= halfZ + body
						then
							continue
						end
					end
					local index = z * wide + x + 1
					if box.Kind == "Ground" then
						shut[index] = false
					end
					tops[index] = math.max(tops[index], box.Center.Y + box.Size.Y / 2)
				end
			end
		end
		return { X = x0, Z = z0, Wide = wide, Long = long, Shut = shut, Tops = tops, Floor = low.Y }
	end
	-- Everywhere a hero gets from a place, hopping up to what it can jump. Houses are not climbed: they count as shut.
	local function walk(state, id, from)
		local map = raster(state, id)
		local function index(x, z)
			local a = math.floor((x - map.X) / STEP + 0.5)
			local b = math.floor((z - map.Z) / STEP + 0.5)
			return b * map.Wide + a + 1
		end
		local first = index(from.X, from.Z)
		local been, queue = { [first] = true }, { first }
		local at = 1
		while at <= #queue do
			local here = queue[at]
			at += 1
			local a, b = (here - 1) % map.Wide, (here - 1) // map.Wide
			for _, way in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				local c, d = a + way[1], b + way[2]
				local there = d * map.Wide + c + 1
				if
					c >= 0
					and c < map.Wide
					and d >= 0
					and d < map.Long
					and not been[there]
					and not map.Shut[there]
					and map.Tops[there] <= map.Floor + InsideConfig.WaterHigh
					and map.Tops[there] - map.Tops[here] < InsideConfig.Hero.JumpHeight
				then
					been[there] = true
					table.insert(queue, there)
				end
			end
		end
		return function(place)
			return been[index(place.X, place.Z)] == true
		end, #queue, been, map
	end
	-- The same by the cells of the grid alone, four neighbours
	local function joined(state, id, from)
		local owner = Grid.Owner(id, state.Buildings)
		local cells = state.Land[id].Cells
		local been, queue = { [from] = true }, { from }
		local at = 1
		while at <= #queue do
			local column, row = Grid.At(id, queue[at])
			at += 1
			for _, way in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
				if Grid.Within(id, column + way[1], row + way[2]) then
					local near = Grid.Cell(id, column + way[1], row + way[2])
					local byte = string.sub(cells, near, near)
					if not been[near] and owner[near] == nil and byte ~= "0" and byte ~= "x" then
						been[near] = true
						table.insert(queue, near)
					end
				end
			end
		end
		return been, #queue
	end
	local function within(door, at)
		local reach = InsideConfig.Reach
		return math.abs(at.X - door.Center.X) <= door.Size.X / 2 + reach
			and math.abs(at.Y - door.Center.Y) <= door.Size.Y / 2 + reach
			and math.abs(at.Z - door.Center.Z) <= door.Size.Z / 2 + reach
	end

	test("every cavern has a floor of its own on the stage, with room for its rock, apart from all the rest", function()
		local frames = Inside.PartFrames()
		local carriers = {}
		local around = CavernStyle.Margin * CELL
		local boxes = {}
		for _, id in CAVERNS do
			local carrier = Inside.Carrier(id)
			check(frames[carrier] ~= nil and not carriers[carrier], `{id} hangs on {carrier}`)
			carriers[carrier] = true
			local low, high = Inside.Room(id)
			expect(low.Y).toBe(Inside.Frame(id).Y)
			expect(high.X - low.X).toBeNear(Grid.Of(id).Columns * CELL, 1e-6)
			expect(high.Z - low.Z).toBeNear(Grid.Of(id).Rows * CELL, 1e-6)
			check(low.Y > InsideConfig.Floor + 10, `{id} lies where a hero counts as fallen`)
			boxes[id] = { low.X - around, high.X + around, low.Z - around, high.Z + around }
		end
		for index, id in CAVERNS do
			for other = index + 1, #CAVERNS do
				local a, b = boxes[id], boxes[CAVERNS[other]]
				check(
					a[1] >= b[2] or b[1] >= a[2] or a[3] >= b[4] or b[3] >= a[4],
					`the rock of {id} and of {CAVERNS[other]} lie in each other`
				)
			end
		end
		-- Under every deck, also with the unseen walls
		local lowest = math.huge
		for _, id in Grid.Ids do
			if Grid.Of(id).Kind == "Deck" then
				expect(Inside.Carrier(id)).toBe(Grid.Of(id).BodyPart)
				for _, box in Inside.Solids(moss, id) do
					lowest = math.min(lowest, box.Center.Y - box.Size.Y / 2)
				end
			end
		end
		local top = InsideConfig.Cavern.Level + math.max(InsideConfig.Cavern.WallHigh, InsideConfig.Sky)
		print(string.format("  the lowest deck ends at %.0f, the caverns' walls at %.0f", lowest, top))
		check(lowest > top, "a cavern reaches into a deck")
		-- Whoever goes out of a mouth goes towards the neighbour: the legs and the skull lie behind the chest
		local chest = Inside.Frame("Chest")
		for _, id in { "Skull", "LeftLeg", "RightLeg" } do
			check(Inside.Frame(id).Z > chest.Z, id)
		end
		check(Inside.Frame("LeftLeg").X < chest.X and Inside.Frame("RightLeg").X > chest.X, "the legs are swapped")
		check(Inside.Frame("LeftArm").X < chest.X and Inside.Frame("RightArm").X > chest.X, "the arms are swapped")
	end)

	test("places and cells of a cavern belong together", function()
		for _, id in CAVERNS do
			for cell = 1, Grid.Count(id) do
				local place = Inside.Place(id, cell)
				expect(Inside.CellAt(id, vec(place.X + 2.9, place.Y + 3, place.Z - 2.9))).toBe(cell)
				if cell % 7 == 1 then
					expect(Inside.GridAt(vec(place.X, place.Y + 3, place.Z))).toBe(id)
				end
			end
			expect(#Inside.Climbs(moss, id)).toBe(0)
		end
	end)

	test("a hero gets to every open cell that is joined to the heart or a mouth, and to no other", function()
		for name, state in { New = fresh(), Moss = moss, Hand = dugByHand() } do
			local line = {}
			for _, id in CAVERNS do
				local cells = state.Land[id].Cells
				local from: number? = nil
				if id == "Chest" then
					from = Grid.Cell(id, GridConfig.Heart.Left, GridConfig.Heart.Bottom)
				else
					for cell = 1, #cells do
						if Grid.IsWay(id, cell) then
							from = cell
							break
						end
					end
				end
				local reached, many = joined(state, id, from)
				local gets = walk(state, id, Inside.Place(id, from))
				local walkable = Inside.Walkable(state, id)
				local missed, through = 0, 0
				for cell = 1, #cells do
					local got = gets(Inside.Place(id, cell))
					if reached[cell] then
						missed += if got then 0 else 1
						check(walkable[cell], `{name} {id}: {cell} is not walkable`)
					elseif got then
						through += 1
					end
				end
				check(missed == 0, `{name} {id}: {missed} of {many} open cells are out of reach`)
				check(through == 0, `{name} {id}: a hero walks into {through} cells of rock, houses or shut pockets`)
				table.insert(line, `{id} {many}`)
			end
			print(`  {name}: {table.concat(line, ", ")} cells walked`)
		end
	end)

	test("nobody gets out of a cavern but by its doors, however high they jump", function()
		for _, state in { fresh(), moss, dugByHand() } do
			for _, id in CAVERNS do
				local boxes = Inside.Solids(state, id)
				check(#boxes < 160, `{id}: {#boxes} blocks`)
				local _, _, been, map = walk(state, id, Inside.Doors(state, id)[1].Center)
				for index in been do
					local a, b = (index - 1) % map.Wide, (index - 1) // map.Wide
					check(a > 0 and b > 0 and a < map.Wide - 1 and b < map.Long - 1, `{id}: over the edge of the rock`)
				end
				local roof = 0
				for _, box in boxes do
					if box.Kind == "Building" then
						roof = math.max(roof, box.Size.Y)
					elseif box.Kind == "Rock" then
						expect(box.Center.Y + box.Size.Y / 2).toBe(map.Floor + InsideConfig.Cavern.WallHigh)
					end
				end
				check(roof + InsideConfig.Hero.JumpHeight < InsideConfig.Cavern.WallHigh, `{id}: a roof {roof} high`)
			end
		end
	end)

	test("doors lead through every way in both directions", function()
		local count = 0
		for name, state in { New = fresh(), Moss = moss, Hand = dugByHand() } do
			local solids, doors = {}, {}
			for _, id in Grid.Ids do
				solids[id], doors[id] = Inside.Solids(state, id), Inside.Doors(state, id)
			end
			for _, id in Grid.Ids do
				local cavern = Grid.Of(id).Kind == "Cavern"
				for _, door in doors[id] do
					count += 1
					local what = `{name}: {id} to {door.To.Grid}`
					-- In the open, and walked into from the cell of the way
					for _, box in solids[id] do
						if box.Up then
							-- A plate on a slope: the middle of the doorway is over its top
							local up, right = box.Up, box.Right
							local x, y, z =
								door.Center.X - box.Center.X, door.Center.Y - box.Center.Y, door.Center.Z - box.Center.Z
							local over = x * up.X + y * up.Y + z * up.Z
							local aside = x * right.X + y * right.Y + z * right.Z
							local along = x * (right.Y * up.Z - right.Z * up.Y)
								+ y * (right.Z * up.X - right.X * up.Z)
								+ z * (right.X * up.Y - right.Y * up.X)
							check(
								math.abs(aside) > box.Size.X / 2
									or math.abs(along) > box.Size.Z / 2
									or over > box.Size.Y / 2
									or over < -box.Size.Y / 2,
								`{what}: the doorway is inside {box.Key}`
							)
							continue
						end
						check(
							not (
									math.abs(box.Center.X - door.Center.X) < box.Size.X / 2
									and math.abs(box.Center.Y - door.Center.Y) < box.Size.Y / 2
									and math.abs(box.Center.Z - door.Center.Z) < box.Size.Z / 2
								),
							`{what}: the doorway is inside {box.Key}`
						)
					end
					if cavern then
						local gets = walk(state, id, Inside.Place(id, door.Cell))
						check(gets(door.Center), `{what}: nobody gets to the doorway`)
						expect(Inside.GridAt(vec(door.Center.X, door.Center.Y, door.Center.Z)), what).toBe(id)
					end
					-- One arrives on free ground of the other grid, in none of its doorways
					local at = door.Arrive
					local body = vec(at.X, at.Y + 3, at.Z)
					expect(Inside.GridAt(body), what).toBe(door.To.Grid)
					local under = false
					for _, box in solids[door.To.Grid] do
						local over = math.abs(box.Center.X - at.X) < box.Size.X / 2 + HALF
							and math.abs(box.Center.Z - at.Z) < box.Size.Z / 2 + HALF
						local top = box.Center.Y + box.Size.Y / 2
						local up = box.Up
						if up then
							-- A plate on a slope: as high as it is right here
							local x, z = box.Center.X + up.X * box.Size.Y / 2, box.Center.Z + up.Z * box.Size.Y / 2
							top = box.Center.Y + up.Y * box.Size.Y / 2 - ((at.X - x) * up.X + (at.Z - z) * up.Z) / up.Y
							-- It leans, so seen from above it is shorter than it is long: along its own two sides
							local right = box.Right
							local dx, dy, dz = at.X - box.Center.X, top - box.Center.Y, at.Z - box.Center.Z
							local aside = dx * right.X + dy * right.Y + dz * right.Z
							local along = dx * (right.Y * up.Z - right.Z * up.Y)
								+ dy * (right.Z * up.X - right.X * up.Z)
								+ dz * (right.X * up.Y - right.Y * up.X)
							over = math.abs(aside) < box.Size.X / 2 + HALF and math.abs(along) < box.Size.Z / 2 + HALF
						end
						check(
							not (over and top > at.Y + 2.5 and top - box.Size.Y < at.Y + 5),
							`{what}: arrives inside {box.Key}`
						)
						under = under or (over and math.abs(top - at.Y) < 2.5)
					end
					check(under, `{what}: arrives over nothing`)
					local back = nil
					for _, other in doors[door.To.Grid] do
						check(not within(other, body) and not within(other, at), `{what}: arrives in a doorway`)
						if other.Cell == door.To.Cell then
							back = other
						end
					end
					check(back ~= nil and back.To.Grid == id and back.To.Cell == door.Cell, `{what}: no way back`)
					expect(back.Open).toBe(door.Open)
					-- Looking into the cavern, away from the doorway behind
					if Grid.Of(door.To.Grid).Kind == "Cavern" then
						local face = door.Face
						check(face ~= nil and math.abs(face.X) + math.abs(face.Z) == 1, `{what}: looks nowhere`)
						local away = (back.Center.X - at.X) * face.X + (back.Center.Z - at.Z) * face.Z
						check(away < 0, `{what}: arrives looking at the door`)
					end
				end
			end
		end
		local ways = 0
		for _, way in GridConfig.Ways do
			ways += if way.Stairs then 0 else 1 -- one walks up stairs, there is no door (STOREYS.md)
		end
		expect(count).toBe(ways * 2 * 3)
	end)

	test("the start is free floor before the heart, whatever the player has built there", function()
		local full = fresh()
		local cells = full.Land.Chest.Cells
		-- Water everywhere but in the hollow and on one cell
		for cell = 1, #cells do
			if string.sub(cells, cell, cell) == "." and not Grid.IsHeart("Chest", cell) then
				cells = Grid.Set(cells, cell, "w")
			end
		end
		full.Land.Chest.Cells = cells
		for name, state in { New = fresh(), Moss = moss, Flooded = full } do
			local id, start, look = Inside.Start(state)
			expect(id).toBe("Chest")
			local cell = Inside.CellAt(id, start)
			check(cell ~= nil and Inside.Walkable(state, id)[cell], `{name}: the start is out of reach`)
			local byte = string.sub(state.Land.Chest.Cells, cell, cell)
			check(byte == "." or byte == "r", `{name}: the start is in {byte}`)
			check(look.Z > start.Z, `{name}: the heart is not ahead`)
			check(math.abs(look.X - start.X) < 40 and look.Z - start.Z < 60, `{name}: far from the heart`)
			for _, door in Inside.Doors(state, id) do
				check(not within(door, start), `{name}: in a doorway`)
			end
		end
	end)

	test("a stroke of digging changes a handful of blocks, never all of them", function()
		local state = fresh()
		local before = InsideGround.Wanted(state, "Chest").Solids
		local cells = state.Land.Chest.Cells
		local dug, most = 0, 0
		for cell = 1, #cells do
			local column, row = Grid.At("Chest", cell)
			if
				string.sub(cells, cell, cell) == "0"
				and column < 48
				and string.sub(cells, cell + 1, cell + 1) == "."
				and dug < 12
			then
				dug += 1
				state.Land.Chest.Cells = Grid.Set(state.Land.Chest.Cells, cell, ".")
				local want = InsideGround.Wanted(state, "Chest").Solids
				local add, drop = InsideGround.Diff(before, want)
				check(#add + #drop > 0, "rock went and no block changed")
				most = math.max(most, #add + #drop)
				before = want
				check(row > 0)
			end
		end
		expect(dug).toBe(12)
		check(most <= 16, `one cell changed {most} blocks`)
	end)

	test("a hero whose floor was filled or built on is put beside it", function()
		local state = fresh()
		local _, start = Inside.Start(state)
		local cell = Inside.CellAt("Chest", start)
		local body = vec(start.X, start.Y + 3, start.Z)
		check(Inside.Unstick(state, "Chest", body) == nil, "free floor is left alone")
		state.Land.Chest.Cells = Grid.Set(state.Land.Chest.Cells, cell, "0")
		local free = Inside.Unstick(state, "Chest", body)
		check(free ~= nil, "stuck in the rock")
		local other = Inside.CellAt("Chest", free)
		check(other ~= cell and string.sub(state.Land.Chest.Cells, other, other) ~= "0")
		check(math.abs(free.X - start.X) + math.abs(free.Z - start.Z) <= CELL * 2, "far away")
		check(Inside.Unstick(state, "LeftShoulder", body) == nil, "decks as ever")
	end)
end
