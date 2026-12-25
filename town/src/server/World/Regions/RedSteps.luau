--!strict
-- Red Steps. Build makes what stands all over the region, Discoveries what stands at its places in DiscoveryConfig.
local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local RedCraft = require(World.Places.RedCraft)
local RedGarden = require(World.Places.RedGarden)
local RedScenes = require(World.Places.RedScenes)
local RedSights = require(World.Places.RedSights)
local RedThings = require(World.Places.RedThings)

local C = RedThings.Colors

local RAMP: RedCraft.RampLook = {
	Deck = Color3.fromRGB(238, 184, 132),
	DeckMaterial = Enum.Material.Sandstone,
	Tread = Color3.fromRGB(196, 110, 76),
	Stone = C.Layers[4],
	Edge = C.Layers[1],
	Width = 36,
}
local CAIRN: RedCraft.CairnLook = {
	Stone = C.Layers[5],
	Post = C.Wood,
	Lamp = C.Warm,
	Flag = C.Cloth[1],
}

-- { from x, z, to x, z }, always upwards: ways from one step to the next. A pair of lamps stands at the foot of each.
local RAMPS = {
	{ -1004, 2416, -1004, 2356 }, -- from the southern step to the waystone's
	{ -1398, 2236, -1336, 2236 }, -- out of the bowl in the west
	{ -436, 2400, -500, 2400 }, -- up to the ore and the Echo Arch from the east
	{ -1160, 2556, -1157, 2508 }, -- from the beach
}
-- Where the ground itself is a good way up: a pair of lamps
local GENTLE = { { -1190, 2190, -1160, 2150 }, { -960, 2196, -985, 2168 }, { -560, 2232, -590, 2246 } }

-- Middle, how many pillars, how tall the first
local PILLARS = {
	{ -1290, 2140, 4, 78 },
	{ -760, 2000, 3, 64 },
	{ -470, 2330, 4, 84 },
	{ -700, 2620, 4, 70 },
	{ -1090, 1990, 3, 58 },
	{ -420, 2050, 3, 66 },
	{ -1330, 2420, 2, 46 },
	{ -540, 2720, 3, 72 },
	{ -960, 2460, 2, 50 },
}
-- x, z, turned by, wide, high, thick
local ARCHES = {
	{ -880, 2120, 0.5, 40, 50, 11 },
	{ -480, 2620, 1.9, 48, 56, 13 },
	{ -1430, 2300, 0.3, 36, 42, 10 },
}

local RedSteps = {}

