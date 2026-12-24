--!strict
-- What the caves and the decks have in common: reading a grid's cells, covering an area with as few rectangles as
-- possible, following the edge of an area, and where a cell is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GridConfig = require(Shared.Config.GridConfig)

local Kit = require(script.Parent.Parent.Town.Kit)

type GridId = GridConfig.GridId

-- Everything the look of one grid depends on
export type View = {
	Id: GridId,
	Cells: string, -- see GridConfig
	Found: string, -- cave cells whose treasure is gone
	Golem: string?, -- key of GolemConfig.Kinds
	TownId: number,
	Taken: { [number]: string }, -- cell → kind of the building on it
	Paved: boolean, -- roads are laid with stone
}
export type Rect = { C1: number, R1: number, C2: number, R2: number }
-- The corner of an area where its edge turns inwards, to be cut off: the cell, which corner, and how long the legs are
export type Cut = { C: number, R: number, X: number, Z: number, Size: number }
-- A straight piece of the edge. `Side`: 1 towards -Z, 2 towards +X, 3 towards +Z, 4 towards -X. From cell A to B along it;
-- TrimA and TrimB are what the corners take away (negative where the edge turns outwards).
export type Edge = { Side: number, Line: number, A: number, B: number, TrimA: number, TrimB: number }
export type Has = (column: number, row: number) -> boolean

local Land = { Cell = GridConfig.Cell }

local CELL = GridConfig.Cell

-- The place of a cell's middle, on the ground, from the grid's Center.
function Land.Spot(id: GridId, column: number, row: number): Vector3
	local grid = GridConfig.Grids[id]
	local x = (column - (grid.Columns + 1) / 2) * CELL
	if grid.Kind == "Cave" then
		return Vector3.new(x, (row - 1) * CELL, 0)
	end
	local shelf = grid.Shelf
	local step = if shelf then (row - 1) // shelf.Rows else 0
	return Vector3.new(
		x,
		if shelf then -step * shelf.Drop else 0,
		(row - (grid.Rows + 1) / 2) * CELL + (if shelf then step * shelf.Out else 0)
	)
end

-- As few rectangles as a simple look gives, over all cells that `has` names. Tries both ways round.
function Land.Rects(columns: number, rows: number, has: Has): { Rect }
	local best: { Rect }? = nil
	for way = 1, 2 do
		local used: { [number]: boolean } = {}
		local rects: { Rect } = {}
		local function free(c: number, r: number): boolean
			return c <= columns and r <= rows and not used[(r - 1) * columns + c] and has(c, r)
		end
		for row = 1, rows do
			for column = 1, columns do
				if not free(column, row) then
					continue
				end
				local c2, r2 = column, row
				local function wider(): boolean
					for r = row, r2 do
						if not free(c2 + 1, r) then
							return false
						end
					end
					c2 += 1
					return true
				end
				local function longer(): boolean
					for c = column, c2 do
						if not free(c, r2 + 1) then
							return false
						end
					end
					r2 += 1
					return true
				end
				local first, second = if way == 1 then wider else longer, if way == 1 then longer else wider
				local growing = true
				while growing do
					growing = first()
				end
				growing = true
				while growing do
					growing = second()
				end
				for r = row, r2 do
					for c = column, c2 do
						used[(r - 1) * columns + c] = true
					end
				end
				table.insert(rects, { C1 = column, R1 = row, C2 = c2, R2 = r2 })
			end
		end
		if best == nil or #rects < #best then
			best = rects
		end
	end
	return best :: { Rect }
end

local OUT_X, OUT_Z = { 0, 1, 0, -1 }, { -1, 0, 1, 0 }

-- The edge of an area seen from inside. `solid` says whether there is land beyond (and not the open air), `most` how
-- many cells a cut corner may take. On diagonal stairs the cuts join up into a straight bank.
function Land.Edge(columns: number, rows: number, has: Has, solid: Has, most: number): ({ Edge }, { Cut })
	local edges: { Edge } = {}
	local cuts: { Cut } = {}
	local function edge(c: number, r: number, side: number): boolean
		return has(c, r) and not has(c + OUT_X[side], r + OUT_Z[side]) and solid(c + OUT_X[side], r + OUT_Z[side])
	end
	-- By cell and side, the piece of edge it belongs to
	local whose: { [number]: Edge } = {}
	for side = 1, 4 do
		local alongX = side % 2 == 1
		for line = 1, if alongX then rows else columns do
			local current: Edge? = nil
			for i = 1, if alongX then columns else rows do
				local c, r = if alongX then i else line, if alongX then line else i
				if edge(c, r, side) then
					if current == nil then
						local fresh: Edge = { Side = side, Line = line, A = i, B = i, TrimA = 0, TrimB = 0 }
						table.insert(edges, fresh)
						current = fresh
					end
					local mine = current :: Edge
					mine.B = i
					whose[((r - 1) * columns + c) * 4 + side] = mine
				else
					current = nil
				end
			end
		end
	end
	-- How much of a piece one of its two corners may take
	local function room(piece: Edge): number
		local alongX = piece.Side % 2 == 1
		local function turnsIn(i: number, by: number): boolean
			local c, r = if alongX then i else piece.Line, if alongX then piece.Line else i
			local dc, dr = if alongX then by else 0, if alongX then 0 else by
			return not has(c + dc, r + dr) and solid(c + dc, r + dr)
		end
		local length = piece.B - piece.A + 1
		return if turnsIn(piece.A, -1) and turnsIn(piece.B, 1) then length / 2 else length
	end
	for row = 1, rows do
		for column = 1, columns do
			if not has(column, row) then
				continue
			end
			for _, sideZ in { 1, 3 } do
				for _, sideX in { 2, 4 } do
					local cell = (row - 1) * columns + column
					local a, b = whose[cell * 4 + sideZ], whose[cell * 4 + sideX]
					if a and b then
						local size = math.min(room(a), room(b), most)
						table.insert(cuts, { C = column, R = row, X = OUT_X[sideX], Z = OUT_Z[sideZ], Size = size })
						if OUT_X[sideX] > 0 then
							a.TrimB = size
						else
							a.TrimA = size
						end
						if OUT_Z[sideZ] > 0 then
							b.TrimB = size
						else
							b.TrimA = size
						end
					end
				end
			end
		end
	end
	return edges, cuts
end

Land.OutX, Land.OutZ = OUT_X, OUT_Z

function Land.Between(seed: number, low: number, high: number): number
	return low + Kit.Hash(seed) * (high - low)
end

return table.freeze(Land)
