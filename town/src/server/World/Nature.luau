--!strict
-- Region floors, low hills, groves, ore outcrops, the rain valley, and loose trees and flowers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Palette = require(script.Parent.Palette)
local Roads = require(script.Parent.Roads)
local Trees = require(script.Parent.Trees)
local Config = ReplicatedStorage.Shared.Config
local IslandConfig = require(Config.IslandConfig)
local WorldConfig = require(Config.WorldConfig)

type Hill = { X: number, Z: number, Radius: number, Layers: number }

local HILLS: { Hill } = {
	{ X = -330, Z = 190, Radius = 62, Layers = 5 },
	{ X = -215, Z = 215, Radius = 44, Layers = 4 },
	{ X = -345, Z = -130, Radius = 66, Layers = 6 },
	{ X = -215, Z = -150, Radius = 50, Layers = 4 },
	{ X = -150, Z = -300, Radius = 60, Layers = 5 },
	{ X = 60, Z = -340, Radius = 58, Layers = 4 },
	{ X = 330, Z = 110, Radius = 70, Layers = 6 },
	{ X = 250, Z = 260, Radius = 56, Layers = 4 },
	{ X = -110, Z = 345, Radius = 50, Layers = 3 },
}
local HILL_STEP = 2

local Nature = {}

local function flat(at: Vector3, y: number): Vector3
	return Vector3.new(at.X, y, at.Z)
end

local function around(center: Vector3, angle: number, distance: number, y: number?): Vector3
	return Vector3.new(center.X + math.cos(angle) * distance, y or 0, center.Z + math.sin(angle) * distance)
end

-- Each layer sits a little off centre so that hills are not wedding cakes.
local function layerOffset(layer: number): Vector3
	return Vector3.new(layer * 1.1, 0, layer * -0.8)
end

local function onHill(at: Vector3): number
	local height = 0
	for _, hill in HILLS do
		for layer = 1, hill.Layers do
			local distance = Layout.FlatDistance(at, Vector3.new(hill.X, 0, hill.Z) + layerOffset(layer))
			if distance < hill.Radius * (1 - (layer - 1) / (hill.Layers + 0.6)) then
				height = math.max(height, layer * HILL_STEP)
			end
		end
	end
	return height
end

local function floors(folder: Instance)
	local meadow = WorldConfig.Meadow
	Kit.Drum(folder, flat(meadow.Center, -1.8), meadow.Radius, 2, Palette.Meadow, { Material = Enum.Material.Grass })
	local valley = WorldConfig.RainValley
	Kit.Drum(folder, flat(valley.Center, -1.8), valley.Radius, 2, Palette.Valley, { Material = Enum.Material.Grass })
	for _, hill in HILLS do
		for layer = 1, hill.Layers do
			local share = (layer - 1) / (hill.Layers + 0.6)
			Kit.Drum(
				folder,
				Vector3.new(hill.X, (layer - 1) * HILL_STEP - 1, hill.Z) + layerOffset(layer),
				hill.Radius * (1 - share),
				HILL_STEP + 1,
				Palette.Hill:Lerp(Palette.HillTop, layer / hill.Layers),
				{ Name = "Hill", Material = Enum.Material.Grass, Collide = true }
			)
		end
	end
end

local function groves(folder: Instance, dice: Kit.Dice)
	for index, center in WorldConfig.Groves do
		-- The darker floor is exactly where wood can be gathered.
		Kit.Drum(
			folder,
			flat(center, -1.6),
			WorldConfig.GatherRadius,
			2,
			Palette.Litter,
			{ Name = "GroveFloor", Material = Enum.Material.LeafyGrass }
		)
		Trees.Elder(folder, center, Palette.Elders[index] or Palette.Elders[1], dice)
		for tree = 1, 15 do
			local at = around(center, tree * 2.4, 9.5 + tree * 1.05, 0.3)
			if tree % 3 == 0 then
				Trees.Pine(folder, at, dice.Range(8, 11), dice)
			else
				Trees.Round(folder, at, dice.Range(7.5, 11), dice)
			end
		end
		-- A tiny logging camp: stumps and a stack of logs.
		for stump = 1, 4 do
			Kit.Drum(
				folder,
				around(center, 0.9 + stump * 0.5, 23, 0.3),
				0.6,
				0.9,
				Palette.Fence,
				{ Material = Enum.Material.Wood }
			)
		end
		for log = 0, 2 do
			Kit.Beam(
				folder,
				center + Vector3.new(-24 + log * 0.9, 0.9 + (log % 2) * 0.7, -4),
				center + Vector3.new(-24 + log * 0.9, 0.9 + (log % 2) * 0.7, 1),
				0.8,
				Palette.Trunk,
				{ Material = Enum.Material.Wood }
			)
		end
	end
end

