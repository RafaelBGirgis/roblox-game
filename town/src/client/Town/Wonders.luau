--!strict
-- The six wonders: one for each culture, far taller and richer than a house. Same rules as BuildingModels: body units,
-- the origin is the middle of the plot's ground, the front looks towards -Z, and shapes name their level of detail.
-- What stands higher than 0.5 stays in front of Z = 0.1, so that it clears the shelf above on the giant's back.
--
-- Named joints turn or bob in TownRenderer.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GolemConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.GolemConfig)
local StyleConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.StyleConfig)

local Kit = require(script.Parent.Kit)

-- What a building is drawn with
export type Paint = {
	Roof: Color3,
	RoofDark: Color3,
	Wall: Color3,
	Trim: Color3,
	Accent: Color3,
	Variant: number,
	Golem: GolemConfig.Kind,
}

local at = Kit.At
local rgb = Color3.fromRGB
local LAND = StyleConfig.Land
local GLASS = StyleConfig.WindowDay

local WHITE = Color3.new(1, 1, 1)
local GOLD = rgb(255, 200, 66)
local BRASS = rgb(230, 178, 88)
local SAND = rgb(232, 204, 152)

local function light(color: Color3, amount: number): Color3
	return color:Lerp(WHITE, amount)
end

local function dark(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

local L1: Kit.Options = { Level = 1 }
local L2: Kit.Options = { Level = 2 }
local L3: Kit.Options = { Level = 3 }

local Wonders: { [string]: (b: Kit.Sketch, paint: Paint) -> () } = {}

-- A stepped temple that carries a sun with turning rays; bread cools on the steps
function Wonders.SunTemple(b, paint)
	local cream = light(paint.Wall, 0.25)
	local orange = rgb(240, 138, 46)
	b:Block(0.42, 0.06, 0.42, at(0, 0.01, 0), dark(SAND, 0.12), L1)
	b:Block(0.36, 0.055, 0.35, at(0, 0.065, 0.015), SAND, L2)
	b:Block(0.3, 0.05, 0.28, at(0, 0.115, 0.03), light(SAND, 0.25), L3)
	b:Wedge(0.13, 0.13, 0.13, at(0, 0.09, -0.145), cream, L3)
	b:Block(0.21, 0.29, 0.17, at(0, 0.2, 0.045), paint.Wall, { Level = 1, Tag = "Wall" })
	b:Block(0.075, 0.13, 0.02, at(0, 0.205, -0.045), StyleConfig.Straw, { Level = 2, Tag = "Window" })
	for i, x in { -0.12, 0.12, -0.062, 0.062 } do
		b:Drum(0.036, 0.21, at(x, 0.24, -0.09), cream, { Level = if i <= 2 then 3 else 4, Tag = "Wall" })
	end
	b:Block(0.31, 0.04, 0.27, at(0, 0.36, 0), orange, { Level = 1, Tag = "Roof" })
	b:Block(0.24, 0.045, 0.2, at(0, 0.4, 0.005), cream, { Tag = "Roof" })
	b:Block(0.17, 0.045, 0.14, at(0, 0.442, 0.005), orange, { Tag = "Roof" })
	b:Drum(0.05, 0.2, at(0, 0.47, 0), paint.Accent, { Level = 1, Tag = "Roof" })
	-- The sun looks out over the island
	local sun = at(0, 0.7, -0.01)
	b.Pivots.Sun = sun
	b:Drum(0.27, 0.05, sun * at(0, 0, 0, 90), GOLD, { Level = 1, Tag = "Glow" })
	b:Drum(0.2, 0.062, sun * at(0, 0, 0, 90), light(GOLD, 0.35), { Level = 3, Tag = "Roof" })
	for i = 0, 3 do
		b:Block(
			0.42,
			0.05,
			0.022,
			sun * at(0, 0, 0, 0, 0, 22.5 + i * 45),
			if i % 2 == 0 then orange else paint.Accent,
			{ Level = 2, Joint = "Sun" }
		)
	end
	for _, x in { -0.045, 0.045 } do
		b:Block(0.016, 0.034, 0.01, sun * at(x, 0.02, -0.033), StyleConfig.Dark, { Tag = "Roof" })
	end
	for _, side in { -1, 1 } do
		b:Block(0.045, 0.014, 0.01, sun * at(side * 0.02, -0.037, -0.033, 0, 0, side * 24), StyleConfig.Dark, {
			Tag = "Roof",
		})
	end
	-- Fire bowls, loaves and sheaves
	for _, side in { -1, 1 } do
		b:Drum(0.065, 0.045, at(side * 0.165, 0.11, -0.13), paint.Accent)
		b:Ball(0.06, at(side * 0.165, 0.15, -0.13), StyleConfig.Straw, { Level = 3, Tag = "Glow" })
		b:Blob(0.08, 0.045, 0.045, at(side * 0.12, 0.055, -0.185, 0, side * 20, 0), rgb(214, 142, 74))
		b:Drum(0.055, 0.1, at(side * 0.17, 0.13, 0.12, 0, 0, side * -8), StyleConfig.Straw)
	end
end

-- Pipes that catch a shower and sing, under a cloud of their own
function Wonders.RainOrgan(b, paint)
	local wood = rgb(142, 92, 74)
	local blue = paint.Roof
	b:Drum(0.42, 0.05, at(0, 0.005, 0), StyleConfig.Stone, L1)
	b:Block(0.37, 0.2, 0.15, at(0, 0.12, 0.08), wood, { Level = 1, Tag = "Wall" })
	b:Block(0.4, 0.03, 0.18, at(0, 0.225, 0.08), light(wood, 0.25))
	-- Seven pipes, tallest in the middle
	for i, height in { 0.24, 0.36, 0.5, 0.6, 0.5, 0.36, 0.24 } do
		local x = (i - 4) * 0.056
		local even = i % 2 == 0
		local level = if even then 1 elseif i == 3 or i == 5 then 2 else 3
		local color = if even then BRASS else light(blue, 0.3)
		local z = 0.05 + math.abs(i - 4) * 0.012
		b:Drum(0.055, height, at(x, 0.23 + height / 2, z), color, { Level = level, Tag = "Wall" })
		b:Drum(
			0.085,
			0.03,
			at(x, 0.23 + height, z),
			if even then blue else BRASS,
			{ Level = if even then 2 else 4, Tag = "Roof" }
		)
		b:Block(0.028, 0.035, 0.012, at(x, 0.285, z - 0.025), StyleConfig.Dark, { Level = 4 })
	end
	for _, side in { -1, 1 } do
		b:Ball(0.075, at(side * 0.19, 0.25, 0.07), GOLD, { Level = 4 })
	end
	-- Keyboard and stool
	b:Block(0.28, 0.03, 0.09, at(0, 0.125, -0.03), light(wood, 0.12))
	b:Block(0.25, 0.014, 0.06, at(0, 0.145, -0.035), WHITE, L2)
	b:Block(0.22, 0.014, 0.028, at(0, 0.152, -0.02), StyleConfig.Dark)
	b:Drum(0.07, 0.07, at(0.03, 0.055, -0.12), paint.Accent)
	-- The last note runs into a basin
	b:Drum(0.14, 0.05, at(-0.125, 0.045, -0.12), StyleConfig.StoneDark, L3)
	b:Drum(0.115, 0.012, at(-0.125, 0.068, -0.12), LAND.Water, { Level = 3, Tag = "Water" })
	b:Block(0.03, 0.16, 0.016, at(-0.155, 0.13, -0.045, -14), LAND.Water, { Tag = "Water" })
	-- The cloud
	local cloud = at(0, 1.02, 0.02)
	b.Pivots.Cloud = cloud
	b:Blob(0.34, 0.12, 0.2, cloud, light(blue, 0.82), { Level = 1, Joint = "Cloud" })
	b:Blob(0.2, 0.17, 0.17, cloud * at(-0.05, 0.05, 0), WHITE, { Level = 2, Joint = "Cloud" })
	b:Blob(0.15, 0.12, 0.15, cloud * at(0.09, 0.035, -0.01), light(blue, 0.9), { Level = 3, Joint = "Cloud" })
	for i, x in { -0.1, 0.06, -0.02, 0.12 } do
		b:Block(
			0.014,
			0.07,
			0.014,
			cloud * at(x, -0.1 - (i % 2) * 0.03, -0.05 + (i % 3) * 0.04),
			LAND.Water,
			{ Level = if i == 1 then 3 else 4, Joint = "Cloud" }
		)
	end
end

-- Onion towers and a scallop shell in shallow water, with a pearl over the door
function Wonders.CoralPalace(b, paint)
	local coral, teal = rgb(255, 122, 108), rgb(42, 178, 172)
	local pink, pearl = rgb(255, 176, 168), rgb(255, 246, 232)
	b:Drum(0.42, 0.04, at(0, 0, 0), rgb(244, 222, 172), L1)
	b:Drum(0.385, 0.012, at(0, 0.02, 0), LAND.Water, { Level = 2, Tag = "Water" })
	b:Drum(0.27, 0.21, at(0, 0.125, 0.04), paint.Wall, { Level = 1, Tag = "Wall" })
	b:Drum(0.285, 0.025, at(0, 0.225, 0.04), coral)
	b:Blob(0.29, 0.2, 0.29, at(0, 0.235, 0.04), pink, { Level = 2, Tag = "Roof" })
	-- Towers: x, z, width, height, roof
	local towers = {
		{ 0, 0.03, 0.12, 0.66, 1 },
		{ -0.145, 0.05, 0.085, 0.42, 2 },
		{ 0.145, 0.035, 0.08, 0.32, 2 },
	}
	for i, tower in towers do
		local x, z, width, height, level = tower[1], tower[2], tower[3], tower[4], tower[5]
		local roof = if i == 1 then teal else coral
		local top = at(x, height, z)
		b:Drum(width, height, at(x, height / 2, z), light(paint.Wall, 0.35), { Level = level, Tag = "Wall" })
		b:Drum(width * 1.25, 0.022, top * at(0, -0.01, 0), GOLD)
		b:Blob(
			width * 1.5,
			width * 1.55,
			width * 1.5,
			top * at(0, width * 0.62, 0),
			roof,
			{ Level = level, Tag = "Roof" }
		)
		b:Drum(
			width * 0.25,
			width * 0.9,
			top * at(0, width * 1.6, 0),
			roof,
			{ Level = if i == 1 then 3 else 4, Tag = "Roof" }
		)
		b:Ball(width * 0.45, top * at(0, width * 2.1, 0), pearl, { Level = if i == 1 then 3 else 4, Tag = "Roof" })
		b:Block(width * 0.4, width * 0.6, 0.02, top * at(0, -width * 0.8, -width / 2), GLASS, {
			Level = if i == 1 then 2 else 4,
			Tag = "Window",
		})
	end
	-- The shell over the door
	local shell = at(0, 0.165, -0.115, -8)
	for i, turn in { 0, -58, 58, -29, 29 } do
		b:Blob(
			0.075,
			0.19,
			0.035,
			shell * at(0, 0, i % 2 * -0.004, 0, 0, turn) * at(0, 0.075, 0),
			if i <= 3 then coral else light(pink, 0.35),
			{ Level = if i <= 3 then 2 else 4 }
		)
	end
	b:Ball(0.062, shell * at(0, 0, -0.025), pearl, { Level = 3, Tag = "Glow" })
	b:Block(0.085, 0.115, 0.02, at(0, 0.08, -0.095), StyleConfig.Dark, L3)
	b:Block(0.085, 0.02, 0.12, at(0, 0.035, -0.155), SAND)
	-- Coral grows by the shore
	for _, side in { -1, 1 } do
		local color = if side < 0 then rgb(255, 150, 70) else rgb(214, 110, 190)
		local root = at(side * 0.155, 0.02, -0.105, 0, side * 30, 0)
		b:Drum(0.03, 0.17, root * at(0, 0.075, 0, 0, 0, side * -8), color, if side < 0 then L3 else nil)
		b:Drum(0.024, 0.1, root * at(side * 0.03, 0.09, 0, 0, 0, side * -42), color)
		b:Drum(0.022, 0.08, root * at(side * -0.02, 0.1, 0, 0, 0, side * 38), color)
	end
	b:Ball(0.05, at(0.075, 0.03, -0.165), LAND.Foam)
end

-- An observatory with a snowy cap; planets circle its star
function Wonders.StarDome(b, paint)
	local night = rgb(66, 74, 148)
	b:Drum(0.42, 0.06, at(0, 0.01, 0), StyleConfig.StoneDark, L2)
	b:Drum(0.31, 0.42, at(0, 0.2, 0.02), paint.Wall, { Level = 1, Tag = "Wall" })
	b:Drum(0.335, 0.09, at(0, 0.07, 0.02), StyleConfig.Stone, L3)
	b:Drum(0.35, 0.035, at(0, 0.41, 0.02), GOLD, L2)
	b:Drum(0.325, 0.02, at(0, 0.24, 0.02), paint.Trim)
	b:Ball(0.33, at(0, 0.425, 0.02), night, { Level = 1, Tag = "Roof" })
	b:Blob(0.2, 0.05, 0.2, at(0.015, 0.575, 0.035, 8, 0, 6), StyleConfig.Snow, { Level = 3, Tag = "Roof" })
	-- Telescope
	local scope = at(0, 0.46, 0, -38)
	b:Block(0.1, 0.2, 0.13, scope * at(0, 0.09, 0), StyleConfig.Dark, { Level = 4, Tag = "Roof" })
	b:Drum(0.09, 0.24, scope * at(0, 0.16, 0), BRASS, { Level = 1, Tag = "Roof" })
	b:Drum(0.125, 0.1, scope * at(0, 0.27, 0), paint.Accent, { Level = 2, Tag = "Roof" })
	b:Drum(0.14, 0.02, scope * at(0, 0.32, 0), GOLD, { Tag = "Roof" })
	b:Drum(0.1, 0.01, scope * at(0, 0.332, 0), GLASS, { Level = 3, Tag = "Window" })
	-- Stars on the dome
	for i, turn in { 60, 105, 180, 250, 300 } do
		b:Ball(
			0.028,
			at(0, 0.425, 0.02) * at(0, 0, 0, 0, turn, 0) * at(0, 0, 0, 24 + (i % 3) * 10, 0, 0) * at(0, 0, -0.163),
			GOLD,
			{ Tag = "Roof" }
		)
	end
	-- The star and its planets
	local star = at(0, 0.86, 0.06)
	b.Pivots.Orbit = star
	b:Drum(0.022, 0.26, at(0, 0.7, 0.06), GOLD, { Level = 1, Tag = "Roof" })
	b:Ball(0.1, star, StyleConfig.Straw, { Level = 1, Tag = "Glow" })
	for i = 0, 2 do
		b:Block(0.17, 0.022, 0.022, star * at(0, 0, 0, 0, 0, i * 60 + 30), GOLD, { Tag = "Roof" })
	end
	b:Block(0.36, 0.01, 0.01, star, BRASS, { Level = 2, Joint = "Orbit" })
	b:Ball(0.075, star * at(0.18, 0, 0), rgb(240, 128, 92), { Level = 2, Joint = "Orbit" })
	b:Ball(0.055, star * at(-0.18, 0, 0), StyleConfig.Ice, { Level = 2, Joint = "Orbit" })
	b:Block(0.01, 0.01, 0.26, star * at(0, -0.02, 0), BRASS, { Joint = "Orbit" })
	b:Ball(0.045, star * at(0, -0.02, 0.13), rgb(150, 200, 120), { Joint = "Orbit" })
	-- Door, round windows, and the warm bench
	b:Block(0.105, 0.155, 0.02, at(0, 0.1, -0.142), light(paint.Trim, 0.25))
	b:Block(0.08, 0.14, 0.02, at(0, 0.09, -0.15), dark(paint.Trim, 0.15), L3)
	for i, turn in { 38, -38, 90, -90 } do
		b:Drum(
			0.075,
			0.02,
			at(0, 0.31, 0.02, 0, turn, 0) * at(0, 0, -0.152, 90),
			GLASS,
			{ Level = if i <= 2 then 2 else 4, Tag = "Window" }
		)
	end
	b:Block(0.1, 0.035, 0.045, at(0.135, 0.055, -0.13, 0, -38, 0), LAND.Wood)
	b:Ball(0.05, at(-0.13, 0.065, -0.13), StyleConfig.Straw, { Tag = "Glow" })
	b:Blob(0.14, 0.05, 0.1, at(-0.16, 0.035, 0.09), StyleConfig.Snow)
	b:Blob(0.12, 0.05, 0.1, at(0.165, 0.035, 0.08), StyleConfig.Snow)
end

-- A leaning timber tower that lets out a flock of kites
function Wonders.KiteTower(b, paint)
	local timber = light(paint.Trim, 0.1)
	b:Drum(0.4, 0.045, at(0, 0.005, 0), LAND.GrassLight, L2)
	-- From further away the legs are one tapering body
	b:Block(0.18, 0.5, 0.18, at(0, 0.25, 0.01), timber, { Level = 1, Until = 2, Tag = "Wall" })
	for i = 0, 3 do
		local sx = if i % 2 == 0 then -1 else 1
		local sz = if i < 2 then -1 else 1
		b:Block(
			0.03,
			0.5,
			0.03,
			at(sx * 0.112, 0.25, sz * 0.112, sz * -9, 0, sx * 9),
			timber,
			{ Level = 3, Tag = "Wall" }
		)
	end
	b:Block(0.2, 0.02, 0.2, at(0, 0.22, 0), light(timber, 0.25))
	for i, side in { -1, 1 } do
		b:Block(0.235, 0.018, 0.014, at(0, 0.12, -0.13, 9, 0, side * 38), timber, L3)
		b:Block(0.014, 0.018, 0.22, at(-0.125, 0.12, 0, side * 38, 0, -9), timber)
		b:Block(0.014, 0.018, 0.22, at(0.125, 0.12, 0, side * -38, 0, 9), timber)
		b:Block(0.012, 0.44, 0.012, at(-0.02 + i * 0.03 - 0.015, 0.24, -0.15, 10), LAND.WoodLight)
	end
	b:Block(0.28, 0.03, 0.28, at(0, 0.5, 0), light(timber, 0.2), L2)
	b:Block(0.28, 0.014, 0.014, at(0, 0.565, -0.135), LAND.WoodLight)
	b:Block(0.014, 0.014, 0.28, at(-0.135, 0.565, 0), LAND.WoodLight)
	b:Block(0.014, 0.014, 0.28, at(0.135, 0.565, 0), LAND.WoodLight)
	-- Cabin with a tent roof
	b:Block(0.18, 0.17, 0.17, at(0, 0.595, 0.01), paint.Wall, { Level = 1, Tag = "Wall" })
	b:Block(0.07, 0.08, 0.02, at(0, 0.61, -0.08), GLASS, { Level = 2, Tag = "Window" })
	b:Block(0.02, 0.07, 0.07, at(0.091, 0.61, 0.01), GLASS, { Tag = "Window" })
	b:Block(0.02, 0.07, 0.07, at(-0.091, 0.61, 0.01), GLASS, { Tag = "Window" })
	for _, side in { -1, 1 } do
		b:Wedge(
			0.24,
			0.16,
			0.13,
			at(side * 0.065, 0.755, 0.01, 0, side * -90, 0),
			if side == 1 then paint.Roof else dark(paint.Roof, 0.08),
			{ Level = 1, Tag = "Roof" }
		)
	end
	b:Block(0.045, 0.03, 0.27, at(0, 0.835, 0.01), paint.RoofDark, { Tag = "Roof" })
	b:Drum(0.02, 0.2, at(0, 0.92, 0), timber, { Level = 2, Tag = "Roof" })
	-- The kites hang in the wind around the top of the mast
	local mast = at(0, 1.0, 0)
	b.Pivots.Kites = mast
	local colors = { paint.Accent, rgb(238, 96, 110), rgb(84, 160, 222), rgb(250, 146, 60), rgb(168, 120, 214) }
	local kites = {
		-- x, y, z from the mast's top, size, turn, level
		{ 0.13, 0.13, -0.1, 0.16, -24, 1 },
		{ -0.15, 0.06, -0.12, 0.14, 30, 2 },
		{ 0.21, -0.11, -0.1, 0.12, -40, 2 },
		{ -0.21, -0.17, -0.06, 0.12, 48, 3 },
		{ -0.03, 0.25, 0.02, 0.13, 6, 4 },
		{ 0.18, 0.05, 0.13, 0.12, -70, 3 },
		{ -0.16, 0.12, 0.12, 0.11, 70, 4 },
		{ 0.02, 0.02, 0.17, 0.11, 10, 4 },
		{ 0.23, -0.3, -0.03, 0.1, -60, 4 },
	}
	for i, kite in kites do
		local place = Vector3.new(kite[1], kite[2], kite[3])
		local face = mast * CFrame.new(place) * at(0, 0, 0, -14, kite[5], 0)
		local size, level = kite[4], kite[6]
		local color = colors[(i - 1) % #colors + 1]
		b:Block(size, size, 0.01, face * at(0, 0, 0, 0, 0, 45), color, { Level = level, Joint = "Kites" })
		if i <= 6 then
			b:Block(
				0.02,
				size * 0.8,
				0.008,
				face * at(0, -size * 1.0, 0.004, 0, 0, if i % 2 == 0 then 14 else -14),
				colors[i % #colors + 1],
				{ Level = if i <= 2 then 3 else 4, Joint = "Kites" }
			)
		end
		if i <= 5 then
			local line = CFrame.lookAt(Vector3.zero, place) * CFrame.new(0, 0, -place.Magnitude / 2)
			b:Block(0.007, 0.007, place.Magnitude, mast * line, WHITE, { Joint = "Kites" })
		end
	end
	b:Block(0.05, 0.05, 0.05, at(0.13, 0.05, -0.13, 0, 20, 0), paint.Accent)
end

-- A blossom tree, a hammock and a moon that never sets
function Wonders.DreamGarden(b, paint)
	local plum, rose = rgb(164, 104, 192), rgb(248, 168, 206)
	local lilac = rgb(212, 172, 240)
	b:Drum(0.42, 0.05, at(0, 0.004, 0), rgb(120, 184, 116), L1)
	b:Drum(0.3, 0.052, at(-0.02, 0.006, -0.03), rgb(176, 214, 140))
	-- The tree
	b:Drum(0.085, 0.36, at(0.075, 0.19, 0.07, 0, 0, 8), rgb(126, 84, 88), { Level = 1, Tag = "Wall" })
	b:Drum(0.045, 0.2, at(-0.0, 0.36, 0.06, 0, 0, 48), rgb(126, 84, 88))
	b:Blob(0.38, 0.24, 0.32, at(0.045, 0.47, 0.05), plum, { Level = 1, Tag = "Roof" })
	b:Blob(0.24, 0.17, 0.24, at(-0.09, 0.42, 0.02), rose, { Level = 2, Tag = "Roof" })
	b:Blob(0.27, 0.2, 0.25, at(0.075, 0.6, 0.03), lilac, { Level = 2, Tag = "Roof" })
	b:Blob(0.17, 0.13, 0.17, at(0.15, 0.45, -0.07), rose, { Level = 3, Tag = "Roof" })
	b:Blob(0.14, 0.11, 0.14, at(0.0, 0.58, -0.06), light(rose, 0.3), { Tag = "Roof" })
	for i, x in { -0.13, 0.17, -0.02, 0.09, -0.17 } do
		b:Blob(
			0.04,
			0.15,
			0.04,
			at(x, 0.33 - (i % 2) * 0.03, if i % 2 == 0 then -0.08 else 0.0),
			if i % 2 == 0 then rose else lilac,
			{ Tag = "Roof" }
		)
	end
	-- The moon, a crescent of five pieces, sways above the crown
	local moon = at(-0.06, 0.88, -0.02, 0, 0, 25)
	b.Pivots.Moon = moon
	b:Ball(0.2, moon, GOLD, { Level = 1, Until = 1, Tag = "Glow", Joint = "Moon" })
	for i = -2, 2 do
		local ends = math.abs(i)
		b:Blob(
			0.125,
			0.08 - ends * 0.019,
			0.06 - ends * 0.008,
			moon * at(0, 0, 0, 0, 0, -90 + i * 43) * at(0, 0.115, 0),
			light(GOLD, 0.2),
			{ Level = 2, Tag = "Glow", Joint = "Moon" }
		)
	end
	b:Block(0.045, 0.045, 0.014, moon * at(0.05, 0.01, 0, 0, 0, 30), WHITE, {
		Level = 3,
		Tag = "Glow",
		Joint = "Moon",
	})
	b:Block(0.008, 0.16, 0.008, at(0.02, 0.74, -0.02, 0, 0, 20), WHITE)
	-- Someone is asleep in the hammock
	b:Drum(0.028, 0.2, at(-0.185, 0.1, -0.07, 0, 0, 8), LAND.Wood, L3)
	local hammock = at(-0.06, 0.13, -0.03, 0, -28, -4)
	b:Blob(0.25, 0.045, 0.1, hammock, paint.Accent, L2)
	b:Blob(0.13, 0.055, 0.075, hammock * at(0.015, 0.025, 0), rgb(98, 150, 214))
	b:Ball(0.05, hammock * at(-0.075, 0.032, 0), rgb(255, 219, 186))
	-- A bed for the next one, cushions, mushroom lamps and lavender
	b:Block(0.1, 0.045, 0.16, at(0.12, 0.05, -0.12, 0, 16, 0), LAND.WoodLight, L3)
	b:Block(0.104, 0.03, 0.105, at(0.114, 0.07, -0.1, 0, 16, 0), plum, L3)
	b:Blob(0.08, 0.035, 0.05, at(0.137, 0.08, -0.172, 0, 16, 0), WHITE)
	b:Blob(0.09, 0.05, 0.07, at(-0.07, 0.045, -0.165, 0, 20, 0), rose)
	b:Blob(0.08, 0.045, 0.065, at(0.0, 0.045, -0.18, 0, -30, 0), paint.Accent)
	for i, place in { Vector3.new(-0.15, 0, 0.1), Vector3.new(0.19, 0, 0.0) } do
		b:Drum(0.028, 0.08, CFrame.new(place + Vector3.new(0, 0.06, 0)), rgb(250, 236, 226))
		b:Blob(0.09, 0.05, 0.09, CFrame.new(place + Vector3.new(0, 0.105, 0)), StyleConfig.Straw, {
			Level = if i == 1 then 3 else 4,
			Tag = "Glow",
		})
	end
	for _, place in { Vector3.new(-0.17, 0.08, 0.02), Vector3.new(-0.08, 0.08, 0.17), Vector3.new(0.19, 0.08, 0.09) } do
		b:Blob(0.05, 0.12, 0.05, CFrame.new(place), plum)
	end
end

return Wonders
