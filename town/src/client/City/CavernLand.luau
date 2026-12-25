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
local ROCKS: { Kit.Shape } = { "Rock1", "Rock2", "Rock3", "Rock4", "Rock5", "Rock6" }
local FLAT = CFrame.Angles(math.rad(90), 0, 0) -- lays a boulder on its back, its face upwards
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
	b.Key = "ground"
	local below = CavernStyle.MassBelow * CELL
	b:Block(
		field.Wide * CELL,
		below,
		field.Long * CELL,
		at(0, -thick - below / 2, 0),
		CavernStyle.Pool.Bank:Lerp(BLACK, 0.35),
		field.Stone
	)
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
							ROCKS[(cell + side) % #ROCKS + 1],
							Vector3.new(size, size * between(dice + 2, 0.6, 0.9), size * 0.4),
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
							) * FLAT,
							tint(CavernStyle.Pool.Bank, dice + 6, 0.12),
							field.Stone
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
		local high = style.FlagHigh * CELL * between(dice + 2, 0.6, 1.4)
		b:Add(
			ROCKS[index % #ROCKS + 1],
			Vector3.new(size * CELL, size * CELL * between(dice + 3, 0.7, 1), high * 2),
			at(fx(field, column), 0, fz(field, row), 0, between(dice + 4, 0, 360), 0) * FLAT,
			tint(color, dice + 5, style.FlagTint),
			field.Stone
		)
	end
end

-- Rock ---------------------------------------------------------------------------------------------------------------

-- The solid rock: as few dark blocks as cover it
local function mass(b: Kit.Sketch, field: Field)
	local cavern = field.Cavern
	local color = cavern.Kind.Dark:Lerp(BLACK, CavernStyle.MassShade)
	-- Not the cells that touch floor: there the boulders stand, and no straight edge shows
	local function solid(column: number, row: number): boolean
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
	for _, rect in Land.Rects(field.Wide, field.Long, solid) do
		if Land.Again(b, field.Memo, `m{rect.C1}.{rect.R1}`, `{rect.C2}.{rect.R2}`) then
			continue
		end
		b:Block(
			(rect.C2 - rect.C1 + 1) * CELL,
			HIGH + below,
			(rect.R2 - rect.R1 + 1) * CELL,
			at(
				(fx(field, rect.C1) + fx(field, rect.C2)) / 2,
				(HIGH - below) / 2,
				(fz(field, rect.R1) + fz(field, rect.R2)) / 2
			),
			color,
			field.Stone
		)
	end
end

-- The largest box of solid rock among the cells of one place of a lattice
local function largest(
	field: Field,
	lattice: Lattice,
	index: number,
	c0: number,
	r0: number,
	reach: number
): (number, number, number, number, number)
	local wide = field.Wide
	local function mine(column: number, row: number): boolean
		if column < 1 or column > wide or row < 1 or row > field.Long then
			return false
		end
		local cell = (row - 1) * wide + column
		return lattice.Owner[cell] == index and not field.Open[cell]
	end
	local best, c1, r1, c2, r2 = 0, 0, 0, 0, 0
	for row = r0 - reach, r0 + reach do
		for column = c0 - reach, c0 + reach do
			if not mine(column, row) then
				continue
			end
			local most = math.huge
			local r = row
			while r <= r0 + reach do
				local long = 0
				while long < most and mine(column + long, r) do
					long += 1
				end
				if long == 0 then
					break
				end
				most = long
				local area = most * (r - row + 1) - math.abs(most - (r - row + 1)) * 0.3
				if area > best then
					best, c1, r1, c2, r2 = area, column, row, column + most - 1, r
				end
				r += 1
			end
		end
	end
	return best, c1, r1, c2, r2
end

-- Broad flat stones on top of the rock
local function tops(b: Kit.Sketch, field: Field)
	local style = CavernStyle.Top
	local step = style.Step[field.Level] or 0
	if step == 0 then
		return
	end
	local lattice = latticeOf(field, step, 0.5)
	local owned: { number } = table.create(lattice.Count, 0)
	local solid: { number } = table.create(lattice.Count, 0)
	for cell = 1, field.Wide * field.Long do
		local index = lattice.Owner[cell]
		owned[index] += 1
		if not field.Open[cell] then
			solid[index] += 1
		end
	end
	local reach = math.ceil(step)
	for index = 1, lattice.Count do
		if owned[index] == 0 or solid[index] < owned[index] * style.Least then
			continue
		end
		Land.Breathe(field.Memo, 3)
		local dice = field.Dice + index * 7.31
		local x, z, wide, long = lattice.X[index], lattice.Z[index], step, step
		local whole = solid[index] == owned[index]
		if not whole then
			local area, c1, r1, c2, r2 =
				largest(field, lattice, index, math.round(lattice.X[index]), math.round(lattice.Z[index]), reach)
			if area < 3 then
				continue
			end
			x, z, wide, long = (c1 + c2) / 2, (r1 + r2) / 2, c2 - c1 + 1, r2 - r1 + 1
		end
		if Land.Again(b, field.Memo, `t{index}`, if whole then "" else `{x}.{z}.{wide}.{long}`) then
			continue
		end
		local over = if whole then style.Over else 0
		local high = between(dice + 1, style.High[1], style.High[2]) * CELL
		-- Never past the grid's rim of rock, and a part of one that is cut never over the floor
		local turn = if whole then between(dice + 2, -style.Turn, style.Turn) else 0
		b:Add(
			ROCKS[index % #ROCKS + 1],
			Vector3.new((wide + over) * CELL, (long + over) * CELL, high * 2),
			at(fx(field, x), HIGH, fz(field, z), 0, turn + (if hash(dice + 3) > 0.5 then 180 else 0), 0) * FLAT,
			tint(rockColor(field, x, z, style.RockShare):Lerp(BLACK, style.Shade), dice + 4, 0.07),
			field.Stone
		)
	end
end

-- The boulders along the border between rock and floor
local function boulders(b: Kit.Sketch, field: Field)
	local style = CavernStyle.Boulder
	local level = field.Level
	local step = style.Step[level]
	local lattice = latticeOf(field, step, style.Jitter)
	-- By place: the cells of rock that touch floor, and which way the floor lies
	type Rim = { N: number, X: number, Z: number, OutX: number, OutZ: number, Tight: boolean, Cells: { number } }
	local rims: { [number]: Rim } = {}
	local order: { number } = {}
	local cavern = field.Cavern
	for row = 1, field.Long do
		for column = 1, field.Wide do
			local cell = (row - 1) * field.Wide + column
			if field.Open[cell] then
				continue
			end
			local outX, outZ, tight = 0, 0, false
			for dz = -1, 1 do
				for dx = -1, 1 do
					if (dx ~= 0 or dz ~= 0) and open(field, column + dx, row + dz) then
						-- Straight neighbours count for more, or a corner would win over a wall
						local weight = if dx == 0 or dz == 0 then 2 else 1
						outX += dx * weight
						outZ += dz * weight
						local under = inner(field, column + dx, row + dz)
						tight = tight or under == nil or field.Codes[under] ~= FREE or cavern.Taken[under] ~= nil
					end
				end
			end
			if outX == 0 and outZ == 0 and not open(field, column + 1, row) and not open(field, column, row + 1) then
				continue
			end
			local index = lattice.Owner[cell]
			local rim = rims[index]
			if rim == nil then
				rim = { N = 0, X = 0, Z = 0, OutX = 0, OutZ = 0, Tight = false, Cells = {} }
				rims[index] = rim
				table.insert(order, index)
			end
			rim.N += 1
			rim.X += column
			rim.Z += row
			rim.OutX += outX
			rim.OutZ += outZ
			rim.Tight = rim.Tight or tight
			table.insert(rim.Cells, cell)
		end
		Land.Breathe(field.Memo, 3)
	end
	local crowns, feet = style.Crown[level] or 0, style.Foot[level] or 0
	for _, index in order do
		local rim = rims[index]
		local dice = field.Dice + index * 5.77 + step
		local x, z = rim.X / rim.N, rim.Z / rim.N
		local outX, outZ = rim.OutX, rim.OutZ
		local length = math.sqrt(outX * outX + outZ * outZ)
		if length < 0.01 then
			-- Floor on both sides: a wall one cell thick
			local angle = hash(dice + 9) * math.pi * 2
			outX, outZ, length = math.cos(angle), math.sin(angle), 1
		end
		outX, outZ = outX / length, outZ / length
		-- How far its cells reach along the wall
		local low, high = math.huge, -math.huge
		for _, cell in rim.Cells do
			local along = -((cell - 1) % field.Wide + 1 - x) * outZ + ((cell - 1) // field.Wide + 1 - z) * outX
			low, high = math.min(low, along), math.max(high, along)
		end
		local sign = string.format("%.2f.%.2f.%.2f.%.2f.%.1f.%s", x, z, outX, outZ, high - low, tostring(rim.Tight))
		if Land.Again(b, field.Memo, `b{index}`, sign) then
			continue
		end
		local wide = math.clamp(high - low + 1.5, style.Wide[1], style.Wide[2]) * between(dice + 1, 0.92, 1.12)
		local deep = between(dice + 2, style.Deep[1], style.Deep[2])
		local over = if rim.Tight then style.OverTight else between(dice + 3, style.Over[1], style.Over[2])
		local tall = between(dice + 4, style.High[1], style.High[2]) * HIGH
		-- Its face stands `over` beyond the edge of the floor, half a cell before the middle of its cells
		local out = 0.5 + over - deep / 2
		local middle = Vector3.new(fx(field, x + outX * out), tall / 2 - 0.002, fz(field, z + outZ * out))
		local facing = CFrame.lookAt(middle, middle + Vector3.new(outX, 0, outZ))
		local color = tint(rockColor(field, x, z, style.RockShare), dice + 5, style.Tint)
		-- It lies on its back, broad at the foot, its chiselled face to the dark above
		b:Add(
			ROCKS[index % #ROCKS + 1],
			Vector3.new(wide * CELL, deep * CELL, tall),
			facing
				* at(
					0,
					0,
					0,
					between(dice + 6, -style.Lean, style.Lean),
					between(dice + 7, -style.Turn, style.Turn) + (if hash(dice + 8) > 0.5 then 180 else 0),
					between(dice + 9, -style.Lean, style.Lean)
				)
				* FLAT,
			color,
			field.Stone
		)
		-- A smaller stone on top and behind, so that the wall has no straight upper edge
		if hash(dice + 10) < crowns then
			local size = between(dice + 11, style.CrownSize[1], style.CrownSize[2])
			local back = deep / 2 - out + 0.3
			b:Add(
				ROCKS[(index + 2) % #ROCKS + 1],
				Vector3.new(size * CELL, size * CELL * between(dice + 12, 0.7, 1), size * CELL * 0.55),
				at(
					fx(field, x - outX * back) + between(dice + 13, -0.3, 0.3) * CELL,
					HIGH + size * CELL * 0.08,
					fz(field, z - outZ * back) + between(dice + 14, -0.3, 0.3) * CELL,
					0,
					between(dice + 15, 0, 360),
					0
				) * FLAT,
				tint(color:Lerp(BLACK, 0.18), dice + 16, style.Tint),
				field.Stone
			)
		end
		-- And one that has fallen before it, where the floor is free
		if not rim.Tight and hash(dice + 17) < feet then
			local size = between(dice + 18, style.FootSize[1], style.FootSize[2])
			local far = 0.5 + over + size * 0.35
			local side = between(dice + 19, -0.6, 0.6)
			local c, r = x + outX * far - outZ * side, z + outZ * far + outX * side
			if bare(field, math.round(c), math.round(r)) then
				b:Add(
					ROCKS[(index + 4) % #ROCKS + 1],
					Vector3.new(size * CELL, size * CELL * between(dice + 20, 0.7, 1), size * CELL * 0.6),
					at(fx(field, c), size * CELL * 0.12, fz(field, r), 0, between(dice + 21, 0, 360), 0) * FLAT,
					tint(color, dice + 22, style.Tint),
					field.Stone
				)
			end
		end
	end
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
	b:Block(size, size, size, at(x, y, z, 45, 0, 35.3), glow, { Level = 1, Tag = "Lit" })
	b:Ball(size * style.Halo, at(x, y, z), glow, { Level = 1, Tag = "Lit", Transparency = style.HaloClear })
	-- The ring on the floor under it
	b:Drum(style.Ring * CELL, 0.004, at(x, 0.002, z), cavern.Kind.Stone:Lerp(BLACK, 0.45), field.Stone)
	b:Drum(style.Ring * CELL * 0.72, 0.005, at(x, 0.002, z), glow, { Level = 1, Tag = "Lit" })
	b:Drum(style.Ring * CELL * 0.6, 0.006, at(x, 0.002, z), cavern.Kind.Stone:Lerp(BLACK, 0.3), field.Stone)
	if field.Level < 2 then
		return
	end
	-- Ribs of stone that lean in over it and hold it
	local top = y + size * 1.25
	local out = style.RibOut * CELL
	local thick = style.RibThick * CELL
	for rib = 1, style.Ribs do
		local angle = (rib - 0.5) / style.Ribs * math.pi * 2
		local dx, dz = math.cos(angle), math.sin(angle)
		local foot = Vector3.new(x + dx * out, 0, z + dz * out)
		local knee = Vector3.new(x + dx * out * 0.78, top * 0.62, z + dz * out * 0.78)
		local tip = Vector3.new(x + dx * size * 0.3, top, z + dz * size * 0.3)
		local color = tint(cavern.Kind.Stone:Lerp(BLACK, 0.2), field.Dice + rib, 0.08)
		local lower, upper = (knee - foot).Magnitude, (tip - knee).Magnitude
		b:Block(thick, thick * 1.15, lower + thick * 0.5, CFrame.lookAt(foot:Lerp(knee, 0.5), knee), color, field.Stone)
		b:Block(
			thick * 0.8,
			thick * 0.9,
			upper + thick * 0.5,
			CFrame.lookAt(knee:Lerp(tip, 0.5), tip),
			color,
			field.Stone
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
	boulders(b, field)
	tops(b, field)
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

function CavernLand.Draw(b: Kit.Sketch, view: Land.View, level: number, memo: Land.Memo?)
	local cavern = CavernLand.Of(view)
	cavern.Roads = function(sketch: Kit.Sketch)
		DeckLand.Roads(sketch, view, level, memo)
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

-- Hangs those lights on the parts of a cavern's land, and takes away those that are no longer wanted. `scale`: studs for
-- a body unit; a light reaches no further than it does at a cell of 6 studs.
function CavernLand.Light(handle: Kit.Handle, glows: { [string]: Glow }, scale: number)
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
				ROCKS[stone % #ROCKS + 1],
				Vector3.new(size, size * 0.8, size * 0.7),
				frame
					* at(
						between(dice + 1, -0.6, 0.6) * CELL,
						size * 0.15,
						between(dice + 2, 0, 0.6) * CELL,
						0,
						between(dice + 3, 0, 360),
						0
					)
					* FLAT,
				style.Rubble:Lerp(BLACK, between(dice + 4, 0, 0.25)),
				wood
			)
		end
		return
	end
end

return table.freeze(CavernLand)
