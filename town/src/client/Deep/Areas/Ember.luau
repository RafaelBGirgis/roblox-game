--!strict
-- How The Last Ember look: what grows there, its mobs, sites and sounds. The numbers are in Config/Deep/Ember.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)
local MeshKit = require(Shared.MeshKit)

local DeepModels = require(script.Parent.Parent.DeepModels)
local AreaTypes = require(script.Parent.AreaTypes)

type Piece = DeepModels.Piece

local box, egg, drum, rad, shade = DeepModels.Box, DeepModels.Egg, DeepModels.Drum, DeepModels.Turn, DeepModels.Shade
local mesh, piece = DeepModels.Mesh, DeepModels.Piece

local function hollowheartPlain(): DeepModels.Mob
	local look = DeepConfig.Mobs.Hollowheart
	local rock, glow = look.Color, look.Glow
	local pale, mid, dark = shade(rock, 0.24), shade(rock, 0.1), shade(rock, -0.35)
	local list = {
		box(0, 14.4, 0.4, 12.4, 6, 8.6, mid),
		-- The chest: a broken frame around an empty hole
		box(0, 23.4, 4.2, 17, 14, 3.4, dark),
		box(-7.8, 23, -0.6, 5, 14, 9, pale, { Turn = rad(0, 6, 5) }),
		box(7.8, 23, -0.6, 5, 14, 9, pale, { Turn = rad(0, -6, -5) }),
		box(0, 30, -0.4, 19, 4.4, 9.4, pale, { Turn = rad(-3, 0, 2) }),
		box(-1, 17.4, -1.6, 13.4, 3.4, 8, mid, { Turn = rad(0, 4, -3) }),
		box(-3.6, 26.8, -4, 2.2, 5, 1.8, pale, { Turn = rad(0, 0, -26) }),
		box(4, 20, -4, 2.2, 5, 1.8, pale, { Turn = rad(0, 0, -20) }),
		-- What is left of the heart
		box(0, 23, 0.6, 4, 4, 4, glow, { Neon = true, Role = "Core", Turn = rad(45, 35, 0) }),
		box(-2.8, 20.2, 1.6, 1.4, 1.8, 1.2, glow, { Neon = true, Turn = rad(20, 35, 30) }),
		box(3, 26, 1.8, 1.2, 1.6, 1.2, glow, { Neon = true, Turn = rad(50, 15, 0) }),
		-- Head
		box(0, 35, -1.4, 8.6, 7, 7.6, mid, { Role = "Head", Turn = rad(5, 0, -3) }),
		box(0, 37.8, -2, 9.8, 2.4, 8, pale, { Role = "Head", Turn = rad(9, 0, 3) }),
		box(-2.1, 35.2, -5.2, 2.4, 1.2, 0.9, glow, { Neon = true, Role = "Head", Turn = rad(0, 0, -14) }),
		box(2.1, 35.2, -5.2, 2.4, 1.2, 0.9, glow, { Neon = true, Role = "Head", Turn = rad(0, 0, 14) }),
		box(0, 32.4, -4.4, 6, 1.6, 2, dark, { Role = "Head" }),
		box(-3.6, 40.6, 0.6, 2, 5.4, 2, dark, { Role = "Head", Turn = rad(16, 20, 22) }),
		box(3.2, 41, 1, 2.2, 6.4, 2.2, dark, { Role = "Head", Turn = rad(14, 10, -16) }),
		-- Dead crystals on the back
		box(-4.4, 33, 6, 3, 10, 3, dark, { Turn = rad(38, 20, 14) }),
		box(4.6, 32, 6.4, 3.4, 12, 3.4, dark, { Turn = rad(44, 30, -12) }),
		box(0.4, 27, 7, 2.6, 9, 2.6, glow, { Neon = true, Turn = rad(60, 20, 0) }),
	}
	for _, side in { -1, 1 } do
		local arm, leg = if side < 0 then "ArmL" else "ArmR", if side < 0 then "LegA" else "LegB"
		table.insert(
			list,
			box(side * 13, 30, 0, 9.4, 8.4, 10, pale, { Role = arm, Turn = rad(6, side * 12, side * -14) })
		)
		table.insert(list, box(side * 14, 23, 0, 5.4, 9, 5.6, dark, { Role = arm }))
		table.insert(list, box(side * 14.8, 14.6, -1.4, 7.6, 11, 8, mid, { Role = arm, Turn = rad(-8, side * 8, 0) }))
		table.insert(
			list,
			box(side * 14.8, 18, -5.6, 1.6, 4.6, 0.8, glow, { Neon = true, Role = arm, Turn = rad(-8, 0, 30) })
		)
		table.insert(list, box(side * 15, 7.6, -2.4, 8.6, 5.6, 9, pale, { Role = arm, Turn = rad(0, side * -10, 0) }))
		table.insert(list, box(side * 5, 9.4, 0.4, 6.4, 7, 7, dark, { Role = leg }))
		table.insert(list, box(side * 5.4, 4.2, -0.2, 7.8, 7, 8.6, mid, { Role = leg, Turn = rad(0, side * 8, 0) }))
		table.insert(list, box(side * 5.6, 1.3, -1.8, 8.6, 2.6, 11.4, pale, { Role = leg }))
	end
	return {
		Pieces = list,
		Pivots = {
			Head = Vector3.new(0, 31.6, 0),
			Core = Vector3.new(0, 23, 0.6),
			ArmL = Vector3.new(-12, 30, 0),
			ArmR = Vector3.new(12, 30, 0),
			LegA = Vector3.new(0, 13, 0),
			LegB = Vector3.new(0, 13, 0),
		},
	}
end

local EMBER, HOT, YELLOW = Color3.fromRGB(255, 96, 50), Color3.fromRGB(255, 150, 60), Color3.fromRGB(255, 220, 130)
local IRON, SOOT, BRICK = Color3.fromRGB(70, 66, 76), Color3.fromRGB(34, 28, 32), Color3.fromRGB(96, 58, 52)
local STEAM = Color3.fromRGB(214, 232, 240)
local METAL = Enum.Material.Metal

-- A lump of coal on quick legs, with fire in its cracks.
local function cinderlingPlain(): DeepModels.Mob
	local look = DeepConfig.Mobs.Cinderling
	local coal, glow = look.Color, look.Glow
	local dark = shade(coal, -0.4)
	return {
		Pieces = {
			box(0, 4.4, 0.6, 6.4, 5.6, 6.8, coal, { Turn = rad(8, 20, 6) }),
			box(0.4, 4.6, 0.8, 4.4, 4, 5, glow, { Neon = true, Role = "Core", Turn = rad(30, 50, 20) }),
			box(-1.8, 6.6, 1.6, 3.6, 2.6, 3.6, shade(coal, 0.12), { Turn = rad(-12, -24, 14) }),
			box(1.6, 3, 2.6, 3.4, 2.6, 3, dark, { Turn = rad(10, 30, -10) }),
			box(0, 5, -3.2, 5, 3.6, 3, shade(coal, 0.06), { Role = "Head", Turn = rad(6, 0, 0) }),
			box(-1.3, 5.6, -4.8, 1.3, 1.5, 0.6, YELLOW, { Neon = true, Role = "Head", Turn = rad(0, 0, -18) }),
			box(1.3, 5.6, -4.8, 1.3, 1.5, 0.6, YELLOW, { Neon = true, Role = "Head", Turn = rad(0, 0, 18) }),
			box(0, 3.3, -3.4, 4.4, 1.2, 3, dark, { Role = "Jaw" }),
			box(0, 3.9, -4.6, 2.8, 0.5, 0.6, glow, { Neon = true, Role = "Jaw" }),
			-- A flame for a tuft
			egg(0, 8.8, 0.4, 2.2, 4, 2.2, glow, { Neon = true, Role = "Head" }),
			egg(0, 8.4, 0.4, 1.2, 2.4, 1.2, YELLOW, { Neon = true, Role = "Head" }),
			box(-2.4, 1, -1, 1.5, 2.2, 1.8, dark, { Role = "LegA" }),
			box(2.4, 1, -1, 1.5, 2.2, 1.8, dark, { Role = "LegB" }),
			box(-2.4, 1, 3, 1.5, 2.2, 1.8, dark, { Role = "LegB" }),
			box(2.4, 1, 3, 1.5, 2.2, 1.8, dark, { Role = "LegA" }),
		},
		Pivots = {
			Head = Vector3.new(0, 4.6, -1.4),
			Jaw = Vector3.new(0, 3.8, -1.8),
			Core = Vector3.new(0.4, 4.6, 0.8),
			LegA = Vector3.new(0, 2.4, 1),
			LegB = Vector3.new(0, 2.4, 1),
		},
	}
