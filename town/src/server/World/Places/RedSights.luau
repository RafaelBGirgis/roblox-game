--!strict
-- The two places to find in the Red Steps: the Sun Oven and the Echo Arch. Front is -Z.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local RedCraft = require(script.Parent.RedCraft)
local RedThings = require(script.Parent.RedThings)

local C = RedThings.Colors
local SET = "WorldRedSteps"
local SOLID: Kit.Props = { Name = "Solid", Collide = true, Transparency = 1 }

local RedSights = {}

-- A clay dome 50 studs tall with the fire still in it, and the loaf that has just come out.
function RedSights.SunOven(folder: Folder, base: CFrame, _dice: Kit.Dice)
	local oven = Models.Place(folder, SET, "SunOven", base, 1, { Shadow = true })
	RedCraft.Shine(oven, C.Ember, 60, 3)
	Kit.Disc(folder, base * CFrame.new(0, -3, 12), 36, 6, C.Clay, SOLID)
	Kit.Disc(folder, base * CFrame.new(0, 3, 12), 32.5, 2.6, C.Clay, SOLID)
	Kit.Ball(folder, (base * CFrame.new(0, 16, 12)).Position, 30, C.Clay, SOLID)
	RedCraft.Solid(folder, base * CFrame.new(0, 13, -13), Vector3.new(30, 25, 14))
	for index = 1, 3 do
		Models.Place(
			folder,
			SET,
			"Puff",
			base * CFrame.new(5 + index * 2.4, 53 + index * 6, 20 + index) * CFrame.Angles(0, index, 0),
			1.3 + index * 0.75,
			{ Name = "Smoke", Transparency = 0.15 + index * 0.17 }
		)
	end
end

-- The arch, and its echo: three more, each smaller than the last.
function RedSights.EchoArch(folder: Folder, base: CFrame, _dice: Kit.Dice)
	RedThings.Arch(folder, base, 66, 86, 17)
	local previous = base.Position
	for index = 1, 3 do
		local size = 0.45 ^ index
		local flat = base * CFrame.new(58 + (1 - 0.45 ^ index) * 48, 0, -8 - index * 9)
		local at = Field.At(flat.Position.X, flat.Position.Z)
		RedThings.Arch(folder, base.Rotation + at, 66 * size, 86 * size, 17 * size)
		previous = at
	end
	-- Somebody stands there and is still asking
	local asks = CFrame.new(previous) * base.Rotation * CFrame.new(-9, 0, -8)
	local foot = Field.At(asks.Position.X, asks.Position.Z)
	Models.Place(
		folder,
		"WorldHomeFolk",
		"FolkB",
		CFrame.lookAt(foot, Vector3.new(base.Position.X, foot.Y, base.Position.Z)),
		4,
		{ Shadow = true }
	)
	-- Lamps at the feet, small flags across the top
	for _, side in { -1, 1 } do
		for index = 1, 2 do
			local spot = (base * CFrame.new(side * (56 - index * 2), 0, index * 24 - 36)).Position
			local under = base.Rotation + Field.At(spot.X, spot.Z)
			Models.Place(folder, SET, "Cairn", under, 0.8, { Tint = Color3.fromRGB(255, 200, 150), Shadow = true })
			RedCraft.Solid(folder, under + Vector3.new(0, 3, 0), Vector3.new(4, 7, 4))
		end
	end
	Models.Place(folder, "WorldHomeFolk", "Bunting", base * CFrame.new(0, 104, 0), 1.5)
end

return table.freeze(RedSights)
