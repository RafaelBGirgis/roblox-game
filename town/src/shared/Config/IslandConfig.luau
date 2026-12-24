--!strict
-- The exact shape of the island: what World/Layout computes with and World/* builds.
local IslandConfig = {
	Seed = 7,

	-- The beach is a ring of tilted slabs. It meets the grass at ShoreTop and the sea bed at ShoreFoot.
	Shore = { Top = 462, Foot = 577, Segments = 48 },
	SeaBed = -44,
	SeaReach = 1000, -- how far out the water goes
	-- The skin of water goes on under Battle Isle, or its end would look like a wall from up there. Nobody gets into
	-- it: a fall ends above it (BattleConfig.Rules.Isle.FallBelow).
	SeaUnderIsle = { West = -1536, East = 1536, North = -2624 },
	SeaThinFrom = 660, -- past this it is only a skin of water
	SeaWall = 620, -- unseen wall in the sea; nobody swims past it
	SeaWallSegments = 32,

	-- The lake is a bowl of two rings of tilted slabs: a gentle beach, then a steeper drop.
	LakeRim = 113, -- ground level
	LakeShelf = { Radius = 68, Y = -14 },
	LakeFloor = { Radius = 28, Y = -42 },
	LakeSegments = 28,

	GroundRow = 16, -- width of the rows of slabs that make the ground

	-- The mountain is a double spiral staircase: each block is a bar right through the middle, so that two paths
	-- half a turn apart climb it together.
	Mountain = {
		Steps = 72,
		StepDegrees = 7.5,
		StartDegrees = 168, -- where the first step points; one path starts towards the meadow
		FootRadius = 147,
		TopRadius = 50,
		SummitRadius = 21,
		SnowFrom = 70, -- height of the feet; the chest of a giant is then where Mountain.ColdFrom begins
		ColdFull = 25, -- studs above ColdFrom until it is fully cold
	},

	-- A discovery counts from a little under its ground up to a giant standing or jumping there
	DiscoveryBelow = 4,
	DiscoveryAbove = 48,

	-- Battle Isle. Where it floats, and its radius, are in BattleConfig.Rules.Isle. The arena is the same seen from
	-- every spawn place: they sit halfway between a rock (cover) and a low mound.
	Isle = {
		Thick = 14,
		Spawns = 8,
		SpawnAt = 128, -- from the middle
		SpawnRadius = 10,
		Rim = 11, -- width of the striped edge
		RimSegments = 48,
		MoundStep = 0.9, -- mounds are stacks of low rings, so nobody has to jump
		Middle = { Radius = 40, Layers = 6 },
		Mounds = { Count = 4, At = 88, Radius = 24, Layers = 4 },
		Rocks = { Count = 4, At = 84 },
		CloudsAt = -34, -- a falling giant drops into these
	},

	RainFade = 0.18, -- outer share of the cloud where rain thins out
}

return table.freeze(IslandConfig)
