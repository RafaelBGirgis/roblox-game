--!strict
-- Caves inside the golem. A cave district (DistrictConfig[id].Cave) is a wall of rock seen from the front, cut into
-- small square cells that the player digs out and fills again, like an ant farm. Pure, used by server and client.
--
-- Cells count from 1: along the bottom row from X- to X+, then the next row up. A cave is a string with one character per
-- cell, "1" where it is dug. A building's Plot is the cell under the middle of its floor; `Fit` in BuildingConfig says
-- how many cells it takes, always an odd number wide.
local BuildingConfig = require(script.Parent.Config.BuildingConfig)
local DistrictConfig = require(script.Parent.Config.DistrictConfig)
local Types = require(script.Parent.Types)

type Building = Types.Building
type DistrictId = Types.DistrictId
export type Shape = { Columns: number, Rows: number, Cell: Vector2 }

local Cave = {}

local OPEN, ROCK = string.byte("1"), string.byte("0")

function Cave.Shape(district: DistrictId): Shape?
	local land = DistrictConfig[district]
	return if land then land.Cave else nil
end

function Cave.Cell(shape: Shape, column: number, row: number): number
	return (row - 1) * shape.Columns + column
end

function Cave.At(shape: Shape, cell: number): (number, number)
	return (cell - 1) % shape.Columns + 1, (cell - 1) // shape.Columns + 1
end

function Cave.Within(shape: Shape, column: number, row: number): boolean
	return column >= 1 and column <= shape.Columns and row >= 1 and row <= shape.Rows
end

-- The hollow around the heart: open from birth, never filled, nothing is built in it.
function Cave.IsHeart(shape: Shape, column: number, row: number): boolean
	local middle = (shape.Columns + 1) / 2
	return math.abs(column - middle) <= 0.5 and row >= shape.Rows - 3 and row <= shape.Rows - 1
end

-- What a new golem starts with: a small round cave with the heart in it.
function Cave.Start(shape: Shape): string
	local cells = table.create(shape.Columns * shape.Rows, "0")
	local middle, height = (shape.Columns + 1) / 2, shape.Rows - 2
	for cell in cells do
		local column, row = Cave.At(shape, cell)
		local x, y = (column - middle) / 3, (row - height) / 2
		if Cave.IsHeart(shape, column, row) or x * x + y * y <= 1 then
			cells[cell] = "1"
		end
	end
	return table.concat(cells)
end

function Cave.IsOpen(shape: Shape, dug: string, column: number, row: number): boolean
	return Cave.Within(shape, column, row) and string.byte(dug, Cave.Cell(shape, column, row)) == OPEN
end

function Cave.Set(dug: string, cell: number, open: boolean): string
	return string.sub(dug, 1, cell - 1) .. (if open then "1" else "0") .. string.sub(dug, cell + 1)
end

function Cave.Valid(shape: Shape, dug: any): boolean
	return type(dug) == "string" and #dug == shape.Columns * shape.Rows and string.match(dug, "^[01]+$") ~= nil
end

-- The cells a building takes: first and last column, first and last row.
function Cave.Footprint(shape: Shape, kind: string, plot: number): (number, number, number, number)
	local column, row = Cave.At(shape, plot)
	local fit = BuildingConfig[kind].Fit or { W = 3, H = 3 }
	local reach = (fit.W - 1) / 2
	if BuildingConfig[kind].Hangs then
		return column - reach, column + reach, row - fit.H + 1, row -- its plot is the cell under the ceiling
	end
	return column - reach, column + reach, row, row + fit.H - 1
end

-- The building that takes a cell, if any.
function Cave.BuildingAt(shape: Shape, buildings: { Building }, district: DistrictId, cell: number): Building?
	local column, row = Cave.At(shape, cell)
	for _, building in buildings do
		if building.District == district then
			local left, right, bottom, top = Cave.Footprint(shape, building.Kind, building.Plot)
			if column >= left and column <= right and row >= bottom and row <= top then
				return building
			end
		end
	end
	return nil
end

-- Rock can be dug where it touches a cave, sideways, above or below.
function Cave.CanDig(
	shape: Shape,
	dug: string,
	buildings: { Building },
	district: DistrictId,
	cell: number
): (boolean, string?)
	local column, row = Cave.At(shape, cell)
	if not Cave.Within(shape, column, row) or string.byte(dug, cell) ~= ROCK then
		return false, nil
	end
	if
		not (
			Cave.IsOpen(shape, dug, column - 1, row)
			or Cave.IsOpen(shape, dug, column + 1, row)
			or Cave.IsOpen(shape, dug, column, row - 1)
			or Cave.IsOpen(shape, dug, column, row + 1)
		)
	then
		return false, "Dig from the edge of a cave."
	end
	-- Not the ground under a house, nor the ceiling a lamp hangs from
	for _, side in { 1, -1 } do
		local other = row + side
		local standing = Cave.Within(shape, column, other)
			and Cave.BuildingAt(shape, buildings, district, Cave.Cell(shape, column, other))
		if standing and (BuildingConfig[standing.Kind].Hangs == true) == (side == -1) then
			return false, `That holds up the {BuildingConfig[standing.Kind].Name}.`
		end
	end
	return true, nil
end

function Cave.CanFill(
	shape: Shape,
	dug: string,
	buildings: { Building },
	district: DistrictId,
	cell: number
): (boolean, string?)
	local column, row = Cave.At(shape, cell)
	if not Cave.IsOpen(shape, dug, column, row) then
		return false, nil
	elseif Cave.IsHeart(shape, column, row) then
		return false, "Your heart needs that space."
	end
	local standing = Cave.BuildingAt(shape, buildings, district, cell)
	if standing then
		return false, `The {BuildingConfig[standing.Kind].Name} is in the way.`
	end
	return true, nil
end

-- Whether a building fits with its floor's middle in `plot`; if not, why.
function Cave.Fits(
	shape: Shape,
	dug: string,
	buildings: { Building },
	district: DistrictId,
	kind: string,
	plot: number
): (boolean, string?)
	local left, right, bottom, top = Cave.Footprint(shape, kind, plot)
	local hangs = BuildingConfig[kind].Hangs == true
	for column = left, right do
		for row = bottom, top do
			if not Cave.IsOpen(shape, dug, column, row) then
				return false, "Dig a bigger space for that."
			elseif Cave.IsHeart(shape, column, row) then
				return false, "Your heart needs that space."
			elseif Cave.BuildingAt(shape, buildings, district, Cave.Cell(shape, column, row)) then
				return false, "Something already stands there."
			end
		end
		if hangs then
			if Cave.IsOpen(shape, dug, column, top + 1) then
				return false, "That has to hang from the rock."
			end
		elseif Cave.IsOpen(shape, dug, column, bottom - 1) then
			return false, "It needs solid rock below."
		end
	end
	return true, nil
end

-- What is buried in a cell of this town's rock. It pays once, however often the cell is dug.
export type Secret = "Ore" | "Spring" | "Fossil" | "Crystal" | "Timber"
function Cave.Secret(townId: number, district: DistrictId, cell: number): Secret?
	local seed = (math.abs(townId) % 1000003) * 31 + cell * 7919 + DistrictConfig[district].Order * 104729
	for _ = 1, 3 do
		seed = (seed % 2147483647 + 1) * 48271 % 2147483647
	end
	local dice = seed / 2147483647
	return if dice < 0.07
		then "Ore"
		elseif dice < 0.11 then "Spring"
		elseif dice < 0.15 then "Timber"
		elseif dice < 0.18 then "Crystal"
		elseif dice < 0.2 then "Fossil"
		else nil
end

return table.freeze(Cave)