local function outcrops(folder: Instance, dice: Kit.Dice)
	for index, center in WorldConfig.Outcrops do
		Kit.Drum(
			folder,
			flat(center, -1.6),
			WorldConfig.GatherRadius,
			2,
			Palette.Gravel,
			{ Name = "OutcropFloor", Material = Enum.Material.Pebble }
		)
		for rock = 1, 9 do
			local ring = if rock <= 3 then 4.5 else dice.Range(11, 18)
			local angle = rock * 2.25
			local size = if rock <= 3 then dice.Range(8, 11) else dice.Range(3, 5.5)
			local at = around(center, angle, ring, size * 0.25)
			Kit.Box(
				folder,
				CFrame.new(at) * CFrame.Angles(dice.Range(-0.5, 0.5), dice.Range(0, 3), dice.Range(-0.4, 0.4)),
				Vector3.new(size, size * dice.Range(1, 1.6), size * 0.9),
				Kit.Shade(Palette.Rock, dice.Range(-0.15, 0.1)),
				{ Material = Enum.Material.Slate, Collide = rock <= 3, Shadow = rock <= 3 }
			)
			-- Ore shows as bright crystals that point outwards.
			local color = Palette.Crystals[(index - 1) % #Palette.Crystals + 1]
			for _ = 1, 2 do
				local lean = CFrame.new(at + Vector3.new(0, size * 0.6, 0))
					* CFrame.Angles(0, -angle + dice.Range(-0.7, 0.7), 0)
					* CFrame.Angles(0, 0, dice.Range(-0.8, -0.1))
				Kit.Box(
					folder,
					lean * CFrame.new(0, size * 0.35, 0),
					Vector3.new(size * 0.18, size * dice.Range(0.8, 1.2), size * 0.18),
					color,
					{ Name = "Crystal", Material = Enum.Material.Neon }
				)
			end
		end
	end
end

local function rainValley(folder: Instance, dice: Kit.Dice)
	local center = WorldConfig.RainValley.Center
	for puddle = 1, 16 do
		local at = around(center, puddle * 2.4, 14 + puddle * 5.6, 0.1)
		Kit.Drum(folder, at, dice.Range(4, 9), 0.2, Palette.Puddle, {
			Name = "Puddle",
			Material = Enum.Material.Glass,
			Transparency = 0.15,
		})
		for reed = 1, 3 do
			Kit.Beam(
				folder,
				at + Vector3.new(reed * 1.1 - 6, 0, 3),
				at + Vector3.new(reed * 1.3 - 6, dice.Range(3, 5), 3.4),
				0.3,
				Palette.Pine[2]
			)
		end
	end
	-- Mushrooms love it here.
	for index = 1, 20 do
		local at = around(center, index * 2.4 + 1, 22 + index * 4.2, 0.2)
		local height = dice.Range(2, 6)
		Kit.Drum(folder, at, height * 0.14, height, Palette.Fence)
		Kit.Drum(folder, at + Vector3.new(0, height * 0.8, 0), height * 0.5, height * 0.22, dice.Pick(Palette.Elders))
		Kit.Drum(folder, at + Vector3.new(0, height, 0), height * 0.32, height * 0.22, dice.Pick(Palette.Elders))
	end
end

local function scatter(folder: Instance, dice: Kit.Dice)
	local planted = 0
	for _ = 1, 900 do
		if planted >= 140 then
			break
		end
		local angle, distance = dice.Range(0, math.pi * 2), 450 * math.sqrt(dice.Range(0.02, 1))
		local center = around(Vector3.zero, angle, distance)
		local inValley = Layout.FlatDistance(center, WorldConfig.RainValley.Center) < WorldConfig.RainValley.Radius
		local inMeadow = distance < 105
		if Layout.IsFree(center, 8) and not inValley and not inMeadow then
			-- Trees come in clumps, with open ground between them.
			for clump = 1, math.floor(dice.Range(2, 5)) do
				local at = around(center, clump * 2.1, clump * 2.6)
				if not Roads.IsOn(at, 4) and not Layout.NearDiscovery(at, 4) then
					local foot = Vector3.new(at.X, onHill(at), at.Z)
					if distance > 330 and dice.Range(0, 1) < 0.5 then
						Trees.Pine(folder, foot, dice.Range(5.5, 10), dice)
					else
						Trees.Round(folder, foot, dice.Range(5, 9.5), dice)
					end
					planted += 1
				end
			end
			if not Layout.NearDiscovery(center, 2) then
				Trees.Bush(folder, Vector3.new(center.X, onHill(center), center.Z), dice.Range(1.2, 2.2), dice)
			end
		end
	end

	-- Flowers: ankle high at most, thick on the meadow.
	for _ = 1, 95 do
		local at = around(Vector3.zero, dice.Range(0, math.pi * 2), 22 + 125 * dice.Range(0, 1))
		if Layout.IsFree(at, 0) and not Roads.IsOn(at, 3) then
			local height = dice.Range(0.7, 1.6)
			Kit.Beam(folder, at, at + Vector3.new(0, height, 0), 0.16, Palette.Leaves[1])
			Kit.Ball(folder, at + Vector3.new(0, height, 0), dice.Range(0.4, 0.75), dice.Pick(Palette.Flowers))
		end
	end
end

function Nature.Build(parent: Instance)
	local folder = Kit.Folder(parent, "Nature")
	local dice = Kit.Dice(IslandConfig.Seed)
	floors(folder)
	groves(folder, dice)
	outcrops(folder, dice)
	rainValley(folder, dice)
	scatter(folder, dice)
end

return table.freeze(Nature)
