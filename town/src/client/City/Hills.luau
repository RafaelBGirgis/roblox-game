--!strict
-- What makes the open land look grown and not laid out in squares: the hills of GridConfig, strokes of road or river that
-- run in slants and follow the ground up and down, and meadow that bulges over a deck's straight edge. The grid itself
-- does not change: a stroke never leaves the cells it was painted on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local LandStyle = require(Shared.Config.LandStyle)
local StyleConfig = require(Shared.Config.StyleConfig)

local Kit = require(script.Parent.Parent.Town.Kit)
local Land = require(script.Parent.Land)

type GridId = GridConfig.GridId
type Has = Land.Has
-- A straight piece, in cells: whole numbers are the middles of cells
export type Stroke = { C1: number, R1: number, C2: number, R2: number }

local CELL = GridConfig.Cell
local LAND = StyleConfig.Land
local HILLS = LandStyle.Hills
local ON: Kit.Options = table.freeze({ Level = 1 }) :: any
local between = Land.Between

local Hills = {}

-- Strokes ------------------------------------------------------------------------------------------------------------

-- Where a road one cell wide bends, it goes from the middle of one side of the cell to the middle of the other; a line of
-- bends becomes one slanting road. `skip` are cells that are drawn otherwise (squares).
function Hills.Strokes(columns: number, rows: number, has: Has, skip: Has): { Stroke }
	local strokes: { Stroke } = {}
	local function on(c: number, r: number): boolean
		return c >= 1 and c <= columns and r >= 1 and r <= rows and has(c, r)
	end
	-- For a bend: towards which neighbours it leads
	local function bend(c: number, r: number): (number, number)
		if not on(c, r) or skip(c, r) then
			return 0, 0
		end
		local left, right, front, back = on(c - 1, r), on(c + 1, r), on(c, r - 1), on(c, r + 1)
		if left == right or front == back then
			return 0, 0
		end
		return if right then 1 else -1, if back then 1 else -1
	end

	for along = 1, 2 do
		local alongX = along == 1
		for line = 1, if alongX then rows else columns do
			local first: number? = nil
			for i = 1, (if alongX then columns else rows) + 1 do
				local c, r = if alongX then i else line, if alongX then line else i
				if on(c, r) then
					first = first or i
					continue
				elseif first == nil then
					continue
				end
				local a, z = first :: number, i - 1
				first = nil
				local function bends(at: number): boolean
					return (bend(if alongX then at else line, if alongX then line else at)) ~= 0
				end
				local alone = a == z
				if alone and (not alongX or bends(a) or on(a, line - 1) or on(a, line + 1)) then
					continue
				end
				local from, to = if bends(a) then a + 0.5 else a, if bends(z) then z - 0.5 else z
				local squares = true
				for at = a, z do
					squares = squares and skip(if alongX then at else line, if alongX then line else at)
				end
				if to < from or squares or (to == from and not alone) then
					continue
				end
				table.insert(
					strokes,
					if alongX
						then { C1 = from, R1 = line, C2 = to, R2 = line }
						else { C1 = line, R1 = from, C2 = line, R2 = to }
				)
			end
		end
	end

	-- The bends, each line of them as one
	local done: { [number]: boolean } = {}
	for r = 1, rows do
		for c = 1, columns do
			local dx, dz = bend(c, r)
			if dx == 0 or done[(r - 1) * columns + c] then
				continue
			end
			-- From the side in X to the side in Z. Both ends may go on into another bend that slants the same way
			local function follow(cell: { number }, sideways: boolean): (number, number)
				local x, z = cell[1], cell[2]
				local bx, bz = dx, dz
				while true do
					done[(z - 1) * columns + x] = true
					local nx, nz = if sideways then x + bx else x, if sideways then z else z + bz
					local ax, az = bend(nx, nz)
					if ax ~= -bx or az ~= -bz or done[(nz - 1) * columns + nx] then
						return if sideways then x + bx / 2 else x, if sideways then z else z + bz / 2
					end
					x, z, bx, bz = nx, nz, ax, az
					sideways = not sideways
				end
			end
			local c1, r1 = follow({ c, r }, true)
			local c2, r2 = follow({ c, r }, false)
			table.insert(strokes, { C1 = c1, R1 = r1, C2 = c2, R2 = r2 })
		end
	end
	return strokes
