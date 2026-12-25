--!strict
-- Weeping Fen. Build makes what stands all over the region, Discoveries what stands at its places in DiscoveryConfig.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local FenFolk = require(World.Places.FenFolk)
local FenPlants = require(World.Places.FenPlants)
local FenScenes = require(World.Places.FenScenes)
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

-- Wanted places of the scenes; each settles on the nearest dry, level, free ground
local UMBRELLA = { -1330, 262 }
local CLAY_YARD = { -822, 96 }
local HERB_RACKS = { { -985, 492 }, { -1338, 176 } }
-- The giant who lost his boot walked off to the east: first step with the boot still on
local STEPS = { { -1556, 100 }, { -1494, 128 }, { -1432, 92 } }

local Fen = {}

function Fen.Build(folder: Folder, dice: Kit.Dice)
	FenPlants.Mother(Field.Landmark(folder, "The Weeping Mother"), Field.At(MOTHER.X, MOTHER.Z), dice)
	-- What stands already: X, Z in a Vector3, and the room it needs
	local taken: { { At: Vector3, Room: number } } = { { At = MOTHER, Room = 34 } }
	local function take(x: number, z: number, room: number)
		table.insert(taken, { At = Vector3.new(x, 0, z), Room = room })
	end
	for index, spots in VILLAGES do
		FenFolk.StiltVillage(Kit.Folder(folder, `Village{index}`), spots, dice)
		for _, spot in spots do
			take(spot[1], spot[2], 12)
		end
	end

	local function isOpen(x: number, z: number, radius: number): boolean
		if Land.RegionAt(x, z) ~= "Fen" or not Field.IsFree(x, z, radius) then
			return false
		end
		for _, thing in taken do
			if Vector3.new(thing.At.X - x, 0, thing.At.Z - z).Magnitude < radius + thing.Room then
				return false
			end
		end
		return true
	end
	-- The nearest dry, level and free ground to a wanted place, looking outwards in rings
	local function settle(wanted: { number }, radius: number, slope: number): Vector3?
		for ring = 0, 9 do
			for step = 1, if ring == 0 then 1 else 8 do
				local angle = step * math.pi / 4 + ring * 0.4
				local x, z = wanted[1] + math.cos(angle) * ring * 14, wanted[2] + math.sin(angle) * ring * 14
				local at = Field.At(x, z)
				local dry = at.Y > SURFACE + 2.5 and Land.HeightAt(x + radius, z) > SURFACE + 1
				if dry and Land.SlopeAt(x, z) <= slope and isOpen(x, z, radius) then
					take(x, z, radius)
					return at
				end
			end
		end
		return nil
	end

	local scenes = Kit.Folder(folder, "Scenes")
	local umbrella = settle(UMBRELLA, 24, 0.2)
	if umbrella then
		FenScenes.Umbrella(Kit.Folder(scenes, "Umbrella"), umbrella, 0.9)
	end
	local yard = settle(CLAY_YARD, 14, 0.15)
	if yard then
		FenScenes.ClayYard(Kit.Folder(scenes, "ClayYard"), Field.Frame(yard.X, yard.Z, 0.6, 0.5), dice)
	end
	for index, wanted in HERB_RACKS do
		local rack = settle(wanted, 10, 0.2)
		if rack then
			local racks = Kit.Folder(scenes, `HerbRack{index}`)
			FenScenes.HerbRack(racks, Field.Frame(rack.X, rack.Z, index * 1.3, 0.4), dice)
			FenScenes.RainCatcher(racks, Field.At(rack.X + 9, rack.Z + 8), 1.5, index * 2)
		end
	end
	local trail = Kit.Folder(scenes, "LostBootTrail")
	for index, wanted in STEPS do
		local step = settle(wanted, 22, 0.09)
		if step then
			local frame = Field.Frame(step.X, step.Z, 0.1 + (index % 2) * 0.2, 1)
			FenScenes.Footprint(trail, frame, index > 1, index % 2 == 0)
			if index == 2 then
				FenScenes.Boat(trail, frame * CFrame.new(-1, -0.2, -9) * CFrame.Angles(0, 0.8, 0))
			end
		end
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
	local wet, pools = Kit.Folder(folder, "Puddles"), 0
	Field.Scatter("Fen", dice, { Apart = 95, Radius = 12, Slope = 0.05, Most = 30 }, function(at: Vector3)
		if isOpen(at.X, at.Z, 10) then
			pools += 1
			if pools % 3 == 1 then
				FenScenes.GlowPool(wet, at, dice.Range(6, 9), dice)
			else
				FenPlants.Puddle(wet, at, dice.Range(5, 9), dice)
			end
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
