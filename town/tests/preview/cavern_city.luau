-- The small city of cavern.luau: what is dug, where the streets run, what stands where, and the pictures taken of it.
-- Cells are column, row of the Chest as a cavern: 48 x 44, row 1 at the front (the mouth), the heart's hollow in the middle.
local City = {}

local MAIN = 24 -- the column of the street from the mouth to the heart

-- Places are columns and rows of cells and may be fractions; the middle of cell 1 is 1.
local function near(x, z, points)
	-- How far a place is from a path: { column, row, half its width there }, less that width
	local best = math.huge
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local wx, wz = b[1] - a[1], b[2] - a[2]
		local share = math.clamp(((x - a[1]) * wx + (z - a[2]) * wz) / (wx * wx + wz * wz), 0, 1)
		local far = math.sqrt((x - a[1] - wx * share) ^ 2 + (z - a[2] - wz * share) ^ 2)
		best = math.min(best, far - (a[3] + (b[3] - a[3]) * share))
	end
	return best
end
local function blob(x, z, column, row, across, along, seed)
	local dx, dz = x - column, z - row
	local angle = math.atan2(dz, dx)
	local reach = 1
		+ 0.1 * math.sin(angle * 2 + seed)
		+ 0.075 * math.sin(angle * 3 + seed * 2.3)
		+ 0.05 * math.sin(angle * 5 + seed * 3.1)
		+ 0.025 * math.sin(angle * 9 + seed)
	return (math.sqrt((dx / across) ^ 2 + (dz / along) ^ 2) - reach) * math.min(across, along)
end

-- The way in from the mouth, low and a little crooked; the tunnel that winds from the great hall to the small one
local WAY_IN = { { 24, 1, 0.6 }, { 24, 3, 1.4 }, { 24.4, 6, 1.7 }, { 23.7, 9, 1.6 }, { 24, 12, 2.4 } }
local TUNNEL = {
	{ 37, 22, 1.8 },
	{ 41, 21.7, 1.5 },
	{ 44.6, 23.2, 1.45 },
	{ 45.2, 26.6, 1.4 },
	{ 43, 29.6, 1.5 },
	{ 42.4, 32.6, 1.4 },
	{ 44, 35.4, 1.5 },
	{ 42.4, 39, 1.8 },
}
-- Bays that were dug on, and pillars that were left
local BAYS =
	{ { 8.4, 21.5, 3.2, 2.6, 2 }, { 12.6, 35.4, 3.6, 3, 4 }, { 34, 35.6, 2.8, 2.6, 1 }, { 13.6, 8.6, 2.8, 2.2, 3 } }
local PILLARS = { { 29.4, 34.6, 0.95 }, { 11.6, 28.6, 1.1 }, { 37, 27.4, 0.8 } }

-- The level of the ceiling at a place, 0 in rock
local function at(x, z)
	local hall = blob(x, z, 24.2, 22.6, 15.6, 14, 1.3)
	for _, bay in BAYS do
		hall = math.min(hall, blob(x, z, table.unpack(bay)))
	end
	for _, pillar in PILLARS do
		hall = math.max(hall, pillar[3] - math.sqrt((x - pillar[1]) ^ 2 + (z - pillar[2]) ^ 2))
	end
	if hall < 0 then
		-- Highest over the heart; the bays are still low
		if blob(x, z, 24.8, 22, 10.6, 9.4, 0.4) < 0 then
			return 4
		elseif blob(x, z, 24.2, 22.4, 13.2, 11.8, 1.1) < 0 then
			return 3
		elseif blob(x, z, 24.2, 22.6, 14.9, 13.3, 1.3) < 0 then
			return 2
		end
		return 1
	end
	local small = blob(x, z, 38.6, 39.4, 4.6, 3.3, 5)
	if small < 0 then
		return if blob(x, z, 38.4, 39.4, 3.6, 2.6, 5) < 0 then 2 else 1
	end
	return if near(x, z, WAY_IN) < 0 or near(x, z, TUNNEL) < 0 then 1 else 0
end

