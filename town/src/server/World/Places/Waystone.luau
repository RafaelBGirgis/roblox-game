--!strict
-- A tall leaning stone with a rune that glows: the same warm stone in every area, because the same giants set them. Whoever has found one can travel to it from the map.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local Models = require(ReplicatedStorage.Shared.Models)

local Waystone = {}

local HEIGHT = 46 -- of the model

function Waystone.Build(folder: Folder, base: CFrame, dice: Kit.Dice)
	-- Every stone leans its own way and is a little taller or stouter
	local turn = CFrame.Angles(0, dice.Range(-0.5, 0.5), 0)
	local scale = Vector3.new(dice.Range(0.94, 1.06), dice.Range(0.92, 1.08), dice.Range(0.94, 1.06))
	Models.Place(folder, "WorldMarks", "Waystone", base * turn, scale, { Shadow = true, Name = "Waystone" })

	local solid: Kit.Props = { Collide = true, Transparency = 1 }
	Kit.Disc(folder, base * CFrame.new(0, -2, 0), 13, 2.7, Palette.Ruin, solid)
	Kit.Box(
		folder,
		base * turn * CFrame.new(2, HEIGHT * 0.5 - 1, 0) * CFrame.Angles(0, 0, -0.1),
		Vector3.new(12, HEIGHT, 7.6),
		Palette.RuinDark,
		solid
	)
	local gem = Kit.Box(
		folder,
		base * turn * CFrame.new(2, HEIGHT * 0.56, -7),
		Vector3.one,
		Palette.Crystals[1],
		{ Name = "WayLight", Transparency = 1 }
	)
	local light = Instance.new("PointLight")
	light.Color = Palette.Crystals[1]
	light.Range = 36
	light.Brightness = 1.6
	light.Parent = gem
end

return table.freeze(Waystone)
