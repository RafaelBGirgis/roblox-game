--!strict
-- A tall leaning stone with a rune that glows. Whoever has found one can travel to it from the map.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local DiscoveryConfig = require(ReplicatedStorage.Shared.Config.DiscoveryConfig)
local Models = require(ReplicatedStorage.Shared.Models)

local Waystone = {}

local HEIGHT = 46 -- of the model

-- The same warm stone everywhere; only a breath of each region's light on it
local rgb = Color3.fromRGB
local TINTS: { [string]: Color3 } = {
	Home = rgb(255, 255, 255),
	Fen = rgb(236, 246, 236),
	Frostcrown = rgb(236, 244, 255),
	Downs = rgb(255, 248, 230),
	Rest = rgb(242, 238, 242),
	Elderwood = rgb(236, 248, 228),
	RedSteps = rgb(255, 236, 224),
	Shallows = rgb(255, 248, 238),
}

local function region(at: Vector3): string
	local best, nearest = "Home", math.huge
	for _, place in DiscoveryConfig :: { [string]: any } do
		if type(place) == "table" and place.Waystone and typeof(place.Position) == "Vector3" then
			local far = (place.Position - at).Magnitude
			if far < nearest then
				best, nearest = place.Region, far
			end
		end
	end
	return best
end

function Waystone.Build(folder: Folder, base: CFrame, dice: Kit.Dice)
	local tint = TINTS[region(base.Position)] or TINTS.Home
	-- Every stone leans its own way and is a little taller or stouter
	local turn = CFrame.Angles(0, dice.Range(-0.5, 0.5), 0)
	local scale = Vector3.new(dice.Range(0.94, 1.06), dice.Range(0.92, 1.08), dice.Range(0.94, 1.06))
	Models.Place(
		folder,
		"WorldMarks",
		"Waystone",
		base * turn,
		scale,
		{ Shadow = true, Tint = tint, Name = "Waystone" }
	)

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