end

-- A walking heap of slag behind half a mould that it holds up as a shield.
local function slaghulkPlain(): DeepModels.Mob
	local look = DeepConfig.Mobs.Slaghulk
	local slag, glow = look.Color, look.Glow
	local pale, dark = shade(slag, 0.18), shade(slag, -0.4)
	local list = {
		egg(0, 11, 2.4, 17, 14, 16, slag),
		box(0, 16.6, 3, 12, 6, 11, pale, { Turn = rad(-10, 8, 4) }),
		box(-4, 19.6, 5, 5, 5, 5, dark, { Turn = rad(20, 30, 14) }),
		box(4.4, 18.6, 6, 4, 6, 4, dark, { Turn = rad(-16, 10, -20) }),
		-- Fire in the seams
		box(0, 12, 10, 9, 1.4, 1.2, glow, { Neon = true, Role = "Core", Turn = rad(0, 0, 12) }),
		box(-8.2, 12, 3, 1.2, 1.4, 8, glow, { Neon = true, Turn = rad(14, 0, 0) }),
		box(8.2, 11, 3, 1.2, 1.4, 8, glow, { Neon = true, Turn = rad(-10, 0, 0) }),
		-- The shield: an iron plate with the shape of half a golem in it
		box(0, 11, -8.6, 17, 17, 2.4, IRON, { Material = METAL, Turn = rad(-6, 0, 0) }),
		box(0, 19.2, -8, 12, 2.4, 2.8, shade(IRON, 0.2), { Material = METAL, Turn = rad(-6, 0, 0) }),
		box(0, 13.6, -10, 7, 6, 0.8, SOOT, { Turn = rad(-6, 0, 0) }),
		box(0, 7.6, -10.2, 4.4, 6, 0.8, SOOT, { Turn = rad(-6, 0, 0) }),
		box(0, 13.6, -10.5, 3, 1, 0.5, glow, { Neon = true, Turn = rad(-6, 0, 0) }),
		-- A small head that peers over it
		box(0, 22.4, -4.4, 6, 4.4, 5.4, pale, { Role = "Head" }),
		box(-1.5, 22.8, -7.2, 1.5, 1, 0.6, glow, { Neon = true, Role = "Head" }),
		box(1.5, 22.8, -7.2, 1.5, 1, 0.6, glow, { Neon = true, Role = "Head" }),
	}
	for _, side in { -1, 1 } do
		local arm, leg = if side < 0 then "ArmL" else "ArmR", if side < 0 then "LegA" else "LegB"
		table.insert(list, box(side * 10.4, 13, -3, 5, 6, 12, dark, { Role = arm, Turn = rad(-14, side * -16, 0) }))
		table.insert(list, box(side * 9.6, 11.6, -8.4, 5.6, 6, 5, pale, { Role = arm }))
		table.insert(list, drum(side * 5.4, 2.8, 1, 3.2, 5.6, dark, { Role = leg }))
		table.insert(list, box(side * 5.4, 0.9, -0.4, 7.4, 1.8, 9, pale, { Role = leg }))
	end
	return {
		Pieces = list,
		Pivots = {
			Head = Vector3.new(0, 20.4, -3),
			Core = Vector3.new(0, 12, 10),
			ArmL = Vector3.new(-9, 14, 2),
			ArmR = Vector3.new(9, 14, 2),
			LegA = Vector3.new(0, 6, 1),
			LegB = Vector3.new(0, 6, 1),
		},
	}
end

local function growthPlain(roll: DeepModels.Roll, glow: Color3): { Piece }
	local basalt = Color3.fromRGB(52, 42, 48)
	local pick = roll(0, 1)
	if pick < 0.3 then
		-- Basalt columns over a glowing seam
		local list = {}
		for index = 1, 4 do
			local h = roll(10, 34)
			table.insert(list, drum(index * 5 - 12.5, h / 2, roll(-2, 3), 3, h, shade(basalt, index * 0.05)))
		end
		table.insert(list, egg(0, 0.2, -4, 18, 1, 5, glow, { Neon = true, Role = "Pulse" }))
		return list
	elseif pick < 0.55 then
		-- A crack in the ground with fire below
		return {
			box(0, 0.05, 0, 18, 0.3, 2.4, glow, { Neon = true, Turn = rad(0, 20, 0) }),
			box(-9, 0.05, 5, 10, 0.3, 1.6, glow, { Neon = true, Turn = rad(0, -50, 0) }),
			box(7, 0.05, -6, 9, 0.3, 1.4, HOT, { Neon = true, Turn = rad(0, -40, 0) }),
			box(8, 2, 4, 6, 5, 5, basalt, { Turn = rad(14, 30, 20) }),
		}
	elseif pick < 0.8 then
		-- A chain from the dark above, with a hook
		local h = roll(46, 62)
		local x = roll(-4, 4)
		return {
			box(x, 84 - h / 2, -5, 1.3, h, 1.3, IRON, { Material = METAL, Role = "Sway" }),
			box(x + 4, 84 - h * 0.35, -3, 1, h * 0.7, 1, shade(IRON, -0.2), { Material = METAL, Role = "Sway" }),
			box(-8, 1.6, -2, 7, 3.2, 5, SOOT, { Turn = rad(6, 24, 8) }),
			box(-7, 3.6, -2.4, 3, 1, 2.4, glow, { Neon = true, Role = "Pulse", Turn = rad(6, 24, 8) }),
		}
	end
	-- A heap of slag that still glows, and an old chimney
	local h = roll(40, 70)
	return {
		egg(0, 2.6, 0, 17, 7, 11, SOOT),
		egg(-3, 4.4, -2.4, 7, 3, 5, glow, { Neon = true, Role = "Pulse" }),
		egg(5, 3, -3.4, 4, 2, 3, HOT, { Neon = true }),
		box(9, h / 2, 5, 7, h, 7, BRICK, { Material = Enum.Material.Brick, Turn = rad(0, roll(-20, 20), 2) }),
		box(9, h + 1, 5, 9, 3, 9, shade(BRICK, -0.3)),
	}
end

-- Sites -------------------------------------------------------------------------------------------------------------

