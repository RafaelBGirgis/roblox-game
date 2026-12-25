--!strict
-- A cavern (CAVERNS.md): a wide floor inside the golem, seen from above like a deck, with rock around it that is dug away.
--
-- The rock is not drawn cell by cell. Solid rock is a few dark blocks as high as the wall, with broad flat stones on top;
-- along the border between rock and floor stand boulders, each with the colour of the rock it lies in. They belong to
-- places that never move, so digging changes a handful of them. The floor is one skin of worn stone; roads are a deck's
-- roads (DeckLand.Roads). The heart stone hangs over its hollow, lamps stand along the roads.
--
-- Body units around the middle of the grid, Y = 0 is the floor, as for a deck. Every shape has a key that belongs to its
-- spot (Land.Again). Levels of detail: 0 far away .. 4 everything.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CavernStyle = require(Shared.Config.CavernStyle)
local GolemConfig = require(Shared.Config.GolemConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local Inner = require(Shared.Inner)
local InnerConfig = require(Shared.Config.InnerConfig)
local InnerStyle = require(Shared.Config.InnerStyle)
local LandStyle = require(Shared.Config.LandStyle)
local MeshConfig = require(Shared.Config.MeshConfig)
local Meshes = require(Shared.Meshes)

local DeckLand = require(script.Parent.DeckLand)
local Kit = require(script.Parent.Parent.Town.Kit)
local Land = require(script.Parent.Land)

type GridId = GridConfig.GridId

-- Everything the look of a cavern depends on. `Draw` reads it from a view; a picture may make one up.
export type Cavern = {
	Id: string,
	Columns: number,
	Rows: number,
	Cells: string, -- "0" rock, "." floor, "r" road, "w" pool, "x" none
	TownId: number,
	Kind: GolemConfig.Kind,
	Taken: { [number]: string }, -- cell → kind of the building on it
	Rock: (column: number, row: number) -> (InnerConfig.RockId?, number), -- the rock of a cell and its layer
	Heart: { C1: number, R1: number, C2: number, R2: number, Level: number }?, -- the heart's hollow, if it is here
	Mouths: { number }, -- cells on the edge where a way leads out
	Roads: ((b: Kit.Sketch) -> ())?, -- draws the roads
}
-- A real light the renderer should hang on a part: the part's key
export type Glow = { Color: Color3, Range: number, Brightness: number }

local CavernLand = {}

local at, hash, between = Kit.At, Kit.Hash, Land.Between
local CELL = GridConfig.Cell
local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)
local MARGIN = CavernStyle.Margin
local HIGH = CavernStyle.WallHigh * CELL
local MESH = CavernStyle.Mesh
local CLIFFS: { Kit.Shape } = { "Cliff1", "Cliff2", "Cliff3" }
local STONES: { Kit.Shape } = { "Boulder1", "Boulder2" }
-- The meshes carry their own shades, so they need no material
local BARE: Kit.Options = { Level = 1 }
local ROOF: Kit.Options = { Level = 1, Tag = "Roof" }
local ROCK, ROAD, WATER, FREE = string.byte("0"), string.byte("r"), string.byte("w"), string.byte(".")

-- The cavern with a rim of rock around it: columns and rows of the wider field are those of the grid plus MARGIN
type Field = {
	Cavern: Cavern,
	Level: number,
	Memo: Land.Memo?,
	Wide: number,
	Long: number,
	Open: { [number]: boolean }, -- by cell of the wider field
	Codes: { number },
	Stone: Kit.Options,
	Dice: number,
}

local function fx(field: Field, column: number): number
	return (column - MARGIN - (field.Cavern.Columns + 1) / 2) * CELL
end
local function fz(field: Field, row: number): number
	return (row - MARGIN - (field.Cavern.Rows + 1) / 2) * CELL
end
-- The cell of the grid under a cell of the wider field, or nil
local function inner(field: Field, column: number, row: number): number?
	local c, r = column - MARGIN, row - MARGIN
	local cavern = field.Cavern
	if c < 1 or c > cavern.Columns or r < 1 or r > cavern.Rows then
		return nil
	end
	return (r - 1) * cavern.Columns + c
end
local function open(field: Field, column: number, row: number): boolean
	return column >= 1
		and column <= field.Wide
		and row >= 1
		and row <= field.Long
		and field.Open[(row - 1) * field.Wide + column] == true
end
-- Free floor with nothing on it
local function bare(field: Field, column: number, row: number): boolean
	local cell = inner(field, column, row)
	return cell ~= nil and field.Codes[cell] == FREE and field.Cavern.Taken[cell] == nil
end

