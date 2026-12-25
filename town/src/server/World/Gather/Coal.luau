--!strict
-- Where coal can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local rgb = Color3.fromRGB
local ROCKS = { rgb(150, 82, 62), rgb(178, 100, 72), rgb(130, 72, 60) }
local COAL = { rgb(44, 42, 52), rgb(58, 56, 68), rgb(34, 32, 42) }
local FLOOR = rgb(120, 88, 80)
local DUST = rgb(92, 72, 74)
local WOOD = rgb(148, 100, 66)
local IRON = rgb(142, 146, 160)
local WARM = rgb(255, 196, 100)

local ROCK: Kit.Props = { Material = Enum.Material.Sandstone, Collide = true, Shadow = true }
local BLACK: Kit.Props = { Name = "Coal", Material = Enum.Material.Slate, Shadow = true }
local TIMBER: Kit.Props = { Material = Enum.Material.Wood, Shadow = true }

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	local reach = WorldConfig.GatherRadius
	Kit.Drum(
		folder,
		at - Vector3.new(0, 2.6, 0),
		reach,
		3,
		FLOOR,
		{ Material = Enum.Material.Sandstone, Collide = true }
	)
	Kit.Drum(
		folder,
		at - Vector3.new(0, 2.6, 0),
		reach - 3,
		3.3,
		DUST,
		{ Material = Enum.Material.Ground, Collide = true }
	)
	local base = CFrame.new(at) * CFrame.Angles(0, 0.7, 0)

	-- A hump of rock at the back, with seams of coal through it
	local lumps = { { -13, 22, 20, 26 }, { 4, 25, 25, 34 }, { 20, 20, 17, 21 } }
	for index, lump in lumps do
		local turn = base
			* CFrame.new(lump[1], lump[4] / 2 - 3, lump[2])
			* CFrame.Angles(dice.Range(-0.08, 0.08), dice.Range(-0.3, 0.3), dice.Range(-0.1, 0.1))
		Kit.Box(folder, turn, Vector3.new(lump[3], lump[4], 17), ROCKS[index], ROCK)
		Kit.Box(
			folder,
			turn * CFrame.new(0, lump[4] * 0.5, 0) * CFrame.Angles(0, 0.2, 0.05),
			Vector3.new(lump[3] * 0.84, 4, 14),
			ROCKS[index % 3 + 1],
			ROCK
		)
		for seam = 0, 1 do
			Kit.Box(
				folder,
				turn * CFrame.new(0, lump[4] * (0.08 + seam * 0.24), 0) * CFrame.Angles(0, 0, 0.12),
				Vector3.new(lump[3] + 0.8, 3.2 - seam, 17.8),
				COAL[seam + 1],
				BLACK
			)
		end
	end
	-- The way in, for the tiny people
	Kit.Box(folder, base * CFrame.new(2, 5.4, 15.6), Vector3.new(8.4, 10, 2), COAL[3])
	for _, side in { -1, 1 } do
		Kit.Box(folder, base * CFrame.new(2 + side * 5, 5.4, 14.4), Vector3.new(1.8, 11, 2.4), WOOD, TIMBER)
	end
	Kit.Box(folder, base * CFrame.new(2, 11.4, 14.4), Vector3.new(14, 2, 2.8), WOOD, TIMBER)
	local lamp = Kit.Box(folder, base * CFrame.new(2, 9, 13.2), Vector3.new(1.8, 2.2, 1.8), WARM, {
		Name = "Lamp",
		Material = Enum.Material.Neon,
	})
	local light = Instance.new("PointLight")
	light.Color = WARM
	light.Range = 36
	light.Brightness = 1.6
	light.Parent = lamp

	-- Rails from the door to the edge, and carts on them
	for _, side in { -1, 1 } do
		Kit.Box(
			folder,
			base * CFrame.new(2 + side * 2.3, 1.4, -8),
			Vector3.new(0.6, 0.7, 46),
			IRON,
			{ Material = Enum.Material.Metal }
		)
	end
	for index = 0, 8 do
		Kit.Box(folder, base * CFrame.new(2, 0.9, 13 - index * 5.2), Vector3.new(7.4, 0.6, 1.5), WOOD, TIMBER)
	end
	for index, z in { 3, -9, -23 } do
		local cart = base * CFrame.new(2, 0, z)
		Kit.Box(
			folder,
			cart * CFrame.new(0, 4.4, 0),
			Vector3.new(6.4, 4.2, 8),
			if index == 2 then rgb(204, 92, 70) else IRON,
			TIMBER
		)
		Kit.Box(folder, cart * CFrame.new(0, 2.1, 0), Vector3.new(6.8, 1.6, 5.4), COAL[1])
		if index ~= 1 then
			Kit.Box(
				folder,
				cart * CFrame.new(0, 6.8, 0) * CFrame.Angles(0.2, 0.5, 0.1),
				Vector3.new(4.4, 2.6, 5),
				COAL[2],
				BLACK
			)
		end
	end

	-- Heaps: a few large lumps with small ones round them
	for _, heap in { { -20, -8, 11 }, { 22, -10, 9 }, { -12, -26, 7 } } do
		for index = 1, 6 do
			local angle = index * 1.26
			local out = if index == 6 then 0 else heap[3] * 0.55
			local size = heap[3] * (if index == 6 then 0.95 else dice.Range(0.45, 0.75))
			Kit.Box(
				folder,
				base
					* CFrame.new(heap[1] + math.cos(angle) * out, size * 0.36, heap[2] + math.sin(angle) * out)
					* CFrame.Angles(dice.Range(-0.5, 0.5), dice.Range(0, 3), dice.Range(-0.5, 0.5)),
				Vector3.new(size, size * 0.9, size * 0.9),
				dice.Pick(COAL),
				BLACK
			)
		end
	end
	-- A shovel somebody left in the first one
	Kit.Beam(
		folder,
		(base * CFrame.new(-16, 4, -12)).Position,
		(base * CFrame.new(-12, 15, -15)).Position,
		0.9,
		WOOD,
		TIMBER
	)
end
