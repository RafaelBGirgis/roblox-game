--!strict
-- Where mushrooms can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local World = script.Parent.Parent
local ElderTrees = require(World.Places.ElderTrees)
local Kit = require(World.Kit)

local rgb = Color3.fromRGB
local FUZZ: Kit.Props = { Material = Enum.Material.Grass }

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	local base = CFrame.new(at)
	Kit.Disc(folder, base * CFrame.new(0, -1.7, 0), 40, 2, rgb(74, 98, 62), FUZZ)
	for index = 1, 4 do
		local angle = index * 1.6 + 0.4
		Kit.Disc(
			folder,
			base * CFrame.new(math.cos(angle) * 21, -1.5 + index * 0.03, math.sin(angle) * 21),
			dice.Range(9, 15),
			2,
			Kit.Shade(rgb(96, 128, 66), index * 0.04 - 0.1),
			FUZZ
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
