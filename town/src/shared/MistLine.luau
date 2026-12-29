--!strict
-- Where the edge of shut land runs around a place, as short straight pieces: marching squares over a grid of looks at the
-- land, with every crossing found to within a stud or two, so that the line follows the border and not the grid.
export type Piece = {
	Key: string, -- the same piece of land always has the same key
	AX: number,
	AZ: number,
	BX: number,
	BZ: number,
	ShutX: number, -- a point just behind it, on shut land
	ShutZ: number,
}

local MistLine = {}

local HALVINGS = 5

-- `isShut(x, z)`; `reach` cells to each side of the cell that (x, z) is in.
function MistLine.Around(
	isShut: (x: number, z: number) -> boolean,
	x: number,
	z: number,
	cell: number,
	reach: number
): { Piece }
	local pieces: { Piece } = {}
	local column, row = math.floor(x / cell), math.floor(z / cell)
	local looks: { [number]: { [number]: boolean } } = {}
	for i = column - reach, column + reach + 1 do
		looks[i] = {}
		for j = row - reach, row + reach + 1 do
			looks[i][j] = isShut(i * cell, j * cell)
		end
	end
	-- Between two corners of which one is shut
	local function crossing(ax: number, az: number, bx: number, bz: number, aShut: boolean): (number, number)
		local low, high = 0, 1
		for _ = 1, HALVINGS do
			local middle = (low + high) / 2
			if isShut(ax + (bx - ax) * middle, az + (bz - az) * middle) == aShut then
				low = middle
			else
				high = middle
			end
		end
		local share = (low + high) / 2
		return ax + (bx - ax) * share, az + (bz - az) * share
	end
	for i = column - reach, column + reach do
		for j = row - reach, row + reach do
			local corners = {
				{ i * cell, j * cell, looks[i][j] },
				{ (i + 1) * cell, j * cell, looks[i + 1][j] },
				{ (i + 1) * cell, (j + 1) * cell, looks[i + 1][j + 1] },
				{ i * cell, (j + 1) * cell, looks[i][j + 1] },
			} :: { { any } }
			local points: { { number } } = {}
			local shut: { any }? = nil
			for side = 1, 4 do
				local a, b = corners[side], corners[side % 4 + 1]
				if a[3] then
					shut = a
				end
				if a[3] ~= b[3] then
					local px, pz = crossing(a[1], a[2], b[1], b[2], a[3])
					table.insert(points, { px, pz })
				end
			end
			if shut == nil then
				continue
			end
			-- Four crossings are two pieces, each around one of the shut corners
			local shift = if #points == 4 and corners[1][3] then 1 else 0
			for index = 1, #points, 2 do
				local a = points[(index - 1 + shift * 3) % #points + 1]
				local b = points[(index + shift * 3) % #points + 1]
				table.insert(pieces, {
					Key = `{i} {j} {index}`,
					AX = a[1],
					AZ = a[2],
					BX = b[1],
					BZ = b[2],
					ShutX = shut[1],
					ShutZ = shut[2],
				})
			end
		end
	end
	return pieces
end

-- How far a place is from a piece, level.
function MistLine.Distance(piece: Piece, x: number, z: number): number
	local dx, dz = piece.BX - piece.AX, piece.BZ - piece.AZ
	local length = dx * dx + dz * dz
	local along = if length > 0 then math.clamp(((x - piece.AX) * dx + (z - piece.AZ) * dz) / length, 0, 1) else 0
	return math.sqrt((piece.AX + dx * along - x) ^ 2 + (piece.AZ + dz * along - z) ^ 2)
end

-- Whether a place is more than about `slack` studs inside shut land: whoever only leans into the mist is not.
function MistLine.IsFarIn(isShut: (x: number, z: number) -> boolean, x: number, z: number, slack: number): boolean
	if not isShut(x, z) then
		return false
	end
	for index = 0, 7 do
		local angle = index / 8 * math.pi * 2
		if not isShut(x + math.cos(angle) * slack, z + math.sin(angle) * slack) then
			return false
		end
	end
	return true
end

return table.freeze(MistLine)
