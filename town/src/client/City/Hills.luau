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
function Hills.Drape(
	stroke: Stroke,
	place: (column: number, row: number) -> Vector3,
	rise: (column: number, row: number) -> number,
	each: (frame: CFrame, long: number) -> ()
)
	local dc, dr = stroke.C2 - stroke.C1, stroke.R2 - stroke.R1
	local cells = math.sqrt(dc * dc + dr * dr)
	local count = math.max(1, math.ceil(cells / HILLS.Sample))
	local function height(i: number): number
		return rise(stroke.C1 + dc * i / count, stroke.R1 + dr * i / count)
	end
	local from = 0
	while from < count do
		local to = from + 1
		-- As far as a straight line stays close to the ground
		while to < count do
			local a, z = height(from), height(to + 1)
			local close = true
			for i = from + 1, to do
				close = close and math.abs(a + (z - a) * (i - from) / (to + 1 - from) - height(i)) < HILLS.Close
			end
			if not close then
				break
			end
			to += 1
		end
		local function point(i: number): Vector3
			local c, r = stroke.C1 + dc * i / count, stroke.R1 + dr * i / count
			return place(c, r) + Vector3.new(0, rise(c, r), 0)
		end
		local a, z = point(from), point(to)
		local long = (z - a).Magnitude
		if long < 1e-4 then
			each(CFrame.new(a), 0)
			return
		end
		local ahead = (z - a) / long
		local c, r = stroke.C1 + dc * (from + to) / 2 / count, stroke.R1 + dr * (from + to) / 2 / count
		local up =
			Vector3.new((rise(c - 0.5, r) - rise(c + 0.5, r)) / CELL, 1, (rise(c, r - 0.5) - rise(c, r + 0.5)) / CELL)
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
			b:Blob(
				size.X * HILLS.Foot,
				size.Y * HILLS.FootHigh,
				size.Z * HILLS.Foot,
				CFrame.new(middle),
				LAND.Grass:Lerp(LAND.MossDark, 0.5),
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

-- How far along a ray (in the space of the limb) it meets the ground of a deck, given where it meets the flat ground
function Hills.Hit(id: GridId, from: Vector3, dir: Vector3, flat: number): number
	local grid = GridConfig.Grids[id]
	local tallest = 0
	for _, hill in GridConfig.Hills[id] or {} do
		tallest = math.max(tallest, hill.Up)
	end
	if tallest == 0 or dir.Y >= 0 then
		return flat
	end
	local ground = from.Y + dir.Y * flat
	local first = flat + tallest / dir.Y
	-- Steps of about half a cell over the ground
	local reach = (flat - first) * dir.Magnitude
	local count = math.clamp(math.ceil(reach / (CELL * 0.5)), 1, 64)
	local shelf = grid.Shelf
	for i = 0, count do
		local t = first + (flat - first) * i / count
		local place = from + dir * t
		local cell = Grid.CellAt(id, Vector3.new(place.X, ground, place.Z))
		if cell == nil then
			continue
		end
		local column, row = Grid.At(id, cell)
		local spot = Land.Spot(id, column, row)
		if shelf and math.abs(spot.Y + grid.Center.Y - ground) > 0.01 then
			continue -- another shelf's ground
		end
		local rise = Grid.Rise(
			id,
			column + (place.X - grid.Center.X - spot.X) / CELL,
			row + (place.Z - grid.Center.Z - spot.Z) / CELL
		)
		if t > 0 and place.Y - ground <= rise then
			return t
		end
	end
	return flat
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

return table.freeze(Hills)
