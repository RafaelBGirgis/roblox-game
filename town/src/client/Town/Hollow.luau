--!strict
-- The town's rooms inside the golem's chest: three floors like a doll's house, open to the front, with ladders, lamps
-- and roots hanging through the ceiling. Before anybody lives there it is an empty cave.
--
-- Body units around DistrictConfig.Chest.Deck. The room is 1.84 wide, from Z -0.64 (front) to 0.64 and Y 0 to 1.86;
-- the golem's shell is its walls. Each floor ends a little further back than the one below, so that somebody looking in
-- from the front sees all three. The middle of the top floor belongs to the heart: nothing stands or hangs there.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local StyleConfig = require(Shared.Config.StyleConfig)

local Kit = require(script.Parent.Kit)

local Hollow = {}

local at = Kit.At
local LAND = StyleConfig.Land
local INSIDE = StyleConfig.Inside
local WHITE = Color3.new(1, 1, 1)

local WIDE = 1.84
local BACK = 0.64 -- the back wall
local THICK = 0.04 -- of an upper floor

-- From the bottom up. `Edge` is where the floor ends towards the front, `Walk` the line people walk along.
type Floor = { Y: number, Edge: number, Walk: number }
local FLOORS: { Floor } = {
	{ Y = 0, Edge = -0.62, Walk = -0.2 },
	{ Y = 0.62, Edge = -0.46, Walk = -0.22 },
	{ Y = 1.24, Edge = -0.3, Walk = -0.16 },
}
local CEILING = 1.86
local LADDER_X = 0.8
local LADDER_OUT = 0.1 -- the foot stands this far in front of the edge above

Hollow.Floors = FLOORS
Hollow.HeartGround = Vector3.new(0, FLOORS[3].Y, 0.26) -- under the heart
Hollow.HeartRing = 0.21 -- how far from its middle people gather

local BIG: Kit.Options = { Level = 1, Tag = "Backlit" } -- walls and floors, see Kit.SetBacklit
local L2: Kit.Options = { Level = 2 }
local L3: Kit.Options = { Level = 3 }

-- On the right from the first floor to the second, on the left to the third
local function ladderAt(index: number): (Vector3, Vector3)
	local lower, upper = FLOORS[index], FLOORS[index + 1]
	local x = if index == 1 then LADDER_X else -LADDER_X
	return Vector3.new(x, lower.Y, upper.Edge - LADDER_OUT), Vector3.new(x, upper.Y + 0.05, upper.Edge - 0.012)
end

local function ladder(b: Kit.Sketch, index: number)
	local foot, top = ladderAt(index)
	local span = top - foot
	local lean = math.deg(math.atan2(span.Z, span.Y))
	local middle = CFrame.new(foot + span / 2) * at(0, 0, 0, lean)
	b:Block(0.105, span.Magnitude, 0.014, middle, LAND.WoodLight, { Level = 2, Until = 2 })
	for _, side in { -1, 1 } do
		b:Block(0.02, span.Magnitude, 0.02, middle * at(side * 0.052, 0, 0), LAND.WoodLight, L3)
	end
	for i = 1, 7 do
		b:Block(
			0.1,
			0.018,
			0.016,
			middle * at(0, (i / 8 - 0.5) * span.Magnitude, -0.004),
			LAND.Path,
			if i % 2 == 0 then L3 else nil
		)
	end
end

local function root(b: Kit.Sketch, place: CFrame, length: number, thick: number, level: number)
	-- Thick at the ceiling, thinner after a bend
	local color = INSIDE.Root
	b:Drum(thick, length * 0.6, place * at(0, -length * 0.28, 0), color, { Level = level })
	b:Drum(
		thick * 0.6,
		length * 0.55,
		place * at(0, -length * 0.55, 0) * at(0, 0, 0, 14, 0, 16) * at(0, -length * 0.24, 0),
		color:Lerp(LAND.Wood, 0.35),
		{ Level = math.min(4, level + 1) }
	)
