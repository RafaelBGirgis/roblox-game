--!strict
-- Where gems can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local rgb = Color3.fromRGB
local SET = "WorldFrostcrown"
local GEMS = { rgb(190, 140, 255), rgb(124, 168, 255), rgb(222, 164, 255), rgb(112, 212, 255) }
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

	-- Three clusters of different size, each bursting from snowy rocks
	local clusters = { { 4, 6, 44 }, { -20, -8, 27 }, { 16, -21, 20 } }
	for number, cluster in clusters do
		local middle = at + Vector3.new(cluster[1], 0, cluster[2])
		local tall = cluster[3]
		for index = 1, 3 do
			local angle = index * 2.1 + dice.Range(0, 0.8)
			local size = tall * dice.Range(0.26, 0.4)
			local foot = middle + Vector3.new(math.cos(angle), 0, math.sin(angle)) * tall * 0.16
			local turn = CFrame.new(foot) * CFrame.Angles(0, dice.Range(0, 6), 0)
			Kit.Box(folder, turn * CFrame.new(0, size * 0.2, 0), Vector3.new(size * 1.2, size, size), WHITE, STONE)
			Models.Place(folder, SET, "Boulder", turn, size / 14, { Shadow = true })
		end
		-- A big fan of gems, and a smaller one that leans out of it
		for fan = 1, 2 do
			local share = if fan == 1 then 1 else 0.6
			local color = GEMS[(number + fan) % #GEMS + 1]
			local gem = Models.Place(
				folder,
				SET,
				"Gem",
				CFrame.new(middle)
					* CFrame.Angles(0, dice.Range(0, 6), 0)
					* CFrame.Angles(0, 0, if fan == 1 then 0.06 else 0.5),
				tall * share / 29,
				{ Name = "Gem", Shadow = true, Tint = color }
			)
			if fan == 1 then
				local light = Instance.new("PointLight")
				light.Color = color
				light.Range = tall
				light.Brightness = 2
				light.Parent = gem
			end
		end
	end
	-- Splinters lying about; every third still glows
	for index = 1, 12 do
		local angle, out = dice.Range(0, 6.28), dice.Range(15, reach - 4)
		local foot = CFrame.new(at + Vector3.new(math.cos(angle) * out, 0.4, math.sin(angle) * out))
			* CFrame.Angles(0, dice.Range(0, 6), 0)
		if index % 3 == 0 then
			Models.Place(folder, "WorldNature", "Crystal", foot, dice.Range(0.6, 1), { Name = "Gem" })
		else
			Models.Place(folder, SET, "Gem", foot, dice.Range(0.1, 0.2), { Name = "Gem", Tint = dice.Pick(GEMS) })
		end
	end
end
