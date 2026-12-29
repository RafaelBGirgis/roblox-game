--!strict
-- Coral Shallows, the land of the Wader (THEME.md). He sat on the western island, went over the sand and into the sea, and his
-- footprints still show the way. In his lee lies Waderslee with its harbour, the road from the waystone runs through it and on
-- along the shore: past the fishing beach to the fire ring on the last sand. Groves of wind-bent sea pines stand on what is
-- high, reefs grow where the water is clear; the rest is open sand. The village itself is client/Hamlets/Shallows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local ShallowsHarbour = require(World.Places.ShallowsHarbour)
local ShallowsWader = require(World.Places.ShallowsWader)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local SET, FOLK, NATURE = "WorldShallows", "WorldShallowsFolk", "WorldNature"
local LEVEL = WorldConfig.WaterLevel
local SOLID: Kit.Props = { Transparency = 1, Collide = true }
local DULL_RUNE = Color3.fromRGB(110, 101, 84)
local DUNE = Color3.fromRGB(255, 244, 206) -- grass by the sea is paler
local WIND = math.rad(-35) -- where the pines lean to: away from the open sea

-- What was put somewhere by hand; groves and grass keep clear of it: x, z, radius
local TAKEN: { { number } } = {
	{ 846, 2926, 13 }, -- the net menders' house
	{ 800, 3000, 13 }, -- the smoke house
	{ 814, 2722, 13 }, -- the house at the road
	{ 872, 2934, 12 }, -- fish racks
	{ 858, 2986, 16 }, -- nets
	{ 598, 3095, 13 }, -- the keeper's house at the fire ring
}

-- Groves of sea pines, planted by hand: x, z, how far they reach, how many trees
local GROVES: { { number } } = {
	{ 938, 2738, 34, 10 }, -- on the hill over the village
	{ 1002, 2700, 28, 7 },
	{ 818, 2856, 30, 9 }, -- on the knoll behind it
	{ 786, 2826, 16, 3 },
	{ 486, 2362, 30, 7 }, -- on Saltmere's island
	{ 636, 2372, 24, 5 },
	{ 560, 2320, 22, 4 },
	{ 1128, 2310, 52, 14 }, -- the foothills in the east
	{ 1046, 2246, 40, 9 },
	{ 1236, 2424, 44, 9 },
	{ 1190, 2520, 28, 5 },
	{ 176, 2208, 38, 8 }, -- in the north-west
	{ 72, 2836, 30, 7 }, -- behind his seat
	{ 138, 2918, 24, 5 },
	{ 104, 2700, 26, 5 },
	{ 700, 2992, 20, 4 }, -- along the shore road
	{ 470, 3070, 26, 6 },
	{ 760, 2660, 20, 4 }, -- between the waystone and the village
	{ 560, 2560, 20, 4 },
	{ 360, 3030, 20, 4 },
}

-- Tufts of dune grass in drifts, at bends of the road and on the backs of the beaches: x, z, how many
local DUNES: { { number } } = {
	{ 654, 2620, 6 },
	{ 690, 2708, 7 },
	{ 742, 2758, 7 },
	{ 806, 2776, 6 },
	{ 862, 2736, 6 },
	{ 846, 2900, 8 },
	{ 820, 2948, 7 },
	{ 798, 3014, 7 },
	{ 724, 3048, 7 },
	{ 628, 3078, 7 },
	{ 566, 3118, 6 },
	{ 496, 3140, 6 },
	{ 1040, 2660, 7 },
	{ 1066, 2610, 6 },
	{ 980, 2650, 6 },
	{ 900, 2690, 6 },
	{ 660, 2470, 6 },
	{ 470, 2440, 6 },
	{ 140, 2800, 7 },
	{ 156, 2872, 6 },
	{ 420, 3036, 6 },
	{ 1120, 2420, 7 },
	{ 1060, 2380, 6 },
}

-- Reefs in families where the water is clear: x, z, how many
local REEFS: { { number } } = {
	{ 986, 2908, 6 }, -- off the fishing beach, before the Wader
	{ 1002, 2960, 6 },
	{ 1018, 2800, 4 },
	{ 996, 2872, 3 },
	{ 1066, 2470, 4 }, -- the bay in the north-east
	{ 1010, 2520, 4 },
	{ 640, 2720, 5 }, -- the lagoon west of the road
	{ 560, 2690, 4 },
	{ 590, 2830, 5 },
	{ 560, 2960, 5 },
	{ 360, 2730, 4 },
	{ 330, 2860, 4 },
	{ 290, 2640, 4 },
	{ 440, 2560, 3 },
	{ 360, 3150, 3 },
}

-- Skerries: rocks the seals lie on (client/Life/Shallows knows the same places), x, z, size
local SKERRIES: { { number } } = {
	{ 1000, 2996, 1.0 },
	{ 1052, 2766, 0.9 },
	{ 640, 2790, 1.1 },
	{ 520, 2700, 0.9 },
	{ 1098, 2500, 1.0 },
}

