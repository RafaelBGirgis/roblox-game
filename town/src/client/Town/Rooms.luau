--!strict
-- What stands inside the golem's chest: the five buildings that only work there, and low versions of the ones that
-- are too tall for its floors. Same rules as BuildingModels (body units, the plot's ground at the origin, front
-- towards -Z), and nothing here is higher than 0.5.
--
-- Named joints move in TownRenderer.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StyleConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.StyleConfig)

local Kit = require(script.Parent.Kit)
local Wonders = require(script.Parent.Wonders)

type Paint = Wonders.Paint
type Painter = (b: Kit.Sketch, paint: Paint) -> ()

local at = Kit.At
local rgb = Color3.fromRGB
local LAND = StyleConfig.Land
local STONE, STONE_DARK = StyleConfig.Stone, StyleConfig.StoneDark
local GLASS = StyleConfig.WindowDay
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local GOLD = rgb(255, 200, 66)
local BRASS = rgb(230, 178, 88)
local FIRE = rgb(255, 122, 40)
local CREAM = rgb(250, 236, 214)

local L1: Kit.Options = { Level = 1 }
local L2: Kit.Options = { Level = 2 }
local L3: Kit.Options = { Level = 3 }

local function light(color: Color3, amount: number): Color3
	return color:Lerp(WHITE, amount)
end

local function dark(color: Color3, amount: number): Color3
	return color:Lerp(BLACK, amount)
end

-- Buildings of the chest ------------------------------------------------------------------------------------------

local Own: { [string]: Painter } = {}

-- Three fat toadstools over a bed of logs, a rack of small ones and a basket for the picking
function Own.MushroomCellar(b, _paint)
	local red, rose, violet = rgb(222, 78, 68), rgb(244, 164, 128), rgb(158, 112, 196)
	b:Block(0.42, 0.04, 0.4, at(0, 0.005, 0), LAND.EarthDark, L1)
	b:Drum(0.1, 0.4, at(0, 0.05, 0.12, 0, 0, 90), LAND.Wood, L3)
	b:Drum(0.09, 0.36, at(0.01, 0.045, 0.02, 0, 6, 90), LAND.WoodLight)
	local function toadstool(
		x: number,
		z: number,
		tall: number,
		wide: number,
		cap: Color3,
		level: number,
		spots: number
	)
		b:Drum(wide * 0.36, tall, at(x, tall / 2, z), CREAM, { Level = level, Tag = "Wall" })
		b:Blob(wide, wide * 0.62, wide, at(x, tall, z), cap, { Level = level, Tag = "Roof" })
		b:Drum(wide * 0.8, 0.02, at(x, tall - wide * 0.1, z), light(cap, 0.65), { Tag = "Roof" })
		for i = 1, spots do
			local turn = i * 137 - 60
			b:Blob(
				wide * 0.2,
				0.02,
				wide * 0.2,
				at(x, tall, z, 0, turn, 0) * at(0, wide * 0.24, -wide * 0.28, 32),
				WHITE,
				{ Tag = "Roof", Level = if i == 1 then 3 else 4 }
			)
		end
	end
	toadstool(-0.05, 0.08, 0.32, 0.28, red, 1, 3)
	toadstool(0.13, -0.01, 0.2, 0.18, rose, 1, 1)
	toadstool(-0.145, -0.05, 0.13, 0.13, violet, 2, 1)
	-- Tiny ones that glow
	for i, x in { 0.02, 0.075, -0.035 } do
		b:Drum(0.014, 0.05, at(x, 0.05, -0.1 - (i % 2) * 0.03), CREAM)
		b:Ball(0.045, at(x, 0.078, -0.1 - (i % 2) * 0.03), rgb(150, 236, 200), {
			Level = if i == 1 then 3 else 4,
			Tag = "Lit",
		})
	end
	-- Basket
	b:Drum(0.1, 0.06, at(0.14, 0.05, -0.14), LAND.WoodLight, L3)
	b:Blob(0.08, 0.05, 0.08, at(0.14, 0.085, -0.14), rose)
	b:Ball(0.04, at(0.115, 0.1, -0.155), red)
end

