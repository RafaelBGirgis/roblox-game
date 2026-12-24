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

local WASTE = 7 -- cells more to dig that FindRoom accepts to save room for a house
local SHUT_OFF = 6 -- cells of rock that a house may cut off from all digging, if FindRoom has a choice
local WIDE_LOOK = 16 -- how many places it tries for that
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

-- Reads a cave drawn as text, the top row first: "." is dug, anything else is rock. For caves made by hand.
function Cave.Read(shape: Shape, picture: { string }): string
	assert(#picture == shape.Rows, "a cave picture needs a line per row")
	local cells: { string } = {}
	for row = shape.Rows, 1, -1 do
		assert(#picture[row] == shape.Columns, "a cave picture needs a character per column")
		for column = 1, shape.Columns do
			table.insert(cells, if string.sub(picture[row], column, column) == "." then "1" else "0")
		end
	end
	return table.concat(cells)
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

-- How many cells must be dug to get to each cell, and that cell itself: 0 where it is open, nil where no digging leads.
-- Also the cells that buildings and the heart take, and the rock that must stay because it holds a building.
export type Survey = {
	Steps: { [number]: number },
	Taken: { [number]: boolean },
	Fixed: { [number]: boolean },
}
function Cave.Survey(shape: Shape, dug: string, buildings: { Building }, district: DistrictId): Survey
	local steps: { [number]: number } = {}
	local taken: { [number]: boolean } = {}
	local fixed: { [number]: boolean } = {}
	for _, building in buildings do
		if building.District == district then
			local left, right, bottom, top = Cave.Footprint(shape, building.Kind, building.Plot)
			local ground = if BuildingConfig[building.Kind].Hangs then top + 1 else bottom - 1
			for column = left, right do
				for row = bottom, top do
					taken[Cave.Cell(shape, column, row)] = true
				end
				if Cave.Within(shape, column, ground) then
					fixed[Cave.Cell(shape, column, ground)] = true
				end
			end
		end
	end
	local queue: { number } = {}
	for cell = 1, shape.Columns * shape.Rows do
		if string.byte(dug, cell) == OPEN then
			steps[cell] = 0
			table.insert(queue, cell)
			if Cave.IsHeart(shape, Cave.At(shape, cell)) then
				taken[cell] = true
			end
		end
	end
	local index = 1
	while index <= #queue do
		local cell = queue[index]
		index += 1
		for _, beside in Cave.Beside(shape, cell) do
			if steps[beside] == nil and not fixed[beside] then
				steps[beside] = steps[cell] + 1
				table.insert(queue, beside)
			end
		end
	end
	return { Steps = steps, Taken = taken, Fixed = fixed }
end

-- The cells left, right, below and above.
function Cave.Beside(shape: Shape, cell: number): { number }
	local column, row = Cave.At(shape, cell)
	local list: { number } = {}
	if column > 1 then
		table.insert(list, cell - 1)
	end
	if column < shape.Columns then
		table.insert(list, cell + 1)
	end
	if row > 1 then
		table.insert(list, cell - shape.Columns)
	end
	if row < shape.Rows then
		table.insert(list, cell + shape.Columns)
	end
	return list
end

type Place = { Plot: number, Cost: number, Near: number }

-- Where a building can stand after little digging, and the cells to dig for it, with a way there. nil when there is
-- no such place without filling rock in or taking something down.
function Cave.FindRoom(
	shape: Shape,
	dug: string,
	buildings: { Building },
	district: DistrictId,
	kind: string
): (number?, { number })
	local survey = Cave.Survey(shape, dug, buildings, district)
	local steps, taken, fixed = survey.Steps, survey.Taken, survey.Fixed
	local hangs = BuildingConfig[kind].Hangs == true
	local places: { Place } = {}
	for plot = 1, shape.Columns * shape.Rows do
		local left, right, bottom, top = Cave.Footprint(shape, kind, plot)
		if left < 1 or right > shape.Columns or bottom < 1 or top > shape.Rows then
			continue
		end
		local fits, rock, near = true, 0, math.huge
		local ground = if hangs then top + 1 else bottom - 1
		for column = left, right do
			fits = fits and not Cave.IsOpen(shape, dug, column, ground)
			for row = bottom, top do
				local cell = Cave.Cell(shape, column, row)
				fits = fits and not taken[cell] and not fixed[cell]
				rock += if steps[cell] == 0 then 0 else 1
				near = math.min(near, steps[cell] or math.huge)
			end
		end
		if fits and near < math.huge then
			-- A house should leave no strip along the wall that is too narrow for another
			local waste = 0
			for _, gap in { left - 1, shape.Columns - right } do
				waste += if right > left and gap >= 1 and gap <= right - left then WASTE else 0
			end
			table.insert(places, { Plot = plot, Cost = rock + math.max(0, near - 1) + waste, Near = near })
		end
	end
	table.sort(places, function(a: Place, b: Place)
		return if a.Cost == b.Cost then a.Plot > b.Plot else a.Cost < b.Cost -- high up is near the heart
	end)

	local reached = 0
	for _ in steps do
		reached += 1
	end
	local spare: number?, spareCells = nil, {} :: { number }
	for index, place in places do
		if spare and index > WIDE_LOOK then
			break
		end
		local left, right, bottom, top = Cave.Footprint(shape, kind, place.Plot)
		local ground = if hangs then top + 1 else bottom - 1
		local cells: { number } = {}
		if place.Near > 1 then
			-- A way there that does not dig away its own ground
			local from: { [number]: number } = {}
			local queue: { number } = {}
			for cell, count in steps do
				if count == 0 then
					from[cell] = 0
					table.insert(queue, cell)
				end
			end
			table.sort(queue)
			local head = 1
			local arrived: number? = nil
			while head <= #queue and arrived == nil do
				local cell = queue[head]
				head += 1
				for _, beside in Cave.Beside(shape, cell) do
					local column, row = Cave.At(shape, beside)
					local wide = column >= left and column <= right
					if from[beside] or fixed[beside] or (wide and row == ground) then
						continue
					end
					from[beside] = cell
					if wide and row >= bottom and row <= top then
						arrived = cell
						break
					end
					table.insert(queue, beside)
				end
			end
			if arrived == nil then
				continue
			end
			local cell = arrived
			while from[cell] ~= 0 do
				table.insert(cells, 1, cell)
				cell = from[cell]
			end
		end
		for row = top, bottom, -1 do
			for column = left, right do
				local cell = Cave.Cell(shape, column, row)
				if steps[cell] ~= 0 then
					table.insert(cells, cell)
				end
			end
		end
		-- Rather not where its ground would shut off the rock beyond
		local after = dug
		for _, cell in cells do
			after = Cave.Set(after, cell, true)
		end
		local with = table.clone(buildings)
		table.insert(
			with,
			{ Id = 0, Kind = kind, District = district, Plot = place.Plot, Health = 1, Progress = 0 } :: Building
		)
		local still = 0
		for _ in Cave.Survey(shape, after, with, district).Steps do
			still += 1
		end
		if reached - still <= (right - left + 1) + SHUT_OFF then
			return place.Plot, cells
		elseif spare == nil then
			spare, spareCells = place.Plot, cells
		end
	end
	return spare, spareCells
end

-- What is buried in a cell of this town's rock. It pays once, however often the cell is dug.
export type Secret = "Ore" | "Spring" | "Fossil" | "Crystal" | "Timber"
function Cave.Secret(townId: number, district: DistrictId, cell: number): Secret?
	local seed = ((math.abs(townId) % 1000003) * 31 + cell * 7919 + DistrictConfig[district].Order * 104729) % 2 ^ 32
	-- Neighbours in the rock must not have neighbouring luck
	for _ = 1, 4 do
		seed = bit32.bxor(seed, bit32.rshift(seed, 15)) * 1103515 % 2 ^ 32
	end
	local dice = bit32.bxor(seed, bit32.rshift(seed, 13)) / 2 ^ 32
	return if dice < 0.07
		then "Ore"
		elseif dice < 0.11 then "Spring"
		elseif dice < 0.15 then "Timber"
		elseif dice < 0.18 then "Crystal"
		elseif dice < 0.2 then "Fossil"
		else nil
end

return table.freeze(Cave)
