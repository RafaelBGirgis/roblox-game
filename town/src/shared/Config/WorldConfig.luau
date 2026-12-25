--!strict
-- The island the giants walk on. Distances in studs; the centre of the meadow is (0, 0, 0), ground at Y = 0.
local WorldConfig = {
	IslandRadius = 480,
	WaterLevel = -6, -- the sea and the lake surface
	SpawnPosition = Vector3.new(0, 4, 0),

	Meadow = { Center = Vector3.new(0, 0, 0), Radius = 130 },
	-- A rain cloud drifts in a slow circle inside this valley. It rains under the cloud only.
	RainValley = {
		Center = Vector3.new(-260, 0, 40),
		Radius = 120,
		CloudRadius = 55,
		CloudHeight = 110,
		DriftRadius = 45,
		DriftSeconds = 90,
	},
	Lake = { Center = Vector3.new(40, 0, 280), Radius = 95, Depth = 42 },
	-- A stepped mountain a giant can walk up.
	Mountain = { Center = Vector3.new(250, 0, -190), Radius = 150, Height = 150, ColdFrom = 80 },
	Groves = { Vector3.new(-90, 0, -120), Vector3.new(130, 0, 70), Vector3.new(-120, 0, 190) },
	Outcrops = { Vector3.new(150, 0, -60), Vector3.new(-30, 0, -250) },
	GatherRadius = 26,
	-- The giant who already has a town, so that a player alone can meet one.
	OldMoss = { Position = Vector3.new(70, 0, -70), TownId = -1, Name = "Old Moss", Scale = 8 },

	DaySeconds = 420, -- a whole day and night
	NightShare = 0.35,

	-- Movement of a body at scale 4; bigger bodies are a little faster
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
