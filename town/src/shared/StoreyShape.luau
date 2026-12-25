--!strict
-- What a storey is made of (STOREYS.md): which cells have a floor, where its edge is open and needs a railing, where its posts
-- stand on the floors below, and how its stairs wind up. The client draws it (client/City/StoreyLand) and Shared/Inside makes
-- of the same what a hero stands on and bumps into, so that both are always the same thing.
--
-- Pure. All in cells: X from the grid's left edge (cell 1 is 0..1), Z from its front edge, Y from the storey's own floor.
local Carve = require(script.Parent.Carve)
local CarveConfig = require(script.Parent.Config.CarveConfig)
local CityConfig = require(script.Parent.Config.CityConfig)
local Grid = require(script.Parent.Grid)
local GridConfig = require(script.Parent.Config.GridConfig)
local KingdomTypes = require(script.Parent.KingdomTypes)
local StoreyConfig = require(script.Parent.Config.StoreyConfig)
local StoreyStyle = require(script.Parent.Config.StoreyStyle)

type GridId = GridConfig.GridId
type State = KingdomTypes.KingdomState

-- A floor under the storey: its cells and those that a building covers
export type Below = { Id: GridId, Cells: string, Taken: { [number]: any } }
export type Input = {
	Id: GridId,
	Cells: string,
	Rock: string, -- the nooks of its cavern (Carve.Rock)
	Below: { Below }, -- from the one right under it down to the cavern
}
-- A straight piece of the edge, from From to To along X or Z. `Side`: 1 towards -Z, 2 +X, 3 +Z, 4 -X. "Rock": rock stands
-- there. "Drop": open air. "Well": the hole its own stairs come up through. "Stairs": where one steps onto them.
export type EdgeKind = "Rock" | "Drop" | "Well" | "Stairs"
-- `Before` and `After`: the floor goes on round the corner at that end, as at the corners of a hole.
export type Edge = {
	Side: number,
	Line: number,
	From: number,
	To: number,
	Kind: EdgeKind,
	Before: boolean,
	After: boolean,
}
export type Post = { Key: string, X: number, Z: number, Foot: number }
-- Stairs round the middle of their two by two cells. `Side`: 1 or -1 along X, where the landing lies; `Way`: along Z, where
-- the half lies through which one comes in below. They end in the other half, `Rise` higher.
export type Stairs = { X: number, Z: number, Side: number, Way: number, Rise: number, From: GridId }
export type Shape = { Floor: { [number]: boolean }, Edges: { Edge }, Posts: { Post }, Stairs: Stairs }

local StoreyShape = {}

local CEILINGS = CarveConfig.Ceilings
local FREE, ROAD = string.byte("."), string.byte("r")
local OUT_X, OUT_Z = { 0, 1, 0, -1 }, { -1, 0, 1, 0 }
local POST = StoreyStyle.Post

function StoreyShape.Is(id: GridId): boolean
	return GridConfig.Grids[id].Kind == "Storey"
end

function StoreyShape.Stairs(id: GridId): Stairs
	local at = StoreyConfig.Storeys[id].Stairs
	local from = at.From :: GridId
	return {
		X = at.Left, -- the line between its two columns and that between its two rows
		Z = at.Front,
		Side = if at.Landing.Left > at.Right then 1 else -1,
		Way = if at.Row == at.Back then 1 else -1,
		Rise = Grid.HighOf(id) - Grid.HighOf(from),
		From = from,
	}
end

-- The way a step points from the middle, `angle` around from the landing: along X and along Z
function StoreyShape.Around(stairs: Stairs, angle: number): (number, number)
	return stairs.Side * math.cos(angle), stairs.Way * math.sin(angle)
end

-- They rise between these two angles: between the corners at both ends of the way in and of the way out
StoreyShape.First = math.pi / 4
StoreyShape.Last = StoreyStyle.Stairs.Turns * 2 * math.pi - math.pi / 4

-- How far it is from the middle to the edge of the two by two cells that way
function StoreyShape.Reach(angle: number): number
	return 1 / math.max(math.abs(math.cos(angle)), math.abs(math.sin(angle)))
end

-- Whether a building may be passed by: what stands on a floor below, for a post
local function free(below: Below, cell: number): boolean
	return string.byte(below.Cells, cell) == FREE
		and below.Taken[cell] == nil
		and not Grid.IsWay(below.Id, cell)
		and not Grid.IsHeart(below.Id, cell)
end

