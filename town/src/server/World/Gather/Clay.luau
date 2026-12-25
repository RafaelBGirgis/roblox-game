--!strict
-- Where clay can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local World = script.Parent.Parent
local Kit = require(World.Kit)
local WorldConfig = require(game:GetService("ReplicatedStorage").Shared.Config.WorldConfig)
local rgb = Color3.fromRGB

local CLAY = { rgb(196, 112, 78), rgb(212, 130, 90), rgb(226, 150, 106), rgb(236, 170, 126) }
local WET, POT = rgb(166, 90, 66), { rgb(218, 118, 80), rgb(236, 152, 104), rgb(198, 96, 72) }
local TURF, WOODEN, IRON = rgb(118, 170, 86), rgb(160, 114, 76), rgb(120, 122, 132)
local EARTH: Kit.Props = { Material = Enum.Material.Ground }
local STEP: Kit.Props = { Material = Enum.Material.Ground, Collide = true, Shadow = true }
local WOOD: Kit.Props = { Material = Enum.Material.Wood }

-- 4 parts
local function pot(folder: Instance, foot: CFrame, size: number, color: Color3)
	Kit.Disc(folder, foot, size * 0.55, size * 0.35, color, { Shadow = true })
	Kit.Disc(folder, foot * CFrame.new(0, size * 0.3, 0), size * 0.75, size * 0.7, color, { Shadow = true })
	Kit.Disc(folder, foot * CFrame.new(0, size * 0.98, 0), size * 0.42, size * 0.22, Kit.Shade(color, -0.12))
	Kit.Disc(folder, foot * CFrame.new(0, size * 1.18, 0), size * 0.58, size * 0.14, Kit.Shade(color, 0.12))
end

-- 7 parts, the load in the middle
local function barrow(folder: Instance, frame: CFrame)
	Kit.Box(folder, frame * CFrame.new(0, 2.8, 0) * CFrame.Angles(0.08, 0, 0), Vector3.new(5, 2.2, 7), WOODEN, WOOD)
	Kit.Ball(folder, frame * Vector3.new(0, 3.4, 0.2), 2.3, CLAY[2], EARTH)
	Kit.Box(folder, frame * CFrame.new(0, 1.5, -4.6), Vector3.new(0.9, 3, 3), IRON, { Shape = Enum.PartType.Cylinder })
	for _, side in { -1, 1 } do
		Kit.Beam(
			folder,
			frame * Vector3.new(side * 0.9, 1.5, -4.6),
			frame * Vector3.new(side * 2.6, 3.2, 7.5),
			0.6,
			WOODEN,
			WOOD
		)
		Kit.Beam(
			folder,
			frame * Vector3.new(side * 2.1, 2.4, 2.6),
			frame * Vector3.new(side * 2.1, 0, 3.2),
			0.6,
			WOODEN,
			WOOD
		)
	end
end

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	local radius = WorldConfig.GatherRadius
	Kit.Drum(folder, at - Vector3.new(0, 1.7, 0), radius, 2, CLAY[3], EARTH)
	Kit.Drum(folder, at + Vector3.new(-3, -1.5, 2), radius * 0.66, 2, CLAY[2], EARTH)
	Kit.Drum(folder, at + Vector3.new(-5, -1.3, 4), radius * 0.36, 2, WET, EARTH)
	Kit.Drum(folder, at + Vector3.new(-6, -0.78, 5), radius * 0.2, 1.5, rgb(150, 178, 176), {
		Material = Enum.Material.Glass,
		Transparency = 0.2,
	})
	-- The bank on one side, cut in three steps; grass still grows on top
	local frame = CFrame.new(at) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0)
	for piece = -2, 2 do
		local high = 3 - math.abs(piece) * dice.Range(0.6, 0.8)
		for step = 1, 3 do
			local out = radius - 13 + step * 4.6
			local tall = high * (step * 1.6 - 0.4)
			if tall < 1.2 then
				continue
			end
			local block = frame
				* CFrame.Angles(0, piece * 0.42, 0)
				* CFrame.new(0, tall / 2, -out)
				* CFrame.Angles(0, dice.Range(-0.08, 0.08), 0)
			Kit.Box(folder, block, Vector3.new(out * 0.45, tall, 5.6), CLAY[4 - (step + piece) % 3], STEP)
			if step == 3 then
				Kit.Box(
					folder,
					block * CFrame.new(0, tall / 2 + 0.3, 0.6),
					Vector3.new(out * 0.43, 1, 5),
					TURF,
					{ Material = Enum.Material.Grass }
				)
			end
		end
	end
	barrow(folder, frame * CFrame.new(13, 0.3, 8) * CFrame.Angles(0, 0.7, 0))
	barrow(folder, frame * CFrame.new(-19, 0.3, -9) * CFrame.Angles(0, -2.2, 0))
	-- Pots in a stack, waiting for the cart
	for index, spot in { { 22, 22, 0 }, { 28, 19, 0 }, { 25, 26.5, 0 }, { 24.8, 22, 1 } } do
		local size = if spot[3] == 1 then 3.6 else dice.Range(4, 4.8)
		pot(folder, frame * CFrame.new(spot[1], 0.2 + spot[3] * 5.6, spot[2]), size, POT[index % 3 + 1])
	end
	pot(folder, frame * CFrame.new(-22, 1.8, 22) * CFrame.Angles(1.4, 0.5, 0), 4.4, POT[1])
	-- Lumps, a spade
	for index = 1, 5 do
		local angle = index * 1.25
		Kit.Ball(
			folder,
			frame * Vector3.new(math.cos(angle) * 16 - 4, 0.4, math.sin(angle) * 15 + 4),
			dice.Range(1.4, 2.8),
			CLAY[index % 3 + 1],
			EARTH
		)
	end
	local spade = frame * CFrame.new(3, 0, -12) * CFrame.Angles(0.25, 0.4, 0.12)
	Kit.Box(folder, spade * CFrame.new(0, 0.8, 0), Vector3.new(2.4, 3, 0.4), IRON, { Material = Enum.Material.Metal })
	Kit.Box(folder, spade * CFrame.new(0, 5.4, 0), Vector3.new(0.6, 7, 0.6), WOODEN, WOOD)
	Kit.Box(folder, spade * CFrame.new(0, 9, 0), Vector3.new(2.2, 0.6, 0.6), WOODEN, WOOD)
end
