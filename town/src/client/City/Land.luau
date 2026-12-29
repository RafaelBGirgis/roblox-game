--!strict
-- What the caves and the decks have in common: reading a grid's cells, covering an area with as few rectangles as
-- possible, following the edge of an area, and where a cell is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)

local Kit = require(script.Parent.Parent.Town.Kit)

type GridId = GridConfig.GridId

-- First and last column, first and last row, and the plot
export type Stand = { C1: number, C2: number, R1: number, R2: number, Plot: number }
-- Everything the look of one grid depends on
export type View = {
	Id: GridId,
	Cells: string, -- see GridConfig
	Rock: string?, -- a cavern's nooks with the level of their ceiling (CARVING.md)
	Ceiling: number?, -- of a cavern seen from above: no roof, and walls between its ceilings up to this level's. nil: all of it
	Found: string, -- cave cells whose treasure is gone
	Golem: string?, -- key of GolemConfig.Kinds
	Sculpted: boolean?, -- the host wears the body made of meshes, whose rock goes right up to the caves
	TownId: number,
	Taken: { [number]: string }, -- cell → kind of the building on it
	Paved: boolean, -- roads are laid with stone
	Inner: { Found: { [string]: boolean }, Heart: number }?, -- what has been found in the rock (INNER.md)
	Stands: { Stand }?, -- the ground of every building
	Below: { { Id: GridId, Cells: string, Taken: { [number]: string } } }?, -- of a storey: the open floors under it, the next one first
	Meshed: boolean?, -- the meshes of the mountains are there (Mountain)
	Lower: boolean?, -- of a shelf: the next one down is there, so that water falls onto it
	Gates: { number }?, -- cells with a door into the rock, of a way to a shelf (LinkConfig)
}
export type Rect = { C1: number, R1: number, C2: number, R2: number, Kind: number }
-- The corner of an area where its edge turns inwards, to be cut off: the cell, which corner, and how long the legs are
export type Cut = { C: number, R: number, X: number, Z: number, Size: number }
-- A straight piece of the edge. `Side`: 1 towards -Z, 2 towards +X, 3 towards +Z, 4 towards -X. From cell A to B along it;
-- TrimA and TrimB are what the corners take away (negative where the edge turns outwards).
export type Edge = { Side: number, Line: number, A: number, B: number, TrimA: number, TrimB: number }
export type Has = (column: number, row: number) -> boolean

-- One level piece of ground: a whole deck, or one shelf of the back
export type Field = {
	View: View,
	Level: number,
	First: number, -- rows before it
	Rows: number,
	Columns: number,
	Y: number,
	Z: number, -- of its middle
	Round: boolean,
	Drop: number, -- how far water falls over its back edge
	Below: boolean, -- another shelf lies there
	Walled: { [number]: boolean }, -- sides (see Land.Edge) where the body stands and no water runs off
	Char: (column: number, row: number) -> number?, -- nil beyond the edge
	Water: Has, -- bridges stand in the water too
	Rise: (column: number, row: number) -> number, -- of the hill or mountain there; also between the middles of cells
	Bridge: { [number]: string }, -- by cell of the field: the way a bridge leads there
	Mountain: boolean, -- the ground is one of GridConfig.Mountains
	Key: string,
	Memo: Memo?,
}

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

-- As few rectangles as a simple look gives, over all cells that `has` names; tries both ways round. With `kinds` the cells
-- of one rectangle are all of the same kind (`has` is not asked then, and a kind of nil means no).
function Land.Rects(columns: number, rows: number, has: Has?, kinds: { [number]: number }?): { Rect }
	local wanted: { [number]: number } = kinds or {}
	if has then
		for row = 1, rows do
			for column = 1, columns do
				if has(column, row) then
					wanted[(row - 1) * columns + column] = 1
				end
			end
		end
	end
	local best: { Rect }? = nil
	for way = 1, 2 do
		local left = table.clone(wanted)
		local rects: { Rect } = {}
		for row = 1, rows do
			for column = 1, columns do
				local kind = left[(row - 1) * columns + column]
				if kind == nil then
					continue
				end
				local c2, r2 = column, row
				for turn = 1, 2 do
					if (turn == 1) == (way == 1) then
						local growing = c2 < columns
						while growing do
							for r = row, r2 do
								growing = growing and left[(r - 1) * columns + c2 + 1] == kind
							end
							c2 += if growing then 1 else 0
							growing = growing and c2 < columns
						end
					else
						local growing = r2 < rows
						while growing do
							for c = column, c2 do
								growing = growing and left[r2 * columns + c] == kind
							end
							r2 += if growing then 1 else 0
							growing = growing and r2 < rows
						end
					end
				end
				for r = row, r2 do
					for c = column, c2 do
						left[(r - 1) * columns + c] = nil
					end
				end
				table.insert(rects, { C1 = column, R1 = row, C2 = c2, R2 = r2, Kind = kind })
			end
		end
		if best == nil or #rects < #best then
			best = rects
		end
	end
	return best :: { Rect }
