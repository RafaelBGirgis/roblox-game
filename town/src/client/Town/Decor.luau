--!strict
-- The small things people put up in their caves (BuildingConfig.Decor). Same rules as BuildingModels: body units, the
-- plot's ground at the origin, front towards -Z. Each keeps to its Fit, a cell being 0.153 wide and 0.155 high; what
-- hangs starts at the ceiling of its cell, HIGH above the origin, and reaches down from there.
--
-- Named joints move in TownRenderer.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local StyleConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.StyleConfig)

local Kit = require(script.Parent.Kit)
local Wonders = require(script.Parent.Wonders)

type Paint = Wonders.Paint
type Painter = (b: Kit.Sketch, paint: Paint) -> ()

local at, hash = Kit.At, Kit.Hash
local rgb = Color3.fromRGB
local LAND, CAVE = StyleConfig.Land, StyleConfig.Cave
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new(0, 0, 0)
local HIGH = 0.155
local WALL = 0.255 -- the back of the cave, from the middle of a plot
local LAMP = rgb(255, 184, 84)

local L1: Kit.Options = { Level = 1 }
local L2: Kit.Options = { Level = 2 }
local L3: Kit.Options = { Level = 3 }

local function light(color: Color3, amount: number): Color3
	return color:Lerp(WHITE, amount)
end

local function dark(color: Color3, amount: number): Color3
	return color:Lerp(BLACK, amount)
end

-- A pool of light on the wall behind, brighter towards the middle; rock in front of it cuts it off by itself
local function pool(b: Kit.Sketch, paint: Paint, y: number, wide: number, color: Color3)
	for i = 1, 3 do
		b:Drum(
			wide * (1.3 - i * 0.3),
			0.004,
			-- No two of them at the same depth, or they would flicker
			at(0, y, WALL - 0.02 - i * 0.002 - paint.Variant % 7 * 0.0003, 90),
			color,
			{ Level = i + 1, Tag = "Lit", Transparency = 0.93 }
		)
	end
end

local Decor: { [string]: Painter } = {}

-- A round lantern on a chain, swaying a little
function Decor.CaveLamp(b, paint)
	local z = -0.06
	b:Drum(0.05, 0.03, at(0, HIGH - 0.012, z), StyleConfig.Iron, L1)
	b.Pivots.Lamp = at(0, HIGH - 0.02, z)
	local function part(level: number, tag: string?): Kit.Options
		return { Level = level, Joint = "Lamp", Tag = tag }
	end
	b:Ball(0.078, at(0, 0.062, z), LAMP, part(1, "Lit"))
	b:Drum(0.009, 0.05, at(0, 0.122, z), StyleConfig.Iron, part(3))
	b:Drum(0.07, 0.018, at(0, 0.1, z), StyleConfig.Iron, part(2))
	b:Drum(0.04, 0.014, at(0, 0.112, z), StyleConfig.Iron, part(4))
	b:Drum(0.052, 0.014, at(0, 0.024, z), StyleConfig.Iron, part(3))
	for i = 0, 2 do
		b:Block(0.007, 0.076, 0.007, at(0, 0.062, z, 0, i * 120 + 30, 0) * at(0, 0, -0.037), StyleConfig.Iron, part(4))
	end
	pool(b, paint, 0.04, 0.62, LAMP)
end

-- A family of mushrooms with light under their hats
function Decor.GlowCaps(b, paint)
	local teal, violet = CAVE.Shine, rgb(186, 134, 255)
	b:Blob(0.14, 0.035, 0.13, at(0, 0.006, -0.05), LAND.MossDark, L2)
	local spots = {
		{ -0.012, -0.03, 0.082, 0.078, teal, 1 },
		{ 0.042, -0.08, 0.045, 0.054, violet, 2 },
		{ -0.05, -0.085, 0.034, 0.046, light(teal, 0.35), 3 },
		{ 0.038, 0.0, 0.055, 0.044, teal, 4 },
	}
	for i, spot in spots do
		local x, z, tall, wide = spot[1] :: number, spot[2] :: number, spot[3] :: number, spot[4] :: number
		local color, level = spot[5] :: Color3, spot[6] :: number
		b:Drum(wide * 0.24, tall, at(x, tall / 2, z, 0, 0, i * 5 - 12), CAVE.Stem, { Level = math.max(level, 2) })
		b:Blob(wide, wide * 0.62, wide, at(x, tall, z), color, { Level = level, Tag = "Lit" })
		b:Ball(wide * 0.2, at(x - wide * 0.2, tall + wide * 0.2, z - wide * 0.26), WHITE, { Tag = "Lit" })
	end
	pool(b, paint, 0.06, 0.42, teal)
