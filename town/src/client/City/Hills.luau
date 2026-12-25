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
	level: boolean?
)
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
				close = close and math.abs(a + (z - a) * (i - from) / (to + 1 - from) - heights[i + 1]) < HILLS.Close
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

-- Level ground along a line: from T0 to T1 (cells along it), and how high it is
export type Flat = { T0: number, T1: number, H: number }

-- The terraces that a stroke crosses. It goes on `past` cells beyond both of its ends, on the ground of its ends. `step` is
-- called with the two cells at every change of height.
function Hills.Flats(
	stroke: Stroke,
	rise: (column: number, row: number) -> number,
	past: number,
	step: ((c1: number, r1: number, c2: number, r2: number) -> ())?
): { Flat }
	local dc, dr = stroke.C2 - stroke.C1, stroke.R2 - stroke.R1
	local cells = math.sqrt(dc * dc + dr * dr)
	if cells < 1e-6 then
		return { { T0 = -past, T1 = past, H = rise(stroke.C1, stroke.R1) } }
	end
	-- Where it goes from one cell to the next
	local at: { number } = { 0 }
	for _, axis in { { stroke.C1, dc }, { stroke.R1, dr } } do
		local from, by = axis[1], axis[2]
		if by ~= 0 then
			for line = math.ceil(math.min(from, from + by) - 0.5), math.floor(math.max(from, from + by) - 0.5) do
				table.insert(at, (line + 0.5 - from) / by * cells)
			end
		end
	end
	table.insert(at, cells)
	table.sort(at)
	local flats: { Flat } = {}
	local c0, r0 = 0, 0
	for index = 1, #at - 1 do
		local a, z = at[index], at[index + 1]
		if z - a < 1e-4 then
			continue
		end
		local share = (a + z) / 2 / cells
		local c, r = math.floor(stroke.C1 + dc * share + 0.5), math.floor(stroke.R1 + dr * share + 0.5)
		local high = rise(c, r)
		local last = flats[#flats]
		if last and math.abs(last.H - high) < 1e-4 then
			last.T1 = z
		else
			if last and step then
				step(c0, r0, c, r)
			end
			table.insert(flats, { T0 = a, T1 = z, H = high })
		end
		c0, r0 = c, r
	end
	flats[1].T0 -= past
	flats[#flats].T1 += past
	return flats
end

-- As few straight pieces as lie over the brims of terraces: a slant over several steps, as long as it is nowhere higher
-- over the ground than `over` and no brim stands out of it by more than `poke`; else a level piece and a slope for each step.
-- A slope ends `run` cells out from its riser; `over` is measured `look` cells out, where the people's stairs begin.
function Hills.Lay(
	flats: { Flat },
	over: number,
	poke: number,
	run: number,
	look: number,
	each: (t0: number, h0: number, t1: number, h1: number) -> ()
)
	local T: { number }, H: { number }, L: { number } = {}, {}, {}
	local function add(t: number, high: number, seen: number)
		if #T == 0 or t > T[#T] + 1e-4 then
			table.insert(T, t)
			table.insert(H, high)
			table.insert(L, seen)
		end
	end
	for index, flat in flats do
		local left = index > 1 and flats[index - 1].H > flat.H
		local right = index < #flats and flats[index + 1].H > flat.H
		local most = (flat.T1 - flat.T0) * (if left and right then 0.5 else 1)
		local far, near = math.min(run, most), math.min(look, most)
		if left then
			add(flat.T0 + far, flat.H, flat.T0 + near)
		else
			add(flat.T0, flat.H, flat.T0)
		end
		if right then
			add(flat.T1 - far, flat.H, flat.T1 - near)
		else
			add(flat.T1, flat.H, flat.T1)
		end
	end
	-- The fewest pieces from the first point to every other one
	local count = #T
	local least: { number }, from: { number } = { 0 }, {}
	for j = 2, count do
		least[j] = math.huge
		for i = j - 1, 1, -1 do
			if least[i] + 1 >= least[j] then
				continue
			end
			local slope = (H[j] - H[i]) / (T[j] - T[i])
			local fits = true
			for k = i + 1, j - 1 do
				if H[k] - H[i] - slope * (T[k] - T[i]) > poke or H[i] + slope * (L[k] - T[i]) - H[k] > over then
					fits = false
					break
				end
			end
			if fits then
				least[j], from[j] = least[i] + 1, i
			end
		end
	end
	local way: { number } = {}
	local j = count
	while j > 1 do
		table.insert(way, j)
		j = from[j]
	end
	for index = #way, 1, -1 do
		local z = way[index]
		local a = from[z]
		each(T[a], H[a], T[z], H[z])
	end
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

-- Mountains ----------------------------------------------------------------------------------------------------------

-- What never changes about the terraced mountain of a deck (GridConfig.Mountains): read once from Grid.Tier.
-- A chunk is a short piece of a riser, seen from the lower cells at its foot (`Cells`, of the grid); Side as in Land.
-- `Far` are the cells of the second row from it, where that lies on the same terrace.
export type Chunk = {
	Tier: number,
	Side: number,
	Line: number,
	A: number,
	B: number,
	Cells: { number },
	Far: { number }?,
	Seed: number,
}
-- A terrace for far away: round slabs (Radius; C1 and R1 are the middle) and rectangles that cover it, the ones that matter
-- most first; `Over` are the lower cells that they reach
export type Slabs = { List: { { C1: number, R1: number, C2: number, R2: number, Radius: number } }, Over: { number } }
export type Peak = {
	Columns: number,
	Rows: number,
	Tiers: number,
	Tier: { number }, -- by cell
	Up: { number }, -- by tier, [0] is the flat ground
	Covers: { { Land.Rect } }, -- by tier: rectangles that cover it, and may lie under the higher ones
	Open: { { number } }, -- by tier: how many of its cells are still open after each of them
	Boxes: { Land.Rect },
	Slabs: { Slabs }?, -- by tier
	Chunks: { Chunk },
	Cuts: { { Tier: number, Cut: Land.Cut, Cell: number } },
}

local MOUNTAIN = LandStyle.Mountain
local OUT_X, OUT_Z = Land.OutX, Land.OutZ

-- As few rectangles as cover every cell of terrace `t`, none of them over lower ground, the ones that matter most
-- first, and how many cells are still open after each. They may overlap.
local function cover(
	columns: number,
	tier: { number },
	t: number,
	box: Land.Rect,
	memo: Land.Memo?
): ({ Land.Rect }, { number })
	local left: { [number]: boolean } = {}
	local count = 0
	for row = box.R1, box.R2 do
		for column = box.C1, box.C2 do
			local cell = (row - 1) * columns + column
			if tier[cell] == t then
				left[cell] = true
				count += 1
			end
		end
	end
	local rects: { Land.Rect } = {}
	local open: { number } = {}
	local ok: { boolean }, gain: { number } = {}, {}
	while count > 0 do
		Land.Breathe(memo, 210)
		local best, area = 0, 0
		local c1, r1, c2, r2 = 0, 0, 0, 0
		for top = box.R1, box.R2 do
			for column = box.C1, box.C2 do
				ok[column], gain[column] = true, 0
			end
			for bottom = top, box.R2 do
				local any = false
				local from = (bottom - 1) * columns
				for column = box.C1, box.C2 do
					if ok[column] then
						if tier[from + column] >= t then
							any = true
							if left[from + column] then
								gain[column] += 1
							end
						else
							ok[column] = false
						end
					end
				end
				if not any then
					break
				end
				local sum, start = 0, 0
				for column = box.C1, box.C2 + 1 do
					if column <= box.C2 and ok[column] then
						if start == 0 then
							start, sum = column, 0
						end
						sum += gain[column]
					elseif start > 0 then
						local size = (column - start) * (bottom - top + 1)
						if sum > best or (sum == best and size > area) then
							best, area = sum, size
							c1, r1, c2, r2 = start, top, column - 1, bottom
						end
						start = 0
					end
				end
			end
		end
		for row = r1, r2 do
			for column = c1, c2 do
				local cell = (row - 1) * columns + column
				if left[cell] then
					left[cell] = nil
					count -= 1
				end
			end
		end
		table.insert(rects, { C1 = c1, R1 = r1, C2 = c2, R2 = r2, Kind = t })
		table.insert(open, count)
	end
	return rects, open
end

local peaks: { [GridId]: Peak | false } = {}
function Hills.Peak(id: GridId, memo: Land.Memo?): Peak?
	local known = peaks[id]
	if known ~= nil then
		return known or nil
	end
	if GridConfig.Mountains[id] == nil then
		peaks[id] = false
		return nil
	end
	local grid = GridConfig.Grids[id]
	local columns, rows = grid.Columns, grid.Rows
	local start = Grid.Start(id)
	local peak: Peak = {
		Columns = columns,
		Rows = rows,
		Tiers = 0,
		Tier = {},
		Up = { [0] = 0 },
		Covers = {},
		Open = {},
		Boxes = {},
		Chunks = {},
		Cuts = {},
	}
	local tier = peak.Tier
	for row = 1, rows do
		for column = 1, columns do
			local cell = (row - 1) * columns + column
			local t = Grid.Tier(id, cell)
			tier[cell] = t
			peak.Tiers = math.max(peak.Tiers, t)
			if peak.Up[t] == nil then
				peak.Up[t] = Grid.Rise(id, column, row)
			end
		end
	end
	local function at(column: number, row: number): number
		return if column >= 1
				and column <= columns
				and row >= 1
				and row <= rows
			then tier[(row - 1) * columns + column]
			else -1
	end
	for t = 1, peak.Tiers do
		local box: Land.Rect = { C1 = columns, R1 = rows, C2 = 1, R2 = 1, Kind = t }
		for row = 1, rows do
			for column = 1, columns do
				if tier[(row - 1) * columns + column] >= t then
					box.C1, box.C2 = math.min(box.C1, column), math.max(box.C2, column)
					box.R1, box.R2 = math.min(box.R1, row), math.max(box.R2, row)
				end
			end
		end
		peak.Boxes[t] = box
		peak.Covers[t], peak.Open[t] = cover(columns, tier, t, box, memo)
		Land.Breathe(memo, 400)
		-- Its risers, from the ground at their foot
		local edges, cuts = Land.Edge(columns, rows, function(column, row)
			local below = at(column, row)
			return below >= 0 and below < t and string.byte(start, (row - 1) * columns + column) ~= 120
		end, function(column, row)
			return at(column, row) >= t
		end, 1)
		for _, cut in cuts do
			table.insert(peak.Cuts, { Tier = t, Cut = cut, Cell = (cut.R - 1) * columns + cut.C })
		end
		for _, edge in edges do
			local alongX = edge.Side % 2 == 1
			local from = edge.A
			while from <= edge.B do
				local to = math.min(edge.B, from + MOUNTAIN.Chunk - 1)
				if edge.B - to == 1 then
					to = edge.B
				end
				local cells: { number } = {}
				local far: { number }? = {}
				for i = from, to do
					local column, row = if alongX then i else edge.Line, if alongX then edge.Line else i
					table.insert(cells, (row - 1) * columns + column)
					local c, r = column - OUT_X[edge.Side], row - OUT_Z[edge.Side]
					if far and at(c, r) == at(column, row) and string.byte(start, (r - 1) * columns + c) ~= 120 then
						table.insert(far, (r - 1) * columns + c)
					else
						far = nil
					end
				end
				table.insert(peak.Chunks, {
					Tier = t,
					Side = edge.Side,
					Line = edge.Line,
					A = from,
					B = to,
					Cells = cells,
					Far = far,
					Seed = t * 1000 + edge.Side * 7919 + edge.Line * 131 + from * 17,
				})
				from = to + 1
			end
		end
		Land.Breathe(memo, 200)
	end
	peaks[id] = peak
	return peak
end

-- The terraces as few slabs. A round one may lie over a few of the lower cells at its foot.
local function slabsOf(peak: Peak, memo: Land.Memo?): { Slabs }
	local known = peak.Slabs
	if known then
		return known
	end
	local columns, tier = peak.Columns, peak.Tier
	local slabs: { Slabs } = {}
	for t = 1, peak.Tiers do
		local box = peak.Boxes[t]
		-- Its own cells, and the lower ones at its foot, two numbers each
		local mine: { number }, foot: { number } = {}, {}
		for r = math.max(1, box.R1 - 1), math.min(peak.Rows, box.R2 + 1) do
			for c = math.max(1, box.C1 - 1), math.min(columns, box.C2 + 1) do
				local cell = (r - 1) * columns + c
				if tier[cell] == t then
					table.insert(mine, c)
					table.insert(mine, r)
				elseif tier[cell] < t then
					table.insert(foot, c)
					table.insert(foot, r)
				end
			end
		end
		type Slab = { C1: number, R1: number, C2: number, R2: number, Radius: number }
		local choices: { Slab } = {}
		for _, rect in peak.Covers[t] do
			table.insert(choices, { C1 = rect.C1, R1 = rect.R1, C2 = rect.C2, R2 = rect.R2, Radius = 0 })
		end
		for dr = -8, 8 do
			for dc = -5, 5 do
				local c, r = (box.C1 + box.C2 + dc) / 2, (box.R1 + box.R2 + dr) / 2
				local far: { number } = {}
				for i = 1, #foot, 2 do
					table.insert(far, (foot[i] - c) ^ 2 + (foot[i + 1] - r) ^ 2)
				end
				table.sort(far)
				local radius = math.sqrt(far[MOUNTAIN.SlabOver] or 0) - 0.15
				if radius > 1.5 then
					table.insert(choices, { C1 = c, R1 = r, C2 = c, R2 = r, Radius = radius })
				end
			end
			Land.Breathe(memo, 210)
		end
		local list: { Slab } = {}
		while #mine / 2 > MOUNTAIN.Open[1] do
			local best, most = choices[1], 0
			for _, slab in choices do
				local count = 0
				if slab.Radius > 0 then
					local reach = (slab.Radius - 0.2) ^ 2
					for i = 1, #mine, 2 do
						if (mine[i] - slab.C1) ^ 2 + (mine[i + 1] - slab.R1) ^ 2 <= reach then
							count += 1
						end
					end
				else
					for i = 1, #mine, 2 do
						local c, r = mine[i], mine[i + 1]
						if c >= slab.C1 and c <= slab.C2 and r >= slab.R1 and r <= slab.R2 then
							count += 1
						end
					end
				end
				if count > most then
					best, most = slab, count
				end
			end
			table.insert(list, best)
			local left: { number } = {}
			for i = 1, #mine, 2 do
				local c, r = mine[i], mine[i + 1]
				local inside = if best.Radius > 0
					then (c - best.C1) ^ 2 + (r - best.R1) ^ 2 <= (best.Radius - 0.2) ^ 2
					else c >= best.C1 and c <= best.C2 and r >= best.R1 and r <= best.R2
				if not inside then
					table.insert(left, c)
					table.insert(left, r)
				end
			end
			mine = left
			Land.Breathe(memo, 210)
		end
		local over: { number } = {}
		for i = 1, #foot, 2 do
			for _, slab in list do
				if
					slab.Radius > 0 and (foot[i] - slab.C1) ^ 2 + (foot[i + 1] - slab.R1) ^ 2 < (slab.Radius + 0.3) ^ 2
				then
					table.insert(over, (foot[i + 1] - 1) * columns + foot[i])
					break
				end
			end
		end
		slabs[t] = { List = list, Over = over }
	end
	peak.Slabs = slabs
	return slabs
end

-- Darker towards the foot, and every other step a shade apart
function Hills.Meadow(peak: Peak, t: number): Color3
	return LAND.Grass:Lerp(
		LAND.Moss,
		math.max(0, peak.Tiers - t) * MOUNTAIN.Darker + (if t % 2 == 0 then MOUNTAIN.Shade else 0)
	)
end

-- The body of a mountain: low green steps, each one or a few slabs of meadow whose sides are the risers. The same
-- whatever is built. From far away domes. `free` says whether nothing is built or painted on a cell: there banks of
-- grass slant down from a step, so that it reads as a slope, meadow fills its corners and here and there rock shows.
function Hills.Mountain(
	b: Kit.Sketch,
	id: GridId,
	level: number,
	memo: Land.Memo?,
	free: (cell: number) -> boolean,
	wet: (cell: number) -> boolean
)
	local peak = Hills.Peak(id, memo)
	if peak == nil then
		return
	end
	local columns, rows = peak.Columns, peak.Rows
	local function px(column: number): number
		return (column - (columns + 1) / 2) * CELL
	end
	local function pz(row: number): number
		return (row - (rows + 1) / 2) * CELL
	end
	local function rock(seed: number): Color3
		return LAND.Rock:Lerp(LAND.RockDark, between(seed + 1, 0.1, 0.7)):Lerp(LAND.Moss, MOUNTAIN.RockMoss)
	end
	local function meadow(t: number): Color3
		return Hills.Meadow(peak, t)
	end
	local function bank(seed: number, t: number): Color3
		local dice = Kit.Hash(seed)
		return if dice > 0.66
			then meadow(t)
			elseif dice > 0.33 then meadow(t - 1)
			else meadow(t):Lerp(LAND.GrassLight, 0.3)
	end
	for t = 1, peak.Tiers do
		local low, high = peak.Up[t - 1], peak.Up[t]
		if level < 1 then
			-- A dome that is as high as the terrace where the next one begins
			if t % 2 == 0 and t < peak.Tiers or Land.Again(b, memo, `Mbody{t}`, "") then
				continue
			end
			local box = peak.Boxes[t]
			local base = (if t > 1 then peak.Up[t - 2] else low) - 0.02
			local tall = (high - base)
				/ math.sqrt(1 - (if t == peak.Tiers then MOUNTAIN.Far[2] else MOUNTAIN.Far[1]) ^ 2)
			b:Blob(
				(box.C2 - box.C1 + 1) * CELL * (if t == peak.Tiers then 1.5 else 1.04),
				tall * 2,
				(box.R2 - box.R1 + 1) * CELL * (if t == peak.Tiers then 1.5 else 1.04),
				CFrame.new((px(box.C1) + px(box.C2)) / 2, base, (pz(box.R1) + pz(box.R2)) / 2),
				meadow(t),
				ON
			)
			continue
		end
		-- Seen from far away it is round slabs, unless they would lie over water
		local round = if level < 2 then slabsOf(peak, memo)[t] else nil
		for _, cell in if round then round.Over else {} do
			if wet(cell) then
				round = nil
				break
			end
		end
		if Land.Again(b, memo, `Mbody{t}`, if round then "round" else "") then
			continue
		end
		local rects, open = peak.Covers[t], peak.Open[t]
		for index, slab in if round then round.List else rects :: { any } do
			local place =
				CFrame.new((px(slab.C1) + px(slab.C2)) / 2, (high + low - 0.01) / 2, (pz(slab.R1) + pz(slab.R2)) / 2)
			if round and slab.Radius > 0 then
				b:Drum(slab.Radius * 2 * CELL, high - low + 0.01, place, meadow(t), ON)
			else
				b:Block(
					(slab.C2 - slab.C1 + 1) * CELL,
					high - low + 0.01,
					(slab.R2 - slab.R1 + 1) * CELL,
					place,
					meadow(t),
					ON
				)
			end
			if round == nil and level < 3 and open[index] <= MOUNTAIN.Open[level] then
				break
			end
		end
	end
	if level < 2 then
		return
	end
	-- At the foot of the risers, where the ground is free
	local flags: { string } = {}
	for index, chunk in peak.Chunks do
		local open = true
		for _, cell in chunk.Cells do
			open = open and free(cell)
		end
		local wide = open and chunk.Far ~= nil
		for _, cell in chunk.Far or {} do
			wide = wide and free(cell)
		end
		flags[index] = if wide then "2" elseif open then "1" else "0"
	end
	for _, cut in peak.Cuts do
		table.insert(flags, if free(cut.Cell) then "1" else "0")
	end
	Land.Breathe(memo, 150)
	if Land.Phase(b, memo, "Mfoot", table.concat(flags)) then
		return
	end
	local share = MOUNTAIN.Banks[level - 1]
	for index, chunk in peak.Chunks do
		local seed = chunk.Seed
		local dice = Kit.Hash(seed + 1)
		if flags[index] == "0" or dice >= share + MOUNTAIN.Crags[level - 1] then
			continue
		end
		if Land.Again(b, memo, `Mc{chunk.Tier}.{chunk.Side}.{chunk.Cells[1]}`, flags[index]) then
			continue
		end
		local low, high = peak.Up[chunk.Tier - 1], peak.Up[chunk.Tier]
		local alongX = chunk.Side % 2 == 1
		local ox, oz = OUT_X[chunk.Side], OUT_Z[chunk.Side]
		local middle = (chunk.A + chunk.B) / 2
		-- On the riser: Z points into the mountain
		local face = CFrame.new(
			if alongX then px(middle) else px(chunk.Line) + ox * CELL / 2,
			0,
			if alongX then pz(chunk.Line) + oz * CELL / 2 else pz(middle)
		) * CFrame.Angles(0, math.atan2(ox, oz), 0)
		local long = (chunk.B - chunk.A + 1) * CELL
		if dice < share then
			local reach = if flags[index] == "2" then MOUNTAIN.BankFar else MOUNTAIN.BankDeep
			local deep = between(seed + 21, reach[1], reach[2]) * CELL
			local tall = (high - low) * between(seed + 22, MOUNTAIN.BankHigh[1], MOUNTAIN.BankHigh[2])
			b:Wedge(
				long + 0.012,
				tall,
				deep,
				face * CFrame.new(0, low + tall / 2 - 0.002, -deep / 2 + 0.002),
				bank(seed + 23, chunk.Tier),
				ON
			)
			if level >= 3 and Kit.Hash(seed + 3) > MOUNTAIN.Lips[level - 2] then
				-- Meadow that rolls over the brim
				b:Blob(
					long * between(seed + 4, 0.8, 1.1),
					between(seed + 5, 0.03, 0.05),
					MOUNTAIN.LipOut * 2 + 0.03,
					face * CFrame.new(0, high - 0.012, 0.004),
					meadow(chunk.Tier),
					ON
				)
			end
		else
			-- An outcrop that leans against the step
			local size = math.min(long * 0.8, between(seed + 12, MOUNTAIN.CragSize[1], MOUNTAIN.CragSize[2]))
			b:Block(
				size * between(seed + 13, 1.1, 1.6),
				(high - low) * between(seed + 14, 0.7, 1.1),
				size * 0.7,
				face
					* CFrame.new(between(seed + 15, -0.25, 0.25) * (long - size), low + (high - low) * 0.4, -size * 0.2)
					* CFrame.Angles(
						math.rad(between(seed + 17, -22, -8)),
						math.rad(between(seed + 18, -18, 18)),
						math.rad(between(seed + 19, -10, 10))
					),
				rock(seed + 20),
				ON
			)
		end
	end
	local every = MOUNTAIN.Notches[level - 1]
	for index, one in if every > 0 then peak.Cuts else {} do
		local cut = one.Cut
		if flags[#peak.Chunks + index] == "0" or index % every ~= 0 then
			continue
		end
		if Land.Again(b, memo, `Mn{one.Tier}.{one.Cell}.{cut.X}.{cut.Z}`, "") then
			continue
		end
		local low, high = peak.Up[one.Tier - 1], peak.Up[one.Tier]
		local seed = one.Tier * 53 + one.Cell * 7 + cut.X + cut.Z * 3
		local leg = CELL * between(seed, 0.8, 1)
		local tall = (high - low) * between(seed + 1, MOUNTAIN.Notch[1], MOUNTAIN.Notch[2])
		b:Block(
			leg * math.sqrt(2),
			tall,
			leg / math.sqrt(2),
			Kit.At(
				px(cut.C) + cut.X * CELL / 2,
				low + tall / 2 - 0.003,
				pz(cut.R) + cut.Z * CELL / 2,
				0,
				45 * cut.X * cut.Z,
				0
			) * CFrame.new(0, 0, -cut.Z * leg / math.sqrt(2) / 2),
			bank(seed + 2, one.Tier),
			ON
		)
	end
	Land.Phase(b, memo, "", "")
end

return table.freeze(Hills)
