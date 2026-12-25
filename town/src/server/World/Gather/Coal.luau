--!strict
-- Where coal can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local rgb = Color3.fromRGB
local NATURE = "WorldNature"
local ROCKS = { rgb(255, 178, 142), rgb(255, 192, 156), rgb(246, 168, 136) }
local COAL = { rgb(112, 100, 124), rgb(124, 112, 138), rgb(98, 88, 112) }
local DUST = rgb(206, 158, 140)
local WHITE = Color3.new(1, 1, 1)

local ROCK: Kit.Props = { Name = "Rock", Collide = true, Transparency = 1 }
local FLOOR: Kit.Props = { Name = "Floor", Collide = true, Transparency = 1 }

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	local reach = WorldConfig.GatherRadius
	Kit.Drum(folder, at - Vector3.new(0, 2.6, 0), reach, 3, DUST, FLOOR)
	Kit.Drum(folder, at - Vector3.new(0, 2.6, 0), reach - 3, 3.3, DUST, FLOOR)
	Models.Place(folder, "WorldRedSteps", "Patch", CFrame.new(at), Vector3.new(reach / 12, 1.1, reach / 12), {
		Name = "Dust",
		Tint = DUST,
	})
	local base = CFrame.new(at) * CFrame.Angles(0, 0.7, 0)

	-- A hump of rock at the back, with coal that sticks out of it
	local lumps = { { -13, 22, 20, 26 }, { 4, 25, 25, 34 }, { 20, 20, 17, 21 } }
	for index, lump in lumps do
		local wide, tall = lump[3], lump[4]
		local turn = base
			* CFrame.new(lump[1], tall / 2 - 3, lump[2])
			* CFrame.Angles(dice.Range(-0.08, 0.08), dice.Range(-0.3, 0.3), dice.Range(-0.1, 0.1))
		Kit.Box(folder, turn, Vector3.new(wide, tall, 17), WHITE, ROCK)
		Models.Place(
			folder,
			NATURE,
			"Boulder",
			turn * CFrame.new(0, 2 - tall / 2, 0),
			Vector3.new(wide / 18, tall / 15.5, 1.2),
			{ Name = "Hump", Shadow = true, Tint = ROCKS[index] }
		)
		for seam = 0, 1 do
			local side = if (index + seam) % 2 == 0 then 1 else -1
			Models.Place(
				folder,
				NATURE,
				"BigRock",
				turn * CFrame.new(side * wide * 0.32, tall * (0.02 + seam * 0.2), -5.5) * CFrame.Angles(0, index, 0.2),
				0.8 - seam * 0.2,
				{ Name = "Coal", Tint = COAL[seam + 1] }
			)
		end
	end
	-- The way in for the tiny people, and their rails to the edge, with carts on them
	local door = Models.Place(folder, "WorldHomeFolk", "MineDoor", base * CFrame.new(2, 0.3, 13), 2.2, {
		Name = "MineDoor",
		Shadow = true,
	})
	local light = Instance.new("PointLight")
	light.Color = rgb(255, 196, 100)
	light.Range = 36
	light.Brightness = 1.6
	light.Parent = door:FindFirstChild("Glow") or door
	for index, z in { 3, -9, -23 } do
		local cart = base * CFrame.new(2, 0.8, z)
		Models.Place(folder, "WorldHomeFolk", "OreCart", cart, 1.8, { Name = "Cart", Shadow = true })
		if index ~= 1 then
			Models.Place(folder, NATURE, "Rock", cart * CFrame.new(0, 3.6, 0) * CFrame.Angles(0, index, 0), 1.5, {
				Name = "Coal",
				Tint = COAL[2],
			})
		end
	end

	-- Heaps: a large lump with small ones round it
	for _, heap in { { -20, -8, 11 }, { 22, -10, 9 }, { -12, -26, 7 } } do
		for index = 1, 6 do
			local angle = index * 1.26
			local out = if index == 6 then 0 else heap[3] * 0.55
			local size = heap[3] * (if index == 6 then 0.95 else dice.Range(0.45, 0.75))
			Models.Place(
				folder,
				NATURE,
				if index == 6 then "BigRock" else "Rock",
				base
					* CFrame.new(heap[1] + math.cos(angle) * out, 0.3, heap[2] + math.sin(angle) * out)
					* CFrame.Angles(0, dice.Range(0, 6), 0),
				size / (if index == 6 then 8 else 3),
				{ Name = "Coal", Shadow = index == 6, Tint = dice.Pick(COAL) }
			)
		end
	end
	-- A shovel somebody left in the first one
	Models.Place(
		folder,
		"WorldShallows",
		"Spade",
		base * CFrame.new(-15, 2.5, -13) * CFrame.Angles(0.25, 0.8, -0.3),
		0.45
	)
end
