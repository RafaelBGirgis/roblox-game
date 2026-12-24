--!strict
-- The land on the body: mossy ground on crumbling earth and rock, wrapped down over the body so that it grows out of
-- the giant instead of floating on him. Also knows where the streets run (`Deck.Street`), for the tiny people.
--
-- Drawn in body units around the middle of the district's ground, which is level at Y = 0 (each shelf, on the back).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local DistrictConfig = require(Shared.Config.DistrictConfig)
local StyleConfig = require(Shared.Config.StyleConfig)
local Types = require(Shared.Types)

local Hollow = require(script.Parent.Hollow)
local Kit = require(script.Parent.Kit)

type DistrictId = Types.DistrictId

export type Street = {
	Points: { Vector3 }, -- the line people walk along, relative to the ground's middle
	Closed: boolean,
	Length: number,
}

local Deck = {}

local at = Kit.At
local LAND = StyleConfig.Land
local GROUND = 0.07 -- thickness of the grass

local function hash(seed: number): number
	return Kit.Hash(seed)
end

local function between(seed: number, low: number, high: number): number
	return low + hash(seed) * (high - low)
end

-- What each detail is worth, see Kit.Level
local L1: Kit.Options = { Level = 1 }
local L2: Kit.Options = { Level = 2 }
local L3: Kit.Options = { Level = 3 }
local L4: Kit.Options = { Level = 4 }

local function from(level: number): Kit.Options
	return { Level = level }
end

-- A slab with rounded corners: 2 crossed blocks (`level`, `cross`) and 4 corner drums (`corners`)
local function slab(
	b: Kit.Sketch,
	center: Vector3,
	width: number,
	depth: number,
	radius: number,
	thick: number,
	color: Color3,
	level: number,
	cross: number,
	corners: number
)
	local place = CFrame.new(center - Vector3.new(0, thick / 2, 0))
	b:Block(width, thick, depth - radius * 2, place, color, from(level))
	b:Block(width - radius * 2, thick, depth, place, color, from(cross))
	for i = 0, 3 do
		local sx = if i % 2 == 0 then -1 else 1
		local sz = if i < 2 then -1 else 1
		b:Drum(
			radius * 2,
			thick,
			place * CFrame.new(sx * (width / 2 - radius), 0, sz * (depth / 2 - radius)),
			color,
			from(corners)
		)
	end
end

-- A slab that grows out of a wall: only the 2 corners at its rim are round
local function shelf(
	b: Kit.Sketch,
	top: number,
	inner: number,
	rim: number,
	width: number,
	radius: number,
	thick: number,
	color: Color3,
	level: number,
	edge: number,
	corners: number
)
	local y = top - thick / 2
	b:Block(width, thick, rim - radius - inner, at(0, y, (rim - radius + inner) / 2), color, from(level))
	b:Block(width - radius * 2, thick, radius + 0.02, at(0, y, rim - radius / 2 - 0.01), color, from(edge))
	for _, side in { -1, 1 } do
		b:Drum(radius * 2, thick, at(side * (width / 2 - radius), y, rim - radius), color, from(corners))
	end
end

local function boulder(b: Kit.Sketch, place: Vector3, size: number, seed: number, color: Color3, options: Kit.Options)
	b:Block(
		size * between(seed, 0.9, 1.35),
		size * between(seed + 1, 0.75, 1.1),
		size * between(seed + 2, 0.8, 1.1),
		CFrame.new(place)
			* CFrame.Angles(between(seed + 3, -0.3, 0.3), between(seed + 4, -1.5, 1.5), between(seed + 5, -0.3, 0.3)),
		color,
		options
	)
end

local EARTHS = { LAND.Earth, LAND.EarthDark, LAND.Rock, LAND.Earth, LAND.RockDark }

