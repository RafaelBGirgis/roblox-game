--!strict
-- The caves in chest, arms, legs and skull: rock with the hollows the player dug in it.
--
-- Body units around the grid's Center, the way out is towards -Z. A cave that opens to the back is drawn mirrored and turned
-- round by whoever builds it (CaveLand.Turn). The cells are small, so the rock is calm: large plain blocks, arched
-- ceilings (one wedge in every upper corner of a hollow, as long as the steps there allow), and a warm trodden strip on every
-- floor. The wall behind the rooms is warm and light, so that a cave can be read from far away. Rooms are shallow,
-- or the rock over and under them would hide them from a camera that looks down.
--
-- Every shape has a key that stays the same as long as its spot in the rock does, so that digging one cell changes a
-- handful of parts and leaves all others alone (Kit.Redraw); Land.Again keeps what has not changed from being drawn anew.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GolemConfig = require(Shared.Config.GolemConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local InnerStyle = require(Shared.Config.InnerStyle)
local LandStyle = require(Shared.Config.LandStyle)
local StyleConfig = require(Shared.Config.StyleConfig)

local InnerLand = require(script.Parent.InnerLand)
local Kit = require(script.Parent.Parent.Town.Kit)
local Land = require(script.Parent.Land)

type GridId = GridConfig.GridId
type View = Land.View

local CaveLand = {}

local at, hash, between = Kit.At, Kit.Hash, Land.Between
local CELL = GridConfig.Cell
local STYLE = StyleConfig.Cave
local ROCK = LandStyle.Rock
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local ON: Kit.Options = table.freeze({ Level = 1 }) :: any
local LIT: Kit.Options = table.freeze({ Level = 1, Tag = "Lit" }) :: any

type Shape = { Low: number, High: number, Back: number, Height: number }
-- Where the rock's face is at the bottom and at the top, and what the rock ends at far behind. The face leans.
local shapes: { [GridId]: Shape } = {}
for id, grid in GridConfig.Grids do
	if grid.Kind == "Cave" then
		local half = grid.Depth / 2
		local low = math.max(ROCK.Face, 0.03 - half)
		shapes[id] = {
			Low = low,
			High = low + ROCK.Lean,
			Back = if id == "Chest" then 0.36 else half - 0.04,
			Height = grid.Rows * CELL,
		}
	end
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
	local shape = shapes[id]
	local floor = Grid.Place(id, cell)
	local center = GridConfig.Grids[id].Center
	local height = floor.Y - center.Y + CELL / 2
	local out = if GridConfig.Grids[id].Faces == "Back" then -1 else 1
	return Vector3.new(floor.X, center.Y + height, center.Z + faceAt(shape, height) * out)
end

-- What lies in the rock, in one or two parts a cell large
local TREASURES: { [string]: (b: Kit.Sketch, spot: CFrame, more: boolean) -> () } = {
	Ore = function(b, spot, more)
		local gold = STYLE.Treasure.Ore
		b:Block(0.03, 0.025, 0.03, spot * at(-0.006, 0.004, 0, 20, 30, 25), gold, LIT)
		if more then
			b:Block(0.018, 0.018, 0.026, spot * at(0.014, -0.01, 0, 40, 10, 50), gold:Lerp(WHITE, 0.35), LIT)
		end
	end,
	-- A drop
	Spring = function(b, spot, more)
		local water = STYLE.Treasure.Spring
		b:Blob(0.024, 0.034, 0.024, spot, water, LIT)
		if more then
			b:Blob(0.042, 0.012, 0.016, spot * at(0, -0.018, 0.002), water:Lerp(BLACK, 0.3), ON)
		end
	end,
	-- The end of an old log
	Timber = function(b, spot, more)
		local wood = STYLE.Treasure.Timber
		b:Drum(0.04, 0.034, spot * at(0, 0, 0, 90), wood, ON)
		if more then
			b:Drum(0.018, 0.04, spot * at(0.002, 0.001, 0, 90), wood:Lerp(BLACK, 0.35), ON)
		end
	end,
	Crystal = function(b, spot, more)
		local violet = STYLE.Treasure.Crystal
		b:Block(0.016, 0.046, 0.02, spot * at(0, 0.002, 0, -14, 45, -8), violet, LIT)
		if more then
			b:Block(0.013, 0.032, 0.016, spot * at(0.014, -0.006, 0, -10, 45, -34), violet:Lerp(WHITE, 0.3), LIT)
		end
	end,
	-- A snail shell from before there were golems
	Fossil = function(b, spot, more)
		local bone = STYLE.Treasure.Fossil
		b:Drum(0.04, 0.026, spot * at(0, 0, 0, 90), bone, ON)
		if more then
			b:Drum(0.022, 0.032, spot * at(-0.002, 0.002, 0, 90), bone:Lerp(BLACK, 0.4), ON)
		end
	end,
}

-- The ring of stone round the opening of a limb, in place of the stones that have drawn back
local function frame(b: Kit.Sketch, view: View, kind: GolemConfig.Kind, level: number)
	local shell = GridConfig.Shells[view.Id]
	if shell == nil or view.Sculpted then
		return -- a sculpted body has its rock around the cave already
	end
	local grid = GridConfig.Grids[view.Id]
	-- The box of stone, in the space the cave is drawn in
	local low, top = shell.Low - grid.Center, shell.High - grid.Center
	local turned = grid.Faces == "Back"
	local ring = {
		Side = (top.X - low.X) / 2,
		Low = low.Y,
		High = top.Y,
		Front = if turned then -top.Z else low.Z,
		Rear = if turned then -low.Z else top.Z,
	}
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
		0.06,
		at(0, (ring.High + ring.Low) / 2, ring.Rear - 0.031),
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
				front + 0.03,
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
				0.08,
				0.16,
				at((i - 2) * half * 0.8, ring.High - 0.01, front + 0.08, 0, 0, between(seed + i, -8, 8)),
				kind.Accent,
				{ Level = 1, Material = kind.AccentMaterial }
			)
		end
	end