end

-- Lays a stroke on the ground: one piece where that is flat, else as few as follow the hill. `place` gives where a point in
-- cells is, without its hill; `rise` the hill there. Every piece is a frame on the ground whose Z runs along it, and its length.
-- `level` says that there is no hill under it, which saves looking.
function Hills.Drape(
	stroke: Stroke,
	place: (column: number, row: number) -> Vector3,
	rise: (column: number, row: number) -> number,
	each: (frame: CFrame, long: number) -> (),
	level: boolean?,
	near: number? -- how far a piece may be off the ground
)
	local most = near or HILLS.Close
	local dc, dr = stroke.C2 - stroke.C1, stroke.R2 - stroke.R1
	local cells = math.sqrt(dc * dc + dr * dr)
	local count = math.max(1, math.ceil(cells / HILLS.Sample))
	-- The ground at every look, once
	local heights: { number } = {}
	local flat = true
	for i = 0, count do
		local high = if level then 0 else rise(stroke.C1 + dc * i / count, stroke.R1 + dr * i / count)
		heights[i + 1] = high
		flat = flat and high == 0
	end
	local function point(i: number): Vector3
		return place(stroke.C1 + dc * i / count, stroke.R1 + dr * i / count) + Vector3.new(0, heights[i + 1], 0)
	end
	local from = 0
	while from < count do
		local to = if flat then count else from + 1
		-- As far as a straight line stays close to the ground
		while to < count do
			local a, z = heights[from + 1], heights[to + 2]
			local close = true
			for i = from + 1, to do
				close = close and math.abs(a + (z - a) * (i - from) / (to + 1 - from) - heights[i + 1]) < most
			end
			if not close then
				break
			end
			to += 1
		end
		local a, z = point(from), point(to)
		local long = (z - a).Magnitude
		if long < 1e-4 then
			each(CFrame.new(a), 0)
			return
		end
		local ahead = (z - a) / long
		local up = Vector3.yAxis
		if not flat then
			local c, r = stroke.C1 + dc * (from + to) / 2 / count, stroke.R1 + dr * (from + to) / 2 / count
			up = Vector3.new(
				(rise(c - 0.5, r) - rise(c + 0.5, r)) / CELL,
				1,
				(rise(c, r - 0.5) - rise(c, r + 0.5)) / CELL
			)
		end
		local right = up:Cross(ahead).Unit
		each(CFrame.fromMatrix((a + z) / 2, right, ahead:Cross(right), ahead), long)
		from = to
	end
end

-- Paths --------------------------------------------------------------------------------------------------------------

-- How a path ends: in the open, against something else, or in the middle of a fork; and how it leads into a square (`skip`)
export type Stop = "End" | "Fork" | "Square"
-- A line one cell wide through places in cells (whole numbers are the middles of cells). It turns by 45 degrees at each of
-- them, no more: where it bends it goes from the middle of one side of the cell to the middle of the other. A ring comes back
-- to its first place.
export type Path = { Points: { { C: number, R: number } }, From: Stop, To: Stop, Ring: boolean }

local ACROSS, DOWN = { 0, 1, 0, -1 }, { -1, 0, 1, 0 } -- the four sides, as in Land.Edge