-- Rock that is marked to be dug: a stroke of the brush that makes the bay in the west go on. Ceiling that is marked to be
-- raised: over the bay itself. Both as nooks.
local function stroke(columns, rows, wanted)
	local list = {}
	for row = 1, rows * 2 do
		for column = 1, columns * 2 do
			local x, z = column / 2 + 0.25, row / 2 + 0.25
			if wanted(x, z) then
				table.insert(list, (row - 1) * columns * 2 + column)
			end
		end
	end
	return list
end
-- What the player draws in the pictures of cavernview.luau, as columns and rows: from the open floor into the rock at the
-- far end, and over the low ceiling along the wall
City.Strokes = {
	Dig = { { 27, 34 }, { 28.5, 35.5 }, { 30, 37 }, { 32, 37.6 }, { 33.5, 37 } },
	Raise = { { 38, 17 }, { 38.8, 18.5 }, { 39.2, 20 }, { 39, 21 } },
}
function City.Dig(columns, rows)
	return stroke(columns, rows, function(x, z)
		return at(x, z) == 0 and near(x, z, { { 6.8, 24, 1.5 }, { 5.8, 27.5, 1.5 }, { 7.8, 30.4, 1.6 } }) < 0
	end)
end
function City.Raise(columns, rows)
	return stroke(columns, rows, function(x, z)
		return at(x, z) == 1 and near(x, z, { { 7.6, 20.3, 1.5 }, { 9, 22, 1.5 } }) < 0
	end)
end

local function road(column, row, heart)
	local ring = (column == heart.Left - 1 or column == heart.Right + 1)
			and row >= heart.Bottom - 1
			and row <= heart.Top + 1
		or (row == heart.Bottom - 1 or row == heart.Top + 1)
			and column >= heart.Left - 1
			and column <= heart.Right + 1
	return ring
		or (column == MAIN and row < heart.Bottom)
		or (column == MAIN and row > heart.Top and row <= 32)
		or (row == 13 and column >= 16 and column <= 33)
		or (row == 23 and column >= 11 and column < heart.Left)
		or (row == 22 and column > heart.Right and column <= 41)
		or (row == 31 and column >= 15 and column <= 24)
end

-- The cells and the nooks (CARVING.md) of the city
function City.Land(columns, rows, heart)
	local nooks = {}
	local function inHeart(column, row)
		return column >= heart.Left and column <= heart.Right and row >= heart.Bottom and row <= heart.Top
	end
	for row = 1, rows * 2 do
		for column = 1, columns * 2 do
			local level = at(column / 2 + 0.25, row / 2 + 0.25)
			local c, r = (column + 1) // 2, (row + 1) // 2
			if level == 0 and (inHeart(c, r) or (c == MAIN and r == 1)) then
				level = 1
			end
			table.insert(nooks, tostring(level))
		end
	end
	local cells = {}
	for row = 1, rows do
		for column = 1, columns do
			local first = (row * 2 - 2) * columns * 2 + column * 2 - 1
			local open = nooks[first] ~= "0"
				and nooks[first + 1] ~= "0"
				and nooks[first + columns * 2] ~= "0"
				and nooks[first + columns * 2 + 1] ~= "0"
			-- A pool in the bay at the back
			local wet = (column - 11.7) ^ 2 + (row - 36) ^ 2 < 2.6
			table.insert(
				cells,
				if not open
					then "0"
					elseif wet then "w"
					elseif not inHeart(column, row) and road(column, row, heart) then "r"
					else "."
			)
		end
	end
	return table.concat(cells), table.concat(nooks)
end

-- The same as cells alone, for tests that know no nooks
function City.Cells(columns, rows, heart)
	return (City.Land(columns, rows, heart))
end

-- A timber floor over a part of it (STOREYS.md), wherever the ceiling is high enough: from the landing of its stairs to the
-- west, along that side and across the back. `start`: its cells as the stairs bring them (Grid.Start)
function City.Storey(columns, rows, nooks, start, needs)
	local cells = {}
	for row = 1, rows do
		for column = 1, columns do
			local first = (row * 2 - 2) * columns * 2 + column * 2 - 1
			local high = true
			for _, nook in { first, first + 1, first + columns * 2, first + columns * 2 + 1 } do
				high = high and tonumber(string.sub(nooks, nook, nook)) >= needs
			end
			local wanted = (row >= 14 and row <= 18 and column <= 24) or column <= 18 or row >= 28
			local paved = (row == 17 and column >= 15 and column <= 24)
				or (column == 15 and row >= 17 and row <= 30)
				or (row == 30 and column >= 15)
			local cell = (row - 1) * columns + column
			local already = string.sub(start, cell, cell)
			table.insert(
				cells,
				if already ~= "x" then already elseif not (high and wanted) then "x" elseif paved then "r" else "."
			)
		end
	end
	return table.concat(cells)
