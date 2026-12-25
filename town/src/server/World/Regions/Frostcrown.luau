--!strict
-- The Frostcrown, the land of the Snowed-in One (THEME.md). At the foot of the mountain he sleeps on his arm; under his hand
-- lies Rimehollow (client/Hamlets/Frostcrown), at his wrist the gem mine, over him the watch fires on his back. The highroad
-- climbs to the pass; from there the giants' stair leads to the summit: ramp (985, -60) to (1080, -138), over the dip to
-- (1128, -88), ramp to (1088, 52), ramp to (1184, 42), along the edge to (1206, 44), ramp to (1254, 66), summit (1290, 90).
-- Firs stand in woods on the lower slopes; above them is open snow.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local FrostSleeper = require(World.Places.FrostSleeper)
local FrostThings = require(World.Places.FrostThings)
local Kit = require(World.Kit)
local Land = require(ReplicatedStorage.Shared.World.Land)

-- { from x, z, to x, z, how much higher than the ground each end is }
local STAIR = {
	{ 985, -60, 1080, -138, 0, 6 },
	{ 1080, -138, 1128, -88, 6, 1 },
	{ 1128, -88, 1088, 52, 0, 0 },
	{ 1086, 58, 1184, 42, 0, 0 },
	{ 1206, 44, 1254, 66, 0, 0 },
}
-- Beside the way over the open snow, from the pass to the summit and to the Ice Gate
local CAIRNS: { { number } } = {
	{ 962, -34 },
	{ 1060, -96 },
	{ 1102, -148 },
	{ 1062, 50 },
	{ 1106, 84 },
	{ 1184, 66 },
	{ 1210, 20 },
	{ 1240, 88 },
	{ 1330, 130 },
	{ 1396, 160 },
	{ 1470, 176 },
	{ 1540, 186 },
	{ 1600, 170 },
}
-- Woods, planted by hand: x, z, radius, trees
local WOODS: { { number } } = {
	{ 640, -190, 44, 17 }, -- over the old shafts
	{ 712, -138, 36, 14 }, -- behind the mine
	{ 770, -190, 44, 14 },
	{ 560, -120, 34, 10 },
	{ 555, 40, 24, 7 }, -- where one comes from the meadow
	{ 655, 268, 30, 10 }, -- by the river
	{ 756, 262, 26, 8 },
	{ 868, 176, 26, 9 }, -- over the road house
	{ 950, 262, 42, 15 },
	{ 990, 380, 50, 16 },
	{ 1110, 300, 40, 11 },
	{ 1090, 430, 46, 13 },
	{ 1230, 420, 46, 13 },
	{ 1330, 520, 46, 13 },
	{ 1450, 470, 44, 11 },
	{ 1560, 370, 40, 9 },
	{ 1230, 610, 50, 13 },
	{ 1080, 560, 46, 10 },
	{ 850, -420, 46, 12 },
	{ 720, -330, 46, 13 },
	{ 1000, -330, 42, 9 },
	{ 1160, -330, 44, 9 },
	{ 1620, 40, 40, 8 },
}
-- Single firs in the frosty grass, where the snow begins: x, z, size
local LONE: { { number } } = {
	{ 500, 104, 0.9 },
	{ 534, 78, 1.05 },
	{ 586, 252, 0.95 },
	{ 596, 262, 0.5 },
	{ 480, 30, 0.8 },
	{ 470, 44, 0.5 },
	{ 566, 0, 1.1 },
	{ 690, 262, 0.55 },
	{ 716, 250, 0.9 },
	{ 838, 252, 0.8 },
	{ 862, 262, 0.5 },
	{ 742, -92, 1.1 },
	{ 650, 22, 0.8 },
}
-- Boulders at a wood's edge or beside a way: x, z, size
local ROCKS: { { number } } = {
	{ 578, 40, 0.7 },
	{ 640, -138, 1.1 },
	{ 682, -108, 0.9 },
	{ 668, -100, 0.4 },
	{ 744, -84, 1.3 },
	{ 606, -60, 0.9 },
	{ 716, 262, 0.6 },
	{ 776, 246, 0.5 },
	{ 912, 262, 1.2 },
	{ 926, 252, 0.5 },
	{ 866, 200, 0.8 },
	{ 944, -100, 1.0 },
	{ 1052, 330, 1.3 },
	{ 1066, 344, 0.6 },
	{ 1180, 470, 1.2 },
	{ 1300, 470, 1.0 },
	{ 1500, 440, 1.3 },
	{ 1586, 330, 1.1 },
	{ 1700, 250, 1.4 },
	{ 1720, 262, 0.6 },
	{ 880, -330, 1.3 },
	{ 1080, -250, 1.2 },
	{ 1150, 560, 1.0 },
}

local Frostcrown = {}

local taken: { { number } } = {}

local function open(x: number, z: number, radius: number): boolean
	for _, spot in taken do
		if (spot[1] - x) ^ 2 + (spot[2] - z) ^ 2 < (spot[3] + radius) ^ 2 then
			return false
		end
	end
	return Field.IsFree(x, z, radius) and Land.SlopeAt(x, z) < 0.95 and Land.HeightAt(x, z) > 0
end

-- The oldest trees in the middle, young ones at the edge: from outside a wood has one back
local function wood(folder: Instance, x: number, z: number, radius: number, trees: number, dice: Kit.Dice)
	local turn = dice.Range(0, math.pi * 2)
	for tree = 1, trees do
		local out = math.sqrt((tree - 0.5) / trees)
		local angle = turn + tree * 2.4
		local px = x + math.cos(angle) * out * radius + dice.Range(-3, 3)
		local pz = z + math.sin(angle) * out * radius + dice.Range(-3, 3)
		if open(px, pz, 5) then
			local size = 1.18 - out * 0.42 + dice.Range(-0.1, 0.1)
			FrostThings.Fir(folder, px, pz, size, dice)
			if out > 0.7 and tree % 3 == 0 then
				local ox, oz = px + math.cos(angle) * 8, pz + math.sin(angle) * 8
				if open(ox, oz, 3) then
					FrostThings.Fir(folder, ox, oz, dice.Range(0.34, 0.5), dice)
				end
			end
		end
	end
