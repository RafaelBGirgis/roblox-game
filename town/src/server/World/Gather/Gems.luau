--!strict
-- Where gems can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local rgb = Color3.fromRGB
local SET = "WorldFrostcrown"
local GEMS = { rgb(104, 72, 134), rgb(74, 82, 130), rgb(120, 70, 104) } -- amethyst, sapphire, garnet: dark, no light in them
local ROCK = rgb(172, 170, 176)
local SNOW = rgb(248, 252, 255)
local WHITE = Color3.new(1, 1, 1)

local STONE: Kit.Props = { Name = "Rock", Collide = true, Transparency = 1 }
local FLOOR: Kit.Props = { Name = "Floor", Collide = true, Transparency = 1 }

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	local reach = WorldConfig.GatherRadius
	Kit.Drum(folder, at - Vector3.new(0, 2.6, 0), reach, 3, SNOW, FLOOR)
	Kit.Drum(folder, at - Vector3.new(0, 2.6, 0), reach - 3, 3.3, SNOW, FLOOR)
	Models.Place(folder, "WorldRedSteps", "Patch", CFrame.new(at), Vector3.new(reach / 12, 1.1, reach / 12), {
		Name = "Snow",
		Tint = SNOW,
	})

	-- Three outcrops of dark rock under snow, small gems in their cracks and broken ones at their feet
	local clusters = { { 4, 6, 40 }, { -20, -8, 27 }, { 16, -21, 20 } }
	for number, cluster in clusters do
		local middle = at + Vector3.new(cluster[1], 0, cluster[2])
		local tall = cluster[3]
		for index = 1, 3 do
			local angle = index * 2.1 + dice.Range(0, 0.8)
			local size = tall * dice.Range(0.26, 0.4)
			local foot = middle + Vector3.new(math.cos(angle), 0, math.sin(angle)) * tall * 0.16
			local turn = CFrame.new(foot) * CFrame.Angles(0, dice.Range(0, 6), 0)
			Kit.Box(folder, turn * CFrame.new(0, size * 0.2, 0), Vector3.new(size * 1.2, size, size), WHITE, STONE)
			Models.Place(folder, SET, "Boulder", turn, size / 14, { Shadow = true, Tint = ROCK })
			-- Between this stone and the next, leaning out
			local between = CFrame.new(middle) * CFrame.Angles(0, -angle - 1.05 - math.pi / 2, 0)
			Models.Place(
				folder,
				SET,
				"Gem",
				between * CFrame.new(0, tall * 0.05, -tall * 0.3) * CFrame.Angles(-0.45, index, 0),
				tall * dice.Range(0.0075, 0.0105),
				{ Name = "Gem", Tint = GEMS[(number + index) % #GEMS + 1] }
			)
		end
		local heap = middle + Vector3.new(-tall * 0.42, 0, tall * 0.3)
		Models.Place(
			folder,
			SET,
			"Spoil",
			CFrame.new(heap) * CFrame.Angles(0, number * 2, 0),
			0.45 + tall * 0.008,
			{ Tint = ROCK }
		)
	end
	-- Splinters lying about
	for _ = 1, 8 do
		local angle, out = dice.Range(0, 6.28), dice.Range(15, reach - 4)
		local foot = CFrame.new(at + Vector3.new(math.cos(angle) * out, 0.4, math.sin(angle) * out))
			* CFrame.Angles(0, dice.Range(0, 6), 0)
		Models.Place(folder, SET, "Gem", foot, dice.Range(0.07, 0.12), { Name = "Gem", Tint = dice.Pick(GEMS) })
	end
end
