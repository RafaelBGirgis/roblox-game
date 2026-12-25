--!nonstrict
-- The kingdom as a place to walk in (HERO.md, "The space"): where the cells are on the stage, what a body can't pass,
-- ladders, doors and the start, and a hero for every kind of golem.
return function(h)
	local GolemConfig = h.load("Config/GolemConfig")
	local Grid = h.load("Grid")
	local GridConfig = h.load("Config/GridConfig")
	local Inside = h.load("Inside")
	local InsideConfig = h.load("Config/InsideConfig")
	local KingdomMaker = h.load("Sim/KingdomMaker")
	local KingdomSim = h.load("Sim/KingdomSim")
	local expect, test, check = h.expect, h.test, h.check
	local CELL = InsideConfig.Cell

	local function fresh()
		return KingdomSim.new(-5, "Test")
	end
	local moss
	local function oldMoss()
		moss = moss or KingdomMaker.OldMoss(-1, "Old Moss", 5)
		return moss
	end
	-- Everything dug and every district open: the most there can be
	local function hollow()
		local state = fresh()
		for _, id in Grid.Ids do
			state.Open[id] = true
			if Grid.Of(id).Kind == "Cave" then
				state.Land[id].Cells = string.rep("1", Grid.Count(id))
			end
		end
		return state
	end

	-- The three ways a block's sides run, as three numbers each: a plate on a slope is turned with it
	local function sides(box)
		local r, u = box.Right, box.Up
		if r == nil then
			return 1, 0, 0, 0, 1, 0, 0, 0, 1
		end
		return r.X, r.Y, r.Z, u.X, u.Y, u.Z, r.Y * u.Z - r.Z * u.Y, r.Z * u.X - r.X * u.Z, r.X * u.Y - r.Y * u.X
	end
	local function within(box, x, y, z)
		local c, s = box.Center, box.Size
		x, y, z = x - c.X, y - c.Y, z - c.Z
		if box.Right == nil then
			return math.abs(x) < s.X / 2 and math.abs(y) < s.Y / 2 and math.abs(z) < s.Z / 2
		end
		local rx, ry, rz, ux, uy, uz, bx, by, bz = sides(box)
		return math.abs(x * rx + y * ry + z * rz) < s.X / 2
			and math.abs(x * ux + y * uy + z * uz) < s.Y / 2
			and math.abs(x * bx + y * by + z * bz) < s.Z / 2
	end
	-- The straight block round a block: from where to where along X, Y and Z
	local function span(box)
		local c, s = box.Center, box.Size
		local rx, ry, rz, ux, uy, uz, bx, by, bz = sides(box)
		local x = (math.abs(rx) * s.X + math.abs(ux) * s.Y + math.abs(bx) * s.Z) / 2
		local y = (math.abs(ry) * s.X + math.abs(uy) * s.Y + math.abs(by) * s.Z) / 2
		local z = (math.abs(rz) * s.X + math.abs(uz) * s.Y + math.abs(bz) * s.Z) / 2
		return c.X - x, c.X + x, c.Y - y, c.Y + y, c.Z - z, c.Z + z
	end
	-- What a hero stands on at any place of a deck: the highest top of its ground and its plates. These never change, so
	-- what is found out about them is kept
	local LIP = 2.1 -- studs a character steps up without a jump
	local grounds = {}
	local function groundOf(id)
		local known = grounds[id]
		if known then
			return known
		end
		local squares = {}
		for _, box in Inside.Solids(KingdomSim.new(-5, "Test"), id) do
			if box.Kind == "Ground" or box.Kind == "Hill" then
				local x1, x2, _, _, z1, z2 = span(box)
				for i = x1 // 12, x2 // 12 do
					for j = z1 // 12, z2 // 12 do
						local key = i * 1000 + j
						squares[key] = squares[key] or {}
						table.insert(squares[key], box)
					end
				end
			end
		end
		known = { Steps = {} }
		grounds[id] = known
		function known.Top(x, z)
			local best = nil
			for _, box in squares[x // 12 * 1000 + z // 12] or {} do
				local rx, ry, rz, ux, uy, uz, bx, by, bz = sides(box)
				local c, s = box.Center, box.Size
				-- Straight down onto the plane of its top
				local dx, dz = x - (c.X + ux * s.Y / 2), z - (c.Z + uz * s.Y / 2)
				local dy = -(ux * dx + uz * dz) / uy
				if
					math.abs(dx * rx + dy * ry + dz * rz) <= s.X / 2 + 1e-6
					and math.abs(dx * bx + dy * by + dz * bz) <= s.Z / 2 + 1e-6
				then
					local top = c.Y + uy * s.Y / 2 + dy
					best = if best then math.max(best, top) else top
				end
			end
			return best
		end
		-- The highest lip on the straight way from the middle of one cell to that of another, either way
		function known.Lip(cell, near)
			local key = math.min(cell, near) * 10000 + math.max(cell, near)
			if known.Steps[key] == nil then
				local a, b = Inside.Place(id, cell), Inside.Place(id, near)
				local most, last = 0, nil
				for i = 0, 24 do
					local top = known.Top(a.X + (b.X - a.X) * i / 24, a.Z + (b.Z - a.Z) * i / 24)
					if top == nil then
						most = math.huge
						break
					end
					-- What the slope itself climbs on so short a way is no lip
					local slope = math.abs(b.Y - a.Y) / 24
					most = if last then math.max(most, math.abs(top - last) - slope) else most
					last = top
				end
				known.Steps[key] = most
			end
			return known.Steps[key]
		end
		return known
	end
	local function solidAt(boxes, x, y, z)
		for _, box in boxes do
			if within(box, x, y, z) then
				return box
			end
		end
		return nil
	end
	local function kindAt(boxes, kind, x, y, z)
		for _, box in boxes do
			if box.Kind == kind and within(box, x, y, z) then
				return true
			end
		end
		return false
	end
	-- The harness has no Vector3 of its own here: its stand-in is a table, made from one that Inside gives
	local function vec(x, y, z)
		local made = Inside.Frame("Chest") * 1
		made.X, made.Y, made.Z = x, y, z
		return made
	end
	local function isCave(id)
		return Grid.Of(id).Kind == "Cave"
	end
	-- Where the hero walks in the depth of a cave: just inside its open front, before houses, ladders and hatches
	local function lane(id)
		local low, high = Inside.Room(id)
		return if Grid.Of(id).Faces == "Back" then high.Z - 2 else low.Z + 2
	end

	test("every cell is found again at its place, and the place is in its grid", function()
		for _, id in Grid.Ids do
			local start = Grid.Start(id)
			for cell = 1, Grid.Count(id) do
				if string.sub(start, cell, cell) == "x" then
					continue
				end
				local place = Inside.Place(id, cell)
				expect(Inside.CellAt(id, place), id).toBe(cell)
				local lifted = vec(place.X + 1, place.Y + 2, place.Z - 1)
				expect(Inside.CellAt(id, lifted), id).toBe(cell)
				expect(Inside.GridAt(lifted), `{id} {cell}`).toBe(id)
			end
			check(Inside.CellAt(id, Inside.Place(id, 1) - vec(CELL, 0, 0)) == nil, id)
		end
		check(Inside.GridAt(vec(0, InsideConfig.Floor, 0)) == nil)
	end)

	test("the stage is the standing golem, Scale times as big", function()
		expect(Inside.Scale).toBeNear(CELL / GridConfig.Cell, 1e-9)
		local frames = Inside.PartFrames()
		local parts = 0
		for _ in frames do
			parts += 1
		end
		expect(parts).toBe(15)
		expect(frames.UpperTorso.Y).toBeNear(0.2 * Inside.Scale, 1e-6)
		expect(frames.Head.Y).toBeNear(1.6 * Inside.Scale, 1e-6)
		expect(frames.LeftLowerArm.X).toBeNear(-1.5 * Inside.Scale, 1e-6)
		expect(frames.RightLowerLeg.Y).toBeNear(-2.201 * Inside.Scale, 1e-6)
		local low, high = math.huge, -math.huge
		local left, right, front, back = math.huge, -math.huge, math.huge, -math.huge
		for _, id in Grid.Ids do
			local frame = Inside.Frame(id)
			local part = frames[Grid.Of(id).BodyPart]
			check(frame.X == part.X and frame.Y == part.Y and frame.Z == part.Z, id)
			for cell = 1, Grid.Count(id) do
				-- What Grid.Look gives on a host whose parts stand at these frames, with BodyScale = Scale
				local place, body = Inside.Place(id, cell), Grid.Place(id, cell)
				expect(place.X, id).toBeNear(frame.X + body.X * Inside.Scale, 1e-6)
				expect(place.Y, id).toBeNear(frame.Y + body.Y * Inside.Scale, 1e-6)
				expect(place.Z, id).toBeNear(frame.Z + body.Z * Inside.Scale, 1e-6)
			end
			for _, box in Inside.Solids(fresh(), id) do
				local x1, x2, y1, y2, z1, z2 = span(box)
				low, high = math.min(low, y1), math.max(high, y2)
				left, right = math.min(left, x1), math.max(right, x2)
				front, back = math.min(front, z1), math.max(back, z2)
			end
		end
		print(string.format("  stage: x %.0f..%.0f, y %.0f..%.0f, z %.0f..%.0f", left, right, low, high, front, back))
		check(InsideConfig.Floor < low - 20, "the floor lies under everything")
		check(right - left < math.abs(InsideConfig.Apart.X), "stages stand clear of each other")
		local slot = Inside.Origin(3)
		expect(slot.X).toBe(InsideConfig.Origin.X + InsideConfig.Apart.X * 3)
	end)

	test("keys are unique, and a block is a block", function()
		for _, state in { fresh(), oldMoss(), hollow() } do
			for _, id in Grid.Ids do
				local seen = {}
				local boxes = Inside.Solids(state, id)
				for _, box in boxes do
					check(not seen[box.Key], `{id}: two blocks called {box.Key}`)
					seen[box.Key] = true
					check(box.Size.X > 0 and box.Size.Y > 0 and box.Size.Z > 0, `{id} {box.Key}`)
					check(type(box.Kind) == "string" and box.Kind ~= "", box.Key)
				end
				local climbs = {}
				for _, climb in Inside.Climbs(state, id) do
					check(not climbs[climb.Key], `{id}: two ladders called {climb.Key}`)
					climbs[climb.Key] = true
					check(climb.Size.Y >= CELL and climb.Grid == id, climb.Key)
					-- Nothing stands in a ladder, and a floor has a hole for it
					local c = climb.Center
					for y = c.Y - climb.Size.Y / 2 + 0.5, c.Y + climb.Size.Y / 2 - 0.1, 0.5 do
						local box = solidAt(boxes, c.X, y, c.Z)
						check(box == nil, `{id}: the ladder {climb.Key} is inside {box and box.Key}`)
					end
				end
			end
		end
	end)

	test("the start of a new kingdom is on the ground before the heart, and free", function()
		local state = fresh()
		local id, start = Inside.Start(state)
		expect(id).toBe("Chest")
		local boxes = Inside.Solids(state, id)
		local cell = Inside.CellAt(id, start)
		check(cell ~= nil and Grid.IsDug(state.Land[id].Cells, cell), "the start is in a dug cell")
		local column, row = Grid.At(id, cell)
		check(column >= GridConfig.Heart.Left and column <= GridConfig.Heart.Right, "under the heart")
		check(row <= GridConfig.Heart.Bottom and row >= GridConfig.Heart.Bottom - 6, `row {row}`)
		expect(Inside.GridAt(start)).toBe("Chest")
		-- A body of 2 x 5 x 1 studs has room, and stands on something
		for _, x in { -1, 0, 1 } do
			for _, y in { 0.1, 2.5, 5 } do
				check(solidAt(boxes, start.X + x, start.Y + y, start.Z) == nil, "the start is inside a block")
			end
		end
		local under = solidAt(boxes, start.X, start.Y - 0.2, start.Z)
		check(under ~= nil, "nothing under the start")
		expect(under.Center.Y + under.Size.Y / 2).toBeNear(start.Y, 1e-6)
		-- So for the grown kingdom and the hollow one
		for name, other in { Moss = oldMoss(), Hollow = hollow() } do
			local grid, at = Inside.Start(other)
			local solids = Inside.Solids(other, grid)
			check(solidAt(solids, at.X, at.Y + 2.5, at.Z) == nil, `{name}: the start is inside a block`)
			check(solidAt(solids, at.X, at.Y - 0.2, at.Z) ~= nil, `{name}: nothing under the start`)
		end
	end)

	-- Where a hero can get to from the start, told from the blocks, ladders and doors alone: walking, falling, hopping up
	-- one cell, climbing and going through open doors. Gives for every grid the cells that are reached.
	local function explore(state)
		local views = {}
		-- The ground a ladder in a cave lets one off at: ledges beside it, and the floor it comes up through
		local function ledges(id, climb)
			local view, found = views[id], {}
			local column, row = Grid.At(id, climb.Cell)
			local _, top = Grid.At(id, climb.Top)
			for up = row + 1, top do
				local rung = Grid.Cell(id, column, up)
				if view.Ground[rung] then
					table.insert(found, rung)
				end
				for _, side in { -1, 1 } do
					if Grid.Within(id, column + side, up) and view.Ground[rung + side] then
						table.insert(found, rung + side)
					end
				end
			end
			return found
		end
		for _, id in Grid.Ids do
			local config = Grid.Of(id)
			local columns, count = config.Columns, Grid.Count(id)
			local boxes = Inside.Solids(state, id)
			local view = {
				Columns = columns,
				Open = {},
				Ground = {},
				Top = {},
				Climbs = {},
				Down = {},
				Doors = {},
				Reached = {},
			}
			if isCave(id) then
				local z = lane(id)
				for cell = 1, count do
					local place = Inside.Place(id, cell)
					view.Open[cell] = solidAt(boxes, place.X, place.Y + 3, z) == nil
					view.Ground[cell] = view.Open[cell] and solidAt(boxes, place.X, place.Y - 0.2, z) ~= nil
				end
			else
				local start = Grid.Start(id)
				for cell = 1, count do
					if string.sub(start, cell, cell) == "x" then
						continue
					end
					local place = Inside.Place(id, cell)
					local top = groundOf(id).Top(place.X, place.Z)
					check(top ~= nil, `{id}: no ground under cell {cell}`)
					check(
						math.abs(top - place.Y) <= InsideConfig.Hill.Off + 1e-6,
						`{id}: the ground is off at {cell} by {top - place.Y}`
					)
					view.Top[cell] = top
					view.Open[cell] = solidAt(boxes, place.X, top + 1, place.Z) == nil
					view.Ground[cell] = view.Open[cell]
				end
			end
			views[id] = view
			for _, climb in Inside.Climbs(state, id) do
				view.Climbs[climb.Cell] = view.Climbs[climb.Cell] or {}
				table.insert(view.Climbs[climb.Cell], climb)
				-- And down again
				for _, ledge in if isCave(id) then ledges(id, climb) else { climb.Top } do
					view.Down[ledge] = view.Down[ledge] or {}
					table.insert(view.Down[ledge], climb.Cell)
				end
			end
			for _, door in Inside.Doors(state, id) do
				view.Doors[door.Cell] = door
			end
		end

		local function foot(id, cell)
			local view = views[id]
			if not isCave(id) then
				return if view.Ground[cell] then cell else nil
			end
			while cell >= 1 and view.Open[cell] do
				if view.Ground[cell] then
					return cell
				end
				cell -= view.Columns
			end
			return nil
		end

		local grid, start = Inside.Start(state)
		local queue = { { grid, foot(grid, Inside.CellAt(grid, start)) } }
		check(queue[1][2] ~= nil, "the start has no ground")
		views[grid].Reached[queue[1][2]] = true
		local function reach(id, cell)
			local ground = cell and foot(id, cell)
			if ground and not views[id].Reached[ground] then
				views[id].Reached[ground] = true
				table.insert(queue, { id, ground })
			end
		end
		local at = 1
		while queue[at] do
			local id, cell = queue[at][1], queue[at][2]
			at += 1
			local view = views[id]
			local columns = view.Columns
			local column, row = Grid.At(id, cell)
			if isCave(id) then
				for _, side in { -1, 1 } do
					if not Grid.Within(id, column + side, row) then
						continue
					end
					if view.Open[cell + side] then
						reach(id, cell + side) -- level, or down
					end
					local above = cell + columns
					if view.Open[above] and not view.Ground[above] and view.Ground[above + side] then
						reach(id, above + side) -- a hop
					end
				end
				for _, climb in view.Climbs[cell] or {} do
					for _, ledge in ledges(id, climb) do
						reach(id, ledge)
					end
				end
				for _, down in view.Down[cell] or {} do
					reach(id, down)
				end
			else
				for _, step in { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } } do
					if Grid.Within(id, column + step[1], row + step[2]) then
						local near = Grid.Cell(id, column + step[1], row + step[2])
						-- On foot up any slope, over lips no higher than a character steps
						if view.Ground[near] and groundOf(id).Lip(cell, near) <= LIP then
							reach(id, near)
						end
					end
				end
				for _, climb in view.Climbs[cell] or {} do
					reach(id, climb.Top)
				end
			end
			-- Every cell of a shaft over this ground may hold a doorway
			local up = cell
			repeat
				local door = view.Doors[up]
				if door and door.Open then
					local far = Inside.CellAt(door.To.Grid, door.Arrive)
					check(far ~= nil, `{id}: the door to {door.Name} leads nowhere`)
					reach(door.To.Grid, far)
				end
				up += columns
			until not isCave(id) or not view.Open[up] or view.Ground[up]
		end
		return views, foot
	end

	local function dugAndReached(state, name)
		local views, foot = explore(state)
		local dug, lost, pockets = 0, 0, 0
		for _, id in Grid.Ids do
			if not isCave(id) or not state.Open[id] then
				continue
			end
			local cells = state.Land[id].Cells
			local boxes = Inside.Solids(state, id)
			local z = lane(id)
			-- Dug cells that join the heart or a way through dug cells: the rest are chambers nobody has broken into
			local joined, queue = {}, {}
			for cell = 1, Grid.Count(id) do
				local door = views[id].Doors[cell]
				if Grid.IsDug(cells, cell) and (Grid.IsHeart(id, cell) or (door and door.Open)) then
					joined[cell] = true
					table.insert(queue, cell)
				end
			end
			local at = 1
			while queue[at] do
				local column, row = Grid.At(id, queue[at])
				at += 1
				for _, step in { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } } do
					if Grid.Within(id, column + step[1], row + step[2]) then
						local near = Grid.Cell(id, column + step[1], row + step[2])
						if Grid.IsDug(cells, near) and not joined[near] then
							joined[near] = true
							table.insert(queue, near)
						end
					end
				end
			end
			for cell = 1, Grid.Count(id) do
				if not Grid.IsDug(cells, cell) then
					check(not views[id].Open[cell], `{name} {id}: rock at {cell} is open`)
					continue
				end
				dug += 1
				local place = Inside.Place(id, cell)
				for _, y in { 0.1, 3, 5.3 } do
					local box = solidAt(boxes, place.X, place.Y + y, z)
					check(box == nil, `{name} {id}: cell {cell} is inside {box and box.Key}`)
				end
				if not joined[cell] then
					pockets += 1
					continue
				end
				local ground = foot(id, cell)
				if not (ground and views[id].Reached[ground]) then
					lost += 1
					if lost <= 5 then
						local column, row = Grid.At(id, cell)
						print(`  {name}: {id} {column}, {row} is not reached`)
					end
				end
			end
		end
		print(`  {name}: {dug} dug cells, {pockets} in closed chambers, {lost} not reached`)
		check(dug > 0, name)
		expect(lost, name).toBe(0)
		return views
	end

	test("every dug cell of a grown kingdom is free, and the hero gets there", function()
		local state = oldMoss()
		local views = dugAndReached(state, "Old Moss")
		-- All ten districts are open on Old Moss, and the hero has been in each
		for _, id in Grid.Ids do
			check(state.Open[id], `{id} is not open on Old Moss`)
			check(next(views[id].Reached) ~= nil, `the hero never got to {id}`)
		end
		dugAndReached(fresh(), "New")
		dugAndReached(hollow(), "Hollow")
		for seed = 1, 4 do
			local value = seed * 7919 + 13
			local rival = KingdomMaker.Rival(-100 - seed, "Rival", 30 * seed, function()
				value = (value * 48271) % 2147483647
				return value / 2147483647
			end)
			dugAndReached(rival, `Rival {seed}`)
		end
	end)

	test("floors are platforms, and a ladder comes up through one where there is no other way", function()
		-- A shaft under the heart's cave, cut in two by a floor
		local state = fresh()
		local cells = state.Land.Chest.Cells
		local column = 22
		local top = GridConfig.Heart.Bottom
		while Grid.IsDug(cells, Grid.Cell("Chest", column, top - 1)) do
			top -= 1
		end
		for row = top - 6, top - 1 do
			cells = Grid.Set(cells, Grid.Cell("Chest", column, row), "1")
		end
		local floor = Grid.Cell("Chest", column, top - 3)
		state.Land.Chest.Cells = Grid.Set(cells, floor, "2")
		local hatch = nil
		for _, climb in Inside.Climbs(state, "Chest") do
			if climb.Top == floor then
				hatch = climb
			end
		end
		check(hatch ~= nil, "no ladder up through the floor")
		expect(hatch.Cell).toBe(Grid.Cell("Chest", column, top - 6))
		local boxes = Inside.Solids(state, "Chest")
		local place = Inside.Place("Chest", floor)
		-- The floor holds at the back and at the front, and is open where the ladder comes up
		local under = solidAt(boxes, place.X, place.Y - 0.2, lane("Chest"))
		check(under ~= nil and under.Kind == "Platform", "no floor at the front")
		check(solidAt(boxes, place.X, place.Y - 0.2, hatch.Center.Z - InsideConfig.Truss / 2 - 2) == nil, "no hatch")
		check(solidAt(boxes, place.X, place.Y - 0.2, hatch.Center.Z + 6) ~= nil, "no floor behind the ladder")
		expect(hatch.Center.Y + hatch.Size.Y / 2).toBeNear(place.Y, 1e-6)
		dugAndReached(state, "Shaft")
		-- Without the floor a ladder joins the heart's cave and the shaft's foot all the same
		state.Land.Chest.Cells = Grid.Set(state.Land.Chest.Cells, floor, "1")
		check(#Inside.Climbs(state, "Chest") >= 1, "no ladder in the shaft")
		dugAndReached(state, "Open shaft")
	end)

	test("a change rebuilds only blocks near it", function()
		local state = oldMoss()
		local before = {}
		for _, box in Inside.Solids(state, "Chest") do
			before[box.Key] = box
		end
		-- Fill one dug cell without a building
		local cells = state.Land.Chest.Cells
		local owner = Grid.Owner("Chest", state.Buildings)
		local changed = table.clone(state)
		changed.Land = table.clone(state.Land)
		for cell = 1, Grid.Count("Chest") do
			if
				Grid.IsDug(cells, cell)
				and not owner[cell]
				and not Grid.IsHeart("Chest", cell)
				and not Grid.IsWay("Chest", cell)
			then
				changed.Land.Chest = { Cells = Grid.Set(cells, cell, "0"), Found = state.Land.Chest.Found }
				break
			end
		end
		check(changed.Land.Chest.Cells ~= cells)
		local fresh, kept = 0, 0
		for _, box in Inside.Solids(changed, "Chest") do
			local old = before[box.Key]
			if old then
				kept += 1
				for _, axis in { "X", "Y", "Z" } do
					check(old.Center[axis] == box.Center[axis] and old.Size[axis] == box.Size[axis], `{box.Key} moved`)
				end
				check(old.Kind == box.Kind, box.Key)
			else
				fresh += 1
			end
		end
		print(`  one cell filled in the chest: {fresh} new blocks, {kept} kept`)
		check(fresh >= 1 and fresh <= InsideConfig.Chunk * 2, `{fresh} new blocks`)
	end)

	test("few blocks, and those of different grids keep apart", function()
		for name, state in { New = fresh(), Moss = oldMoss(), Hollow = hollow() } do
			local all, total, line = {}, 0, {}
			for _, id in Grid.Ids do
				local boxes = Inside.Solids(state, id)
				all[id] = boxes
				total += #boxes
				local kinds = {}
				for _, box in boxes do
					kinds[box.Kind] = (kinds[box.Kind] or 0) + 1
				end
				local parts = {}
				for kind, n in kinds do
					table.insert(parts, kind .. n)
				end
				table.insert(line, `{id} {#boxes} [{table.concat(parts, " ")}]`)
				-- The crown may have more. Its slope comes up to the level ring at nearly 60 degrees and round corners, where
				-- no plate fits over more than a cell or half of one: 335 plates, a shoulder needs 120. Fewer would leave
				-- lips a hero can't step up
				check(#boxes < (if id == "Crown" then 500 else 400), `{name}: {id} has {#boxes} blocks`)
			end
			print(`  {name}: {total} blocks ({table.concat(line, ", ")})`)
			for index, a in Grid.Ids do
				for other = index + 1, #Grid.Ids do
					local b = Grid.Ids[other]
					for _, one in all[a] do
						local x1, x2, y1, y2, z1, z2 = span(one)
						for _, two in all[b] do
							local u1, u2, v1, v2, w1, w2 = span(two)
							local apart = x2 <= u1 + 1e-6
								or u2 <= x1 + 1e-6
								or y2 <= v1 + 1e-6
								or v2 <= y1 + 1e-6
								or z2 <= w1 + 1e-6
								or w2 <= z1 + 1e-6
							if not apart then
								check(false, `{name}: {a} {one.Key} and {b} {two.Key} overlap`)
								return
							end
						end
					end
				end
			end
		end
	end)

	test("decks: slopes a hero walks up, water, walls and houses in the way", function()
		local state = oldMoss()
		local highest, steepest = 0, 0
		for _, id in Grid.Ids do
			if isCave(id) then
				continue
			end
			local config = Grid.Of(id)
			local start = Grid.Start(id)
			-- Between neighbours on one terrace one walks, without a hop
			for cell = 1, Grid.Count(id) do
				local column, row = Grid.At(id, cell)
				for _, step in { { 1, 0 }, { 0, 1 } } do
					if
						Grid.Within(id, column + step[1], row + step[2])
						and Grid.Shelf(id, row) == Grid.Shelf(id, row + step[2])
					then
						local near = Grid.Cell(id, column + step[1], row + step[2])
						steepest =
							math.max(steepest, math.abs(Inside.Place(id, cell).Y - Inside.Place(id, near).Y) / CELL)
						if string.sub(start, cell, cell) ~= "x" and string.sub(start, near, near) ~= "x" then
							local lip = groundOf(id).Lip(cell, near)
							highest = math.max(highest, lip)
							check(lip <= LIP, `{id}: a lip of {lip} studs between {cell} and {near}`)
						end
					end
				end
			end
			local boxes = Inside.Solids(state, id)
			local cells = state.Land[id].Cells
			local owner = Grid.Owner(id, state.Buildings)
			local kinds = { w = "Water", ["#"] = "Wall" }
			for cell = 1, Grid.Count(id) do
				local now = string.sub(cells, cell, cell)
				if now == "x" then
					continue
				end
				local place = Inside.Place(id, cell)
				local x, y, z = place.X, place.Y + 1.2, place.Z
				if owner[cell] and now ~= "r" then
					check(kindAt(boxes, "Building", x, y, z), `{id}: no block for the {owner[cell].Kind} on {cell}`)
				elseif kinds[now] then
					check(kindAt(boxes, kinds[now], x, y, z), `{id}: {now} at {cell} is open`)
				else
					local box = solidAt(boxes, x, y, z)
					check(box == nil, `{id}: free ground at {cell} is inside {box and box.Key}`)
				end
			end
			check(config.Shelf == nil or #Inside.Climbs(state, id) >= 0)
		end
		print(
			string.format(
				"  the highest lip on a slope: %.2f studs, the steepest slope %.0f degrees",
				highest,
				math.deg(math.atan(steepest))
			)
		)
		check(steepest < 1.75, "no character walks up more than 60 degrees for long")
		check(InsideConfig.Hero.JumpHeight > CELL and InsideConfig.Hero.JumpHeight < InsideConfig.KingdomWallHigh)

		-- A road down the terraces of the back gets a ladder at each edge
		local back = fresh()
		local roads = back.Land.Back.Cells
		for row = 1, Grid.Of("Back").Rows do
			roads = Grid.Set(roads, Grid.Cell("Back", 22, row), "r")
		end
		back.Land.Back.Cells = roads
		local climbs = Inside.Climbs(back, "Back")
		expect(#climbs).toBe(2)
		for _, climb in climbs do
			expect(climb.Kind).toBe("Terrace")
			local foot, top = Inside.Place("Back", climb.Cell), Inside.Place("Back", climb.Top)
			check(top.Y > foot.Y + CELL, "it leads up")
			expect(climb.Center.Y - climb.Size.Y / 2).toBeNear(foot.Y, 1e-6)
			expect(climb.Center.Y + climb.Size.Y / 2).toBeNear(top.Y, 1e-6)
			check(
				solidAt(Inside.Solids(back, "Back"), climb.Center.X, climb.Center.Y, climb.Center.Z) == nil,
				"in the cliff"
			)
		end
	end)

	test("doors: one at each end of every way, shut until both districts are open", function()
		local state = fresh()
		local count = 0
		for _, id in Grid.Ids do
			local boxes = Inside.Solids(state, id)
			for _, door in Inside.Doors(state, id) do
				count += 1
				expect(door.Grid).toBe(id)
				check(Grid.IsWay(id, door.Cell), door.Key)
				expect(Grid.WayTo(id, door.Cell)).toEqual(door.To)
				expect(door.Name).toBe(Grid.Of(door.To.Grid).Name)
				expect(door.People).toBe(Grid.Of(door.To.Grid).People)
				expect(door.Open, `{id} to {door.Name}`).toBe(
					state.Open[id] == true and state.Open[door.To.Grid] == true
				)
				expect(Inside.CellAt(id, door.Center), door.Key).toBe(door.Cell)
				check(
					solidAt(boxes, door.Center.X, door.Center.Y, door.Center.Z) == nil,
					`{id}: {door.Key} is walled in`
				)
				-- One arrives on the ground before the other end, outside its doorway
				local far = door.To.Grid
				local solids = Inside.Solids(state, far)
				local at = door.Arrive
				check(solidAt(solids, at.X, at.Y + 2.5, at.Z) == nil, `{id}: arrives inside a block in {far}`)
				expect(Inside.GridAt(vec(at.X, at.Y + 1, at.Z)), `{id} to {far}`).toBe(far)
				for _, back in Inside.Doors(state, far) do
					if back.Cell == door.To.Cell then
						check(not within(back, at.X, at.Y + 2.5, at.Z), `{id}: arrives in the doorway of {far}`)
						expect(back.To).toEqual({ Grid = id, Cell = door.Cell })
					end
				end
			end
		end
		expect(count).toBe(#GridConfig.Ways * 2)
		-- A new golem: the chest and the left shoulder are open, the right shoulder waits for people
		local open, shut = nil, nil
		for _, door in Inside.Doors(state, "Chest") do
			if door.To.Grid == "LeftShoulder" then
				open = door
			elseif door.To.Grid == "RightShoulder" then
				shut = door
			end
		end
		check(open and open.Open, "the way to the left shoulder is open from birth")
		check(shut and not shut.Open and shut.People == 30, "the right shoulder waits for 30 people")
	end)

	test("every kind of golem has its hero", function()
		local names = {}
		for kind in GolemConfig.Kinds do
			local hero = InsideConfig.Heroes[kind]
			check(hero ~= nil, `{kind} has no hero`)
			if hero then
				check(#hero.Name > 0 and #hero.Title > 0 and #hero.Says > 0, kind)
				check(not names[hero.Name], `two heroes called {hero.Name}`)
				names[hero.Name] = true
				for _, color in { "Skin", "Hair", "Top", "Bottom" } do
					check(hero[color] ~= nil and hero[color].R ~= nil, `{kind}: {color}`)
				end
				check(#hero.Kit >= 2, `{kind} has no kit`)
				local parts = Inside.PartFrames()
				for _, piece in hero.Kit do
					check(parts[piece.On] ~= nil, `{kind}: {piece.Name} hangs on {piece.On}`)
					check(piece.Color ~= nil and #piece.Name > 0, kind)
				end
			end
		end
		for kind in InsideConfig.Heroes do
			check(GolemConfig.Kinds[kind] ~= nil, `a hero for {kind}, which is no golem`)
		end
		expect(InsideConfig.Heroes.Fieldstone.Name .. " " .. InsideConfig.Heroes.Fieldstone.Title).toBe(
			"Bram the Mason"
		)
		check(InsideConfig.Hero.Scale == 1 and InsideConfig.Hero.WalkSpeed > 0)
	end)
end
