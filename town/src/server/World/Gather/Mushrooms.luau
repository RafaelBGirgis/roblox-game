--!strict
-- Where mushrooms can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local ElderTrees = require(World.Places.ElderTrees)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local FLOOR = Color3.fromRGB(150, 188, 92)

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	local radius = WorldConfig.GatherRadius
	Models.Place(folder, "WorldRedSteps", "Patch", CFrame.new(at), Vector3.new(radius / 12, 0.6, radius / 12), {
		Name = "Floor",
		Tint = FLOOR,
	})
	-- Low cushions of moss
	for index = 1, 4 do
		local angle = index * 1.6 + 0.4
		local wide = dice.Range(18, 30) / 40
		Models.Place(
			folder,
			"WorldElderwood",
			"MossMound",
			CFrame.new(at + Vector3.new(math.cos(angle) * 21, 0, math.sin(angle) * 21))
				* CFrame.Angles(0, dice.Range(0, 6), 0),
			Vector3.new(wide, 0.16, wide)
		)
	end
	-- Families: a big one, and its children around it
	local families =
		{ { 0.3, 24, 15, 6 }, { 1.7, 27, 11, 5 }, { 2.9, 20, 18, 6 }, { 4.2, 28, 9, 4 }, { 5.3, 22, 13, 5 } }
	for index, family in families do
		local x, z = math.cos(family[1]) * family[2], math.sin(family[1]) * family[2]
		ElderTrees.Mushroom(folder, at + Vector3.new(x, 0.2, z), family[3], index, dice)
		for child = 2, family[4] do
			local angle = child * 1.3 + index
			local out = family[3] * dice.Range(0.55, 0.85)
			ElderTrees.Mushroom(
				folder,
				at + Vector3.new(x + math.cos(angle) * out, 0.2, z + math.sin(angle) * out),
				dice.Range(2.4, 5.8),
				index,
				dice
			)
		end
	end
	ElderTrees.Fallen(folder, at + Vector3.new(-11, 0, -9), at + Vector3.new(13, 0, 5), 3, dice)
end
