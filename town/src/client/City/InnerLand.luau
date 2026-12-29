--!strict
-- What the golem is made of inside, as one sees it (INNER.md): the colours of the rock, hints of what is hidden in it, the
-- places that have been found, and the heart as it grows. Called by CaveLand.Draw, in its space and with its keys.
--
-- The rock is made of boulders that fit against each other, as the golem is from outside. Each has the colour of the rock it
-- lies in, so they show what is where without showing the cells. From far away it is a few large blocks (CaveLand).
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
	WallColor: Color3,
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

-- Boulders. A cave is shared out among them once and for all: every cell belongs to the nearest seed. Digging takes cells
-- away from a few of them, which shrink; the others stay as they are.
type Seed = { X: number, Y: number, Cells: { number } }
type Box = { C1: number, R1: number, C2: number, R2: number }

local ROCKS: { Kit.Shape } = { "Rock1", "Rock2", "Rock3", "Rock4", "Rock5", "Rock6" }
local shared: { [string]: { Seed } } = {}

local function seedsOf(id: GridId, step: number): { Seed }
	local key = `{id}{step}`
	local known = shared[key]
	if known then
		return known
	end
	local seeds: { Seed } = {}
	local grid = GridConfig.Grids[id]
	local up = step * 0.8
	local lines = math.max(1, math.round(grid.Rows / up))
	for line = 1, lines do
		local count = math.max(1, math.round(grid.Columns / step))
		for i = 1, count + line % 2 do
			local dice = line * 97 + i * 13 + #id * 7
			local cells: { number } = {}
			table.insert(seeds, {
				X = (i - 0.5 - (line % 2) * 0.5 + (hash(dice) - 0.5) * 0.6) * grid.Columns / count + 0.5,
				Y = (line - 0.5 + (hash(dice + 5) - 0.5) * 0.6) * grid.Rows / lines + 0.5,
				Cells = cells,
			})
		end
	end
	for row = 1, grid.Rows do
		for column = 1, grid.Columns do
			local best, nearest = seeds[1], math.huge
			for _, seed in seeds do
				local far = (seed.X - column) ^ 2 + ((seed.Y - row) * 1.25) ^ 2
				if far < nearest then
					best, nearest = seed, far
				end
			end
			table.insert(best.Cells, (row - 1) * grid.Columns + column)
		end
	end
	shared[key] = seeds
	return seeds
end

-- The largest box within `left`, a set of cells
local function largest(columns: number, left: { [number]: boolean }, cells: { number }): Box?
	local best: Box? = nil
	local most = 0
	for _, cell in cells do
		if not left[cell] then
			continue
		end
		local column, row = (cell - 1) % columns + 1, (cell - 1) // columns + 1
		local wide = math.huge
		local r = row
		while true do
			local long = 0
			while long < wide and column + long <= columns and left[(r - 1) * columns + column + long] do
				long += 1
			end
			if long == 0 then
				break
			end
			wide = long
			-- Of two that are as large, the rounder one
			local area = wide * (r - row + 1) - math.abs(wide - (r - row + 1)) * 0.3
			if area > most then
				best, most = { C1 = column, R1 = row, C2 = column + wide - 1, R2 = r }, area
			end
			r += 1
		end
	end
	return best
end

