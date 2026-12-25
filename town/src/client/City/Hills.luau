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
	local count = math.max(2, math.floor(long / (if level >= 3 then HILLS.EdgeEvery else HILLS.EdgeEvery * 1.7) + 0.5))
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
export type Peak = {
	Columns: number,
	Rows: number,
	Tiers: number,
	Tier: { number }, -- by cell
	Up: { number }, -- by tier, [0] is the flat ground
	Covers: { { Land.Rect } }, -- by tier: rectangles that cover it, and may lie under the higher ones
	Boxes: { Land.Rect },
	Chunks: { Chunk },
	Cuts: { { Tier: number, Cut: Land.Cut, Cell: number } },
}

local MOUNTAIN = LandStyle.Mountain
local OUT_X, OUT_Z = Land.OutX, Land.OutZ

-- As few rectangles as cover every cell of terrace `t`, none of them over lower ground. They may overlap.
local function cover(columns: number, tier: { number }, t: number, box: Land.Rect, memo: Land.Memo?): { Land.Rect }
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
	end
	return rects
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
		peak.Covers[t] = cover(columns, tier, t, box, memo)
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

-- The body of a mountain: rock in terraces with meadow on them, the same whatever is built. From far away domes.
-- `free` says whether nothing is built or painted on a cell: there banks of grass slant down from a terrace, rock cuts
-- off its corners and rubble lies at its foot.
function Hills.Mountain(b: Kit.Sketch, id: GridId, level: number, memo: Land.Memo?, free: (cell: number) -> boolean)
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
		local dice = Kit.Hash(seed)
		return if dice > 0.82
			then LAND.Earth:Lerp(LAND.Rock, 0.45)
			else LAND.Rock:Lerp(LAND.RockDark, between(seed + 1, 0, 0.75))
	end
	local function meadow(t: number): Color3
		return LAND.Grass:Lerp(LAND.Moss, math.max(0, peak.Tiers - t) * MOUNTAIN.Darker)
	end
	if not Land.Again(b, memo, "Mbody", "") then
		for t = 1, peak.Tiers do
			local low, high = peak.Up[t - 1], peak.Up[t]
			if level < 1 then
				-- A dome that is as high as the terrace where the next one begins
				if t % 2 == 0 and t < peak.Tiers then
					continue
				end
				local box = peak.Boxes[t]
				local base = (if t > 1 and t == peak.Tiers then peak.Up[t - 2] else low) - 0.02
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
			for index, rect in peak.Covers[t] do
				local w, d = (rect.C2 - rect.C1 + 1) * CELL, (rect.R2 - rect.R1 + 1) * CELL
				local x, z = (px(rect.C1) + px(rect.C2)) / 2, (pz(rect.R1) + pz(rect.R2)) / 2
				if level < 2 then
					b:Block(w, high - low + 0.01, d, CFrame.new(x, (high + low - 0.01) / 2, z), meadow(t), ON)
					continue
				end
				local cap = MOUNTAIN.Cap
				b:Block(
					w,
					high - low + 0.01 - cap * 0.5,
					d,
					CFrame.new(x, (high + low - 0.01 - cap * 0.5) / 2, z),
					rock(t * 97 + index * 13),
					ON
				)
				b:Block(
					w + MOUNTAIN.CapOver * 2,
					cap,
					d + MOUNTAIN.CapOver * 2,
					CFrame.new(x, high - cap / 2, z),
					meadow(t),
					ON
				)
			end
		end
	end
	if level < 3 then
		return
	end
	-- On the risers themselves: crags, and meadow that rolls over the edge
	if not Land.Again(b, memo, "Mface", "") then
		for _, chunk in peak.Chunks do
			local low, high = peak.Up[chunk.Tier - 1], peak.Up[chunk.Tier]
			local alongX = chunk.Side % 2 == 1
			local ox, oz = OUT_X[chunk.Side], OUT_Z[chunk.Side]
			local middle = (chunk.A + chunk.B) / 2
			local x = if alongX then px(middle) else px(chunk.Line) + ox * CELL / 2
			local z = if alongX then pz(chunk.Line) + oz * CELL / 2 else pz(middle)
			-- On the riser: Z points into the mountain
			local face = CFrame.new(x, 0, z) * CFrame.Angles(0, math.atan2(ox, oz), 0)
			local long = (chunk.B - chunk.A + 1) * CELL
			local seed = chunk.Seed
			if Kit.Hash(seed + 3) > MOUNTAIN.Lips[level - 2] then
				b:Blob(
					long * between(seed + 4, 0.8, 1.25),
					between(seed + 5, 0.04, 0.07),
					MOUNTAIN.LipOut * 2 + 0.03,
					face * CFrame.new(between(seed + 6, -0.3, 0.3) * CELL, high - 0.016, 0.004),
					if Kit.Hash(seed + 7) > 0.6 then LAND.Grass:Lerp(LAND.Moss, 0.45) else meadow(chunk.Tier),
					ON
				)
			end
			if
				Kit.Hash(seed + 11) > MOUNTAIN.Crags[level - 2]
				and Kit.Hash(seed + 1) >= MOUNTAIN.Banks[level - 2] * 0.6
			then
				local size = between(seed + 12, MOUNTAIN.CragSize[1], MOUNTAIN.CragSize[2])
				b:Block(
					size * between(seed + 13, 1.1, 1.8),
					math.min(high - low - 0.02, size * between(seed + 14, 0.9, 1.6)),
					size * 0.6,
					face
						* CFrame.new(
							between(seed + 15, -0.35, 0.35) * long,
							low + (high - low) * between(seed + 16, 0.3, 0.6),
							0.006
						)
						* CFrame.Angles(
							math.rad(between(seed + 17, -9, 9)),
							math.rad(between(seed + 18, -22, 22)),
							math.rad(between(seed + 19, -14, 14))
						),
					rock(seed + 20),
					ON
				)
			end
		end
	end
	-- At their foot, where the ground is free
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
	for index, chunk in peak.Chunks do
		local seed = chunk.Seed
		local banked = Kit.Hash(seed + 1) < MOUNTAIN.Banks[level - 2]
		if flags[index] == "0" or not (banked or (level >= 4 and Kit.Hash(seed + 2) > MOUNTAIN.Rubble)) then
			continue
		end
		if Land.Again(b, memo, `Mc{chunk.Tier}.{chunk.Side}.{chunk.Cells[1]}`, "") then
			continue
		end
		local low, high = peak.Up[chunk.Tier - 1], peak.Up[chunk.Tier]
		local alongX = chunk.Side % 2 == 1
		local ox, oz = OUT_X[chunk.Side], OUT_Z[chunk.Side]
		local middle = (chunk.A + chunk.B) / 2
		local face = CFrame.new(
			if alongX then px(middle) else px(chunk.Line) + ox * CELL / 2,
			0,
			if alongX then pz(chunk.Line) + oz * CELL / 2 else pz(middle)
		) * CFrame.Angles(0, math.atan2(ox, oz), 0)
		local long = (chunk.B - chunk.A + 1) * CELL
		if banked then
			local reach = if flags[index] == "2" then MOUNTAIN.BankFar else MOUNTAIN.BankDeep
			local deep = between(seed + 21, reach[1], reach[2]) * CELL
			local tall = (high - low) * between(seed + 22, MOUNTAIN.BankHigh[1], MOUNTAIN.BankHigh[2])
			b:Wedge(
				long + 0.012,
				tall,
				deep,
				face * CFrame.new(0, low + tall / 2 - 0.002, -deep / 2 + 0.002),
				if Kit.Hash(seed + 23) > 0.5 then meadow(chunk.Tier) else LAND.Grass:Lerp(LAND.Moss, 0.4),
				ON
			)
			if level >= 4 and Kit.Hash(seed + 24) > 0.7 then
				b:Blob(
					0.06,
					0.045,
					0.055,
					face * CFrame.new(between(seed + 25, -0.3, 0.3) * long, low + tall * 0.5, -deep * 0.5),
					if Kit.Hash(seed + 26) > 0.5 then LAND.Leaf else LAND.LeafLight,
					ON
				)
			end
		else
			for i = 1, 1 do
				local size = between(seed + 30 + i, 0.028, 0.05)
				b:Block(
					size * 1.3,
					size,
					size,
					face
						* CFrame.new(
							between(seed + 32 + i, -0.4, 0.4) * long,
							low + size * 0.25,
							-size * (0.4 + i * 0.5)
						)
						* CFrame.Angles(between(seed + 34 + i, -0.4, 0.4), between(seed + 36 + i, -1.5, 1.5), 0.2),
					rock(seed + 38 + i),
					ON
				)
			end
		end
	end
	for index, one in peak.Cuts do
		local cut = one.Cut
		if flags[#peak.Chunks + index] == "0" or index % (if level < 4 then 3 else 2) ~= 0 then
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
			if Kit.Hash(seed + 2) > 0.7 then LAND.Grass:Lerp(LAND.Moss, 0.5) else rock(seed + 3),
			ON
		)
	end
	Land.Phase(b, memo, "", "")
end

return table.freeze(Hills)
