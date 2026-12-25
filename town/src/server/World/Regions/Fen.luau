--!strict
-- Weeping Fen. Build makes what stands all over the region, Discoveries what stands at its places in DiscoveryConfig.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local FenFolk = require(World.Places.FenFolk)
local FenPlants = require(World.Places.FenPlants)
local Field = require(World.Field)
local GiantThings = require(World.Places.GiantThings)
local Kit = require(World.Kit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local SURFACE = WorldConfig.WaterLevel

-- Houses on stilts, from the shore out: X, Z, size
local VILLAGES = {
	-- On the round lake north of the river
	{ { -1022, 152, 1.5 }, { -1003, 163, 1.9 }, { -987, 182, 1.4 }, { -991, 205, 1.7 }, { -972, 218, 1.3 } },
	-- Where the river leaves the big lake
	{ { -1318, 470, 1.5 }, { -1300, 486, 1.8 }, { -1284, 505, 1.4 }, { -1293, 527, 2 }, { -1279, 548, 1.5 } },
	-- Along the slow river, in the west
	{ { -1532, 322, 1.7 }, { -1511, 333, 1.4 }, { -1490, 328, 1.9 }, { -1468, 336, 1.4 } },
}

-- The big willow stands where the road to the Downs comes round the lake
local MOTHER = Vector3.new(-1066, 0, 560)

local Fen = {}

function Fen.Build(folder: Folder, dice: Kit.Dice)
	FenPlants.Mother(Field.Landmark(folder, "The Weeping Mother"), Field.At(MOTHER.X, MOTHER.Z), dice)
	local taken: { Vector3 } = { MOTHER }
	for index, spots in VILLAGES do
		FenFolk.StiltVillage(Kit.Folder(folder, `Village{index}`), spots, dice)
		for _, spot in spots do
			table.insert(taken, Vector3.new(spot[1], 0, spot[2]))
		end
	end

	local function isOpen(x: number, z: number, radius: number): boolean
		if Land.RegionAt(x, z) ~= "Fen" or not Field.IsFree(x, z, radius) then
			return false
		end
		for index, at in taken do
			if Vector3.new(at.X - x, 0, at.Z - z).Magnitude < radius + (if index == 1 then 34 else 12) then
				return false
			end
		end
		return true
	end
	-- A dry spot a little way from another one
	local function near(at: Vector3, from: number, to: number, radius: number): Vector3?
		for _ = 1, 5 do
			local angle, out = dice.Range(0, math.pi * 2), dice.Range(from, to)
			local spot = Field.At(at.X + math.cos(angle) * out, at.Z + math.sin(angle) * out)
			if spot.Y > SURFACE + 1.5 and isOpen(spot.X, spot.Z, radius) then
				return spot
			end
		end
		return nil
	end

	-- Groups: willows that lean together, toadstools under them, now and then a puddle or an old trunk
	local groves, turn = Kit.Folder(folder, "Groves"), 0
	Field.Scatter("Fen", dice, { Apart = 150, Radius = 12, Slope = 0.4, Most = 15 }, function(at: Vector3)
		if not isOpen(at.X, at.Z, 8) then
			return
		end
		turn += 1
		if turn % 4 ~= 0 then
			FenPlants.Willow(groves, at, dice.Range(28, 40), dice)
			local second = if turn % 2 == 1 then near(at, 17, 28, 5) else nil
			if second then
				FenPlants.Willow(groves, second, dice.Range(15, 24), dice)
			end
		else
			FenPlants.Toadstool(groves, at, dice.Range(19, 27), dice)
		end
		for _ = 1, 3 do
			local spot = near(at, 8, 30, 2)
			if spot then
				FenPlants.Tussock(groves, spot, dice.Range(3, 7), dice)
			end
		end
		for index = 1, 1 + turn % 3 do
			local spot = near(at, 9, 22, 3)
			if spot then
				FenPlants.Toadstool(groves, spot, if index == 1 then dice.Range(10, 15) else dice.Range(4, 8), dice)
			end
		end
		if turn % 3 == 0 then
			local spot = near(at, 24, 40, 9)
			if spot then
				FenPlants.Log(groves, Field.Frame(spot.X, spot.Z, dice.Range(0, 6)), dice.Range(16, 28), dice)
			end
		end
	end)

	-- Willows like to stand with their feet wet
	Field.Scatter("Fen", dice, { Apart = 40, Radius = 6, Slope = 0.7, To = 3 }, function(at: Vector3)
		local bank = 0
		for step = 0, 5 do
			local angle = step * math.pi / 3
			local x, z = at.X + math.cos(angle) * 24, at.Z + math.sin(angle) * 24
			bank += if Land.HeightAt(x, z) < SURFACE then 1 else 0
		end
		if bank == 0 or at.X < -1600 or dice.Range(0, 1) > 0.34 or not isOpen(at.X, at.Z, 6) then
			return
		end
		FenPlants.Willow(groves, at, if dice.Range(0, 1) < 0.4 then dice.Range(26, 36) else dice.Range(16, 24), dice)
		local spot = near(at, 6, 16, 1)
		if spot then
			FenPlants.Tussock(groves, spot, dice.Range(2, 5), dice)
		end
	end)

	-- Puddles only where the ground is level, or they would hang in the air
	local wet = Kit.Folder(folder, "Puddles")
	Field.Scatter("Fen", dice, { Apart = 95, Radius = 12, Slope = 0.05, Most = 30 }, function(at: Vector3)
		if isOpen(at.X, at.Z, 10) then
			FenPlants.Puddle(wet, at, dice.Range(5, 9), dice)
			if dice.Range(0, 1) < 0.5 then
				FenPlants.Reeds(wet, at + Vector3.new(dice.Range(-7, 7), -0.5, 6), at.Y, dice)
			end
		end
	end)

	-- The water's edge, and the still water. Not in the sea.
	local water = Kit.Folder(folder, "Water")
	Field.Scatter("Fen", dice, { Apart = 40, InWater = true, From = -10, Slope = 1.2, Most = 30 }, function(at: Vector3)
		if at.X > -1590 and at.Z > 60 and isOpen(at.X, at.Z, 2) then
			FenPlants.Reeds(water, at, SURFACE, dice)
		end
	end)
	Field.Scatter("Fen", dice, { Apart = 46, InWater = true, To = -10, Slope = 1.2, Most = 30 }, function(at: Vector3)
		if at.X > -1560 and at.Z > 60 and isOpen(at.X, at.Z, 6) then
			FenPlants.Lilies(water, at, SURFACE, if dice.Range(0, 1) < 0.5 then 4 else 2, dice)
		end
	end)

	local side = 1
	Field.AlongRoads("Fen", 118, function(at: Vector3, way: Vector3)
		side = -side
		local spot = at + Vector3.new(-way.Z, 0, way.X) * side * 8
		local foot = Field.At(spot.X, spot.Z)
		if foot.Y > SURFACE + 1.5 and Field.IsFree(spot.X, spot.Z, 0) then
			FenFolk.Lantern(folder, foot, dice.Range(11, 15), dice, side == 1)
		end
	end)
end

Fen.Discoveries = {
	OldBoot = function(folder: Folder, base: CFrame)
		GiantThings.OldBoot(folder, base)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	DrownedMill = function(folder: Folder, base: CFrame, dice: Kit.Dice)
		FenFolk.DrownedMill(folder, base, dice)
	end,
}

return table.freeze(Fen)
