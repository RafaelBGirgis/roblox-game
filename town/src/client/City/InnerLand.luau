--!strict
-- What the golem is made of inside, as one sees it (INNER.md): the colours of the rock, hints of what is hidden in it, the
-- places that have been found, and the heart as it grows. Called by CaveLand.Draw, in its space and with its keys.
--
-- The rock stays calm: its large blocks take the colour of the ground rock of their layer, and seams are leaning slabs on
-- the face, so that they show what is where without showing the cells.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GolemConfig = require(Shared.Config.GolemConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local Inner = require(Shared.Inner)
local InnerConfig = require(Shared.Config.InnerConfig)
local InnerStyle = require(Shared.Config.InnerStyle)

local Hints = require(script.Parent.Inner.Hints)
local InnerTypes = require(script.Parent.Inner.InnerTypes)
local Kit = require(script.Parent.Parent.Town.Kit)
local Land = require(script.Parent.Land)

type GridId = GridConfig.GridId

local PLACES: { [InnerConfig.PlaceId]: InnerTypes.Place } = {
	OldChamber = require(script.Parent.Inner.OldChamber) :: any,
	CrystalPocket = require(script.Parent.Inner.CrystalPocket) :: any,
	Spring = require(script.Parent.Inner.Spring) :: any,
	FossilBed = require(script.Parent.Inner.FossilBed) :: any,
	EmberVein = require(script.Parent.Inner.EmberVein) :: any,
	GlowGarden = require(script.Parent.Inner.GlowGarden) :: any,
	RootHall = require(script.Parent.Inner.RootHall) :: any,
	HeartShard = require(script.Parent.Inner.HeartShard) :: any,
}

local InnerLand = {}

local at, hash, between = Kit.At, Kit.Hash, Land.Between
local CELL = GridConfig.Cell
local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)

-- A cave as CaveLand draws it
export type Cave = {
	View: Land.View,
	Level: number,
	Memo: Land.Memo?,
	Kind: GolemConfig.Kind,
	Wall: number, -- Z of the wall behind the rooms
	Face: (height: number) -> number, -- Z of the rock's face
}

-- The column in the grid of a column as somebody sees it, and the other way round
local function turned(id: GridId, column: number): number
	local grid = GridConfig.Grids[id]
	return if grid.Faces == "Back" then grid.Columns + 1 - column else column
end

-- The ground rock --------------------------------------------------------------------------------------------------------

local grounds: { [GridId]: { [number]: number } } = {}