end

local function lamp(b: Kit.Sketch, x: number, top: number, z: number, level: number)
	b:Block(0.012, 0.09, 0.012, at(x, top - 0.045, z), StyleConfig.Dark)
	b:Drum(0.085, 0.022, at(x, top - 0.088, z), INSIDE.Beam)
	b:Ball(0.068, at(x, top - 0.115, z), INSIDE.LampLight, { Level = level, Tag = "Lit" })
end

local function jars(b: Kit.Sketch, x: number, y: number, seed: number)
	b:Block(0.24, 0.016, 0.06, at(x, y, BACK - 0.06), LAND.WoodLight)
	for i = 0, 2 do
		local tall = 0.045 + Kit.Hash(seed + i) * 0.035
		b:Drum(
			0.045,
			tall,
			at(x - 0.075 + i * 0.075, y + 0.008 + tall / 2, BACK - 0.06),
			LAND.Flowers[(seed + i) % #LAND.Flowers + 1]:Lerp(LAND.Earth, 0.25)
		)
	end
end

-- The rooms once people live there. `glow` is the colour of this golem's heart.
local function rooms(b: Kit.Sketch, glow: Color3)
	-- Ground of trodden earth, then boards
	b:Block(WIDE, 0.03, BACK * 2, at(0, -0.009, 0), INSIDE.Ground, BIG)
	for index = 2, 3 do
		local floor = FLOORS[index]
		local deep = BACK - floor.Edge
		local z = (BACK + floor.Edge) / 2
		b:Block(WIDE, THICK, deep, at(0, floor.Y - THICK / 2, z), INSIDE.Boards[index - 1], BIG)
		b:Block(WIDE, 0.055, 0.045, at(0, floor.Y - 0.035, floor.Edge - 0.008), INSIDE.Beam, L2)
	end
	-- Each floor has a wall of its own colour
	b:Block(WIDE, FLOORS[3].Y * 0.5, 0.03, at(0, 0.31, BACK - 0.012), INSIDE.Walls[1], BIG)
	b:Block(WIDE, FLOORS[3].Y * 0.5, 0.03, at(0, 0.93, BACK - 0.012), INSIDE.Walls[2], BIG)
	b:Block(WIDE, 0.62, 0.03, at(0, 1.55, BACK - 0.012), INSIDE.Walls[3], BIG)
	for _, side in { -1, 1 } do
		b:Block(0.03, CEILING - 0.62, 1.0, at(side * 0.908, 1.24, 0.14), INSIDE.Walls[2]:Lerp(INSIDE.Beam, 0.25), L3)
		b:Block(0.03, 0.6, 1.2, at(side * 0.908, 0.3, 0.03), INSIDE.Walls[1]:Lerp(INSIDE.Beam, 0.25), L3)
	end

	-- Posts and beams
	for index = 1, 3 do
		local floor = FLOORS[index]
		local front = if index < 3 then FLOORS[index + 1].Edge else FLOORS[3].Edge
		local tall = 0.62 - THICK
		for _, side in { -1, 1 } do
			b:Block(0.05, tall, 0.05, at(side * 0.888, floor.Y + tall / 2, front + 0.03), INSIDE.Beam, L3)
			-- Braces under the corners
			b:Block(
				0.13,
				0.03,
				0.03,
				at(side * 0.835, floor.Y + tall - 0.045, front + 0.02, 0, 0, side * -42),
				INSIDE.Beam
			)
		end
		-- Skirting with a pattern of boards
		b:Block(WIDE, 0.12, 0.02, at(0, floor.Y + 0.06, BACK - 0.035), INSIDE.Beam:Lerp(INSIDE.Walls[index], 0.45), L3)
	end
	b:Block(WIDE, 0.05, 0.05, at(0, CEILING - 0.03, FLOORS[3].Edge), INSIDE.Beam, L2)
	for _, x in { -0.42, 0.42 } do
		b:Block(0.045, 0.04, 0.9, at(x, CEILING - 0.02, 0.17), INSIDE.Beam)
	end

	-- Railings along the upper walks, open where the ladders come up
	for index = 2, 3 do
		local floor = FLOORS[index]
		local z = floor.Edge + 0.012
		local side = if index == 2 then -1 else 1 -- the ladder is on the other one
		b:Block(1.56, 0.016, 0.018, at(side * 0.12, floor.Y + 0.085, z), LAND.WoodLight, L3)
		for i = 0, 6 do
			b:Block(
				0.018,
				0.09,
				0.018,
				at(side * (0.12 - 0.77 + i * 0.257), floor.Y + 0.045, z),
				LAND.WoodLight,
				if i == 0 then L3 else nil
			)
		end
	end
	ladder(b, 1)
	ladder(b, 2)

	-- Lamps between the houses
	for index = 1, 3 do
		local top = FLOORS[index].Y + 0.62 - (if index < 3 then THICK else 0)
		-- Right behind the beam, or it would hide them
		local z = FLOORS[math.min(index + 1, 3)].Edge + 0.05
		lamp(b, if index == 2 then 0.29 else -0.29, top, z, 2)
		lamp(b, if index == 2 then -0.29 else 0.29, top, z, 3)
	end

	-- The heart's own corner: a warm light on the wall and a round rug under it
	b:Drum(0.56, 0.012, at(0, 1.6, BACK - 0.034, 90), glow:Lerp(WHITE, 0.3), {
		Level = 2,
		Tag = "Lit",
		Transparency = 0.75,
	})
	b:Drum(0.4, 0.014, at(0, 1.6, BACK - 0.044, 90), glow:Lerp(WHITE, 0.5), { Tag = "Lit", Transparency = 0.65 })
	b:Drum(0.52, 0.012, at(0, 1.243, 0.22), INSIDE.Rug, L3)
	b:Drum(0.42, 0.014, at(0, 1.244, 0.22), glow:Lerp(WHITE, 0.35))
	b:Drum(0.3, 0.016, at(0, 1.245, 0.22), INSIDE.Rug)

	-- Roots that found the way in, down the corners and past the heart
	root(b, at(-0.84, CEILING + 0.02, 0.5, 0, 0, -4), 0.62, 0.075, 3)
	root(b, at(0.86, CEILING + 0.02, 0.42, 0, 0, 5), 0.46, 0.065, 3)
	root(b, at(-0.31, CEILING + 0.02, 0.52, 6, 0, 10), 0.24, 0.05, 4)
	root(b, at(0.33, CEILING + 0.02, 0.48, 4, 0, -12), 0.3, 0.055, 3)
	root(b, at(0.24, CEILING + 0.02, -0.18, 0, 0, -6), 0.15, 0.035, 4)
	root(b, at(-0.62, CEILING + 0.02, -0.24, 0, 40, 8), 0.12, 0.035, 4)
	b:Drum(0.06, 0.62, at(-0.875, 0.93, 0.52, 0, 0, 3), INSIDE.Root)
	b:Blob(0.13, 0.08, 0.12, at(-0.84, 1.27, 0.5), LAND.Moss)
	b:Blob(0.16, 0.05, 0.14, at(0.82, 0.01, 0.52), LAND.MossDark)

	-- Stones in the cellar's wall, and stores in front of it
	for i, spot in { { -0.29, 0.4, 0.13 }, { 0.3, 0.34, 0.16 }, { -0.36, 0.23, 0.1 }, { 0.05, 0.5, 0.12 } } do
		b:Block(
			spot[3] * 1.4,
			spot[3],
			0.05,
			at(spot[1], spot[2], BACK - 0.03, 0, 0, i * 9 - 20),
			if i % 2 == 0 then LAND.Rock else LAND.RockDark,
			if i == 2 then L3 else nil
		)
	end
	b:Drum(0.12, 0.13, at(-0.83, 0.07, -0.42), LAND.Wood, L3)
	b:Drum(0.126, 0.02, at(-0.83, 0.07, -0.42), StyleConfig.Iron)
	b:Blob(0.12, 0.1, 0.1, at(-0.71, 0.045, -0.46), StyleConfig.Straw)
	b:Block(0.09, 0.08, 0.09, at(-0.85, 0.045, -0.27, 0, 16, 0), LAND.WoodLight)
	-- Flat stones along the path
	for i = 0, 5 do
		b:Drum(
			0.11 + Kit.Hash(i) * 0.04,
			0.01,
			at(-0.68 + i * 0.27, 0.006, -0.2 + Kit.Hash(i + 9) * 0.05),
			LAND.Rock:Lerp(INSIDE.Ground, 0.35)
		)
	end

	-- Upstairs somebody has unpacked
	jars(b, -0.29, 0.98, 1)
	jars(b, 0.29, 1.02, 3)
	b:Block(0.14, 0.1, 0.014, at(0.3, 0.84, BACK - 0.035, 0, 0, 3), LAND.Wood)
	b:Block(0.11, 0.07, 0.016, at(0.3, 0.84, BACK - 0.038, 0, 0, 3), LAND.LeafLight)
	b:Block(0.42, 0.01, 0.14, at(0, 0.625, -0.22), INSIDE.Runner, L3)
	for i, x in { -0.43, 0.43 } do
		b:Block(0.1, 0.008, 0.12, at(x, 1.244, -0.17, 0, i * 7, 0), INSIDE.Runner)
	end
end

-- A web between two walls of a corner
local function web(b: Kit.Sketch, corner: CFrame, size: number)
	local silk = { Transparency = 0.45, Level = 3 } :: Kit.Options
	local fine = { Transparency = 0.5, Level = 4 } :: Kit.Options
	for i = 0, 2 do
		local turn = 12 + i * 33
		b:Block(size, 0.01, 0.006, corner * at(0, 0, 0, 0, 0, -turn) * at(size / 2, 0, 0), INSIDE.Silk, silk)
	end
	for ringIndex = 1, 2 do
		local reach = size * ringIndex * 0.4
		for i = 0, 1 do
			b:Block(
				reach * 0.58,
				0.007,
				0.005,
				corner * at(0, 0, 0, 0, 0, -(28.5 + i * 33)) * at(reach * 0.96, 0, 0, 0, 0, 90),
				INSIDE.Silk,
				fine
			)
		end
	end
end

-- Nobody has moved in: dust, rubble, roots and webs
local function cave(b: Kit.Sketch, glow: Color3)
	local dust = INSIDE.Dust
	b:Block(WIDE, 0.03, BACK * 2, at(0, -0.009, 0), dust, BIG)
	b:Block(WIDE, CEILING, 0.03, at(0, CEILING / 2, BACK - 0.012), INSIDE.Cave, BIG)
	b:Blob(0.9, 0.2, 0.5, at(-0.5, 0.0, 0.38), dust:Lerp(WHITE, 0.08), L2)
	b:Blob(0.7, 0.14, 0.5, at(0.55, 0.0, 0.3), dust:Lerp(LAND.EarthDark, 0.3), L2)
	b:Drum(0.6, 0.012, at(0, 1.6, BACK - 0.034, 90), glow:Lerp(WHITE, 0.2), {
		Level = 2,
		Tag = "Lit",
		Transparency = 0.8,
	})
	for i, spot in
		{
			{ 0.68, 0.06, 0.3, 0.2 },
			{ -0.66, 0.1, 0.42, 0.24 },
			{ 0.5, 0.03, 0.02, 0.11 },
			{ -0.3, 0.05, 0.5, 0.14 },
			{ -0.74, 0.03, -0.2, 0.1 },
			{ 0.8, 0.18, 0.44, 0.13 },
		}
	do
		b:Block(
			spot[4] * 1.25,
			spot[4],
			spot[4],
			at(spot[1], spot[2], spot[3], i * 23, i * 41, i * 17),
			if i % 2 == 0 then LAND.RockDark else LAND.Rock:Lerp(dust, 0.4),
			if i <= 3 then L3 else nil
		)
	end
	-- Lighter patches where stones fell out of the wall
	for i, spot in { { -0.45, 0.75, 0.3 }, { 0.5, 0.95, 0.36 }, { 0.62, 1.5, 0.22 }, { -0.66, 1.35, 0.26 } } do
		b:Block(
			spot[3],
			spot[3] * 0.6,
			0.03,
			at(spot[1], spot[2], BACK - 0.028, 0, 0, i * 11 - 24),
			INSIDE.Cave:Lerp(if i % 2 == 0 then LAND.Rock else StyleConfig.Dark, 0.3),
			if i <= 2 then L3 else nil
		)
	end
	root(b, at(-0.5, CEILING + 0.02, 0.4, 0, 0, -5), 0.5, 0.07, 2)
	root(b, at(0.56, CEILING + 0.02, 0.46, 0, 0, 7), 0.72, 0.08, 3)
	root(b, at(-0.78, CEILING + 0.02, 0.5, 0, 0, 4), 0.86, 0.06, 4)
	root(b, at(0.3, CEILING + 0.02, 0.1, 0, 0, -4), 0.2, 0.04, 4)
	web(b, at(-0.9, CEILING - 0.02, 0.1), 0.42)
	web(b, at(0.9, CEILING - 0.02, 0.22, 0, 180, 0), 0.5)
	web(b, at(0.9, 0.05, 0.36, 0, 180, 90), 0.34)
	-- A tiny sign: to let
	b:Block(0.02, 0.2, 0.02, at(-0.12, 0.1, -0.3, 0, 0, 4), LAND.WoodLight, L3)
	b:Block(0.22, 0.11, 0.018, at(-0.12, 0.2, -0.312, 0, 0, 4), LAND.Path, L3)
	b:Block(0.045, 0.045, 0.012, at(-0.155, 0.206, -0.322, 0, 0, 49), glow)
	b:Block(0.08, 0.014, 0.012, at(-0.085, 0.215, -0.322, 0, 0, 4), INSIDE.Beam)
	b:Block(0.06, 0.014, 0.012, at(-0.095, 0.188, -0.322, 0, 0, 4), INSIDE.Beam)
end

function Hollow.Draw(b: Kit.Sketch, empty: boolean, glow: Color3?)
	local light = glow or StyleConfig.Lamp.Color
	if empty then
		cave(b, light)
	else
		rooms(b, light)
	end
end

-- The water: one block that fills the lowest floor, see Kit.Fill
function Hollow.Water(b: Kit.Sketch)
	b:Block(WIDE - 0.02, 0.02, BACK * 2 - 0.06, at(0, 0, 0), LAND.Water, { Tag = "Water", Transparency = 0.42 })
end

-- One line along all three floors, up and down the ladders
function Hollow.Street(): { Vector3 }
	local points = {}
	for index, floor in FLOORS do
		local side = if index == 2 then 1 else -1
		if index == 1 then
			table.insert(points, Vector3.new(-0.7, floor.Y, floor.Walk))
		end
		if index > 1 then
			local foot, top = ladderAt(index - 1)
			-- They climb in front of the rungs
			local out = Vector3.new(0, 0, -0.035)
			table.insert(points, foot + out)
			table.insert(points, Vector3.new(top.X, floor.Y, top.Z) + out)
			table.insert(points, Vector3.new(top.X, floor.Y, floor.Walk))
			table.insert(points, Vector3.new(-side * 0.7, floor.Y, floor.Walk))
		end
		if index == 1 then
			table.insert(points, Vector3.new(0.72, floor.Y, floor.Walk))
		end
	end
	return points
end

return table.freeze(Hollow)
