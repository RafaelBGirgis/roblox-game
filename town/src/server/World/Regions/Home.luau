--!strict
-- Waking Meadow. Build makes what stands all over the region, Discoveries what stands at its places in DiscoveryConfig.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local Ruins = require(World.Ruins)
local GiantThings = require(World.Places.GiantThings)
local HomeGarden = require(World.Places.HomeGarden)
local HomeMeadow = require(World.Places.HomeMeadow)
local HomeThings = require(World.Places.HomeThings)
local OddPlaces = require(World.Places.OddPlaces)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local SET, NATURE = "WorldHome", "WorldNature"

type Spot = { X: number, Z: number, Radius: number }

-- What was put somewhere by hand; woods and flowers keep clear of it
local TAKEN: { Spot } = {
	{ X = -345, Z = 226, Radius = 30 }, -- castle
	{ X = 246, Z = 212, Radius = 22 }, -- windmill
	{ X = 122, Z = 390, Radius = 46 }, -- village at the bridge
	{ X = 372, Z = 338, Radius = 46 }, -- village at the harbour
	{ X = -200, Z = 60, Radius = 40 }, -- village on the road to the fen
	{ X = 130, Z = 90, Radius = 44 }, -- arches
	{ X = -330, Z = 76, Radius = 70 }, -- wind-bell
	{ X = -22, Z = 122, Radius = 48 }, -- footprint pond
	{ X = 388, Z = -28, Radius = 70 }, -- orchard
}

local Home = {}

local function isOpen(x: number, z: number, radius: number): boolean
	for _, spot in TAKEN do
		if (Vector3.new(spot.X, 0, spot.Z) - Vector3.new(x, 0, z)).Magnitude < spot.Radius + radius then
			return false
		end
	end
	return Field.IsFree(x, z, radius)
end

-- Something of Ruins on level ground, made bigger where it stands
local function ruin(folder: Folder, name: string, x: number, z: number, size: number, build: (Folder, Vector3) -> ())
	local place = Kit.Folder(folder, name)
	local at = Field.At(x, z) - Vector3.new(0, 0.5, 0)
	build(place, at)
	Kit.Grow(place, at, size)
end

local TREES = { "Oak", "Birch", "Maple", "Oak", "Birch" }
local UNDER = { "Bush", "Fern", "Rock", "Mushrooms", "Bush", "Tuft" }

local function plant(folder: Instance, name: string, x: number, z: number, size: number, dice: Kit.Dice, tint: Color3?)
	local frame = CFrame.new(Field.At(x, z) - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0)
	Models.Place(folder, NATURE, name, frame, size, { Shadow = size > 0.9, Tint = tint })
end

local function dry(x: number, z: number, radius: number): boolean
	return isOpen(x, z, radius) and Land.HeightAt(x, z) > WorldConfig.WaterLevel + 3
end