-- The layer of the block a cell is drawn with, seen from outside. Blocks are larger than cells, or a round border between
-- two layers would take a hundred parts.
function InnerLand.Layer(id: GridId, column: number, row: number): number
	local known = grounds[id]
	if known == nil then
		known = {}
		grounds[id] = known
	end
	local grid = GridConfig.Grids[id]
	local step = InnerStyle.Tile
	local c = math.min(((column - 1) // step + 0.5) * step + 0.5, grid.Columns) // 1
	local r = math.min(((row - 1) // step + 0.5) * step + 0.5, grid.Rows) // 1
	local cell = Grid.Cell(id, turned(id, c), r)
	local layer = known[cell]
	if layer == nil then
		layer = Inner.Layer(id, cell)
		known[cell] = layer
	end
	return layer
end

local function blend(rock: InnerConfig.RockId, layer: number, stone: Color3, share: number): Color3
	return stone
		:Lerp(InnerConfig.Rocks[rock].Color, share)
		:Lerp(BLACK, InnerConfig.Layers[layer].Shade * InnerStyle.Shade)
end

-- The colour of a block of rock that would be `stone` if all rock were the same
function InnerLand.Ground(id: GridId, layer: number, stone: Color3): Color3
	return blend(InnerConfig.Strata[id].Ground[layer], layer, stone, InnerStyle.GroundShare)
end

-- Drawing ------------------------------------------------------------------------------------------------------------------

local function seams(b: Kit.Sketch, cave: Cave, open: (number, number) -> boolean)
	local view, level = cave.View, cave.Level
	local grid = GridConfig.Grids[view.Id]
	local columns, rows = grid.Columns, grid.Rows
	local strata = InnerConfig.Strata[view.Id]
	local kinds: { [number]: number } = {}
	local names: { [number]: InnerConfig.RockId } = {}
	for row = 1, rows do
		Land.Breathe(cave.Memo, 8)
		for column = 1, columns do
			if not open(column, row) then
				local rock, layer = Inner.Rock(view.TownId, view.Id, Grid.Cell(view.Id, turned(view.Id, column), row))
				if rock and rock ~= strata.Ground[layer] then
					local order = InnerConfig.Rocks[rock].Order
					kinds[(row - 1) * columns + column] = order * 4 + layer
					names[order] = rock
				end
			end
		end
	end
	local rects = Land.Rects(columns, rows, nil, kinds)
	local function area(rect: Land.Rect): number
		return (rect.C2 - rect.C1 + 1) * (rect.R2 - rect.R1 + 1)
	end
	table.sort(rects, function(p: Land.Rect, q: Land.Rect): boolean
		local a, c = area(p), area(q)
		return if a ~= c then a > c else p.R1 * columns + p.C1 < q.R1 * columns + q.C1
	end)
	Land.Breathe(cave.Memo, 60)
	-- How far a patch may reach over its cells on one side: nowhere over a hollow or the edge
	local function reach(c1: number, r1: number, c2: number, r2: number, long: number): number
		for row = r1, r2 do
			for column = c1, c2 do
				if column < 1 or column > columns or row < 1 or row > rows or open(column, row) then
					return 0
				end
			end
		end
		return math.min(long * 0.16 + 0.2, 0.9)
	end
	local shining = InnerStyle.Shining[level]
	local most = InnerStyle.Seams[level]
	if columns < 30 then
		most //= 2
		shining //= 2
	end
	for index, rect in rects do
		if index > most then
			break
		end
		local wide, high = rect.C2 - rect.C1 + 1, rect.R2 - rect.R1 + 1
		if wide * high < 2 then
			break
		end
		local left = reach(rect.C1 - 1, rect.R1, rect.C1 - 1, rect.R2, wide)
		local right = reach(rect.C2 + 1, rect.R1, rect.C2 + 1, rect.R2, wide)
		local low = reach(rect.C1, rect.R1 - 1, rect.C2, rect.R1 - 1, high)
		local top = reach(rect.C1, rect.R2 + 1, rect.C2, rect.R2 + 1, high)
		local rock = names[rect.Kind // 4]
		local glow = InnerConfig.Rocks[rock].Glow
		local shines = glow ~= nil and shining > 0
		if shines then
			shining -= 1
		end
		if
			Land.Again(
				b,
				cave.Memo,
				`v{rect.R1 * columns + rect.C1}`,
				`{rect.Kind}.{wide}.{high}.{left}.{right}.{low}.{top}.{shines}`
			)
		then
			continue
		end
		local seed = rect.R1 * 53 + rect.C1
		local x = ((rect.C1 + rect.C2 + right - left) / 2 - (columns + 1) / 2) * CELL
		local y = ((rect.R1 + rect.R2 - 1 + top - low) / 2) * CELL
		local spot = at(x, y, cave.Face(y))
		local color = blend(rock, rect.Kind % 4, cave.Kind.Stone, InnerStyle.SeamShare)
		-- A slab that leans, so that its edges sink into the rock here and there and no two look alike
		local long, tall = (wide + left + right) * CELL, (high + low + top) * CELL
		b:Block(
			long * 0.95,
			tall * 0.95,
			0.05,
			spot
				* at(
					0,
					0,
					0.018,
					math.clamp(0.45 / tall, 0.6, 5) * (if hash(seed + 2) > 0.5 then 1 else -1),
					math.clamp(0.45 / long, 0.6, 5) * (if hash(seed + 3) > 0.5 then 1 else -1),
					between(seed + 4, -9, 9) / math.max(1, wide / high, high / wide)
				),
			color:Lerp(if seed % 2 == 0 then WHITE else BLACK, between(seed, 0, 0.06)),
			{ Level = 1, Material = cave.Kind.Material }
		)
		if shines and glow then
			-- A splinter that shines
			local lit = InnerConfig.Rocks[rock].Color:Lerp(InnerStyle.Shine[rock] or WHITE, glow)
			b:Block(
				0.012,
				math.min(high, 3) * CELL * 0.5,
				0.014,
				spot * at((hash(seed) - 0.5) * wide * CELL * 0.4, 0, -0.009, 0, 45, between(seed + 1, -50, 50)),
				lit,
				{ Level = 1, Tag = "Lit" }
			)
		end
	end
end

local function hints(b: Kit.Sketch, cave: Cave, open: (number, number) -> boolean, isFound: (Inner.Spot) -> boolean)
	local view = cave.View
	local columns = GridConfig.Grids[view.Id].Columns
	for number, spot in Inner.Spots(view.TownId, view.Id) do
		if isFound(spot) then
			continue
		end
		-- One or two of its cells that touch a hollow, not side by side
		local shown, lastC, lastR = 0, -9, -9
		for _, cell in spot.Cells do
			local column, row = Grid.At(view.Id, cell)
			column = turned(view.Id, column)
			if
				shown < 2
				and not open(column, row)
				and (open(column - 1, row) or open(column + 1, row) or open(column, row - 1) or open(column, row + 1))
				and math.abs(column - lastC) + math.abs(row - lastR) > 2
			then
				shown, lastC, lastR = shown + 1, column, row
				if not Land.Again(b, cave.Memo, `h{cell}`, "") then
					local y = (row - 0.5) * CELL
					local place = at((column - (columns + 1) / 2) * CELL, y, cave.Face(y) - 0.004)
					Hints[InnerConfig.Places[spot.Id].Hint](b, place, CELL, cave.Level, number * 17 + cell)
				end
			end
		end
	end
end

local function places(b: Kit.Sketch, cave: Cave, open: (number, number) -> boolean, isFound: (Inner.Spot) -> boolean)
	local view = cave.View
	local columns = GridConfig.Grids[view.Id].Columns
	for number, spot in Inner.Spots(view.TownId, view.Id) do
		if not isFound(spot) then
			continue
		end
		local wide, high = spot.Right - spot.Left + 1, spot.Top - spot.Bottom + 1
		local first = math.min(turned(view.Id, spot.Left), turned(view.Id, spot.Right)) -- column 1 of the room
		local dug: { [number]: boolean }, free: { [number]: boolean } = {}, {}
		local sign: { string } = {}
		for row = 1, high do
			for column = 1, wide do
				local c, r = first + column - 1, spot.Bottom + row - 1
				local index = row * 16 + column
				dug[index] = open(c, r)
				free[index] = dug[index] and view.Taken[Grid.Cell(view.Id, turned(view.Id, c), r)] == nil
				table.insert(sign, if free[index] then "2" elseif dug[index] then "1" else "0")
			end
		end
		if Land.Again(b, cave.Memo, `f{spot.Key}`, table.concat(sign)) then
			continue
		end
		local function x(column: number): number
			return (first + column - 1 - (columns + 1) / 2) * CELL
		end
		local room: InnerTypes.Room = {
			Wide = wide,
			High = high,
			Cell = CELL,
			Level = cave.Level,
			Seed = view.TownId % 9973 + number * 131,
			Kind = cave.Kind,
			Wall = cave.Wall,
			Free = function(column: number, row: number): boolean
				return column >= 1 and column <= wide and free[row * 16 + column] == true
			end,
			Dug = function(column: number, row: number): boolean
				return column >= 1 and column <= wide and dug[row * 16 + column] == true
			end,
			Spot = function(column: number, row: number): CFrame
				local y = (spot.Bottom + row - 1.5) * CELL
				local index = math.clamp(math.round(row), 1, high) * 16 + math.clamp(math.round(column), 1, wide)
				return at(x(column), y, if dug[index] then cave.Wall - 0.006 else cave.Face(y) - 0.004)
			end,
			Floor = function(column: number, row: number, depth: number): CFrame
				local y = (spot.Bottom + row - 2) * CELL
				local front = cave.Face(y)
				return at(x(column), y + 0.002, front + (cave.Wall - front) * depth)
			end,
		}
		PLACES[spot.Id].Draw(b, room)
	end
end

-- The heart itself is a stone of the golem's (GolemShape); this is what grows around it
local function heart(b: Kit.Sketch, cave: Cave, size: number)
	if size <= 0 or Land.Again(b, cave.Memo, "heart", `{size}`) then
		return
	end
	local home = GridConfig.Heart
	local columns = GridConfig.Grids[cave.View.Id].Columns
	local style = InnerStyle.Heart
	local middle = at(
		((home.Left + home.Right) / 2 - (columns + 1) / 2) * CELL,
		(home.Bottom + home.Top - 1) / 2 * CELL,
		cave.Wall + style.Behind
	)
	local color = cave.Kind.Glow
	b:Ball(style.Size + size * style.Grow, middle, color, { Level = 1, Tag = "Lit", Transparency = style.Clear })
	if cave.Level < 2 then
		return
	end
	-- Splinters that have grown back, a few more for each level
	local rays = if cave.Level >= 3 then size * 2 + 2 else size + 2
	for i = 1, rays do
		local long = between(i * 7, 0.09, 0.13) * (1 + size * 0.12)
		b:Block(
			0.026,
			long,
			0.026,
			middle
				* CFrame.Angles(0, 0, i / rays * math.pi * 2)
				* at(0, (style.Size + size * style.Grow) / 2 + long * 0.35, 0.01, 0, 45, 0),
			color:Lerp(WHITE, between(i, 0.05, 0.3)),
			{ Level = 1, Tag = "Lit" }
		)
	end
end

-- Everything that lies on the rock or in its hollows. `open(column, row)` is asked as somebody sees the cave from outside.
function InnerLand.Draw(b: Kit.Sketch, cave: Cave, open: (number, number) -> boolean)
	local view = cave.View
	local inner = view.Inner
	local function isFound(spot: Inner.Spot): boolean
		return inner ~= nil and inner.Found[spot.Key] == true
	end
	if cave.Level >= 2 then
		seams(b, cave, open)
		Land.Breathe(cave.Memo, 40)
		hints(b, cave, open, isFound)
	end
	places(b, cave, open, isFound)
	if view.Id == GridConfig.Heart.Grid and inner then
		heart(b, cave, inner.Heart)
	end
	Land.Breathe(cave.Memo, 40)
end

-- What the look of a cave depends on besides its cells, for whoever keeps pictures
function InnerLand.Sign(view: Land.View): string
	local inner = view.Inner
	if inner == nil then
		return ""
	end
	-- Asked every frame, so it does not look at the rock itself
	local found: { string } = {}
	for key in inner.Found do
		if string.find(key, view.Id, 1, true) == 1 then
			table.insert(found, key)
		end
	end
	table.sort(found)
	return `{inner.Heart}|{table.concat(found, ",")}`
end

return table.freeze(InnerLand)