-- A hearth of brick with a hood. Lit: fire in its mouth and light around it.
local function coldForgePlain(_roll: DeepModels.Roll, used: boolean, _quality: DeepModels.Quality): { Piece }
	local brick = Enum.Material.Brick
	local list = {
		box(0, 6, 2, 22, 12, 14, BRICK, { Material = brick }),
		box(0, 5, -5.2, 12, 7, 1, SOOT),
		box(0, 17, 3, 16, 10, 11, shade(BRICK, -0.2), { Material = brick, Turn = rad(-8, 0, 0) }),
		box(0, 31, 5, 7, 20, 7, shade(BRICK, -0.35), { Material = brick }),
		box(-13.6, 2.4, -3, 4, 4.8, 5, IRON, { Material = METAL, Turn = rad(0, 20, 0) }),
	}
	if used then
		table.insert(list, egg(0, 5.4, -5.6, 9, 7, 3, EMBER, { Neon = true, Role = "Fire" }))
		table.insert(list, egg(0, 4.6, -6.2, 5, 4.4, 2, YELLOW, { Neon = true, Role = "Lamp" }))
		table.insert(list, egg(0, 43, 5, 5, 5, 5, HOT, { Neon = true, Clear = 0.4, Role = "Float" }))
	else
		table.insert(list, egg(0, 2.6, -5.6, 8, 2, 2.4, Color3.fromRGB(62, 60, 66)))
		table.insert(list, box(2, 2.4, -6.4, 1.4, 1, 1, EMBER, { Neon = true, Role = "Pulse" }))
	end
	return list
end

-- A big tub of water for cooling iron. Struck, it tips over in a cloud of steam.
local function quenchBarrelPlain(_roll: DeepModels.Roll, used: boolean, _quality: DeepModels.Quality): { Piece }
	local wood, water = Color3.fromRGB(112, 76, 52), Color3.fromRGB(90, 200, 230)
	if used then
		return {
			drum(0, 4.6, 1, 4.6, 11, wood, { Turn = rad(0, 24, 84) }),
			drum(0, 0.15, -6, 9, 0.3, water, { Neon = true, Clear = 0.55 }),
			egg(0, 7, -6, 9, 5, 7, STEAM, { Clear = 0.72, Role = "Float" }),
			egg(4, 13, -4, 6, 4, 5, STEAM, { Clear = 0.82, Role = "Float" }),
		}
	end
	return {
		drum(0, 5.5, 0, 5, 11, wood),
		drum(0, 3, 0, 5.3, 1, IRON, { Material = METAL }),
		drum(0, 8.6, 0, 5.3, 1, IRON, { Material = METAL }),
		drum(0, 10.9, 0, 4.4, 0.4, water, { Neon = true, Role = "Pulse" }),
		-- Tongs that somebody left in it
		box(2, 13, 0.6, 0.8, 9, 0.8, IRON, { Material = METAL, Turn = rad(10, 0, -22) }),
		box(3, 13, -0.4, 0.8, 9, 0.8, IRON, { Material = METAL, Turn = rad(-6, 0, -30) }),
		egg(0, 14, 0, 5, 3, 5, STEAM, { Clear = 0.85, Role = "Float" }),
	}
end

-- Two halves of a mould as tall as a golem, with the shape of the first one glowing between them.
local function firstMouldPlain(_roll: DeepModels.Roll, used: boolean, _quality: DeepModels.Quality): { Piece }
	local gold = Color3.fromRGB(255, 206, 110)
	local list = {
		box(-9, 13, 1, 10, 26, 6, IRON, { Material = METAL, Turn = rad(0, if used then 50 else 16, 0) }),
		box(9, 13, 1, 10, 26, 6, IRON, { Material = METAL, Turn = rad(0, if used then -50 else -16, 0) }),
		drum(0, 0.6, 0, 15, 1.2, shade(BRICK, -0.3)),
	}
	if used then
		table.insert(list, egg(0, 1.6, -1, 9, 1.4, 7, gold, { Neon = true, Clear = 0.4, Role = "Pulse" }))
		return list
	end
	table.insert(list, box(0, 13, 2, 7, 10, 3.4, gold, { Neon = true, Role = "Pulse" }))
	table.insert(list, box(0, 21.4, 2, 5, 5, 3.4, gold, { Neon = true, Role = "Lamp" }))
	table.insert(list, box(-2, 4.4, 2, 2.6, 7.6, 3, gold, { Neon = true, Role = "Pulse" }))
	table.insert(list, box(2, 4.4, 2, 2.6, 7.6, 3, gold, { Neon = true, Role = "Pulse" }))
	table.insert(list, box(0, 30, 1, 1.2, 60, 1.2, gold, { Neon = true, Clear = 0.8 }))
	return list
end

-- A golem that was never finished, still standing in its mould.
local function halfGolemPlain(roll: DeepModels.Roll, _used: boolean, _quality: DeepModels.Quality): { Piece }
	local stone = Color3.fromRGB(92, 78, 82)
	local lean = roll(-5, 5)
	return {
		box(0, 15, 6, 22, 30, 5, IRON, { Material = METAL, Turn = rad(-6, 0, 0) }),
		box(0, 14, 2, 13, 12, 6, stone, { Turn = rad(-6, 0, lean) }),
		box(0, 23.6, 2.6, 7, 6, 6, shade(stone, 0.12), { Turn = rad(-2, lean * 2, 0) }),
		box(-9.4, 15, 2, 4.6, 11, 5, shade(stone, -0.2), { Turn = rad(-6, 0, 4) }),
		-- The other arm was never poured
		box(8.4, 19, 2, 3, 3, 4, shade(stone, -0.3), { Turn = rad(0, 0, 20) }),
		box(-3.4, 4, 2.6, 5, 8, 5.4, shade(stone, -0.12)),
		box(3.4, 4, 2.6, 5, 8, 5.4, shade(stone, -0.12)),
		box(0, 14.6, -1.2, 3, 3, 0.6, SOOT),
	}
end

local function brokenAnvilPlain(roll: DeepModels.Roll, _used: boolean, _quality: DeepModels.Quality): { Piece }
	local steel = Color3.fromRGB(104, 106, 122)
	local tip = roll(14, 26)
	return {
		box(0, 3, 0, 9, 6, 8, shade(steel, -0.3), { Material = METAL }),
		box(-4.6, 8, 0, 8, 4.4, 8.6, steel, { Material = METAL, Turn = rad(0, 0, -tip) }),
		box(6.4, 3.4, -1, 8, 4.4, 8.6, steel, { Material = METAL, Turn = rad(10, 20, 58) }),
		box(-0.6, 6.4, 0, 0.8, 3, 7, EMBER, { Neon = true, Role = "Pulse", Turn = rad(0, 0, -tip / 2) }),
		box(-9, 1, 5, 2, 12, 2, Color3.fromRGB(110, 78, 54), { Turn = rad(0, 30, 84) }),
		box(-14, 1.8, 2, 5, 3.6, 4, steel, { Material = METAL, Turn = rad(0, 30, 6) }),
	}
end

-- A grate in the ground with fire under it.
local function fireVentPlain(_roll: DeepModels.Roll): { Piece }
	return {
		drum(0, 0.2, 0, 7, 0.4, SOOT),
		drum(0, 0.3, 0, 5.4, 0.4, EMBER, { Neon = true, Role = "Pulse" }),
		box(0, 0.5, 0, 12.6, 0.5, 1.2, IRON, { Material = METAL, Turn = rad(0, 45, 0) }),
		box(0, 0.5, 0, 12.6, 0.5, 1.2, IRON, { Material = METAL, Turn = rad(0, -45, 0) }),
	}
