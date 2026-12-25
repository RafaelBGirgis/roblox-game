--!strict
-- Giants' Rest. Build makes what stands all over the region, Discoveries what stands at its places in DiscoveryConfig.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local HomeThings = require(World.Places.HomeThings)
local OddPlaces = require(World.Places.OddPlaces)
local RestGardens = require(World.Places.RestGardens)
local RestGiants = require(World.Places.RestGiants)
local RestRelics = require(World.Places.RestRelics)
local RestThings = require(World.Places.RestThings)
local DiscoveryConfig = require(ReplicatedStorage.Shared.Config.DiscoveryConfig)
local Land = require(ReplicatedStorage.Shared.World.Land)

type Spot = { X: number, Z: number, Radius: number }

local rgb = Color3.fromRGB
local v3, turn = Vector3.new, CFrame.Angles
local FLOWERS = { rgb(255, 255, 255), rgb(178, 150, 240), rgb(150, 178, 246), rgb(255, 226, 130) }

-- Where the sleepers and the ring are; everything that is scattered keeps clear of them
local TAKEN: { Spot } = {
	{ X = 400, Z = 1490, Radius = 62 },
	{ X = 140, Z = 960, Radius = 78 },
	{ X = -240, Z = 1180, Radius = 116 },
	{ X = 480, Z = 1240, Radius = 92 },
	{ X = 22, Z = 1590, Radius = 108 },
	{ X = -60, Z = 1790, Radius = 66 },
	{ X = 440, Z = 1326, Radius = 58 },
	-- The ribs and the face of the Eldest
	{ X = 340, Z = 1262, Radius = 100 },
	{ X = 340, Z = 1150, Radius = 62 },
	-- The four who hold the rune stones (the stones themselves are World/Deeds/Rest's)
	{ X = 80, Z = 1340, Radius = 80 },
	{ X = 300, Z = 1490, Radius = 84 },
	{ X = 152, Z = 1600, Radius = 86 },
	{ X = 124, Z = 1486, Radius = 80 },
}

local Rest = {}

-- Every sleeper, and the shoulder that is still bare (0: none), for what RestGardens lets grow on them
local sleepers: { { Body: RestGiants.Body, Side: number } } = {}

local function isOpen(x: number, z: number, radius: number): boolean
	for _, spot in TAKEN do
		if (v3(spot.X, 0, spot.Z) - v3(x, 0, z)).Magnitude < spot.Radius + radius then
			return false
		end
	end
	return Field.IsFree(x, z, radius)
end

-- Hips at (x, z), `up` studs over the ground there, looking along `way`
local function seat(x: number, z: number, up: number, way: Vector3): CFrame
	local at = Field.At(x, z) + v3(0, up, 0)
	return CFrame.lookAt(at, at + way)
end

-- Sits on the edge of the highest hill with his arms round his knees. Seen from everywhere in the region.
local function watcher(folder: Folder, dice: Kit.Dice)
	local model = Field.Landmark(folder, "Watcher")
	local body = RestGiants.Build(model, CFrame.new(400, 88, 1498), {
		Size = 22,
		Tone = RestGiants.Tones.Pale,
		Hips = turn(-0.12, 0, 0),
		Chest = turn(-0.2, 0, 0.03),
		Head = turn(-0.34, 0.16, 0.06),
		Arms = {
			{ To = v3(-0.4, 0.2, -2.5), Bend = v3(-1, -0.4, 0) },
			{ To = v3(0.4, 0.4, -2.5), Bend = v3(1, -0.4, 0) },
		},
		Legs = {
			{ To = v3(-0.68, -0.4, -2.1), Bend = v3(-0.1, 1, -0.6) },
			{ To = v3(0.68, -0.4, -2), Bend = v3(0.1, 1, -0.6) },
		},
		Crown = "Stones",
	}, dice)
	-- So long has he sat that a tree grew on one shoulder and a bird nests on the other
	RestRelics.Sapling(model, RestRelics.Shoulder(body, -1), 30, dice)
	RestRelics.Nest(model, RestRelics.Shoulder(body, 1) + v3(0, 2, 0), 5, false, dice)
	table.insert(sleepers, { Body = body, Side = 0 })
end

-- Four sleepers went down with a rune stone between their hands, and hold it still.
local function holders(folder: Folder, dice: Kit.Dice)
	local place = Kit.Folder(folder, "RuneHolders")
	local tones = RestGiants.Tones
	-- The runner's: west of the road, which passes behind his stone
	local runner = RestRelics.Holder(place, DiscoveryConfig.RuneRunner.Position, v3(1, 0, 0), {
		Size = 20,
		Tone = tones.Pale,
		Back = 72,
		Reach = 30,
		Wide = 30,
		Crown = "Band",
	}, dice)
	RestRelics.Sapling(place, RestRelics.Shoulder(runner, 1), 24, dice)
	table.insert(sleepers, { Body = runner, Side = -1 })
	-- The digger's: under the Watcher's hill, hands spread wide as if he had just set it down
	local digger = RestRelics.Holder(place, DiscoveryConfig.RuneDigger.Position, v3(0, 0, -1), {
		Size = 22,
		Tone = tones.Warm,
		Back = 74,
		Reach = 66,
		Wide = 50,
		Head = turn(-0.36, 0.2, 0),
	}, dice)
	RestThings.OldTree(place, RestRelics.Shoulder(digger, -1), 26, dice)
	RestRelics.Nest(place, RestRelics.Shoulder(digger, 1) + v3(0, 2, 0), 4.5, true, dice)
	table.insert(sleepers, { Body = digger, Side = 0 })
	-- The gatherer's: up from the low meadow, chin almost on the ground
	local gatherer = RestRelics.Holder(place, DiscoveryConfig.RuneGatherer.Position, v3(0.5, 0, -0.86), {
		Size = 19,
		Tone = tones.Grey,
		Back = 72,
		Reach = 30,
		Wide = 31,
		Head = turn(-0.2, -0.25, -0.1),
		Crown = "Stones",
	}, dice)
	RestGiants.OldTown(place, RestRelics.Shoulder(gatherer, -1), 2, 1.2, dice)
	table.insert(sleepers, { Body = gatherer, Side = 1 })
	-- The rain's: he looks up, not at his stone
	local rain = RestRelics.Holder(place, DiscoveryConfig.RuneRain.Position, v3(-0.55, 0, -0.84), {
		Size = 18,
		Tone = tones.Blue,
		Back = 68,
		Reach = 28,
		Wide = 30,
		Head = turn(0.42, 0.1, 0),
	}, dice)
	RestRelics.Sapling(place, RestRelics.Shoulder(rain, -1), 20, dice)
	table.insert(sleepers, { Body = rain, Side = 1 })
	RestRelics.Nest(place, (rain.Head * CFrame.new(0, 0.82 * 18, 0)).Position, 4, true, dice)
end

-- The Eldest: ribs to walk through, and his face in the grass north of them.
local function eldest(folder: Folder, dice: Kit.Dice)
	local place = Kit.Folder(folder, "Eldest")
	RestRelics.Ribs(place, CFrame.new(340, 25, 1331), dice)
	RestRelics.Face(place, CFrame.new(Field.At(340, 1150)), dice)
	-- Candles of the tiny people at the feet of the first arch
	for _, side in { -1, 1 } do
		RestThings.Cairn(place, 340 + side * 62, 1345, 9, dice)
	end
	HomeThings.Drift(place, 340, 1262, 9, FLOWERS, dice)
end

-- Fell asleep with his back against a cliff, legs out towards the road, and a little one against his side.
local function father(folder: Folder, dice: Kit.Dice)
	local place = Kit.Folder(folder, "FatherAndChild")
	local big = seat(150, 946, 8, v3(-1, 0, -0.08))
	local body = RestGiants.Build(place, big, {
		Size = 21,
		Tone = RestGiants.Tones.Warm,
		Hips = turn(0.42, 0, 0),
		Chest = turn(-0.1, 0, 0.06),
		Head = turn(-0.5, 0.3, 0.2),
		Arms = {
			{ To = v3(-2.15, -0.1, -0.9), Bend = v3(-1, 0.2, 0.6) },
			{ To = v3(0.35, 0.72, -0.75), Bend = v3(1, 0, 0.3) },
		},
		Legs = {
			{ To = v3(-0.85, -0.25, -3), Bend = v3(-0.1, 1, 0) },
			{ To = v3(0.75, -0.25, -2.1), Bend = v3(0.1, 1, 0) },
		},
		Crown = "Band",
	}, dice)
	RestGiants.OldTown(place, (body.Chest * CFrame.new(1.2 * 21, 0.95 * 21, 0)).Position, 2, 1.3, dice)
	table.insert(sleepers, { Body = body, Side = -1 })
	RestGiants.Build(place, seat(118, 1000, 4, v3(-1, 0, 0.35)), {
		Size = 9.5,
		Tone = RestGiants.Tones.Pale,
		Hips = turn(0.2, 0, -0.2),
		Head = turn(-0.4, 0, -0.35),
		Arms = {
			{ To = v3(-0.6, 0.6, -1.3), Bend = v3(-1, -0.3, 0) },
			{ To = v3(0.6, 0.6, -1.3), Bend = v3(1, -0.3, 0) },
		},
		Legs = {
			{ To = v3(-0.6, -0.1, -2), Bend = v3(-0.2, 1, 0) },
			{ To = v3(0.6, -0.1, -2.1), Bend = v3(0.2, 1, 0) },
		},
	}, dice)
end

-- Lies across the river on his back. Whoever swims there passes under his knees.
local function bridge(folder: Folder, dice: Kit.Dice)
	local place = Kit.Folder(folder, "RiverSleeper")
	local body = RestGiants.Build(place, seat(-244, 1180, 11, v3(1, 0, 0.06)), {
		Size = 27,
		Tone = RestGiants.Tones.Blue,
		Hips = turn(math.pi / 2 - 0.2, 0, 0),
		Chest = turn(-0.12, 0, 0),
		Head = turn(-0.15, 0.25, 0),
		Arms = {
			{ To = v3(-0.5, 1.15, 0.9), Bend = v3(-1, 0.2, 0) },
			{ To = v3(2.3, -0.1, 0.5), Bend = v3(1, 0.4, 0.6) },
		},
		Legs = {
			{ To = v3(-0.75, -0.3, -2.95), Bend = v3(0, 1, 0) },
			{ To = v3(0.75, -0.3, -2.7), Bend = v3(0, 1, 0) },
		},
	}, dice)
	RestThings.OldTree(place, (body.Chest * CFrame.new(0.7 * 27, 0.1 * 27, -0.95 * 27)).Position, 24, dice)
	table.insert(sleepers, { Body = body, Side = -1 })
end

-- Curled up on her side, so round that from behind she is just another hill.
local function curled(folder: Folder, dice: Kit.Dice)
	local place = Kit.Folder(folder, "HillSleeper")
	local spot = seat(500, 1230, 17, v3(-0.62, 0, 0.78))
	local body = RestGiants.Build(place, spot, {
		Size = 24,
		Tone = RestGiants.Tones.Grey,
		Soft = true,
		Hips = turn(0, 0, math.pi / 2),
		Chest = turn(-0.28, 0, -0.1),
		Head = turn(-0.3, 0, 0.22),
		Arms = {
			{ To = v3(-3.1, -0.45, -1.7), Bend = v3(1, 0, -1) },
			{ To = v3(-1.1, -0.35, -2.1), Bend = v3(0.6, 1, -0.6) },
		},
		Legs = {
			{ To = v3(1.75, -0.45, -1.1), Bend = v3(-0.4, 0, -1) },
			{ To = v3(1.35, 0.1, -1.5), Bend = v3(-0.5, 0.2, -1) },
		},
	}, dice)
	RestGiants.OldTown(place, (body.Hips * CFrame.new(1.05 * 24, 0, 0)).Position, 4, 1.8, dice)
	table.insert(sleepers, { Body = body, Side = 0 })
	RestThings.OldTree(place, spot * v3(0.9 * 24, 0.15 * 24, 1.3 * 24), 26, dice)
end

-- Sank into the meadow with folded hands until only the front of him was left.
local function sunken(folder: Folder, dice: Kit.Dice)
	local place = Kit.Folder(folder, "MeadowSleeper")
	local body = RestGiants.Build(place, seat(22, 1556, 1, v3(-0.18, 0, -1)), {
		Size = 27,
		Tone = RestGiants.Tones.Warm,
		Hips = turn(math.pi / 2 - 0.1, 0, 0),
		Chest = turn(-0.1, 0, 0),
		Head = turn(-0.1, -0.2, 0),
		Arms = {
			{ To = v3(-0.62, 1.05, 0.95), Bend = v3(-1, 0.1, 0.4) },
			{ To = v3(0.62, 1.1, 1.05), Bend = v3(1, 0.1, 0.4) },
		},
		Legs = {
			{ To = v3(-0.8, 0.25, -2.75), Bend = v3(0, 1, 0) },
			{ To = v3(0.85, 0.25, -2.35), Bend = v3(0.1, 1, 0) },
		},
		Crown = "Band",
	}, dice)
	RestThings.OldTree(place, (body.Hips * CFrame.new(-0.4 * 27, 0, -0.7 * 27)).Position, 22, dice)
	table.insert(sleepers, { Body = body, Side = 1 })
	for index = 1, 3 do
		local side = body.Chest * CFrame.new((index - 2) * 54, 20, 0)
		HomeThings.Drift(folder, side.X, side.Z, 7, FLOWERS, dice)
	end
end

-- Only head, shoulders and hands look out of the ground. An old tree grows where hair would be.
local function buried(folder: Folder, dice: Kit.Dice)
	local place = Kit.Folder(folder, "BuriedSleeper")
	local body = RestGiants.Build(place, seat(-60, 1790, -36, v3(1, 0, -0.75)), {
		Size = 27,
		Tone = RestGiants.Tones.Grey,
		Chest = turn(-0.12, 0, 0),
		Head = turn(-0.12, 0, 0.12),
		Arms = {
			{ To = v3(-1.7, 1.55, -1.9), Bend = v3(-1, 1, 0) },
			{ To = v3(1.3, 1.5, -2.1), Bend = v3(1, 1, 0) },
		},
	}, dice)
	RestThings.OldTree(place, (body.Head * CFrame.new(0, 0.8 * 27, 0.1 * 27)).Position, 30, dice)
	table.insert(sleepers, { Body = body, Side = 1 })
end

local function stones(folder: Folder, dice: Kit.Dice)
	RestThings.Ring(folder, 440, 1326, 36, 9, dice)
	-- Pairs of stones like gates along the roads, and now and then a single one
	local index = 0
	Field.AlongRoads("Rest", 118, function(at, way)
		index += 1
		local side = v3(-way.Z, 0, way.X)
		for _, sign in { -1, 1 } do
			local spot = at + side * sign * 26
			if (index % 3 ~= 0 or sign == 1) and isOpen(spot.X, spot.Z, 6) and Land.HeightAt(spot.X, spot.Z) > 0 then
				local angle = math.atan2(way.Z, way.X)
				RestThings.Menhir(folder, spot.X, spot.Z, dice.Range(13, 22), angle, dice)
			end
		end
	end)
	Field.Scatter("Rest", dice, { Apart = 230, Radius = 8, Slope = 0.35, Most = 12 }, function(at)
		if isOpen(at.X, at.Z, 8) then
			RestThings.Cairn(folder, at.X, at.Z, dice.Range(7, 12), dice)
		end
	end)
end

function Rest.Build(folder: Folder, dice: Kit.Dice)
	watcher(folder, dice)
	father(folder, dice)
	bridge(folder, dice)
	curled(folder, dice)
	sunken(folder, dice)
	buried(folder, dice)
	holders(folder, dice)
	eldest(folder, dice)
	stones(Kit.Folder(folder, "Stones"), dice)

	local chalk = Kit.Folder(folder, "Chalk")
	Field.Scatter("Rest", dice, { Apart = 75, Radius = 16 }, function(at)
		-- Where the ground is chalk, it breaks through
		if Land.GroundAt(at.X, at.Z, at.Y, 0) == "Chalk" and dice.Range(0, 1) < 0.8 and isOpen(at.X, at.Z, 14) then
			RestThings.Chalk(chalk, at.X, at.Z, dice.Range(5, 13), dice)
		end
	end)
	local trees = Kit.Folder(folder, "OldTrees")
	Field.Scatter("Rest", dice, { Apart = 190, Radius = 14, Slope = 0.4, Most = 26 }, function(at)
		if isOpen(at.X, at.Z, 14) then
			RestThings.OldTree(trees, at, dice.Range(24, 34), dice)
			if dice.Range(0, 1) < 0.4 then
				local x, z = at.X + dice.Range(20, 28), at.Z + dice.Range(-16, 16)
				if isOpen(x, z, 8) then
					RestThings.OldTree(trees, Field.At(x, z), dice.Range(16, 22), dice)
				end
			end
		end
	end)
	local flowers = Kit.Folder(folder, "Flowers")
	Field.Scatter("Rest", dice, { Apart = 140, Radius = 6, Most = 5 }, function(at)
		if isOpen(at.X, at.Z, 0) then
			HomeThings.Drift(flowers, at.X, at.Z, math.floor(dice.Range(4, 9)), FLOWERS, dice)
		end
	end)

	-- What grew while they slept. Its own dice, so that nothing above moves when a garden does.
	local grown = Kit.Folder(folder, "Grown")
	local own = Kit.Dice(4117)
	table.insert(TAKEN, { X = 340, Z = 1214, Radius = 34 })
	local face = CFrame.new(Field.At(340, 1150))
	RestGardens.FaceGrown(grown, face, own)
	RestGardens.Pool(grown, face, 2, 24, own)
	for _, sleeper in sleepers do
		RestGardens.Overgrow(grown, sleeper.Body, sleeper.Side, own)
		RestGardens.Around(grown, sleeper.Body, own.Pick(FLOWERS), Field.IsFree, own)
		-- The tiny people leave their gifts where the sleeper would see them, if he woke
		local chest = sleeper.Body.Chest
		local ahead = chest.Position + v3(chest.LookVector.X, 0, chest.LookVector.Z).Unit * sleeper.Body.Size * 2.9
		if Field.IsFree(ahead.X, ahead.Z, 5) and Land.SlopeAt(ahead.X, ahead.Z) < 0.3 then
			RestGardens.Offering(grown, ahead.X, ahead.Z, -chest.LookVector, own)
		end
	end
	table.clear(sleepers)
	RestGardens.Grow(grown, own, isOpen)
end

Rest.Discoveries = {
	FallenGiant = function(folder: Folder, base: CFrame, dice: Kit.Dice)
		OddPlaces.FallenGiant(folder, base, dice)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	SingingStones = function(folder: Folder, base: CFrame)
		OddPlaces.SingingStones(folder, base)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	OpenHand = RestThings.OpenHand,
}

return table.freeze(Rest)