-- A round well under the end of a root; the drop falls into it all day
function Own.DripWell(b, paint)
	b:Drum(0.4, 0.035, at(0, 0.004, 0), STONE_DARK, L1)
	b:Drum(0.3, 0.13, at(0, 0.08, 0.02), STONE, { Level = 1, Tag = "Wall" })
	b:Drum(0.325, 0.03, at(0, 0.145, 0.02), light(STONE, 0.3), L3)
	b:Drum(0.24, 0.012, at(0, 0.158, 0.02), LAND.Water, { Level = 2, Tag = "Water" })
	b:Drum(0.09, 0.014, at(0, 0.16, 0.02), LAND.Foam)
	for i = 0, 4 do
		b:Block(
			0.075,
			0.045,
			0.02,
			at(0, 0, 0.02, 0, i * 36 - 72, 0) * at(0, 0.06 + (i % 2) * 0.045, -0.146),
			dark(STONE, 0.12),
			nil
		)
	end
	-- Two posts and a crooked little roof
	for _, side in { -1, 1 } do
		b:Block(0.028, 0.3, 0.028, at(side * 0.145, 0.27, 0.03, 0, 0, side * 2), paint.Trim, { Level = 2 })
		b:Wedge(
			0.2,
			0.09,
			0.2,
			at(side * 0.1, 0.43, 0.03, 0, side * -90, 0),
			if side == 1 then paint.Roof else dark(paint.Roof, 0.08),
			{ Level = 2, Tag = "Roof" }
		)
	end
	b:Drum(0.022, 0.29, at(0, 0.37, 0.03, 0, 0, 90), LAND.WoodLight, L3)
	b:Drum(0.045, 0.1, at(0, 0.37, 0.03, 0, 0, 90), LAND.Path)
	-- The root it all came from, and the drop
	b:Drum(0.035, 0.08, at(0.03, 0.345, -0.05, 14, 0, 10), StyleConfig.Cave.Root)
	b.Pivots.Drop = at(0.03, 0.31, -0.05)
	b:Blob(0.034, 0.05, 0.034, at(0.03, 0.31, -0.05), light(LAND.Water, 0.35), { Level = 3, Joint = "Drop" })
	-- Buckets
	b:Drum(0.075, 0.075, at(-0.13, 0.055, -0.14), paint.Accent, L3)
	b:Drum(0.06, 0.01, at(-0.13, 0.095, -0.14), LAND.Water)
	b:Drum(0.06, 0.06, at(0.15, 0.045, -0.13, 0, 0, 0), LAND.WoodLight)
end

-- A mossy hill with a round door and crystals growing out of its top
function Own.Burrow(b, paint)
	local crystal, deep = rgb(142, 224, 236), rgb(186, 150, 240)
	b:Drum(0.43, 0.03, at(0, 0.004, 0.02), LAND.EarthDark, L3)
	b:Blob(0.45, 0.36, 0.42, at(0, 0.145, 0.02), LAND.Rock, { Level = 1, Tag = "Wall" })
	b:Blob(0.3, 0.2, 0.3, at(0.09, 0.075, -0.05), LAND.RockDark)
	b:Blob(0.32, 0.13, 0.3, at(-0.05, 0.28, 0.05, 0, 0, 14), LAND.Moss, { Level = 2, Tag = "Roof" })
	b:Blob(0.16, 0.08, 0.14, at(0.12, 0.23, -0.02, 0, 0, -28), LAND.Leaf, { Tag = "Roof" })
	-- Door and windows are round, like everything here
	b:Drum(0.17, 0.03, at(-0.045, 0.1, -0.17, 78), light(paint.Trim, 0.3), L3)
	b:Drum(0.135, 0.034, at(-0.045, 0.1, -0.174, 78), paint.Roof, L2)
	b:Ball(0.022, at(-0.01, 0.1, -0.194), GOLD)
	b:Drum(0.09, 0.03, at(0.1, 0.16, -0.155, 66), paint.Trim)
	b:Drum(0.07, 0.034, at(0.1, 0.16, -0.158, 66), GLASS, { Tag = "Window", Level = 2 })
	b:Drum(0.06, 0.034, at(-0.115, 0.215, -0.118, 58, 20, 0), GLASS, { Tag = "Window", Level = 3 })
	b:Block(0.13, 0.02, 0.07, at(-0.045, 0.015, -0.2), LAND.Path)
	-- Crystals
	b:Block(0.055, 0.2, 0.055, at(-0.02, 0.36, 0.06, 0, 30, -7), crystal, { Tag = "Crystal", Level = 1 })
	b:Block(0.045, 0.14, 0.045, at(0.045, 0.34, 0.05, 6, 10, -28), deep, { Tag = "Crystal", Level = 2 })
	b:Block(0.036, 0.11, 0.036, at(-0.08, 0.34, 0.07, 0, 50, 24), light(crystal, 0.3), { Tag = "Crystal", Level = 3 })
	b:Block(0.03, 0.1, 0.03, at(0.17, 0.07, -0.13, -14, 20, -20), deep, { Tag = "Crystal" })
	b:Block(0.024, 0.07, 0.024, at(0.195, 0.05, -0.1, 0, 40, -34), crystal, { Tag = "Crystal" })
	b:Drum(0.03, 0.09, at(-0.14, 0.34, 0.1), STONE_DARK, { Tag = "Roof" })
	b:Drum(0.045, 0.018, at(-0.14, 0.385, 0.1), STONE, { Tag = "Roof" })
