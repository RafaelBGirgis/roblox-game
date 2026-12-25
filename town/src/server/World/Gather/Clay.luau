--!strict
-- Where clay can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local rgb = Color3.fromRGB

local RED, NATURE = "WorldRedSteps", "WorldNature"
local CLAY = { rgb(236, 142, 100), rgb(246, 164, 118), rgb(255, 184, 138) }
local WET = rgb(206, 118, 86)
local SOLID: Kit.Props = { Name = "Bank", Collide = true, Transparency = 1 }

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	local radius = WorldConfig.GatherRadius
	-- The pit: each layer lies a little higher and is wetter, with a puddle in the last
	for index, layer in { { 0, 0, 1 }, { -3, 2, 0.66 }, { -5, 4, 0.36 } } do
		local wide = radius * layer[3] / 12
		Models.Place(
			folder,
			RED,
			"Patch",
			CFrame.new(at + Vector3.new(layer[1], (index - 1) * 0.2, layer[2])) * CFrame.Angles(0, index * 2, 0),
			Vector3.new(wide, 0.6, wide),
			{ Name = "Floor", Tint = if index == 3 then WET else CLAY[4 - index] }
		)
	end
	Kit.Drum(folder, at + Vector3.new(-6, -0.7, 5), radius * 0.2, 1.7, rgb(150, 206, 214), {
		Name = "Puddle",
		Material = Enum.Material.Glass,
		Transparency = 0.2,
	})
	-- The bank on one side, cut in steps. What is solid of it stands unseen inside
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
			Kit.Box(folder, block, Vector3.new(out * 0.45, tall, 5.6), CLAY[1], SOLID)
		end
		local top = math.max(high * 4.4, 3)
		Models.Place(
			folder,
			"WorldLand",
			"RedSteps",
			frame * CFrame.Angles(0, piece * 0.42 + math.pi, 0) * CFrame.new(0, 0, radius - 4),
			Vector3.new(0.46, top / 18, 0.7),
			{ Name = "Bank", Shadow = true, Tint = CLAY[piece % 3 + 1]:Lerp(Color3.new(1, 1, 1), 0.6) }
		)
	end
	-- Two carts, loaded with clay
	for _, spot in { { 13, 8, 0.7 }, { -19, -9, -2.2 } } do
		local cart = frame * CFrame.new(spot[1], 0.3, spot[2]) * CFrame.Angles(0, spot[3], 0)
		Models.Place(folder, "WorldHome", "Cart", cart, 0.75, { Shadow = true })
		Models.Place(folder, NATURE, "Rock", cart * CFrame.new(0, 2.4, 0.6), 1.2, { Name = "Clay", Tint = CLAY[2] })
	end
	-- Pots in two rows, waiting for the cart
	Models.Place(
		folder,
		RED,
		"Pots",
		frame * CFrame.new(24, 0.3, 21) * CFrame.Angles(0, 0.7, 0),
		1.05,
		{ Shadow = true }
	)
	Models.Place(folder, RED, "Pots", frame * CFrame.new(-22, 0.3, 22) * CFrame.Angles(0, -0.8, 0), 0.8)
	-- Lumps, a spade
	for index = 1, 5 do
		local angle = index * 1.25
		Models.Place(
			folder,
			NATURE,
			"Rock",
			frame * CFrame.new(math.cos(angle) * 16 - 4, 0.2, math.sin(angle) * 15 + 4) * CFrame.Angles(0, index, 0),
			dice.Range(1, 1.9),
			{ Name = "Clay", Tint = CLAY[index % 3 + 1] }
		)
	end
	local spade = frame * CFrame.new(3, 0.4, -12) * CFrame.Angles(0.25, 0.4, 0.12)
	Models.Place(folder, "WorldShallows", "Spade", spade, 0.4)
end