local function boulders(b: Kit.Sketch, cave: Cave, open: (number, number) -> boolean)
	local view, level = cave.View, cave.Level
	local grid = GridConfig.Grids[view.Id]
	local columns, rows = grid.Columns, grid.Rows
	local stone: Kit.Options = { Level = 1, Material = cave.Kind.Material }
	local shining = InnerStyle.Shining[level] // (if columns < 30 then 2 else 1)
	-- How far a boulder reaches out on one side: over its neighbours, a little over a hollow, never over the edge
	local function reach(c1: number, r1: number, c2: number, r2: number, over: number): number
		if c1 < 1 or c2 > columns or r1 < 1 or r2 > rows then
			return 0.1
		end
		for r = r1, r2 do
			for c = c1, c2 do
				if open(c, r) then
					return over
				end
			end
		end
		return InnerStyle.Fit
	end
	for index, seed in seedsOf(view.Id, InnerStyle.Boulder[level]) do
		Land.Breathe(cave.Memo, 6)
		local left: { [number]: boolean } = {}
		for _, cell in seed.Cells do
			if not open((cell - 1) % columns + 1, (cell - 1) // columns + 1) then
				left[cell] = true
			end
		end
		for part = 1, if level >= 4 then 3 elseif level == 3 then 2 else 1 do
			local box = largest(columns, left, seed.Cells)
			if box == nil then
				break
			end
			local wide, high = box.C2 - box.C1 + 1, box.R2 - box.R1 + 1
			if part > 1 and wide * high < 3 then
				break
			end
			for r = box.R1, box.R2 do
				for c = box.C1, box.C2 do
					left[(r - 1) * columns + c] = nil
				end
			end
			local west = reach(box.C1 - 1, box.R1, box.C1 - 1, box.R2, InnerStyle.Over)
			local east = reach(box.C2 + 1, box.R1, box.C2 + 1, box.R2, InnerStyle.Over)
			local low = reach(box.C1, box.R1 - 1, box.C2, box.R1 - 1, InnerStyle.Over)
			local top = reach(box.C1, box.R2 + 1, box.C2, box.R2 + 1, InnerStyle.OverFloor)
			local middleC, middleR = (box.C1 + box.C2) // 2, (box.R1 + box.R2) // 2
			local rock, layer = Inner.Rock(view.TownId, view.Id, Grid.Cell(view.Id, turned(view.Id, middleC), middleR))
			local id: InnerConfig.RockId = if rock == nil then "Greystone" else rock
			local glow = InnerConfig.Rocks[id].Glow
			local shines = glow ~= nil and part == 1 and shining > 0
			if shines then
				shining -= 1
			end
			if
				Land.Again(
					b,
					cave.Memo,
					`b{index}.{part}`,
					`{box.C1}.{box.R1}.{wide}.{high}.{west}.{east}.{low}.{top}.{shines}`
				)
			then
				continue
			end
			local dice = index * 31 + part * 7
			local x = ((box.C1 + box.C2 + east - west) / 2 - (columns + 1) / 2) * CELL
			local y = ((box.R1 + box.R2 - 1 + top - low) / 2) * CELL
			local deep = InnerStyle.Sunk + 0.02
			local spot = at(x, y, cave.Face(y) + deep / 2 - between(dice + 3, 0, 0.014))
			local ground = rock == InnerConfig.Strata[view.Id].Ground[layer]
			local color =
				blend(id, layer, cave.Kind.Stone, if ground then InnerStyle.GroundShare else InnerStyle.SeamShare)
			b:Add(
				ROCKS[dice % #ROCKS + 1],
				Vector3.new((wide + west + east) * CELL, (high + low + top) * CELL, deep),
				-- Some stand on their heads, and all lean a little
				spot * at(0, 0, 0, 0, 0, (if hash(dice + 1) > 0.5 then 180 else 0) + between(dice + 2, -4, 4)),
				color:Lerp(if dice % 2 == 0 then WHITE else BLACK, between(dice, 0, 0.09)),
				stone
			)
			-- Moss lies on some of them, most where the rain comes through
			if level >= 3 and wide >= 3 and hash(dice + 9) < InnerStyle.Mossy[layer] then
				local long = (wide + west + east) * CELL * between(dice + 4, 0.4, 0.7)
				b:Add(
					ROCKS[(dice + 2) % #ROCKS + 1],
					Vector3.new(long, CELL * between(dice + 5, 0.5, 0.8), deep * 0.7),
					spot * at((hash(dice + 6) - 0.5) * wide * CELL * 0.3, (high + low + top) * CELL * 0.4, -deep * 0.12),
					InnerStyle.Moss:Lerp(BLACK, between(dice + 7, 0, 0.2)),
					{ Level = 1 }
				)
			end
			if shines and glow then
				b:Block(
					0.013,
					math.min(high, 3) * CELL * 0.6,
					0.02,
					spot * at((hash(dice) - 0.5) * wide * CELL * 0.5, 0, -deep * 0.42, 0, 45, between(dice, -50, 50)),
					InnerConfig.Rocks[id].Color:Lerp(InnerStyle.Shine[id] or WHITE, glow),
					{ Level = 1, Tag = "Lit" }
				)
			end
		end
	end
end

-- Broad stones behind the rooms. They are where they are, dug or not, so a room that grows only lays them bare.
local function backs(b: Kit.Sketch, cave: Cave, open: (number, number) -> boolean)
	local step = InnerStyle.WallBoulder[cave.Level]
	if step == 0 then
		return
	end
	local id = cave.View.Id
	local grid = GridConfig.Grids[id]
	local home = GridConfig.Heart
	for index, seed in seedsOf(id, step) do
		local c1, r1, c2, r2 = math.huge, math.huge, 0, 0
		local bare = false
		for _, cell in seed.Cells do
			local column, row = (cell - 1) % grid.Columns + 1, (cell - 1) // grid.Columns + 1
			bare = bare or open(column, row)
			c1, r1, c2, r2 = math.min(c1, column), math.min(r1, row), math.max(c2, column), math.max(r2, row)
		end
		if
			not bare
			-- Round the heart it stands open
			or (id == home.Grid and c2 >= home.Left - 1 and c1 <= home.Right + 1 and r2 >= home.Bottom - 1 and r1 <= home.Top + 1)
			or Land.Again(b, cave.Memo, `w{index}`, "")
		then
			continue
		end
		local dice = index * 17 + 3
		local deep = InnerStyle.WallSunk + 0.012
		b:Add(
			ROCKS[dice % #ROCKS + 1],
			Vector3.new((c2 - c1 + 1.4) * CELL, (r2 - r1 + 1.4) * CELL, deep),
			at(
				((c1 + c2) / 2 - (grid.Columns + 1) / 2) * CELL,
				(r1 + r2 - 1) / 2 * CELL,
				cave.Wall - 0.003 + deep / 2,
				0,
				0,
				(if hash(dice) > 0.5 then 180 else 0) + between(dice + 2, -5, 5)
			),
			cave.WallColor:Lerp(if dice % 2 == 0 then WHITE else BLACK, between(dice, 0, 0.14)),
			{ Level = 1, Material = cave.Kind.Material }
		)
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
	local function isOpen(cell: number): boolean
		local column, row = Grid.At(view.Id, cell)
		return open(turned(view.Id, column), row)
	end
	for number, spot in Inner.Spots(view.TownId, view.Id) do
		if not isFound(spot) or not Inner.IsBare(spot, isOpen) then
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
	-- It hangs on chains in an iron ring, and splinters that have grown back float around it, more for each level
	local reach = (style.Size + size * style.Grow) / 2
	middle *= at(0, 0, -style.Behind - 0.018)
	local sides = if cave.Level >= 3 then 8 else 6
	for i = 1, sides do
		b:Block(
			reach * 2.5 * math.tan(math.pi / sides) + 0.006,
			0.022,
			0.03,
			middle * CFrame.Angles(0, 0, i / sides * math.pi * 2) * at(0, reach * 1.25, 0),
			style.Iron,
			{ Level = 1 }
		)
	end
	local top = home.Top * CELL - middle.Y
	for side = -1, 1, 2 do
		local from = Vector3.new(side * reach * 0.6, reach * 1.1, 0)
		local to = Vector3.new(side * reach * 1.5, math.max(top, reach * 1.3) + 0.03, 0)
		local links = if cave.Level >= 3 then 4 else 1
		for i = 1, links do
			b:Block(
				0.016,
				(to - from).Magnitude / links * 1.08,
				0.01,
				middle
					* CFrame.new(from:Lerp(to, (i - 0.5) / links))
					* CFrame.Angles(0, 0, -math.atan2(to.X - from.X, to.Y - from.Y))
					* CFrame.Angles(0, if i % 2 == 0 then math.pi / 2 else 0.3, 0),
				style.Iron,
				{ Level = 1 }
			)
		end
	end
	for i = 1, size + 2 do
		local long = between(i * 7, 0.05, 0.09) * (1 + size * 0.1)
		b:Add(
			ROCKS[i % #ROCKS + 1],
			Vector3.new(long * 0.45, long, long * 0.45),
			middle
				* CFrame.Angles(0, 0, (i + between(i, -0.25, 0.25)) / (size + 2) * math.pi * 2)
				* at(0, reach * between(i + 3, 1.6, 2), -0.03, 0, i * 40, 0),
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
		boulders(b, cave, open)
		backs(b, cave, open)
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