end

-- An oven the shape of a kettle, fed by the golem's own pulse; the hammer keeps its time
function Own.HeartForge(b, paint)
	local brick, soot = rgb(186, 98, 78), rgb(84, 74, 82)
	b:Block(0.42, 0.04, 0.4, at(0, 0.005, 0), STONE_DARK, L1)
	b:Drum(0.28, 0.17, at(-0.05, 0.11, 0.05), brick, { Level = 1, Tag = "Wall" })
	b:Blob(0.28, 0.2, 0.28, at(-0.05, 0.195, 0.05), dark(brick, 0.1), { Level = 2, Tag = "Roof" })
	b:Drum(0.29, 0.02, at(-0.05, 0.19, 0.05), StyleConfig.Iron, L3)
	-- The mouth of the fire
	b:Drum(0.17, 0.05, at(-0.05, 0.105, -0.08, 90), STONE, L3)
	b:Drum(0.125, 0.056, at(-0.05, 0.105, -0.082, 90), FIRE, { Level = 1, Tag = "Lit" })
	b:Drum(0.07, 0.06, at(-0.05, 0.095, -0.083, 90), GOLD, { Tag = "Lit" })
	b:Drum(0.08, 0.2, at(-0.07, 0.365, 0.07, 0, 0, 5), soot, { Level = 2, Tag = "Roof" })
	b:Drum(0.105, 0.025, at(-0.079, 0.462, 0.07, 0, 0, 5), StyleConfig.Iron, { Level = 3, Tag = "Roof" })
	-- Pipes run to a small heart of glass on the side
	b:Drum(0.026, 0.13, at(0.085, 0.24, 0.06, 0, 0, 90), BRASS)
	b:Drum(0.026, 0.12, at(0.145, 0.19, 0.06), BRASS)
	b:Ball(0.085, at(0.145, 0.28, 0.06), rgb(255, 120, 110), { Level = 3, Tag = "Lit" })
	b:Drum(0.1, 0.02, at(0.145, 0.235, 0.06), BRASS)
	-- Anvil and hammer
	b:Drum(0.09, 0.07, at(0.12, 0.05, -0.1), LAND.Wood, L3)
	b:Block(0.13, 0.035, 0.06, at(0.12, 0.102, -0.1), StyleConfig.Iron, L2)
	b:Block(0.055, 0.02, 0.035, at(0.105, 0.126, -0.1), FIRE, { Tag = "Lit" })
	local grip = at(0.2, 0.16, -0.1)
	b.Pivots.Hammer = grip
	b:Block(0.12, 0.016, 0.016, grip * at(-0.05, 0.03, 0, 0, 0, -28), LAND.WoodLight, { Level = 3, Joint = "Hammer" })
	b:Block(0.04, 0.065, 0.04, grip * at(-0.1, 0.055, 0, 0, 0, -28), StyleConfig.Iron, { Level = 3, Joint = "Hammer" })
	-- Coal, and what it makes
	b:Blob(0.12, 0.07, 0.1, at(-0.15, 0.035, -0.14), StyleConfig.Dark)
	b:Block(0.07, 0.03, 0.035, at(0.02, 0.035, -0.165, 0, 12, 0), GOLD, L3)
	b:Block(0.07, 0.03, 0.035, at(0.025, 0.062, -0.163, 0, -6, 0), light(GOLD, 0.25))
	b:Block(0.09, 0.09, 0.02, at(-0.17, 0.09, 0.14, 0, 30, 0), paint.Roof)
