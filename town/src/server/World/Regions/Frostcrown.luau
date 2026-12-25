--!strict
-- Frostcrown. Build makes what stands all over the region, Discoveries what stands at its places in DiscoveryConfig.
-- The mountain rises in walls, so the way to the summit is on ramps. From the waystone and the end of the road:
-- (985, -60) ramp (1080, -138), a bridge over the dip to (1128, -88), ramp (1088, 52), ramp (1184, 42), along the edge to
-- (1206, 44), ramp (1254, 66), summit (1290, 90).
local World = script.Parent.Parent
local Field = require(World.Field)
local FrostThings = require(World.Places.FrostThings)
local FrostYawn = require(World.Places.FrostYawn)
local GiantThings = require(World.Places.GiantThings)
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local RedCraft = require(World.Places.RedCraft)

local C = FrostThings.Colors
local SNOW_FROM = 215

local RAMP: RedCraft.RampLook = {
	Deck = Palette.Snow,
	DeckMaterial = Enum.Material.Snow,
	Tread = Color3.fromRGB(196, 200, 214),
	Stone = C.Stone,
	Edge = C.StoneDark,
	Width = 34,
}
local CAIRN: RedCraft.CairnLook = {
	Stone = C.Stone,
	Top = Palette.Snow,
	Post = C.WoodDark,
	Lamp = C.Warm,
	Flag = C.Orange,
	Shines = true,
}

-- { from x, z, to x, z, how much higher than the ground each end is }
local RAMPS = {
	{ 985, -60, 1080, -138, 0, 6 },
	{ 1080, -138, 1128, -88, 6, 1 },
	{ 1128, -88, 1088, 52, 0, 0 },
	{ 1086, 58, 1184, 42, 0, 0 },
	{ 1206, 44, 1254, 66, 0, 0 },
}
local CAIRNS = {
	{ 900, 84 },
	{ 962, -34 },
	{ 972, -86 },
	{ 1004, -40 },
	{ 1060, -96 },
	{ 1102, -148 },
	{ 1152, -74 },
	{ 1062, 50 },
	{ 1106, 84 },
	{ 1184, 66 },
	{ 1210, 20 },
	{ 1240, 88 },
}
local PONDS = { { 1292, 512, 20 }, { 860, -252, 24 } }
-- Where, how tall
local NEEDLES = {
	{ 1240, 214, 62 },
	{ 1206, 232, 38 },
	{ 1400, 40, 58 },
	{ 1422, -66, 74 },
	{ 1066, 156, 52 },
	{ 1392, 300, 46 },
	{ 1700, 560, 60 },
	{ 1640, 520, 40 },
	{ 1200, -210, 44 },
}
-- Houses stand together: middle, how many
local HAMLETS = { { 1148, -46, 4 }, { 948, 232, 3 }, { 1420, 330, 2 }, { 905, -210, 3 } }

local Frostcrown = {}

