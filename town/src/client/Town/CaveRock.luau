--!strict
-- The rock inside the golem with the caves the player dug in it, see Shared/Cave.
--
-- Body units around the cave district's deck, like Deck. Nobody should ever see the cells: the edge between rock and
-- hollow is followed all the way round, its corners are cut and its lines bent a little, and every piece of it becomes
-- one slab of rock as deep as the cave. Behind the slabs the rock is filled up in layers, a dark wall closes the back.
--
-- Every shape has a key that stays the same as long as its spot in the rock does, so that digging one cell changes
-- a handful of parts and leaves all others alone (Kit.Redraw).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Cave = require(Shared.Cave)
local GolemConfig = require(Shared.Config.GolemConfig)
local StyleConfig = require(Shared.Config.StyleConfig)
local Types = require(Shared.Types)

local Kit = require(script.Parent.Kit)

type DistrictId = Types.DistrictId
export type Look = {
	Golem: string?, -- key of GolemConfig.Kinds: the rock is his own kind of stone
	TownId: number,
	Dug: string?, -- see Shared/Cave; a new golem's cave if there is none yet
	Found: string?, -- cells whose treasure is gone
	Taken: { [number]: boolean }?, -- cells with something built in them: nothing grows there
}

local CaveRock = {}

local at, hash = Kit.At, Kit.Hash
local STYLE = StyleConfig.Cave
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)

-- From front to back. The face of the rock leans: every floor sticks out a little further than the one above.
local FACE_LOW, FACE_HIGH = -0.47, -0.34
local BACK = 0.37

local function between(seed: number, low: number, high: number): number
	return low + hash(seed) * (high - low)
end

-- Where the front of the rock is at a height above the deck.
function CaveRock.Face(height: number): number
	return FACE_LOW + (FACE_HIGH - FACE_LOW) * math.clamp(height / 1.86, 0, 1)
end

-- The middle of a cell, at the face of the rock.
function CaveRock.Spot(district: DistrictId, cell: number): Vector3
	local shape = Cave.Shape(district) :: Cave.Shape
	local column, row = Cave.At(shape, cell)
	local height = (row - 0.5) * shape.Cell.Y
	return Vector3.new((column - (shape.Columns + 1) / 2) * shape.Cell.X, height, CaveRock.Face(height))
end

-- The edge ---------------------------------------------------------------------------------------------------------

-- Directions along the edge, with the hollow on the left: 0 over a floor, 1 up a wall, 2 along a ceiling, 3 down a wall.
-- Tables count from 1.
local CEILING = 2
local STEP_X, STEP_Y = { 1, 0, -1, 0 }, { 0, 1, 0, -1 }
-- How far a line bends into the hollow. Never the other way: the rock behind it would show.
local BEND = { 0.01, 0.026, 0.034, 0.026 }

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
	Thick: number,
	Plain: boolean, -- only the rock's skin: no cell that lost a corner is behind it -- how far its slab may reach into the rock without coming out on the other side
	-- Whether the rock goes on past the end, so that the slab may reach further
	MoreA: boolean,
	MoreB: boolean,
}