-- The lines of the cells that `has` names, except those of `skip` (squares, drawn otherwise); they lead up to them.
function Hills.Paths(columns: number, rows: number, has: Has, skip: Has): { Path }
	local function open(c: number, r: number): boolean
		return c >= 1 and c <= columns and r >= 1 and r <= rows and has(c, r)
	end
	-- Which sides of a cell a line goes through: the two that are joined up, and the others that end in its middle
	local links: { [number]: { number } } = {}
	local count: { [number]: number } = {}
	for r = 1, rows do
		for c = 1, columns do
			if not open(c, r) or skip(c, r) then
				continue
			end
			local found: { number } = {}
			for side = 1, 4 do
				if open(c + ACROSS[side], r + DOWN[side]) then
					table.insert(found, side)
				end
			end
			local cell = (r - 1) * columns + c
			count[cell] = #found
			if #found == 3 then
				-- Straight on first
				local through = if table.find(found, 1) and table.find(found, 3) then { 1, 3 } else { 2, 4 }
				for _, side in found do
					if not table.find(through, side) then
						table.insert(through, side)
					end
				end
				found = through
			elseif #found == 4 then
				found = { 1, 3, 2, 4 }
			end
			links[cell] = found
		end
	end
	local used: { [number]: boolean } = {} -- by cell * 4 + side
	local paths: { Path } = {}
	-- Goes out of a cell through a side and on to the end of the line
	local function follow(points: { { C: number, R: number } }, c: number, r: number, side: number): Stop
		while true do
			used[((r - 1) * columns + c) * 4 + side] = true
			table.insert(points, { C = c + ACROSS[side] / 2, R = r + DOWN[side] / 2 })
			c, r = c + ACROSS[side], r + DOWN[side]
			local back = (side + 1) % 4 + 1
			local cell = (r - 1) * columns + c
			local mine = links[cell]
			if mine == nil then
				return "Square"
			end
			if used[cell * 4 + back] then
				return "Fork" -- a ring is closed
			end
			used[cell * 4 + back] = true
			local at = table.find(mine, back) :: number
			local on = if #mine == 1 or at > 2 then nil else mine[3 - at]
			if on == nil then
				table.insert(points, { C = c, R = r })
				return if #mine == 1 then "End" else "Fork"
			end
			side = on
		end
	end
	local function add(points: { { C: number, R: number } }, from: Stop, to: Stop, ring: boolean)
		-- Only where it turns
		local kept = { points[1] }
		for index = 2, #points - 1 do
			local a, b, z = kept[#kept], points[index], points[index + 1]
			if math.abs((b.C - a.C) * (z.R - b.R) - (b.R - a.R) * (z.C - b.C)) > 1e-6 then
				table.insert(kept, b)
			end
		end
		if #points > 1 then
			table.insert(kept, points[#points])
		end
		table.insert(paths, { Points = kept, From = from, To = to, Ring = ring })
	end
	for turn = 1, 3 do -- what begins somewhere, what comes out of squares, then the rings
		for r = 1, rows do
			for c = 1, columns do
				local cell = (r - 1) * columns + c
				local mine = links[cell]
				if mine == nil then
					continue
				end
				if turn == 1 and #mine == 0 then
					add({ { C = c, R = r } }, "End", "End", false)
				end
				for index, side in mine do
					if used[cell * 4 + side] then
						continue
					end
					if turn == 1 and (#mine == 1 or index > 2) then
						local points = { { C = c, R = r } }
						add(points, if #mine == 1 then "End" else "Fork", follow(points, c, r, side), false)
					elseif turn == 2 and index <= 2 and skip(c + ACROSS[side], r + DOWN[side]) then
						used[cell * 4 + side] = true
						local points = { { C = c + ACROSS[side] / 2, R = r + DOWN[side] / 2 } }
						add(points, "Square", follow(points, c, r, mine[3 - index]), false)
					elseif turn == 3 then
						local points: { { C: number, R: number } } = {}
						follow(points, c, r, side)
						table.remove(points) -- the first one again
						-- Begin at a turn, if there is one
						local n = #points
						for shift = 1, n do
							local a, b, z = points[(shift - 2) % n + 1], points[shift], points[shift % n + 1]
							if math.abs((b.C - a.C) * (z.R - b.R) - (b.R - a.R) * (z.C - b.C)) > 1e-6 then
								local turned: { { C: number, R: number } } = {}
								for step = 0, n do
									table.insert(turned, points[(shift - 1 + step) % n + 1])
								end
								points = turned
								break
							end
						end
						add(points, "Fork", "Fork", true)
					end
				end
			end
		end
	end
	return paths
end

-- The same path as a soft line: it goes through the middles of its pieces and not round every corner, so that a line of
-- steps becomes one slant, and straight on as long as that stays within `most` cells. `round` is how much of a long piece
-- a corner takes, in cells. It turns by any angle then.
function Hills.Smooth(path: Path, round: number, most: number): Path
	local rough = path.Points
	local points: { { C: number, R: number } } = {}
	if not path.Ring then
		table.insert(points, rough[1])
	end
	for index = 1, #rough - 1 do
		local a, z = rough[index], rough[index + 1]
		local long = math.sqrt((z.C - a.C) ^ 2 + (z.R - a.R) ^ 2)
		local cut = math.min(0.5, round / math.max(long, 1e-6))
		-- An end stays where it is
		if index > 1 or path.Ring then
			table.insert(points, { C = a.C + (z.C - a.C) * cut, R = a.R + (z.R - a.R) * cut })
		end
		if cut < 0.5 and (index < #rough - 1 or path.Ring) then
			table.insert(points, { C = z.C - (z.C - a.C) * cut, R = z.R - (z.R - a.R) * cut })
		end
	end
	table.insert(points, if path.Ring then points[1] else rough[#rough])
	if #rough == 1 then
		points = rough
	end
	local count = #points
	local keep: { [number]: boolean } = { [1] = true, [count] = true }
	local function cut(from: number, to: number)
		local a, z = points[from], points[to]
		local dc, dr = z.C - a.C, z.R - a.R
		local long = dc * dc + dr * dr
		local worst, far = 0, most
		for index = from + 1, to - 1 do
			local p = points[index]
			local t = if long < 1e-9 then 0 else math.clamp(((p.C - a.C) * dc + (p.R - a.R) * dr) / long, 0, 1)
			local off = math.sqrt((a.C + dc * t - p.C) ^ 2 + (a.R + dr * t - p.R) ^ 2)
			if off > far then
				worst, far = index, off
			end
		end
		if worst > 0 then
			keep[worst] = true
			cut(from, worst)
			cut(worst, to)
		end
	end
	cut(1, count)
	local kept = {}
	for index, point in points do
		if keep[index] then
			table.insert(kept, point)
		end
	end
	return { Points = kept, From = path.From, To = path.To, Ring = path.Ring }
end

-- Hills --------------------------------------------------------------------------------------------------------------

-- `place` as for Drape, for rows of the whole grid.
function Hills.Draw(b: Kit.Sketch, id: GridId, level: number, place: (column: number, row: number) -> Vector3)
	for _, mound in Grid.Mounds(id) do
		local middle = place(mound.Column, mound.Row) + Vector3.new(0, mound.Middle, 0)
		local size = mound.Size
		b:Blob(size.X, size.Y, size.Z, CFrame.new(middle), LAND.Grass, ON)
		if level >= 2 then
			-- Round its foot darker ground, or the rock it is made of
			local foot = if mound.Rocky then HILLS.RockFoot else HILLS.Foot
			b:Blob(
				size.X * foot,
				size.Y * (if mound.Rocky then HILLS.RockFootHigh else HILLS.FootHigh),
				size.Z * foot,
				CFrame.new(middle),
				if mound.Rocky
					then LAND.Rock:Lerp(LAND.RockDark, HILLS.RockShade)
					else LAND.Grass:Lerp(LAND.MossDark, 0.5),
				ON
			)
			b:Blob(
				size.X * HILLS.Top,
				size.Y,
				size.Z * HILLS.Top,
				CFrame.new(middle + Vector3.new(0, HILLS.TopOver, 0)),
				LAND.GrassLight,
				ON
			)
		end
	end
end

-- Meadow that bulges out over a straight edge from `start` to `stop`, unevenly. `open` says where nothing may hang over.
function Hills.Edge(
	b: Kit.Sketch,
	start: Vector3,
	stop: Vector3,
	outward: Vector3,
	level: number,
	seed: number,
	open: ((place: Vector3) -> boolean)?
)
	local long = (stop - start).Magnitude
	local count =
		math.max(if level >= 3 then 2 else 1, math.floor(long / (HILLS.EdgeEvery * HILLS.EdgeCoarse[level - 1]) + 0.5))
	for i = 1, count do
		local place = start:Lerp(stop, math.clamp((i - 0.5 + between(seed + i, -0.3, 0.3)) / count, 0, 1))
		if open and not open(place) then
			continue
		end
		local wide = long / count * between(seed + i * 3, 1.1, 1.75)
		local out = between(seed + i * 7, HILLS.EdgeOut[1], HILLS.EdgeOut[2])
		b:Blob(
			wide,
			0.13,
			out * 2 + 0.1,
			CFrame.new(place - outward * 0.05 - Vector3.new(0, 0.068, 0))
				* CFrame.Angles(0, math.atan2(outward.X, outward.Z), 0),
			if i % 3 == 0 then LAND.Grass:Lerp(LAND.Moss, 0.5) else LAND.Grass,
			ON
		)
	end
end

return table.freeze(Hills)
