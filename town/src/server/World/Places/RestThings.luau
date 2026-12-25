--!strict
-- Standing stones, cairns, chalk, old trees and the Open Hand: what is between the sleepers of Giants' Rest.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local RestGiants = require(script.Parent.RestGiants)

local SET, NATURE = "WorldRest", "WorldNature"
local TINTS = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 246, 228), Color3.fromRGB(232, 240, 252) }
local TREES = { { "Oak", 23 }, { "Willow", 18 }, { "Oak2", 20 }, { "Blossom", 17 }, { "Oak", 23 } } -- and how tall each is

local RestThings = {}

-- One tall stone, deep in the ground, a little crooked, with moss on its head. `angle` is where its broad side looks.
function RestThings.Menhir(folder: Instance, x: number, z: number, height: number, angle: number, dice: Kit.Dice)
	local frame = Field.Frame(x, z, angle, 0.3) * CFrame.Angles(dice.Range(-0.09, 0.09), 0, dice.Range(-0.12, 0.12))
	local wide = height * dice.Range(0.28, 0.38)
	Models.Place(
		folder,
		SET,
		"Menhir",
		frame,
		Vector3.new(wide / 6.2, height / 18, wide / 6.2),
		{ Tint = dice.Pick(TINTS), Shadow = true }
	)
	RestGiants.Solid(folder, frame * CFrame.new(0, height * 0.4, 0), Vector3.new(wide * 0.9, height * 1.1, wide * 0.5))
end

-- A ring of stones, some of them fallen or gone, with a flat one in the middle.
function RestThings.Ring(folder: Instance, x: number, z: number, radius: number, count: number, dice: Kit.Dice)
	for index = 1, count do
		local angle = index * 2 * math.pi / count + dice.Range(-0.08, 0.08)
		local px, pz = x + math.cos(angle) * radius, z + math.sin(angle) * radius
		if index % 5 == 3 then
			Models.Place(
				folder,
				SET,
				"Menhir",
				Field.Frame(px, pz, angle + 1.1) * CFrame.new(0, 1.4, 7) * CFrame.Angles(-math.pi / 2 + 0.08, 0, 0.1),
				0.85,
				{ Shadow = true }
			)
		else
			RestThings.Menhir(folder, px, pz, dice.Range(14, 25), angle, dice)
		end
	end
	local middle = Field.Frame(x, z, 0.4) * CFrame.new(0, 1.4, 0)
	Models.Place(folder, SET, "Slab", middle, Vector3.new(1.35, 1.6, 0.9), { Shadow = true })
	RestGiants.Solid(folder, middle, Vector3.new(12, 3.2, 8))
end

-- Flat stones on top of each other, the smallest at the top, and a candle that somebody still lights.
function RestThings.Cairn(folder: Instance, x: number, z: number, size: number, dice: Kit.Dice)
	Models.Place(folder, SET, "Cairn", Field.Frame(x, z, dice.Range(0, 6.2), 0.3), size / 9, { Shadow = true })
end

-- Smooth pale boulders that lie together like sheep.
function RestThings.Chalk(folder: Instance, x: number, z: number, size: number, dice: Kit.Dice)
	local frame = Field.Frame(x, z, dice.Range(0, math.pi * 2)) * CFrame.new(0, -size * 0.05, 0)
	Models.Place(folder, SET, "Chalk", frame, size / 8, { Shadow = true })
	RestGiants.Solid(folder, frame * CFrame.new(0, size * 0.2, 0), Vector3.new(1.6, 1.3, 1.4) * size)
end

-- An old tree with a wide crown, `height` studs tall.
function RestThings.OldTree(folder: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local kind = dice.Pick(TREES)
	local frame = CFrame.new(foot - Vector3.new(0, 0.6, 0))
		* CFrame.Angles(dice.Range(-0.07, 0.07), dice.Range(0, 6.2), dice.Range(-0.07, 0.07))
	Models.Place(folder, NATURE, kind[1] :: string, frame, height / (kind[2] :: number), { Shadow = true })
end

-- A hand as tall as a grown golem, open towards whoever comes up the road. There are crumbs in it.
function RestThings.OpenHand(folder: Folder, base: CFrame, dice: Kit.Dice)
	local tone = RestGiants.Tones.Warm
	-- The arm comes out of the ground leaning back; the palm is tipped up like a bowl
	local arm = base * CFrame.new(0, 0, 10) * CFrame.Angles(0.16, 0, 0.05)
	RestGiants.Limb(folder, arm * Vector3.new(0, -8, 0), arm * Vector3.new(0, 21, 0), 19, tone)
	local palm = arm * CFrame.new(0, 21, 0) * CFrame.Angles(0.2, 0, 0)
	-- The model's fingers go to the front and its palm looks up: here they go up and it looks to the front
	Models.Place(
		folder,
		SET,
		"Hand",
		CFrame.fromMatrix(palm.Position, -palm.RightVector, palm.LookVector),
		1.2,
		{ Tint = tone, Shadow = true }
	)
	RestGiants.Solid(folder, palm * CFrame.new(0, 12, 0), Vector3.new(26, 24, 9))
	RestGiants.Solid(folder, palm * CFrame.new(0, 32, -3) * CFrame.Angles(-0.3, 0, 0), Vector3.new(25, 18, 6))
	Models.Place(folder, SET, "MossBank", base * CFrame.new(0, -0.5, 10), Vector3.new(0.95, 0.8, 1), { Name = "Moss" })
	-- Stones broken out of the ground, and candles of the tiny people
	for heap = 1, 6 do
		local turn = base * CFrame.new(0, 0, 10) * CFrame.Angles(0, heap * 1.05 + dice.Range(-0.15, 0.15), 0)
		Models.Place(
			folder,
			NATURE,
			if heap % 3 == 0 then "BigRock" else "Rock",
			turn * CFrame.new(0, -0.4, -dice.Range(16, 20)) * CFrame.Angles(0, heap * 1.7, 0),
			if heap % 3 == 0 then dice.Range(0.6, 0.8) else dice.Range(1.7, 2.6),
			{ Shadow = true }
		)
	end
	Models.Place(folder, SET, "Candles", base * CFrame.new(0, 0, -15), Vector3.new(2, 1.2, 1.4))
end

return table.freeze(RestThings)