function Frostcrown.Build(folder: Folder, dice: Kit.Dice)
	local spots = RedCraft.Spots()

	for _, ramp in RAMPS do
		local from = Field.At(ramp[1], ramp[2]) + Vector3.new(0, ramp[5], 0)
		local to = Field.At(ramp[3], ramp[4]) + Vector3.new(0, ramp[6], 0)
		RedCraft.Ramp(folder, from, to, RAMP, dice)
		spots.TakeLine(from, to, 24)
	end
	for _, cairn in CAIRNS do
		RedCraft.Cairn(folder, cairn[1], cairn[2], CAIRN, dice)
		spots.Take(cairn[1], cairn[2], 6)
	end
	FrostThings.Beacon(Field.Landmark(folder, "Beacon"), Vector3.new(1337, 440, 58))

	local lift = { Field.At(905, 245), Field.At(961, 185), Field.At(1024, 119), Field.At(1056, 92) }
	FrostThings.Lift(folder, lift, { 15, 30, 24, 15 })
	spots.TakeLine(lift[1], lift[4], 12)

	for _, pond in PONDS do
		FrostThings.Pond(folder, pond[1], pond[2], pond[3], dice)
		spots.Take(pond[1], pond[2], pond[3] * 1.4 + 6)
	end
	for _, hamlet in HAMLETS do
		for index = 1, hamlet[3] do
			local angle = index * 2.2 + hamlet[1]
			local x = hamlet[1] + math.cos(angle) * (6 + index * 4)
			local z = hamlet[2] + math.sin(angle) * (6 + index * 4)
			FrostThings.Hut(folder, x, z, dice.Range(-0.6, 0.6) + math.pi / 3, dice)
		end
		spots.Take(hamlet[1], hamlet[2], 30)
	end

	-- Bunting along the road, and over the pass where the way up begins
	local strings = {
		{ { 700, 172 }, { 730, 176 }, { 762, 176 } },
		{ { 893, 74 }, { 912, 52 }, { 928, 30 } },
		{ { 948, -84 }, { 952, -56 }, { 958, -26 } },
		{ { 1056, -78 }, { 1092, -76 } },
	}
	for _, line in strings do
		local points: { Vector3 } = {}
		for _, point in line do
			table.insert(points, Field.At(point[1], point[2]))
			spots.Take(point[1], point[2], 5)
		end
		FrostThings.Bunting(folder, points, dice.Range(13, 17), dice)
	end

	-- Ice stands together where it is cold
	Field.Scatter("Frostcrown", dice, { Apart = 110, From = 185, Slope = 1.6, Most = 13 }, function(at)
		if spots.Free(at.X, at.Z, 8) then
			FrostThings.Crystals(folder, at, dice.Range(14, 38), math.floor(dice.Range(3, 6)), dice)
			spots.Take(at.X, at.Z, 12)
		end
	end)
	-- Needles of rock on the shoulders of the mountain
	for _, needle in NEEDLES do
		FrostThings.Needle(folder, Field.At(needle[1], needle[2]), needle[3], dice)
		spots.Take(needle[1], needle[2], needle[3] * 0.4)
	end
	-- Heaps of boulders: one large, some that rolled off it
	Field.Scatter("Frostcrown", dice, { Apart = 160, Slope = 1.3, Most = 20 }, function(at)
		local size = dice.Range(9, 22)
		if not spots.Free(at.X, at.Z, size) then
			return
		end
		FrostThings.Boulder(folder, at, size, at.Y > SNOW_FROM - 40, dice)
		local angle = dice.Range(0, 6)
		for _ = 1, math.floor(dice.Range(1, 3.5)) do
			angle += dice.Range(0.5, 1.4)
			local out = size * dice.Range(0.7, 1.3)
			local foot = Field.At(at.X + math.cos(angle) * out, at.Z + math.sin(angle) * out)
			FrostThings.Boulder(folder, foot, size * dice.Range(0.25, 0.5), foot.Y > SNOW_FROM, dice)
		end
		spots.Take(at.X, at.Z, size * 0.7)
	end)
	-- Groves: thick below, a few small ones up in the snow
	local trees = 0
	Field.Scatter("Frostcrown", dice, { Apart = 118, Slope = 1.05, To = 395, Most = 50 }, function(at)
		local cold = math.clamp((at.Y - 60) / (SNOW_FROM + 40 - 60), 0, 1)
		local count = math.floor(dice.Range(3, 8) * (1 - cold * 0.45))
		local reach = dice.Range(11, 17) * math.sqrt(count) * (1 - cold * 0.35)
		for index = 1, count do
			local angle = index * 2.4 + at.X
			local out = reach * math.sqrt((index - 0.6) / count)
			local foot = Field.At(at.X + math.cos(angle) * out, at.Z + math.sin(angle) * out)
			if
				trees >= 110
				or foot.Y < 2
				or Field.IsFree(foot.X, foot.Z, 5) == false
				or not spots.Free(foot.X, foot.Z, 5)
			then
				continue
			end
			local height = dice.Range(22, 40) * (1 - cold * 0.5) * (if index == 1 then 1.05 else 0.9)
			FrostThings.Pine(folder, foot, height, cold, dice)
			trees += 1
		end
	end)
end

Frostcrown.Discoveries = {
	SummitChair = function(folder: Folder, base: CFrame)
		GiantThings.SummitChair(folder, base)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	FrozenYawn = FrostYawn,
}

return table.freeze(Frostcrown)