local function rockColor(field: Field, column: number, row: number, share: number): Color3
	local cavern = field.Cavern
	local c = math.clamp(math.round(column) - MARGIN, 1, cavern.Columns)
	local r = math.clamp(math.round(row) - MARGIN, 1, cavern.Rows)
	local rock, layer = cavern.Rock(c, r)
	local id: InnerConfig.RockId = if rock == nil then "Greystone" else rock
	local known = InnerConfig.Rocks[id]
	local shade = InnerConfig.Layers[math.clamp(layer, 1, #InnerConfig.Layers)].Shade * InnerStyle.Shade
	return cavern.Kind.Stone:Lerp(known.Color, share):Lerp(BLACK, shade)
end

-- What the rock is made of where no kind shows: the ground under everything, the bed under the tops, the roof
local function rockDark(field: Field): Color3
	return field.Cavern.Kind.Dark:Lerp(BLACK, CavernStyle.MassShade)
end

local function tint(color: Color3, dice: number, most: number): Color3
	return color:Lerp(if hash(dice + 0.37) > 0.5 then WHITE else BLACK, between(dice, 0, most))
end

-- Places that never move ---------------------------------------------------------------------------------------------

-- A lattice of places, each a little off its own; every cell of the wider field belongs to the nearest. The same for the
-- same town, size and step, whatever is dug.
type Lattice = { Step: number, Count: number, X: { number }, Z: { number }, Owner: { number } }
local lattices: { [string]: Lattice } = {}

local function latticeOf(field: Field, step: number, jitter: number): Lattice
	local key = `{field.Cavern.TownId}.{field.Wide}.{field.Long}.{step}`
	local known = lattices[key]
	if known then
		return known
	end
	local across, down = math.ceil(field.Wide / step) + 1, math.ceil(field.Long / step) + 1
	local xs: { number }, zs: { number } = {}, {}
	for j = 1, down do
		for i = 1, across do
			local dice = field.Dice + j * 91.7 + i * 13.3 + step
			xs[(j - 1) * across + i] = (i - 0.75 + (j % 2) * 0.5 + (hash(dice) - 0.5) * jitter) * step
			zs[(j - 1) * across + i] = (j - 0.5 + (hash(dice + 5) - 0.5) * jitter) * step
		end
	end
	local owner: { number } = table.create(field.Wide * field.Long, 0)
	for row = 1, field.Long do
		local j0 = math.clamp(math.floor(row / step) + 1, 1, down)
		for column = 1, field.Wide do
			local i0 = math.clamp(math.floor(column / step) + 1, 1, across)
			local best, nearest = 1, math.huge
			for j = math.max(1, j0 - 1), math.min(down, j0 + 1) do
				for i = math.max(1, i0 - 1), math.min(across, i0 + 1) do
					local index = (j - 1) * across + i
					local far = (xs[index] - column) ^ 2 + (zs[index] - row) ^ 2
					if far < nearest then
						best, nearest = index, far
					end
				end
			end
			owner[(row - 1) * field.Wide + column] = best
		end
		Land.Breathe(field.Memo, 4)
	end
	local lattice: Lattice = { Step = step, Count = across * down, X = xs, Z = zs, Owner = owner }
	lattices[key] = lattice
	return lattice
end

-- The field ----------------------------------------------------------------------------------------------------------

local OUT_X, OUT_Z = Land.OutX, Land.OutZ

local function fieldOf(cavern: Cavern, level: number, memo: Land.Memo?): Field
	local wide, long = cavern.Columns + MARGIN * 2, cavern.Rows + MARGIN * 2
	local codes = { string.byte(cavern.Cells, 1, -1) }
	local isOpen: { [number]: boolean } = {}
	for row = 1, cavern.Rows do
		for column = 1, cavern.Columns do
			local code = codes[(row - 1) * cavern.Columns + column]
			if code == FREE or code == ROAD or code == WATER then
				isOpen[(row + MARGIN - 1) * wide + column + MARGIN] = true
			end
		end
	end
	-- A way out goes on into the rock for a few cells
	for _, cell in cavern.Mouths do
		local column, row = (cell - 1) % cavern.Columns + 1, (cell - 1) // cavern.Columns + 1
		for side = 1, 4 do
			local c, r = column + OUT_X[side], row + OUT_Z[side]
			if c < 1 or c > cavern.Columns or r < 1 or r > cavern.Rows then
				for step = 1, math.min(CavernStyle.Mouth.Long, MARGIN - 1) do
					isOpen[(row + OUT_Z[side] * step + MARGIN - 1) * wide + column + OUT_X[side] * step + MARGIN] = true
				end
				break
			end
		end
	end
	return {
		Cavern = cavern,
		Level = level,
		Memo = memo,
		Wide = wide,
		Long = long,
		Open = isOpen,
		Codes = codes,
		Stone = { Level = 1, Material = cavern.Kind.Material },
		Dice = cavern.TownId % 977 * 0.61 + #cavern.Id * 7.3,
	}
end

-- Floor --------------------------------------------------------------------------------------------------------------

local function floorColor(cavern: Cavern): Color3
	return CavernStyle.Floor.Warm:Lerp(cavern.Kind.Stone, CavernStyle.Floor.StoneShare)
end

local function floor(b: Kit.Sketch, field: Field)
	local cavern, style = field.Cavern, CavernStyle.Floor
	local color = floorColor(cavern)
	local thick = style.Thick * CELL
	-- The root: the ground under everything. It never changes.
	local below = CavernStyle.MassBelow * CELL
	if not Land.Again(b, field.Memo, "ground", "") then
		b:Block(field.Wide * CELL, below, field.Long * CELL, at(0, -thick - below / 2, 0), rockDark(field), field.Stone)
	end
	local function dry(column: number, row: number): boolean
		return field.Codes[(row - 1) * cavern.Columns + column] ~= WATER
	end
	local wet = string.gsub(cavern.Cells, "[^w]", ".")
	if not Land.Phase(b, field.Memo, "floor", wet) then
		local edge = style.Edge
		for _, rect in Land.Rects(cavern.Columns, cavern.Rows, dry) do
			Land.Again(b, field.Memo, `f{rect.C1}.{rect.R1}`, "")
			-- Under the boulders at the grid's edge it goes on a little
			local c1 = rect.C1 - (if rect.C1 == 1 then edge else 0)
			local c2 = rect.C2 + (if rect.C2 == cavern.Columns then edge else 0)
			local r1 = rect.R1 - (if rect.R1 == 1 then edge else 0)
			local r2 = rect.R2 + (if rect.R2 == cavern.Rows then edge else 0)
			b:Block(
				(c2 - c1 + 1) * CELL,
				thick,
				(r2 - r1 + 1) * CELL,
				at(
					((c1 + c2) / 2 - (cavern.Columns + 1) / 2) * CELL,
					-thick / 2,
					((r1 + r2) / 2 - (cavern.Rows + 1) / 2) * CELL
				),
				color,
				field.Stone
			)
		end
		-- Pools: water a little under the floor
		local function pool(column: number, row: number): boolean
			return field.Codes[(row - 1) * cavern.Columns + column] == WATER
		end
		for _, rect in Land.Rects(cavern.Columns, cavern.Rows, pool) do
			Land.Again(b, field.Memo, `w{rect.C1}.{rect.R1}`, "")
			b:Block(
				(rect.C2 - rect.C1 + 1) * CELL,
				thick,
				(rect.R2 - rect.R1 + 1) * CELL,
				at(
					((rect.C1 + rect.C2) / 2 - (cavern.Columns + 1) / 2) * CELL,
					-thick / 2 - CavernStyle.Pool.Deep * CELL,
					((rect.R1 + rect.R2) / 2 - (cavern.Rows + 1) / 2) * CELL
				),
				CavernStyle.Pool.Water,
				{ Level = 1, Tag = "Water" }
			)
		end
		-- Wet stones along their banks, so that a pool has no corners
		if field.Level >= 3 then
			for row = 1, cavern.Rows do
				for column = 1, cavern.Columns do
					if not pool(column, row) then
						continue
					end
					for side = 1, 4 do
						local c, r = column + OUT_X[side], row + OUT_Z[side]
						local cell = (row - 1) * cavern.Columns + column
						local dice = field.Dice + cell * 2.9 + side * 17.1
						if
							c < 1
							or c > cavern.Columns
							or r < 1
							or r > cavern.Rows
							or pool(c, r)
							or field.Codes[(r - 1) * cavern.Columns + c] == ROAD
							or hash(dice) > CavernStyle.Pool.Stones
						then
							continue
						end
						Land.Again(b, field.Memo, `s{cell}.{side}`, "")
						local size = between(dice + 1, CavernStyle.Pool.Stone[1], CavernStyle.Pool.Stone[2]) * CELL
						b:Add(
							STONES[(cell + side) % #STONES + 1],
							Vector3.new(size, size * 0.45, size * between(dice + 2, 0.6, 0.9)),
							at(
								(
									column
									+ OUT_X[side] * 0.42
									+ between(dice + 3, -0.3, 0.3) * OUT_Z[side]
									- (cavern.Columns + 1) / 2
								) * CELL,
								-size * 0.04,
								(
									row
									+ OUT_Z[side] * 0.42
									+ between(dice + 4, -0.3, 0.3) * OUT_X[side]
									- (cavern.Rows + 1) / 2
								) * CELL,
								0,
								between(dice + 5, 0, 360),
								0
							),
							tint(CavernStyle.Pool.Bank, dice + 6, 0.12),
							BARE
						)
					end
				end
			end
		end
	end
	Land.Phase(b, field.Memo, "", "")
	-- The ways out
	for _, cell in cavern.Mouths do
		local column, row = (cell - 1) % cavern.Columns + 1, (cell - 1) // cavern.Columns + 1
		for side = 1, 4 do
			local c, r = column + OUT_X[side], row + OUT_Z[side]
			if c < 1 or c > cavern.Columns or r < 1 or r > cavern.Rows then
				if Land.Again(b, field.Memo, `mouth{cell}`, "") then
					break
				end
				local long = math.min(CavernStyle.Mouth.Long, MARGIN - 1)
				local x = fx(field, column + MARGIN) + OUT_X[side] * (long + 1) / 2 * CELL
				local z = fz(field, row + MARGIN) + OUT_Z[side] * (long + 1) / 2 * CELL
				local along = side % 2 == 1
				b:Block(
					if along then CELL else long * CELL,
					thick,
					if along then long * CELL else CELL,
					at(x, -thick / 2 - 0.0004, z),
					color:Lerp(BLACK, 0.25),
					field.Stone
				)
				-- The dark it leads into
				b:Block(
					if along then CELL * 1.1 else CELL * 0.4,
					HIGH * 0.6,
					if along then CELL * 0.4 else CELL * 1.1,
					at(
						fx(field, column + MARGIN) + OUT_X[side] * (long + 0.3) * CELL,
						HIGH * 0.3,
						fz(field, row + MARGIN) + OUT_Z[side] * (long + 0.3) * CELL
					),
					CavernStyle.Mouth.Dark,
					{ Level = 1 }
				)
				break
			end
		end
	end
end

-- Worn flags on the floor, so that it is no sheet
local function flags(b: Kit.Sketch, field: Field)
	local style = CavernStyle.Floor
	local step = style.FlagStep[field.Level] or 0
	if step == 0 then
		return
	end
	local color = floorColor(field.Cavern)
	local lattice = latticeOf(field, step, 0.8)
	for index = 1, lattice.Count do
		local dice = field.Dice + index * 3.17
		if hash(dice) > style.FlagShare then
			continue
		end
		local column, row = math.round(lattice.X[index]), math.round(lattice.Z[index])
		local size = between(dice + 1, style.FlagSize[1], style.FlagSize[2])
		local reach = math.ceil(size / 2 - 0.5)
		local free = true
		for r = row - reach, row + reach do
			for c = column - reach, column + reach do
				free = free and bare(field, c, r)
			end
		end
		if not free or Land.Again(b, field.Memo, `g{index}`, "") then
			continue
		end
		-- A slab of the rock's top, sunk in until little more than its back shows
		local high = style.FlagHigh * between(dice + 2, 0.7, 1.4)
		local shown = 0.42
		b:Add(
			if index % 2 == 0 then "Top1" else "Top2",
			Vector3.new(size, high / shown, size * between(dice + 3, 0.7, 1)) * CELL,
			at(fx(field, column), (high - high / shown / 2) * CELL, fz(field, row), 0, between(dice + 4, 0, 360), 0),
			tint(color, dice + 5, style.FlagTint):Lerp(WHITE, style.FlagLight),
			BARE
		)
	end
end

-- Rock ---------------------------------------------------------------------------------------------------------------

-- How dark the rock is at a place, for the outer rim of what is drawn goes over into the dark: 0 inside, 1 at the edge
local function outside(field: Field, column: number, row: number): number
	local far = math.min(column - 0.5, field.Wide + 0.5 - column, row - 0.5, field.Long + 0.5 - row)
	return 1 - math.clamp(far / CavernStyle.Top.Fade, 0, 1)
end

local function topColor(field: Field, column: number, row: number): Color3
	local style = CavernStyle.Top
	return rockColor(field, column, row, style.RockShare)
		:Lerp(rockDark(field), style.Dark)
		:Lerp(BLACK, outside(field, column, row) * style.FadeDark)
end

local function cliffColor(field: Field, column: number, row: number): Color3
	local style = CavernStyle.Cliff
	return rockColor(field, column, row, style.RockShare):Lerp(BLACK, outside(field, column, row) * style.FadeDark)
end

-- As the tops look on average, so that a seam between them does not show
local function bedColor(field: Field): Color3
	local plain = field.Cavern.Kind.Stone:Lerp(BLACK, InnerStyle.Shade * InnerConfig.Layers[2].Shade)
	return plain:Lerp(rockDark(field), CavernStyle.Top.Dark):Lerp(BLACK, 1 - CavernStyle.Top.Shade)
end

-- The solid rock under its tops: as few blocks as cover it
local function mass(b: Kit.Sketch, field: Field)
	local color = bedColor(field)
	-- Not the cells beside the floor: there the cliffs stand, and no straight edge shows
	local function solid(column: number, row: number): boolean
		if open(field, column, row) then
			return false
		end
		for dz = -1, 1 do
			for dx = -1, 1 do
				if open(field, column + dx, row + dz) then
					return false
				end
			end
		end
		return true
	end
	local below = CavernStyle.Floor.Thick * CELL
	local high = HIGH - CavernStyle.Top.Bed * CELL
	-- And a low dark bed under all of it, right up to the floor, so that a chink between two cliffs shows rock
	if field.Level >= 3 then
		local bed = CavernStyle.Bed * CELL
		-- Not at an outer corner: the cliffs round it off, and the bed's own would stick out from under them
		local function rock(column: number, row: number): boolean
			local beside = open(field, column - 1, row) or open(field, column + 1, row)
			local before = open(field, column, row - 1) or open(field, column, row + 1)
			return not (open(field, column, row) or (beside and before))
		end
		for _, rect in Land.Rects(field.Wide, field.Long, rock) do
			if Land.Again(b, field.Memo, `u{rect.C1}.{rect.R1}`, `{rect.C2}.{rect.R2}`) then
				continue
			end
			b:Block(
				(rect.C2 - rect.C1 + 1) * CELL,
				bed * 2,
				(rect.R2 - rect.R1 + 1) * CELL,
				at((fx(field, rect.C1) + fx(field, rect.C2)) / 2, 0, (fz(field, rect.R1) + fz(field, rect.R2)) / 2),
				color,
				BARE
			)
		end
	end
	for _, rect in Land.Rects(field.Wide, field.Long, solid) do
		if Land.Again(b, field.Memo, `m{rect.C1}.{rect.R1}`, `{rect.C2}.{rect.R2}`) then
			continue
		end
		b:Block(
			(rect.C2 - rect.C1 + 1) * CELL,
			high + below,
			(rect.R2 - rect.R1 + 1) * CELL,
			at(
				(fx(field, rect.C1) + fx(field, rect.C2)) / 2,
				(high - below) / 2,
				(fz(field, rect.R1) + fz(field, rect.R2)) / 2
			),
			color,
			field.Stone
		)
	end
end

-- How far every cell of rock is from the nearest floor, in cells and up to `most`
local function depths(field: Field, most: number): { number }
	local wide, long = field.Wide, field.Long
	local far: { number } = table.create(wide * long, most)
	for cell in field.Open do
		far[cell] = 0
	end
	local slant = math.sqrt(2)
	local function near(cell: number, column: number, row: number, c: number, r: number, step: number)
		if column + c >= 1 and column + c <= wide and row + r >= 1 and row + r <= long then
			far[cell] = math.min(far[cell], far[cell + r * wide + c] + step)
		end
	end
	for way = 1, 2 do
		local by = if way == 1 then -1 else 1
		for i = 1, long do
			local row = if way == 1 then i else long + 1 - i
			for j = 1, wide do
				local column = if way == 1 then j else wide + 1 - j
				local cell = (row - 1) * wide + column
				near(cell, column, row, by, 0, 1)
				near(cell, column, row, 0, by, 1)
				near(cell, column, row, by, by, slant)
				near(cell, column, row, -by, by, slant)
			end
			Land.Breathe(field.Memo, 2)
		end
	end
	return far
end

-- The top of the rock: broad slabs of worn bedrock that lie over each other's rims, all in nearly one colour. Every place
-- of a lattice lays one where it has most room, as large as fits behind the cliffs.
local function tops(b: Kit.Sketch, field: Field)
	local style = CavernStyle.Top
	local step = style.Step[field.Level] or 0
	if step == 0 then
		return
	end
	local lattice = latticeOf(field, step, 0.55)
	local broad = step * style.Broad
	local far = depths(field, broad + style.Behind + 1)
	local best: { number } = table.create(lattice.Count, 0)
	local where: { number } = table.create(lattice.Count, 0)
	for cell = 1, field.Wide * field.Long do
		local index = lattice.Owner[cell]
		local column, row = (cell - 1) % field.Wide + 1, (cell - 1) // field.Wide + 1
		local off = math.max(math.abs(lattice.X[index] - column), math.abs(lattice.Z[index] - row))
		local room = far[cell] - off * 0.01
		if room > best[index] then
			best[index], where[index] = room, cell
		end
	end
	for index = 1, lattice.Count do
		local cell = where[index]
		if cell == 0 then
			continue
		end
		local half = math.min(broad, math.floor((far[cell] - style.Behind) * 4 + 0.5) / 4)
		if half < style.Least then
			continue
		end
		Land.Breathe(field.Memo, 3)
		if Land.Again(b, field.Memo, `t{index}`, `{cell}.{half}`) then
			continue
		end
		local dice = field.Dice + index * 7.31
		local column, row = (cell - 1) % field.Wide + 1, (cell - 1) // field.Wide + 1
		local high = MESH.Top.High * math.clamp(half / 4, 0.6, 1.1)
		local lift = MESH.Top.Over * high / MESH.Top.High + between(dice + 1, style.Lift[1], style.Lift[2])
		b:Add(
			if index % 2 == 0 then "Top1" else "Top2",
			Vector3.new(half * 2, high, half * 2) * CELL,
			at(
				fx(field, column),
				HIGH + (lift - high / 2) * CELL,
				fz(field, row),
				between(dice + 2, -style.Lean, style.Lean),
				between(dice + 3, 0, 360),
				between(dice + 4, -style.Lean, style.Lean)
			),
			tint(topColor(field, column, row), dice + 5, style.Tint),
			BARE
		)
	end
end

-- All around, where the drawn rock ends, it falls away into the dark
local function slopes(b: Kit.Sketch, field: Field)
	local style = CavernStyle.Slope
	local every = style.Every[field.Level] or 0
	if every == 0 or Land.Again(b, field.Memo, "slopes", "") then
		return
	end
	local color = bedColor(field)
	local wide, long = field.Wide / 2, field.Long / 2
	local function slope(x: number, z: number, across: number, yaw: number, dice: number)
		b:Add(
			"Slope",
			Vector3.new(across, MESH.Slope.High, MESH.Slope.Deep) * CELL,
			at(x * CELL, HIGH + style.Lift * CELL, z * CELL, 0, yaw, 0)
				* CFrame.new(0, -MESH.Slope.High / 2 * CELL, -(MESH.Slope.Deep / 2 - style.Under) * CELL),
			tint(color, dice, 0.05),
			BARE
		)
	end
	for side = 1, 4 do
		local along = if side % 2 == 1 then wide else long
		local count = math.max(1, math.round(along * 2 / every))
		local each = along * 2 / count
		for i = 1, count do
			local go = -along + (i - 0.5) * each
			slope(
				if side % 2 == 1 then go else OUT_X[side] * wide,
				if side % 2 == 1 then OUT_Z[side] * long else go,
				each * style.Broad,
				(1 - side) * 90,
				side * 7 + i
			)
		end
	end
	for corner = 1, 4 do
		local x, z = if corner == 1 or corner == 4 then -1 else 1, if corner <= 2 then -1 else 1
		slope(x * (wide - style.Corner), z * (long - style.Corner), style.Across, math.deg(math.atan2(-x, -z)), corner)
	end
end

-- The cliffs ---------------------------------------------------------------------------------------------------------

-- The line where rock and floor meet, as edges of cells: a cell of rock and the side (1 to 4) on which floor lies. Going
-- along it the floor is to the left. An edge is a number: the cell of the wider field times four, plus the side less one.
-- `Walls` is what stands along it already.
type Wall = { Middle: Vector2, Along: Vector2, Half: number, Deep: number }
type Line = { Field: Field, Spots: { [number]: Vector2 }, Walls: { Wall } }

local function parts(field: Field, edge: number): (number, number, number)
	local cell = edge // 4
	return (cell - 1) % field.Wide + 1, (cell - 1) // field.Wide + 1, edge % 4 + 1
end
local function edgeOf(field: Field, column: number, row: number, side: number): number
	return ((row - 1) * field.Wide + column) * 4 + (side - 1) % 4
end
-- The edge after (`by` 1) or before (-1) this one
local function beside(field: Field, edge: number, by: number): number
	local column, row, side = parts(field, edge)
	local along = (side - 1 + by) % 4 + 1
	local c, r = column + OUT_X[along], row + OUT_Z[along]
	if open(field, c, r) then
		return edgeOf(field, column, row, side + by)
	end
	local co, ro = c + OUT_X[side], r + OUT_Z[side]
	if not open(field, co, ro) then
		return edgeOf(field, co, ro, side - by)
	end
	return edgeOf(field, c, r, side)
end
-- The same line drawn softly: the middle of an edge, pulled towards those of its neighbours
local WEIGHTS = { 0.25, 0.75, 1, 0.75, 0.25 }
local function spot(line: Line, edge: number): Vector2
	local known = line.Spots[edge]
	if known then
		return known
	end
	local field = line.Field
	local first = beside(field, beside(field, edge, -1), -1)
	local x, z, total, ownX, ownZ = 0, 0, 0, 0, 0
	for i = 1, 5 do
		local column, row, side = parts(field, first)
		local px, pz = column + OUT_X[side] / 2, row + OUT_Z[side] / 2
		if i == 3 then
			ownX, ownZ = px, pz
		end
		x += px * WEIGHTS[i]
		z += pz * WEIGHTS[i]
		total += WEIGHTS[i]
		first = beside(field, first, 1)
	end
	local pull = Vector2.new(x / total - ownX, z / total - ownZ)
	local most = CavernStyle.Cliff.Soft
	if pull.Magnitude > most then
		pull = pull.Unit * most
	end
	local place = Vector2.new(ownX, ownZ) + pull
	line.Spots[edge] = place
	return place
end
-- How sharply the line turns at an edge, in degrees: more than 0 around a corner of rock, less in a corner of floor
local function bend(line: Line, edge: number): number
	local field = line.Field
	local here = spot(line, edge)
	local from = here - spot(line, beside(field, beside(field, edge, -1), -1))
	local to = spot(line, beside(field, beside(field, edge, 1), 1)) - here
	if from.Magnitude < 0.05 or to.Magnitude < 0.05 then
		return 0
	end
	return math.deg(math.atan2(from.X * to.Y - from.Y * to.X, from:Dot(to)))
end

-- One cliff from `a` to `b` along the line, with the floor to its left
local function cliff(
	b: Kit.Sketch,
	line: Line,
	key: string,
	from: Vector2,
	to: Vector2,
	pastA: number,
	pastB: number,
	tight: boolean,
	dice: number
)
	local style = CavernStyle.Cliff
	local field = line.Field
	local along = to - from
	local length = along.Magnitude
	if length < 0.05 then
		along, length = Vector2.new(1, 0), 0.05
	end
	along = along.Unit
	local out = Vector2.new(along.Y, -along.X)
	local width = math.max(style.Narrow, length + pastA + pastB)
	local middle = (from + to) / 2 + along * (pastB - pastA) / 2
	-- How much rock there is behind it; a thin wall gets a thin cliff
	local deep = MESH.Wall.Back
	local probes = math.max(2, math.ceil(length / 0.7))
	for probe = 0, probes do
		local start = from:Lerp(to, 0.5 + (probe / probes - 0.5) * math.max(0, 1 - 0.5 / length))
		for step = 1, math.ceil(MESH.Wall.Back * 4) do
			local place = start - out * (step / 4 + 0.35)
			if open(field, math.round(place.X), math.round(place.Y)) then
				deep = math.min(deep, math.max(style.Thin, step / 4 + 0.35))
				break
			end
		end
	end
	local back = if tight then style.Tight else 0
	table.insert(line.Walls, { Middle = middle - out * back, Along = along, Half = width / 2, Deep = deep })
	local sign =
		string.format("%.2f.%.2f.%.2f.%.2f.%.2f.%.1f.%.2f", middle.X, middle.Y, along.X, along.Y, width, deep, back)
	if Land.Again(b, field.Memo, key, sign) then
		return
	end
	local share = deep / MESH.Wall.Back
	local size = Vector3.new(
		width,
		(MESH.Wall.High + MESH.Wall.Low) * between(dice + 1, style.High[1], style.High[2]),
		(MESH.Wall.Back + MESH.Wall.Front) * share
	)
	-- The line lies `Front` behind the front of its box
	local inward = (MESH.Wall.Back - MESH.Wall.Front) / 2 * share + back
	local place = middle - out * inward
	local position = Vector3.new(fx(field, place.X), (size.Y / 2 - MESH.Wall.Low) * CELL, fz(field, place.Y))
	b:Add(
		CLIFFS[math.floor(hash(dice + 2) * #CLIFFS) + 1],
		size * CELL,
		CFrame.lookAt(position, position + Vector3.new(out.X, 0, out.Y))
			* at(0, 0, 0, 0, 0, between(dice + 3, -1, 1) * style.Lean),
		tint(cliffColor(field, middle.X - out.X, middle.Y - out.Y), dice + 4, style.Tint),
		BARE
	)
end

-- The wall between rock and floor. The line is cut into pieces that belong to places which never move, so a stroke of
-- digging changes only the few pieces it touches; every piece begins where the last one ends.
local function cliffs(b: Kit.Sketch, field: Field)
	local style = CavernStyle.Cliff
	local level = field.Level
	local step = style.Step[level]
	local lattice = latticeOf(field, step, style.Jitter)
	local line: Line = { Field = field, Spots = {}, Walls = {} }
	local cavern = field.Cavern
	local function owner(edge: number): number
		return lattice.Owner[edge // 4]
	end
	local function tightAt(edge: number): boolean
		local column, row, side = parts(field, edge)
		local under = inner(field, column + OUT_X[side], row + OUT_Z[side])
		return under == nil or field.Codes[under] ~= FREE or cavern.Taken[under] ~= nil
	end
	local edges: { number } = {}
	for row = 1, field.Long do
		for column = 1, field.Wide do
			if open(field, column, row) then
				continue
			end
			for side = 1, 4 do
				if open(field, column + OUT_X[side], row + OUT_Z[side]) then
					table.insert(edges, edgeOf(field, column, row, side))
				end
			end
		end
		Land.Breathe(field.Memo, 2)
	end
	local seen: { [number]: boolean } = {}
	local counts: { [number]: number } = {}
	local feet = style.Foot[level] or 0

	-- A stone on the free floor before the wall
	local function foot(key: string, run: { number }, dice: number)
		local edge = run[math.floor(hash(dice) * #run) + 1]
		local column, row, side = parts(field, edge)
		local far = between(dice + 1, style.FootOut[1], style.FootOut[2])
		local here = spot(line, edge) + Vector2.new(OUT_X[side], OUT_Z[side]) * far
		if
			not bare(field, column + OUT_X[side], row + OUT_Z[side])
			or not bare(field, math.round(here.X), math.round(here.Y))
		then
			return
		end
		if Land.Again(b, field.Memo, key, `{here.X}.{here.Y}`) then
			return
		end
		local size = between(dice + 2, style.FootSize[1], style.FootSize[2]) * CELL
		local kind = hash(dice + 3)
		local color = tint(cliffColor(field, column, row), dice + 4, style.Tint)
		local x, z, yaw = fx(field, here.X), fz(field, here.Y), between(dice + 5, 0, 360)
		if kind < style.Spires then
			b:Add(
				"Spire",
				Vector3.new(size * 1.2, size * 1.9, size * 1.2),
				at(x, size * 0.93, z, 0, yaw, 0),
				color,
				BARE
			)
		elseif kind < 0.6 then
			b:Add(
				"Rubble",
				Vector3.new(size * 1.6, size * 0.7, size * 1.6),
				at(x, size * 0.33, z, 0, yaw, 0),
				color,
				BARE
			)
		else
			b:Add("Boulder1", Vector3.new(size * 1.2, size * 0.8, size), at(x, size * 0.3, z, 4, yaw, 6), color, BARE)
		end
	end

	local function run(list: { number }, closed: boolean)
		local index = owner(list[1])
		local number = (counts[index] or 0) + 1
		counts[index] = number
		local name = `b{index}.{number}`
		local dice = field.Dice + index * 5.77 + number * 1.37 + step
		local tight, turns = false, 0
		for _, edge in list do
			tight = tight or tightAt(edge)
			local _, _, side = parts(field, edge)
			local _, _, after = parts(field, beside(field, edge, 1))
			turns += (after - side + 1) % 4 - 1
		end
		if closed and turns > 0 then
			-- Floor all around: a pillar of rock
			local x, z, half = 0, 0, 0
			for _, edge in list do
				local place = spot(line, edge)
				x += place.X / #list
				z += place.Y / #list
			end
			for _, edge in list do
				half = math.max(half, (spot(line, edge) - Vector2.new(x, z)).Magnitude)
			end
			local wide = half * 2 + 0.5
			table.insert(
				line.Walls,
				{ Middle = Vector2.new(x, z - wide / 2), Along = Vector2.new(1, 0), Half = wide / 2, Deep = wide }
			)
			if Land.Again(b, field.Memo, name, string.format("p%.2f.%.2f.%.2f", x, z, half)) then
				return
			end
			b:Add(
				"Nose",
				Vector3.new(wide, MESH.Nose.High + MESH.Nose.Low, wide) * CELL,
				at(fx(field, x), (MESH.Nose.High - MESH.Nose.Low) / 2 * CELL, fz(field, z), 0, between(dice, 0, 360), 0),
				tint(cliffColor(field, x, z), dice + 1, style.Tint),
				BARE
			)
			return
		end
		-- The points along it, from the middle between it and the piece before to the same after it
		local points: { Vector2 } = {}
		if closed then
			table.insert(points, spot(line, list[1]))
		else
			table.insert(points, (spot(line, beside(field, list[1], -1)) + spot(line, list[1])) / 2)
			table.insert(points, spot(line, list[1]))
		end
		for i = 2, #list do
			table.insert(points, spot(line, list[i]))
		end
		table.insert(
			points,
			if closed then points[1] else (spot(line, list[#list]) + spot(line, beside(field, list[#list], 1))) / 2
		)
		-- Cut where it leaves the straight way from end to end too far
		local cuts: { number } = { 1 }
		local function cut(first: number, last: number, depth: number)
			local a, z = points[first], points[last]
			local way = z - a
			local worst, at_ = style.Bend, 0
			for i = first + 1, last - 1 do
				local to = points[i] - a
				local off = if way.Magnitude < 0.3
					then to.Magnitude
					else math.abs(way.Unit.X * to.Y - way.Unit.Y * to.X)
				if off > worst then
					worst, at_ = off, i
				end
			end
			if at_ > 0 and depth < 4 then
				cut(first, at_, depth + 1)
				cut(at_, last, depth + 1)
			else
				table.insert(cuts, last)
			end
		end
		cut(1, #points, 0)
		-- Past a corner of rock a cliff goes on only a little, or it would stand out over the floor
		local function past(before: Vector2, corner: Vector2, after: Vector2): number
			local from, to = corner - before, after - corner
			if from.Magnitude < 0.01 or to.Magnitude < 0.01 then
				return style.Past
			end
			local turn = math.deg(math.atan2(from.X * to.Y - from.Y * to.X, from:Dot(to)))
			return if turn > 25 then style.PastCorner else style.Past
		end
		for i = 1, #cuts - 1 do
			local a, z = points[cuts[i]], points[cuts[i + 1]]
			local before = if i > 1
				then points[cuts[i - 1]]
				elseif closed then a
				else spot(line, beside(field, beside(field, list[1], -1), -1))
			local after = if i + 1 < #cuts
				then points[cuts[i + 2]]
				elseif closed then z
				else spot(line, beside(field, beside(field, list[#list], 1), 1))
			cliff(b, line, `{name}.{i}`, a, z, past(before, a, z), past(a, z, after), tight, dice + i * 3.1)
		end
		-- A pier around the sharpest corner of rock, fallen blocks in the sharpest corner of floor
		if (style.Corners[level] or 0) > 0 then
			local sharpest, inmost, most, least = 0, 0, style.Sharp, -style.Sharp
			for _, edge in list do
				local turn = bend(line, edge)
				if turn > most then
					sharpest, most = edge, turn
				elseif turn < least then
					inmost, least = edge, turn
				end
			end
			for turn = 1, 2 do
				local edge = if turn == 1 then sharpest else inmost
				if edge == 0 or hash(dice + 40 + turn) > style.Corners[level] or (turn == 2 and tight) then
					continue
				end
				local here = spot(line, edge)
				local way = (spot(line, beside(field, edge, 1)) - spot(line, beside(field, edge, -1)))
				local out = if way.Magnitude < 0.01 then Vector2.new(1, 0) else Vector2.new(way.Y, -way.X).Unit
				local shape = if turn == 1 then MESH.Nose else MESH.Nook
				local size = if turn == 1
					then between(dice + 41, style.Nose[1], style.Nose[2])
					else between(dice + 42, style.Nook[1], style.Nook[2])
				local place = here
					- out * (if turn == 1 then size * shape.Wide / 2 - (if tight then 0.1 else 0.35) else 0.3)
				-- Not on a wall so thin that it would come out on the other side
				local reach = size * shape.Wide / 2 - 0.3
				local clear = true
				for r = math.floor(place.Y), math.floor(place.Y) + 1 do
					for c = math.floor(place.X), math.floor(place.X) + 1 do
						clear = clear and not (open(field, c, r) and (Vector2.new(c, r) - place).Magnitude < reach)
					end
				end
				if turn == 1 and not clear then
					continue
				end
				local key = `{if turn == 1 then "n" else "h"}{index}.{number}`
				if
					Land.Again(b, field.Memo, key, string.format("%.2f.%.2f.%.2f.%.2f", place.X, place.Y, out.X, out.Y))
				then
					continue
				end
				local high = if turn == 1 then between(dice + 43, 0.86, 1.02) else size
				local position =
					Vector3.new(fx(field, place.X), (shape.High - shape.Low) / 2 * high * CELL, fz(field, place.Y))
				local spin = if turn == 1 then between(dice + 44, 0, 360) else 0
				b:Add(
					if turn == 1 then "Nose" else "Nook",
					Vector3.new(shape.Wide * size, (shape.High + shape.Low) * high, shape.Deep * size) * CELL,
					CFrame.lookAt(position, position + Vector3.new(out.X, 0, out.Y)) * at(0, 0, 0, 0, spin, 0),
					tint(cliffColor(field, here.X - out.X, here.Y - out.Y), dice + 45, style.Tint),
					BARE
				)
			end
		end
		if not tight and hash(dice + 50) < feet then
			foot(`y{index}.{number}`, list, dice + 51)
		end
	end

	for _, edge in edges do
		if seen[edge] or owner(beside(field, edge, -1)) == owner(edge) then
			continue
		end
		local list: { number } = {}
		local now, mine = edge, owner(edge)
		repeat
			seen[now] = true
			table.insert(list, now)
			now = beside(field, now, 1)
		until owner(now) ~= mine or seen[now]
		run(list, false)
		Land.Breathe(field.Memo, 4)
	end
	-- What is left goes round within one place
	for _, edge in edges do
		if seen[edge] then
			continue
		end
		local list: { number } = {}
		local now = edge
		repeat
			seen[now] = true
			table.insert(list, now)
			now = beside(field, now, 1)
		until seen[now]
		run(list, true)
	end
	-- Where the pieces pass a cell of rock by, at a corner or a lone tooth, a pier fills it: no wall has a hole
	local filled: { [number]: boolean } = {}
	for _, edge in edges do
		local cell = edge // 4
		if filled[cell] then
			continue
		end
		local column, row = parts(field, edge)
		local here = Vector2.new(column, row)
		local behind = false
		for _, wall in line.Walls do
			local to = here - wall.Middle
			local deep = to.Y * wall.Along.X - to.X * wall.Along.Y
			if math.abs(to:Dot(wall.Along)) <= wall.Half and deep >= -style.Bend and deep <= wall.Deep then
				behind = true
				break
			end
		end
		Land.Breathe(field.Memo, 1)
		if behind then
			continue
		end
		filled[cell] = true
		if Land.Again(b, field.Memo, `x{cell}`, "") then
			continue
		end
		local dice = field.Dice + cell * 1.71
		local high = (MESH.Nose.High + MESH.Nose.Low) * between(dice, 0.84, 0.96)
		b:Add(
			"Nose",
			Vector3.new(style.Tooth, high, style.Tooth) * CELL,
			at(fx(field, column), (high / 2 - MESH.Nose.Low) * CELL, fz(field, row), 0, between(dice + 1, 0, 360), 0),
			tint(cliffColor(field, column, row), dice + 2, style.Tint),
			BARE
		)
	end
end

-- The roof far above, with dripstones, for the hero on foot. It is hidden from the view from above (CavernLand.SetView);
-- the faces of the roof itself look down, so even unhidden it would let that view through.
local function vault(b: Kit.Sketch, field: Field)
	local style = CavernStyle.Vault
	if Land.Again(b, field.Memo, "vault", "") then
		return
	end
	local color = rockDark(field):Lerp(field.Cavern.Kind.Stone, style.StoneShare)
	local wide, long, high = field.Wide * style.Broad, field.Long * style.Broad, style.High
	local foot = CavernStyle.WallHigh - style.Under
	b:Add("Vault", Vector3.new(wide, high, long) * CELL, at(0, (foot + high / 2) * CELL, 0), color, ROOF)
end

-- Light --------------------------------------------------------------------------------------------------------------

local function heartGlow(kind: GolemConfig.Kind): Color3
	return kind.Glow:Lerp(CavernStyle.Heart.Warm, CavernStyle.Heart.WarmShare)
end

-- The heart stone over its hollow. Its first shape is the stone itself, which carries the light.
local function heart(b: Kit.Sketch, field: Field)
	local cavern = field.Cavern
	local home = cavern.Heart
	if home == nil or Land.Again(b, field.Memo, "heart", `{home.Level}`) then
		return
	end
	local style = CavernStyle.Heart
	local x = ((home.C1 + home.C2) / 2 - (cavern.Columns + 1) / 2) * CELL
	local z = ((home.R1 + home.R2) / 2 - (cavern.Rows + 1) / 2) * CELL
	local size = (style.Size + style.Grow * home.Level) * CELL
	local y = style.High * CELL
	local glow = heartGlow(cavern.Kind)
	-- A light in the middle of the stone: a small part of the engine's own, which is there from the start
	b:Ball(size * 0.8, at(x, y, z), glow, { Level = 1, Tag = "Lit" })
	b:Add("Heart", Vector3.new(size, size * 1.5, size) * 1.2, at(x, y, z, 0, 20, 6), glow, { Level = 1, Tag = "Lit" })
	b:Ball(size * style.Halo, at(x, y, z), glow, { Level = 1, Tag = "Lit", Transparency = style.HaloClear })
	-- The ring on the floor under it
	b:Drum(style.Ring * CELL, 0.004, at(x, 0.002, z), cavern.Kind.Stone:Lerp(BLACK, 0.45), field.Stone)
	b:Drum(style.Ring * CELL * 0.72, 0.005, at(x, 0.002, z), glow, { Level = 1, Tag = "Lit" })
	b:Drum(style.Ring * CELL * 0.6, 0.006, at(x, 0.002, z), cavern.Kind.Stone:Lerp(BLACK, 0.3), field.Stone)
	if field.Level < 2 then
		return
	end
	-- Claws of stone that bend in over it and hold it
	local top = y + size * 1.25
	local thick = style.RibThick * CELL
	local shape = MESH.Rib
	local out = style.RibOut * CELL
	local high = top * shape.High / shape.Tip
	for rib = 1, style.Ribs do
		local angle = (rib - 0.5) / style.Ribs * math.pi * 2
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local middle = Vector3.new(x, high / 2, z) + way * out * 0.52
		b:Add(
			"Rib",
			Vector3.new(shape.Wide * style.RibWide * CELL, high, out * 1.05),
			CFrame.lookAt(middle, middle + way),
			tint(cavern.Kind.Stone:Lerp(BLACK, 0.12), field.Dice + rib, 0.08),
			BARE
		)
	end
	-- The chain it hangs on
	b:Block(0.004, top - y - size * 0.5, 0.004, at(x, (top + y + size * 0.5) / 2, z), style.Iron, { Level = 1 })
	b:Block(thick * 1.3, thick * 0.6, thick * 1.3, at(x, top + thick * 0.1, z, 0, 45, 0), style.Iron, { Level = 1 })
end

-- Lamps along the roads: the first shape of each is its light
local function lamps(b: Kit.Sketch, field: Field)
	local cavern, style = field.Cavern, CavernStyle.Lamp
	local most = style.Most[field.Level] or 0
	if most == 0 then
		return
	end
	local roads = string.gsub(cavern.Cells, "[^r]", ".")
	if Land.Phase(b, field.Memo, "lamps", roads) then
		return
	end
	local placed: { number } = {}
	local columns = cavern.Columns
	local function code(column: number, row: number): number?
		if column < 1 or column > columns or row < 1 or row > cavern.Rows then
			return nil
		end
		return field.Codes[(row - 1) * columns + column]
	end
	-- The likeliest cells first, each far enough from those before it
	type Want = { Cell: number, Dice: number }
	local wanted: { Want } = {}
	for cell, value in field.Codes do
		if value == ROAD then
			table.insert(wanted, { Cell = cell, Dice = hash(field.Dice + cell * 1.93) })
		end
	end
	table.sort(wanted, function(one: Want, other: Want): boolean
		return one.Dice > other.Dice
	end)
	for _, want in wanted do
		if #placed >= most then
			break
		end
		local cell = want.Cell
		local column, row = (cell - 1) % columns + 1, (cell - 1) // columns + 1
		local near = false
		for _, other in placed do
			local c, r = (other - 1) % columns + 1, (other - 1) // columns + 1
			near = near or math.abs(c - column) + math.abs(r - row) < style.Every
		end
		if near then
			continue
		end
		-- Beside the road, on free floor
		for turn = 1, 4 do
			local side = (math.floor(want.Dice * 97) + turn) % 4 + 1
			local c, r = column + OUT_X[side], row + OUT_Z[side]
			local beside = code(c, r)
			if beside == FREE and cavern.Taken[(r - 1) * columns + c] == nil then
				table.insert(placed, cell)
				Land.Again(b, field.Memo, `l{cell}`, "")
				local x = (column + OUT_X[side] * style.Out - (columns + 1) / 2) * CELL
				local z = (row + OUT_Z[side] * style.Out - (cavern.Rows + 1) / 2) * CELL
				local high, head = style.High * CELL, style.Head * CELL
				b:Block(head, head, head, at(x, high, z), style.Color, { Level = 1, Tag = "Lit" })
				b:Block(style.Post * CELL, high, style.Post * CELL, at(x, high / 2, z), style.Wood, { Level = 1 })
				b:Block(head * 1.5, head * 0.3, head * 1.5, at(x, high + head * 0.6, z), style.Wood, { Level = 1 })
				b:Block(head * 1.3, head * 0.2, head * 1.3, at(x, high - head * 0.55, z), style.Wood, { Level = 1 })
				break
			end
		end
	end
	Land.Phase(b, field.Memo, "", "")
end

-- Public -------------------------------------------------------------------------------------------------------------

function CavernLand.Sketch(b: Kit.Sketch, cavern: Cavern, level: number, memo: Land.Memo?)
	local field = fieldOf(cavern, level, memo)
	floor(b, field)
	mass(b, field)
	Land.Breathe(memo, 60)
	if level < 1 then
		return
	end
	cliffs(b, field)
	tops(b, field)
	slopes(b, field)
	vault(b, field)
	if cavern.Roads then
		cavern.Roads(b)
	end
	flags(b, field)
	heart(b, field)
	lamps(b, field)
end

-- Whether a grid is a cavern (GridConfig.Caverns is on)
function CavernLand.Is(id: GridId): boolean
	return (GridConfig.Grids[id].Kind :: string) == "Cavern"
end

-- The cavern of a view, as the rules have it
function CavernLand.Of(view: Land.View): Cavern
	local id = view.Id
	local grid = GridConfig.Grids[id]
	local mouths: { number } = {}
	for column = 1, grid.Columns do
		for _, row in { 1, grid.Rows } do
			local cell = (row - 1) * grid.Columns + column
			if Grid.IsWay(id, cell) then
				table.insert(mouths, cell)
			end
		end
	end
	for row = 2, grid.Rows - 1 do
		for _, column in { 1, grid.Columns } do
			local cell = (row - 1) * grid.Columns + column
			if Grid.IsWay(id, cell) then
				table.insert(mouths, cell)
			end
		end
	end
	local home = GridConfig.Heart
	local heartLevel = if view.Inner then view.Inner.Heart else 1
	return {
		Id = id,
		Columns = grid.Columns,
		Rows = grid.Rows,
		Cells = view.Cells,
		TownId = view.TownId,
		Kind = GolemConfig.Kinds[view.Golem or GolemConfig.Default] or GolemConfig.Kinds[GolemConfig.Default],
		Taken = view.Taken,
		Rock = function(column: number, row: number): (InnerConfig.RockId?, number)
			return Inner.Rock(view.TownId, id, (row - 1) * grid.Columns + column)
		end,
		Heart = if home.Grid == id
			then { C1 = home.Left, C2 = home.Right, R1 = home.Bottom, R2 = home.Top, Level = heartLevel }
			else nil,
		Mouths = mouths,
	}
end

-- Shapes of roads that have been let into the floor
local sunk: { [Kit.Spec]: boolean } = setmetatable({}, { __mode = "k" }) :: any

function CavernLand.Draw(b: Kit.Sketch, view: Land.View, level: number, memo: Land.Memo?)
	local cavern = CavernLand.Of(view)
	cavern.Roads = function(sketch: Kit.Sketch)
		local first = #sketch.Specs + 1
		DeckLand.Roads(sketch, view, level, memo)
		-- On a deck they lie over the grass; on worn stone they would stand as high as a kerb. What was drawn before is
		-- taken over as it is, so each is let down once.
		for index = first, #sketch.Specs do
			local spec = sketch.Specs[index]
			if not sunk[spec] then
				sunk[spec] = true
				spec.At = CFrame.new(0, CavernStyle.RoadTop * CELL - LandStyle.RoadTop, 0) * spec.At
			end
		end
	end
	CavernLand.Sketch(b, cavern, level, memo)
end

-- The real lights of a cavern that has been drawn at `level`: by the key of the shape that carries each.
function CavernLand.Glows(b: Kit.Sketch, view: Land.View, level: number): { [string]: Glow }
	local kind = GolemConfig.Kinds[view.Golem or GolemConfig.Default] or GolemConfig.Kinds[GolemConfig.Default]
	local glows: { [string]: Glow } = {}
	local left = CavernStyle.Lamp.Lights[math.clamp(level, 1, 4)] or 0
	for _, spec in b.Specs do
		local key = spec.Key
		if key == "heart.1" then
			local light = CavernStyle.Heart.Light
			glows[key] = { Color = heartGlow(kind), Range = light.Range, Brightness = light.Brightness }
		elseif key and left > 0 and string.match(key, "^l%d+%.1$") then
			left -= 1
			local light = CavernStyle.Lamp.Light
			glows[key] = { Color = CavernStyle.Lamp.Color, Range = light.Range, Brightness = light.Brightness }
		end
	end
	return glows
end

-- What has been drawn -------------------------------------------------------------------------------------------------

export type Look = "Foot" | "Above"

local handles: { [Kit.Handle]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local look: Look = "Above"
local waits = false

-- What only the hero on foot sees goes out of the picture from above
local function veil(handle: Kit.Handle)
	for _, item in handle.Items do
		if item.Spec.Tag == "Roof" then
			item.Part.Transparency = if look == "Foot" then 0 else 1
		end
	end
end

-- The renderer hands over every cavern whose picture has been brought up to date (CavernLand.Light): the meshes take the
-- place of what stood in for them, now or when they arrive.
local function adopt(handle: Kit.Handle)
	handles[handle] = true
	Kit.Dress(handle)
	veil(handle)
	if not waits then
		waits = true
		Meshes.When(MeshConfig.Shapes.Vault.Set, function()
			for known in handles do
				Kit.Dress(known)
				veil(known)
			end
		end)
	end
end

-- How the player sees the cavern: "Foot" behind the hero, "Above" over the city. Until somebody says so it is "Above", and
-- there is no roof.
function CavernLand.SetView(view: Look)
	if view ~= look then
		look = view
		for handle in handles do
			veil(handle)
		end
	end
end

-- Hangs those lights on the parts of a cavern's land, and takes away those that are no longer wanted. `scale`: studs for
-- a body unit; a light reaches no further than it does at a cell of 6 studs.
function CavernLand.Light(handle: Kit.Handle, glows: { [string]: Glow }, scale: number)
	adopt(handle)
	local share = math.min(1, scale * CELL / 6)
	for _, item in handle.Items do
		local glow = glows[item.Spec.Key or ""]
		local light = item.Part:FindFirstChildOfClass("PointLight")
		if glow == nil then
			if light then
				light:Destroy()
			end
			continue
		end
		if light == nil then
			local fresh = Instance.new("PointLight")
			fresh.Shadows = false
			fresh.Parent = item.Part
			light = fresh
		end
		if light then
			light.Color = glow.Color
			light.Range = glow.Range * share
			light.Brightness = glow.Brightness
		end
	end
end

-- Marks and digging --------------------------------------------------------------------------------------------------

-- Chalk around the rock that is to be dug, on top of it: at most `most` parts
function CavernLand.Marks(b: Kit.Sketch, view: Land.View, marks: { [number]: boolean }, most: number)
	local grid = GridConfig.Grids[view.Id]
	local style = CavernStyle.Mark
	local function marked(column: number, row: number): boolean
		return marks[(row - 1) * grid.Columns + column] == true
	end
	local y = HIGH + style.Over * CELL
	local wide = style.Wide * CELL
	local options: Kit.Options = { Level = 1, Tag = "Lit" }
	local used = 0
	for _, rect in Land.Rects(grid.Columns, grid.Rows, marked) do
		if used + 4 > most then
			break
		end
		used += 4
		b.Key = `k{rect.C1}.{rect.R1}`
		local x = ((rect.C1 + rect.C2) / 2 - (grid.Columns + 1) / 2) * CELL
		local z = ((rect.R1 + rect.R2) / 2 - (grid.Rows + 1) / 2) * CELL
		local w, d = (rect.C2 - rect.C1 + 1) * CELL - wide, (rect.R2 - rect.R1 + 1) * CELL - wide
		for _, side in { -1, 1 } do
			b:Block(w + wide, wide * 0.4, wide, at(x, y, z + side * d / 2), style.Chalk, options)
			b:Block(wide, wide * 0.4, d - wide, at(x + side * w / 2, y, z), style.Chalk, options)
		end
	end
end

-- The cell that is being dug, in `step` 0 to 3: props and a lamp before it where the floor is, and rubble that grows
function CavernLand.Digging(b: Kit.Sketch, id: GridId, cells: string, cell: number, step: number)
	local grid = GridConfig.Grids[id]
	local columns = grid.Columns
	local column, row = (cell - 1) % columns + 1, (cell - 1) // columns + 1
	local style = CavernStyle.Mark
	b.Key = "digging"
	for side = 1, 4 do
		local c, r = column + OUT_X[side], row + OUT_Z[side]
		local code = if c >= 1
				and c <= columns
				and r >= 1
				and r <= grid.Rows
			then string.byte(cells, (r - 1) * columns + c)
			else ROCK
		if code ~= FREE and code ~= ROAD then
			continue
		end
		-- Looks at the rock from the floor before it
		local frame = CFrame.lookAt(
			Vector3.new((c - (columns + 1) / 2) * CELL, 0, (r - (grid.Rows + 1) / 2) * CELL),
			Vector3.new((column - (columns + 1) / 2) * CELL, 0, (row - (grid.Rows + 1) / 2) * CELL)
		)
		local wood: Kit.Options = { Level = 1 }
		local high, post = style.PropHigh * CELL, style.Prop * CELL
		for _, hand in { -1, 1 } do
			b:Block(
				post,
				high,
				post,
				frame * at(hand * 0.4 * CELL, high / 2, 0.12 * CELL, 8, 0, hand * 4),
				style.Wood,
				wood
			)
		end
		b:Block(CELL, post * 1.2, post * 1.2, frame * at(0, high, 0.04 * CELL), style.Wood, wood)
		b:Block(
			post * 1.6,
			post * 1.6,
			post * 1.6,
			frame * at(0, high - post * 1.9, 0.04 * CELL),
			CavernStyle.Lamp.Color,
			{
				Level = 1,
				Tag = "Lit",
			}
		)
		for stone = 1, 3 + step * 2 do
			local dice = cell * 3.3 + stone * 11.1
			local size = between(dice, 0.35, 0.8) * CELL
			b:Add(
				STONES[stone % #STONES + 1],
				Vector3.new(size, size * 0.7, size * 0.8),
				frame
					* at(
						between(dice + 1, -0.6, 0.6) * CELL,
						size * 0.15,
						between(dice + 2, 0, 0.6) * CELL,
						0,
						between(dice + 3, 0, 360),
						0
					),
				style.Rubble:Lerp(BLACK, between(dice + 4, 0, 0.25)),
				wood
			)
		end
		return
	end
end

return table.freeze(CavernLand)
