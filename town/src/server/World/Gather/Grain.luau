--!strict
-- Where grain can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local DownsThings = require(World.Places.DownsThings)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local rgb = Color3.fromRGB
local SET = "WorldDowns"
local SOIL = rgb(214, 172, 106)
local WHEAT = { rgb(255, 255, 255), rgb(255, 246, 214), rgb(255, 236, 196) }

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	local radius = WorldConfig.GatherRadius
	Models.Place(folder, "WorldRedSteps", "Patch", CFrame.new(at), Vector3.new(radius / 12, 0.6, radius / 12), {
		Name = "Floor",
		Tint = SOIL,
	})
	-- Rows of wheat, longest in the middle; the wind has combed its waves into them
	local frame = CFrame.new(at) * CFrame.Angles(0, dice.Range(0, 3), 0)
	for row = -3, 3 do
		local z = row * 9.4
		local half = math.sqrt(36 * 36 - z * z)
		local pieces = if math.abs(row) == 3 then 2 else 4
		for piece = 0, pieces - 1 do
			local x = ((piece + 0.5) / pieces * 2 - 1) * half
			-- The middle is trodden flat: that is where the scarecrow stands
			if math.abs(x) < 10 and math.abs(z) < 5 then
				continue
			end
			Models.Place(
				folder,
				SET,
				"GrainField",
				frame * CFrame.new(x, 0, z + dice.Range(-0.5, 0.5)) * CFrame.Angles(0, dice.Range(-0.05, 0.05), 0),
				Vector3.new((half * 2 / pieces - 0.6) / 25.8, dice.Range(1.15, 1.4), 0.66),
				{ Name = "Wheat", Tint = WHEAT[(row + piece) % 3 + 1] }
			)
		end
	end
	-- Bound sheaves around the rim
	for index = 1, 5 do
		local angle = index * 1.26 + dice.Range(-0.2, 0.2)
		local foot = CFrame.new(at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 37)
			* CFrame.Angles(dice.Range(-0.1, 0.1), index, dice.Range(-0.12, 0.12))
		Models.Place(folder, SET, "Sheaf", foot, 1.3, { Name = "Wheat", Shadow = true })
	end
	-- The scarecrow, a head taller than a small golem's belly. It does not work: the birds sit on its arms
	Models.Place(
		folder,
		SET,
		"Scarecrow",
		DownsThings.Downwind(at) * CFrame.Angles(0, dice.Range(-0.6, 0.6), 0.05),
		0.44,
		{ Shadow = true }
	)
end