end

-- A stage under a shell of arches, one inside the other, and a choir of three
function Own.EchoHall(b, paint)
	b:Block(0.42, 0.04, 0.4, at(0, 0.005, 0), STONE_DARK, L1)
	local arches = {
		{ 0.42, paint.Roof, 1 },
		{ 0.345, light(paint.Roof, 0.35), 2 },
		{ 0.27, paint.Accent, 3 },
		{ 0.195, light(paint.Accent, 0.5), 2 },
		{ 0.12, dark(paint.Roof, 0.35), 4 },
	}
	for i, arch in arches do
		-- Discs half under the ground, each one a bit nearer: seen from the front, a shell
		local wide = arch[1] :: number
		b:Drum(
			wide,
			0.05,
			at(0, 0.24 - (i - 1) * 0.02, 0.16 - i * 0.022, 90),
			arch[2] :: Color3,
			{ Level = arch[3] :: number, Tag = if i == 1 then "Wall" else "Roof" }
		)
	end
	b:Block(0.42, 0.21, 0.12, at(0, 0.115, 0.13), dark(paint.Roof, 0.14), { Level = 2, Tag = "Wall" })
	b:Block(0.36, 0.05, 0.2, at(0, 0.045, -0.03), LAND.WoodLight, L2)
	b:Block(0.3, 0.02, 0.05, at(0, 0.03, -0.155), LAND.Path)
	for _, side in { -1, 1 } do
		b:Drum(0.045, 0.34, at(side * 0.185, 0.19, 0.03), CREAM, L3)
		b:Ball(0.062, at(side * 0.185, 0.38, 0.03), GOLD, { Level = 3, Tag = "Lit" })
	end
	-- The choir, mouths open
	for i, x in { 0, -0.095, 0.095 } do
		local tall = if i == 1 then 0.105 else 0.085
		local coat = ({ paint.Accent, rgb(92, 142, 210), rgb(120, 190, 120) })[i]
		local joint = if i == 1 then "SingA" else "SingB"
		b.Pivots[joint] = b.Pivots[joint] or at(x, 0.07, -0.05)
		local options: Kit.Options = { Level = if i == 1 then 3 else 4, Joint = joint }
		b:Drum(0.052, tall, at(x, 0.07 + tall / 2, -0.05), coat, options)
		b:Ball(0.056, at(x, 0.085 + tall, -0.05), rgb(250, 212, 172), options)
		b:Ball(0.015, at(x, 0.07 + tall, -0.075), StyleConfig.Dark, { Joint = joint })
	end
	-- A string of notes over the stage
	for i = -2, 2 do
		b:Ball(0.03, at(i * 0.066, 0.3 + 0.012 * i * i, 0.0), light(GOLD, 0.3), { Tag = "Lit" })
	end
	b:Drum(0.012, 0.075, at(0.0, 0.07, -0.13), StyleConfig.Iron)
	b:Block(0.07, 0.045, 0.01, at(0.0, 0.11, -0.135, -25), WHITE)
end

-- Low versions ----------------------------------------------------------------------------------------------------

local Low: { [string]: Painter } = {}

