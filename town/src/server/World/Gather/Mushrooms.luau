--!strict
-- Where mushrooms can be picked by hand, in Elderwood: a fallen giant of a tree, shelf mushrooms up its flanks and
-- families of brown caps in its shade. They grow all over WorldConfig.GatherRadius.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local ElderTrees = require(World.Places.ElderTrees)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local SET, NATURE = "WorldElderwood", "WorldNature"
local FLOOR = Color3.fromRGB(110, 132, 74)

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	local radius = WorldConfig.GatherRadius
	local wide = radius / 12
	Models.Place(
		folder,
		"WorldRedSteps",
		"Patch",
		CFrame.new(at),
		Vector3.new(wide, 0.6, wide),
		{ Name = "Floor", Tint = FLOOR }
	)
	-- The fallen trunk lies along the edge, a third of it in the ground
	local lying = CFrame.new(at + Vector3.new(-36, 3, 14)) * CFrame.Angles(0, 0.35, 0)
	Models.Place(
		folder,
		SET,
		"Trunk",
		lying * CFrame.Angles(0, 0, -math.pi / 2),
		Vector3.new(0.85, 0.42, 0.85),
		{ Name = "Fallen", Shadow = true }
	)
	for index = 1, 5 do
		local along = lying * CFrame.new(8 + index * 11, -3, -6.2 + index * 0.35)
		Models.Place(folder, SET, "Shelves", along, dice.Range(0.7, 1))
	end
	-- Families in the shade: a big one and its children
	for index, family in { { 0.2, 22 }, { 1.3, 30 }, { 2.4, 16 }, { 3.3, 31 }, { 4.1, 22 }, { 5.2, 31 }, { 5.7, 14 } } do
		local middle = at + Vector3.new(math.cos(family[1]) * family[2], 0.3, math.sin(family[1]) * family[2])
		ElderTrees.Caps(folder, middle, dice.Range(1.5, 2.1), dice)
		for child = 1, 3 do
			local angle = child * 2.1 + index
			local off = Vector3.new(math.cos(angle), 0, math.sin(angle)) * dice.Range(5, 7)
			ElderTrees.Caps(folder, middle + off, dice.Range(0.7, 1.2), dice)
		end
		if index % 2 == 1 then
			Models.Place(folder, NATURE, "Fern", CFrame.new(middle + Vector3.new(4, 0, 6)), dice.Range(1.5, 2))
		end
	end
	Models.Place(folder, NATURE, "Stump", CFrame.new(at + Vector3.new(16, 0, 27)), 1.2)
end
