--!strict
-- A cavern (CAVERNS.md): a wide floor inside the golem, seen from above like a deck, with rock around it that is dug away.
--
-- The rock is not drawn cell by cell, for it is dug freely (CARVING.md). Solid rock is a few dark blocks as high as the wall,
-- with broad flat stones on top; along the soft line between rock and floor (CavernLines) stand cliffs, each with the colour
-- of the rock it lies in. They belong to places that never move, so digging changes a handful of them. The floor is one skin
-- of worn stone; roads are a deck's roads (DeckLand.Roads). The heart stone hangs over its hollow, lamps stand along the roads.
--
-- The ceiling has levels. Around every part of it that is raised runs a line as well, with crags along it from the height
-- of the level below to its own; plates of rock lie over the floor at the height of each level. All that is shown to the
-- hero on foot only (SetView): from above the walls stay low and the roof is off.
--
-- Body units around the middle of the grid, Y = 0 is the floor, as for a deck. Every shape has a key that belongs to its
-- spot (Land.Again). Levels of detail: 0 far away .. 4 everything.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Carve = require(Shared.Carve)
local CarveConfig = require(Shared.Config.CarveConfig)
local CavernStyle = require(Shared.Config.CavernStyle)
local GolemConfig = require(Shared.Config.GolemConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local Inner = require(Shared.Inner)
local InnerConfig = require(Shared.Config.InnerConfig)
local InnerStyle = require(Shared.Config.InnerStyle)
local LandStyle = require(Shared.Config.LandStyle)
local MeshConfig = require(Shared.Config.MeshConfig)
local StoreyStyle = require(Shared.Config.StoreyStyle)
local Meshes = require(Shared.Meshes)

local CavernLines = require(script.Parent.CavernLines)
local DeckLand = require(script.Parent.DeckLand)
local Kit = require(script.Parent.Parent.Town.Kit)
local Land = require(script.Parent.Land)
local LinkShapes = require(script.Parent.LinkShapes)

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
	-- One character for each nook, a square of half a cell: "0" rock, "1" to "4" open with the ceiling at that level. Without
	-- it the open cells are the open nooks, with a ceiling at level 2 (CARVING.md).
	Nooks: string?,
	Ceiling: number?, -- Land.View.Ceiling
	-- The walls, where the rules have them already (Carve.Outline): the hero feels the same line that is drawn. In columns and
	-- rows of cells, as CavernLines has them; without it they are made here.
	Walls: { CavernLines.Line }?,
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
local CRAGS: { Kit.Shape } = { "Crag1", "Crag2" }
local STONES: { Kit.Shape } = { "Boulder1", "Boulder2" }
-- The meshes carry their own shades, so they need no material
local BARE: Kit.Options = { Level = 1 }
local LAMP = "^l%d+%.1$" -- the key of the shape that carries a road lamp's light
local ROOF: Kit.Options = { Level = 1, Tag = "Roof" }
local CEILINGS = CarveConfig.Ceilings
local PLAIN = CarveConfig.Born -- the ceiling's level where nobody says anything else
local OVERHEAD = string.byte("v") -- the first letter of the keys of everything that belongs to the ceiling
local ROCK, ROAD, WATER, FREE = string.byte("0"), string.byte("r"), string.byte("w"), string.byte(".")

-- The cavern with a rim of rock around it: columns and rows of the wider field are those of the grid plus MARGIN
type Field = {
	Cavern: Cavern,
	Level: number,
	Memo: Land.Memo?,
	Wide: number,
	Long: number,
	Open: { [number]: boolean }, -- by cell of the wider field: some nook of it is open
	Nooks: { [number]: number }, -- by nook of the wider field, two for a cell each way: the ceiling's level where it is open
	Lines: { { CavernLines.Line } }, -- around what is at least at each level; the first is the floor's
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
-- The ceiling's level at a place, in columns and rows of the wider field, or nil in rock
local function levelAt(field: Field, column: number, row: number): number?
	local c, r = CavernLines.At(column), CavernLines.At(row)
	if c < 1 or c > field.Wide * 2 or r < 1 or r > field.Long * 2 then
		return nil
	end
	return field.Nooks[(r - 1) * field.Wide * 2 + c]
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
	local nooks: { [number]: number } = {}
	local function dig(column: number, row: number, ceiling: number)
		nooks[(row + MARGIN * 2 - 1) * wide * 2 + column + MARGIN * 2] = ceiling
		isOpen[((row + 1) // 2 + MARGIN - 1) * wide + (column + 1) // 2 + MARGIN] = true
	end
	local function digCell(column: number, row: number, ceiling: number)
		for r = row * 2 - 1, row * 2 do
			for c = column * 2 - 1, column * 2 do
				dig(c, r, ceiling)
			end
		end
	end
	local given = cavern.Nooks
	if given and #given == cavern.Columns * cavern.Rows * 4 then
		for index = 1, #given do
			local ceiling = string.byte(given, index) - ROCK
			if ceiling > 0 then
				dig(
					(index - 1) % (cavern.Columns * 2) + 1,
					(index - 1) // (cavern.Columns * 2) + 1,
					math.min(ceiling, #CEILINGS)
				)
			end
		end
	else
		for row = 1, cavern.Rows do
			for column = 1, cavern.Columns do
				local code = codes[(row - 1) * cavern.Columns + column]
				if code == FREE or code == ROAD or code == WATER then
					digCell(column, row, PLAIN)
				end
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
					digCell(column + OUT_X[side] * step, row + OUT_Z[side] * step, 1)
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
		Nooks = nooks,
		Lines = {},
		Codes = codes,
		Stone = { Level = 1, Material = cavern.Kind.Material },
		Dice = cavern.TownId % 977 * 0.61 + #cavern.Id * 7.3,
	}
end

-- The lines around everything whose ceiling is at `level` or higher
local function linesOf(field: Field, level: number): { CavernLines.Line }
	local known = field.Lines[level]
	if known then
		return known
	end
	local walls = field.Cavern.Walls
	if level == 1 and walls then
		local moved: { CavernLines.Line } = {}
		for _, line in walls do
			table.insert(moved, CavernLines.Divide(line, Vector2.new(MARGIN, MARGIN)))
			Land.Breathe(field.Memo, #line)
		end
		field.Lines[level] = moved
		return moved
	end
	local has: { [number]: boolean } = {}
	for nook, ceiling in field.Nooks do
		if ceiling >= level then
			has[nook] = true
		end
	end
	local lines = CavernLines.Around(field.Wide * 2, field.Long * 2, has, function(work: number)
		Land.Breathe(field.Memo, work)
	end)
	field.Lines[level] = lines
	return lines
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
				-- The dark it leads into, as high as the rock beside it, so that no gap shows from above
				local deep = CavernStyle.Mouth.Deep
				b:Block(
					if along then CELL * 1.6 else CELL * deep,
					HIGH * 0.92,
					if along then CELL * deep else CELL * 1.6,
					at(
						fx(field, column + MARGIN) + OUT_X[side] * (long + 0.1 + deep / 2) * CELL,
						HIGH * 0.46,
						fz(field, row + MARGIN) + OUT_Z[side] * (long + 0.1 + deep / 2) * CELL
					),
					CavernStyle.Mouth.Dark,
					{ Level = 1 }
				)
				-- The doors that stand in the rock outside as well
				if field.Level >= 1 then
					local far = CavernStyle.Mouth.Doors
					-- Without hinges and lanterns: a cavern has up to six of them
					LinkShapes.Doors(
						b,
						Vector3.new(
							fx(field, column + MARGIN) + OUT_X[side] * far * CELL,
							0,
							fz(field, row + MARGIN) + OUT_Z[side] * far * CELL
						),
						Vector3.new(-OUT_X[side], 0, -OUT_Z[side]),
						true
					)
				end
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

-- From far away the rock is as few blocks as cover it. Nearer they are not there: under the slabs and cliffs the floor goes
-- on, so that no corner of a cell comes to light where the rock before the camera is seen through (Inside/NearWall).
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
	for _, rect in Land.Rects(field.Wide, field.Long, solid) do
		if (rect.C2 - rect.C1 + 1) * (rect.R2 - rect.R1 + 1) <= 2 then
			continue
		end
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

-- How far every cell is from the nearest one of a set, in cells and up to `most`
local function distances(field: Field, set: { [number]: boolean }, most: number): { number }
	local wide, long = field.Wide, field.Long
	local far: { number } = table.create(wide * long, most)
	for cell in set do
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
	local far = distances(field, field.Open, broad + style.Behind + 1)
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

-- The walls ----------------------------------------------------------------------------------------------------------

-- What stands along the lines: the middle of a piece, which way it goes, half its width, and how far it reaches back
type Wall = { Middle: Vector2, Along: Vector2, Half: number, Deep: number }

-- A piece of a line that belongs to one place of a lattice. `Points` go from halfway to the piece before to halfway to the
-- one after; `Before` and `After` lie a little further on. `Name` is its own as long as that place has it.
type Run = {
	Name: string,
	Owner: number,
	Closed: boolean, -- the whole line lies in one place
	Line: CavernLines.Line,
	List: { number }, -- points of the line
	Points: { Vector2 },
	Before: Vector2,
	After: Vector2,
	Dice: number,
}

-- Cuts lines into the pieces that belong to places which never move, so that a stroke of digging changes only the few it
-- touches; every piece begins where the last one ends. A piece too short to stand alone goes with the one before.
local function runsOf(
	field: Field,
	lines: { CavernLines.Line },
	lattice: Lattice,
	prefix: string,
	least: number
): { Run }
	local runs: { Run } = {}
	local counts: { [number]: number } = {}
	local function ownerOf(place: Vector2): number
		local column = math.clamp(math.round(place.X), 1, field.Wide)
		local row = math.clamp(math.round(place.Y), 1, field.Long)
		return lattice.Owner[(row - 1) * field.Wide + column]
	end
	local function add(line: CavernLines.Line, owner: number, list: { number }, closed: boolean)
		local count = #line
		local number = (counts[owner] or 0) + 1
		counts[owner] = number
		local points: { Vector2 } = {}
		local before, after = line[(list[1] - 2) % count + 1], line[list[#list] % count + 1]
		if not closed then
			table.insert(points, (before + line[list[1]]) / 2)
		end
		for _, index in list do
			table.insert(points, line[index])
		end
		table.insert(points, if closed then points[1] else (line[list[#list]] + after) / 2)
		table.insert(runs, {
			Name = `{prefix}{owner}.{number}`,
			Owner = owner,
			Closed = closed,
			Line = line,
			List = list,
			Points = points,
			Before = line[(list[1] - 4) % count + 1],
			After = line[(list[#list] + 2) % count + 1],
			Dice = field.Dice + owner * 5.77 + number * 1.37 + lattice.Step,
		})
	end
	for _, line in lines do
		local count = #line
		local owners: { number } = {}
		for index, place in line do
			owners[index] = ownerOf(place)
		end
		-- Where a piece begins, going round
		local starts: { number } = {}
		for index = 1, count do
			if owners[index] ~= owners[(index - 2) % count + 1] then
				table.insert(starts, index)
			end
		end
		-- Those that are too short are left to the piece before
		local kept: { number } = {}
		for i, first in starts do
			local length = 0
			for step = first, first + (starts[i % #starts + 1] - first) % count - 1 do
				length += (line[step % count + 1] - line[(step - 1) % count + 1]).Magnitude
			end
			if length >= least then
				table.insert(kept, first)
			end
		end
		if #kept < 2 then
			local all: { number } = {}
			for index = 1, count do
				table.insert(all, index)
			end
			add(line, owners[1], all, true)
		else
			for i, first in kept do
				local list: { number } = {}
				for step = 0, (kept[i % #kept + 1] - first) % count - 1 do
					table.insert(list, (first + step - 1) % count + 1)
				end
				add(line, owners[first], list, false)
			end
		end
		Land.Breathe(field.Memo, count // 6)
	end
	return runs
end

-- How far a piece goes on under the next one: past a corner of rock only a little, or it would stand out over the floor
local function past(before: Vector2, corner: Vector2, after: Vector2): number
	local style = CavernStyle.Cliff
	local from, to = corner - before, after - corner
	if from.Magnitude < 0.01 or to.Magnitude < 0.01 then
		return style.Past
	end
	local turn = math.deg(math.atan2(from.X * to.Y - from.Y * to.X, from:Dot(to)))
	return if turn > 25 then style.PastCorner else style.Past
end

-- The straight pieces that follow a run, each with how far it goes on at both ends
local function straights(run: Run, off: number, each: (number, Vector2, Vector2, number, number) -> ())
	local points = run.Points
	local cuts = CavernLines.Cuts(points, off)
	local last = #cuts - 1
	for i = 1, last do
		local a, z = points[cuts[i]], points[cuts[i + 1]]
		local before = if i > 1 then points[cuts[i - 1]] elseif run.Closed then points[cuts[last]] else run.Before
		local after = if i < last then points[cuts[i + 2]] elseif run.Closed then points[cuts[2]] else run.After
		each(i, a, z, past(before, a, z), past(a, z, after))
	end
end

-- A lone piece of rock with floor all around it, small enough for one round pier: its middle, half its length and half
-- its width, and the way it is turned
local function pillar(run: Run): (Vector2?, number, number, number)
	if not run.Closed or CavernLines.Area(run.Line) <= 0 then
		return nil, 0, 0, 0
	end
	local middle = Vector2.zero
	for _, place in run.Line do
		middle += place / #run.Line
	end
	local xx, zz, xz = 0, 0, 0
	for _, place in run.Line do
		local to = place - middle
		xx += to.X * to.X
		zz += to.Y * to.Y
		xz += to.X * to.Y
	end
	local angle = math.atan2(2 * xz, xx - zz) / 2
	local long, wide = Vector2.new(math.cos(angle), math.sin(angle)), Vector2.new(-math.sin(angle), math.cos(angle))
	local halfLong, halfWide = 0, 0
	for _, place in run.Line do
		halfLong = math.max(halfLong, math.abs((place - middle):Dot(long)))
		halfWide = math.max(halfWide, math.abs((place - middle):Dot(wide)))
	end
	if halfLong > CavernStyle.Cliff.Pillar then
		return nil, 0, 0, 0
	end
	return middle, halfLong + 0.25, halfWide + 0.25, -math.deg(angle)
end

-- How far back from a straight piece it stays in what is not at `level` (1: in rock), up to `most`
local function depthBehind(field: Field, from: Vector2, to: Vector2, out: Vector2, level: number, most: number): number
	local length = (to - from).Magnitude
	local probes = math.max(2, math.ceil(length / 0.7))
	local deep = most
	for probe = 0, probes do
		local start = from:Lerp(to, 0.5 + (probe / probes - 0.5) * math.max(0, 1 - 0.5 / math.max(length, 0.5)))
		for step = 1, math.ceil(most * 4) do
			if step / 4 + 0.15 >= deep then
				break
			end
			local place = start - out * (step / 4 + 0.15)
			if (levelAt(field, place.X, place.Y) or 0) >= level then
				deep = math.max(CavernStyle.Cliff.Thin, step / 4 + 0.15)
				break
			end
		end
	end
	return deep
end

-- One cliff from `from` to `to` along the line, with the floor to its left
local function cliff(
	b: Kit.Sketch,
	field: Field,
	walls: { Wall },
	key: string,
	from: Vector2,
	to: Vector2,
	pastA: number,
	pastB: number,
	tight: boolean,
	dice: number
)
	local style = CavernStyle.Cliff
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
	local deep = depthBehind(field, from, to, out, 1, MESH.Wall.Back)
	local back = if tight then style.Tight else 0
	table.insert(walls, { Middle = middle - out * back, Along = along, Half = width / 2, Deep = deep })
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

-- The wall between rock and floor
local function cliffs(b: Kit.Sketch, field: Field)
	local style = CavernStyle.Cliff
	local level = field.Level
	local step = style.Step[level]
	local lattice = latticeOf(field, step, style.Jitter)
	local cavern = field.Cavern
	local walls: { Wall } = {}
	local feet = style.Foot[level] or 0
	local function tightAt(line: CavernLines.Line, index: number): boolean
		local place = line[index] + CavernLines.Out(line, index) * 0.45
		local under = inner(field, math.round(place.X), math.round(place.Y))
		return under == nil or field.Codes[under] ~= FREE or cavern.Taken[under] ~= nil
	end

	-- A stone on the free floor before the wall
	local function foot(run: Run)
		local dice = run.Dice + 51
		local index = run.List[math.floor(hash(dice) * #run.List) + 1]
		local far = between(dice + 1, style.FootOut[1], style.FootOut[2])
		local out = CavernLines.Out(run.Line, index)
		local here = run.Line[index] + out * far
		if
			not bare(field, math.round(here.X), math.round(here.Y))
			or not bare(field, math.round(here.X + out.X * 0.4), math.round(here.Y + out.Y * 0.4))
		then
			return
		end
		if Land.Again(b, field.Memo, "y" .. run.Name, string.format("%.2f.%.2f", here.X, here.Y)) then
			return
		end
		local size = between(dice + 2, style.FootSize[1], style.FootSize[2]) * CELL
		local kind = hash(dice + 3)
		local color = tint(cliffColor(field, here.X, here.Y), dice + 4, style.Tint)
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

	-- A pier around the sharpest corner of rock, fallen blocks in the sharpest corner of floor
	local function corners(run: Run, tight: boolean)
		local line, count, dice = run.Line, #run.Line, run.Dice
		local sharpest, inmost, most, least = 0, 0, style.Sharp, -style.Sharp
		for _, index in run.List do
			local here = line[index]
			local from, to = here - line[(index - 4) % count + 1], line[(index + 2) % count + 1] - here
			if from.Magnitude < 0.05 or to.Magnitude < 0.05 then
				continue
			end
			local turn = math.deg(math.atan2(from.X * to.Y - from.Y * to.X, from:Dot(to)))
			if turn > most then
				sharpest, most = index, turn
			elseif turn < least then
				inmost, least = index, turn
			end
		end
		for turn = 1, 2 do
			local index = if turn == 1 then sharpest else inmost
			if index == 0 or hash(dice + 40 + turn) > style.Corners[level] or (turn == 2 and tight) then
				continue
			end
			local here, out = line[index], CavernLines.Out(line, index)
			local shape = if turn == 1 then MESH.Nose else MESH.Nook
			local size = if turn == 1
				then between(dice + 41, style.Nose[1], style.Nose[2])
				else between(dice + 42, style.Nook[1], style.Nook[2])
			local place = here
				- out * (if turn == 1 then size * shape.Wide / 2 - (if tight then 0.1 else 0.35) else 0.3)
			-- Not on a wall so thin that it would come out on the other side
			local clear = true
			if turn == 1 then
				local reach = size * shape.Wide / 2 - 0.3
				for way = 0, 330, 30 do
					local side = Vector2.new(math.cos(math.rad(way)), math.sin(math.rad(way)))
					local edge = place + side * reach
					clear = clear and (side:Dot(out) > 0.4 or levelAt(field, edge.X, edge.Y) == nil)
				end
			end
			if not clear then
				continue
			end
			local key = (if turn == 1 then "n" else "h") .. run.Name
			local sign = string.format("%.2f.%.2f.%.2f.%.2f", place.X, place.Y, out.X, out.Y)
			if Land.Again(b, field.Memo, key, sign) then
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

	for _, run in runsOf(field, linesOf(field, 1), lattice, "b", style.Least) do
		local dice = run.Dice
		local middle, long, wide, yaw = pillar(run)
		if middle then
			table.insert(walls, {
				Middle = middle - Vector2.new(0, wide),
				Along = Vector2.new(1, 0),
				Half = long,
				Deep = wide * 2,
			})
			local sign = string.format("p%.2f.%.2f.%.2f.%.2f.%.0f", middle.X, middle.Y, long, wide, yaw)
			if Land.Again(b, field.Memo, run.Name, sign) then
				continue
			end
			b:Add(
				"Nose",
				Vector3.new(long * 2, MESH.Nose.High + MESH.Nose.Low, wide * 2) * CELL,
				at(
					fx(field, middle.X),
					(MESH.Nose.High - MESH.Nose.Low) / 2 * CELL,
					fz(field, middle.Y),
					0,
					yaw + (if hash(dice) > 0.5 then 180 else 0),
					0
				),
				tint(cliffColor(field, middle.X, middle.Y), dice + 1, style.Tint),
				BARE
			)
			continue
		end
		local tight = false
		for _, index in run.List do
			tight = tight or tightAt(run.Line, index)
		end
		straights(run, style.Bend, function(i: number, from: Vector2, to: Vector2, pastA: number, pastB: number)
			cliff(b, field, walls, `{run.Name}.{i}`, from, to, pastA, pastB, tight, dice + i * 3.1)
		end)
		if (style.Corners[level] or 0) > 0 then
			corners(run, tight)
		end
		if not tight and hash(dice + 50) < feet then
			foot(run)
		end
		Land.Breathe(field.Memo, 4)
	end
	-- Where the pieces pass a cell of rock by, at a corner or a lone tooth, a pier fills it: no wall has a hole.
	local function fill(column: number, row: number, key: string, broad: number, dice: number)
		local here = Vector2.new(column, row)
		for _, wall in walls do
			local to = here - wall.Middle
			local deep = to.Y * wall.Along.X - to.X * wall.Along.Y
			if math.abs(to:Dot(wall.Along)) <= wall.Half and deep >= -style.Bend and deep <= wall.Deep then
				return
			end
		end
		if Land.Again(b, field.Memo, key, "") then
			return
		end
		local high = (MESH.Nose.High + MESH.Nose.Low) * between(dice, 0.84, 0.96)
		b:Add(
			"Nose",
			Vector3.new(broad, high, broad) * CELL,
			at(fx(field, column), (high / 2 - MESH.Nose.Low) * CELL, fz(field, row), 0, between(dice + 1, 0, 360), 0),
			tint(cliffColor(field, column, row), dice + 2, style.Tint),
			BARE
		)
	end
	for row = 1, field.Long do
		for column = 1, field.Wide do
			local cell = (row - 1) * field.Wide + column
			local dice = field.Dice + cell * 1.71
			if open(field, column, row) then
				continue
			end
			for side = 1, 4 do
				if open(field, column + OUT_X[side], row + OUT_Z[side]) then
					fill(column, row, `x{cell}`, style.Tooth, dice)
					Land.Breathe(field.Memo, 1)
					break
				end
			end
		end
	end
end

local function heartGlow(kind: GolemConfig.Kind): Color3
	return kind.Glow:Lerp(CavernStyle.Heart.Warm, CavernStyle.Heart.WarmShare)
end

-- The ceiling, for the hero on foot --------------------------------------------------------------------------------------

local function roofColor(field: Field, column: number, row: number): Color3
	return cliffColor(field, column, row):Lerp(CavernStyle.Roof.Warm, CavernStyle.Roof.WarmShare)
end

-- From the height of one level to that of the next: rock that goes on over the cliffs, or steps up where the roof does. It
-- comes forward the higher it gets, so that the roof lies on it like a vault.
local function crags(b: Kit.Sketch, field: Field, level: number)
	local style = CavernStyle.Crag
	local lines = linesOf(field, level)
	if #lines == 0 then
		return
	end
	local shape = MESH.Crag
	local step = style.Step[field.Level]
	local low = (CEILINGS[level - 1] - style.Under) * CELL
	local high = (CEILINGS[level] + style.Over) * CELL - low
	for _, run in runsOf(field, lines, latticeOf(field, step, CavernStyle.Cliff.Jitter), `v{level}c`, style.Least) do
		local dice = run.Dice + level * 19.3
		local middle, long, wide, yaw = pillar(run)
		if middle then
			-- Rock that hangs from the roof, or a pillar that goes up to it: broad above, narrow below
			local grown = 1 + style.Capital * (level - 1)
			local sign = string.format("p%.2f.%.2f.%.2f.%.2f.%.0f", middle.X, middle.Y, long, wide, yaw)
			if Land.Again(b, field.Memo, run.Name, sign) then
				continue
			end
			b:Add(
				"Nose",
				Vector3.new((long * 2 + 0.5) * grown * CELL, high, (wide * 2 + 0.5) * grown * CELL),
				at(fx(field, middle.X), low + high / 2, fz(field, middle.Y), 0, yaw, 180),
				tint(roofColor(field, middle.X, middle.Y), dice, style.Tint),
				ROOF
			)
			continue
		end
		straights(run, style.Bend, function(i: number, from: Vector2, to: Vector2, pastA: number, pastB: number)
			local along = to - from
			local length = math.max(along.Magnitude, 0.05)
			along = if along.Magnitude < 0.05 then Vector2.new(1, 0) else along.Unit
			local out = Vector2.new(along.Y, -along.X)
			local width = math.max(style.Narrow, length + pastA + pastB + style.Past)
			local centre = (from + to) / 2 + along * (pastB - pastA) / 2
			local deep = depthBehind(field, from, to, out, level, shape.Back)
			-- Behind it is broader than in front. Where that would come out beside it, at a corner of the wall, an upturned
			-- cliff stands instead.
			local reach = width / 2 * shape.Fan
			local fans = deep >= shape.Back
			for probe = 1, 4 do
				for side = -1, 1, 2 do
					local place = centre + along * side * reach - out * shape.Back * probe / 4
					fans = fans and (levelAt(field, place.X, place.Y) or 0) < level
				end
			end
			local sign = string.format(
				"%.2f.%.2f.%.2f.%.2f.%.2f.%.1f.%s",
				centre.X,
				centre.Y,
				along.X,
				along.Y,
				width,
				deep,
				tostring(fans)
			)
			if Land.Again(b, field.Memo, `{run.Name}.{i}`, sign) then
				return
			end
			local turn = dice + i * 3.1
			local front = if fans then shape.Front else MESH.Wall.Front
			local back = if fans then deep else math.min(deep, MESH.Wall.Back)
			local place = centre - out * (back - front) / 2
			local position = Vector3.new(fx(field, place.X), low + high / 2, fz(field, place.Y))
			b:Add(
				if fans
					then CRAGS[math.floor(hash(turn + 2) * #CRAGS) + 1]
					else CLIFFS[math.floor(hash(turn + 2) * #CLIFFS) + 1],
				Vector3.new((if fans then reach * 2 else width) * CELL, high, (back + front) * CELL),
				CFrame.lookAt(position, position + Vector3.new(out.X, 0, out.Y))
					* CFrame.Angles(0, 0, if fans then 0 else math.pi),
				tint(roofColor(field, centre.X, centre.Y), turn + 4, style.Tint),
				ROOF
			)
		end)
	end
end

local function keysOf(set: { [number]: boolean }): { number }
	local keys: { number } = {}
	for key in set do
		table.insert(keys, key)
	end
	return keys
end

-- The plates over what is at one level. They may reach into the rock and over lower parts, where nobody sees them, but not
-- under a higher part: there the crags' lower ends close the roof.
local function plates(b: Kit.Sketch, field: Field, level: number)
	local style = CavernStyle.Roof
	local wide, long = field.Wide, field.Long
	local wanted: { [number]: boolean } = {}
	local higher: { [number]: boolean } = {}
	local any, bounded = false, false
	for nook, ceiling in field.Nooks do
		local column, row = ((nook - 1) % (wide * 2)) // 2 + 1, ((nook - 1) // (wide * 2)) // 2 + 1
		if ceiling == level then
			wanted[(row - 1) * wide + column] = true
			any = true
		elseif ceiling > level then
			higher[(row - 1) * wide + column] = true
			bounded = true
		end
	end
	if not any then
		return
	end
	-- And over the tops of the walls around it
	for _, cell in keysOf(wanted) do
		for side = 1, 4 do
			local beside = cell + OUT_X[side] + OUT_Z[side] * wide
			if not field.Open[beside] then
				wanted[beside] = true
			end
		end
	end
	Land.Breathe(field.Memo, 20)
	local step = style.Step[field.Level] + style.More * (level - 1)
	local broad = step * style.Broad
	local far = if bounded then distances(field, higher, broad + 1) else table.create(wide * long, broad + 1)
	local lattice = latticeOf(field, step, 0.5)
	local covered: { [number]: boolean } = {}
	local y = CEILINGS[level]
	local function lay(key: string, cell: number, x: number, z: number, dice: number): boolean
		local half = math.min(broad, math.floor((far[cell] + style.Into) * 4 + 0.5) / 4)
		-- Its rim must not come out of the crags where the roof is higher
		local turned = between(dice + 4, 0, 360)
		if bounded and half >= style.Least then
			local cos, sin = math.cos(math.rad(turned)), math.sin(math.rad(turned))
			for row = CavernLines.At(z - half), CavernLines.At(z + half) do
				for column = CavernLines.At(x - half), CavernLines.At(x + half) do
					local dx, dz = CavernLines.Middle(column) - x, CavernLines.Middle(row) - z
					if (levelAt(field, x + dx, z + dz) or 0) > level then
						-- A plate is a rounded square
						local across, along = math.abs(dx * cos - dz * sin), math.abs(dx * sin + dz * cos)
						half = math.min(half, (across ^ 3 + along ^ 3) ^ (1 / 3) + style.Under)
					end
				end
			end
			half = math.floor(half * 4) / 4
			Land.Breathe(field.Memo, 1)
		end
		if half < style.Least then
			return false
		end
		local reach = half * style.Sure - 0.45
		for row = math.max(1, math.ceil(z - reach)), math.min(long, math.floor(z + reach)) do
			for column = math.max(1, math.ceil(x - reach)), math.min(wide, math.floor(x + reach)) do
				if (column - x) ^ 2 + (row - z) ^ 2 <= reach * reach then
					covered[(row - 1) * wide + column] = true
				end
			end
		end
		Land.Breathe(field.Memo, 3)
		if Land.Again(b, field.Memo, key, string.format("%.2f.%.2f.%.2f", x, z, half)) then
			return true
		end
		local lift = between(dice + 1, style.Lift[1], style.Lift[2])
		local high = (MESH.Roof.Low + MESH.Roof.High) * math.clamp(half / 4.5, 0.7, 1.15)
		local share = high / (MESH.Roof.Low + MESH.Roof.High)
		b:Add(
			if hash(dice + 2) > 0.5 then "Roof1" else "Roof2",
			Vector3.new(half * 2, high, half * 2) * CELL,
			at(
				fx(field, x),
				(y + lift + (MESH.Roof.High - MESH.Roof.Low) / 2 * share) * CELL,
				fz(field, z),
				between(dice + 3, -style.Lean, style.Lean),
				turned,
				between(dice + 5, -style.Lean, style.Lean)
			),
			tint(roofColor(field, x, z), dice + 6, style.Tint),
			ROOF
		)
		-- Dripstones grow where the roof is high
		local drips = style.Drips[level] or 0
		local least = half - 1.6
		if field.Level >= 2 and least > 0 and hash(dice + 7) < drips then
			for drip = 1, if field.Level >= 4 and hash(dice + 8) > 0.75 then 2 else 1 do
				local angle, off = between(dice + 9 + drip, 0, math.pi * 2), between(dice + 11 + drip, 0.2, 0.6) * least
				local px, pz = x + math.cos(angle) * off, z + math.sin(angle) * off
				if levelAt(field, px, pz) ~= level then
					continue
				end
				local size = between(dice + 13 + drip, style.Drip[1], style.Drip[2]) * (0.7 + 0.15 * level)
				local tall = size * between(dice + 15 + drip, 1.5, 2.4)
				b:Add(
					"Spire",
					Vector3.new(size, tall, size) * CELL,
					at(
						fx(field, px),
						(y + lift + 0.15 - tall / 2) * CELL,
						fz(field, pz),
						180,
						between(dice + drip, 0, 360),
						0
					),
					tint(roofColor(field, px, pz):Lerp(WHITE, 0.08), dice + drip, style.Tint),
					ROOF
				)
			end
		end
		return true
	end
	-- Every place of the lattice lays one, on that cell of its own which has most room: first those with much to cover, then
	-- the others where something is still open
	local best: { [number]: number }, where: { [number]: number } = {}, {}
	local counts: { [number]: number }, bareYet: { [number]: boolean } = {}, {}
	for cell in wanted do
		local index = lattice.Owner[cell]
		local column, row = (cell - 1) % wide + 1, (cell - 1) // wide + 1
		local off = (lattice.X[index] - column) ^ 2 + (lattice.Z[index] - row) ^ 2
		local room = math.min(far[cell], broad) - off * 0.02 + cell * 1e-7
		counts[index] = (counts[index] or 0) + 1
		if best[index] == nil or room > best[index] then
			best[index], where[index] = room, cell
		end
	end
	for turn = 1, 2 do
		for index = 1, lattice.Count do
			local cell = where[index]
			if
				cell
				and (counts[index] >= step * step * style.Much) == (turn == 1)
				and (turn == 1 or bareYet[index])
			then
				lay(
					`v{level}p{index}`,
					cell,
					(cell - 1) % wide + 1,
					(cell - 1) // wide + 1,
					field.Dice + index * 3.77 + level * 31
				)
			end
		end
		if turn == 1 then
			for cell in wanted do
				if not covered[cell] and far[cell] > style.Leave then
					bareYet[lattice.Owner[cell]] = true
				end
			end
		end
	end
	-- What is still open gets plates of its own, each from where it can be largest. Close to a higher part the crags are
	-- the roof.
	for cell = 1, wide * long do
		if not wanted[cell] or covered[cell] or far[cell] <= style.Leave then
			continue
		end
		local column, row = (cell - 1) % wide + 1, (cell - 1) // wide + 1
		local from, half = cell, 0
		for r = math.max(1, row - 3), math.min(long, row + 3) do
			for c = math.max(1, column - 3), math.min(wide, column + 3) do
				local other = (r - 1) * wide + c
				local size = math.min(broad, far[other] + style.Into)
				local off = math.sqrt((c - column) ^ 2 + (r - row) ^ 2)
				-- Further on in the order of the cells lies more that is still open
				local worth = size + (r - row) * 0.02 + (c - column) * 0.01
				if off <= size * style.Sure - 0.7 and worth > half then
					from, half = other, worth
				end
			end
		end
		lay(
			`v{level}q{cell}`,
			from,
			(from - 1) % wide + 1,
			(from - 1) // wide + 1,
			field.Dice + cell * 1.13 + level * 31
		)
	end
end

-- Behind all of it stands one dark box of rock, for the chinks where the light of the hall does not reach
local function shell(b: Kit.Sketch, field: Field)
	local high = CEILINGS[1]
	for _, level in field.Nooks do
		high = math.max(high, CEILINGS[level])
	end
	if Land.Again(b, field.Memo, "v0s", `{high}`) then
		return
	end
	local thick = 1
	local wide, long = field.Wide, field.Long
	local top = high + MESH.Roof.High + 1
	local color = rockDark(field):Lerp(CavernStyle.Roof.Warm, CavernStyle.Roof.WarmShare)
	b:Block(
		(wide + thick * 2) * CELL,
		thick * CELL,
		(long + thick * 2) * CELL,
		at(0, (top + thick / 2) * CELL, 0),
		color,
		ROOF
	)
	for side = -1, 1, 2 do
		b:Block(
			thick * CELL,
			top * CELL,
			long * CELL,
			at(side * (wide + thick) / 2 * CELL, top / 2 * CELL, 0),
			color,
			ROOF
		)
		b:Block(
			wide * CELL,
			top * CELL,
			thick * CELL,
			at(0, top / 2 * CELL, side * (long + thick) / 2 * CELL),
			color,
			ROOF
		)
	end
end

-- Under the highest parts of the roof crystals glow in clusters. Theirs is the light that shows how high it is.
local function crystals(b: Kit.Sketch, field: Field)
	local style = CavernStyle.Crystal
	local most = style.Most[field.Level] or 0
	if most == 0 then
		return
	end
	local lattice = latticeOf(field, style.Step, 0.3)
	local rooms: { [number]: number }, x: { [number]: number }, z: { [number]: number } = {}, {}, {}
	local tall: { [number]: number } = {}
	for nook, ceiling in field.Nooks do
		if ceiling >= style.From then
			local column = CavernLines.Middle((nook - 1) % (field.Wide * 2) + 1)
			local row = CavernLines.Middle((nook - 1) // (field.Wide * 2) + 1)
			local index = lattice.Owner[(math.round(row) - 1) * field.Wide + math.round(column)]
			rooms[index] = (rooms[index] or 0) + 1
			x[index], z[index] = (x[index] or 0) + column, (z[index] or 0) + row
			tall[index] = math.max(tall[index] or 0, ceiling)
		end
	end
	local places: { number } = {}
	for index, room in rooms do
		local column, row = x[index] / room, z[index] / room
		tall[index] = levelAt(field, column, row) or 0
		if room >= style.Room and tall[index] >= style.From then
			table.insert(places, index)
		end
	end
	table.sort(places, function(one: number, other: number): boolean
		return if rooms[one] == rooms[other] then one < other else rooms[one] > rooms[other]
	end)
	local color = heartGlow(field.Cavern.Kind):Lerp(style.Color, style.Share)
	for i = 1, math.min(most, #places) do
		local index = places[i]
		-- In steps of a cell, so that a stroke of digging does not move it
		local column, row = math.round(x[index] / rooms[index]), math.round(z[index] / rooms[index])
		if Land.Again(b, field.Memo, `v0l{index}`, `{column}.{row}.{tall[index]}`) then
			continue
		end
		local top = CEILINGS[tall[index]]
		local dice = field.Dice + index * 2.3
		local px, pz = fx(field, column), fz(field, row)
		-- The first shape carries the light, far enough under the roof to reach much of it
		local hang = top - style.Hang
		b:Block(
			0.001,
			(style.Hang - 0.4) * CELL,
			0.001,
			at(px, (hang + style.Hang / 2) * CELL, pz),
			CavernStyle.Heart.Iron,
			ROOF
		)
		local stone = Vector3.new(style.Size, style.Size * 2.4, style.Size) * CELL
		b:Add("Heart", stone, at(px, hang * CELL, pz, 0, between(dice, 0, 360), 4), color, { Level = 1, Tag = "Lit" })
		for piece = 1, 3 do
			local angle = piece / 3 * math.pi * 2 + dice
			b:Add(
				"Heart",
				stone * between(dice + piece, 0.4, 0.62),
				at(
					px + math.cos(angle) * style.Size * 0.55 * CELL,
					(hang + between(dice + piece + 5, 0.1, 0.7)) * CELL,
					pz + math.sin(angle) * style.Size * 0.55 * CELL,
					math.sin(angle) * 22,
					0,
					-math.cos(angle) * 22
				),
				color,
				{ Level = 1, Tag = "Lit" }
			)
		end
	end
end

local function ceiling(b: Kit.Sketch, field: Field)
	local most = field.Cavern.Ceiling
	if most then -- nobody is under it: half of all parts would lie there unseen
		for level = 2, most do
			crags(b, field, level)
		end
		return
	end
	for level = 1, #CEILINGS do
		if level > 1 then
			crags(b, field, level)
		end
		plates(b, field, level)
	end
	crystals(b, field)
	shell(b, field)
end

-- Light --------------------------------------------------------------------------------------------------------------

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
	local glow = heartGlow(cavern.Kind):Lerp(BLACK, CavernStyle.GlowDim)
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
-- What lamps ask of a floor: a storey's have it too
type Lit = {
	Cavern: { Columns: number, Rows: number, Cells: string, Taken: { [number]: string } },
	Level: number,
	Memo: Land.Memo?,
	Codes: { number },
	Dice: number,
}
local function lamps(b: Kit.Sketch, field: Lit)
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
				b:Block(
					head,
					head,
					head,
					at(x, high, z),
					style.Color:Lerp(BLACK, CavernStyle.GlowDim),
					{ Level = 1, Tag = "Lit" }
				)
				b:Block(style.Post * CELL, high, style.Post * CELL, at(x, high / 2, z), style.Wood, { Level = 1 })
				b:Block(head * 1.5, head * 0.3, head * 1.5, at(x, high + head * 0.6, z), style.Wood, { Level = 1 })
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
	Land.Breathe(memo, 60)
	if level < 1 then
		mass(b, field)
		return
	end
	cliffs(b, field)
	tops(b, field)
	slopes(b, field)
	ceiling(b, field)
	Land.Breathe(memo, 60)
	if cavern.Roads then
		cavern.Roads(b)
	end
	flags(b, field)
	heart(b, field)
	lamps(b, field :: any)
end

-- Lamps along the roads of a storey, as in a cavern
function CavernLand.Lamps(b: Kit.Sketch, view: Land.View, level: number, memo: Land.Memo?)
	local grid = GridConfig.Grids[view.Id]
	lamps(b, {
		Cavern = { Columns = grid.Columns, Rows = grid.Rows, Cells = view.Cells, Taken = view.Taken },
		Level = level,
		Memo = memo,
		Codes = { string.byte(view.Cells, 1, -1) },
		Dice = view.TownId % 977 * 0.61 + #view.Id * 11.9,
	})
end

-- Whether a grid is a cavern (GridConfig.Caverns is on)
function CavernLand.Is(id: GridId): boolean
	return (GridConfig.Grids[id].Kind :: string) == "Cavern"
end

-- The walls as the rules have them: there open ground lies to the right, and places count from the grid's corner
local function wallsOf(id: GridId, rock: string): { CavernLines.Line }
	local walls: { CavernLines.Line } = {}
	for _, line in Carve.Outline(id, rock) do
		local points: CavernLines.Line = {}
		for index = #line.Points, 1, -1 do
			table.insert(points, line.Points[index] + Vector2.new(0.5, 0.5))
		end
		table.insert(walls, points)
	end
	return walls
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
		Nooks = view.Rock,
		Ceiling = view.Ceiling,
		Rock = function(column: number, row: number): (InnerConfig.RockId?, number)
			return Inner.Rock(view.TownId, id, (row - 1) * grid.Columns + column)
		end,
		Heart = if home.Grid == id
			then { C1 = home.Left, C2 = home.Right, R1 = home.Bottom, R2 = home.Top, Level = heartLevel }
			else nil,
		Mouths = mouths,
		Walls = if view.Rock and #view.Rock == grid.Columns * grid.Rows * 4 then wallsOf(id, view.Rock) else nil,
	}
end

-- Shapes of roads that have been let into the floor
local sunk: { [Kit.Spec]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- Roads on the floor of a cavern or a storey. `most`: how deep they may reach under their top, where that is seen from below
function CavernLand.Roads(b: Kit.Sketch, view: Land.View, level: number, memo: Land.Memo?, most: number?)
	local first = #b.Specs + 1
	DeckLand.Roads(b, view, level, memo)
	-- On a deck they lie over the grass; on worn stone they would stand as high as a kerb. What was drawn before is
	-- taken over as it is, so each is let down once.
	for index = first, #b.Specs do
		local spec = b.Specs[index]
		if not sunk[spec] then
			sunk[spec] = true
			spec.At = CFrame.new(0, CavernStyle.RoadTop * CELL - LandStyle.RoadTop, 0) * spec.At
			if most then
				-- Which of its own sides is upright: drums and corners lie on theirs
				for _, way in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
					local up = spec.At:VectorToWorldSpace(way).Y
					local high = spec.Size:Dot(way)
					if math.abs(up) > 0.99 and high > most then
						spec.At *= CFrame.new(way * (high - most) / 2 * math.sign(up))
						spec.Size -= way * (high - most)
					end
				end
			end
		end
	end
end

function CavernLand.Draw(b: Kit.Sketch, view: Land.View, level: number, memo: Land.Memo?)
	local cavern = CavernLand.Of(view)
	cavern.Roads = function(sketch: Kit.Sketch)
		CavernLand.Roads(sketch, view, level, memo)
	end
	CavernLand.Sketch(b, cavern, level, memo)
end

-- The real lights of a cavern that has been drawn at `level`: by the key of the shape that carries each. `most`: of the
-- lamps', where they are not a cavern's own number.
function CavernLand.Glows(b: Kit.Sketch, view: Land.View, level: number, most: { number }?): { [string]: Glow }
	local kind = GolemConfig.Kinds[view.Golem or GolemConfig.Default] or GolemConfig.Kinds[GolemConfig.Default]
	local glows: { [string]: Glow } = {}
	local left = (most or CavernStyle.Lamp.Lights)[math.clamp(level, 1, 4)] or 0
	for _, spec in b.Specs do
		local key = spec.Key
		if key == "heart.1" then
			local light = CavernStyle.Heart.Light
			glows[key] = { Color = heartGlow(kind), Range = light.Range, Brightness = light.Brightness }
		elseif key and string.match(key, "^v0l%d+%.2$") then
			local light = CavernStyle.Crystal.Light
			glows[key] = { Color = CavernStyle.Crystal.Color, Range = light.Range, Brightness = light.Brightness }
			left -= 1 -- a light fewer along the roads: together they are never more
		end
	end
	for _, spec in b.Specs do
		local key = spec.Key
		if key and left > 0 and string.match(key, LAMP) then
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
local cut = 0 -- from above: the walls that stand between the ceilings are shown up to this level's, for a storey (Cut)
local cutFrom: Vector3? = nil -- the way to the camera, along the floor
local waits = false

-- What only the hero on foot sees goes out of the picture from above: all that hangs over the walls, and its lights
local function veil(handle: Kit.Handle)
	local shown = look == "Foot"
	for _, item in handle.Items do
		local key = item.Spec.Key or ""
		local style = if key == "heart.1"
			then CavernStyle.Heart.Light
			elseif string.match(key, LAMP) then CavernStyle.Lamp.Light
			else nil
		if style then
			local light = item.Part:FindFirstChildOfClass("PointLight")
			if light then
				light.Brightness = style.Brightness * (if shown then style.Foot else 1)
			end
		end
		if string.byte(item.Spec.Key or "") == OVERHEAD then
			local wall = if cut > 0 then string.match(item.Spec.Key :: string, "^v(%d+)c") else nil
			local up = shown or (wall ~= nil and tonumber(wall) :: number <= cut)
			if up and not shown and cutFrom and item.Spec.Shape ~= "Nose" then
				-- Only their faces are modelled: from behind they are splinters, and in the way
				up = item.Spec.At.LookVector:Dot(cutFrom :: Vector3) > StoreyStyle.Cut.Faces
			end
			item.Part.Transparency = if up then item.Spec.Transparency or 0 else 1
			local light = item.Part:FindFirstChildOfClass("PointLight")
			if light then
				light.Enabled = shown
			end
		elseif item.Part.Transparency >= 1 and (item.Spec.Transparency or 0) < 1 then
			item.Part.Transparency = item.Spec.Transparency or 0 -- was part of the roof before it was used again (Kit.Redraw)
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
		Meshes.When(MeshConfig.Shapes.Cliff1.Set, function()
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

function CavernLand.View(): Look
	return look
end

-- What of the ceiling is to be drawn now, for Land.View.Ceiling
function CavernLand.Ceiling(): number?
	return if look == "Foot" then nil else cut
end

-- While a storey is looked at from above the rock goes up to its own ceiling: `level` of CarveConfig.Ceilings. nil: the
-- cavern's floor is looked at, and the rock ends where its cliffs do. `from`: the way to the camera on the stage; what
-- turns its back to it is left out. That changes with every step the camera is turned by (StoreyStyle.Cut), not every frame.
function CavernLand.Cut(level: number?, from: Vector3?)
	local new, way = level or 0, nil :: Vector3?
	if new > 0 and from and Vector2.new(from.X, from.Z).Magnitude > 1e-3 then
		local step = 2 * math.pi / StoreyStyle.Cut.Headings
		local heading = math.round(math.atan2(from.Z, from.X) / step) * step
		way = Vector3.new(math.cos(heading), 0, math.sin(heading))
	end
	if new ~= cut or way ~= cutFrom then
		cut, cutFrom = new, way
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
	veil(handle)
end

-- Marks, digging and the levels of the ceiling ---------------------------------------------------------------------------
-- They are drawn over the land, as things of their own, from sets of nooks of the grid (without the rim that `Field` has).

-- What holds the others: nothing to see, and always the same, as Kit.Redraw wants its first shape
local function peg(b: Kit.Sketch)
	b.Key = "peg"
	b:Block(0.001, 0.001, 0.001, CFrame.identity, BLACK, { Level = 1, Transparency = 1 })
end

-- A place on the grid, in columns and rows of cells, in body units
local function spotOf(id: GridId, place: Vector2, y: number): Vector3
	local grid = GridConfig.Grids[id]
	return Vector3.new((place.X - (grid.Columns + 1) / 2) * CELL, y, (place.Y - (grid.Rows + 1) / 2) * CELL)
end

-- The ceiling's level over a place of a view, nil in rock and outside the grid
local function ceilingAt(view: Land.View, place: Vector2): number?
	local grid = GridConfig.Grids[view.Id]
	local column, row = CavernLines.At(place.X), CavernLines.At(place.Y)
	if column < 1 or column > grid.Columns * 2 or row < 1 or row > grid.Rows * 2 then
		return nil
	end
	local rock = view.Rock
	if rock and #rock == grid.Columns * grid.Rows * 4 then
		local level = string.byte(rock, (row - 1) * grid.Columns * 2 + column) - ROCK
		return if level > 0 then level else nil
	end
	local code = string.byte(view.Cells, ((row + 1) // 2 - 1) * grid.Columns + (column + 1) // 2)
	return if code == FREE or code == ROAD or code == WATER then PLAIN else nil
end

-- One stroke of chalk
local function chalk(
	b: Kit.Sketch,
	id: GridId,
	from: Vector2,
	to: Vector2,
	y: number,
	wide: number,
	color: Color3,
	dull: boolean?
)
	local a, z = spotOf(id, from, y), spotOf(id, to, y)
	if (z - a).Magnitude < 1e-5 then
		return
	end
	b:Block(
		wide * CELL,
		wide * 0.4 * CELL,
		(z - a).Magnitude + wide * 0.8 * CELL,
		CFrame.lookAt((a + z) / 2, z),
		color,
		if dull then { Level = 1 } else { Level = 1, Tag = "Lit" }
	)
end

-- A chalk line all around a set of nooks, which glows unless it is `dull`; `y` in cells. Returns how many strokes it took, no more than `most`.
local function ring(
	b: Kit.Sketch,
	id: GridId,
	key: string,
	lines: { CavernLines.Line },
	y: number,
	wide: number,
	color: Color3,
	most: number,
	dull: boolean?
): number
	-- Every place that is marked has its line: where there are too many strokes for that, all are drawn a little coarser
	local closed: { { Vector2 } } = {}
	for index, line in lines do
		local points = table.clone(line)
		table.insert(points, line[1])
		closed[index] = points
	end
	local bend = CavernStyle.Mark.Bend
	local all: { { number } } = {}
	for _ = 1, CavernStyle.Mark.Coarser do
		local count = 0
		for index, points in closed do
			all[index] = CavernLines.Cuts(points, bend)
			count += #all[index] - 1
		end
		if count <= most then
			break
		end
		bend *= 1.7
	end
	local used = 0
	for index, points in closed do
		local cuts = all[index]
		if used + #cuts - 1 > most then
			continue
		end
		b.Key = `{key}{index}`
		for i = 1, #cuts - 1 do
			chalk(b, id, points[cuts[i]], points[cuts[i + 1]], y * CELL, wide, color, dull)
			used += 1
		end
	end
	return used
end

local function around(id: GridId, set: { [number]: boolean }): { CavernLines.Line }
	local grid = GridConfig.Grids[id]
	return CavernLines.Around(grid.Columns * 2, grid.Rows * 2, set)
end

-- The nooks of whole cells
function CavernLand.Nooks(id: GridId, cells: { [number]: boolean }): { [number]: boolean }
	local columns = GridConfig.Grids[id].Columns
	local nooks: { [number]: boolean } = {}
	for cell in cells do
		local column, row = (cell - 1) % columns + 1, (cell - 1) // columns + 1
		for r = row * 2 - 1, row * 2 do
			for c = column * 2 - 1, column * 2 do
				nooks[(r - 1) * columns * 2 + c] = true
			end
		end
	end
	return nooks
end

-- What is to be done, at most `most` parts. Rock that will be dug has a chalk line around it on top of the rock, for the
-- view from above, and one along the foot of the wall with small flags, for the hero. A ceiling that will be raised has a
-- line of its own colour around it on the floor and signs in it that point up.
function CavernLand.Marks(
	b: Kit.Sketch,
	view: Land.View,
	dig: { [number]: boolean },
	raise: { [number]: boolean }?,
	most: number
)
	local id = view.Id
	local style = CavernStyle.Mark
	local used = 1
	peg(b)
	if next(dig) ~= nil then
		local lines = around(id, dig)
		used += ring(b, id, "k", lines, CavernStyle.WallHigh + style.Over, style.Wide, style.Chalk, most // 2)
		for index, line in lines do
			-- Along the open floor, a little before the rock
			b.Key = `kf{index}`
			local last: Vector2? = nil
			local gone = math.huge
			for step = 1, #line + 1 do
				local at_ = (step - 1) % #line + 1
				local out = CavernLines.Out(line, at_)
				local place = line[at_] - out * style.Before
				if ceilingAt(view, place) == nil or used + 4 > most then
					last = nil
					continue
				end
				local from = last
				if from == nil then
					last = place
				elseif (place - from).Magnitude >= 0.9 then
					chalk(b, id, from, place, style.Floor * CELL, style.Wide, style.Chalk)
					used += 1
					gone += (place - from).Magnitude
					last = place
					if gone >= style.Every then
						gone = 0
						local foot = spotOf(id, place, 0)
						local high = style.PegHigh * CELL
						local turn = CFrame.lookAt(foot, foot + Vector3.new(out.X, 0, out.Y))
						b:Block(0.1 * CELL, high, 0.1 * CELL, turn * at(0, high / 2, 0), style.Wood, { Level = 1 })
						b:Block(
							0.5 * CELL,
							0.32 * CELL,
							0.05 * CELL,
							turn * at(0.26 * CELL, high - 0.2 * CELL, 0),
							style.Chalk,
							{ Level = 1, Tag = "Lit" }
						)
						used += 2
					end
				end
			end
		end
	end
	if raise and next(raise) ~= nil then
		local lines = around(id, raise)
		used += ring(b, id, "r", lines, style.Floor, style.Wide * 1.4, style.Up, most - used)
		-- The signs: at fixed places, so that they do not wander while one paints
		local columns = GridConfig.Grids[id].Columns
		local placed = 0
		for nook in raise do
			local column, row = (nook - 1) % (columns * 2) + 1, (nook - 1) // (columns * 2) + 1
			if (column + 3) % style.SignEvery ~= 0 or (row + 3) % style.SignEvery ~= 0 or used + 3 > most then
				continue
			end
			placed += 1
			used += CavernLand.Sign(b, id, Vector2.new(CavernLines.Middle(column), CavernLines.Middle(row)), `rs{nook}`)
		end
		local first = lines[1]
		if placed == 0 and first and used + 3 <= most then
			local middle = Vector2.zero
			for _, place in first do
				middle += place / #first
			end
			CavernLand.Sign(b, id, middle, "rs")
		end
	end
end

-- An arrow that points up, on a post; it looks to the front, where the view from above starts. Returns its parts.
function CavernLand.Sign(b: Kit.Sketch, id: GridId, place: Vector2, key: string): number
	local style = CavernStyle.Mark
	b.Key = key
	local foot = CFrame.new(spotOf(id, place, 0))
	local high = style.SignHigh * CELL
	local lit: Kit.Options = { Level = 1, Tag = "Lit" }
	b:Block(0.12 * CELL, high, 0.12 * CELL, foot * at(0, high / 2, 0), style.Up, lit)
	for _, hand in { -1, 1 } do
		b:Block(
			0.62 * CELL,
			0.14 * CELL,
			0.14 * CELL,
			foot * at(hand * 0.2 * CELL, high - 0.16 * CELL, 0, 0, 0, hand * -48),
			style.Up,
			lit
		)
	end
	return 3
end

-- Where they are at work now, in `step` 0 to 3: at `place`, in columns and rows of cells. Before rock stand props and a lamp,
-- with rubble that grows. Where the ceiling is raised (`up`) stands a scaffold that reaches to it.
function CavernLand.Digging(b: Kit.Sketch, view: Land.View, place: Vector2, step: number, up: boolean?)
	local id = view.Id
	local style = CavernStyle.Mark
	local wood: Kit.Options = { Level = 1 }
	local lit: Kit.Options = { Level = 1, Tag = "Lit" }
	local post = style.Prop * CELL
	peg(b)
	b.Key = "digging"
	if up then
		local level = ceilingAt(view, place) or 1
		local foot = CFrame.new(spotOf(id, place, 0)) * CFrame.Angles(0, 0.4, 0)
		local high = (CEILINGS[level] - 1.3) * CELL
		local wide = style.Scaffold * CELL
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				b:Block(post, high, post, foot * at(x * wide / 2, high / 2, z * wide / 2), style.Wood, wood)
			end
		end
		b:Block(wide * 1.25, post * 0.6, wide * 1.25, foot * at(0, high, 0), style.Wood, wood)
		for stage = 1, math.max(1, level * 2 - 1) do
			local y = high * stage / (level * 2)
			local way = if stage % 2 == 0 then 1 else -1
			b:Block(
				wide * 1.2,
				post * 0.6,
				post * 0.5,
				foot * at(0, y, way * wide / 2, 0, 0, way * 24),
				style.Wood:Lerp(BLACK, 0.2),
				wood
			)
		end
		b:Block(post * 1.7, post * 1.7, post * 1.7, foot * at(wide * 0.62, high + post, 0), CavernStyle.Lamp.Color, lit)
		for stone = 1, 2 + step * 2 do
			local dice = place.X * 3.3 + place.Y * 7.1 + stone * 11.1
			local size = between(dice, 0.3, 0.7) * CELL
			local angle = between(dice + 1, 0, math.pi * 2)
			local far = between(dice + 2, 0.7, 1.3) * CELL
			b:Add(
				STONES[stone % #STONES + 1],
				Vector3.new(size, size * 0.7, size * 0.8),
				foot * at(math.cos(angle) * far, size * 0.15, math.sin(angle) * far, 0, between(dice + 3, 0, 360), 0),
				style.Rubble:Lerp(BLACK, between(dice + 4, 0, 0.25)),
				wood
			)
		end
		return
	end
	-- The way to the nearest floor
	local floorAt: Vector2? = nil
	for ring_ = 1, 4 do
		for way = 0, 7 do
			local angle = way * math.pi / 4
			local there = place + Vector2.new(math.cos(angle), math.sin(angle)) * ring_ * 0.4
			if ceilingAt(view, there) ~= nil then
				floorAt = floorAt or there
			end
		end
		if floorAt then
			break
		end
	end
	if floorAt == nil then
		return
	end
	-- Looks at the rock from the floor before it, clear of the foot of the wall
	local out = (floorAt - place).Unit
	local frame = CFrame.lookAt(spotOf(id, floorAt + out * 0.55, 0), spotOf(id, place, 0))
	local high = style.PropHigh * CELL
	for _, hand in { -1, 1 } do
		b:Block(
			post,
			high,
			post,
			frame * at(hand * 0.5 * CELL, high / 2, 0.12 * CELL, 8, 0, hand * 4),
			style.Wood,
			wood
		)
	end
	b:Block(1.25 * CELL, post * 1.2, post * 1.2, frame * at(0, high, 0.04 * CELL), style.Wood, wood)
	b:Block(
		post * 1.6,
		post * 1.6,
		post * 1.6,
		frame * at(0, high - post * 1.9, 0.04 * CELL),
		CavernStyle.Lamp.Color,
		lit
	)
	for stone = 1, 3 + step * 2 do
		local dice = place.X * 3.3 + place.Y * 7.1 + stone * 11.1
		local size = between(dice, 0.35, 0.8) * CELL
		b:Add(
			STONES[stone % #STONES + 1],
			Vector3.new(size, size * 0.7, size * 0.8),
			frame
				* at(
					between(dice + 1, -0.8, 0.8) * CELL,
					size * 0.15,
					between(dice + 2, -0.2, 0.5) * CELL,
					0,
					between(dice + 3, 0, 360),
					0
				),
			style.Rubble:Lerp(BLACK, between(dice + 4, 0, 0.25)),
			wood
		)
	end
end

-- The levels of the ceiling on the floor, for the view from above: a clear tint for each and a line around everything that
-- is higher. At most `most` parts.
local ceilings = false
function CavernLand.ShowCeilings(on: boolean)
	ceilings = on
end
function CavernLand.ShowsCeilings(): boolean
	return ceilings and look == "Above"
end

function CavernLand.Ceilings(b: Kit.Sketch, view: Land.View, most: number)
	local id = view.Id
	local style = CavernStyle.Tint
	local grid = GridConfig.Grids[id]
	local levels: { [number]: number } = {}
	local columns, rows = grid.Columns * 2, grid.Rows * 2
	for row = 1, rows do
		for column = 1, columns do
			local place = Vector2.new(CavernLines.Middle(column), CavernLines.Middle(row))
			levels[(row - 1) * columns + column] = ceilingAt(view, place) :: any
		end
	end
	local used = 1
	peg(b)
	-- The highest first: when there are too many the wall itself still shows the first one's line
	for level = #CEILINGS, 1, -1 do
		local has: { [number]: boolean } = {}
		for nook, now in levels do
			if now >= level then
				has[nook] = true
			end
		end
		if next(has) ~= nil then
			used += ring(
				b,
				id,
				`cl{level}.`,
				around(id, has),
				style.High + 0.02,
				style.Line,
				style.Edges[level],
				most // 2 - used,
				true
			)
		end
	end
	-- The largest first: what is left out when there are too many are slivers along the lines
	local rects = Land.Rects(columns, rows, nil, levels)
	local function sizeOf(rect: Land.Rect): number
		return (rect.C2 - rect.C1 + 1) * (rect.R2 - rect.R1 + 1) + rect.C1 * 1e-3 + rect.R1 * 1e-6
	end
	table.sort(rects, function(one: Land.Rect, other: Land.Rect): boolean
		return sizeOf(one) > sizeOf(other)
	end)
	for _, rect in rects do
		used += 1
		if used > most then
			return
		end
		b.Key = `ct{rect.C1}.{rect.R1}`
		local low = Vector2.new(CavernLines.Middle(rect.C1), CavernLines.Middle(rect.R1))
		local high = Vector2.new(CavernLines.Middle(rect.C2), CavernLines.Middle(rect.R2))
		b:Block(
			(high.X - low.X + 0.5) * CELL,
			0.02 * CELL,
			(high.Y - low.Y + 0.5) * CELL,
			CFrame.new(spotOf(id, (low + high) / 2, style.High * CELL)),
			style.Colors[rect.Kind],
			{ Level = 1, Transparency = style.Clear }
		)
	end
end

return table.freeze(CavernLand)