-- The tall house lies down: two floors and a flat attic with a round window
function Low.Cottage(b, paint)
	local timber = paint.Trim
	b:Block(0.36, 0.17, 0.3, at(0, 0.08, 0.02), STONE, { Level = 1, Tag = "Wall" })
	b:Block(0.4, 0.025, 0.34, at(0, 0.17, 0.015), timber, L3)
	b:Block(0.37, 0.15, 0.31, at(0.004, 0.25, 0.015, 0, 0, -1.5), paint.Wall, { Level = 1, Tag = "Wall" })
	for _, side in { -1, 1 } do
		b:Wedge(
			0.37,
			0.13,
			0.215,
			at(side * 0.1075, 0.385, 0.01, 0, side * -90, 0),
			if side == 1 then paint.Roof else dark(paint.Roof, 0.07),
			{ Level = 1, Tag = "Roof" }
		)
	end
	b:Block(0.05, 0.03, 0.39, at(0, 0.45, 0.01), paint.RoofDark, { Tag = "Roof" })
	b:Drum(0.085, 0.02, at(0, 0.375, -0.176, 90), light(timber, 0.25), { Tag = "Roof" })
	b:Drum(0.06, 0.024, at(0, 0.375, -0.178, 90), GLASS, { Tag = "Window", Level = 3 })
	b:Block(0.1, 0.14, 0.02, at(0.07, 0.07, -0.132), light(timber, 0.25))
	b:Block(0.075, 0.125, 0.02, at(0.07, 0.065, -0.14), dark(timber, 0.25), L3)
	b:Block(0.08, 0.06, 0.02, at(-0.08, 0.095, -0.132), GLASS, { Tag = "Window", Level = 2 })
	for i, x in { -0.115, 0.115, 0 } do
		b:Block(0.06, 0.08, 0.02, at(x, 0.255, -0.142), GLASS, {
			Tag = "Window",
			Level = if i == 1 then 2 elseif i == 2 then 3 else 4,
		})
	end
	b:Block(0.02, 0.08, 0.09, at(0.19, 0.25, 0.02), GLASS, { Tag = "Window" })
	b:Block(0.3, 0.025, 0.035, at(0, 0.2, -0.155), LAND.Blossom, L3)
	b:Block(0.055, 0.12, 0.055, at(-0.12, 0.42, 0.09), STONE_DARK, { Tag = "Roof", Level = 3 })
end

-- One floor of the lighthouse is enough for a room
function Low.Lantern(b, paint)
	b:Drum(0.34, 0.05, at(0, 0.005, 0), STONE_DARK, L3)
	b:Drum(0.24, 0.07, at(0, 0.055, 0), STONE, { Level = 3, Tag = "Wall" })
	b:Drum(0.17, 0.17, at(0, 0.13, 0), paint.Wall, { Level = 1, Tag = "Wall" })
	b:Drum(0.176, 0.05, at(0, 0.165, 0), paint.Roof, { Level = 2, Tag = "Wall" })
	b:Drum(0.23, 0.022, at(0, 0.222, 0), paint.Trim, L2)
	b:Drum(0.145, 0.14, at(0, 0.3, 0), StyleConfig.Straw, { Level = 1, Tag = "Glow" })
	for i = 0, 3 do
		b:Block(0.016, 0.15, 0.016, at(0, 0, 0, 0, 45 + i * 90, 0) * at(0, 0.3, 0.085), paint.Trim, nil)
	end
	b:Drum(0.23, 0.03, at(0, 0.385, 0), paint.RoofDark, { Level = 3, Tag = "Roof" })
	b:Drum(0.165, 0.035, at(0, 0.415, 0), paint.Roof, { Level = 1, Tag = "Roof" })
	b:Drum(0.095, 0.03, at(0, 0.445, 0), light(paint.Roof, 0.1), { Tag = "Roof" })
	b:Ball(0.045, at(0, 0.47, 0), StyleConfig.Straw, { Tag = "Roof" })
	b:Block(0.07, 0.105, 0.02, at(0, 0.075, -0.112), dark(paint.Trim, 0.2), L3)
	-- Small ones for the way home
	for _, side in { -1, 1 } do
		b:Drum(0.014, 0.1, at(side * 0.15, 0.06, -0.12), StyleConfig.Dark)
		b:Ball(0.05, at(side * 0.15, 0.125, -0.12), StyleConfig.Straw, { Tag = "Glow" })
	end
end

