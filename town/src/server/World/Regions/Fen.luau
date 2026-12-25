--!strict
-- Weeping Fen, the land of the Weeping One (THEME.md). He kneels at the pool that his tears have made and holds them in his
-- hands; the village on stilts and the clay yard lie on its two shores, the road from the meadow runs along its south side on a
-- causeway. Woods of willows close the land in behind him and leave the view over the water open.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local FenThings = require(World.Places.FenThings)
local Field = require(World.Field)
local HomeThings = require(World.Places.HomeThings)
local Kit = require(World.Kit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

local SET, NATURE = "WorldFen", "WorldNature"

-- What was put somewhere by hand; woods and reeds keep clear of it: x, z, radius
local TAKEN: { { number } } = {
	{ -908, 34, 104 }, -- the Weeping One
	{ -908, 170, 62 }, -- the view of him over the water
	{ -905, 290, 34 },
	{ -858, 196, 36 }, -- clay yard
	{ -1012, 300, 12 }, -- landing
}

-- Woods, planted by hand: x, z, radius, trees
local WOODS: { { number } } = {
	{ -1000, -78, 42, 10 }, -- behind him
	{ -912, -108, 46, 12 },
	{ -822, -72, 40, 10 },
	{ -782, 14, 28, 6 },
	{ -1066, 22, 32, 7 }, -- west of his lane
	{ -1096, 140, 38, 9 },
	{ -692, 84, 34, 7 }, -- where one comes from the meadow
	{ -690, -40, 44, 9 },
	{ -1180, -30, 50, 11 },
	{ -1310, -70, 50, 10 },
	{ -1262, 96, 40, 9 },
	{ -1462, -10, 50, 11 },
	{ -1572, 10, 36, 7 },
	{ -1490, 150, 30, 6 },
	{ -1656, 232, 32, 6 },
	{ -1212, 374, 22, 4 }, -- between the road and the river
	{ -1060, 474, 40, 9 }, -- south bank
	{ -830, 520, 36, 8 },
	{ -742, 440, 34, 7 },
	{ -700, 540, 44, 9 },
	{ -790, 640, 50, 11 },
	{ -960, 650, 50, 11 },
	{ -1096, 610, 40, 9 },
	{ -1180, 700, 36, 8 },
	{ -1350, 530, 40, 9 },
	{ -1490, 510, 42, 9 },
	{ -1590, 470, 40, 8 },
	{ -1500, 610, 34, 7 },
	{ -1340, 736, 34, 6 },
}

-- Single old willows at a bend of a road or by the water: x, z, size
local LONE: { { number } } = {
	{ -1028, 132, 1.05 },
	{ -1076, 286, 1.1 },
	{ -806, 226, 0.95 },
	{ -800, 520, 1.1 },
	{ -990, 452, 1.15 },
	{ -778, 398, 1 },
	{ -1118, 372, 1.05 },
	{ -1300, 640, 1.1 },
	{ -1350, 224, 1 },
	{ -1590, 254, 1.05 },
	{ -1180, 306, 0.95 },
	{ -716, 352, 1.05 },
}

-- Reeds at the water's edge: x and z in the water, from which angle to which (degrees; 0 east, 90 south), clumps
local SHORES: { { number } } = {
	{ -940, 170, 150, 262, 13 }, -- the pool: west and north-west
	{ -900, 160, -62, 40, 9 },
	{ -930, 260, 20, 160, 8 },
	{ -776, 330, 40, 170, 7 }, -- the Broads
	{ -838, 380, 20, 160, 9 },
	{ -896, 402, 30, 150, 6 },
	{ -970, 384, 30, 150, 8 },
	{ -1024, 372, 60, 170, 8 },
	{ -838, 380, 230, 310, 5 },
	{ -896, 402, 215, 325, 5 },
	{ -970, 384, 215, 325, 5 },
	{ -1130, 500, -90, 90, 9 }, -- the lake at the road to the Downs
	{ -1180, 560, 20, 150, 9 },
	{ -1270, 540, 110, 250, 8 },
	{ -1140, 415, 20, 120, 5 }, -- the river
	{ -1290, 402, 60, 130, 4 },
	{ -1290, 402, 230, 310, 4 },
	{ -1400, 372, 50, 130, 4 },
	{ -1500, 350, 50, 130, 5 },
	{ -1500, 350, 230, 310, 4 },
	{ -1610, 340, 50, 130, 4 },
}

local Fen = {}

local function isOpen(x: number, z: number, radius: number): boolean
	for _, spot in TAKEN do
		if (x - spot[1]) ^ 2 + (z - spot[2]) ^ 2 < (spot[3] + radius) ^ 2 then
			return false
		end
	end
	return Field.IsFree(x, z, radius)
end

-- At the water's edge reeds may also stand where the view must stay clear of trees
local function isOpenShore(x: number, z: number, radius: number): boolean
	return Field.IsFree(x, z, radius) and (x + 908) ^ 2 + (z - 34) ^ 2 > 100 ^ 2
end

local function plant(folder: Instance, set: string, name: string, x: number, z: number, size: number, dice: Kit.Dice)
	local frame = CFrame.new(Field.At(x, z) - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0)
	-- The old willows stand so close that their shadows cost more than all else in the fen; two young ones in five cast one,
	-- and nothing low does (tests/detail_run)
	local shadow = name == "WillowYoung" and math.floor(math.abs(x) + math.abs(z)) % 5 < 2
	Models.Place(folder, set, name, frame, size, { Shadow = shadow })
end

-- One wood: the oldest willows in the middle, young ones round them, ferns and a mossy stone at its edge
local function wood(folder: Instance, x: number, z: number, radius: number, trees: number, dice: Kit.Dice)
	local turn = dice.Range(0, math.pi * 2)
	for tree = 1, trees do
		local out = math.sqrt((tree - 0.6) / trees)
		local angle = turn + tree * 2.4
		local px, pz = x + math.cos(angle) * out * radius, z + math.sin(angle) * out * radius
		if isOpen(px, pz, 8) and FenThings.IsDry(px, pz) then
			local old = out < 0.75 or tree % 3 == 0
			local size = if old then 1.2 - out * 0.35 else 1.1
			plant(folder, SET, if old then "WillowOld" else "WillowYoung", px, pz, size * dice.Range(0.92, 1.1), dice)
		end
	end
	for low = 1, math.ceil(trees * 0.7) do
		local angle = turn + 1.2 + low * 2.4
		local px, pz = x + math.cos(angle) * (radius + 4), z + math.sin(angle) * (radius + 4)
		if isOpen(px, pz, 4) and FenThings.IsDry(px, pz) then
			local name = if low % 4 == 1 then "Boulder" elseif low % 2 == 0 then "Fern" else "Tuft"
			local size = if name == "Boulder" then dice.Range(0.35, 0.6) else dice.Range(1.5, 2.2)
			plant(folder, NATURE, name, px, pz, size, dice)
		end
	end
end

-- Two old stones where the road comes to the fen
local function gate(folder: Folder, x: number, z: number, toX: number, toZ: number)
	local way = Vector3.new(toX - x, 0, toZ - z).Unit
	for _, hand in { -1, 1 } do
		local px, pz = x - way.Z * 17 * hand, z + way.X * 17 * hand
		FenThings.Listener(folder, FenThings.Facing(px, pz, px + way.X, pz + way.Z, -0.5), 1.05, "Rune", true)
	end
end

function Fen.Build(folder: Folder, dice: Kit.Dice)
	FenThings.WeepingOne(folder)
	local shrine = Kit.Folder(folder, "HisKnee") -- where his lane ends: a listening stone and what they bring him
	FenThings.Listener(shrine, FenThings.Facing(-996, 44, -960, 120, -0.4), 0.9, "Rune", true)
	Models.Place(shrine, "WorldHomeFolk", "Bench", FenThings.Facing(-1000, 56, -960, 60), 1.3)

	local work = Kit.Folder(folder, "Work")
	FenThings.ClayYard(work)
	FenThings.Landing(work, -880, 206, -900, 200)
	FenThings.Landing(work, -1010, 356, -1012, 380)
	for _, road in Land.Roads do
		local from, to = HomeThings.Crossing(road)
		if from and to and Land.RegionAt(from.X, from.Z) == "Fen" then
			HomeThings.Bridge(Kit.Folder(folder, "Bridge"), from, to, dice)
		end
	end
	gate(work, -652, 222, -600, 206)

	local woods = Kit.Folder(folder, "Woods")
	for _, row in WOODS do
		wood(woods, row[1], row[2], row[3], row[4], dice)
	end
	for _, row in LONE do
		if isOpen(row[1], row[2], 6) and FenThings.IsDry(row[1], row[2]) then
			plant(woods, SET, "WillowOld", row[1], row[2], row[3], dice)
			plant(woods, NATURE, "Fern", row[1] + 6, row[2] + 4, 1.8, dice)
		end
	end
	local reeds = Kit.Folder(folder, "Reeds")
	for _, row in SHORES do
		FenThings.Shore(reeds, row[1], row[2], row[3], row[4], row[5], isOpenShore, dice)
	end
	-- Water lilies in the quiet corners
	for _, row in
		{ { -962, 232 }, { -986, 176 }, { -880, 132 }, { -912, 268 }, { -980, 400 }, { -850, 400 }, { -906, 418 } }
	do
		local frame = CFrame.new(row[1], -6.1, row[2]) * CFrame.Angles(0, row[1], 0)
		Models.Place(reeds, NATURE, "Lily", frame, 1.6, { Tint = Color3.fromRGB(214, 226, 196) })
	end
	local mist = Kit.Folder(folder, "Mist")
	for _, row in
		{
			{ -960, 130, 80 },
			{ -868, 130, 70 },
			{ -940, 215, 80 },
			{ -860, 380, 80 },
			{ -990, 384, 80 },
			{ -1190, 500, 100 },
		}
	do
		FenThings.Mist(mist, row[1], row[2], row[3])
	end
end

Fen.Discoveries = {
	OldBoot = function(folder: Folder, base: CFrame)
		FenThings.StoneFoot(folder, base)
	end,
	DrownedMill = function(folder: Folder, base: CFrame, dice: Kit.Dice)
		FenThings.DrownedTower(folder, base, function()
			return true
		end, dice)
	end,
}

return table.freeze(Fen)