function RedSteps.Build(folder: Folder, dice: Kit.Dice)
	local spots = RedCraft.Spots()
	local function lamps(x: number, z: number, toX: number, toZ: number)
		local way = Vector3.new(toX - x, 0, toZ - z).Unit
		for _, side in { -1, 1 } do
			local px, pz = x - way.X * 4 - way.Z * 24 * side, z - way.Z * 4 + way.X * 24 * side
			RedCraft.Cairn(folder, px, pz, CAIRN, dice)
			spots.Take(px, pz, 6)
		end
	end
	for _, ramp in RAMPS do
		local from, to = Field.At(ramp[1], ramp[2]), Field.At(ramp[3], ramp[4])
		RedCraft.Ramp(folder, from, to, RAMP, dice)
		spots.TakeLine(from, to, 26)
		lamps(ramp[1], ramp[2], ramp[3], ramp[4])
	end
	for _, way in GENTLE do
		lamps(way[1], way[2], way[3], way[4])
		spots.TakeLine(Vector3.new(way[1], 0, way[2]), Vector3.new(way[3], 0, way[4]), 20)
	end

	local west, east = Vector3.new(-850, 75.6, 2316), Vector3.new(-694, 75.6, 2336)
	RedThings.Bridge(folder, west, east, dice)
	spots.TakeLine(west, east, 30)

	-- The sign of the region, on the high ground over the gorge
	local sign = Field.Landmark(folder, "BalancedRock")
	local top = RedThings.Pillar(sign, Field.At(-650, 2276), 122, 25, 10, 0.5, dice)
	RedThings.Balanced(sign, top, 46, dice)
	for index = 0, 3 do
		local angle = index * 1.7 + 0.4
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * dice.Range(30, 38)
		RedThings.Pillar(
			sign,
			Field.At(-650 + out.X, 2276 + out.Z),
			dice.Range(14, 34),
			dice.Range(8, 13),
			3,
			0.8,
			dice
		)
	end
	spots.Take(-650, 2276, 46)

	for _, group in PILLARS do
		local angle = dice.Range(0, 6)
		for index = 1, group[3] do
			local out = if index == 1 then 0 else dice.Range(20, 34)
			angle += dice.Range(1.5, 2.6)
			local x, z = group[1] + math.cos(angle) * out, group[2] + math.sin(angle) * out
			local high = group[4] * (if index == 1 then 1 else dice.Range(0.3, 0.75))
			local wide = high * dice.Range(0.13, 0.18) + 3
			if not spots.Free(x, z, wide) then
				continue
			end
			local crown = RedThings.Pillar(folder, Field.At(x, z), high, wide, if index == 1 then 6 else 4, 0.62, dice)
			if index <= 2 then
				RedThings.Balanced(folder, crown, wide * dice.Range(1.5, 1.9), dice)
			end
			spots.Take(x, z, wide * 1.4)
		end
	end
	for _, arch in ARCHES do
		local foot = Field.At(arch[1], arch[2])
		if spots.Free(arch[1], arch[2], arch[4] * 0.5) then
			RedThings.Arch(folder, CFrame.new(foot) * CFrame.Angles(0, arch[3], 0), arch[4], arch[5], arch[6], dice)
			spots.Take(arch[1], arch[2], arch[4])
		end
	end

	-- Cliffs: find where the land goes up fast, and which way
	local doors, stairs, ladders = 0, 0, 0
	Field.Scatter("RedSteps", dice, { Apart = 46, Slope = 5, From = 4 }, function(at, slope)
		if slope < 1.1 or not spots.Free(at.X, at.Z, 12) then
			return
		end
		local rise = Vector3.new(
			Field.At(at.X + 6, at.Z).Y - Field.At(at.X - 6, at.Z).Y,
			0,
			Field.At(at.X, at.Z + 6).Y - Field.At(at.X, at.Z - 6).Y
		).Unit
		local foot, head = at, at
		for _ = 1, 9 do
			local down, up = foot - rise * 3, head + rise * 3
			if Field.At(down.X, down.Z).Y < foot.Y - 1.2 then
				foot = Field.At(down.X, down.Z)
			end
			if Field.At(up.X, up.Z).Y > head.Y + 1.2 then
				head = Field.At(up.X, up.Z)
			end
		end
		if head.Y - foot.Y < 20 or foot.Y < -4 then
			return
		end
		local turn = (doors + stairs + ladders) % 5
		if turn == 1 and stairs < 7 then
			RedThings.Stairs(folder, foot, head, dice)
			stairs += 1
		elseif turn == 3 and ladders < 7 then
			RedThings.Ladder(folder, foot, head)
			ladders += 1
		elseif doors < 15 then
			local height = dice.Range(13, 21)
			local front = foot + rise * height * 0.25
			RedThings.Doorway(
				folder,
				CFrame.lookAt(Vector3.new(front.X, foot.Y, front.Z), Vector3.new(at.X, foot.Y, at.Z) - rise * 90),
				height,
				dice
			)
			doors += 1
		else
			return
		end
		spots.Take(at.X, at.Z, 70)
	end)

	-- Cooking places by the road, and a few out on the steps
	local camps = {
		{ -1068, 2070 },
		{ -968, 2290 },
		{ -1420, 2212 },
		{ -1448, 2250 },
		{ -760, 2560 },
		{ -1090, 2420 },
		{ -500, 2270 },
	}
	for _, camp in camps do
		if spots.Free(camp[1], camp[2], 10) then
			RedThings.Camp(folder, camp[1], camp[2], dice)
			spots.Take(camp[1], camp[2], 16)
		end
	end

	RedScenes.Build(folder, spots, dice)
	RedGarden.Build(folder, spots, dice)

	Field.Scatter("RedSteps", dice, { Apart = 170, Slope = 0.6, Most = 12 }, function(at)
		if spots.Free(at.X, at.Z, 6) then
			RedThings.DeadTree(folder, at, dice.Range(13, 26), dice)
			spots.Take(at.X, at.Z, 8)
		end
	end)
	-- Cacti keep each other company
	Field.Scatter("RedSteps", dice, { Apart = 132, Slope = 0.5, Most = 28, From = 0 }, function(at)
		local count = math.floor(dice.Range(1, 3.99))
		for index = 1, count do
			local angle = index * 2.3 + at.Z
			local out = (index - 1) * dice.Range(9, 14)
			local foot = Field.At(at.X + math.cos(angle) * out, at.Z + math.sin(angle) * out)
			if spots.Free(foot.X, foot.Z, 4) then
				if index == 3 then
					RedThings.BallCactus(folder, foot, dice.Range(2.6, 4.6), dice)
				else
					RedThings.Cactus(folder, foot, dice.Range(14, 34) / index ^ 0.4, dice)
				end
			end
		end
	end)
end

RedSteps.Discoveries = {
	SunOven = RedSights.SunOven,
	EchoArch = RedSights.EchoArch,
}

return table.freeze(RedSteps)