end

-- Poles with a red band beside a road: they show the way under deep snow
local function poles(folder: Folder)
	local side = 1
	Field.AlongRoads("Frostcrown", 26, function(at, way)
		side = -side
		local x, z = at.X - way.Z * 9.5 * side, at.Z + way.X * 9.5 * side
		local _, cover = Land.GroundAt(x, z, Land.HeightAt(x, z), Land.SlopeAt(x, z))
		if (cover == "Snow" or cover == "Frost") and Field.IsFree(x, z, 0) then
			local foot = Field.At(x, z) - Vector3.new(0, 0.4, 0)
			FrostThings.Put(folder, "Pole", CFrame.new(foot) * CFrame.Angles(0, x, 0), 1.15, {})
		end
	end)
end

local function mine(folder: Folder)
	-- In the snow at his wrist; the rails run out to where the gems are sorted
	local mouth = FrostThings.Facing(757, 24, 714, 32, 4) * CFrame.new(0, -0.6, 0)
	FrostThings.Put(folder, "Adit", mouth, 1.15)
	FrostThings.Solid(folder, mouth * CFrame.new(0, 15, 12), Vector3.new(44, 34, 24))
	FrostThings.Put(folder, "Cart", mouth * CFrame.new(0, 0.7, -21), 1.15)
	FrostThings.Put(folder, "Spoil", FrostThings.Facing(730, 52, 700, 60, 3), 1.2)
	FrostThings.Put(folder, "Spoil", FrostThings.Facing(746, -12, 700, 0, 3), 0.9)
end

function Frostcrown.Build(folder: Folder, dice: Kit.Dice)
	table.clear(taken)
	FrostSleeper.Build(folder)
	for _, spot in { { 780, 0, 36 }, { 780, 50, 36 }, { 790, -50, 40 }, { 845, -20, 62 }, { 795, 110, 46 } } do
		table.insert(taken, spot)
	end

	local stair = Kit.Folder(folder, "Stair")
	for _, row in STAIR do
		local from = Field.At(row[1], row[2]) + Vector3.new(0, row[5], 0)
		local to = Field.At(row[3], row[4]) + Vector3.new(0, row[6], 0)
		FrostThings.Ramp(stair, from, to)
		for step = 0, 6 do
			local at = from:Lerp(to, step / 6)
			table.insert(taken, { at.X, at.Z, 24 })
		end
	end
	for _, row in CAIRNS do
		FrostThings.WayCairn(stair, row[1], row[2], dice)
	end

	mine(Kit.Folder(folder, "Mine"))
	-- Two houses stand right under his hand; the others come and go with the village
	local shelter = Kit.Folder(folder, "Shelter")
	FrostThings.House(shelter, "HouseTall", 803, 98, 740, 125)
	FrostThings.House(shelter, "HouseSmall", 792, 122, 740, 130)
	poles(Kit.Folder(folder, "Poles"))

	local wild = Kit.Folder(folder, "Wild")
	for _, row in ROCKS do
		if open(row[1], row[2], 6 * row[3]) then
			FrostThings.Boulder(wild, row[1], row[2], row[3], dice)
			table.insert(taken, { row[1], row[2], 9 * row[3] })
		end
	end
	local woods = Kit.Folder(folder, "Woods")
	for _, row in WOODS do
		wood(woods, row[1], row[2], row[3], row[4], dice)
	end
	for _, row in LONE do
		if open(row[1], row[2], 4) then
			FrostThings.Fir(woods, row[1], row[2], row[3], dice)
		end
	end
end

Frostcrown.Discoveries = {
	-- The First Watch: a seat hewn out of the summit. It looks down to the meadow.
	SummitChair = function(folder: Folder, base: CFrame)
		local seat = base * CFrame.new(0, -0.6, -9)
		FrostThings.Put(folder, "Seat", seat, 1.3)
		FrostThings.Solid(folder, seat * CFrame.new(0, 6, -1), Vector3.new(34, 14, 28))
		FrostThings.Solid(folder, seat * CFrame.new(0, 22, 11), Vector3.new(32, 36, 10))
	end,
	-- The Ice Gate: a door for giants in the cold side of the mountain
	FrozenYawn = function(folder: Folder, base: CFrame, dice: Kit.Dice)
		local gate = base * CFrame.new(0, -0.8, 6)
		FrostThings.Put(folder, "IceGate", gate, 1.3)
		FrostThings.Solid(folder, gate * CFrame.new(0, 28, 0), Vector3.new(62, 58, 16))
		-- Two of the stones that lined the way to it still stand
		for _, side in { -1, 1 } do
			local at = (base * CFrame.new(side * 25, 0, -26)).Position
			local frame = FrostThings.Facing(at.X, at.Z, base.Position.X, base.Position.Z, 3)
			FrostThings.Put(
				folder,
				"Boulder",
				frame * CFrame.new(0, -1, 0) * CFrame.Angles(0, 0, side * 0.08),
				Vector3.new(0.5, 1.9, 0.6)
			)
			FrostThings.Boulder(folder, at.X + side * 7, at.Z + 5, dice.Range(0.3, 0.45), dice)
		end
	end,
}

return table.freeze(Frostcrown)