end

-- What stands up there; `put` as in City.Build, on the storey
function City.BuildStorey(put)
	put("House", 13, 20, nil, 2)
	put("Bakery", 18, 15)
	put("House", 13, 24)
	put("Tavern", 18, 32)
	put("House", 22, 32, nil, 2)
	put("House", 26, 32)
	put("Weaver", 30, 32)
	put("House", 18, 28)
	put("Lantern", 20, 18)
	put("Lantern", 16, 22)
	put("Lantern", 20, 29)
	put("Lantern", 24, 29)
	put("Lantern", 28, 29)
	put("Lantern", 32, 29)
	put("Bench", 16, 25)
	put("Bench", 26, 29)
end

-- `put(kind, column, row, turn?, level?)`: the middle cell of the building
function City.Build(put)
	-- Along the cross street, between it and the ring around the heart
	put("House", 16, 15, nil, 2)
	put("House", 20, 15)
	put("Bakery", 27, 15)
	put("Tavern", 31, 15)
	put("House", 34, 17)
	-- Before it, beside the way in
	put("House", 21, 11)
	put("DripWell", 27, 11)
	put("Cookhouse", 31, 11)
	put("House", 17, 11)
	-- West: what the rock gives
	put("MushroomCellar", 15, 21)
	put("Quarry", 14, 25)
	put("House", 17, 19)
	-- East: workshops
	put("Toolsmith", 32, 20)
	put("Weaver", 36, 20)
	put("House", 32, 24, nil, 2)
	put("House", 36, 24)
	-- Behind the heart
	put("Market", 22, 29)
	put("House", 26, 30)
	put("Storehouse", 30, 30)
	put("House", 18, 33)
	-- Small things
	put("Lantern", 23, 17)
	put("Lantern", 25, 12)
	put("Lantern", 30, 23)
	put("Lantern", 19, 24)
	put("Lantern", 25, 28)
	put("Lantern", 15, 30)
	put("Lantern", 38, 21)
	put("Statue", 22, 17)
	put("Bench", 26, 13)
	put("GlowCaps", 11, 33)
	put("GlowCaps", 15, 37)
	put("Fern", 10, 36)
	put("Fern", 37, 14)
	put("GlowCaps", 38, 28)
	put("Bench", 30, 27)
end

