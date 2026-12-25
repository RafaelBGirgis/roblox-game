--!strict
-- Where ore can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local STONE: Kit.Props = { Material = Enum.Material.Slate, Collide = true, Shadow = true }
local LOOSE: Kit.Props = { Material = Enum.Material.Slate }
local CRYSTAL: Kit.Props = { Name = "Crystal", Material = Enum.Material.Neon }
local WOOD: Kit.Props = { Material = Enum.Material.Wood }

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	Kit.Drum(folder, at - Vector3.new(0, 1.6, 0), WorldConfig.GatherRadius, 2, Palette.Gravel, {
		Name = "OutcropFloor",
		Material = Enum.Material.Pebble,
	})
	local center = CFrame.new(at) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0)
	local bright = dice.Pick(Palette.Crystals)

	-- A fan of crystals growing out of one spot, the middle one the longest
	local function crystals(frame: CFrame, long: number, count: number)
		for index = 1, count do
			local lean = if index == 1 then 0.1 else dice.Range(0.4, 0.8)
			local size = if index == 1 then long else long * dice.Range(0.45, 0.75)
			Kit.Box(
				folder,
				frame
					* CFrame.Angles(0, index * 2.3, 0)
					* CFrame.Angles(lean, 0, 0)
					* CFrame.new(0, size * 0.42, 0)
					* CFrame.Angles(0, math.pi / 4, 0),
				Vector3.new(long * 0.17, size, long * 0.17),
				Kit.Shade(bright, dice.Range(0, 0.35)),
				CRYSTAL
			)
		end
	end

	-- The outcrop: slabs that all lean the same way, as if they had been pushed up out of the ground, highest at the back
	local slabs = {
		{ 0, 10, 15, 27, 11 },
		{ -13, 7, 13, 19, 10 },
		{ 12, 5, 12, 21, 9 },
		{ -2, -3, 14, 12, 9 },
		{ 21, -2, 9, 11, 8 },
		{ -22, 1, 9, 9, 9 },
	}
	for index, slab in slabs do
		local x, z, wide, tall, deep = slab[1], slab[2], slab[3], slab[4], slab[5]
		local frame = center
			* CFrame.new(x, 0, z)
			* CFrame.Angles(0.24 + dice.Range(-0.07, 0.07), dice.Range(-0.25, 0.25), x * -0.009)
		Kit.Box(
			folder,
			frame * CFrame.new(0, tall * 0.38, 0),
			Vector3.new(wide, tall, deep),
			Kit.Shade(Palette.Rock, dice.Range(-0.14, 0.08)),
			STONE
		)
		-- A paler, broken layer on each big one
		if index <= 4 then
			Kit.Box(
				folder,
				frame * CFrame.new(wide * 0.12, tall * 0.42, -deep * 0.3) * CFrame.Angles(0, 0.08, 0.05),
				Vector3.new(wide * 0.62, tall * 0.7, deep * 0.6),
				Kit.Shade(Palette.RockWarm, dice.Range(-0.05, 0.1)),
				STONE
			)
		end
	end
	crystals(center * CFrame.new(-7, 1, -6) * CFrame.Angles(-0.35, 0, 0.1), 15, 5)
	crystals(center * CFrame.new(8, 1, -4) * CFrame.Angles(-0.3, 0, -0.2), 12, 4)
	crystals(center * CFrame.new(6, 20, 7) * CFrame.Angles(0.1, 0, -0.4), 11, 3)
	crystals(center * CFrame.new(-19, 10, 7) * CFrame.Angles(0, 0, 0.5), 9, 3)

	-- Loose rocks in heaps towards the edge of the floor, some with a crystal in them
	for heap = 1, 5 do
		local spot = center
			* CFrame.Angles(0, heap * 1.256 + dice.Range(-0.3, 0.3), 0)
			* CFrame.new(0, 0, dice.Range(28, 35))
		for rock = 1, 3 do
			local size = (4.4 - rock) * dice.Range(1.1, 1.7)
			local foot = spot * CFrame.new(rock * 3.1 - 5, size * 0.2, (rock % 2) * 2.4)
			Kit.Box(
				folder,
				foot * CFrame.Angles(dice.Range(-0.5, 0.5), dice.Range(0, 3), dice.Range(-0.4, 0.4)),
				Vector3.new(size * 1.2, size, size),
				Kit.Shade(Palette.Rock, dice.Range(-0.12, 0.12)),
				LOOSE
			)
		end
		if heap % 2 == 1 then
			crystals(spot * CFrame.new(-1, 0.5, 1), 5.5, 2)
		end
	end

	-- The way in of the tiny miners, their rails and a cart full of ore
	local door = center * CFrame.new(-3, 0, -8.6)
	Kit.Box(folder, door * CFrame.new(0, 2.4, 0.4), Vector3.new(4, 4.4, 2), Palette.Ink)
	Kit.Box(folder, door * CFrame.new(0, 4.9, -0.4), Vector3.new(6, 0.9, 2), Palette.Trunk, WOOD)
	for _, side in { -1, 1 } do
		Kit.Box(folder, door * CFrame.new(side * 2.3, 2.4, -0.4), Vector3.new(0.9, 4.6, 1.6), Palette.Trunk, WOOD)
		Kit.Box(folder, door * CFrame.new(side * 1.1, 0.65, -9), Vector3.new(0.35, 0.4, 18), Palette.RuinDark)
	end
	local cart = door * CFrame.new(0, 1.7, -13)
	Kit.Box(folder, cart, Vector3.new(3.4, 1.8, 4.6), Palette.Trunk, WOOD)
	Kit.Box(
		folder,
		cart * CFrame.new(0, 1, 0.2) * CFrame.Angles(0.3, 0.6, 0.2),
		Vector3.new(2, 1.8, 2.4),
		bright,
		CRYSTAL
	)
end
