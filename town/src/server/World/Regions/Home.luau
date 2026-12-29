--!strict
-- Waking Meadow, the land of Old Moss (THEME.md). Everything stands at a road: the village at his feet, the farm on the
-- rise to his left, the mine, the landing stage at the lake and the old keep in the west. Oak woods frame the views
-- between them; the rest is open grass. What there is to do builds World/Deeds/Home, the village client/Hamlets/Home.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Ruins = require(World.Ruins)
local HomeThings = require(World.Places.HomeThings)
local OddPlaces = require(World.Places.OddPlaces)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local SET, NATURE, MARKS = "WorldHome", "WorldNature", "WorldMarks"
local BLOOMS = { Color3.fromRGB(255, 255, 250), Color3.fromRGB(255, 220, 92) }

type Spot = { X: number, Z: number, Radius: number }

-- What was put somewhere by hand; woods and flowers keep clear of it
local TAKEN: { Spot } = {
	{ X = 205, Z = -164, Radius = 46 }, -- the big wheat field
	{ X = 196, Z = -90, Radius = 34 }, -- the young wheat
	{ X = 178, Z = -326, Radius = 34 }, -- the field behind the mill
	{ X = 262, Z = -222, Radius = 32 }, -- orchard
	{ X = 146, Z = -218, Radius = 16 }, -- the miller's house
	{ X = 168, Z = 404, Radius = 30 }, -- landing stage
	{ X = -345, Z = 226, Radius = 34 }, -- old keep
	{ X = -186, Z = -66, Radius = 14 }, -- the woodcutters' house
	{ X = -152, Z = 14, Radius = 14 }, -- the miners' house
}

-- Woods, planted by hand: where they stand, how far they reach and how many trees. They close the land in behind Old
-- Moss and at its edges, and leave open what one should see from the waking ring.
local WOODS: { { number } } = {
	-- x, z, radius, trees
	{ -30, -262, 46, 18 }, -- behind Old Moss
	{ -128, -218, 44, 16 }, -- behind the village
	{ -262, -138, 46, 18 }, -- the woodcutters' wood
	{ -300, -40, 38, 11 },
	{ -200, -300, 40, 11 },
	{ 30, -350, 38, 10 },
	{ 330, -40, 34, 10 }, -- where the road climbs to the Frostcrown
	{ 190, 10, 26, 6 },
	{ 330, 210, 40, 13 },
	{ 210, 226, 38, 10 },
	{ -20, 372, 34, 8 },
	{ -170, 214, 40, 13 },
	{ -262, 74, 32, 8 },
	{ -420, 90, 40, 10 },
	{ 420, 40, 36, 10 },
	{ 250, -390, 40, 11 },
	{ -100, -440, 40, 10 },
	{ -300, -520, 56, 14 }, -- on the northern shoulders
	{ -200, -580, 50, 11 },
	{ 170, -510, 50, 12 },
	{ 270, -520, 50, 12 },
}

-- Single old trees, at a bend of a road or beside a house: x, z, size
local LONE: { { number } } = {
	{ 52, 88, 1.25 },
	{ -52, 108, 1.1 },
	{ 96, -52, 1.1 },
	{ -116, -36, 1.05 },
	{ 140, 60, 1.2 },
	{ 40, 300, 1.2 },
	{ 158, -236, 0.9 },
	{ -300, 196, 1.2 },
}

-- Flowers grow in glades and along the roads: x, z, how many
local FLOWERS: { { number } } = {
	{ 34, -46, 7 },
	{ -30, 62, 7 },
	{ 62, 44, 8 },
	{ 26, 128, 7 },
	{ -72, 96, 6 },
	{ 88, -128, 6 },
	{ -148, -132, 6 },
	{ 164, 34, 7 },
	{ 34, 210, 7 },
	{ -84, 226, 6 },
	{ 250, 24, 6 },
	{ -196, 96, 7 },
	{ 92, 300, 6 },
	{ 72, -262, 6 },
}

local Home = {}

local function isOpen(x: number, z: number, radius: number): boolean
	for _, spot in TAKEN do
		if (Vector3.new(spot.X, 0, spot.Z) - Vector3.new(x, 0, z)).Magnitude < spot.Radius + radius then
			return false
		end
	end
	return Field.IsFree(x, z, radius) and Land.HeightAt(x, z) > WorldConfig.WaterLevel + 3
end

local function plant(
	folder: Instance,
	name: string,
	x: number,
	z: number,
	size: number,
	dice: Kit.Dice,
	shadow: boolean?
)
	local frame = CFrame.new(Field.At(x, z) - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0)
	Models.Place(folder, NATURE, name, frame, size, { Shadow = shadow ~= false and size > 0.9 })
