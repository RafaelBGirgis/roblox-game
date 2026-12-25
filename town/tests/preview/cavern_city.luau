-- The small city of cavern.luau: what is dug, where the streets run, what stands where, and the pictures taken of it.
-- Cells are column, row of the Chest as a cavern: 48 x 44, row 1 at the front (the mouth), the heart's hollow in the middle.
local City = {}

local MIDDLE_COLUMN, MIDDLE_ROW = 24.5, 22.5
local ACROSS, ALONG = 14.6, 13.2 -- half the cavern, in cells
local MAIN = 24 -- the column of the street from the mouth to the heart

-- Rock that is marked to be dug, and the bay that has just been dug, at the east side
City.Marks =
	{ { 41, 19 }, { 42, 19 }, { 41, 20 }, { 42, 20 }, { 43, 20 }, { 42, 21 }, { 43, 21 }, { 43, 22 }, { 44, 22 } }
City.Digging = { 41, 21 }

local function dug(column, row)
	local x, z = column - MIDDLE_COLUMN, row - MIDDLE_ROW
	local angle = math.atan2(z, x)
	-- An uneven round: nobody digs along a ruler
	local reach = 1
		+ 0.07 * math.sin(angle * 3 + 1)
		+ 0.05 * math.sin(angle * 5 + 2.3)
		+ 0.035 * math.sin(angle * 9 + 0.4)
	if math.abs(x / (ACROSS * reach)) ^ 2.7 + math.abs(z / (ALONG * reach)) ^ 2.7 < 1 then
		return true
	end
	-- The way in from the mouth, wider here and there
	if row <= 12 and math.abs(column - MAIN) <= (if row % 5 == 2 or row % 7 == 3 then 2 else 1) then
		return row > 1 or column == MAIN
	end
	-- A bay at the east side that has just been dug
	if column >= 40 and column <= 44 and row >= 23 and row <= 26 and not (column == 44 and row == 23) then
		return true
	end
	-- And a side chamber at the back
	return (column - 13) ^ 2 + (row - 35) ^ 2 < 9.5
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
		or (column == MAIN and row > heart.Top and row <= 33)
		or (row == 13 and column >= 15 and column <= 34)
		or (row == 23 and column >= 11 and column < heart.Left)
		or (row == 22 and column > heart.Right and column <= 39)
		or (row == 31 and column >= 14 and column <= 24)
		or (column == 14 and row >= 31 and row <= 33)
end

function City.Cells(columns, rows, heart)
	local cells = {}
	for row = 1, rows do
		for column = 1, columns do
			local inHeart = column >= heart.Left and column <= heart.Right and row >= heart.Bottom and row <= heart.Top
			local open = inHeart or dug(column, row)
			-- A pool in the side chamber
			local wet = (column - 12.5) ^ 2 + (row - 35.5) ^ 2 < 2.6
			table.insert(
				cells,
				if not open then "0" elseif wet then "w" elseif not inHeart and road(column, row, heart) then "r" else "."
			)
		end
	end
	return table.concat(cells)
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
	local floor = tools.Floor
	-- The whole cavern as the planner sees it
	local eye, look = tools.Above(24.5, 21.5, 330, 55)
	tools.Scene("cavern", eye, look, 30)
	tools.Shot("cavern-from-above", "cavern", eye, look, { Column = MAIN, Row = 8.5, Face = math.pi })
	-- Nearer: the streets before the heart
	eye, look = tools.Above(24.5, 14.5, 92, 55, -14)
	tools.Shot("cavern-city-close", "cavern", eye, look, { Column = MAIN, Row = 12.3, Face = math.pi - 0.5 })
	-- On foot: on the street from the mouth, the heart ahead
	tools.Shot("cavern-on-foot", "cavern", eye, look, {
		Column = MAIN + 0.1,
		Row = 8.6,
		Face = math.pi,
		Behind = 15,
		Up = 4.4,
		Side = 3,
		LookUp = 2,
		Ahead = 30,
		Fov = 70,
	})
	-- On foot: from the end of the east street, along it
	tools.Shot("cavern-street-end", "cavern", eye, look, {
		Column = 39.6,
		Row = 23,
		Face = math.pi / 2,
		Behind = 14,
		Up = 4,
		Side = -2,
		LookUp = 3,
		Ahead = 30,
		Fov = 70,
	})
	-- The east side, where they dig
	eye, look = tools.Above(40.5, 21.5, 118, 52, -50)
	tools.Shot("cavern-digging", "cavern", eye, look, { Column = 38.5, Row = 22, Face = -math.pi / 2 })
	-- What a new golem starts with: the round cavern around the heart, and the road to the mouth
	eye, look = tools.Above(24.5, 19, 250, 55)
	tools.Scene("new", eye, look, 30, true)
	tools.Shot("cavern-of-a-new-golem", "new", eye, look, { Column = MAIN, Row = 14, Face = math.pi })
	local _ = floor
end

return City