-- The garden that naps, under a tree that has learned to keep its head down
function Low.DreamGarden(b, paint)
	local plum, rose, lilac = rgb(164, 104, 192), rgb(248, 168, 206), rgb(212, 172, 240)
	local bark = rgb(126, 84, 88)
	b:Drum(0.42, 0.05, at(0, 0.004, 0), rgb(120, 184, 116), L1)
	b:Drum(0.3, 0.052, at(-0.02, 0.006, -0.03), rgb(176, 214, 140))
	b:Drum(0.085, 0.27, at(0.1, 0.14, 0.09, 0, 0, 10), bark, { Level = 1, Tag = "Wall" })
	b:Drum(0.045, 0.2, at(0.0, 0.27, 0.08, 0, 0, 62), bark)
	b:Blob(0.4, 0.17, 0.32, at(0.02, 0.36, 0.06), plum, { Level = 1, Tag = "Roof" })
	b:Blob(0.24, 0.13, 0.24, at(-0.1, 0.33, 0.02), rose, { Level = 2, Tag = "Roof" })
	b:Blob(0.24, 0.13, 0.24, at(0.08, 0.42, 0.05), lilac, { Level = 2, Tag = "Roof" })
	b:Blob(0.16, 0.11, 0.16, at(0.14, 0.33, -0.05), rose, { Level = 3, Tag = "Roof" })
	b:Blob(0.13, 0.09, 0.13, at(-0.03, 0.42, -0.02), light(rose, 0.3), { Tag = "Roof" })
	for i, x in { -0.13, 0.17, -0.03, 0.09 } do
		b:Blob(0.035, 0.12, 0.035, at(x, 0.255, if i % 2 == 0 then -0.08 else 0), if i % 2 == 0 then rose else lilac, {
			Tag = "Roof",
		})
	end
	-- The moon hangs from a branch here
	local moon = at(-0.115, 0.24, -0.13, 0, 0, 25)
	b.Pivots.Moon = moon
	b:Ball(0.11, moon, GOLD, { Level = 1, Until = 1, Tag = "Glow", Joint = "Moon" })
	for i = -2, 2 do
		local ends = math.abs(i)
		b:Blob(
			0.07,
			0.046 - ends * 0.011,
			0.04,
			moon * at(0, 0, 0, 0, 0, -90 + i * 43) * at(0, 0.064, 0),
			light(GOLD, 0.2),
			{ Level = 2, Tag = "Glow", Joint = "Moon" }
		)
	end
	b:Block(0.006, 0.09, 0.006, at(-0.13, 0.32, -0.12), WHITE)
	-- Someone is asleep in the hammock
	b:Drum(0.026, 0.17, at(-0.185, 0.085, -0.03, 0, 0, 8), LAND.Wood, L3)
	local hammock = at(-0.05, 0.11, 0.0, 0, -28, -4)
	b:Blob(0.25, 0.045, 0.1, hammock, paint.Accent, L2)
	b:Blob(0.13, 0.055, 0.075, hammock * at(0.015, 0.025, 0), rgb(98, 150, 214))
	b:Ball(0.05, hammock * at(-0.075, 0.032, 0), rgb(255, 219, 186))
	b:Block(0.1, 0.045, 0.16, at(0.12, 0.05, -0.12, 0, 16, 0), LAND.WoodLight, L3)
	b:Block(0.104, 0.03, 0.105, at(0.114, 0.07, -0.1, 0, 16, 0), plum, L3)
	b:Blob(0.08, 0.035, 0.05, at(0.137, 0.08, -0.172, 0, 16, 0), WHITE)
	b:Blob(0.09, 0.05, 0.07, at(-0.02, 0.045, -0.17, 0, 20, 0), rose)
	for i, place in { Vector3.new(-0.16, 0, 0.12), Vector3.new(0.0, 0, 0.17) } do
		b:Drum(0.026, 0.07, CFrame.new(place + Vector3.new(0, 0.055, 0)), CREAM)
		b:Blob(0.08, 0.045, 0.08, CFrame.new(place + Vector3.new(0, 0.095, 0)), StyleConfig.Straw, {
			Level = if i == 1 then 3 else 4,
			Tag = "Glow",
		})
	end
end

return table.freeze({ Own = table.freeze(Own), Low = table.freeze(Low) })
