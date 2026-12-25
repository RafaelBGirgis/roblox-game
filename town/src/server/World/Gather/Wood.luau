--!strict
-- Where wood can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local Trees = require(World.Trees)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local CUT = Color3.fromRGB(240, 214, 164)
local TREES = 14

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	Kit.Drum(folder, at - Vector3.new(0, 1.6, 0), WorldConfig.GatherRadius, 2, Palette.Litter, {
		Name = "GroveFloor",
		Material = Enum.Material.LeafyGrass,
	})
	local elder = Kit.Folder(folder, "Elder")
	-- Groves near each other get different colours
	local color = Palette.Elders[math.floor(math.abs(at.X) / 100) % #Palette.Elders + 1]
	Trees.Elder(elder, at, color, dice)
	Kit.Grow(elder, at, 1.9)

	-- The young ones stand around it in three bunches. The way in between the first and the last stays open.
	local open = dice.Range(0, math.pi * 2)
	local function around(turn: number, far: number): Vector3
		return at + Vector3.new(math.cos(open + turn), 0, math.sin(open + turn)) * far
	end
	for tree = 1, TREES do
		local bunch = (tree - 1) % 3
		local foot = around(1.35 + bunch * 1.8 + dice.Range(-0.62, 0.62), if tree <= 6 then 33 else dice.Range(19, 36))
		local height = dice.Range(13, 25)
		if tree % 4 == 0 then
			Trees.Pine(folder, foot, height * 1.1, dice)
		else
			Trees.Round(folder, foot, height, dice)
		end
	end

	-- The camp of the tiny woodcutters, in the open: stumps, and logs in a heap
	for stump = 1, 5 do
		local foot = around(stump * 0.24 - 0.75, 21 + (stump * 7) % 12)
		Kit.Drum(folder, foot, dice.Range(1, 1.6), dice.Range(1.3, 2.2), Palette.Trunk, WOOD)
		if stump % 2 == 1 then
			Kit.Drum(folder, foot + Vector3.new(0, 1.3, 0), 0.9, 1, CUT, WOOD)
		end
	end
	local heap = CFrame.new(around(0.5, 31)) * CFrame.Angles(0, -open, 0)
	for log = 0, 5 do
		local row = if log < 3 then 0 elseif log < 5 then 1 else 2
		local across = (if row == 0 then log - 1 elseif row == 1 then log - 3.5 else 0) * 2.1
		Kit.Box(
			folder,
			heap * CFrame.new(across, 1.2 + row * 1.75, 0) * CFrame.Angles(0, math.pi / 2, 0),
			Vector3.new(dice.Range(9, 11), 2, 2),
			Kit.Shade(Palette.Trunk, dice.Range(-0.1, 0.15)),
			{ Material = Enum.Material.Wood, Shape = Enum.PartType.Cylinder }
		)
	end
end
