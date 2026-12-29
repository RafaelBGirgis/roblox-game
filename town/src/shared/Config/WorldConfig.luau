--!strict
-- The overworld the giants walk on. Distances in studs; the centre of the meadow is (0, 0, 0), ground at Y = 0.
-- Where things for the kingdom can be picked up by hand. Good is a key of TownConfig.Kingdom.Gather; At is on the ground.
export type Gather = { Good: string, At: Vector3 }

local GATHERS: { Gather } = {
	{ Good = "Wood", At = Vector3.new(-214, 2, -118) },
	{ Good = "Wood", At = Vector3.new(316, 23, 140) },
	{ Good = "Ore", At = Vector3.new(306, 21, -130) },
	{ Good = "Fish", At = Vector3.new(250, -17, 430) },
	{ Good = "Herbs", At = Vector3.new(-920, 7, 524) },
	{ Good = "Herbs", At = Vector3.new(-1396, 17, 154) },
	{ Good = "Clay", At = Vector3.new(-834, 0, 256) },
	{ Good = "Ore", At = Vector3.new(816, 2, 280) },
	{ Good = "Gems", At = Vector3.new(700, 14, 2) },
	{ Good = "Grain", At = Vector3.new(-1486, 40, 1484) },
	{ Good = "Grain", At = Vector3.new(-1236, 43, 1506) },
	{ Good = "Wool", At = Vector3.new(-1200, 47, 1376) },
	{ Good = "Ore", At = Vector3.new(228, 26, 1232) },
	{ Good = "Herbs", At = Vector3.new(490, 25, 1262) },
	{ Good = "Wood", At = Vector3.new(1040, 7, 1504) },
	{ Good = "Wood", At = Vector3.new(1424, 2, 1850) },
	{ Good = "Wood", At = Vector3.new(1112, 22, 2050) },
	{ Good = "Mushrooms", At = Vector3.new(1212, 3, 1792) },
	{ Good = "Coal", At = Vector3.new(-1080, 6, 2556) },
	{ Good = "Ore", At = Vector3.new(-684, 76, 2400) },
	{ Good = "Clay", At = Vector3.new(-916, 8, 2700) },
	{ Good = "Fish", At = Vector3.new(420, -7, 2500) },
	{ Good = "Fish", At = Vector3.new(916, -9.5, 2968) },
}

local function placesOf(good: string): { Vector3 }
	local list = {}
	for _, gather in GATHERS do
		if gather.Good == good then
			table.insert(list, gather.At)
		end
	end
	return list
end

-- Everything else about the shape of the land is in RegionConfig.
local WorldConfig = {
	WaterLevel = -6, -- the sea, the rivers and the lakes
	-- How far the surface of the Terrain lies above Land.HeightAt. World/Ground fills voxels of 4 studs up to that height,
	-- the top one in part (its occupancy). Roblox does not draw the surface at the top of that filling but half a voxel
	-- over it, between the middles of the voxels: 2 studs on level ground (HeightAt 0 is walked on at 2.00), and down
	-- to 1.5 on hills, where it rounds slopes off. So World/Ground fills it this much lower.
	TerrainLift = 2,
	SpawnPosition = Vector3.new(0, 4, 0),
	-- Where a golem gets up when others stand in the waking ring: x, z, the nearest first. Room for a grown one's
	-- arms and legs, Old Moss in sight, and no deed or place that would count as found; tests/arrival_run looks at them.
	WakingSpots = {
		{ 78, 4 },
		{ 0, -76 },
		{ 142, -38 },
		{ -20, 160 },
		{ -90, 150 },
		{ 180, 90 },
		{ -160, 130 },
	},

	Meadow = { Center = Vector3.new(0, 0, 0), Radius = 170 },
	-- A rain cloud drifts in a slow circle in the Weeping Fen, at the end nearest to the meadow. It rains under it only.
	RainValley = {
		Center = Vector3.new(-760, 0, 260),
		Radius = 210,
		CloudRadius = 90,
		CloudHeight = 170,
		DriftRadius = 110,
		DriftSeconds = 170,
	},
	-- More clouds like that one, each with its own circle
	MoreClouds = {
		{ Center = Vector3.new(-1240, 0, 330), DriftRadius = 190, DriftSeconds = 260 },
		{ Center = Vector3.new(-1420, 0, 520), DriftRadius = 150, DriftSeconds = 210 },
		{ Center = Vector3.new(1420, 0, 1560), DriftRadius = 260, DriftSeconds = 330 },
	},
	Lake = { Center = Vector3.new(330, 0, 560), Radius = 205, Depth = 36 },
	Mountain = { Center = Vector3.new(1290, 0, 90), Radius = 620, Height = 440, ColdFrom = 190 },
	Gathers = GATHERS,
	Groves = placesOf("Wood"),
	Outcrops = placesOf("Ore"),
	GatherRadius = 40,
	-- The giant who already has a town, so that a player alone can meet one.
	-- He is the landmark of the Waking Meadow: new golems wake up looking at him, down a straight road.
	OldMoss = { Position = Vector3.new(0, 0, -150), TownId = -1, Name = "Old Moss", Scale = 14 },

	DaySeconds = 420, -- a whole day and night
	NightShare = 0.35,

	-- Movement of a body at scale 4; bigger bodies are a little faster. On Battle Isle and in the Deep it is as quick as
	-- this; everywhere else a golem goes at StrollShare of it, slowly, like the giant that it is.
	StrollShare = 0.5,
	WalkSpeed = 34,
	RunSpeed = 58,
	JumpHeight = 16,
	StillSpeed = 1.5, -- slower than this counts as still
	HardLanding = 115, -- falling speed that counts as Impact 1
	SoftLanding = 62, -- falling speed that counts as Impact 0

	BridgeDistance = 26, -- between two bodies at scale 4
	BridgeStillSeconds = 1.5,
}

return table.freeze(WorldConfig)