end

-- Reading ------------------------------------------------------------------------------------------------------------

-- The cells as somebody sees them who looks into the opening: row * (columns + 2) + column → 1 dug, 2 with a floor
local function reading(view: View): ({ [number]: number }, number)
	local grid = GridConfig.Grids[view.Id]
	local columns, rows = grid.Columns, grid.Rows
	local wide = columns + 2
	local open: { [number]: number } = table.create(wide * (rows + 2), 0)
	local mirrored = grid.Faces == "Back"
	for row = 1, rows do
		local base = (row - 1) * columns
		for column = 1, columns do
			local letter = string.byte(view.Cells, base + (if mirrored then columns + 1 - column else column))
			open[row * wide + column] = letter - 48
		end
	end
	return open, wide
end

-- Drawing ------------------------------------------------------------------------------------------------------------

-- The same from near by: a boulder that looks out of the corner, half in the rock
local ROCKS: { Kit.Shape } = { "Rock1", "Rock2", "Rock3", "Rock4", "Rock5", "Rock6" }
local function vault(
	b: Kit.Sketch,
	x: number,
	y: number,
	side: number,
	roof: number, -- 1 at the ceiling, -1 on the floor
	along: number,
	up: number,
	front: number,
	back: number,
	color: Color3,
	options: Kit.Options?,
	seed: number
)
	local out = InnerStyle.VaultOut
	b:Add(
		ROCKS[seed % #ROCKS + 1],
		Vector3.new(along * 2 * out, up * 2 * out, back - front),
		at(x, y, (front + back) / 2, 0, 0, side * roof * between(seed, 4, 16)),
		color:Lerp(if seed % 2 == 0 then WHITE else BLACK, between(seed + 3, 0, 0.1)),
		options
	)
end

-- Rock in a corner of a hollow: `along` and `up` are its legs, `x`, `y` the corner itself; the rock is on the side `side`
-- (-1 or 1) and below, or above for a ceiling.
local function corner(
	b: Kit.Sketch,
	x: number,
	y: number,
	side: number,
	ceiling: boolean,
	along: number,
	up: number,
	front: number,
	back: number,
	color: Color3,
	options: Kit.Options
)
	local place = CFrame.new(x - side * along / 2, y + (if ceiling then -up else up) / 2, (front + back) / 2)
		* CFrame.Angles(0, side * math.pi / 2, 0)
	b:Wedge(back - front, up, along, if ceiling then place * CFrame.Angles(0, 0, math.pi) else place, color, options)
end

-- Draws in the space of CaveLand.Turn.
function CaveLand.Draw(b: Kit.Sketch, view: View, level: number, memo: Land.Memo?)
	local grid = GridConfig.Grids[view.Id]
	local columns, rows = grid.Columns, grid.Rows
	local shape = shapes[view.Id]
	local width, height = columns * CELL, rows * CELL
	local kind = GolemConfig.Kinds[view.Golem or GolemConfig.Default] or GolemConfig.Kinds[GolemConfig.Default]
	local stone: Kit.Options = { Level = 1, Material = kind.Material }
	local back = shape.Back
	local wall = math.min(ROCK.Wall, back - 0.02) -- behind the rooms
	local mirrored = grid.Faces == "Back"
	local open, wide = reading(view)
	local function real(column: number, row: number): number
		return (row - 1) * columns + (if mirrored then columns + 1 - column else column)
	end
	local function x(column: number): number
		return (column - (columns + 1) / 2) * CELL
	end
	local function again(key: string, sign: string): boolean
		return Land.Again(b, memo, key, sign)
	end

	-- Broad layers, a little darker and warmer the deeper they lie
	local bands = math.max(1, math.ceil(rows / ROCK.Band))
	local layers: { Color3 } = {}
	for i = 1, bands do
		local color = kind.Stone:Lerp(kind.Dark, ROCK.Dark):Lerp(STYLE.Warm, 0.3 - 0.2 * i / bands)
		layers[i] = color:Lerp(BLACK, (if i % 2 == 0 then 0.03 else 0.1) + 0.05 * (1 - i / bands))
	end
	local function layer(row: number): Color3
		return layers[math.clamp((row - 1) // ROCK.Band + 1, 1, bands)]
	end

	-- The dark behind it all. Always there and never moved: everything else hangs on it.
	if not again("root", "") then
		b:Block(width + 0.05, height + 0.05, 0.05, at(0, height / 2, back + 0.02), kind.Dark:Lerp(STYLE.Night, 0.8), ON)
	end
	-- The wall behind the rooms is warm and plain. It takes light and shadow: one that shines by itself is a flat orange
	-- sheet with no depth, and people vanish in front of it. Round the heart it stands open.
	local glow = ROCK.Glow:Lerp(kind.Glow, 0.08)
	local plain = if level <= 1 then wall else math.min(wall + InnerStyle.WallSunk, back - 0.013)
	if not again("wall", "") then
		if view.Id == "Chest" then
			local heart = GridConfig.Heart
			local left, right = (heart.Left - 2 - columns / 2) * CELL, (heart.Right + 1 - columns / 2) * CELL
			local low, high = (heart.Bottom - 2) * CELL, (heart.Top + 1) * CELL
			b:Block(left + width / 2, height, 0.01, at((left - width / 2) / 2, height / 2, plain), glow, ON)
			b:Block(width / 2 - right, height, 0.01, at((right + width / 2) / 2, height / 2, plain), glow, ON)
			b:Block(right - left, low, 0.01, at((left + right) / 2, low / 2, plain), glow, ON)
			b:Block(right - left, height - high, 0.01, at((left + right) / 2, (height + high) / 2, plain), glow, ON)
			-- Its own light on the rock behind it
			b:Block(
				right - left + 0.3, -- on behind the rock, for whoever looks in from the side
				high - low + 0.3,
				0.01,
				at((left + right) / 2, (low + high) / 2, back - 0.012),
				ROCK.HeartWall:Lerp(kind.Glow, 0.1),
				ON
			)
		else
			b:Block(width, height, 0.01, at(0, height / 2, plain), glow, ON)
		end
	end
	if not again("ring", "") then
		frame(b, view, kind, level)
	end
	Land.Breathe(memo, 30)

	-- Solid rock in blocks as large as they come
	local kinds: { [number]: number } = {}
	for row = 1, rows do
		local band = if level <= 1 then 1 else (row - 1) // ROCK.Band + 1
		for column = 1, columns do
			if open[row * wide + column] == 0 then
				kinds[(row - 1) * columns + column] = band * 4
					+ (if level <= 1 then InnerLand.Layer(view.Id, column, row) else 0)
			end
		end
	end
	Land.Breathe(memo, 30)
	for _, rect in Land.Rects(columns, rows, nil, kinds) do
		local band, depth = rect.Kind // 4, rect.Kind % 4
		if again(`r{rect.R1 * wide + rect.C1}`, `{rect.C2}.{rect.R2}`) then
			continue
		end
		-- From near by the boulders of InnerLand are the face, and this is the dark between them
		local front = faceAt(shape, (if level <= 1 then rows / 2 else (band - 0.5) * ROCK.Band) * CELL)
			+ (if level <= 1 then 0 else InnerStyle.Sunk)
		b:Block(
			(rect.C2 - rect.C1 + 1) * CELL + 0.001,
			(rect.R2 - rect.R1 + 1) * CELL + 0.001,
			back - front,
			at((x(rect.C1) + x(rect.C2)) / 2, (rect.R1 + rect.R2 - 1) / 2 * CELL, (back + front) / 2),
			if level <= 1
				then InnerLand.Ground(view.Id, depth, layer((rect.R1 + rect.R2) // 2))
				else layers[band]:Lerp(BLACK, InnerStyle.Crevice),
			stone
		)
	end
	Land.Breathe(memo, 60)

	-- Floors of planks. They stand on posts, or on the rock itself.
	local wood, beam = LandStyle.Colors.Plank, LandStyle.Colors.Beam
	for row = 1, rows do
		local first = 0
		for column = 1, columns + 1 do
			if open[row * wide + column] == 2 and column <= columns then
				first = if first == 0 then column else first
				continue
			elseif first == 0 then
				continue
			end
			local a, z = first, column - 1
			first = 0
			-- How far down it is below every fourth cell
			local posts: { number } = {}
			local sign = tostring(z)
			for c = a, z do
				if c == a or c == z or (c - a) % 5 == 0 and z - c > 2 then
					local deep = 0
					while deep < 14 and open[(row - 1 - deep) * wide + c] ~= 0 and row - 1 - deep >= 1 do
						deep += 1
						if open[(row - deep) * wide + c] == 2 then
							break -- the floor below
						end
					end
					table.insert(posts, c)
					table.insert(posts, deep)
					sign ..= `.{deep}`
				end
			end
			if again(`p{row * wide + a}`, sign) then
				continue
			end
			local long, middle, y = (z - a + 1) * CELL, (x(a) + x(z)) / 2, (row - 1) * CELL
			local front = faceAt(shape, y)
			local hangs = false
			for i = 2, #posts, 2 do
				hangs = hangs or posts[i] > 0
			end
			b:Block(long, 0.012, wall - front, at(middle, y - 0.004, (front + wall) / 2), wood, ON)
			if level < 2 then
				continue
			end
			if hangs then
				b:Block(long + 0.004, 0.018, 0.018, at(middle, y - 0.012, front + 0.004), beam, ON)
			end
			for i = 1, #posts, 2 do
				local c, deep = posts[i], posts[i + 1] * CELL
				if deep > 0 then
					local side = if c == a then -1 elseif c == z then 1 else 0
					b:Block(
						0.013,
						deep,
						0.013,
						at(x(c) + side * (CELL / 2 - 0.007), y - deep / 2 - 0.008, front + 0.016),
						beam,
						ON
					)
				end
			end
			if level >= 4 then
				-- Gaps between the planks
				for i = 1, (z - a + 1) // 3 do
					b:Block(
						0.003,
						0.013,
						wall - front - 0.02,
						at(middle - long / 2 + i * 3 * CELL, y - 0.0035, (front + wall) / 2),
						beam,
						ON
					)
				end
			end
		end
	end
	InnerLand.Draw(b, {
		View = view,
		Level = level,
		Memo = memo,
		Kind = kind,
		Wall = wall,
		WallColor = glow,
		Face = function(y: number): number
			return faceAt(shape, y)
		end,
	}, function(column: number, row: number): boolean
		return (open[row * wide + column] or 0) ~= 0
	end)
	if level < 2 then
		return
	end
	Land.Breathe(memo, 40)

	-- Trodden earth on the floors of rock, the mark by which a room is seen from afar
	local earth =
		kind.Accent:Lerp(LandStyle.Colors.CaveFloor, 0.86):Lerp(BLACK, if level >= 2 then InnerStyle.FloorDark else 0)
	for row = 1, rows do
		local first = 0
		for column = 1, columns + 1 do
			local index = row * wide + column
			if column <= columns and open[index] == 1 and open[index - wide] == 0 then
				first = if first == 0 then column else first
				continue
			elseif first == 0 then
				continue
			end
			local a, z = first, column - 1
			first = 0
			local long = (z - a + 1) * CELL
			local free = z - a >= 5
			for c = a + 1, z - 1 do
				free = free and view.Taken[real(c, row)] == nil
			end
			if (z == a and level < 4) or again(`e{row * wide + a}`, `{z}{free}`) then
				continue
			end
			local seed = row * wide + a
			local y = (row - 1) * CELL
			local front = faceAt(shape, y) + (if level <= 1 then -0.007 else InnerStyle.FloorBack)
			local middle = (x(a) + x(z)) / 2
			b:Block(long, 0.012, wall - front, at(middle, y - 0.004, (front + wall) / 2), earth, ON)
			if level >= 4 and free and hash(seed + 7) > 0.45 then
				-- Mushrooms that shine, where nobody has built yet
				local spot = at(middle + long * (hash(seed + 6) - 0.5) * 0.5, y, wall - 0.05)
				b:Drum(0.009, 0.034, spot * at(0, 0.017, 0), STYLE.Stem, ON)
				b:Blob(0.036, 0.024, 0.036, spot * at(0, 0.034, 0), STYLE.Shine, LIT)
				b:Blob(0.02, 0.014, 0.02, spot * at(0.022, 0.014, 0.01), STYLE.Shine, LIT)
			end
		end
	end
	Land.Breathe(memo, 40)

	-- How far the hollow's edge runs on straight from a cell, and whether it ends at a corner of rock (and not in one of
	-- the hollow)
	local function run(index: number, step: number, outward: number, most: number): (number, boolean)
		local long = 1
		while long < most do
			local ahead = index + step * long
			if open[ahead] == 0 then
				return long, false
			elseif open[ahead + outward] ~= 0 then
				return long, true
			end
			long += 1
		end
		return long, true
	end
	-- Arches: the upper corners of every hollow, from step to step, so that a crooked roof becomes a vault
	for row = 1, rows do
		for column = 1, columns do
			local index = row * wide + column
			if open[index] == 0 then
				continue
			end
			local roof, ground = open[index + wide] == 0, open[index] == 1 and open[index - wide] == 0
			if not roof and not (ground and level >= 4) then
				continue
			end
			for side = -1, 1, 2 do
				if open[index + side] ~= 0 then
					continue
				end
				local color = layer(row)
				local edge, front = x(column) + side * CELL / 2, faceAt(shape, row * CELL) + InnerStyle.ArchBack
				if roof then
					local along, loose = run(index, -side, wide, ROCK.ArchAlong * 2)
					local up, free = run(index, -wide, side, ROCK.ArchUp * 2)
					local a = math.min(if loose then along else along / 2, ROCK.ArchAlong)
					local u = math.min(if free then up else up / 2, ROCK.ArchUp)
					-- Never through a house
					for i = 0, math.ceil(a) - 1 do
						for j = 0, math.ceil(u * (1 - i / a)) - 1 do
							if row - j >= 1 and view.Taken[real(column - side * i, row - j)] then
								a, u = math.min(a, if j == 0 then i + 0.3 else a), math.min(u, j + 0.3)
								break
							end
						end
					end
					if not again(`a{index * 2 + side}`, `{a}.{u}`) then
						if level >= 2 then
							vault(b, edge, row * CELL, side, 1, a * CELL, u * CELL, front, wall, color, stone, index)
						else
							corner(b, edge, row * CELL, side, true, a * CELL, u * CELL, front, wall, color, stone)
						end
					end
				end
				if ground and level >= 4 and not again(`g{index * 2 + side}`, "") then
					vault(b, edge, (row - 1) * CELL, side, -1, 0.4 * CELL, 0.5 * CELL, front, wall, color, stone, index)
				end
			end
		end
	end
	Land.Breathe(memo, 60)

	-- Treasure beside the hollows
	local secrets = Land.Secrets(view.TownId, view.Id)
	for cell, secret in secrets do
		local row = (cell - 1) // columns + 1
		local column = (cell - 1) % columns + 1
		column = if mirrored then columns + 1 - column else column
		local index = row * wide + column
		if
			open[index] == 0
			and string.byte(view.Found, cell) ~= 49
			and (open[index - 1] ~= 0 or open[index + 1] ~= 0 or open[index - wide] ~= 0 or open[index + wide] ~= 0)
			and column > 1
			and column < columns
			and row > 1
			and not again(`t{cell}`, "")
		then
			TREASURES[secret](b, at(x(column), (row - 0.5) * CELL, faceAt(shape, row * CELL) - 0.006), level >= 4)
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
		if mirrored then
			column = columns + 1 - column
		end
		if column == 0 or column > columns or open[row * wide + column] == 0 or again(`u{row * wide + column}`, "") then
			continue
		end
		local z = wall - 0.012
		b:Drum(CELL * 0.96, 0.016, at(x(column), (row - 0.5) * CELL, z, 90), kind.Accent:Lerp(BLACK, 0.3), ON)
		b:Drum(CELL * 0.7, 0.018, at(x(column), (row - 0.5) * CELL, z - 0.002, 90), LandStyle.Colors.Hole, ON)
		if level >= 3 then
			b:Ball(0.016, at(x(column) + CELL * 0.42, (row - 0.16) * CELL, z - 0.02), kind.Glow, LIT)
		end
	end
end

-- What is to be dug -----------------------------------------------------------------------------------------------------

-- Chalk on the rock around the cells that are marked. Never more than `most` parts, and one for the root, however ragged the
-- marks are.
function CaveLand.Marks(b: Kit.Sketch, view: View, marks: { [number]: boolean }, most: number)
	local grid = GridConfig.Grids[view.Id]
	local columns, rows = grid.Columns, grid.Rows
	local shape = shapes[view.Id]
	local mirrored = grid.Faces == "Back"
	b.Key = "root"
	b:Block(0.02, 0.02, 0.02, at(0, 0, shape.Back), BLACK, { Level = 1, Transparency = 1 })
	local cells: { [number]: number } = {}
	for cell in marks do
		local row, column = (cell - 1) // columns, (cell - 1) % columns + 1
		cells[row * columns + (if mirrored then columns + 1 - column else column)] = 1
	end
	local function x(column: number): number
		return (column - (columns + 1) / 2) * CELL
	end
	local function has(column: number, row: number): boolean
		return column >= 1 and column <= columns and cells[(row - 1) * columns + column] == 1
	end
	local chalk = LandStyle.Colors.Chalk
	if next(cells) then
		local rects = Land.Rects(columns, rows, nil, cells)
		table.sort(rects, function(p: Land.Rect, q: Land.Rect): boolean
			return (p.C2 - p.C1 + 1) * (p.R2 - p.R1 + 1) > (q.C2 - q.C1 + 1) * (q.R2 - q.R1 + 1)
		end)
		local edges = Land.Edge(columns, rows, has, function()
			return true
		end, 0)
		-- Lines while there are few enough of them; the rest of the area is only tinted
		local lined = #edges + math.min(#rects, 4) <= most
		for index, rect in rects do
			if index > (if lined then most - #edges else most) then
				break
			end
			local w, h = (rect.C2 - rect.C1 + 1) * CELL, (rect.R2 - rect.R1 + 1) * CELL
			local y = (rect.R1 + rect.R2 - 1) / 2 * CELL
			b.Key = `m{rect.R1 * columns + rect.C1}`
			b:Block(
				w,
				h,
				0.004,
				at((x(rect.C1) + x(rect.C2)) / 2, y, faceAt(shape, y) - 0.012),
				chalk,
				{ Level = 1, Transparency = 0.72 }
			)
		end
		for _, edge in if lined then edges else {} do
			local alongX = edge.Side % 2 == 1
			local long = (edge.B - edge.A + 1) * CELL + 0.006
			local middle = (edge.A + edge.B) / 2
			local px = if alongX then x(1) + (middle - 1) * CELL else x(edge.Line) + Land.OutX[edge.Side] * CELL / 2
			local py = if alongX then (edge.Line - 0.5 + Land.OutZ[edge.Side] / 2) * CELL else (middle - 0.5) * CELL
			local seed = edge.Side * 7 + edge.Line * 31 + edge.A
			b.Key = `c{edge.Side}.{edge.Line}.{edge.A}`
			-- By hand: never quite straight
			b:Block(
				if alongX then long else 0.008,
				if alongX then 0.008 else long,
				0.006,
				at(px, py, faceAt(shape, py) - 0.014, 0, 0, between(seed, -0.4, 0.4) / math.max(1, long * 4)),
				chalk,
				LIT
			)
		end
	end
end

-- The cell they are digging breaks up bit by bit: `step` 0..3.
function CaveLand.Digging(b: Kit.Sketch, id: GridId, cell: number, step: number)
	local grid = GridConfig.Grids[id]
	local shape = shapes[id]
	b.Key = "root"
	b:Block(0.02, 0.02, 0.02, at(0, 0, shape.Back), BLACK, { Level = 1, Transparency = 1 })
	local row, column = (cell - 1) // grid.Columns + 1, (cell - 1) % grid.Columns + 1
	column = if grid.Faces == "Back" then grid.Columns + 1 - column else column
	local y = (row - 0.5) * CELL
	local spot = CFrame.new((column - (grid.Columns + 1) / 2) * CELL, y, faceAt(shape, y) - 0.01)
	b.Key = "dig"
	-- A hole that grows, and what has fallen out of it
	local size = CELL * (0.3 + step * 0.17)
	b:Block(size, size * 0.9, 0.012, spot * at(0, 0, -0.002, 0, 0, 20 + step * 25), LandStyle.Colors.Hole, ON)
	b:Block(size * 0.8, size, 0.014, spot * at(0, 0, -0.003, 0, 0, -15 - step * 10), LandStyle.Colors.Hole, ON)
	for i = 1, step do
		b:Block(
			0.012,
			0.01,
			0.012,
			spot * at((i - 2) * 0.014, -CELL * 0.45, -0.012 - i % 2 * 0.006, i * 40, i * 70, 0),
			LandStyle.Colors.Rubble,
			ON
		)
	end
end

-- Water in the lowest hollows, `depth` body units deep over the lowest dug ground.
function CaveLand.Flood(b: Kit.Sketch, view: View, depth: number)
	local grid = GridConfig.Grids[view.Id]
	local columns, rows = grid.Columns, grid.Rows
	local shape = shapes[view.Id]
	b.Key = "root"
	b:Block(0.05, 0.05, 0.05, at(0, 0, 0), StyleConfig.Land.Water, { Level = 1, Transparency = 1 })
	local first = string.find(view.Cells, "[12]")
	if depth <= 0 or first == nil then
		return
	end
	local lowest = (first - 1) // columns
	local surface = lowest * CELL + depth
	local top = math.min(rows, math.ceil(surface / CELL))
	local open, wide = reading(view)
	local rects = Land.Rects(columns, top, function(column: number, row: number): boolean
		return open[row * wide + column] ~= 0
	end)
	for _, rect in rects do
		local ground = (rect.R1 - 1) * CELL
		local tall = math.min(surface, rect.R2 * CELL) - ground
		local front = faceAt(shape, ground) + 0.008
		b.Key = `w{rect.R1 * wide + rect.C1}`
		b:Block(
			(rect.C2 - rect.C1 + 1) * CELL,
			tall,
			math.min(ROCK.Wall, shape.Back) - front,
			at(
				((rect.C1 + rect.C2) / 2 - (columns + 1) / 2) * CELL,
				ground + tall / 2,
				(math.min(ROCK.Wall, shape.Back) + front) / 2
			),
			StyleConfig.Land.Water,
			{ Level = 1, Tag = "Water", Transparency = 0.42 }
		)
	end
end

return table.freeze(CaveLand)
