--!strict
-- Where herbs can be picked up by hand. The floor shows how far that reaches (WorldConfig.GatherRadius).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local rgb = Color3.fromRGB
local NATURE = "WorldNature"
local FLOOR, SOIL = rgb(118, 132, 84), rgb(132, 106, 80)
-- One herb for each bed: a model, its tint, and its size at 1
local HERBS: { { Model: string, Tint: Color3?, Size: number } } = {
	{ Model = "Lavender", Tint = rgb(214, 208, 220), Size = 1.3 },
	{ Model = "Tuft", Tint = rgb(196, 208, 178), Size = 1.5 }, -- sage
	{ Model = "Daisy", Tint = rgb(226, 222, 200), Size = 1.1 }, -- camomile
	{ Model = "Fern", Tint = rgb(206, 214, 180), Size = 1.1 },
	{ Model = "Flowers", Tint = rgb(204, 176, 104), Size = 1.1 }, -- yarrow
	{ Model = "Tuft", Tint = rgb(176, 188, 160), Size = 1.2 }, -- thyme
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
		local count = if herb.Model == "Tuft" then 6 else 4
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