-- A strand of moss
local function vine(b: Kit.Sketch, top: Vector3, length: number, seed: number, options: Kit.Options)
	local color = if hash(seed) > 0.5 then LAND.Moss else LAND.MossDark
	local hang = CFrame.new(top) * at(0, 0, 0, 0, 0, between(seed + 1, -6, 6))
	b:Blob(0.085, length * 1.3, 0.08, hang * at(0, -length * 0.45, 0), color, options)
end

-- Moss that has run over the rim, like icing: a wide, flat scallop set into the lip
local function drip(b: Kit.Sketch, place: Vector3, outward: Vector3, width: number, seed: number, options: Kit.Options)
	local face = CFrame.Angles(0, math.atan2(-outward.X, -outward.Z), 0)
	b:Blob(
		width,
		width * between(seed, 0.6, 0.95),
		0.13,
		CFrame.new(place - outward * 0.035 - Vector3.new(0, width * 0.16, 0)) * face,
		if hash(seed + 1) > 0.25 then LAND.Moss else LAND.Moss:Lerp(LAND.MossDark, 0.5),
		options
	)
end

local function tuft(b: Kit.Sketch, place: Vector3, seed: number)
	b:Block(0.03, between(seed, 0.06, 0.09), 0.018, CFrame.new(place) * at(0, 0.03, 0, 14, seed * 50, -10), LAND.Leaf)
end