-- A big tree with smaller ones leaning away from it and low things at their feet, so that a wood has one rounded back
local function clump(folder: Instance, x: number, z: number, big: string, count: number, size: number, dice: Kit.Dice)
	local turn = dice.Range(0, math.pi * 2)
	for tree = 0, count do
		local angle, far = turn + tree * 2.1, if tree == 0 then 0 else (9 + tree * 3.6) * size
		local px, pz = x + math.cos(angle) * far, z + math.sin(angle) * far
		if dry(px, pz, 6) then
			local name = if tree == 0 then big else TREES[1 + (tree + count) % #TREES]
			local grown = if tree == 0 then dice.Range(1.25, 1.55) else dice.Range(0.6, 1.05)
			plant(folder, name, px, pz, grown * size, dice)
		end
	end
	for low = 1, 3 do
		local angle, far = turn + 1 + low * 1.9, (11 + low * 4) * size
		local px, pz = x + math.cos(angle) * far, z + math.sin(angle) * far
		if dry(px, pz, 3) then
			plant(folder, UNDER[1 + (low + count) % #UNDER], px, pz, dice.Range(1.1, 1.7), dice)
		end
	end
end

local function woods(folder: Folder, dice: Kit.Dice)
	Field.Scatter("Home", dice, { Apart = 122, Radius = 14, Slope = 0.4, Most = 17 }, function(at)
		if at.Magnitude < 150 then
			return -- the views from the waking ring are planted by hand
		end
		if dice.Range(0, 1) < 0.24 then
			for tree = 0, 3 do
				local angle, far = tree * 2.1, if tree == 0 then 0 else 9 + tree * 4
				local x, z = at.X + math.cos(angle) * far, at.Z + math.sin(angle) * far
				if dry(x, z, 6) then
					HomeThings.BlossomTree(folder, Field.At(x, z) - Vector3.new(0, 0.4, 0), dice.Range(13, 19), dice)
				end
			end
		else
			clump(
				folder,
				at.X,
				at.Z,
				if dice.Range(0, 1) < 0.7 then "Oak" else "Maple",
				math.floor(dice.Range(2, 5.4)),
				1,
				dice
			)
		end
	end)
end

-- What a golem sees when it wakes: towards the Frostcrown in the east, the door of the mine in the west and Old Moss
-- in the north-east there is a low foreground of flowers and stones, a middle of trees on both sides that leaves the
-- way open, and behind it bigger woods that lead the eye to the landmark.
local VIEWS: { { number } } = {
	-- way x, way z, where the foreground begins
	{ 1, 0.25, 84 },
	{ -1, 0.32, 84 },
	{ 0.7, -0.7, 76 },
}

local function views(folder: Folder, dice: Kit.Dice)
	for number, view in VIEWS do
		local way = Vector3.new(view[1], 0, view[2]).Unit
		local side = Vector3.new(-way.Z, 0, way.X)
		for _, hand in { -1, 1 } do
			-- Foreground: a bed with a stone, tall grass and one small tree that leans into the picture
			local near = way * view[3] + side * hand * (30 + number * 3)
			if dry(near.X, near.Z, 8) then
				local color = Palette.Flowers[1 + (number + hand + 1) % #Palette.Flowers]
				HomeGarden.Carpet(folder, near.X, near.Z, 9, color, dry, dice)
				plant(folder, "Rock", near.X + side.X * hand * 9, near.Z + side.Z * hand * 9, 2.2, dice)
				plant(folder, "Grass", near.X + way.X * 8, near.Z + way.Z * 8, 2, dice)
				if hand == 1 then
					plant(
						folder,
						"Birch",
						near.X + side.X * 15 + way.X * 6,
						near.Z + side.Z * 15 + way.Z * 6,
						0.8,
						dice
					)
				else
					plant(folder, "Bush", near.X - side.X * 13, near.Z - side.Z * 13, 1.6, dice)
				end
			end
			-- Middle: woods on both sides, the nearer one bigger
			local middle = way * (view[3] + 110) + side * hand * (66 - hand * 8)
			clump(folder, middle.X, middle.Z, if hand == 1 then "Oak" else "Maple", 4, 1.1, dice)
			local stone = middle - side * hand * 22 - way * 12
			if dry(stone.X, stone.Z, 8) then
				plant(folder, "BigRock", stone.X, stone.Z, 1.2, dice)
				plant(folder, "Fern", stone.X + 8, stone.Z + 4, 1.6, dice)
			end
			-- Behind: tall trees further out, so that the land closes in towards the landmark
			local far = way * (view[3] + 215) + side * hand * (104 + hand * 10)
			clump(folder, far.X, far.Z, "Oak", 5, 1.35, dice)
		end
	end
end

local function flowers(folder: Folder, dice: Kit.Dice)
	-- Thick around the place where golems wake up, in three loose rings
	for index = 1, 33 do
		local angle = index * 2.4 + dice.Range(-0.2, 0.2)
		local far = 66 + (index % 3) * 26 + dice.Range(-10, 10)
		local x, z = math.cos(angle) * far, math.sin(angle) * far
		if index % 3 ~= 0 and isOpen(x, z, 2) then
			HomeThings.Drift(folder, x, z, math.floor(dice.Range(5, 8)), Palette.Flowers, dice)
		end
	end
	Field.Scatter("Home", dice, { Apart = 150, Radius = 5, Most = 7 }, function(at)
		if at.Magnitude > 170 and isOpen(at.X, at.Z, 4) then
			HomeThings.Drift(folder, at.X, at.Z, math.floor(dice.Range(4, 8)), Palette.Flowers, dice)
		end
	end)
end

local function fences(folder: Folder, dice: Kit.Dice)
	local APART, STRETCH = 13, 4
	local index, side = 0, 0
	Field.AlongRoads("Home", APART, function(at, way)
		-- Some stretches have a fence, on one side
		local along = index % STRETCH
		if along == 0 then
			side = if dice.Range(0, 1) < 0.36 then (if dice.Range(0, 1) < 0.5 then -1 else 1) else 0
		end
		index += 1
		local off = Vector3.new(-way.Z, 0, way.X) * side * 8
		local from, to = at + off, at + off + way * APART
		local low = math.min(Land.HeightAt(from.X, from.Z), Land.HeightAt(to.X, to.Z))
		if side == 0 or at.Magnitude < 74 or low < WorldConfig.WaterLevel + 5 then
			return
		end
		HomeThings.Fence(folder, Field.At(from.X, from.Z), Field.At(to.X, to.Z), along == STRETCH - 1, dice)
	end)
end

local function signposts(folder: Folder)
	local function toward(x: number, z: number): Vector3
		return Vector3.new(x, 0, z).Unit
	end
	HomeThings.Signpost(folder, -57, 88, { toward(-1, 0.35) })
	HomeThings.Signpost(folder, 62, 18, { toward(1, 0.1) })
	HomeThings.Signpost(folder, 26, 74, { toward(0.2, 1) })
	HomeThings.Signpost(folder, -28, -68, { toward(-0.3, -1) })
	HomeThings.Signpost(folder, 80, 404, { toward(0, 1), toward(0.6, -0.6), toward(1, 0.3) })
	HomeThings.Signpost(folder, -412, 182, { toward(-1, 0.2), toward(1, -0.2) })
end

-- Where giants walked again and again: from the waking ring up to the wind-bell, and down to the harbour
local function trails(folder: Folder, dice: Kit.Dice)
	local function v(x: number, z: number): Vector3
		return Vector3.new(x, 0, z)
	end
	HomeMeadow.Trail(folder, { v(-40, -84), v(-150, -70), v(-250, 0), v(-300, 60) }, isOpen, dice)
	HomeMeadow.Trail(folder, { v(96, 10), v(190, 120), v(210, 250), v(300, 330) }, isOpen, dice)
end

local function carts(folder: Folder, dice: Kit.Dice)
	local index = 0
	Field.AlongRoads("Home", 118, function(at, way)
		index += 1
		local side = if index % 2 == 0 then 1 else -1
		local spot = at + Vector3.new(-way.Z, 0, way.X) * side * 13
		if at.Magnitude < 90 or spot.Y < WorldConfig.WaterLevel + 5 or not isOpen(spot.X, spot.Z, 4) then
			return
		end
		local angle = math.atan2(way.Z, way.X) + dice.Range(-0.5, 0.5)
		HomeMeadow.Cart(folder, Field.Frame(spot.X, spot.Z, angle), dice)
	end)
end

local function burrows(folder: Folder, dice: Kit.Dice)
	Field.Scatter("Home", dice, { Apart = 210, Radius = 12, Slope = 0.25, Most = 5 }, function(at)
		if at.Magnitude > 120 and at.Y > WorldConfig.WaterLevel + 4 and isOpen(at.X, at.Z, 12) then
			HomeMeadow.Burrow(folder, at, dice)
		end
	end)
end

-- Big drifts of one colour each, strung along soft bows around the waking ring, with giant daisies at their ends
local DRIFTS: { { number } } = {
	-- angle, how far, colour, daisies' height or 0
	{ 0.5, 120, 1, 30 },
	{ 1.25, 150, 2, 0 },
	{ 2.2, 190, 4, 26 },
	{ 3.5, 200, 3, 0 },
	{ 4.05, 135, 5, 34 },
	{ 4.9, 150, 1, 0 },
	{ 5.6, 175, 2, 28 },
	{ 5.95, 300, 4, 0 },
	{ 2.75, 330, 1, 32 },
}

local function gardens(folder: Folder, dice: Kit.Dice)
	local function free(x: number, z: number, radius: number): boolean
		return isOpen(x, z, radius) and Land.HeightAt(x, z) > WorldConfig.WaterLevel + 3
	end
	for _, drift in DRIFTS do
		local color = Palette.Flowers[drift[3]]
		for index = -1, 1 do
			local angle = drift[1] + index * 34 / drift[2]
			local far = drift[2] + math.abs(index) * 14 + dice.Range(-8, 8)
			local x, z = math.cos(angle) * far, math.sin(angle) * far
			HomeGarden.Carpet(folder, x, z, dice.Range(11, 16), color, free, dice)
		end
		if drift[4] > 0 then
			local angle = drift[1] + 58 / drift[2]
			local x, z = math.cos(angle) * (drift[2] + 22), math.sin(angle) * (drift[2] + 22)
			HomeGarden.Daisies(folder, x, z, drift[4], free, dice)
		end
	end

	local function v(x: number, z: number): Vector3
		return Vector3.new(x, 0, z)
	end
	-- The view east to the Frostcrown, along the road
	HomeGarden.Hedge(folder, v(118, -4), v(196, -18), 10, free, dice)
	HomeGarden.Hedge(folder, v(112, 76), v(188, 104), 10, free, dice)
	-- The view to the door of the mine
	HomeGarden.Hedge(folder, v(-40, -66), v(-104, -58), 9, free, dice)
	HomeGarden.Hedge(folder, v(-74, 130), v(-126, 112), 9, free, dice)
	-- The way north
	HomeGarden.Hedge(folder, v(-74, -118), v(-96, -176), 8, free, dice)
	HomeGarden.Hedge(folder, v(22, -128), v(50, -182), 8, free, dice)

	local function orchardOpen(x: number, z: number, radius: number): boolean
		return Field.IsFree(x, z, radius)
	end
	HomeGarden.Orchard(Kit.Folder(folder, "Orchard"), 388, -28, 0.3, orchardOpen, dice)
	HomeGarden.Daisies(folder, 322, -44, 30, free, dice)
	if Field.IsFree(-22, 122, 40) then
		HomeGarden.Pond(Kit.Folder(folder, "Pond"), -22, 122, math.pi / 2, dice)
	end
	HomeGarden.Daisies(folder, -66, 160, 24, free, dice)
	-- Reeds where the meadow meets river and lake
	Field.Scatter("Home", dice, { Apart = 74, Radius = 3, From = -5.6, To = -2.5, Most = 9 }, function(at)
		HomeGarden.Reeds(folder, at, dice)
		HomeGarden.Reeds(folder, Field.At(at.X + 5, at.Z + 3), dice)
	end)
end

function Home.Build(folder: Folder, dice: Kit.Dice)
	HomeMeadow.WindBell(Field.Landmark(folder, "WindBell"), -330, 76, 2.2)
	Ruins.WakingRing(Kit.Folder(folder, "WakingRing"), dice)

	ruin(folder, "Castle", -345, 226, 2, function(place, at)
		Ruins.Castle(place, at, 2.5)
	end)
	ruin(folder, "Arches", 92, 74, 1.7, function(place, at)
		Ruins.Arches(place, at, Vector3.new(7, 0, 2.6), 6)
	end)
	ruin(folder, "Harbour", 380, 378, 1.5, function(place, at)
		Ruins.Harbour(place, Vector3.new(at.X, WorldConfig.WaterLevel + 1.6, at.Z), Vector3.new(-0.2, 0, 1).Unit)
	end)
	HomeThings.Windmill(folder, 246, 212, -2.36)
	-- Boats of the tiny people off the harbour
	local out = Vector3.new(-0.2, 0, 1).Unit
	for boat = 1, 3 do
		local at = Vector3.new(380, 0, 378) + out * (20 + boat * 13) + Vector3.new(out.Z, 0, -out.X) * (boat - 2) * 17
		if Land.HeightAt(at.X, at.Z) < WorldConfig.WaterLevel - 1 then
			local frame = CFrame.new(at.X, WorldConfig.WaterLevel, at.Z) * CFrame.Angles(0, boat * 1.9, 0)
			Models.Place(folder, SET, "Boat", frame, 1.5 + boat * 0.2, { Shadow = true })
		end
	end
	HomeThings.Village(folder, 122, 390, 6, -0.9, dice)
	HomeThings.Village(folder, 372, 338, 5, -1.7, dice)
	HomeThings.Village(folder, -200, 60, 5, -1.9, dice)
	for _, road in Land.Roads do
		local from, to = HomeThings.Crossing(road)
		if from and to and Land.RegionAt(from.X, from.Z) == "Home" then
			HomeThings.Bridge(Kit.Folder(folder, "Bridge"), from, to, dice)
		end
	end
	signposts(folder)
	fences(Kit.Folder(folder, "Fences"), dice)
	woods(Kit.Folder(folder, "Woods"), dice)
	flowers(Kit.Folder(folder, "Flowers"), dice)
	-- New dice, so that what was there before stays where it was
	local more = Kit.Dice(4107)
	trails(Kit.Folder(folder, "Trails"), more)
	carts(Kit.Folder(folder, "Carts"), more)
	burrows(Kit.Folder(folder, "Burrows"), more)
	gardens(Kit.Folder(folder, "Gardens"), Kit.Dice(5521))
	views(Kit.Folder(folder, "Views"), Kit.Dice(7741))
end

Home.Discoveries = {
	TeaTable = function(folder: Folder, base: CFrame)
		GiantThings.TeaTable(folder, base)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	HatStump = function(folder: Folder, base: CFrame)
		GiantThings.HatStump(folder, base)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	FireflyHollow = function(folder: Folder, base: CFrame, dice: Kit.Dice, lights: OddPlaces.Lights)
		OddPlaces.FireflyHollow(folder, base, dice, lights)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	SunkenBell = function(folder: Folder, base: CFrame)
		OddPlaces.SunkenBell(folder, base, WorldConfig.WaterLevel)
		Kit.Grow(folder, base.Position, 1.5)
	end,
}

return table.freeze(Home)
