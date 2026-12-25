--!strict
-- Where herbs can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local rgb = Color3.fromRGB
local NATURE = "WorldNature"
local FLOOR, SOIL = rgb(182, 216, 124), rgb(176, 130, 94)
-- One herb for each bed: a model, its tint, and its size at 1
local HERBS: { { Model: string, Tint: Color3?, Size: number } } = {
	{ Model = "Lavender", Size = 1.5 },
	{ Model = "Daisy", Size = 1.6 },
	{ Model = "Flowers", Tint = rgb(255, 214, 96), Size = 1.5 },
	{ Model = "Flowers", Tint = rgb(255, 150, 184), Size = 1.5 },
	{ Model = "Fern", Size = 1.2 },
	{ Model = "Poppy", Size = 1.6 },
}

return function(folder: Folder, at: Vector3, dice: Kit.Dice)
	local radius = WorldConfig.GatherRadius
	Models.Place(folder, "WorldRedSteps", "Patch", CFrame.new(at), Vector3.new(radius / 12, 0.6, radius / 12), {
		Name = "Floor",
		Tint = FLOOR,
	})
	local frame = CFrame.new(at + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, dice.Range(0, math.pi), 0)
	-- Beds, a little crooked, one herb in each
	for row, herb in HERBS do
		local x = -31 + row * 9
		local half = math.sqrt((radius - 5) ^ 2 - x * x)
		local bed = frame * CFrame.new(x, 0, dice.Range(-2, 2)) * CFrame.Angles(0, dice.Range(-0.05, 0.05), 0)
		Models.Place(folder, "WorldHome", "Crops", bed, Vector3.new(0.62, 0.6, half * 1.9 / 16.5), {
			Name = "Bed",
			Tint = SOIL,
		})
		local count = if row == 2 or row == 4 then 3 else 4
		for index = 1, count do
			local z = ((index - 0.5) / count * 2 - 1) * half * 0.86 + dice.Range(-2, 2)
			Models.Place(
				folder,
				NATURE,
				herb.Model,
				bed * CFrame.new(dice.Range(-0.7, 0.7), 0.5, z) * CFrame.Angles(0, dice.Range(0, 6), 0),
				herb.Size * dice.Range(0.85, 1.3),
				{ Name = "Herb", Tint = herb.Tint }
			)
		end
	end
	-- Bunches that dry on a line under a little roof, and a basket
	local rack = frame * CFrame.new(32, -0.3, 0) * CFrame.Angles(0, math.pi / 2, 0)
	Models.Place(folder, "WorldFen", "HerbRack", rack, 1.3, { Shadow = true })
end