-- The ground a post under this cell stands on, as Y; nil where something is in its way
local function footOf(input: Input, high: number, stairs: { [GridId]: { [number]: boolean } }, cell: number): number?
	for _, below in input.Below do
		local byte = string.byte(below.Cells, cell)
		local well = stairs[below.Id]
		if well and well[cell] then
			return nil
		elseif free(below, cell) then
			return Grid.HighOf(below.Id) - high
		elseif byte ~= string.byte("x") or Grid.IsWell(below.Id, cell) then
			return nil
		end
	end
	return nil
end

-- The cells its floor has, without the hole of its stairs
function StoreyShape.Floor(id: GridId, cells: string): { [number]: boolean }
	local floor: { [number]: boolean } = {}
	for cell = 1, Grid.Count(id) do
		local byte = string.byte(cells, cell)
		if (byte == FREE or byte == ROAD) and not Grid.IsWell(id, cell) then
			floor[cell] = true
		end
	end
	return floor
end

local function edgesOf(input: Input, floor: { [number]: boolean }, stairs: Stairs): { Edge }
	local id = input.Id
	local shape = Grid.Shape(id)
	local columns, rows = shape.Columns, shape.Rows
	local high = Grid.HighOf(id)
	-- Is the air open over a nook, as high as this floor lies?
	local function airy(column: number, row: number): boolean
		if column < 1 or column > columns * 2 or row < 1 or row > rows * 2 then
			return false
		end
		local level = string.byte(input.Rock, (row - 1) * columns * 2 + column) - 48
		return level > 0 and CEILINGS[level] > high
	end
	local exitRow = if stairs.Way > 0 then stairs.Z else stairs.Z + 1
	local exitColumn = if stairs.Side > 0 then stairs.X + 2 else stairs.X - 1
	local function kindOf(column: number, row: number, side: number): EdgeKind?
		if not floor[(row - 1) * columns + column] then
			return nil
		end
		local c, r = column + OUT_X[side], row + OUT_Z[side]
		if c >= 1 and c <= columns and r >= 1 and r <= rows then
			local beside = (r - 1) * columns + c
			if floor[beside] then
				return nil
			elseif Grid.IsWell(id, beside) then
				return if row == exitRow and column == exitColumn and side % 2 == 0 then "Stairs" else "Well"
			end
		end
		-- A cell that is air altogether, so that a floor could be there. Where the rock takes a part of it no railing is needed
		local open = airy(c * 2 - 1, r * 2 - 1)
			and airy(c * 2, r * 2 - 1)
			and airy(c * 2 - 1, r * 2)
			and airy(c * 2, r * 2)
		return if open then "Drop" else "Rock"
	end
	local edges: { Edge } = {}
	for side = 1, 4 do
		local alongX = side % 2 == 1
		for line = 1, if alongX then rows else columns do
			local current: Edge? = nil
			for i = 1, if alongX then columns else rows do
				local kind = if alongX then kindOf(i, line, side) else kindOf(line, i, side)
				if kind == nil then
					current = nil
				elseif current and current.Kind == kind then
					current.To = i
				else
					local fresh: Edge = {
						Side = side,
						Line = if side == 2 or side == 3 then line else line - 1,
						From = i - 1,
						To = i,
						Kind = kind,
						Before = false,
						After = false,
					}
					table.insert(edges, fresh)
					current = fresh
				end
			end
		end
	end
	local function isFloor(column: number, row: number): boolean
		return column >= 1
			and column <= columns
			and row >= 1
			and row <= rows
			and floor[(row - 1) * columns + column] == true
	end
	for _, edge in edges do
		local alongX = edge.Side % 2 == 1
		local function round(i: number): boolean
			if alongX then
				return isFloor(i, edge.Line) and isFloor(i, edge.Line + 1)
			end
			return isFloor(edge.Line, i) and isFloor(edge.Line + 1, i)
		end
		edge.Before, edge.After = round(edge.From), round(edge.To + 1)
	end
	return edges
end