end

-- One wood, longer than it is wide: the oldest oaks close together in the middle, birches and young trees along its rim,
-- and at their feet an edge of bushes and ferns with here and there a mossy stone. Seen from outside it has one rounded
-- back and an end; between the woods the grass is open. One tree in four casts a shadow,
-- to stay within what a phone can draw (tests/detail_run).
local function wood(folder: Instance, x: number, z: number, radius: number, trees: number, dice: Kit.Dice)
	local turn = dice.Range(0, math.pi * 2)
	local long, wide = radius * 1.05, radius * 0.68
	local function spot(angle: number, out: number): (number, number)
		local a, b = math.cos(angle) * out * long, math.sin(angle) * out * wide
		return x + a * math.cos(turn) - b * math.sin(turn), z + a * math.sin(turn) + b * math.cos(turn)
	end
	local count = math.ceil(trees * 1.15)
	for tree = 1, count do
		local out = math.sqrt((tree - 0.6) / count)
		local px, pz = spot(tree * 2.4 + dice.Range(-0.2, 0.2), out)
		if isOpen(px, pz, 6) then
			local size = 1.6 - out * out * 0.75 + dice.Range(-0.1, 0.12)
			plant(folder, if out > 0.8 and tree % 2 == 0 then "Birch" else "Oak", px, pz, size, dice, tree % 4 == 1)
		end
	end
	for low = 1, math.ceil(trees * 0.8) do
		local px, pz = spot(0.4 + low / math.ceil(trees * 0.8) * math.pi * 2 + dice.Range(-0.16, 0.16), 1.13)
		if isOpen(px, pz, 4) then
			local name = if low % 5 == 1 then "Boulder" elseif low % 3 == 0 then "Fern" else "Bush"
			plant(folder, name, px, pz, if name == "Boulder" then dice.Range(0.6, 0.95) else dice.Range(1.3, 1.9), dice)
		end
	end
end

local function woods(folder: Folder, dice: Kit.Dice)
	for _, row in WOODS do
		wood(folder, row[1], row[2], row[3], row[4], dice)
	end
	for _, row in LONE do
		if isOpen(row[1], row[2], 6) then
			plant(folder, "Oak", row[1], row[2], row[3], dice)
			plant(folder, "Bush", row[1] + 7, row[2] + 4, 1.2, dice)
		end
	end
	for _, row in FLOWERS do
		HomeThings.Drift(folder, row[1], row[2], row[3], BLOOMS, dice)
	end
end

-- Wheat in strips that follow the ground, `across` times `along` of them, with a fence on the side of the road
local function wheat(folder: Folder, x: number, z: number, across: number, along: number)
	for i = 1, across do
		for k = 1, along do
			local px, pz = x + (i - (across + 1) / 2) * 24.4, z + (k - (along + 1) / 2) * 12.6
			Models.Place(folder, SET, "WheatField", Field.Frame(px, pz, -math.pi / 2), 1)
		end
	end
end

local function fence(folder: Folder, points: { { number } }, dice: Kit.Dice)
	for index = 1, #points - 1 do
		local from = Vector3.new(points[index][1], 0, points[index][2])
		local to = Vector3.new(points[index + 1][1], 0, points[index + 1][2])
		local count = math.max(1, math.round((to - from).Magnitude / 13))
		for piece = 1, count do
			local a, b = from:Lerp(to, (piece - 1) / count), from:Lerp(to, piece / count)
			local last = piece == count and index == #points - 1
			HomeThings.Fence(folder, Field.At(a.X, a.Z), Field.At(b.X, b.Z), last, dice)
		end
	end
end

local function house(folder: Folder, kind: string, x: number, z: number, to: Vector3, size: number)
	local frame = HomeThings.Facing(x, z, (to - Vector3.new(x, to.Y, z)).Unit, 0.4)
	Models.Place(folder, SET, kind, frame, size, { Name = "House", Shadow = true })
end

local function farm(folder: Folder, dice: Kit.Dice)
	wheat(folder, 205, -164, 3, 3)
	wheat(folder, 178, -326, 2, 3)
	fence(folder, { { 163, -186 }, { 163, -141 } }, dice)
	fence(folder, { { 163, -141 }, { 248, -141 }, { 248, -186 } }, dice)
	house(folder, "CottageLong", 146, -218, Vector3.new(118, 0, -200), 1.6)
	-- Three rows of apple trees
	for row = -1, 1 do
		for tree = -1, 1 do
			local x, z = 262 + row * 17 + tree * 3, -222 + tree * 17
			if Field.IsFree(x, z, 5) then
				plant(folder, "Apple", x, z, dice.Range(0.85, 1), dice)
			end
		end
	end
