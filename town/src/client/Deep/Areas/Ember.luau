--!strict
-- How The Last Ember look: what grows there, its mobs, sites and sounds. The numbers are in Config/Deep/Ember.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)

local DeepModels = require(script.Parent.Parent.DeepModels)
local AreaTypes = require(script.Parent.AreaTypes)

type Piece = DeepModels.Piece

local box, egg, drum, rad, shade = DeepModels.Box, DeepModels.Egg, DeepModels.Drum, DeepModels.Turn, DeepModels.Shade

local function hollowheart(): DeepModels.Mob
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

local function growth(roll: DeepModels.Roll, glow: Color3): { Piece }
	local basalt = Color3.fromRGB(52, 42, 48)
	local list = {}
	if roll(0, 1) < 0.55 then
		for index = 1, 4 do
			local h = roll(8, 30)
			table.insert(list, drum(index * 5 - 12.5, h / 2, roll(-2, 3), 3, h, shade(basalt, index * 0.05)))
		end
		table.insert(list, egg(0, 0.2, -4, 18, 1, 5, glow, { Neon = true }))
	else
		-- A crack in the ground with fire below
		table.insert(list, box(0, 0.05, 0, 18, 0.3, 2.4, glow, { Neon = true, Turn = rad(0, 20, 0) }))
		table.insert(list, box(-9, 0.05, 5, 10, 0.3, 1.6, glow, { Neon = true, Turn = rad(0, -50, 0) }))
		table.insert(
			list,
			box(7, 0.05, -6, 9, 0.3, 1.4, Color3.fromRGB(255, 180, 90), { Neon = true, Turn = rad(0, -40, 0) })
		)
		table.insert(list, box(8, 2, 4, 6, 5, 5, basalt, { Turn = rad(14, 30, 20) }))
	end
	return list
end

local Area: AreaTypes.Area = {
	Growth = growth,
	Mobs = { Hollowheart = hollowheart },
	Sites = {},
}

return table.freeze(Area)
