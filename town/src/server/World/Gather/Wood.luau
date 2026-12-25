--!strict
-- Where wood can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local Palette = require(World.Palette)
local Trees = require(World.Trees)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local LITTER = Color3.fromRGB(196, 186, 104)
local TREES = 14

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	local wide = WorldConfig.GatherRadius / 12
	Models.Place(folder, "WorldRedSteps", "Patch", CFrame.new(at), Vector3.new(wide, 0.6, wide), {
		Name = "GroveFloor",
		Tint = LITTER,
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
		Models.Place(
			folder,
			"WorldNature",
			"Stump",
			CFrame.new(foot) * CFrame.Angles(0, stump * 1.7, 0),
			dice.Range(0.5, 0.8),
			{ Name = "Stump" }
		)
	end
	local heap = CFrame.new(around(0.5, 31)) * CFrame.Angles(0, -open, 0)
	Models.Place(folder, "WorldHomeFolk", "LogPile", heap, 1, { Name = "LogPile", Shadow = true })
	Models.Place(folder, "WorldHomeFolk", "ChopStump", heap * CFrame.new(9, 0, -3), 1.3, { Name = "ChopStump" })
end