local function flower(b: Kit.Sketch, place: Vector3, seed: number)
	local colors = LAND.Flowers
	b:Ball(0.04, CFrame.new(place + Vector3.new(0, 0.022, 0)), colors[math.floor(hash(seed) * #colors) % #colors + 1])
end

local function fence(b: Kit.Sketch, start: Vector3, stop: Vector3, posts: number)
	local span = stop - start
	local face = CFrame.lookAt(start, stop)
	for i = 0, posts - 1 do
		local place = start + span * (i / (posts - 1))
		b:Block(
			0.026,
			0.1,
			0.026,
			CFrame.new(place + Vector3.new(0, 0.045, 0)) * at(0, 0, 0, hash(i + 3) * 10 - 5, 0, hash(i) * 12 - 6),
			LAND.WoodLight
		)
	end
	b:Block(0.012, 0.018, span.Magnitude, face.Rotation + (start + span / 2 + Vector3.new(0, 0.066, 0)), LAND.Wood)
end

local function tree(b: Kit.Sketch, place: Vector3, size: number, seed: number, leaves: Color3)
	local lean = CFrame.new(place) * at(0, 0, 0, between(seed, -5, 5), 0, between(seed + 1, -7, 7))
	b:Drum(0.055 * size, 0.24 * size, lean * at(0, 0.11 * size, 0), LAND.Wood, { Level = 2 })
	b:Blob(0.27 * size, 0.23 * size, 0.27 * size, lean * at(0, 0.31 * size, 0), leaves, { Level = 2 })
	b:Ball(0.19 * size, lean * at(0.08 * size, 0.4 * size, 0.02 * size), leaves:Lerp(LAND.GrassLight, 0.4), L3)
	b:Ball(0.16 * size, lean * at(-0.085 * size, 0.36 * size, -0.05 * size), leaves:Lerp(LAND.MossDark, 0.25))
end

local function lamp(b: Kit.Sketch, place: Vector3, level: number)
	b:Drum(0.02, 0.2, CFrame.new(place + Vector3.new(0, 0.1, 0)), StyleConfig.Dark, from(level))
	b:Ball(0.06, CFrame.new(place + Vector3.new(0, 0.215, 0)), StyleConfig.Straw, { Level = level, Tag = "Glow" })
	b:Drum(0.07, 0.014, CFrame.new(place + Vector3.new(0, 0.245, 0)), StyleConfig.Dark)
end

-- Shoulders -------------------------------------------------------------------------------------------------------

-- `side` is -1 on the left; u runs from the neck (negative) out over the arm (positive)
local function shoulder(b: Kit.Sketch, side: number)
	local function p(u: number, y: number, z: number): Vector3
		return Vector3.new(side * u, y, z)
	end
	local seed = if side < 0 then 10 else 400

	-- Land in four layers, each a little smaller than the one above. Rocks and moss hide the corners of the lower ones.
	local mid = 0.035
	slab(b, p(mid, 0, 0), 1.4, 1.58, 0.27, GROUND, LAND.Grass, 1, 2, 2)
	slab(b, p(mid, -0.045, 0), 1.46, 1.64, 0.29, 0.075, LAND.Moss, 3, 3, 4)
	b:Block(1.35, 0.17, 1.16, CFrame.new(p(mid, -0.185, 0)), LAND.Earth, L1)
	b:Block(1.0, 0.17, 1.5, CFrame.new(p(mid, -0.185, 0)), LAND.Earth, L3)
	-- Stays outside the hollow in the chest (DistrictConfig.Chest)
	b:Block(1.0, 0.14, 1.18, CFrame.new(p(mid + 0.05, -0.32, 0)), LAND.EarthDark, L2)
	-- Lumps that break the straight edges
	b:Drum(0.5, GROUND, at(side * 0.52, -GROUND / 2 - 0.004, 0.3), LAND.Grass)
	b:Drum(0.6, GROUND, at(side * 0.1, -GROUND / 2 - 0.004, -0.53), LAND.Grass)
	b:Drum(0.62, GROUND, at(side * -0.05, -GROUND / 2 - 0.004, 0.52), LAND.Grass)

	-- Streets around the plots
	for _, z in { -0.705, 0.735 } do
		b:Block(1.0, 0.012, 0.06, CFrame.new(p(-0.03, 0.002, z)), LAND.Path, L3)
	end
	b:Block(0.06, 0.012, 1.3, CFrame.new(p(0.655, 0.002, 0.015)), LAND.Path, L3)
	for _, z in { -0.665, 0.695 } do
		b:Block(
			0.2,
			0.011,
			0.06,
			CFrame.new(p(0.565, 0.002, z)) * at(0, 0, 0, 0, side * math.sign(z) * 45, 0),
			LAND.Path
		)
	end
	b:Block(0.1, 0.012, 1.3, CFrame.new(p(-0.42, 0.002, 0.015)), LAND.Path, L2)

	-- Cliffs: rocks stuck in the earth all around, except against the neck
	for i = 0, 8 do
		local angle = math.rad(-112 + i * 28)
		local cu, cz = math.cos(angle), math.sin(angle)
		-- Onto the rounded rectangle
		local reach = 1 / math.max(math.abs(cu) / 0.66, math.abs(cz) / 0.73, (math.abs(cu) + math.abs(cz)) / 1.13)
		local low = i % 3 == 1
		boulder(
			b,
			p(
				mid + cu * reach * (if low then 0.86 else 0.96),
				if low then between(seed + i * 9, -0.42, -0.33) else between(seed + i * 9, -0.23, -0.16),
				cz * reach * (if low then 0.84 else 0.96)
			),
			if low then between(seed + i, 0.24, 0.3) else between(seed + i, 0.17, 0.23),
			seed + i * 13,
			EARTHS[i % #EARTHS + 1],
			if i % 2 == 1 then L3 else L4
		)
	end

	-- Moss creeping over the chest, the back and the arm hides where land meets body
	b:Blob(0.44, 0.34, 0.2, CFrame.new(p(-0.18, -0.34, -0.5)) * at(0, 0, 0, 0, 0, side * 8), LAND.Moss, L2)
	b:Blob(0.62, 0.3, 0.2, CFrame.new(p(-0.33, -0.33, 0.5)), LAND.Moss, L2)
	b:Blob(0.2, 0.22, 0.7, CFrame.new(p(-0.66, -0.2, 0.05)), LAND.Moss)
	b:Blob(0.12, 0.4, 0.56, CFrame.new(p(0.64, -0.38, 0.0)), LAND.MossDark, L3)
	vine(b, p(0.42, -0.08, -0.79), 0.24, seed + 1, L4)
	vine(b, p(0.76, -0.08, -0.3), 0.3, seed + 3, L3)
	vine(b, p(0.76, -0.08, 0.33), 0.36, seed + 5, L4)
	vine(b, p(0.25, -0.08, 0.8), 0.26, seed + 6, L4)
	local scallops = {
		{ -0.36, -0.8, 0, -1 },
		{ -0.1, -0.83, 0, -1 },
		{ 0.2, -0.83, 0, -1 },
		{ 0.65, -0.72, 0.7, -0.7 },
		{ 0.76, -0.04, 1, 0 },
		{ 0.76, 0.16, 1, 0 },
		{ 0.65, 0.72, 0.7, 0.7 },
		{ -0.02, 0.83, 0, 1 },
		{ -0.34, 0.8, 0, 1 },
	}
	for i, spot in scallops do
		local main = i == 2 or i == 4 or i == 7 or i == 8
		drip(
			b,
			p(spot[1], -0.08, spot[2]),
			p(spot[3], 0, spot[4]),
			between(seed + i * 3, 0.22, 0.34),
			seed + i * 5,
			if main then L3 else L4
		)
	end

	-- The green by the neck, and small things along the edges
	tree(b, p(-0.55, 0, 0.56), 1, seed, LAND.Leaf)
	b:Blob(0.17, 0.13, 0.15, CFrame.new(p(-0.56, 0.03, 0.25)), LAND.Leaf, L3)
	b:Blob(0.11, 0.09, 0.11, CFrame.new(p(-0.57, 0.02, 0.15)), LAND.LeafLight)
	b:Block(0.08, 0.06, 0.17, CFrame.new(p(-0.56, 0.03, -0.12)), LAND.WoodLight)
	lamp(b, p(-0.5, 0, -0.36), 3)
	lamp(b, p(0.63, 0, 0.255), 2)
	fence(b, p(0.72, 0, -0.42), p(0.72, 0, 0.16), 4)
	fence(b, p(-0.32, 0, -0.77), p(0.02, 0, -0.785), 3)
	tuft(b, p(0.45, 0, -0.76), seed + 20)
	tuft(b, p(0.35, 0, 0.77), seed + 21)
	tuft(b, p(0.7, 0, 0.5), seed + 23)
	flower(b, p(0.52, 0, -0.73), seed + 24)
	flower(b, p(0.24, 0, -0.775), seed + 25)
	flower(b, p(-0.58, 0, 0.02), seed + 26)
	flower(b, p(0.7, 0, 0.42), seed + 28)
end

-- Head ------------------------------------------------------------------------------------------------------------

local function head(b: Kit.Sketch)
	-- A round hill worn like a hat: short over the eyes, long mossy locks down the back
	b:Drum(1.58, GROUND, at(0, -GROUND / 2, 0), LAND.Grass, L1)
	for i = 0, 2 do
		b:Drum(0.7, GROUND, at(0, 0, 0, 0, i * 120 + 20, 0) * at(0, -GROUND / 2 - 0.004, -0.46), LAND.Grass)
	end
	b:Drum(1.66, 0.08, at(0, -0.085, 0), LAND.Moss, L2)
	b:Drum(1.5, 0.15, at(0, -0.17, 0), LAND.Earth, L1)
	b:Drum(1.36, 0.1, at(0, -0.27, 0.02), LAND.EarthDark, L3)

	for i = 0, 8 do
		local angle = math.rad(i * 40 + 6)
		boulder(
			b,
			Vector3.new(-math.sin(angle) * 0.71, between(i + 80, -0.23, -0.17), -math.cos(angle) * 0.71),
			between(i + 90, 0.16, 0.22),
			700 + i * 11,
			EARTHS[i % #EARTHS + 1],
			if i % 2 == 0 then L3 else L4
		)
	end
	-- Moss hair
	for i = 0, 8 do
		local long = 0.34 + 0.3 * math.sin(math.rad(i * 22.5))
		b:Blob(
			if i % 2 == 0 then 0.42 else 0.34,
			long,
			0.17,
			at(0, 0, 0, 0, 90 + i * 22.5, 0) * at(0, -0.24 - long * 0.3, if i % 2 == 0 then -0.62 else -0.65),
			if i % 4 == 0 then LAND.Moss else LAND.MossDark,
			if i % 2 == 0 then L2 else L4
		)
	end
	for i, angle in { 104, 206, 292 } do
		local top = (at(0, 0, 0, 0, angle, 0) * at(0, -0.1, -0.8)).Position
		vine(b, top, between(i + 120, 0.2, 0.36), i + 130, L4)
	end

	for i = 0, 10 do
		local angle = i * 32.7 + 12
		local top = (at(0, 0, 0, 0, angle, 0) * at(0, -0.08, -0.83)).Position
		local outward = Vector3.new(top.X, 0, top.Z).Unit
		drip(b, top, outward, between(i + 140, 0.24, 0.38), i + 150, if i % 2 == 0 then L3 else L4)
	end

	-- A street around the hill (a sandy disc with a green one on it), and the old tree everyone meets under
	b:Drum(1.46, 0.02, at(0, -0.002, 0), LAND.Path, L2)
	b:Drum(1.34, 0.02, at(0, 0.004, 0), LAND.Grass, L2)
	b:Drum(0.36, 0.02, at(0, 0.01, 0), LAND.GrassLight, L3)
	b:Drum(0.12, 0.34, at(0.01, 0.16, 0, 0, 0, -5), LAND.Wood, L2)
	b:Drum(0.085, 0.34, at(0.035, 0.44, 0.01, 6, 0, 4), LAND.Wood, L2)
	b:Block(0.05, 0.05, 0.24, at(-0.02, 0.5, -0.08, 38, 24, 0), LAND.Wood)
	b:Blob(0.56, 0.36, 0.54, at(0.03, 0.74, 0.02), LAND.Leaf, L1)
	b:Blob(0.38, 0.28, 0.36, at(-0.17, 0.68, -0.13), LAND.LeafLight, L2)
	b:Blob(0.36, 0.28, 0.36, at(0.2, 0.67, 0.14), LAND.Moss, L3)
	b:Blob(0.34, 0.24, 0.32, at(0.06, 0.92, -0.02), LAND.LeafLight)
	for i, place in
		{
			Vector3.new(-0.3, 0.74, -0.22),
			Vector3.new(0.16, 0.88, -0.2),
			Vector3.new(0.3, 0.78, 0.0),
			Vector3.new(-0.06, 0.95, 0.12),
		}
	do
		b:Ball(between(i, 0.06, 0.085), CFrame.new(place), LAND.Blossom)
	end
	lamp(b, Vector3.new(0.3, 0, -0.52), 2)
	lamp(b, Vector3.new(-0.53, 0, 0.26), 3)
	for i, angle in { 28, 142, 212 } do
		local place = (at(0, 0, 0, 0, angle, 0) * at(0, 0, -0.77)).Position
		tuft(b, place, i + 160)
		flower(b, place + Vector3.new(0.05, 0, 0.03), i + 170)
	end
end

-- Back ------------------------------------------------------------------------------------------------------------

type Terrace = { Y: number, Z: number, Width: number }
-- Middle of the plots on each shelf (kept in step with DistrictConfig by reading it), and how wide the shelf is
local SHELVES: { Terrace } = {}
for index, plot in { 1, 4, 7 } do
	local place = DistrictConfig.Back.Plots[plot]
	SHELVES[index] = { Y = place.Y, Z = place.Z, Width = 2.02 - (index - 1) * 0.04 }
end
local SHELF_EDGE = 0.265 -- from the middle of the plots to the rim
local BODY = -0.45 -- the skin of the back, from the ground's middle

local function ladder(b: Kit.Sketch, x: number, upper: Terrace, lower: Terrace)
	local top = Vector3.new(x, upper.Y + 0.05, upper.Z + SHELF_EDGE - 0.01)
	local foot = Vector3.new(x, lower.Y, upper.Z + SHELF_EDGE + 0.12)
	local along = CFrame.lookAt(foot, top) -- forward is up the ladder
	local length = (top - foot).Magnitude
	local middle = along * CFrame.new(0, 0, -length / 2)
	b:Block(0.075, 0.012, length, middle, LAND.WoodLight, { Level = 3, Until = 3 })
	for _, side in { -1, 1 } do
		b:Block(0.016, 0.016, length, middle * CFrame.new(side * 0.035, 0, 0), LAND.WoodLight)
	end
	for i = 1, 4 do
		b:Block(0.075, 0.012, 0.02, along * CFrame.new(0, 0, -length * i / 5), LAND.Path)
	end
end

local function back(b: Kit.Sketch)
	for index, terrace in SHELVES do
		local rim = terrace.Z + SHELF_EDGE
		local inner = if index == 1 then BODY - 0.05 else SHELVES[index - 1].Z + 0.1
		local width = terrace.Width
		local middle = (rim + inner) / 2
		shelf(b, terrace.Y, inner, rim, width, 0.13, GROUND, LAND.Grass, 1, 2, 2)
		shelf(b, terrace.Y - 0.045, inner, rim + 0.025, width + 0.05, 0.15, 0.07, LAND.Moss, 4, 3, 4)
		-- The earth reaches from the skin to just behind the rim, down to the next shelf
		local down = if index < 3 then terrace.Y - SHELVES[index + 1].Y else 0.2
		local earthDepth = rim - 0.09 - BODY
		b:Block(
			width - 0.1,
			down,
			earthDepth,
			at(0, terrace.Y - 0.06 - down / 2, BODY + earthDepth / 2),
			if index == 2 then LAND.Earth:Lerp(LAND.EarthDark, 0.35) else LAND.Earth,
			L1
		)
		b:Block(1.84, 0.012, 0.055, at(0, terrace.Y + 0.002, rim - 0.045), LAND.Path, L3)
		-- Rocks in the cliff
		for i = 0, 3 do
			local x = -0.78 + i * 0.5 + between(index * 31 + i, -0.07, 0.07)
			local drop = if index == 3
				then between(i + 7, 0.12, 0.2)
				else (if i % 2 == 0 then between(i + index, 0.15, 0.22) else between(i + index, 0.38, 0.52))
			boulder(
				b,
				Vector3.new(x * width / 2, terrace.Y - drop, rim - 0.11),
				between(index * 17 + i, 0.16, 0.24),
				900 + index * 50 + i * 7,
				EARTHS[(i + index) % #EARTHS + 1],
				if i == 1 then L3 else L4
			)
		end
		for _, side in { -1, 1 } do
			b:Blob(0.12, 0.4, 0.3, at(side * (width / 2 - 0.06), terrace.Y - 0.2, inner + 0.12), LAND.Moss)
		end
		vine(b, Vector3.new(-0.72, terrace.Y - 0.07, rim + 0.02), between(index + 9, 0.16, 0.28), index + 220, L4)
		for i, x in { -0.46, -0.14, 0.12, 0.72 } do
			local wide = between(index * 7 + i, 0.19, 0.29)
			local place = Vector3.new(x, terrace.Y - 0.07, rim + 0.025)
			drip(b, place, Vector3.zAxis, wide, index * 11 + i, if i % 3 == 1 then L3 else L4)
		end
		for _, side in { -1, 1 } do
			local place = Vector3.new(side * (width / 2 + 0.02), terrace.Y - 0.07, middle + 0.1)
			drip(b, place, Vector3.xAxis * side, 0.26, 260 + index, L4)
		end
		tuft(b, Vector3.new(0.9, terrace.Y, terrace.Z + 0.1), index + 231)
		flower(b, Vector3.new(-0.93, terrace.Y, terrace.Z + 0.16), index + 240)
		local x = if index == 2 then -0.3 else 0.27
		lamp(b, Vector3.new(x, terrace.Y, terrace.Z + 0.17), if index == 2 then 2 else 3)
	end

	-- Under the lowest shelf the earth thins out until only roots hang on the back
	b:Block(1.66, 0.2, 1.05, at(0, -1.06, BODY + 0.52, -12), LAND.EarthDark, L2)
	b:Block(1.4, 0.24, 0.62, at(0, -1.16, BODY + 0.26, -20), LAND.RockDark, L3)
	for i = 0, 3 do
		boulder(
			b,
			Vector3.new(-0.62 + i * 0.4, between(i + 300, -1.2, -1.08), BODY + between(i + 310, 0.4, 0.8)),
			between(i + 320, 0.22, 0.3),
			330 + i * 7,
			EARTHS[i % #EARTHS + 1],
			if i == 1 then L3 else L4
		)
	end
	-- Moss climbs from the top shelf towards the shoulders
	for i = 0, 2 do
		b:Blob(
			0.72,
			between(i + 340, 0.24, 0.36),
			0.16,
			at(-0.65 + i * 0.65, 0.5, BODY + 0.0),
			if i % 2 == 0 then LAND.Moss else LAND.MossDark,
			if i == 1 then L3 else L2
		)
	end
	ladder(b, 0.92, SHELVES[1], SHELVES[2])
	ladder(b, -0.9, SHELVES[2], SHELVES[3])

	-- A spring runs off the top shelf into a pool on the second, and on over its rim
	local x = 0.3
	local topRim, midRim = SHELVES[1].Z + SHELF_EDGE, SHELVES[2].Z + SHELF_EDGE
	local fall: Kit.Options = { Tag = "Water", Level = 2 }
	local brook: Kit.Options = { Tag = "Water", Level = 3 }
	b:Block(0.075, 0.014, 0.42, at(x, SHELVES[1].Y + 0.006, topRim - 0.2), LAND.Water, brook)
	b:Block(0.085, 0.6, 0.02, at(x, SHELVES[1].Y - 0.3, topRim + 0.03, -3), LAND.Water, fall)
	b:Block(0.03, 0.56, 0.024, at(x + 0.018, SHELVES[1].Y - 0.3, topRim + 0.031, -3), LAND.Foam)
	b:Drum(0.15, 0.018, at(x, SHELVES[2].Y + 0.006, topRim + 0.07), LAND.Water, brook)
	b:Blob(0.12, 0.05, 0.07, at(x, SHELVES[2].Y + 0.015, topRim + 0.055), LAND.Foam)
	b:Block(0.06, 0.014, midRim - topRim - 0.05, at(x, SHELVES[2].Y + 0.006, (topRim + midRim) / 2 + 0.03), LAND.Water)
	b:Block(0.065, 0.34, 0.02, at(x, SHELVES[2].Y - 0.17, midRim + 0.03, -3), LAND.Water, fall)
	b:Ball(0.07, at(x, SHELVES[2].Y - 0.35, midRim + 0.03), LAND.Foam)
end

-- Public ----------------------------------------------------------------------------------------------------------

export type Look = {
	Empty: boolean?, -- nobody has moved into the chest yet
	Glow: Color3?, -- the golem's heart
}

function Deck.Sketch(districtId: DistrictId, level: number, look: Look?): Kit.Sketch
	local b = Kit.Sketch()
	if districtId == "Chest" then
		Hollow.Draw(b, look ~= nil and look.Empty == true, if look then look.Glow else nil)
	elseif districtId == "LeftShoulder" then
		shoulder(b, -1)
	elseif districtId == "RightShoulder" then
		shoulder(b, 1)
	elseif districtId == "Head" then
		head(b)
	else
		back(b)
	end
	Kit.Reduce(b, level)
	return b
end

-- Without a body part the land stands anchored around `origin` (previews).
function Deck.Build(
	districtId: DistrictId,
	scale: number,
	level: number,
	bodyPart: BasePart?,
	origin: CFrame?,
	look: Look?
): Kit.Handle
	return Kit.Build(
		Deck.Sketch(districtId, level, look),
		districtId,
		scale,
		origin or Body.DeckOffset(districtId, 1),
		bodyPart
	)
end

-- Water standing on the ground: one thin sheet, or one per shelf; in the chest one block (see Kit.Fill).
function Deck.BuildFlood(districtId: DistrictId, scale: number, bodyPart: BasePart?, origin: CFrame?): Kit.Handle
	local b = Kit.Sketch()
	local look: Kit.Options = { Tag = "Water", Transparency = 0.45 }
	local thick = 0.02
	if districtId == "Chest" then
		Hollow.Water(b)
	elseif districtId == "Head" then
		b:Drum(1.5, thick, at(0, 0, 0), LAND.Water, look)
	elseif districtId == "Back" then
		for index, terrace in SHELVES do
			local rim = terrace.Z + SHELF_EDGE - 0.01
			local inner = if index == 1 then BODY else SHELVES[index - 1].Z + SHELF_EDGE - 0.08
			b:Block(terrace.Width - 0.08, thick, rim - inner, at(0, terrace.Y, (rim + inner) / 2), LAND.Water, look)
		end
	else
		local side = if districtId == "LeftShoulder" then -1 else 1
		b:Block(1.2, thick, 1.38, at(side * 0.035, 0, 0), LAND.Water, look)
	end
	return Kit.Build(b, "Flood", scale, origin or Body.DeckOffset(districtId, 1), bodyPart)
end

local function measure(points: { Vector3 }, closed: boolean): Street
	local length = 0
	for i = 1, #points - (if closed then 0 else 1) do
		length += (points[i % #points + 1] - points[i]).Magnitude
	end
	return table.freeze({ Points = table.freeze(points), Closed = closed, Length = length }) :: Street
end

local function shoulderStreet(side: number): Street
	local points = {}
	for _, corner in
		{
			Vector3.new(-0.42, 0, -0.705),
			Vector3.new(0.58, 0, -0.705),
			Vector3.new(0.655, 0, -0.6),
			Vector3.new(0.655, 0, 0.63),
			Vector3.new(0.58, 0, 0.735),
			Vector3.new(-0.42, 0, 0.735),
		}
	do
		table.insert(points, Vector3.new(corner.X * side, 0, corner.Z))
	end
	return measure(points, true)
end

local function headStreet(): Street
	local points = {}
	for i = 0, 15 do
		table.insert(points, (at(0, 0, 0, 0, i * 22.5, 0) * at(0, 0, -0.7)).Position)
	end
	return measure(points, true)
end

local function backStreet(): Street
	local points = {}
	for index, terrace in SHELVES do
		local z = terrace.Z + SHELF_EDGE - 0.04
		local first = if index == 2 then 1 else -1
		table.insert(points, Vector3.new(first * (if index == 3 then 0.9 else 0.92), terrace.Y, z))
		table.insert(points, Vector3.new(-first * (if index == 2 then 0.9 else 0.92), terrace.Y, z))
	end
	return measure(points, false)
end

local streets: { [DistrictId]: Street } = {
	LeftShoulder = shoulderStreet(-1),
	RightShoulder = shoulderStreet(1),
	Head = headStreet(),
	Back = backStreet(),
	Chest = measure(Hollow.Street(), false),
}

function Deck.Street(districtId: DistrictId): Street
	return streets[districtId]
end

return table.freeze(Deck)