-- His footprints, from his seat over the sand and into the sea: x, z
local SEAT = Vector3.new(116, 0, 2856)
local STEPS: { { number } } = {
	{ 176, 2872 },
	{ 336, 2992 },
	{ 414, 3004 },
	{ 672, 3040 },
	{ 750, 3010 },
	{ 838, 2966 },
}

local Shallows = {}

local function isOpen(x: number, z: number, radius: number): boolean
	for _, spot in TAKEN do
		if (spot[1] - x) ^ 2 + (spot[2] - z) ^ 2 < (spot[3] + radius) ^ 2 then
			return false
		end
	end
	for _, step in STEPS do
		if (step[1] - x) ^ 2 + (step[2] - z) ^ 2 < (20 + radius) ^ 2 then
			return false
		end
	end
	return Field.IsFree(x, z, radius)
end

local function plant(
	folder: Instance,
	set: string,
	name: string,
	x: number,
	z: number,
	turn: number,
	size: number,
	tint: Color3?
)
	local frame = CFrame.new(Field.At(x, z) - Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, turn, 0)
	Models.Place(folder, set, name, frame, size, { Shadow = set == SET, Tint = tint })
end

-- One grove: the tallest pines in the middle, all bent by the same wind, and at their feet bushes, grass and a rock
local function grove(folder: Instance, x: number, z: number, radius: number, trees: number, dice: Kit.Dice)
	local turn = dice.Range(0, math.pi * 2)
	for tree = 1, trees do
		local out = math.sqrt((tree - 0.7) / trees)
		local angle = turn + tree * 2.4
		local px, pz = x + math.cos(angle) * out * radius, z + math.sin(angle) * out * radius
		if isOpen(px, pz, 6) and Land.HeightAt(px, pz) > LEVEL + 5 then
			local size = 1.2 - out * 0.35 + dice.Range(-0.08, 0.1)
			plant(folder, SET, "SeaPine", px, pz, WIND + dice.Range(-0.4, 0.4), size)
		end
	end
	for low = 1, trees do
		local angle = turn + 1.2 + low * 2.4
		local out = radius * dice.Range(0.5, 1.15)
		local px, pz = x + math.cos(angle) * out, z + math.sin(angle) * out
		if isOpen(px, pz, 3) and Land.HeightAt(px, pz) > LEVEL + 4 then
			local name = if low % 5 == 1 then "Rock" elseif low % 5 == 3 then "Bush" else "Grass"
			plant(folder, NATURE, name, px, pz, angle, dice.Range(1.3, 2), if name == "Rock" then nil else DUNE)
		end
	end
end

local function dune(folder: Instance, x: number, z: number, count: number, dice: Kit.Dice)
	local turn = dice.Range(0, math.pi)
	for index = 1, count do
		local out = (index - (count + 1) / 2) * 3.4
		local px = x + math.cos(turn) * out + dice.Range(-2.5, 2.5)
		local pz = z + math.sin(turn) * out + dice.Range(-2.5, 2.5)
		if isOpen(px, pz, 1) and Land.HeightAt(px, pz) > LEVEL + 3 then
			plant(folder, NATURE, "Grass", px, pz, index * 1.7, dice.Range(1.3, 2.1), DUNE)
		end
	end
end

-- Low on the bed, their tops well under the surface; the biggest in the middle
local function reef(folder: Instance, x: number, z: number, count: number, dice: Kit.Dice)
	local turn = dice.Range(0, math.pi * 2)
	for index = 1, count do
		local out = if index == 1 then 0 else 9 + index * 2.4
		local angle = turn + index * 2.4
		local at = Field.At(x + math.cos(angle) * out, z + math.sin(angle) * out)
		local size = (if index % 3 == 1 then 1.1 else 0.85) + dice.Range(-0.12, 0.15)
		local small = index % 2 == 0
		local tall = (if small then 2.9 else 3.6) * size
		if at.Y + tall < LEVEL - 0.8 and Field.IsFree(at.X, at.Z, 4) then
			local frame = CFrame.new(at) * CFrame.Angles(0, angle * 3, 0)
			Models.Place(folder, SET, if small then "ReefSmall" else "Reef", frame, size)
		end
	end
end

-- A model of the village's set on the ground, its front looking to a point
local function build(
	folder: Instance,
	name: string,
	x: number,
	z: number,
	toX: number,
	toZ: number,
	size: number?
): CFrame
	local at = Field.At(x, z) - Vector3.new(0, 0.3, 0)
	local frame = CFrame.lookAt(at, Vector3.new(toX, at.Y, toZ))
	Models.Place(folder, FOLK, name, frame, size or 1, { Name = name, Shadow = true })
	return frame
end