end

-- Landmarks ---------------------------------------------------------------------------------------------------------

local function cut(list: { Piece }, quality: DeepModels.Quality, medium: number, low: number): { Piece }
	local most = if quality == "High" then #list elseif quality == "Medium" then medium else low
	local kept = {}
	for index = 1, math.min(most, #list) do
		kept[index] = list[index]
	end
	return kept
end

local function around(index: number, of: number, radius: number, turn: number?): (number, number, number)
	local angle = (index + (turn or 0)) / of * math.pi * 2
	return math.cos(angle) * radius, math.sin(angle) * radius, -math.deg(angle) + 90
end

-- Three halls in turn: a great crucible on chains, a ring of chimneys, a broken hammer wheel under the roof.
local function hallPlain(radius: number, index: number, roll: DeepModels.Roll, quality: DeepModels.Quality): { Piece }
	local list: { Piece } = {}
	local kind = index % 3
	if kind == 0 then
		-- The crucible hangs high over the middle and still drips
		table.insert(list, drum(0, 58, 0, 15, 16, IRON, { Material = METAL }))
		table.insert(list, drum(0, 66.2, 0, 13, 0.6, HOT, { Neon = true, Role = "Lamp" }))
		table.insert(list, drum(0, 48.6, 0, 9, 3, shade(IRON, -0.3), { Material = METAL }))
		for chain = 1, 3 do
			local x, z = around(chain, 3, 12)
			table.insert(list, box(x, 75, z, 1.6, 18, 1.6, shade(IRON, -0.2), { Material = METAL }))
		end
		table.insert(list, box(0, 46, 0, 1, 3, 1, YELLOW, { Neon = true, Role = "Float" }))
		for post = 1, 4 do
			local x, z, turn = around(post, 4, radius * 0.72, 0.5)
			table.insert(
				list,
				box(x, 0.15, z, 5, 0.3, radius * 0.3, EMBER, { Neon = true, Role = "Pulse", Turn = rad(0, turn, 0) })
			)
		end
		table.insert(list, drum(0, 82, 0, 22, 4, SOOT))
		table.insert(list, drum(0, 79.6, 0, 18, 0.6, EMBER, { Neon = true, Role = "Pulse" }))
	elseif kind == 1 then
		-- Chimneys around the rim, hot at the foot
		for post = 1, 5 do
			local x, z, turn = around(post, 5, radius * 0.82, roll(-0.15, 0.15))
			local h = roll(60, 84)
			table.insert(
				list,
				box(
					x,
					h / 2,
					z,
					13,
					h,
					13,
					shade(BRICK, -0.1 * (post % 3)),
					{ Material = Enum.Material.Brick, Turn = rad(0, turn, 0) }
				)
			)
		end
		for post = 1, 5 do
			local x, z, turn = around(post, 5, radius * 0.82 - 6.6)
			table.insert(
				list,
				box(
					x,
					6,
					z,
					7,
					9,
					0.8,
					if post % 2 == 0 then EMBER else HOT,
					{ Neon = true, Role = if post == 1 then "Lamp" else "Pulse", Turn = rad(0, turn, 0) }
				)
			)
		end
		for post = 1, 4 do
			local x, z = around(post, 4, radius * 0.4, 0.3)
			table.insert(list, box(x, 84 - 14, z, 1.4, 28, 1.4, IRON, { Material = METAL, Role = "Sway" }))
		end
	else
		-- A wheel of hammers under the roof that turns no more
		table.insert(list, drum(0, 70, 0, 6, 10, IRON, { Material = METAL }))
		table.insert(list, drum(0, 64.4, 0, 4, 1.2, EMBER, { Neon = true, Role = "Lamp" }))
		for spoke = 1, 6 do
			local x, z, turn = around(spoke, 6, 20)
			table.insert(
				list,
				box(x, 70, z, 3, 3, 34, shade(IRON, -0.15), { Material = METAL, Turn = rad(0, turn, 0) })
			)
		end
		for spoke = 1, 6 do
			local x, z, turn = around(spoke, 6, 38)
			local drop = if spoke % 3 == 0 then 12 else 0
			table.insert(
				list,
				box(
					x,
					63 - drop / 2,
					z,
					9,
					12 + drop,
					9,
					if spoke % 2 == 0 then IRON else shade(IRON, 0.2),
					{ Material = METAL, Turn = rad(0, turn, 0) }
				)
			)
		end
	end
	return cut(list, quality, 7, 3)
end

-- Hollowheart's hall: the great furnace that went out, rivers of embers running to the middle, and the chains and
-- moulds of all the golems that were made here.
local function arenaPlain(radius: number, roll: DeepModels.Roll, quality: DeepModels.Quality): { Piece }
	local list: { Piece } = {}
	-- Low: the heart over the middle, a ring of embers, four rivers
	table.insert(
		list,
		box(
			0,
			66,
			0,
			16,
			16,
			16,
			DeepConfig.Mobs.Hollowheart.Glow,
			{ Neon = true, Role = "Float", Turn = rad(45, 35, 0), Clear = 0.25 }
		)
	)
	table.insert(list, drum(0, 0.12, 0, radius * 0.5, 0.2, EMBER, { Neon = true, Clear = 0.8, Role = "Pulse" }))
	for river = 1, 4 do
		local x, z, turn = around(river, 4, radius * 0.6, 0.5)
		table.insert(
			list,
			box(
				x,
				0.16,
				z,
				6,
				0.3,
				radius * 0.62,
				if river % 2 == 0 then EMBER else HOT,
				{ Neon = true, Role = "Pulse", Turn = rad(0, turn, 0) }
			)
		)
	end
	-- Medium: the cage of chains that holds the heart, and the furnace mouths at the rim
	for chain = 1, 3 do
		local x, z = around(chain, 3, 9)
		table.insert(list, box(x, 79, z, 1.8, 12, 1.8, IRON, { Material = METAL }))
	end
	for mouth = 1, 3 do
		local x, z, turn = around(mouth, 3, radius * 0.9, 0.25)
		table.insert(
			list,
			box(x, 26, z, 44, 52, 16, shade(BRICK, -0.25), { Material = Enum.Material.Brick, Turn = rad(0, turn, 0) })
		)
	end
	-- High: fire in the mouths, moulds between them, more chains, a ring of iron under the roof
	for mouth = 1, 3 do
		local x, z, turn = around(mouth, 3, radius * 0.9 - 8.4, 0.25)
		table.insert(
			list,
			egg(
				x,
				13,
				z,
				24,
				24,
				2,
				if mouth == 1 then YELLOW else EMBER,
				{ Neon = true, Role = if mouth == 1 then "Lamp" else "Pulse", Turn = rad(0, turn, 0) }
			)
		)
	end
	for mould = 1, 3 do
		local x, z, turn = around(mould, 3, radius * 0.88, 0.75)
		table.insert(list, box(x, 22, z, 26, 44, 6, IRON, { Material = METAL, Turn = rad(-5, turn, roll(-4, 4)) }))
	end
	table.insert(list, drum(0, 82, 0, radius * 0.4, 3, SOOT))
	table.insert(list, drum(0, 80.2, 0, radius * 0.3, 0.6, EMBER, { Neon = true, Role = "Pulse" }))
	for chain = 1, 4 do
		local x, z = around(chain, 4, radius * 0.45, 0.4)
		local h = roll(22, 36)
		table.insert(list, box(x, 84 - h / 2, z, 1.6, h, 1.6, shade(IRON, -0.2), { Material = METAL, Role = "Sway" }))
	end
	return cut(list, quality, 12, 6)
end

-- Sculpted --------------------------------------------------------------------------------------------------------------
-- The same things drawn with the sculptures of art/deep/ember.py. Each begins with the plain pieces above for where
-- the engine makes no meshes.

local MESHES = {
	"EmberCinderBody",
	"EmberCinderHead",
	"EmberCinderJaw",
	"EmberLeg",
	"EmberHulkBody",
	"EmberHulkHead",
	"EmberHulkArm",
	"EmberHeartTorso",
	"EmberHeartHead",
	"EmberHeartArm",
	"EmberHeartLeg",
	"EmberBasalt",
	"EmberForge",
	"EmberBasin",
	"EmberMould",
	"EmberAnvil",
}

-- The creatures are painted for a tint half way from their Color to white, so that they still flash when hit.
local function tintOf(color: Color3): Color3
	return shade(color, 0.5)
end

-- Iron is painted pale and takes its colour here
local CAST = shade(IRON, 0.18)

-- A lump of coal on quick legs: fire shows through the cracks in its back, a flame stands on its head.
local function cinderling(): DeepModels.Mob
	if not MeshKit.Has("EmberCinderBody") then
		return cinderlingPlain()
	end
	local look = DeepConfig.Mobs.Cinderling
	local coal, glow = tintOf(look.Color), look.Glow
	local foot = shade(look.Color, 0.1)
	return {
		Pieces = {
			mesh("EmberCinderBody", 0, 0, 0, coal),
			egg(0.3, 4.6, 0.9, 4.6, 4, 5.2, glow, { Neon = true, Role = "Core" }),
			mesh("EmberCinderHead", 0, 0, 0, coal, { Role = "Head" }),
			-- One eye larger than the other
			piece("Ball", -1.45, 5.65, -4.95, Vector3.one * 1.7, YELLOW, { Neon = true, Role = "Head" }),
			piece("Ball", 1.4, 5.6, -5, Vector3.one * 1.24, YELLOW, { Neon = true, Role = "Head" }),
			mesh("EmberCinderJaw", 0, 0, 0, coal, { Role = "Jaw" }),
			egg(0, 3.9, -3.6, 3, 0.8, 2.2, glow, { Neon = true, Role = "Jaw" }),
			egg(0, 9, -2.9, 1.9, 3.8, 1.9, glow, { Neon = true, Role = "Head" }),
			egg(0, 8.6, -2.9, 1, 2.2, 1, YELLOW, { Neon = true, Role = "Head" }),
			mesh("EmberLeg", -2.4, 0, -1, foot, { Role = "LegA" }),
			mesh("EmberLeg", 2.4, 0, -1, foot, { Role = "LegB" }),
			mesh("EmberLeg", -2.4, 0, 3, foot, { Role = "LegB", Turn = rad(0, 20, 0) }),
			mesh("EmberLeg", 2.4, 0, 3, foot, { Role = "LegA", Turn = rad(0, -20, 0) }),
		},
		Pivots = {
			Head = Vector3.new(0, 4.6, -1.4),
			Jaw = Vector3.new(0, 3.8, -1.8),
			Core = Vector3.new(0.4, 4.6, 0.8),
			LegA = Vector3.new(0, 2.4, 1),
			LegB = Vector3.new(0, 2.4, 1),
		},
	}
end

-- Three pours of slag, one on the other, a pipe cast into its back, and a pot of a head that peers over half a mould.
local function slaghulk(): DeepModels.Mob
	if not MeshKit.Has("EmberHulkBody") then
		return slaghulkPlain()
	end
	local look = DeepConfig.Mobs.Slaghulk
	local slag, glow = tintOf(look.Color), look.Glow
	local list = {
		mesh("EmberHulkBody", 0, 0, 0, slag),
		-- The open seam across its back
		egg(0, 10.8, 9.2, 8.4, 1.3, 1.4, glow, { Neon = true, Role = "Core", Turn = rad(0, 0, 3) }),
		egg(6.6, 22.5, 8.3, 2.4, 1, 2.4, glow, { Neon = true, Turn = rad(-17, 0, -17) }),
		-- The shield
		mesh(
			"EmberMould",
			0,
			2.2,
			-7.4,
			shade(IRON, 0.06),
			{ Scale = Vector3.new(1.4, 0.68, 0.7), Turn = rad(-6, 0, 0) }
		),
		egg(0, 11.6, -9.5, 2.6, 1.8, 1, glow, { Neon = true, Turn = rad(-6, 0, 0) }),
		mesh("EmberHulkHead", 0, 0, 0, slag, { Role = "Head" }),
		egg(-1.5, 22.5, -6.4, 1.7, 1.2, 1, glow, { Neon = true, Role = "Head" }),
		egg(1.4, 22.5, -6.4, 1.2, 1.2, 1, glow, { Neon = true, Role = "Head" }),
	}
	for _, side in { -1, 1 } do
		local arm, leg = if side < 0 then "ArmL" else "ArmR", if side < 0 then "LegA" else "LegB"
		table.insert(list, mesh("EmberHulkArm", side * 10, 14, 2, slag, { Role = arm }))
		table.insert(
			list,
			mesh(
				"EmberLeg",
				side * 5.4,
				0,
				1,
				shade(look.Color, 0.25),
				{ Role = leg, Scale = Vector3.new(3.4, 2.6, 3.4) }
			)
		)
	end
	return {
		Pieces = list,
		Pivots = {
			Head = Vector3.new(0, 20.4, -3),
			Core = Vector3.new(0, 12, 10),
			ArmL = Vector3.new(-9, 14, 2),
			ArmR = Vector3.new(9, 14, 2),
			LegA = Vector3.new(0, 6, 1),
			LegB = Vector3.new(0, 6, 1),
		},
	}
end

-- The last golem, cast and never finished: the stacks it was poured through still stand on its back, one horn is a
-- stub, one flank was never filled, and the cage in its chest is empty but for a splinter of the heart.
local function hollowheart(): DeepModels.Mob
	if not MeshKit.Has("EmberHeartTorso") then
		return hollowheartPlain()
	end
	local look = DeepConfig.Mobs.Hollowheart
	local stone, glow = tintOf(look.Color), look.Glow
	local list = {
		mesh("EmberHeartTorso", 0, 0, 0, stone),
		-- What is left of the heart
		egg(0, 23, 0.6, 2.2, 3.4, 2.2, glow, { Neon = true, Role = "Core", Turn = rad(0, 0, 14) }),
		egg(-2.8, 20.2, 0.6, 1.2, 1.8, 1.2, glow, { Neon = true, Turn = rad(20, 35, 30) }),
		egg(3, 26, 0.8, 1.1, 1.6, 1.1, glow, { Neon = true, Turn = rad(50, 15, 0) }),
		-- An ember in the broken stack
		egg(8.6, 35.1, 8.4, 2.4, 1.1, 2.4, glow, { Neon = true }),
		mesh("EmberHeartHead", 0, 0, 0, stone, { Role = "Head" }),
		egg(-2.5, 35.5, -5, 2.5, 1.2, 1, glow, { Neon = true, Role = "Head", Turn = rad(0, 0, -12) }),
		egg(2.5, 35.5, -5, 2.5, 1.2, 1, glow, { Neon = true, Role = "Head", Turn = rad(0, 0, 12) }),
	}
	for _, side in { -1, 1 } do
		local arm, leg = if side < 0 then "ArmL" else "ArmR", if side < 0 then "LegA" else "LegB"
		table.insert(list, mesh("EmberHeartArm", side * 13.4, 30, 0, stone, { Role = arm, Turn = rad(0, 0, side * 5) }))
		table.insert(
			list,
			egg(side * 14.7, 14.4, -5.3, 0.9, 4.4, 0.8, glow, { Neon = true, Role = arm, Turn = rad(-6, 0, 24) })
		)
		table.insert(list, mesh("EmberHeartLeg", side * 5.3, 0, 0, stone, { Role = leg }))
	end
	return {
		Pieces = list,
		Pivots = {
			Head = Vector3.new(0, 31.6, 0),
			Core = Vector3.new(0, 23, 0.6),
			ArmL = Vector3.new(-12, 30, 0),
			ArmR = Vector3.new(12, 30, 0),
			LegA = Vector3.new(0, 13, 0),
			LegB = Vector3.new(0, 13, 0),
		},
	}
end

-- A pit of slag with its fire: the vent, and a heap, a crack or a channel when it is stretched.
local function pit(x: number, z: number, scale: Vector3, turn: number, glow: Color3?, role: string?): { Piece }
	local at = rad(0, turn, 0)
	local list = { mesh("EmberBasin", x, 0, z, nil, { Scale = scale, Turn = at }) }
	if glow then
		table.insert(
			list,
			egg(
				x,
				0.5 * scale.Y,
				z,
				7.4 * scale.X,
				1.3 * scale.Y,
				7.4 * scale.Z,
				glow,
				{ Neon = true, Role = role, Turn = at }
			)
		)
	end
	return list
end

local function add(list: { Piece }, more: { Piece })
	table.move(more, 1, #more, #list + 1, list)
end

local function growth(roll: DeepModels.Roll, glow: Color3): { Piece }
	if not MeshKit.Has("EmberBasalt") then
		return growthPlain(roll, glow)
	end
	local pick = roll(0, 1)
	if pick < 0.3 then
		-- Basalt columns, their feet in the fire of a seam
		local tall = roll(0.7, 1.25)
		return {
			mesh(
				"EmberBasalt",
				roll(-2, 2),
				0,
				2,
				nil,
				{ Scale = Vector3.new(1.15, tall, 1.15), Turn = rad(0, roll(-20, 20), 0) }
			),
			mesh("EmberBasalt", -12, 0, 1, Color3.fromRGB(226, 220, 226), { Scale = 0.55, Turn = rad(0, 150, 0) }),
			egg(1, 0.5, -6.6, 2.6, 1.3, 2, glow, { Neon = true, Role = "Pulse" }),
			egg(-6, 0.4, -4.4, 1.6, 0.9, 1.4, HOT, { Neon = true, Role = "Pulse" }),
		}
	elseif pick < 0.55 then
		-- Cracks in the ground with fire below, and a stump of basalt
		local list = pit(0, 0, Vector3.new(1.5, 0.7, 0.4), 20, glow, "Pulse")
		add(list, pit(-9, 5, Vector3.new(0.9, 0.55, 0.3), -50, HOT, "Pulse"))
		table.insert(
			list,
			mesh("EmberBasalt", 8, 0, 4, nil, { Scale = Vector3.new(0.6, 0.24, 0.6), Turn = rad(0, 200, 0) })
		)
		return list
	elseif pick < 0.8 then
		-- Chains from the dark above, over an anvil that nobody came back to
		local h = roll(46, 62)
		local x = roll(-4, 4)
		local at = CFrame.new(-7, 0, -2) * rad(0, roll(10, 40), 0)
		return {
			box(x, 84 - h / 2, -5, 1.3, h, 1.3, IRON, { Material = METAL, Role = "Sway" }),
			box(x + 4, 84 - h * 0.35, -3, 1, h * 0.7, 1, shade(IRON, -0.2), { Material = METAL, Role = "Sway" }),
			mesh("EmberAnvil", -7, 0, -2, nil, { Scale = 0.75, Turn = at.Rotation }),
			piece(
				"Ellipsoid",
				0,
				0,
				0,
				Vector3.new(0.8, 2, 3.2),
				glow,
				{ Neon = true, Role = "Pulse", Turn = at * CFrame.new(1.6, 6.5, 0) * rad(0, 12, -24) }
			),
		}
	end
	-- A heap of slag that still glows, and an old chimney
	local h = roll(40, 70)
	local list = pit(-1, -1, Vector3.new(1.15, 2, 0.8), roll(-30, 30), glow, "Pulse")
	table.insert(
		list,
		mesh("EmberForge", 9, 0, 3, nil, { Scale = Vector3.new(0.62, h / 42, 0.62), Turn = rad(0, roll(-20, 20), 2) })
	)
	table.insert(list, egg(4, 0.5, -6, 2, 1, 1.6, HOT, { Neon = true }))
	return list
end

-- Sites -------------------------------------------------------------------------------------------------------------

-- A furnace with an arched mouth and a crooked chimney. Lit: fire in its mouth and light around it.
local function coldForge(roll: DeepModels.Roll, used: boolean, quality: DeepModels.Quality): { Piece }
	if not MeshKit.Has("EmberForge") then
		return coldForgePlain(roll, used, quality)
	end
	local list = {
		mesh("EmberForge", 0, 0, 0),
		mesh("EmberAnvil", -15, 0, -3, nil, { Scale = 0.5, Turn = rad(0, 30, 0) }),
	}
	if used then
		table.insert(list, egg(0, 4.4, -3.6, 8.6, 7.6, 6, EMBER, { Neon = true, Role = "Fire" }))
		table.insert(list, egg(0, 3.4, -4.6, 5, 4.4, 3.4, YELLOW, { Neon = true, Role = "Lamp" }))
		table.insert(list, egg(1.8, 46, 5.2, 5, 5, 5, HOT, { Neon = true, Clear = 0.4, Role = "Float" }))
	else
		table.insert(list, egg(0, 1.2, -3.6, 8, 2, 5, Color3.fromRGB(62, 60, 66)))
		table.insert(list, egg(2, 2, -4.6, 1.4, 1, 1, EMBER, { Neon = true, Role = "Pulse" }))
	end
	return list
end

-- A pool for cooling iron, walled with slag. Struck, the water goes up in steam and the stones under it show red.
local function quenchBarrel(roll: DeepModels.Roll, used: boolean, quality: DeepModels.Quality): { Piece }
	if not MeshKit.Has("EmberBasin") then
		return quenchBarrelPlain(roll, used, quality)
	end
	local water = Color3.fromRGB(90, 200, 230)
	local list = { mesh("EmberBasin", 0, 0, 0, nil, { Scale = Vector3.new(1, 2.4, 1) }) }
	if used then
		table.insert(list, egg(0, 9, -1, 9, 5, 7, STEAM, { Clear = 0.72, Role = "Float" }))
		table.insert(list, egg(4, 14, 1, 6, 4, 5, STEAM, { Clear = 0.82, Role = "Float" }))
		return list
	end
	table.insert(list, drum(0, 5, 0, 4.6, 0.4, water, { Clear = 0.3, Role = "Pulse" }))
	-- Tongs that somebody left in it
	table.insert(list, box(1.4, 9, 0.6, 0.7, 9, 0.7, IRON, { Material = METAL, Turn = rad(10, 0, -22) }))
	table.insert(list, box(2.4, 9, -0.4, 0.7, 9, 0.7, IRON, { Material = METAL, Turn = rad(-6, 0, -30) }))
	table.insert(list, egg(0, 10, 0, 5, 3, 5, STEAM, { Clear = 0.85, Role = "Float" }))
	return list
end

-- Two halves of a mould as tall as a golem, with the shape of the first one glowing between them.
local function firstMould(roll: DeepModels.Roll, used: boolean, quality: DeepModels.Quality): { Piece }
	if not MeshKit.Has("EmberMould") then
		return firstMouldPlain(roll, used, quality)
	end
	local gold = Color3.fromRGB(255, 206, 110)
	local open = if used then 50 else 16
	local list = {
		mesh("EmberMould", -9.5, 0.6, 4, CAST, { Turn = rad(0, open, 0) }),
		mesh("EmberMould", 9.5, 0.6, 4, CAST, { Turn = rad(0, -open, 0) }),
		mesh("EmberBasin", 0, 0, 0, Color3.fromRGB(190, 180, 176), { Scale = Vector3.new(2, 0.5, 2) }),
	}
	if used then
		table.insert(list, egg(0, 0.8, 0, 15, 1.2, 15, gold, { Neon = true, Clear = 0.4, Role = "Pulse" }))
		return list
	end
	table.insert(list, egg(0, 13.4, 1.6, 8, 9, 3.6, gold, { Neon = true, Role = "Pulse" }))
	table.insert(list, egg(0, 21, 1.6, 4.8, 4.8, 3.4, gold, { Neon = true, Role = "Lamp" }))
	table.insert(list, egg(-2, 5, 1.6, 3, 8.4, 3, gold, { Neon = true, Role = "Pulse" }))
	table.insert(list, egg(2, 5, 1.6, 3, 8.4, 3, gold, { Neon = true, Role = "Pulse" }))
	table.insert(list, box(0, 30, 1, 1.2, 60, 1.2, gold, { Neon = true, Clear = 0.8 }))
	return list
end

-- A golem that was never finished, still standing in its mould: Hollowheart's small brother, with one arm.
local function halfGolem(roll: DeepModels.Roll, used: boolean, quality: DeepModels.Quality): { Piece }
	if not MeshKit.Has("EmberHeartTorso") then
		return halfGolemPlain(roll, used, quality)
	end
	local stone = Color3.fromRGB(186, 172, 172)
	local lean = roll(-5, 5)
	local size = 0.62
	local stand = rad(-6, 0, lean)
	local shoulder = CFrame.new(0, 0, 2) * stand * CFrame.new(-13.4 * size, 30 * size, 0) * rad(0, 0, -5)
	return {
		mesh("EmberMould", 0, 0, 8.4, CAST, { Scale = Vector3.new(1.7, 1.12, 1.3), Turn = rad(-6, 0, 0) }),
		mesh("EmberHeartTorso", 0, 0, 2, stone, { Scale = size, Turn = stand }),
		mesh("EmberHeartHead", 0, 0, 2, shade(stone, 0.2), { Scale = size, Turn = stand * rad(0, lean * 3, 0) }),
		-- The other arm was never poured
		mesh("EmberHeartArm", shoulder.X, shoulder.Y, shoulder.Z, stone, { Scale = size, Turn = shoulder.Rotation }),
		mesh("EmberHeartLeg", -5.3 * size, 0, 2, shade(stone, -0.15), { Scale = size }),
		mesh("EmberHeartLeg", 5.3 * size, 0, 2, shade(stone, -0.15), { Scale = size }),
	}
end

local function brokenAnvil(roll: DeepModels.Roll, used: boolean, quality: DeepModels.Quality): { Piece }
	if not MeshKit.Has("EmberAnvil") then
		return brokenAnvilPlain(roll, used, quality)
	end
	local at = rad(0, roll(14, 26) - 20, 0)
	return {
		mesh("EmberAnvil", 0, 0, 0, nil, { Turn = at }),
		-- Where it broke, it is still hot
		piece(
			"Ellipsoid",
			0,
			0,
			0,
			Vector3.new(1, 2.6, 4.4),
			EMBER,
			{ Neon = true, Role = "Pulse", Turn = at * CFrame.new(2.1, 8.7, 0) * rad(0, 12, -24) }
		),
	}
end

-- A pit in the ground with fire in it.
local function fireVent(roll: DeepModels.Roll): { Piece }
	if not MeshKit.Has("EmberBasin") then
		return fireVentPlain(roll)
	end
	return pit(0, 0, Vector3.one, roll(0, 360), EMBER, "Pulse")
end

-- Landmarks ---------------------------------------------------------------------------------------------------------

-- Three halls in turn: a great crucible on chains, a ring of furnaces, a wheel of stone fists under the roof.
local function hall(radius: number, index: number, roll: DeepModels.Roll, quality: DeepModels.Quality): { Piece }
	if not MeshKit.Has("EmberBasin") then
		return hallPlain(radius, index, roll, quality)
	end
	local list: { Piece } = {}
	local kind = index % 3
	if kind == 0 then
		-- The crucible hangs high over the middle and still drips; the roof over it is burnt open
		table.insert(list, mesh("EmberBasin", 0, 50, 0, nil, { Scale = Vector3.new(2, 6, 2) }))
		table.insert(list, egg(0, 63, 0, 17, 5, 17, HOT, { Neon = true, Role = "Lamp" }))
		table.insert(list, mesh("EmberBasin", 0, 85, 0, nil, { Scale = Vector3.new(3, 4, 3), Turn = rad(180, 0, 0) }))
		for chain = 1, 3 do
			local x, z = around(chain, 3, 12.5)
			table.insert(list, box(x, 75, z, 1.6, 18, 1.6, shade(IRON, -0.2), { Material = METAL }))
		end
		table.insert(list, egg(0, 47, 0, 1.2, 3.6, 1.2, YELLOW, { Neon = true, Role = "Float" }))
		-- Pits of fire around it
		for post = 1, 4 do
			local x, z, turn = around(post, 4, radius * 0.72, 0.5)
			add(list, pit(x, z, Vector3.one * 1.3, turn, EMBER, "Pulse"))
		end
	elseif kind == 1 then
		-- Furnaces around the rim, their mouths to the middle
		for post = 1, 5 do
			local x, z, turn = around(post, 5, radius * 0.82, roll(-0.15, 0.15))
			local h = roll(60, 84)
			table.insert(
				list,
				mesh(
					"EmberForge",
					x,
					0,
					z,
					Color3.fromRGB(255 - 14 * (post % 3), 250 - 16 * (post % 3), 250 - 16 * (post % 3)),
					{ Scale = Vector3.new(1.3, h / 52, 1.3), Turn = rad(0, turn, 0) }
				)
			)
			table.insert(
				list,
				piece(
					"Ellipsoid",
					x,
					h / 52 * 4.2,
					z,
					Vector3.new(10.6, h / 52 * 7, 7.4),
					if post % 2 == 0 then EMBER else HOT,
					{
						Neon = true,
						Role = if post == 1 then "Lamp" else "Pulse",
						Turn = rad(0, turn, 0) * CFrame.new(0, 0, -5),
					}
				)
			)
		end
		for post = 1, 4 do
			local x, z = around(post, 4, radius * 0.4, 0.3)
			table.insert(list, box(x, 84 - 14, z, 1.4, 28, 1.4, IRON, { Material = METAL, Role = "Sway" }))
		end
	else
		-- A wheel under the roof that turns no more: beams of basalt, and on them the fists that were its hammers
		table.insert(
			list,
			mesh("EmberBasin", 0, 77, 0, nil, { Scale = Vector3.new(1.1, 4, 1.1), Turn = rad(180, 0, 0) })
		)
		table.insert(list, egg(0, 68, 0, 7, 4, 7, EMBER, { Neon = true, Role = "Lamp" }))
		for spoke = 1, 6 do
			local x, z, turn = around(spoke, 6, 38)
			local drop = if spoke % 3 == 0 then 12 else 0
			table.insert(
				list,
				mesh(
					"EmberHeartArm",
					x,
					74 - drop,
					z,
					if spoke % 2 == 0 then CAST else shade(CAST, 0.3),
					{ Scale = 0.66, Turn = rad(0, turn, 0) }
				)
			)
		end
		for spoke = 1, 6 do
			local x, z, turn = around(spoke, 6, 3)
			table.insert(
				list,
				mesh(
					"EmberBasalt",
					x,
					72,
					z,
					nil,
					{ Scale = Vector3.new(0.3, 1.08, 0.36), Turn = rad(0, turn, 0) * rad(90, 0, 0) }
				)
			)
		end
	end
	return cut(list, quality, 7, 3)
end

-- Hollowheart's hall: its heart hangs over the middle, held out of its reach by three arms of stone; channels of
-- embers run to the middle from the furnaces that went out, between the moulds of all the golems that were made here.
local function arena(radius: number, roll: DeepModels.Roll, quality: DeepModels.Quality): { Piece }
	if not MeshKit.Has("EmberBasin") then
		return arenaPlain(radius, roll, quality)
	end
	local list: { Piece } = {}
	local glow = DeepConfig.Mobs.Hollowheart.Glow
	-- Low: the heart under the burnt roof, and four channels
	table.insert(
		list,
		egg(0, 66, 0, 13, 17, 13, glow, { Neon = true, Role = "Float", Clear = 0.15, Turn = rad(0, 0, 12) })
	)
	table.insert(list, mesh("EmberBasin", 0, 86, 0, nil, { Scale = Vector3.new(2.6, 4, 2.6), Turn = rad(180, 0, 0) }))
	for river = 1, 4 do
		local x, z, turn = around(river, 4, radius * 0.6, 0.5)
		table.insert(
			list,
			mesh(
				"EmberBasin",
				x,
				0,
				z,
				nil,
				{ Scale = Vector3.new(0.6, 0.7, radius * 0.62 / 15), Turn = rad(0, turn, 0) }
			)
		)
	end
	-- Medium: the arms that hold the heart, and the furnaces at the rim
	for arm = 1, 3 do
		local x, z, turn = around(arm, 3, 14)
		table.insert(
			list,
			mesh("EmberHeartArm", x, 87, z, CAST, { Scale = 0.9, Turn = rad(0, turn, 0) * rad(16, 0, 0) })
		)
	end
	for mouth = 1, 3 do
		local x, z, turn = around(mouth, 3, radius * 0.9, 0.25)
		table.insert(
			list,
			mesh("EmberForge", x, 0, z, nil, { Scale = Vector3.new(2, 1.25, 1.6), Turn = rad(0, turn, 0) })
		)
	end
	-- High: fire in the channels and the mouths, moulds between them, pits around the middle, chains
	for river = 1, 4 do
		local x, z, turn = around(river, 4, radius * 0.6, 0.5)
		table.insert(
			list,
			egg(
				x,
				0.4,
				z,
				2.8,
				0.9,
				radius * 0.5,
				if river % 2 == 0 then EMBER else HOT,
				{ Neon = true, Role = "Pulse", Turn = rad(0, turn, 0) }
			)
		)
	end
	for mouth = 1, 3 do
		local x, z, turn = around(mouth, 3, radius * 0.9, 0.25)
		table.insert(
			list,
			piece("Ellipsoid", x, 5.4, z, Vector3.new(17, 11, 12), if mouth == 1 then YELLOW else EMBER, {
				Neon = true,
				Role = if mouth == 1 then "Lamp" else "Pulse",
				Turn = rad(0, turn, 0) * CFrame.new(0, 0, -5),
			})
		)
	end
	for mould = 1, 3 do
		local x, z, turn = around(mould, 3, radius * 0.88, 0.75)
		table.insert(
			list,
			mesh(
				"EmberMould",
				x,
				0,
				z,
				CAST,
				{ Scale = Vector3.new(2.1, 1.6, 1.5), Turn = rad(0, turn, 0) * rad(-5, 0, roll(-4, 4)) }
			)
		)
	end
	for ring = 1, 4 do
		local x, z, turn = around(ring, 4, radius * 0.5)
		add(list, pit(x, z, Vector3.one * 0.9, turn))
	end
	for chain = 1, 4 do
		local x, z = around(chain, 4, radius * 0.45, 0.4)
		local h = roll(22, 36)
		table.insert(list, box(x, 84 - h / 2, z, 1.6, h, 1.6, shade(IRON, -0.2), { Material = METAL, Role = "Sway" }))
	end
	return cut(list, quality, 12, 6)
end

local Looks: { [string]: AreaTypes.Look } = {
	FireVent = { Color = EMBER, From = "Below", Shape = "Cylinder", Size = 30, Neon = true, Sound = "EmberHiss" },
	CinderBurst = { Color = HOT, From = "Below", Shape = "Ball", Size = 12, Neon = true, Sound = "EmberPuff" },
	SlagSlam = { Color = Color3.fromRGB(96, 80, 84), From = "Above", Shape = "Block", Size = 9, Sound = "EmberClang" },
	SlagLine = { Color = HOT, From = "Along", Shape = "Block", Size = 7, Neon = true, Sound = "EmberClang" },
	HollowFlame = {
		Color = DeepConfig.Mobs.Hollowheart.Glow,
		From = "Along",
		Shape = "Ball",
		Size = 9,
		Neon = true,
		Sound = "EmberHiss",
	},
}

local Poses: { [string]: (pose: DeepModels.Pose, info: AreaTypes.PoseInfo) -> () } = {
	-- Hops like a spark
	Cinderling = function(pose, info)
		pose.Lift += math.abs(math.sin(info.Stride * 2 + info.Phase)) * 1.6 * info.Pace
	end,
	-- Rocks from side to side under its load
	Slaghulk = function(pose, info)
		pose.Roll += math.sin(info.Stride + info.Phase) * 4 * info.Pace
	end,
}

local Area: AreaTypes.Area = {
	Meshes = MESHES,
	Growth = growth,
	Mobs = { Hollowheart = hollowheart, Cinderling = cinderling, Slaghulk = slaghulk },
	Sites = {
		ColdForge = coldForge,
		QuenchBarrel = quenchBarrel,
		FirstMould = firstMould,
		HalfGolem = halfGolem,
		BrokenAnvil = brokenAnvil,
	},
	Vents = { ["Fire Vent"] = fireVent },
	Hall = hall,
	Arena = arena,
	Looks = Looks,
	Poses = Poses,
	Murmurs = {
		{ Sound = "EmberChain", Every = { 9, 20 }, Loud = 0.5 },
		{ Sound = "EmberHiss", Every = { 14, 30 }, Loud = 0.35 },
		{ Sound = "EmberClang", Every = { 30, 60 }, Loud = 0.3 },
	},
}

return table.freeze(Area)