end

-- Two beds, two sleepers; the one below has his mouth open
function Decor.Bunk(b, paint)
	local wood = LAND.Wood
	for _, sx in { -1, 1 } do
		b:Block(0.016, 0.27, 0.016, at(sx * 0.063, 0.135, -0.13), wood, L3)
		b:Block(0.016, 0.29, 0.016, at(sx * 0.063, 0.145, 0.12), wood)
	end
	for i, y in { 0.055, 0.185 } do
		local blanket = if i == 1 then paint.Roof else paint.Accent
		b:Block(0.142, 0.018, 0.27, at(0, y, -0.005), LAND.WoodLight, { Level = i })
		b:Block(0.122, 0.028, 0.25, at(0, y + 0.02, -0.005), light(blanket, 0.75), { Level = if i == 1 then 1 else 2 })
		b:Blob(0.12, 0.062, 0.2, at(0, y + 0.036, 0.03), blanket, { Level = 2 })
		-- Heads towards us: they like to see who comes
		b:Blob(0.1, 0.026, 0.05, at(0, y + 0.038, -0.105), WHITE, { Level = 3 })
		b:Ball(0.05, at(0.006, y + 0.06, -0.1), rgb(250, 212, 172), { Level = 3 })
		b:Ball(0.05, at(0.006, y + 0.07, -0.092), if i == 1 then rgb(120, 72, 48) else rgb(232, 176, 74))
	end
	b:Ball(0.013, at(0.006, 0.108, -0.124), StyleConfig.Dark)
	for i = 1, 3 do
		b:Block(0.05, 0.009, 0.009, at(0.036, 0.03 + i * 0.045, -0.142), LAND.WoodLight)
	end
end

