--!strict
-- Where ore can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local rgb = Color3.fromRGB
local NATURE = "WorldNature"
local WHITE = Color3.new(1, 1, 1)
local DARK = rgb(178, 172, 166) -- rock with metal in it is darker than the rest
local RED = rgb(204, 142, 114) -- on the Red Steps
local METALS = { WHITE, rgb(214, 226, 214), rgb(236, 206, 190) } -- bronze, green with age, or rusty
local STONE: Kit.Props = { Name = "Rock", Collide = true, Transparency = 1 }

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	local rock = if Land.RegionAt(at.X, at.Z) == "RedSteps" then RED else DARK
	local wide = WorldConfig.GatherRadius / 12
	Models.Place(folder, "WorldRedSteps", "Patch", CFrame.new(at), Vector3.new(wide, 0.6, wide), {
		Name = "OutcropFloor",
		Tint = rgb(142, 128, 104):Lerp(rock, if rock == DARK then 0 else 0.4),
	})
	local center = CFrame.new(at) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0)
	local metal = dice.Pick(METALS)

	-- A lump of ore, so many studs long
	local function lump(frame: CFrame, long: number)
		Models.Place(folder, NATURE, "Crystal", frame, long / 5, { Name = "Ore", Tint = metal })
	end

	-- The outcrop: crags that all lean the same way, as if they had been pushed up out of the ground, highest at the back.
	-- What is solid of them stands unseen inside
	local slabs = {
		{ 0, 10, 15, 27, 11 },
		{ -13, 7, 13, 19, 10 },
		{ 12, 5, 12, 21, 9 },
		{ -2, -3, 14, 12, 9 },
		{ 21, -2, 9, 11, 8 },
		{ -22, 1, 9, 9, 9 },
	}
	for index, slab in slabs do
		local x, z, across, tall, deep = slab[1], slab[2], slab[3], slab[4], slab[5]
		local frame = center
			* CFrame.new(x, 0, z)
			* CFrame.Angles(0.24 + dice.Range(-0.07, 0.07), dice.Range(-0.25, 0.25), x * -0.009)
		Kit.Box(folder, frame * CFrame.new(0, tall * 0.38, 0), Vector3.new(across, tall, deep), WHITE, STONE)
		if index <= 3 then
			Models.Place(
				folder,
				NATURE,
				"Boulder",
				frame,
				Vector3.new(across / 15, tall * 0.88 / 15.6, deep / 11),
				{ Name = "Crag", Shadow = true, Tint = rock }
			)
		else
			Models.Place(
				folder,
				NATURE,
				"BigRock",
				frame,
				Vector3.new(across / 9.5, tall * 0.88 / 6.6, deep / 7),
				{ Name = "Crag", Shadow = true, Tint = rock }
			)
		end
	end
	-- Where the metal comes out: in the cracks between the crags, and low on their faces
	lump(center * CFrame.new(-6, 2, -5) * CFrame.Angles(-0.7, 0, 0.1), 9)
	lump(center * CFrame.new(8, 3, -4) * CFrame.Angles(-0.8, 0.6, -0.2), 8)
	lump(center * CFrame.new(6, 12, 3) * CFrame.Angles(-0.8, 0.3, -0.3), 7)
	lump(center * CFrame.new(-17, 5, 1) * CFrame.Angles(-0.6, 0, 0.5), 6)
	lump(center * CFrame.new(17, 4, -5) * CFrame.Angles(-0.7, 1, -0.2), 5)

	-- Loose rocks in heaps towards the edge of the floor, some with ore in them
	for heap = 1, 5 do
		local spot = center
			* CFrame.Angles(0, heap * 1.256 + dice.Range(-0.3, 0.3), 0)
			* CFrame.new(0, 0, dice.Range(28, 35))
		for piece = 1, 3 do
			local size = (4.4 - piece) * dice.Range(1.1, 1.7)
			Models.Place(
				folder,
				NATURE,
				"Rock",
				spot * CFrame.new(piece * 3.1 - 5, 0, (piece % 2) * 2.4) * CFrame.Angles(0, dice.Range(0, 6), 0),
				size / 2.7,
				{ Tint = rock }
			)
		end
		if heap % 2 == 1 then
			lump(spot * CFrame.new(-1, 0.4, 1), 5)
		end
	end

	-- The way in of the miners with their rails, and a cart full of ore
	local door = center * CFrame.new(-3, 0, -8.6)
	Models.Place(folder, "WorldHomeFolk", "MineDoor", door, 1, { Name = "MineDoor" })
	local cart = door * CFrame.new(0, 0.5, -13)
	Models.Place(folder, "WorldHomeFolk", "OreCart", cart, 1)
	lump(cart * CFrame.new(0, 1.8, 0), 2.8)
end