-- `detail` 1: long straight lines; 2: with some corners cut; 3: with more of them cut; 4: with
-- all of them cut, and bent as well. The pieces, and by
-- cell of rock (row * (columns + 2) + column): which ones the slabs do not fill, and which ones lost a corner.
function CaveRock.Edge(
	shape: Cave.Shape,
	dug: string,
	detail: number
): ({ Piece }, { [number]: boolean }, { [number]: boolean })
	local columns, rows = shape.Columns, shape.Rows
	local cx, cy = shape.Cell.X, shape.Cell.Y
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
				thick = if open[index + out[side + 1] + out[nextSide + 1]] then 0.045 else 0.1
			elseif not straight then
				local rock = index + out[side + 1]
				poke = rock
				thick = if open[rock + out[side + 1]] and open[rock - out[(side + 1) % 4 + 1]] then 0.1 else 0.15
			end
			if not straight or (detail >= 4 and hash(corner * 3.1 + side) > 0.42) then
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
			local straightThick = if thin[order] then 0.08 else 0.15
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
			local pinch = inner and turn.Thick < 0.1 -- a square end would come out in the hollow beyond
			local cut = detail >= 4
				or (detail == 3 and (pinch or roof or dice > 0.5))
				or (detail == 2 and (pinch or roof and dice > 0.45))
			local size = if cut then 0.78 + dice * 0.5 else 0
			local rock = if cut then turn.Rock else 0
			sliced[rock] = true
			local along = size * (if roof then 0.066 elseif inner then 0.03 else 0.04)
			local upright = size * (if roof then 0.062 elseif inner then 0.046 else 0.068)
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
				if dx * dx + dy * dy < 0.06 * 0.06 then
					a.X, a.Y = a.X + dx / 2, a.Y + dy / 2
					b.X, b.Y = a.X, a.Y
					bare[a.Rock], bare[b.Rock] = true, true
				end
			end
		end
		for n = 1, count do
			local before, a, b = points[(n - 2) % count + 1], points[n], points[n % count + 1]
			local dx, dy = b.X - a.X, b.Y - a.Y
			if dx * dx + dy * dy < 0.0001 then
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