-- Crooked, full, with a rolled-up map on top
function Decor.Bookshelf(b, paint)
	local z = 0.02
	b:Block(0.142, 0.255, 0.02, at(0, 0.13, z + 0.04), dark(LAND.Wood, 0.35), L1)
	for _, side in { -1, 1 } do
		b:Block(0.014, 0.265, 0.09, at(side * 0.066, 0.1325, z), LAND.Wood, L2)
	end
	local colors =
		{ paint.Roof, paint.Accent, rgb(92, 142, 210), rgb(120, 170, 100), rgb(236, 214, 160), rgb(178, 104, 160) }
	for shelf = 0, 3 do
		b:Block(
			0.14,
			0.012,
			0.088,
			at(0, 0.012 + shelf * 0.083, z),
			LAND.WoodLight,
			{ Level = if shelf % 3 == 0 then 2 else 3 }
		)
	end
	for shelf = 0, 2 do
		local x = -0.055
		local ground = 0.018 + shelf * 0.083
		-- As one block from further away
		b:Block(0.1, 0.055, 0.05, at(-0.006, ground + 0.028, z), colors[shelf + 1], { Level = 1, Until = 3 })
		for i = 1, 5 do
			local wide, tall = 0.014 + hash(shelf * 7 + i) * 0.008, 0.045 + hash(shelf * 5 + i * 3) * 0.02
			b:Block(
				wide,
				tall,
				0.055,
				at(x + wide / 2, ground + tall / 2, z - 0.01, 0, 0, if i == 5 then 12 else 0),
				colors[(shelf * 2 + i) % #colors + 1]
			)
			x += wide + 0.003
		end
	end
	b:Drum(0.026, 0.11, at(0, 0.276, z - 0.01, 0, 14, 90), rgb(244, 226, 182), L3)
	b:Drum(0.028, 0.014, at(0, 0.276, z - 0.01, 0, 14, 90), paint.Roof)
end

-- A table for eleven, set for twelve
function Decor.LongTable(b, paint)
	b:Block(0.41, 0.018, 0.13, at(0, 0.082, -0.02), LAND.WoodLight, L1)
	b:Block(0.4, 0.006, 0.055, at(0, 0.093, -0.02), paint.Accent, L3)
	for _, side in { -1, 1 } do
		b:Block(0.026, 0.075, 0.1, at(side * 0.16, 0.038, -0.02), LAND.Wood, L2)
		b:Block(0.37, 0.013, 0.04, at(0, 0.042, -0.02 + side * 0.115), LAND.Wood, { Level = if side < 0 then 2 else 3 })
		b:Block(0.02, 0.04, 0.03, at(side * 0.14, 0.02, -0.135), LAND.Wood)
	end
	-- A cake, bread, soup, and mugs
	b:Drum(0.066, 0.02, at(0, 0.104, -0.02), rgb(255, 214, 190), L2)
	b:Drum(0.07, 0.01, at(0, 0.115, -0.02), rgb(236, 96, 110), L3)
	b:Ball(0.016, at(0, 0.125, -0.02), rgb(255, 70, 70))
	b:Blob(0.075, 0.034, 0.045, at(-0.1, 0.106, -0.02, 0, 24, 0), rgb(218, 146, 76), L3)
	b:Drum(0.055, 0.022, at(0.1, 0.102, -0.02), StyleConfig.Iron, L3)
	b:Drum(0.045, 0.006, at(0.1, 0.114, -0.02), rgb(240, 150, 60))
	for i, x in { -0.17, -0.055, 0.05, 0.165 } do
		b:Drum(
			0.018,
			0.026,
			at(x, 0.104, if i % 2 == 0 then -0.065 else 0.022),
			if i % 2 == 0 then paint.Roof else WHITE
		)
	end
	b:Drum(0.01, 0.03, at(-0.045, 0.106, -0.005), WHITE)
	b:Ball(0.013, at(-0.045, 0.126, -0.005), LAMP, { Tag = "Lit" })
end

-- Clear water in a ring of pebbles, a lily, and Admiral
function Decor.Pond(b, _paint)
	local water = LAND.Water
	b:Blob(0.45, 0.05, 0.34, at(0, 0.002, -0.03), StyleConfig.StoneDark, L1)
	b:Drum(0.31, 0.012, at(0, 0.026, -0.03), dark(water, 0.25), { Level = 1, Tag = "Water" })
	b:Drum(0.2, 0.013, at(0.01, 0.0265, -0.035), water, { Level = 3, Tag = "Water" })
	for i = 0, 8 do
		local turn = i * 40 + hash(i) * 14
		local size = 0.045 + hash(i + 5) * 0.028
		b:Blob(
			size * 1.3,
			size * 0.9,
			size,
			at(0, 0, -0.03, 0, turn, 0) * at(0, 0.024, -0.165) * at(0, 0, 0, 0, hash(i) * 90, 0),
			if i % 3 == 0 then StyleConfig.StoneDark else light(StyleConfig.Stone, hash(i) * 0.2),
			{ Level = if i % 2 == 0 then 3 else 4 }
		)
	end
	b.Pivots.Fish = at(0, 0.034, -0.03)
	b:Blob(0.062, 0.024, 0.03, at(0, 0.034, -0.105), rgb(255, 132, 52), { Level = 2, Joint = "Fish" })
	b:Wedge(0.008, 0.028, 0.026, at(-0.038, 0.036, -0.105, 0, 90, 0), rgb(255, 170, 96), { Level = 3, Joint = "Fish" })
	b:Drum(0.055, 0.006, at(0.07, 0.035, 0.02), LAND.Leaf, L3)
	b:Drum(0.04, 0.006, at(0.02, 0.035, 0.05), LAND.LeafLight)
	b:Blob(0.026, 0.022, 0.026, at(0.07, 0.044, 0.02), LAND.Blossom)
	for i, x in { -0.165, -0.15, -0.178 } do
		b:Drum(
			0.007,
			0.1 + i * 0.012,
			at(x, 0.06, 0.07 + i * 0.012, 0, 0, i * 6 - 10),
			LAND.MossDark,
			{ Level = if i == 1 then 3 else 4 }
		)
		b:Drum(0.014, 0.03, at(x - 0.002, 0.108, 0.07 + i * 0.012, 0, 0, i * 6 - 10), rgb(122, 78, 52))
	end
end

-- Long feathers of green; the tips glow a little where the light has been
function Decor.Fern(b, _paint)
	local z = -0.05
	b:Blob(0.075, 0.035, 0.075, at(0, 0.008, z), LAND.EarthDark, L3)
	for i = 0, 6 do
		local side = i - 3
		local color = if i % 2 == 0 then LAND.Leaf else LAND.LeafLight
		local long = 0.135 - math.abs(side) * 0.012
		local stem = at(side * 0.004, 0.008, z + (i % 2) * 0.03, if i % 2 == 0 then -12 else 10, 0, side * -13)
		b:Blob(
			0.034,
			long,
			0.012,
			stem * at(0, long / 2, 0),
			color,
			{ Level = if i == 3 then 1 elseif i % 2 == 1 then 2 else 3 }
		)
		b:Ball(0.013, stem * at(0, long * 0.98, 0), rgb(214, 255, 150), { Tag = "Lit" })
	end
end

-- Your colours under a rail, with a heart on them
function Decor.Banner(b, paint)
	local z = -0.02
	b:Drum(0.018, 0.146, at(0, HIGH - 0.022, z, 0, 0, 90), LAND.WoodLight, L1)
	b.Pivots.Cloth = at(0, HIGH - 0.022, z)
	local function part(level: number, tag: string?): Kit.Options
		return { Level = level, Joint = "Cloth", Tag = tag }
	end
	local top = HIGH - 0.026
	b:Block(0.118, 0.2, 0.01, at(0, top - 0.1, z - 0.003), paint.Roof, part(1))
	-- A swallowtail: two points
	for _, side in { -1, 1 } do
		b:Wedge(0.01, 0.046, 0.059, at(side * 0.0295, top - 0.222, z - 0.003, 180, side * 90, 0), paint.Roof, part(3))
		b:Block(0.01, 0.2, 0.012, at(side * 0.05, top - 0.1, z - 0.004), light(paint.Accent, 0.2), part(4))
		b:Blob(0.034, 0.034, 0.012, at(side * 0.0125, top - 0.084, z - 0.009), light(paint.Accent, 0.35), part(4))
		b:Ball(0.024, at(side * 0.074, HIGH - 0.022, z), StyleConfig.Straw)
	end
	b:Block(0.034, 0.034, 0.012, at(0, top - 0.1, z - 0.0085, 0, 0, 45), light(paint.Accent, 0.35), part(2))
	b:Block(0.118, 0.014, 0.012, at(0, top - 0.165, z - 0.004), paint.Accent, part(3))
end

-- Two ropes and a plank, always still moving from the last one who jumped off
function Decor.Swing(b, paint)
	local z = -0.04
	b:Drum(0.03, 0.14, at(0, HIGH - 0.012, z, 0, 0, 90), LAND.Wood, L1)
	b.Pivots.Seat = at(0, HIGH - 0.012, z)
	for _, side in { -1, 1 } do
		b:Drum(0.009, 0.23, at(side * 0.048, HIGH - 0.127, z), rgb(226, 200, 150), { Level = 2, Joint = "Seat" })
		b:Ball(0.02, at(side * 0.048, HIGH - 0.252, z), rgb(200, 168, 118), { Joint = "Seat" })
		b:Drum(0.036, 0.012, at(side * 0.048, HIGH - 0.012, z, 0, 0, 90), rgb(226, 200, 150))
	end
	b:Block(0.13, 0.016, 0.06, at(0, HIGH - 0.24, z), LAND.WoodLight, { Level = 1, Joint = "Seat" })
	b:Blob(0.084, 0.024, 0.052, at(0, HIGH - 0.228, z), paint.Accent, { Level = 3, Joint = "Seat" })
	for i = -1, 1 do
		b:Blob(0.02, 0.026, 0.01, at(i * 0.04, HIGH - 0.026, z - 0.016), LAND.Leaf)
	end
end

-- You, one twentieth of the size, looking braver
function Decor.Statue(b, paint)
	local kind = paint.Golem
	local stone, shade, moss = kind.Stone, kind.Dark, kind.Accent
	local z = -0.03
	b:Block(0.136, 0.034, 0.13, at(0, 0.017, z), StyleConfig.StoneDark, L1)
	b:Block(0.112, 0.026, 0.108, at(0, 0.046, z), StyleConfig.Stone, L2)
	b:Block(0.05, 0.016, 0.004, at(0, 0.046, z - 0.056), StyleConfig.Straw)
	for _, side in { -1, 1 } do
		b:Block(0.036, 0.046, 0.042, at(side * 0.026, 0.082, z), shade, L3)
		b:Block(0.03, 0.088, 0.036, at(side * 0.058, 0.142, z - 0.004, 0, 0, side * 5), stone, L3)
		b:Block(0.036, 0.034, 0.042, at(side * 0.061, 0.094, z - 0.006), light(stone, 0.08))
		b:Block(0.013, 0.013, 0.006, at(side * 0.014, 0.23, z - 0.036), kind.Glow, { Tag = "Lit", Level = 3 })
	end
	b:Block(0.096, 0.086, 0.066, at(0, 0.146, z), stone, L1)
	b:Block(0.05, 0.05, 0.01, at(0, 0.148, z - 0.031), dark(shade, 0.4), L3)
	b:Block(0.02, 0.02, 0.012, at(0, 0.156, z - 0.034, 0, 0, 45), kind.Glow, { Tag = "Lit", Level = 2 })
	b:Block(0.066, 0.058, 0.062, at(0, 0.222, z), stone, L2)
	b:Block(0.032, 0.007, 0.006, at(0, 0.21, z - 0.033), shade)
	b:Blob(0.078, 0.024, 0.074, at(0, 0.254, z), moss, L3)
	b:Drum(0.007, 0.02, at(0.01, 0.265, z), LAND.Wood)
	b:Ball(0.024, at(0.012, 0.276, z), LAND.LeafLight)
end

return table.freeze(Decor)