-- The work of Waderslee, along the road to its fishing beach: houses, racks and nets
local function fishery(folder: Folder)
	build(folder, "House", 846, 2926, 876, 2936)
	build(folder, "Shed", 800, 3000, 828, 3006, 1.1)
	build(folder, "House", 814, 2722, 806, 2738)
	build(folder, "FishRack", 872, 2930, 884, 2934)
	build(folder, "FishRack", 876, 2940, 888, 2944)
	local rack = build(folder, "NetRack", 860, 2988, 880, 2980)
	for _, side in { -6.5, 6.5 } do
		Models.Place(folder, SET, "Net", rack * CFrame.new(side, 9.3, 0), Vector3.new(0.97, 0.95, 1))
	end
	build(folder, "Creels", 868, 2976, 880, 2970, 1.1)
	-- Two boats drawn up on the sand, their bows to the land
	for index, spot in { { 884, 2918 }, { 878, 3014 } } do
		local frame = Field.Frame(spot[1], spot[2], math.pi + index * 0.7 - 1, 0.8)
		Models.Place(folder, FOLK, "Boat", frame * CFrame.new(0, -0.4, 0), 1, { Shadow = true })
	end
	-- The keeper of the fire ring
	build(folder, "House", 598, 3095, 606, 3116)
end

local function footprints(folder: Folder)
	local before = SEAT
	for index, step in STEPS do
		local at = Field.At(step[1], step[2])
		local way = (Vector3.new(at.X, 0, at.Z) - before).Unit
		before = Vector3.new(at.X, 0, at.Z)
		-- Lies as the sand lies; left and right foot in turn
		local slope = Field.Frame(at.X, at.Z, math.atan2(way.Z, way.X), 1)
		Models.Place(folder, SET, "Footprint", slope, Vector3.new(if index % 2 == 0 then 1 else 1.04, 1, 1), nil)
	end
end

function Shallows.Build(folder: Folder, dice: Kit.Dice)
	ShallowsWader.Build(folder)
	ShallowsHarbour.Build(Kit.Folder(folder, "Harbour"))
	fishery(Kit.Folder(folder, "Fishery"))
	footprints(Kit.Folder(folder, "Footprints"))
	local groves = Kit.Folder(folder, "Groves")
	for _, row in GROVES do
		grove(groves, row[1], row[2], row[3], row[4], dice)
	end
	local dunes = Kit.Folder(folder, "Dunes")
	for _, row in DUNES do
		dune(dunes, row[1], row[2], row[3], dice)
	end
	local reefs = Kit.Folder(folder, "Reefs")
	for _, row in REEFS do
		reef(reefs, row[1], row[2], row[3], dice)
	end
	local skerries = Kit.Folder(folder, "Skerries")
	for index, row in SKERRIES do
		local bed = Land.HeightAt(row[1], row[2])
		-- Flat rocks that rise a little out of the water, whatever the depth
		local frame = CFrame.new(row[1], LEVEL + 1.3, row[2]) * CFrame.Angles(0, index * 1.9, 0)
		local deep = math.max(1, (LEVEL + 1.3 - bed) / 4.6)
		Models.Place(skerries, SET, "Flagstone", frame, Vector3.new(row[3], deep, row[3]), { Shadow = true })
		Models.Place(
			skerries,
			SET,
			"Flagstone",
			frame * CFrame.new(11 * row[3], -1, 5) * CFrame.Angles(0, 1.3, 0),
			Vector3.new(row[3] * 0.6, deep, row[3] * 0.7),
			{ Shadow = true }
		)
	end
end

Shallows.Discoveries = {
	-- The fire at the end of the mole
	Lighthouse = function(folder: Folder, base: CFrame)
		ShallowsHarbour.FireTower(folder, base.X, base.Z)
	end,
	-- Where he sat, looking over the land to where he stands now. The fishers leave him something on their way.
	ShellThrone = function(folder: Folder, base: CFrame)
		local him = ShallowsWader.Point(0, 0, 0)
		local seat = CFrame.lookAt(base.Position, Vector3.new(him.X, base.Y, him.Z))
		Models.Place(folder, SET, "WaderSeat", seat, 1.25, { Name = "Seat", Shadow = true })
		Models.Place(folder, SET, "SeatRune", seat, 1.25, { Name = "Rune", Tint = DULL_RUNE })
		Kit.Box(folder, seat * CFrame.new(0, 7, -3), Vector3.new(41, 15, 26), Palette.Rock, SOLID)
		Kit.Box(folder, seat * CFrame.new(0, 18, 11), Vector3.new(40, 36, 12), Palette.Rock, SOLID)
		Models.Place(folder, FOLK, "Creels", seat * CFrame.new(9, 0, -19), 1, { Name = "Gifts" })
		for index, side in { -1, 1 } do
			local stone = seat * CFrame.new(side * 32, 0, -10) * CFrame.Angles(0, side * 0.5, side * 0.06)
			Models.Place(folder, SET, "TideStone", stone, 1 + index * 0.1, { Shadow = true })
		end
	end,
}

return table.freeze(Shallows)