local TREASURES: { [Cave.Secret]: (b: Kit.Sketch, spot: CFrame) -> () } = {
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

function CaveRock.Draw(b: Kit.Sketch, district: DistrictId, look: Look, level: number)
	local shape = Cave.Shape(district) :: Cave.Shape
	local columns, rows = shape.Columns, shape.Rows
	local cx, cy = shape.Cell.X, shape.Cell.Y
	local width, height = columns * cx, rows * cy
	local dug = if look.Dug and Cave.Valid(shape, look.Dug) then look.Dug else Cave.Start(shape)
	local kind = GolemConfig.Kinds[look.Golem or GolemConfig.Default] or GolemConfig.Kinds[GolemConfig.Default]
	local taken: { [number]: boolean } = look.Taken or {}
	local found = look.Found or ""
	local material, soft = kind.Material, kind.AccentMaterial

	local function open(column: number, row: number): boolean
		return column >= 1
			and column <= columns
			and row >= 1
			and row <= rows
			and string.byte(dug, (row - 1) * columns + column) == 49
	end
	local function x(column: number): number
		return (column - (columns + 1) / 2) * cx
	end

	-- Layers, darker and warmer the deeper they lie; they were pushed up and down here and there
	local layers = {}
	for i = 0, 5 do
		local color = kind.Stone:Lerp(STYLE.Warm, 0.34 - i * 0.05):Lerp(kind.Dark, if i % 2 == 0 then 0.42 else 0.12)
		layers[i] = color:Lerp(BLACK, 0.16 - i * 0.02)
	end
	local function layer(column: number, row: number): number
		return math.clamp((row + math.floor(hash((column - 1) // 3 + 60) * 3) - 1) // 3, 0, 5)
	end
	local night = kind.Dark:Lerp(STYLE.Night, 0.8)

	-- The back of the caves. Always there and never moved: everything else hangs on it.
	b.Key = "back"
	b:Block(width + 0.1, height + 0.1, 0.05, at(0, height / 2, BACK + 0.02), night, { Level = 1 })
	-- The heart's light on it, brighter towards the middle
	for i, wide in { 1.1, 0.84, 0.58, 0.36 } do
		b:Drum(
			wide,
			0.004,
			at(0, (rows - 1.7) * cy, BACK - 0.022 - i * 0.002, 90),
			kind.Glow,
			{ Level = if i == 2 then 2 elseif i == 3 then 3 else 4, Tag = "Lit", Transparency = 0.945 }
		)
	end
	b.Key = "bulge"
	for i = 1, if level >= 4 then 8 else 0 do
		-- Great dripstones far back in the dark, some from the roof and some from the ground
		local tall = between(i * 7, 0.22, 0.6) * height
		b:Blob(
			between(i * 7 + 1, 0.16, 0.3),
			tall * 2,
			0.1,
			at(((i * 5) % 8 / 7 - 0.5) * 1.7, if i % 2 == 0 then 0 else height, BACK + 0.03),
			night:Lerp(kind.Stone, 0.05 + hash(i) * 0.05),
			{ Level = 4 }
		)
	end

	local pieces, bare, sliced = CaveRock.Edge(shape, dug, level)

	-- Solid rock: blocks of one layer, as large as they come. Cells with a corner cut off are left to the slabs.
	local used: { [number]: boolean } = {}
	for row = 1, rows do
		for column = 1, columns do
			if open(column, row) then
				used[row * 16 + column] = true
			elseif level > 1 then
				local side = open(column - 1, row) or open(column + 1, row)
				if side and sliced[row * (columns + 2) + column] then
					used[row * 16 + column] = true
					if bare[row * (columns + 2) + column] then
						local a = if open(column - 1, row) then 0.05 else 0
						local c = if open(column + 1, row) then 0.05 else 0
						local low = if open(column, row - 1) then 0.05 else 0
						local high = if open(column, row + 1) then 0.05 else 0
						local face = CaveRock.Face((row - 0.5) * cy) + 0.006
						b.Key = "c" .. (row * 16 + column)
						b:Block(
							cx - a - c,
							cy - low - high,
							BACK - face,
							at(x(column) + (a - c) / 2, (row - 0.5) * cy + (low - high) / 2, (BACK + face) / 2),
							layers[layer(column, row)],
							{ Level = 2, Material = material }
						)
					end
				end
			end
		end
	end
	for row = 1, rows do
		for column = 1, columns do
			if used[row * 16 + column] then
				continue
			end
			local band = layer(column, row)
			local function free(c: number, r: number): boolean
				return not used[r * 16 + c] and (level == 1 or layer(c, r) == band)
			end
			local last, top = column, row
			while last < columns and free(last + 1, row) do
				last += 1
			end
			while top < rows do
				local whole = true
				for c = column, last do
					whole = whole and free(c, top + 1)
				end
				if not whole then
					break
				end
				top += 1
			end
			for r = row, top do
				for c = column, last do
					used[r * 16 + c] = true
				end
			end
			local face = CaveRock.Face((band * 3 + 1) * cy) + hash(band + 90) * 0.02
			b.Key = "r" .. (row * 16 + column)
			b:Block(
				(last - column + 1) * cx + 0.002,
				(top - row + 1) * cy + 0.002,
				BACK - face,
				at((x(column) + x(last)) / 2, (row + top - 1) / 2 * cy, (BACK + face) / 2),
				layers[band],
				{ Level = 1, Material = material }
			)
		end
	end
	if level == 1 then
		return
	end

	-- The edge of every hollow
	local soil = kind.Accent:Lerp(STYLE.Soil, 0.5)
	for _, piece in pieces do
		local dx, dy = piece.Bx - piece.Ax, piece.By - piece.Ay
		local long = math.sqrt(dx * dx + dy * dy)
		dx, dy = dx / long, dy / long
		local seed = piece.Key
		local moreA, moreB = if piece.MoreA then 0.05 else 0, if piece.MoreB then 0.05 else 0
		local shift = (moreB - moreA) / 2
		local mx, my = (piece.Ax + piece.Bx) / 2, (piece.Ay + piece.By) / 2
		local face = CaveRock.Face(my)
			- (if piece.Side < 0 then between(seed, 0.004, 0.012) else between(seed, 0.014, 0.034))
		local column, row = Cave.At(shape, piece.Cell)
		local turn = math.deg(math.atan2(dy, dx))
		local frame = at(mx, my, 0, 0, 0, turn) -- X along the edge, Y into the hollow
		local floor = dx > 0.8
		if piece.Plain and piece.Side >= 0 and not floor and (level == 2 or (level == 3 and hash(seed + 30) > 0.2)) then
			continue -- there is whole rock behind it
		end
		local color = layers[layer(column, math.clamp(row, 1, rows))]:Lerp(WHITE, between(seed + 1, 0.05, 0.11))
		if floor then
			color = color:Lerp(STYLE.Soil, 0.35)
		end
		b.Key = "e" .. seed
		b:Block(
			long + moreA + moreB,
			piece.Thick,
			BACK - face,
			frame * CFrame.new(shift, -piece.Thick / 2, (BACK + face) / 2),
			color,
			{ Level = 2, Material = material }
		)
		if level < 3 then
			continue
		end
		local free = not taken[piece.Cell]
		if floor and long > 0.07 then
			-- Moss, sand or snow has drifted in; it hangs over the brink
			if hash(seed + 2) > 0.3 then
				local deep = between(seed + 3, 0.5, 0.74)
				b:Block(
					long + 0.012,
					0.02,
					deep,
					frame * CFrame.new(0, -0.003, face - 0.012 + deep / 2),
					soil:Lerp(kind.Accent, hash(seed + 4) * 0.7),
					{ Level = if long > 0.2 then 3 else 4, Material = soft }
				)
				-- It hangs over the brink like icing
				local drops = if level < 4 then 0 elseif long > 0.2 then 3 elseif long > 0.12 then 2 else 1
				for i = 1, drops do
					local wide = math.min(between(seed + 5 + i, 0.05, 0.1), long * 0.6)
					b:Blob(
						wide,
						wide * between(seed + 20 + i, 0.45, 0.75),
						0.02,
						frame * CFrame.new(((i - 0.5) / drops - 0.5) * long, -0.01, face - 0.01),
						soil:Lerp(kind.Accent, hash(seed + 4) * 0.7),
						{ Level = 4 }
					)
				end
			end
			if free and hash(seed + 7) > 0.8 then
				-- Mushrooms that shine
				local spot = frame * CFrame.new(0, 0, face + 0.07)
				local tall = between(seed + 8, 0.035, 0.06)
				b:Drum(0.014, tall, spot * at(0, tall / 2, 0), STYLE.Stem, { Level = 4 })
				b:Blob(0.062, 0.04, 0.062, spot * at(0, tall, 0), STYLE.Shine, { Level = 3, Tag = "Lit" })
				b:Blob(
					0.036,
					0.026,
					0.036,
					spot * at(0.036, tall * 0.45, 0.02),
					STYLE.Shine,
					{ Level = 4, Tag = "Lit" }
				)
			end
		elseif dx < -0.8 and free then
			if hash(seed + 9) > 0.45 then
				-- Dripstone, pointed because only half of it shows
				local drop = between(seed + 10, 0.05, 0.1)
				local z = face + between(seed + 11, 0.04, 0.3)
				b:Blob(0.055, drop * 2, 0.055, frame * CFrame.new(long * 0.18, -0.005, z), color, { Level = 3 })
				b:Blob(0.04, drop * 1.1, 0.04, frame * CFrame.new(-long * 0.2, -0.005, z + 0.04), color, { Level = 4 })
			elseif row >= rows - 3 or hash(seed + 12) > 0.75 then
				-- A root that found the way in
				local drop = between(seed + 13, 0.09, 0.17)
				b:Blob(
					0.026,
					drop * 2,
					0.026,
					frame * at(0, 0, face + between(seed + 14, 0.05, 0.35), 0, 0, between(seed + 15, -14, 14)),
					StyleConfig.Cave.Root,
					{ Level = 3 }
				)
			end
		elseif piece.Inner and free and hash(seed + 16) > 0.84 then
			-- Pale crystals in a corner, with a touch of the heart's colour
			local spot = frame * CFrame.new(0, 0, face + 0.08)
			for i, lean in { 0, 32, -30 } do
				local tall = between(seed + 16 + i, 0.05, 0.075) * (if i == 1 then 1.5 else 1)
				b:Block(
					0.026,
					tall,
					0.026,
					spot * at(0, 0, 0, -18, 0, lean) * at(0, tall / 2, 0, 0, 45, 0),
					kind.Glow:Lerp(WHITE, if i == 1 then 0.7 else 0.55),
					{ Level = if i == 1 then 3 else 4, Tag = "Lit" }
				)
			end
		end
	end

	-- Where the rock is still whole its face has lumps and ledges, so that it never looks like a wall somebody built
	for i = 1, if level >= 3 then 20 else 0 do
		local column, row = (i * 5) % 11 + 1, (i * 7) % 12 + 1
		local reach = if i % 3 == 0 then 2 else 1
		local whole = true
		for r = row - 1, row + 1 do
			for c = column - reach, column + reach do
				whole = whole and not open(c, r)
			end
		end
		if whole then
			local seed = i * 17
			local size = between(seed, 0.2, 0.3)
			local band = layer(column, math.clamp(row, 1, rows))
			b.Key = "l" .. i
			b:Add(
				if i % 3 ~= 1 then "Ellipsoid" else "Block",
				Vector3.new(size * reach * between(seed + 1, 1.05, 1.4), size, 0.09),
				at(
					math.clamp(x(column), -0.74, 0.74),
					math.clamp((row - 0.5) * cy, 0.14, height - 0.14),
					CaveRock.Face(row * cy) + 0.028,
					between(seed + 2, -7, 7),
					between(seed + 3, -7, 7),
					between(seed + 4, -15, 15)
				),
				layers[band]:Lerp(if i % 2 == 0 then WHITE else kind.Dark, between(seed + 5, 0.03, 0.12)),
				{ Level = if i % 2 == 0 then 3 else 4, Material = material }
			)
		end
	end

	-- What else the face tells: seams between the layers, and treasure beside the hollows
	for row = 1, rows do
		local column = 1
		while level >= 3 and row % 3 == 1 and row < rows and column <= columns do
			local first = column
			local most = 3 + (column + row) % 2
			while column <= columns and column - first < most and not open(column, row) and not open(column, row + 1) do
				column += 1
			end
			local run = column - first
			if run >= 2 then
				local seed = row * 31 + first
				b.Key = "s" .. seed
				b:Block(
					run * cx - between(seed, 0, 0.09),
					between(seed + 1, 0.018, 0.036),
					0.05,
					at(
						(x(first) + x(column - 1)) / 2,
						row * cy + between(seed + 2, -0.05, 0.05),
						CaveRock.Face(row * cy) + 0.006,
						between(seed + 4, -10, 10),
						0,
						between(seed + 3, -5, 5)
					),
					layers[math.min(5, row // 3 + 1)]:Lerp(
						if hash(seed + 5) > 0.5 then WHITE else kind.Dark,
						between(seed + 6, 0.05, 0.16)
					),
					{ Level = 3, Material = material }
				)
			else
				column += 1
			end
		end
		for c = 1, columns do
			local cell = (row - 1) * columns + c
			if open(c, row) or string.byte(found, cell) == 49 then
				continue
			end
			if open(c - 1, row) or open(c + 1, row) or open(c, row - 1) or open(c, row + 1) then
				local secret = Cave.Secret(look.TownId, district, cell)
				if secret then
					b.Key = "t" .. cell
					TREASURES[secret](b, at(x(c), (row - 0.5) * cy, CaveRock.Face(row * cy) - 0.04))
				end
			end
		end
	end
end

-- Water in the lowest hollows, `depth` body units deep over the lowest dug ground.
function CaveRock.Water(b: Kit.Sketch, district: DistrictId, dug: string?, depth: number)
	local shape = Cave.Shape(district) :: Cave.Shape
	local columns, cx, cy = shape.Columns, shape.Cell.X, shape.Cell.Y
	local cells = if dug and Cave.Valid(shape, dug) then dug else Cave.Start(shape)
	b.Key = "root"
	b:Block(0.05, 0.05, 0.05, at(0, 0, 0), StyleConfig.Land.Water, { Level = 1, Transparency = 1 })
	local lowest = ((string.find(cells, "1", 1, true) or 1) - 1) // columns
	if depth <= 0 then
		return
	end
	local surface = lowest * cy + depth
	local top = math.min(shape.Rows, math.ceil(surface / cy))
	local function open(column: number, row: number): boolean
		return Cave.IsOpen(shape, cells, column, row)
	end
	-- As few blocks as fit, for where two of them touch the seam shows through the water
	local used: { [number]: boolean } = {}
	for row = lowest + 1, top do
		for column = 1, columns do
			if used[row * 16 + column] or not open(column, row) then
				continue
			end
			local last = column
			while last < columns and open(last + 1, row) and not used[row * 16 + last + 1] do
				last += 1
			end
			local high = row
			while high < top do
				local same = not open(column - 1, high + 1) and not open(last + 1, high + 1)
				for c = column, last do
					same = same and open(c, high + 1)
				end
				if not same then
					break
				end
				high += 1
			end
			for r = row, high do
				for c = column, last do
					used[r * 16 + c] = true
				end
			end
			local ground = (row - 1) * cy
			local tall = math.min(surface, high * cy) - ground
			local face = CaveRock.Face(ground) + 0.012
			b.Key = "w" .. (row * 16 + column)
			b:Block(
				(last - column + 1) * cx,
				tall,
				BACK - face,
				at(((column + last) / 2 - (columns + 1) / 2) * cx, ground + tall / 2, (BACK + face) / 2),
				StyleConfig.Land.Water,
				{ Level = 1, Tag = "Water", Transparency = 0.42 }
			)
		end
	end
end

-- Where a feast belongs: the middle of the roomiest hollow's ground, how wide it is, and how high the hollow over it.
function CaveRock.Hall(district: DistrictId, dug: string?): (Vector3, number, number)
	local shape = Cave.Shape(district) :: Cave.Shape
	local columns, cx, cy = shape.Columns, shape.Cell.X, shape.Cell.Y
	local cells = if dug and Cave.Valid(shape, dug) then dug else Cave.Start(shape)
	local best, spot, width, room = 0, Vector3.zero, 0, 0
	for row = 1, shape.Rows do
		for first = 1, columns do
			local high = shape.Rows
			for last = first, columns do
				if not Cave.IsOpen(shape, cells, last, row) or Cave.IsOpen(shape, cells, last, row - 1) then
					break
				end
				local top = row
				while Cave.IsOpen(shape, cells, last, top + 1) do
					top += 1
				end
				high = math.min(high, top - row + 1)
				local run = last - first + 1
				local score = math.min(run, 6) * math.min(high, 4) + run * 0.1
				if score > best then
					best, width, room = score, run, high
					spot = Vector3.new(((first + last) / 2 - (columns + 1) / 2) * cx, (row - 1) * cy, 0)
				end
			end
		end
	end
	return spot, width * cx, room * cy
end

-- A place on a ceiling where a drop may let go, and how far it falls; nil if the dice picked a cell without one.
function CaveRock.Drip(district: DistrictId, dug: string?, dice: number): (Vector3?, number)
	local shape = Cave.Shape(district) :: Cave.Shape
	local cells = if dug and Cave.Valid(shape, dug) then dug else Cave.Start(shape)
	local cell = math.floor(dice * shape.Columns * shape.Rows) + 1
	local column, row = Cave.At(shape, cell)
	if not Cave.IsOpen(shape, cells, column, row) or Cave.IsOpen(shape, cells, column, row + 1) then
		return nil, 0
	end
	local low = row
	while Cave.IsOpen(shape, cells, column, low - 1) do
		low -= 1
	end
	local top = row * shape.Cell.Y - 0.05
	local z = CaveRock.Face(top) + 0.08 + hash(cell) * 0.1
	return Vector3.new((column - (shape.Columns + 1) / 2) * shape.Cell.X, top, z), top - (low - 1) * shape.Cell.Y
end

return table.freeze(CaveRock)
