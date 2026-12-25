--!strict
-- The lines of a cavern (CARVING.md): around open floor, around a higher part of the ceiling, around what is marked. All of
-- them are asked of nooks, squares of half a cell, and none is drawn along them: a line runs softly past their corners.
--
-- Places are columns and rows of cells, and may be fractions: the middle of cell 1 is 1, so nook 1 has its middle at 0.75.
-- A line is closed, its last point is followed by the first, and what it goes round lies to its left: `Out` points there.
-- Every point depends only on the nooks close by, so a stroke of digging moves only the points around it.
local CavernStyle = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.CavernStyle)

export type Line = { Vector2 }

local CavernLines = {}

local OUT_X, OUT_Z = { 0, 1, 0, -1 }, { -1, 0, 1, 0 }
local WEIGHTS = CavernStyle.Line.Weights
local REACH = (#WEIGHTS - 1) // 2
local SOFT = CavernStyle.Line.Soft

-- Where a nook has its middle, in cells
function CavernLines.Middle(nook: number): number
	return nook / 2 + 0.25
end
-- The nook at a place, in columns or rows of cells
function CavernLines.At(place: number): number
	return math.floor((place - 0.5) * 2) + 1
end

-- The lines around all nooks that are in `has`, on a field of `wide` times `long` nooks. `rest` is called now and then.
function CavernLines.Around(
	wide: number,
	long: number,
	has: { [number]: boolean },
	rest: ((work: number) -> ())?
): { Line }
	local function inside(column: number, row: number): boolean
		return column >= 1 and column <= wide and row >= 1 and row <= long and has[(row - 1) * wide + column] == true
	end
	-- An edge is a nook that is not in the set and a side of it on which one is: the nook times four, plus the side less one
	local function after(edge: number): number
		local nook, side = edge // 4, edge % 4 + 1
		local column, row = (nook - 1) % (wide + 2), (nook - 1) // (wide + 2)
		local along = side % 4 + 1
		local c, r = column + OUT_X[along], row + OUT_Z[along]
		if inside(c, r) then
			return edge - side + 1 + side % 4
		end
		local co, ro = c + OUT_X[side], r + OUT_Z[side]
		if not inside(co, ro) then
			return (ro * (wide + 2) + co + 1) * 4 + (side - 2) % 4
		end
		return (r * (wide + 2) + c + 1) * 4 + side - 1
	end
	local seen: { [number]: boolean } = {}
	local lines: { Line } = {}
	-- By rows, so that the order is always the same
	for row = 1, long do
		for column = 1, wide do
			if not has[(row - 1) * wide + column] then
				continue
			end
			for side = 1, 4 do
				local c, r = column - OUT_X[side], row - OUT_Z[side]
				local first = (r * (wide + 2) + c + 1) * 4 + side - 1
				if inside(c, r) or seen[first] then
					continue
				end
				-- Once round, along the middles of the edges
				local xs: { number }, zs: { number } = {}, {}
				local edge = first
				repeat
					seen[edge] = true
					local nook, out = edge // 4, edge % 4 + 1
					table.insert(xs, CavernLines.Middle((nook - 1) % (wide + 2)) + OUT_X[out] / 4)
					table.insert(zs, CavernLines.Middle((nook - 1) // (wide + 2)) + OUT_Z[out] / 4)
					edge = after(edge)
				until edge == first
				-- And softly: every middle is pulled towards those before and after it
				local count = #xs
				local line: Line = {}
				for i = 1, count do
					local x, z, total = 0, 0, 0
					for step = -REACH, REACH do
						local weight = WEIGHTS[step + REACH + 1]
						local other = (i + step - 1) % count + 1
						x += xs[other] * weight
						z += zs[other] * weight
						total += weight
					end
					local own = Vector2.new(xs[i], zs[i])
					local pull = Vector2.new(x / total, z / total) - own
					line[i] = own + (if pull.Magnitude > SOFT then pull.Unit * SOFT else pull)
				end
				table.insert(lines, line)
				if rest then
					rest(count // 2)
				end
			end
		end
		if rest then
			rest(1)
		end
	end
	return lines
end

-- A line that has points only where it bends, with more on its straight pieces, moved by `by`. They lie at every half column
-- or row, so that they stay where they are when the piece gets longer.
function CavernLines.Divide(line: Line, by: Vector2): Line
	local divided: Line = {}
	for index, from in line do
		local way = line[index % #line + 1] - from
		table.insert(divided, from + by)
		local long, start = way.X, from.X
		if math.abs(way.Y) > math.abs(way.X) then
			long, start = way.Y, from.Y
		end
		local sign = if long < 0 then -1 else 1
		local step = math.floor(start * 2 * sign + 0.4) + 1
		while step / 2 < start * sign + math.abs(long) - 0.2 do
			table.insert(divided, from + way * ((step / 2 - start * sign) / math.abs(long)) + by)
			step += 1
		end
	end
	return divided
end

-- Which way what a line goes round lies, at one of its points
function CavernLines.Out(line: Line, index: number): Vector2
	local count = #line
	local way = line[index % count + 1] - line[(index - 2) % count + 1]
	return if way.Magnitude < 1e-3 then Vector2.new(1, 0) else Vector2.new(way.Y, -way.X).Unit
end

-- More than 0: what lies inside the line is left out of the set, as a pillar is of the floor
function CavernLines.Area(line: Line): number
	local area = 0
	for index, place in line do
		local after = line[index % #line + 1]
		area += place.X * after.Y - after.X * place.Y
	end
	return area / 2
end

-- Which points to keep so that no other lies further than `off` from the straight way between them: the first and the
-- last always.
function CavernLines.Cuts(points: { Vector2 }, off: number): { number }
	local cuts: { number } = { 1 }
	local function cut(first: number, last: number, depth: number)
		local a, z = points[first], points[last]
		local way = z - a
		local long = way.Magnitude
		local worst, at = off, 0
		for i = first + 1, last - 1 do
			local to = points[i] - a
			local far = if long < 0.3 then to.Magnitude else math.abs(way.X * to.Y - way.Y * to.X) / long
			if far > worst then
				worst, at = far, i
			end
		end
		if at > 0 and depth < 8 then
			cut(first, at, depth + 1)
			cut(at, last, depth + 1)
		else
			table.insert(cuts, last)
		end
	end
	cut(1, #points, 0)
	return cuts
end

return table.freeze(CavernLines)
