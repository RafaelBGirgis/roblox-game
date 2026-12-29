--!strict
-- Where coal can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local rgb = Color3.fromRGB
local NATURE = "WorldNature"
local COAL = { rgb(88, 88, 100), rgb(104, 104, 118), rgb(74, 74, 86) }
local DUST = rgb(128, 98, 84)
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

	-- A crag of the red rock at the back, with a black seam that comes out at its foot. What is solid stands unseen inside
	for _, block in { { -13, 24, 20, 20 }, { 5, 26, 24, 28 }, { 21, 23, 16, 18 } } do
		local inside = base * CFrame.new(block[1], block[4] / 2 - 3, block[2])
		Kit.Box(folder, inside, Vector3.new(block[3], block[4], 15), WHITE, ROCK)
	end
	Models.Place(
		folder,
		"WorldRedSteps",
		"CliffA",
		base * CFrame.new(3, -2, 26),
		Vector3.new(0.95, 0.8, 0.62),
		{ Name = "Crag", Shadow = true }
	)
	for index, seam in { { -17, 1, 15, 0.9 }, { -9, 4, 15.5, 0.7 }, { 12, 1.5, 14.5, 1 }, { 20, 3, 15, 0.75 } } do
		Models.Place(
			folder,
			NATURE,
			"Crystal",
			base * CFrame.new(seam[1], seam[2], seam[3]) * CFrame.Angles(0, index * 1.9, 0.15),
			seam[4] * 2,
			{ Name = "Coal", Tint = COAL[index % 3 + 1] }
		)
	end
	-- The way in for the miners, and their rails to the edge, with carts on them
	local door = Models.Place(folder, "WorldHomeFolk", "MineDoor", base * CFrame.new(2, 0.3, 13), 2.2, {
		Name = "MineDoor",
		Shadow = true,
	})
	local light = Instance.new("PointLight")
	light.Color = rgb(255, 196, 100)
	light.Range = 24
	light.Brightness = 0.9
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
				if index == 6 then "Crystal" else "Rock",
				base
					* CFrame.new(heap[1] + math.cos(angle) * out, 0.3, heap[2] + math.sin(angle) * out)
					* CFrame.Angles(0, dice.Range(0, 6), 0),
				size / (if index == 6 then 4 else 3),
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