end

local function lake(folder: Folder)
	-- From the end of the road out over the deep water
	local out = Vector3.new(0.72, 0, 0.7).Unit
	local shore = Vector3.new(150, 0, 400)
	while Land.HeightAt(shore.X, shore.Z) > WorldConfig.WaterLevel + 1 and shore.X < 260 do
		shore += out * 2
	end
	local deck = Vector3.new(shore.X, WorldConfig.WaterLevel + 2, shore.Z) - out * 6
	Models.Place(folder, SET, "Jetty", CFrame.lookAt(deck, deck + out), 1.7, { Name = "Jetty", Shadow = true })
	local side = Vector3.new(-out.Z, 0, out.X)
	for boat, off in { side * 9 + out * 20, side * -10 + out * 27 } do
		local at = deck + off
		local frame = CFrame.new(at.X, WorldConfig.WaterLevel, at.Z) * CFrame.Angles(0, boat * 1.3, 0)
		Models.Place(folder, SET, "Boat", frame, 1.7, { Shadow = true })
	end
	house(folder, "Cottage", 128, 408, Vector3.new(150, 0, 396), 1.5)
end

-- Two old stones where a road leaves the meadow: the giants' gate posts, their runes to whoever comes
local function gates(folder: Folder)
	for index = 1, #Land.Roads do
		local road = Land.Roads[index]
		local from = Vector3.new(road[1][1], 0, road[1][2])
		if from.Magnitude > 110 then
			continue -- begins somewhere else
		end
		for point = 1, #road - 1 do
			local a = Vector3.new(road[point][1], 0, road[point][2])
			local b = Vector3.new(road[point + 1][1], 0, road[point + 1][2])
			if a.Magnitude < 330 or Land.RegionAt(a.X, a.Z) ~= "Home" or Land.RegionAt(b.X, b.Z) == "Home" then
				continue
			end
			local way = (b - a).Unit
			local at = a + way * 6
			for _, hand in { -1, 1 } do
				local foot = at + Vector3.new(-way.Z, 0, way.X) * hand * 19
				if Land.HeightAt(foot.X, foot.Z) > WorldConfig.WaterLevel + 2 then
					local frame = HomeThings.Facing(foot.X, foot.Z, -way * hand, 0.8)
					Models.Place(folder, MARKS, "GateStone", frame, 1.2, { Shadow = true })
				end
			end
			break
		end
	end
end

function Home.Build(folder: Folder, dice: Kit.Dice)
	Ruins.WakingRing(Kit.Folder(folder, "WakingRing"), dice)
	local keep = Field.Landmark(folder, "OldKeep")
	Models.Place(
		keep,
		MARKS,
		"Castle",
		HomeThings.Facing(-345, 226, Vector3.new(0.4, 0, -0.9), 1),
		2.6,
		{ Shadow = true }
	)
	for _, road in Land.Roads do
		local from, to = HomeThings.Crossing(road)
		if from and to and Land.RegionAt(from.X, from.Z) == "Home" then
			HomeThings.Bridge(Kit.Folder(folder, "Bridge"), from, to, dice)
		end
	end
	farm(Kit.Folder(folder, "Farm"), dice)
	lake(Kit.Folder(folder, "Lake"))
	gates(Kit.Folder(folder, "Gates"))
	local work = Kit.Folder(folder, "Work")
	house(work, "CottageLong", -186, -66, Vector3.new(-170, 0, -92), 1.5)
	house(work, "Cottage", -152, 14, Vector3.new(-86, 0, 40), 1.5)
	woods(Kit.Folder(folder, "Woods"), dice)
end

-- The ids are old and saved with the players; what stands there is in the names of the builders
Home.Discoveries = {
	TeaTable = function(folder: Folder, base: CFrame)
		OddPlaces.GiantsTable(folder, base)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	HatStump = function(folder: Folder, base: CFrame)
		OddPlaces.StoneHand(folder, base)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	FireflyHollow = function(folder: Folder, base: CFrame, dice: Kit.Dice, lights: OddPlaces.Lights)
		OddPlaces.FireflyHollow(folder, base, dice, lights)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	SunkenBell = function(folder: Folder, base: CFrame)
		OddPlaces.LakeFace(folder, base)
		Kit.Grow(folder, base.Position, 1.5)
	end,
}

return table.freeze(Home)
