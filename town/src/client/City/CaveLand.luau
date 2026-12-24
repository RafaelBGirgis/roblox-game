--!strict
-- The caves in chest, arms, legs and skull: rock with the hollows the player dug in it (the look of Town/CaveRock, on the
-- finer grid of GridConfig).
--
-- Body units around the grid's Center, the way out is towards -Z. A cave that opens to the back is drawn mirrored and turned
-- round by whoever builds it (CaveLand.Turn). Nobody should ever see the cells: the edge between rock and hollow
-- is followed all the way round, its corners are cut and its lines bent a little, and every piece of it becomes one slab as
-- deep as the cave. The rock behind is covered with as few blocks as possible. Limbs and skull bring the ring of stone
-- around their opening along, which stands in for the golem's own stones while these have drawn back (CaveLand.Doors).
--
-- Every shape has a key that stays the same as long as its spot in the rock does, so that digging one cell changes a
-- handful of parts and leaves all others alone (Kit.Redraw).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GolemConfig = require(Shared.Config.GolemConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local LandStyle = require(Shared.Config.LandStyle)
local StyleConfig = require(Shared.Config.StyleConfig)

local Kit = require(script.Parent.Parent.Town.Kit)
local Land = require(script.Parent.Land)

type GridId = GridConfig.GridId
type View = Land.View

local CaveLand = {}

local at, hash, between = Kit.At, Kit.Hash, Land.Between
local CELL = GridConfig.Cell
local STYLE = StyleConfig.Cave
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local THICK = 0.09 -- of the slabs along a hollow
local TREASURE = 0.66 -- how large the finds are here
local ON: Kit.Options = table.freeze({ Level = 1 }) :: any
local LIT: Kit.Options = table.freeze({ Level = 1, Tag = "Lit" }) :: any

local function isDug(cells: string, cell: number): boolean
	return string.byte(cells, cell) == 49
end

type Shape = { Low: number, High: number, Back: number, Height: number }
-- Where the rock's face is at the bottom and at the top, and the back wall. The face of the chest leans.
local function shapeOf(id: GridId): Shape
	local grid = GridConfig.Grids[id]
	local height = grid.Rows * CELL
	if id == "Chest" then
		return { Low = -0.47, High = -0.34, Back = 0.36, Height = height }
	end
	return { Low = -0.27, High = -0.23, Back = grid.Depth / 2 - 0.03, Height = height }
end

local function faceAt(shape: Shape, height: number): number
	return shape.Low + (shape.High - shape.Low) * math.clamp(height / shape.Height, 0, 1)
end

-- From the BodyPart's centre to the space a cave is drawn in.
function CaveLand.Turn(id: GridId): CFrame
	local grid = GridConfig.Grids[id]
	return CFrame.new(grid.Center) * CFrame.Angles(0, if grid.Faces == "Back" then math.pi else 0, 0)
end

-- The middle of a cell at the face of the rock, for effects: from the BodyPart's centre.
function CaveLand.Spot(id: GridId, cell: number): Vector3
	local shape = shapeOf(id)
	local floor = Grid.Place(id, cell)
	local center = GridConfig.Grids[id].Center
	local height = floor.Y - center.Y + CELL / 2
	local out = if GridConfig.Grids[id].Faces == "Back" then -1 else 1
	return Vector3.new(floor.X, center.Y + height, center.Z + faceAt(shape, height) * out)
end

-- The edge ---------------------------------------------------------------------------------------------------------

-- Directions along the edge, with the hollow on the left: 0 over a floor, 1 up a wall, 2 along a ceiling, 3 down a wall.
-- Tables count from 1.
local CEILING = 2
local STEP_X, STEP_Y = { 1, 0, -1, 0 }, { 0, 1, 0, -1 }
-- How far a line bends into the hollow. Never the other way: the rock behind it would show.
local BEND = { 0.006, 0.014, 0.018, 0.014 }

type Turn = { X: number, Y: number, From: number, To: number, Key: number, Cell: number, Thick: number, Rock: number }
export type Piece = {
	Key: number, -- stays with the spot
	Ax: number,
	Ay: number,
	Bx: number,
	By: number,
	Side: number, -- the direction; -1 for a cut corner
	Inner: boolean, -- a cut corner of the hollow (not one of the rock)
	Cell: number, -- an open cell it borders
	Thick: number, -- how far its slab may reach into the rock without coming out on the other side
	Plain: boolean, -- only the rock's skin: no cell that lost a corner is behind it
	-- Whether the rock goes on past the end, so that the slab may reach further
	MoreA: boolean,
	MoreB: boolean,
}

-- `detail` 1: long straight lines; 2: with some corners cut; 3: with more of them cut; 4: with
-- all of them cut, and bent as well. The pieces, and by
-- cell of rock (row * (columns + 2) + column): which ones the slabs do not fill, and which ones lost a corner.
function CaveLand.Edge(
	columns: number,
	rows: number,
	dug: string,
	detail: number
): ({ Piece }, { [number]: boolean }, { [number]: boolean })
	local cx, cy = CELL, CELL
	local left = -columns * cx / 2
	local open: { [number]: boolean } = {}
	local wide = columns + 2
	for cell = 1, columns * rows do
		if string.byte(dug, cell) == 49 then
			open[((cell - 1) // columns + 1) * wide + (cell - 1) % columns + 1] = true
		end
	end
	local out = { -wide, 1, wide, -1 } -- the cell on the rock's side of each direction
	local pieces: { Piece } = {}
	-- Cells of rock whose corner became a slope: slabs alone do not fill them. Named row * (columns + 2) + column.
	local bare: { [number]: boolean } = {}
	-- All cells of rock that lost a corner, named the same way
	local sliced: { [number]: boolean } = {}
	local seen: { [number]: boolean } = {}
	-- An edge is named after the open cell it belongs to and its side
	local function wall(index: number, side: number): boolean
		local beside = if side == 0
			then index - wide
			elseif side == 1 then index + 1
			elseif side == 2 then index + wide
			else index - 1
		return open[index] == true and not open[beside]
	end

	local function trace(startIndex: number, startSide: number)
		-- Corners of the loop, in order: where the line changes direction or may bend
		local turns: { Turn } = {}
		local thin: { [number]: boolean } = {} -- by the turn before it: a wall with a hollow right behind it
		local index, side = startIndex, startSide
		repeat
			if open[index + 2 * out[side + 1]] then
				thin[#turns] = true
			end
			seen[index * 4 + side] = true
			local column, row = index % wide, index // wide
			-- The end of this edge, as a corner of the grid
			local i = if side == 0 or side == 1 then column else column - 1
			local j = if side == 1 or side == 2 then row else row - 1
			local nextIndex, nextSide = index, (side + 1) % 4
			if not wall(index, nextSide) then
				-- Straight on, or around a corner of rock
				local ahead = index
					+ (if side == 0 then 1 elseif side == 1 then wide elseif side == 2 then -1 else -wide)
				if wall(ahead, side) then
					nextIndex, nextSide = ahead, side
				else
					nextIndex = ahead
						+ (if side == 0 then -wide elseif side == 1 then 1 elseif side == 2 then wide else -1)
					nextSide = (side + 3) % 4
				end
			end
			local corner = j * (columns + 1) + i + 1
			local straight = nextSide == side
			local thick, poke = 0, 0
			if nextSide == (side + 1) % 4 then
				-- Where two rocks only touch at their corners the hollow beyond is near
				thick = if open[index + out[side + 1] + out[nextSide + 1]] then 0.028 else 0.062
			elseif not straight then
				local rock = index + out[side + 1]
				poke = rock
				thick = if open[rock + out[side + 1]] and open[rock - out[(side + 1) % 4 + 1]] then 0.062 else THICK
			end
			if not straight or (detail >= 4 and hash(corner * 3.1 + side) > 0.74) then
				table.insert(turns, {
					X = left + i * cx,
					Y = j * cy,
					From = side,
					To = nextSide,
					Key = corner * 16 + side * 4 + nextSide,
					Cell = (nextIndex // wide - 1) * columns + nextIndex % wide,
					Thick = thick,
					Rock = poke,
				})
			end
			index, side = nextIndex, nextSide
		until index == startIndex and side == startSide

		thin[#turns] = thin[#turns] or thin[0]
		-- Two points for a cut corner, one for a bend
		type Point = {
			X: number,
			Y: number,
			Key: number,
			Cut: boolean,
			Inner: boolean,
			Side: number,
			Cell: number,
			Thick: number,
			Rock: number,
		}
		local points: { Point } = {}
		for order, turn in turns do
			local straightThick = if thin[order] then 0.046 else THICK
			local from, to = turn.From, turn.To
			local dice = hash(turn.Key * 1.7)
			if from == to then
				local bend = BEND[from + 1] * dice
				table.insert(points, {
					X = turn.X - STEP_Y[from + 1] * bend,
					Y = turn.Y + STEP_X[from + 1] * bend,
					Key = turn.Key,
					Cut = false,
					Inner = false,
					Side = to,
					Cell = turn.Cell,
					Thick = straightThick,
					Rock = 0,
				})
				continue
			end
			local inner = to == (from + 1) % 4
			local roof = from == CEILING or to == CEILING
			-- From afar an arched roof and a few slopes are enough
			local pinch = inner and turn.Thick < 0.06 -- a square end would come out in the hollow beyond
			local cut = detail >= 4
				or (detail == 3 and (pinch or roof or dice > 0.5))
				or (detail == 2 and (pinch or roof and dice > 0.45))
			local size = if cut then 0.78 + dice * 0.5 else 0
			local rock = if cut then turn.Rock else 0
			sliced[rock] = true
			local along = size * (if roof then 0.04 elseif inner then 0.02 else 0.024)
			local upright = size * (if roof then 0.038 elseif inner then 0.028 else 0.038)
			local a = if from % 2 == 0 then along else upright
			local b = if to % 2 == 0 then along else upright
			table.insert(points, {
				X = turn.X - STEP_X[from + 1] * a,
				Y = turn.Y - STEP_Y[from + 1] * a,
				Key = turn.Key,
				Cut = size > 0,
				Inner = inner,
				Side = if size > 0 then -1 else to,
				Cell = turn.Cell,
				Thick = if size > 0 then turn.Thick else straightThick,
				Rock = rock,
			})
			if size > 0 then
				table.insert(points, {
					X = turn.X + STEP_X[to + 1] * b,
					Y = turn.Y + STEP_Y[to + 1] * b,
					Key = turn.Key + 100000,
					Cut = false,
					Inner = inner,
					Side = to,
					Cell = turn.Cell,
					Thick = straightThick,
					Rock = rock,
				})
			end
		end
		-- A short bit between two cut corners disappears: steps become slopes
		local count = #points
		for n = 1, count do
			local a, b = points[n], points[n % count + 1]
			if detail >= 2 and not a.Cut and b.Cut then
				local dx, dy = b.X - a.X, b.Y - a.Y
				if dx * dx + dy * dy < 0.036 * 0.036 then
					a.X, a.Y = a.X + dx / 2, a.Y + dy / 2
					b.X, b.Y = a.X, a.Y
					bare[a.Rock], bare[b.Rock] = true, true
				end
			end
		end
		for n = 1, count do
			local before, a, b = points[(n - 2) % count + 1], points[n], points[n % count + 1]
			local dx, dy = b.X - a.X, b.Y - a.Y
			if dx * dx + dy * dy < 0.00004 then
				continue
			end
			-- At a corner of the hollow the slabs run on into the rock; at a corner of the rock they must not
			table.insert(pieces, {
				Key = a.Key,
				Ax = a.X,
				Ay = a.Y,
				Bx = b.X,
				By = b.Y,
				Side = a.Side,
				Inner = a.Inner and a.Side == -1,
				Cell = a.Cell,
				Thick = a.Thick,
				Plain = a.Rock == 0 and b.Rock == 0,
				MoreA = if a.Cut then a.Inner else (a.Inner or a.Side == before.Side),
				MoreB = b.Inner or (not b.Cut and a.Side == b.Side),
			})
		end
	end

	for row = 1, rows do
		for column = 1, columns do
			local index = row * wide + column
			for side = 0, 3 do
				if wall(index, side) and not seen[index * 4 + side] then
					trace(index, side)
				end
			end
		end
	end
	return pieces, bare, sliced
end

-- Drawing ----------------------------------------------------------------------------------------------------------

local TREASURES: { [string]: (b: Kit.Sketch, spot: CFrame) -> () } = {
	-- Nuggets of gold
	Ore = function(b, spot)
		local gold = STYLE.Treasure.Ore
		b:Block(0.039, 0.0312, 0.045, spot * at(-0.0172, 0.00936, 0, 20, 30, 25), gold, { Level = 2, Tag = "Lit" })
		b:Block(
			0.034,
			0.034,
			0.04,
			spot * at(0.025, 0.0203, 0, 40, 10, 50),
			gold:Lerp(WHITE, 0.35),
			{ Level = 3, Tag = "Lit" }
		)
		b:Block(0.0234, 0.0203, 0.04, spot * at(0.0156, -0.025, 0, 10, 40, -20), gold, { Level = 4, Tag = "Lit" })
	end,
	-- A wet patch with a drop
	Spring = function(b, spot)
		local water = STYLE.Treasure.Spring
		b:Blob(0.0312, 0.0452, 0.03, spot * at(0, 0.00936, -0.004), water, { Level = 2, Tag = "Lit" })
		b:Blob(0.0702, 0.0234, 0.02, spot * at(0, -0.0273, 0.002), water:Lerp(BLACK, 0.3), { Level = 4 })
		b:Blob(
			0.0156,
			0.0234,
			0.02,
			spot * at(0.0281, -0.0078, -0.002),
			water:Lerp(WHITE, 0.3),
			{ Level = 4, Tag = "Lit" }
		)
	end,
	-- The end of an old log, with its rings
	Timber = function(b, spot)
		local wood = STYLE.Treasure.Timber
		b:Drum(0.0686, 0.05, spot * at(0, 0, 0, 90), wood:Lerp(BLACK, 0.35), { Level = 3 })
		b:Drum(0.053, 0.058, spot * at(0, 0, 0, 90), wood, { Level = 2 })
		b:Drum(0.0234, 0.064, spot * at(0.00312, 0.00234, 0, 90), wood:Lerp(BLACK, 0.3), { Level = 4 })
	end,
	-- Tall violet splinters
	Crystal = function(b, spot)
		local violet = STYLE.Treasure.Crystal
		b:Block(0.0218, 0.0733, 0.028, spot * at(0.00156, 0.00624, 0, -14, 45, -6), violet, { Level = 2, Tag = "Lit" })
		b:Block(
			0.02,
			0.06,
			0.02,
			spot * at(0.025, -0.00936, 0, -10, 45, -34),
			violet:Lerp(WHITE, 0.3),
			{ Level = 3, Tag = "Lit" }
		)
		b:Block(0.0156, 0.0429, 0.02, spot * at(-0.0234, -0.0109, 0, -10, 45, 30), violet, { Level = 4, Tag = "Lit" })
	end,
	-- A snail shell from before there were golems
	Fossil = function(b, spot)
		local bone = STYLE.Treasure.Fossil
		b:Drum(0.0686, 0.036, spot * at(0, 0, 0, 90), bone, { Level = 2 })
		b:Drum(0.0452, 0.042, spot * at(-0.00468, 0.00312, 0, 90), bone:Lerp(BLACK, 0.4), { Level = 3 })
		b:Drum(0.0312, 0.048, spot * at(-0.00312, 0.00312, 0, 90), bone, { Level = 4 })
		b:Block(0.039, 0.0203, 0.034, spot * at(0.0281, -0.0281, 0, 0, 0, 18), bone, { Level = 4 })
	end,
}

-- The ring of stone round the opening of a limb, in place of the stones that have drawn back
local function frame(b: Kit.Sketch, view: View, kind: GolemConfig.Kind, level: number)
	local ring = LandStyle.Frames[view.Id]
	if ring == nil then
		return
	end
	local grid = GridConfig.Grids[view.Id]
	local half, high = grid.Columns * CELL / 2, grid.Rows * CELL
	local deep = ring.Rear - ring.Front
	local middle = (ring.Rear + ring.Front) / 2
	local seed = string.byte(view.Id, 1) + #view.Id
	local function shade(i: number): Color3
		return kind.Stone:Lerp(if i % 2 == 0 then WHITE else BLACK, between(seed + i, 0.02, 0.1))
	end
	b.Key = "ring"
	local thick = ring.Side - half
	for i, side in { -1, 1 } do
		b:Block(
			thick + 0.02,
			ring.High - ring.Low,
			deep,
			at(
				side * (half + thick / 2 + 0.004),
				(ring.High + ring.Low) / 2,
				middle,
				0,
				side * between(seed + i, -1.5, 1.5),
				0
			),
			shade(i),
			{ Level = 1, Material = kind.Material }
		)
	end
	b:Block(
		ring.Side * 2 - 0.03,
		ring.High - high + 0.02,
		deep - 0.02,
		at(0, (ring.High + high) / 2 + 0.004, middle),
		shade(3),
		{ Level = 1, Material = kind.Material }
	)
	b:Block(
		ring.Side * 2 - 0.03,
		-ring.Low + 0.02,
		deep - 0.02,
		at(0, ring.Low / 2 - 0.004, middle),
		shade(4),
		{ Level = 1, Material = kind.Material }
	)
	-- What the golem's own stones covered on the far side
	b:Block(
		ring.Side * 2 - 0.05,
		ring.High - ring.Low - 0.02,
		0.12,
		at(0, (ring.High + ring.Low) / 2, ring.Rear - 0.07),
		shade(1),
		{ Level = 1, Material = kind.Material }
	)
	if level < 2 then
		return
	end
	-- Broken away in lumps, no two alike
	local lumps = if level >= 3 then 10 else 6
	local front = ring.Front
	for i = 1, lumps do
		local angle = (i - 0.5) / lumps * math.pi * 2
		local x, y = math.cos(angle), math.sin(angle)
		local reach = 1 / math.max(math.abs(x), math.abs(y))
		local along = math.abs(x) > math.abs(y)
		local long = between(seed + i * 3, 0.24, 0.36) * (if level >= 3 then 1 else 1.3)
		local wide = between(seed + i * 5, 0.09, 0.14)
		b:Block(
			if along then wide else long,
			if along then long else wide,
			0.12,
			at(
				x * reach * (half + 0.045),
				high / 2 + y * reach * (high / 2 + 0.04),
				front + 0.005,
				between(seed + i, -6, 6),
				between(seed + i + 1, -8, 8),
				between(seed + i + 2, -10, 10)
			),
			shade(i + 5),
			{ Level = 1, Material = kind.Material }
		)
	end
	if level >= 3 then
		for i = 1, 3 do
			b:Blob(
				between(seed + i * 7, 0.2, 0.34),
				0.1,
				0.16,
				at((i - 2) * half * 0.8, high + 0.09, front + 0.03, 0, 0, between(seed + i, -8, 8)),
				kind.Accent,
				{ Level = 1, Material = kind.AccentMaterial }
			)
		end
	end
end

-- Draws in the space of CaveLand.Turn.
function CaveLand.Draw(b: Kit.Sketch, view: View, level: number)
	local grid = GridConfig.Grids[view.Id]
	local columns, rows = grid.Columns, grid.Rows
	local shape = shapeOf(view.Id)
	local width, height = columns * CELL, rows * CELL
	local kind = GolemConfig.Kinds[view.Golem or GolemConfig.Default] or GolemConfig.Kinds[GolemConfig.Default]
	local material, soft = kind.Material, kind.AccentMaterial
	local back = shape.Back
	local mirrored = grid.Faces == "Back"
	-- As seen by somebody who looks into the opening
	local dug = view.Cells
	if mirrored then
		local lines = {}
		for row = 1, rows do
			table.insert(lines, string.reverse(string.sub(dug, (row - 1) * columns + 1, row * columns)))
		end
		dug = table.concat(lines)
	end
	local function real(column: number, row: number): number
		return (row - 1) * columns + (if mirrored then columns + 1 - column else column)
	end
	local function open(column: number, row: number): boolean
		return column >= 1
			and column <= columns
			and row >= 1
			and row <= rows
			and string.byte(dug, (row - 1) * columns + column) == 49
	end
	local function x(column: number): number
		return (column - (columns + 1) / 2) * CELL
	end
	local function face(high: number): number
		return faceAt(shape, high)
	end

	-- Layers, darker and warmer the deeper they lie; they were pushed up and down here and there
	local layers: { [number]: Color3 } = {}
	for i = 0, 5 do
		local color = kind.Stone:Lerp(STYLE.Warm, 0.34 - i * 0.05):Lerp(kind.Dark, if i % 2 == 0 then 0.42 else 0.12)
		layers[i] = color:Lerp(BLACK, 0.16 - i * 0.02)
	end
	local thickness = if rows > 12 then 4 else 3
	local function layer(column: number, row: number): number
		return math.clamp((row + math.floor(hash((column - 1) // 5 + 60) * 3) - 1) // thickness, 0, 5)
	end
	local night = kind.Dark:Lerp(STYLE.Night, 0.8)

	-- The back of the caves. Always there and never moved: everything else hangs on it.
	b.Key = "root"
	b:Block(width + 0.05, height + 0.05, 0.05, at(0, height / 2, back + 0.02), night, ON)
	if level >= 3 then
		-- Light of the heart on it, brighter towards the middle
		b.Key = "glow"
		local chest = view.Id == "Chest"
		local middle = if chest then 15.8 * CELL else height / 2
		for i = 1, if level >= 4 then 3 else 2 do
			b:Drum(
				(if chest then 1.3 else 0.85) - i * 0.24,
				0.004,
				at(0, middle, back - 0.012 - i * 0.002, 90),
				kind.Glow,
				{ Level = 1, Tag = "Lit", Transparency = 0.94 }
			)
		end
	end
	frame(b, view, kind, level)

	local detail = math.max(level, 1)
	local pieces, bare, sliced = CaveLand.Edge(columns, rows, dug, detail)

	-- Solid rock in blocks as large as they come. Cells with a corner cut off are left to the slabs.
	local wide = columns + 2
	local function kept(column: number, row: number): boolean -- left to the slabs
		return level > 1 and sliced[row * wide + column] == true and (open(column - 1, row) or open(column + 1, row))
	end
	for row = 1, rows do
		for column = 1, columns do
			if not open(column, row) and kept(column, row) and bare[row * wide + column] then
				local a = if open(column - 1, row) then 0.03 else 0
				local c = if open(column + 1, row) then 0.03 else 0
				local low = if open(column, row - 1) then 0.03 else 0
				local high = if open(column, row + 1) then 0.03 else 0
				local front = face((row - 0.5) * CELL) + 0.006
				b.Key = `c{row * wide + column}`
				b:Block(
					CELL - a - c,
					CELL - low - high,
					back - front,
					at(x(column) + (a - c) / 2, (row - 0.5) * CELL + (low - high) / 2, (back + front) / 2),
					layers[layer(column, row)],
					{ Level = 1, Material = material }
				)
			end
		end
	end
	local plainRock = level <= 1
	local bands: { [number]: number } = {}
	for row = 1, rows do
		for column = 1, columns do
			if not open(column, row) and not kept(column, row) then
				bands[(row - 1) * columns + column] = if plainRock then 2 else layer(column, row)
			end
		end
	end
	for _, rect in Land.Rects(columns, rows, nil, bands) do
		local band = rect.Kind
		local front = if plainRock
			then face(height / 2)
			else face((band * thickness + 1) * CELL) + hash(band + 90) * 0.012
		b.Key = `r{rect.R1 * wide + rect.C1}`
		b:Block(
			(rect.C2 - rect.C1 + 1) * CELL + 0.002,
			(rect.R2 - rect.R1 + 1) * CELL + 0.002,
			back - front,
			at((x(rect.C1) + x(rect.C2)) / 2, (rect.R1 + rect.R2 - 1) / 2 * CELL, (back + front) / 2),
			layers[band],
			{ Level = 1, Material = material }
		)
	end
	if level <= 1 then
		return
	end

	-- The edge of every hollow
	local soil = kind.Accent:Lerp(STYLE.Soil, 0.5)
	for _, piece in pieces do
		local dx, dy = piece.Bx - piece.Ax, piece.By - piece.Ay
		local long = math.sqrt(dx * dx + dy * dy)
		dx, dy = dx / long, dy / long
		local seed = piece.Key
		local mx, my = (piece.Ax + piece.Bx) / 2, (piece.Ay + piece.By) / 2
		local column, row = (piece.Cell - 1) % columns + 1, (piece.Cell - 1) // columns + 1
		local floor, roof = dx > 0.8, dx < -0.8
		if
			piece.Plain
			and piece.Side >= 0
			and not (floor and long > CELL * 1.5)
			and (level == 2 or (level == 3 and hash(seed + 30) > 0.3) or long < CELL * 1.2 and not floor)
		then
			continue -- there is whole rock behind it
		end
		-- At the outer edge of the grid there is little rock left
		local thick = piece.Thick
		if math.abs(mx) > width / 2 - 0.03 or my < 0.03 or my > height - 0.03 then
			thick = math.min(thick, 0.045)
		end
		local front = face(my) - (if piece.Side < 0 then between(seed, 0.003, 0.008) else between(seed, 0.009, 0.022))
		local moreA, moreB = if piece.MoreA then 0.03 else 0, if piece.MoreB then 0.03 else 0
		local place = at(mx, my, 0, 0, 0, math.deg(math.atan2(dy, dx))) -- X along the edge, Y into the hollow
		local color = layers[layer(column, math.clamp(row, 1, rows))]:Lerp(WHITE, between(seed + 1, 0.05, 0.11))
		if floor then
			color = color:Lerp(STYLE.Soil, 0.35)
		end
		b.Key = `e{seed}`
		b:Block(
			long + moreA + moreB,
			thick,
			back - front,
			place * CFrame.new((moreB - moreA) / 2, -thick / 2, (back + front) / 2),
			color,
			{ Level = 1, Material = material }
		)
		if level < 3 then
			continue
		end
		local free = view.Taken[real(column, math.clamp(row, 1, rows))] == nil
		if floor and long > CELL * 1.2 then
			-- Moss, sand or snow has drifted in; it hangs over the brink like icing
			local moss = soil:Lerp(kind.Accent, hash(seed + 4) * 0.7)
			local deep = between(seed + 3, 0.3, 0.45)
			b:Block(
				long + 0.008,
				0.012,
				deep,
				place * CFrame.new(0, -0.002, front - 0.008 + deep / 2),
				moss,
				{ Level = 1, Material = soft }
			)
			for i = 1, if level < 4 then 0 else math.min(3, math.floor(long / 0.15) + 1) do
				local drops = math.min(3, math.floor(long / 0.15) + 1)
				local broad = math.min(between(seed + 5 + i, 0.05, 0.1), long * 0.6)
				b:Blob(
					broad,
					broad * between(seed + 20 + i, 0.4, 0.7),
					0.018,
					place * CFrame.new(((i - 0.5) / drops - 0.5) * long, -0.007, front - 0.007),
					moss,
					ON
				)
			end
			if free and level >= 4 and hash(seed + 7) > 0.72 then
				-- Mushrooms that shine
				local spot = place * CFrame.new(long * (hash(seed + 6) - 0.5) * 0.6, 0, front + 0.045)
				local tall = between(seed + 8, 0.024, 0.04)
				b:Drum(0.01, tall, spot * at(0, tall / 2, 0), STYLE.Stem, ON)
				b:Blob(0.042, 0.028, 0.042, spot * at(0, tall, 0), STYLE.Shine, LIT)
				b:Blob(0.024, 0.018, 0.024, spot * at(0.026, tall * 0.45, 0.014), STYLE.Shine, LIT)
			end
		elseif roof and free and long > CELL * 0.8 then
			if hash(seed + 9) > 0.5 then
				-- Dripstone, pointed because only half of it shows
				local drop = between(seed + 10, 0.035, 0.065)
				local z = front + between(seed + 11, 0.03, 0.2)
				b:Blob(0.036, drop * 2, 0.036, place * CFrame.new(long * 0.18, -0.003, z), color, ON)
				if level >= 4 then
					b:Blob(0.026, drop * 1.1, 0.026, place * CFrame.new(-long * 0.2, -0.003, z + 0.03), color, ON)
				end
			elseif row >= rows - 3 and level >= 4 then
				-- A root that found the way in
				b:Blob(
					0.018,
					between(seed + 13, 0.1, 0.2),
					0.018,
					place * at(0, 0, front + between(seed + 14, 0.04, 0.2), 0, 0, between(seed + 15, -14, 14)),
					STYLE.Root,
					ON
				)
			end
		elseif piece.Inner and free and level >= 4 and hash(seed + 16) > 0.9 then
			-- Pale crystals in a corner, with a touch of the heart's colour
			local spot = place * CFrame.new(0, 0, front + 0.05)
			for i, lean in { 0, 32, -30 } do
				local tall = between(seed + 16 + i, 0.035, 0.05) * (if i == 1 then 1.5 else 1)
				b:Block(
					0.017,
					tall,
					0.017,
					spot * at(0, 0, 0, -18, 0, lean) * at(0, tall / 2, 0, 0, 45, 0),
					kind.Glow:Lerp(WHITE, if i == 1 then 0.7 else 0.55),
					LIT
				)
			end
		end
	end

	if level >= 3 then
		-- Where the rock is still whole its face has lumps and ledges, so that it never looks like a wall somebody built
		for row = 2, rows - 1, 3 do
			for column = 3, columns - 2, 4 do
				local c = column + (row // 3) % 2 * 2
				local whole = c <= columns - 1
				for r = row - 1, row + 1 do
					for k = c - 2, c + 2 do
						whole = whole and not open(k, r)
					end
				end
				if not whole or (level == 3 and (row + c) % 2 == 0) then
					continue
				end
				local seed = row * 31 + c
				local size = between(seed, 0.13, 0.2)
				b.Key = `l{seed}`
				b:Add(
					if seed % 3 ~= 1 then "Ellipsoid" else "Block",
					Vector3.new(size * between(seed + 1, 1.2, 1.9), size, 0.07),
					at(
						math.clamp(x(c), -width / 2 + 0.16, width / 2 - 0.16),
						(row - 0.5) * CELL,
						face(row * CELL) + 0.02,
						between(seed + 2, -7, 7),
						between(seed + 3, -7, 7),
						between(seed + 4, -15, 15)
					),
					layers[layer(c, row)]:Lerp(
						if seed % 2 == 0 then WHITE else kind.Dark,
						between(seed + 5, 0.03, 0.12)
					),
					{ Level = 1, Material = material }
				)
			end
		end
	end

	-- Treasure beside the hollows
	for row = 1, rows do
		for column = 1, columns do
			local cell = real(column, row)
			if open(column, row) or isDug(view.Found, cell) then
				continue
			end
			if open(column - 1, row) or open(column + 1, row) or open(column, row - 1) or open(column, row + 1) then
				local secret = Grid.Secret(view.TownId, view.Id, cell) :: any
				local paint = if secret then TREASURES[secret] else nil
				if paint then
					local spot = at(x(column), (row - 0.5) * CELL, face(row * CELL) - 0.026)
					local first = #b.Specs
					b.Key = `t{cell}`
					paint(b, spot)
					for i = #b.Specs, first + 1, -1 do
						local spec = b.Specs[i]
						if spec.Level > level then
							table.remove(b.Specs, i)
							continue
						end
						local from = spot:ToObjectSpace(spec.At)
						spec.Size *= TREASURE
						spec.At = spot * (from.Rotation + from.Position * TREASURE)
					end
				end
			end
		end
	end

	-- The ways to other districts: a dark passage with a lantern beside it
	for _, way in GridConfig.Ways do
		local column, row = 0, 0
		if way.A == view.Id then
			column, row = way.ColumnA, way.RowA
		elseif way.B == view.Id then
			column, row = way.ColumnB, way.RowB
		end
		if column == 0 or not isDug(view.Cells, (row - 1) * columns + column) then
			continue
		end
		if mirrored then
			column = columns + 1 - column
		end
		b.Key = `u{row * wide + column}`
		local z = back - 0.02
		b:Drum(CELL * 0.86, 0.02, at(x(column), (row - 0.5) * CELL, z, 90), kind.Accent:Lerp(BLACK, 0.3), ON)
		b:Drum(CELL * 0.62, 0.022, at(x(column), (row - 0.5) * CELL, z - 0.002, 90), LandStyle.Colors.Hole, ON)
		if level >= 3 then
			b:Ball(0.024, at(x(column) + CELL * 0.36, (row - 0.22) * CELL, z - 0.03), kind.Glow, LIT)
		end
	end
end

-- Water in the lowest hollows, `depth` body units deep over the lowest dug ground.
function CaveLand.Flood(b: Kit.Sketch, view: View, depth: number)
	local grid = GridConfig.Grids[view.Id]
	local columns, rows = grid.Columns, grid.Rows
	local shape = shapeOf(view.Id)
	b.Key = "root"
	b:Block(0.05, 0.05, 0.05, at(0, 0, 0), StyleConfig.Land.Water, { Level = 1, Transparency = 1 })
	local first = string.find(view.Cells, "1", 1, true)
	if depth <= 0 or first == nil then
		return
	end
	local lowest = (first - 1) // columns
	local surface = lowest * CELL + depth
	local top = math.min(rows, math.ceil(surface / CELL))
	local rects = Land.Rects(columns, top, function(column: number, row: number): boolean
		return isDug(view.Cells, (row - 1) * columns + (if grid.Faces == "Back" then columns + 1 - column else column))
	end)
	for _, rect in rects do
		local ground = (rect.R1 - 1) * CELL
		local tall = math.min(surface, rect.R2 * CELL) - ground
		local front = faceAt(shape, ground) + 0.012
		b.Key = `w{rect.R1 * 32 + rect.C1}`
		b:Block(
			(rect.C2 - rect.C1 + 1) * CELL,
			tall,
			shape.Back - front,
			at(((rect.C1 + rect.C2) / 2 - (columns + 1) / 2) * CELL, ground + tall / 2, (shape.Back + front) / 2),
			StyleConfig.Land.Water,
			{ Level = 1, Tag = "Water", Transparency = 0.42 }
		)
	end
end

-- The golem's own stones in front of a cave in a limb or in the skull, in the form Golem.SetDoors moves them: grown
-- over the opening at 0, drawn back out of it at 1. Works out from their places which ones are in the way, whatever the
-- kind of golem. `bodyPart` carries the grid, `scale` is the body's size. While they are away, the cave's own ring of stone
-- stands there, so they may only open as long as the cave is drawn (CityRenderer.DoorGoal).
export type DoorStone = {
	Part: BasePart,
	Weld: Weld,
	ShutAt: CFrame,
	ShutSize: Vector3,
	OpenAt: CFrame,
	OpenSize: Vector3,
	Gone: boolean,
}
function CaveLand.Doors(shell: Instance, bodyPart: BasePart, id: GridId, scale: number): { DoorStone }
	local ring = LandStyle.Frames[id]
	local doors: { DoorStone } = {}
	if ring == nil then
		return doors
	end
	local grid = GridConfig.Grids[id]
	local into = CaveLand.Turn(id):Inverse()
	local half, high = grid.Columns * CELL / 2, grid.Rows * CELL
	for _, part in shell:GetChildren() do
		local weld = part:FindFirstChild("Hold")
		if not (part:IsA("BasePart") and weld and weld:IsA("Weld")) or weld.Part0 ~= bodyPart then
			continue
		end
		local offset = weld.C0.Rotation + weld.C0.Position / scale
		local size = part.Size / scale
		local place = into * offset
		local reach = (
			place.RightVector:Abs() * size.X
			+ place.UpVector:Abs() * size.Y
			+ place.LookVector:Abs() * size.Z
		) / 2
		local middle = place.Position
		-- Anything that stands in the opening or before it
		if
			math.abs(middle.X) - reach.X < half - 0.06
			and middle.Y - reach.Y < high - 0.06
			and middle.Y + reach.Y > 0.06
			and middle.Z - reach.Z < 0.2
		then
			local side = if middle.X < 0 then -1 else 1
			local rest = CFrame.new(side * (ring.Side - 0.1), math.clamp(middle.Y, 0.05, high - 0.05), 0.1)
			table.insert(doors, {
				Part = part,
				Weld = weld,
				ShutAt = offset,
				ShutSize = size,
				OpenAt = into:Inverse() * rest * place.Rotation,
				OpenSize = size * 0.2,
				Gone = true,
			})
		end
	end
	return doors
end

return table.freeze(CaveLand)
