--!strict
-- A tall leaning stone with a rune that glows. Whoever has found one can travel to it from the map.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local DiscoveryConfig = require(ReplicatedStorage.Shared.Config.DiscoveryConfig)
local Models = require(ReplicatedStorage.Shared.Models)

local Waystone = {}

local HEIGHT = 86 -- of the model

-- The stone of every region is cut from what lies about there
local rgb = Color3.fromRGB
local TINTS: { [string]: Color3 } = {
	Home = rgb(255, 255, 255),
	Fen = rgb(196, 222, 196),
	Frostcrown = rgb(214, 232, 255),
	Downs = rgb(255, 240, 200),
	Rest = rgb(222, 214, 226),
	Elderwood = rgb(206, 236, 190),
	RedSteps = rgb(255, 204, 176),
	Shallows = rgb(255, 236, 214),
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
	Kit.Disc(folder, base * CFrame.new(0, -3, 0), 28, 4, Palette.Ruin, solid)
	Kit.Box(
		folder,
		base * turn * CFrame.new(3.5, HEIGHT * 0.5 - 2, -1) * CFrame.Angles(-0.04, 0, -0.1),
		Vector3.new(20, HEIGHT, 12),
		Palette.RuinDark,
		solid
	)
	local gem = Kit.Box(
		folder,
		base * turn * CFrame.new(3, HEIGHT * 0.56, -9),
		Vector3.one,
		Palette.Crystals[1],
		{ Name = "WayLight", Transparency = 1 }
	)
	local light = Instance.new("PointLight")
	light.Color = Palette.Crystals[1]
	light.Range = 60
	light.Brightness = 2
	light.Parent = gem
end

return table.freeze(Waystone)