local function postsOf(input: Input, floor: { [number]: boolean }, edges: { Edge }): { Post }
	local id = input.Id
	local shape = Grid.Shape(id)
	local columns, rows = shape.Columns, shape.Rows
	local high = Grid.HighOf(id)
	-- Where stairs start on a floor below, those of this storey among them
	local stairs: { [GridId]: { [number]: boolean } } = {}
	for _, below in input.Below do
		local taken: { [number]: boolean } = {}
		for _, storey in Grid.Storeys(id) do
			if StoreyShape.Is(storey) and StoreyConfig.Storeys[storey].Stairs.From == below.Id then
				local at = StoreyConfig.Storeys[storey].Stairs
				for _, box in { at :: StoreyConfig.Box, at.Landing } do -- and where one steps onto them
					for row = box.Front, box.Back do
						for column = box.Left, box.Right do
							taken[Grid.Cell(id, column, row)] = true
						end
					end
				end
			end
		end
		stairs[below.Id] = taken
	end
	local posts: { Post } = {}
	-- Lamps stand beside roads
	local function besideRoad(cell: number): boolean
		for _, below in input.Below do
			for _, beside in { cell - 1, cell + 1, cell - columns, cell + columns } do
				if string.byte(below.Cells, beside) == ROAD then
					return true
				end
			end
		end
		return false
	end
	-- Stands one as near as can be to a cell, unless there is one already. `along`: it may move that way only
	local function put(column: number, row: number, outX: number, outZ: number, along: boolean, apart: number)
		for _, post in posts do
			if math.max(math.abs(post.X - column + 0.5), math.abs(post.Z - row + 0.5)) < apart - 0.5 then
				return
			end
		end
		for try = 0, POST.Look * 2 + 1 do
			local far, choosy = try % (POST.Look + 1), try <= POST.Look
			for dz = -far, far do
				for dx = -far, far do
					if
						math.max(math.abs(dx), math.abs(dz)) ~= far
						or (along and ((outX ~= 0 and dx ~= 0) or (outZ ~= 0 and dz ~= 0)))
					then
						continue
					end
					local c, r = column + dx, row + dz
					if c < 1 or c > columns or r < 1 or r > rows then
						continue
					end
					local cell = (r - 1) * columns + c
					local foot = if floor[cell] then footOf(input, high, stairs, cell) else nil
					if foot and not (choosy and besideRoad(cell)) then
						table.insert(posts, {
							Key = `{c}_{r}`,
							X = c - 0.5 + outX * POST.Out,
							Z = r - 0.5 + outZ * POST.Out,
							Foot = foot,
						})
						return
					end
				end
			end
		end
	end
	for _, edge in edges do
		if edge.Kind ~= "Drop" then
			continue
		end
		local outX, outZ = OUT_X[edge.Side], OUT_Z[edge.Side]
		local line = if edge.Side == 2 or edge.Side == 3 then edge.Line else edge.Line + 1
		local count = math.max(1, math.ceil((edge.To - edge.From - 1) / StoreyConfig.PostEvery))
		for step = 0, count do
			local i = edge.From + 1 + math.round((edge.To - edge.From - 1) * step / count)
			put(if outX ~= 0 then line else i, if outX ~= 0 then i else line, outX, outZ, true, POST.Apart)
		end
	end
	local first = POST.Inner // 2
	for row = first, rows, POST.Inner do
		for column = first, columns, POST.Inner do
			if floor[(row - 1) * columns + column] then
				put(column, row, 0, 0, false, POST.Apart)
			end
		end
	end
	return posts
end

function StoreyShape.Of(input: Input): Shape
	local floor = StoreyShape.Floor(input.Id, input.Cells)
	local stairs = StoreyShape.Stairs(input.Id)
	local edges = edgesOf(input, floor, stairs)
	return { Floor = floor, Edges = edges, Posts = postsOf(input, floor, edges), Stairs = stairs }
end

-- A storey of a kingdom as it is
function StoreyShape.Read(state: State, id: GridId): Input
	local stack = Grid.Storeys(id)
	local below: { Below } = {}
	for index = (table.find(stack, id) or 1) - 1, 1, -1 do
		local under = stack[index]
		local land = state.Land[under]
		if land and (index == 1 or state.Open[under]) then
			local taken: { [number]: any } = {}
			for _, building in state.Buildings do
				if building.Grid == under and CityConfig[building.Kind] then
					for _, cell in Grid.Footprint(under, building.Kind, building.Plot, building.Turn) do
						taken[cell] = building.Kind
					end
				end
			end
			table.insert(below, { Id = under, Cells = land.Cells, Taken = taken })
		end
	end
	local land = state.Land[id]
	return {
		Id = id,
		Cells = if land then land.Cells else Grid.Start(id),
		Rock = Carve.Rock(stack[1], state.Land[stack[1]] or { Cells = Grid.Start(stack[1]), Found = "" }),
		Below = below,
	}
end

return table.freeze(StoreyShape)