function City.Shots(tools)
	-- The whole cavern as the planner sees it
	local eye, look = tools.Above(26, 21.5, 322, 56)
	tools.Scene("cavern", eye, look, 30)
	tools.Shot("cavern-from-above", "cavern", eye, look, { Column = MAIN, Row = 8.5, Face = math.pi })
	tools.Shot(
		"ceilings-from-above",
		"cavern",
		eye,
		look,
		{ Column = MAIN, Row = 8.5, Face = math.pi, Ceilings = true }
	)
	-- Nearer: the streets before the heart
	eye, look = tools.Above(24.5, 15.5, 104, 48, -16)
	tools.Shot("streets-close", "cavern", eye, look, { Column = MAIN, Row = 12.3, Face = math.pi - 0.5 })
	-- On foot in the high hall, along the ring street to the heart
	tools.Shot("high-hall-on-foot", "cavern", eye, look, {
		Column = 24.5,
		Row = 15.75,
		Face = math.pi - 0.1,
		Behind = 15,
		Up = 1.2,
		Side = 3,
		LookUp = 9,
		Ahead = 30,
		Fov = 70,
	})
	-- On foot: out of the low way in, the hall before him
	tools.Shot("out-of-the-tunnel", "cavern", eye, look, {
		Column = 24.1,
		Row = 7.4,
		Face = math.pi,
		Behind = 14,
		Up = 2.5,
		Side = 1.5,
		LookUp = 5,
		Ahead = 30,
		Fov = 70,
	})
	-- From the end of the street in the west, along it
	tools.Shot("street-end-on-foot", "cavern", eye, look, {
		Column = 38.4,
		Row = 22.1,
		Face = math.pi / 2,
		Behind = 14,
		Up = 2,
		Side = -2,
		LookUp = 7,
		Ahead = 30,
		Fov = 70,
	})
	-- His back to a wall, so that the camera stands in the rock; and inside the low tunnel in the east
	tools.Shot("back-to-the-wall", "cavern", eye, look, {
		Column = 24.1,
		Row = 8.6,
		Face = math.pi / 2,
		Behind = 15,
		Up = 6,
		Side = 0,
		LookUp = 1,
		Ahead = 14,
		Fov = 70,
	})
	tools.Shot("in-the-low-tunnel", "cavern", eye, look, {
		Column = 42.8,
		Row = 31.2,
		Face = math.pi,
		Behind = 14,
		Up = 4,
		Side = 1,
		LookUp = 1,
		Ahead = 20,
		Fov = 70,
	})
	-- The west side, where they dig
	eye, look = tools.Above(11, 24, 120, 52, 40)
	tools.Shot("digging-from-above", "cavern", eye, look, { Column = 13, Row = 22, Face = -math.pi / 2 })
	tools.Shot("digging-on-foot", "cavern", eye, look, {
		Column = 9.7,
		Row = 24.3,
		Face = math.pi / 2 + 0.1,
		Behind = 13,
		Up = 2,
		Side = 2,
		LookUp = 2,
		Ahead = 30,
		Fov = 70,
	})
	-- Floors above each other: the second one as the planner sees it, what is under it dimmed
	eye, look = tools.Above(23, 23, 300, 52, 14)
	tools.Scene("storey-above", eye, look, 30, false, "Above")
	tools.Shot(
		"storey-from-above",
		"storey-above",
		eye,
		look,
		{ Column = 22, Row = 17, Face = math.pi / 2, On = "Chest2" }
	)
	eye, look = tools.Above(21, 17, 110, 44, 20)
	tools.Shot("storey-stairs-close", "storey-above", eye, look, { Column = 23.9, Row = 17.6, Face = 2, On = "Chest2" })
	-- On foot: up there along the street, down over the railing at the heart, and from below
	eye, look = tools.Above(20, 22, 60, 30, 40)
	tools.Scene("storey-foot", eye, look, 30, false, "Foot")
	tools.Shot("storey-on-foot", "storey-foot", eye, look, {
		Column = 23.2,
		Row = 16.8,
		Face = math.pi / 2 + 0.25,
		Behind = 14,
		Up = 3,
		Side = 2,
		LookUp = 1,
		Ahead = 30,
		Fov = 70,
		On = "Chest2",
	})
	tools.Shot("storey-over-the-railing", "storey-foot", eye, look, {
		Column = 17.4,
		Row = 24,
		Face = -math.pi / 2 - 0.2,
		Behind = 13,
		Up = 5,
		Side = 3,
		LookUp = -4,
		Ahead = 30,
		Fov = 70,
		On = "Chest2",
	})
	tools.Shot("storey-from-below", "storey-foot", eye, look, {
		Column = 23.9,
		Row = 11.6,
		Face = math.pi - 0.15,
		Behind = 14,
		Up = 0,
		Side = 2,
		LookUp = 12,
		Ahead = 30,
		Fov = 70,
	})
	tools.Shot("storey-stairs-on-foot", "storey-foot", eye, look, {
		Column = 23.6,
		Row = 18,
		Face = -math.pi / 2,
		Behind = 14,
		Up = 2,
		Side = 5,
		LookUp = 6,
		Ahead = 16,
		Fov = 70,
	})
	-- What a new golem starts with: the round cavern around the heart, and the road to the mouth
	eye, look = tools.Above(24.5, 19, 250, 55)
	tools.Scene("new", eye, look, 30, true)
	tools.Shot("cavern-of-a-new-golem", "new", eye, look, { Column = MAIN, Row = 14, Face = math.pi })
	tools.Shot("hollow-of-a-new-golem", "new", eye, look, {
		Column = 21,
		Row = 19.5,
		Face = math.pi - 0.4,
		Behind = 14,
		Up = 2,
		Side = 1.5,
		LookUp = 3,
		Ahead = 30,
		Fov = 70,
	})
end

return City