end

-- Drawing again ------------------------------------------------------------------------------------------------------

-- What was drawn last time, by key. What looks the same is taken over as it is, down to the very same shapes, so that a
-- stroke of the brush costs little. A drawing that runs in a coroutine also rests now and then.
type Group = { Sign: string, Specs: { Kit.Spec } }
type Phase = { Sign: string, Keys: { string } }
export type Memo = {
	Old: { [string]: Group },
	New: { [string]: Group },
	OldPhases: { [string]: Phase },
	NewPhases: { [string]: Phase },
	Phase: Phase?,
	Current: Group?,
	From: number, -- where its shapes begin
	Work: number,
	Rest: number, -- work until the next rest
}

function Land.Memo(): Memo
	return { Old = {}, New = {}, OldPhases = {}, NewPhases = {}, From = 1, Work = 0, Rest = 200 }
end

local function close(b: Kit.Sketch, memo: Memo)
	local group = memo.Current
	if group then
		for index = memo.From, #b.Specs do
			table.insert(group.Specs, b.Specs[index])
		end
		memo.Work += (#b.Specs - memo.From + 1) * 4
		memo.Current = nil
	end
end

-- To be called when a drawing is done
function Land.Done(b: Kit.Sketch, memo: Memo)
	close(b, memo)
	memo.Old, memo.New = memo.New, {}
	memo.OldPhases, memo.NewPhases, memo.Phase = memo.NewPhases, {}, nil
	memo.Work = 0
end

-- Forgets a drawing that was left unfinished
function Land.Restart(memo: Memo)
	memo.New, memo.NewPhases, memo.Phase, memo.Current, memo.Work = {}, {}, nil, nil, 0
end

function Land.Breathe(memo: Memo?, work: number)
	if memo then
		memo.Work += work
		if memo.Work > memo.Rest and coroutine.isyieldable() then
			memo.Work = 0
			coroutine.yield()
		end
	end
end

-- Starts the group `key`; everything it depends on goes into `sign`. True when it was the same last time and needs no more.
function Land.Again(b: Kit.Sketch, memo: Memo?, key: string, sign: string): boolean
	b.Key = key
	if memo == nil then
		return false
	end
	close(b, memo)
	Land.Breathe(memo, 1)
	if memo.Phase then
		table.insert(memo.Phase.Keys, key)
	end
	local group = memo.Old[key]
	if group and group.Sign == sign then
		for _, spec in group.Specs do
			table.insert(b.Specs, spec)
		end
		memo.New[key] = group
		return true
	end
	local fresh: Group = { Sign = sign, Specs = {} }
	memo.New[key], memo.Current, memo.From = fresh, fresh, #b.Specs + 1
	return false
end

-- The same for many groups at once: everything that is drawn from here to the next phase depends on `sign` alone. True when
-- it was the same last time and is there already. An empty name ends the last phase.
function Land.Phase(b: Kit.Sketch, memo: Memo?, name: string, sign: string): boolean
	if memo == nil then
		return false
	end
	close(b, memo)
	memo.Phase = nil
	if name == "" then
		return false
	end
	local before = memo.OldPhases[name]
	if before and before.Sign == sign then
		for _, key in before.Keys do
			local group = memo.Old[key]
			for _, spec in group.Specs do
				table.insert(b.Specs, spec)
			end
			memo.New[key] = group
		end
		memo.NewPhases[name] = before
		Land.Breathe(memo, 5)
		return true
	end
	local fresh: Phase = { Sign = sign, Keys = {} }
	memo.NewPhases[name], memo.Phase = fresh, fresh
	return false
end

-- What lies in a cave's rock, by cell. It never changes, and finding out takes a while.
local secrets: { [string]: { [number]: string } } = {}
function Land.Secrets(townId: number, id: GridId): { [number]: string }
	local key = `{townId}{id}`
	local found = secrets[key]
	if found == nil then
		found = {}
		for cell = 1, Grid.Count(id) do
			found[cell] = Grid.Secret(townId, id, cell) :: any
		end
		secrets[key] = found
	end
	return found
end

local OUT_X, OUT_Z = { 0, 1, 0, -1 }, { -1, 0, 1, 0 }

-- The edge of an area seen from inside. `solid` says whether there is land beyond (and not the open air), `most` how
-- many cells a cut corner may take. On diagonal stairs the cuts join up into a straight bank. `limit` may allow less at
-- one corner: the cell, and which of its corners (X and Z, each -1 or 1).
function Land.Edge(
	columns: number,
	rows: number,
	has: Has,
	solid: Has,
	most: number,
	limit: ((column: number, row: number, x: number, z: number) -> number)?
): ({ Edge }, { Cut })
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
						if limit then
							size = math.min(size, limit(column, row, OUT_X[sideX], OUT_Z[sideZ]))
						end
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
