--!strict
-- How the overworld is built, and the exact shape of Battle Isle. The shape of the land is in RegionConfig.
local IslandConfig = {
	Seed = 7,

	-- The sea goes on past the unseen wall (RegionConfig.SeaWall) as a thin skin of water, also under Battle Isle, or its
	-- end would look like a wall from up there. Nobody gets into it: a fall ends above it (BattleConfig.Rules.Isle.FallBelow).
	Sea = { West = -4096, East = 4096, North = -3072, South = 5120 },
	-- Clients only get the water about 1050 studs around their golem, in a square, and there the sea ended in a straight edge
	-- with a corner. From Inner studs on, flat sheets just below its surface carry it on to the horizon (SeaController).
	FarSea = {
		Inner = 900,
		InnerLow = 480, -- slow devices may get less water: StreamingMinRadius is 512
		Outer = 14000,
		Below = 0.8, -- studs under the surface, or it flickers against the water that is there
		Thick = 0.02,
		Move = 16, -- studs: they follow the golem in steps of this
		-- A flat part takes the light of the sun otherwise than water does, so it gets a colour for every hour, with straight
		-- lines between: measured on the screen in Studio against the water beside it
		Colors = {
			{ Hour = 0, Color = Color3.fromRGB(38, 88, 97) },
			{ Hour = 5.8, Color = Color3.fromRGB(33, 91, 100) },
			{ Hour = 6.07, Color = Color3.fromRGB(42, 111, 99) },
			{ Hour = 6.16, Color = Color3.fromRGB(40, 142, 100) },
			{ Hour = 6.24, Color = Color3.fromRGB(39, 143, 100) },
			{ Hour = 6.42, Color = Color3.fromRGB(40, 140, 130) },
			{ Hour = 6.62, Color = Color3.fromRGB(35, 130, 135) },
			{ Hour = 8, Color = Color3.fromRGB(29, 108, 119) },
			{ Hour = 10, Color = Color3.fromRGB(22, 92, 103) },
			{ Hour = 12, Color = Color3.fromRGB(19, 89, 99) },
			{ Hour = 14, Color = Color3.fromRGB(22, 92, 103) },
			{ Hour = 16, Color = Color3.fromRGB(29, 108, 119) },
			{ Hour = 17, Color = Color3.fromRGB(32, 127, 135) },
			{ Hour = 17.5, Color = Color3.fromRGB(34, 135, 139) },
			{ Hour = 17.65, Color = Color3.fromRGB(33, 103, 107) },
			{ Hour = 17.8, Color = Color3.fromRGB(35, 92, 99) },
			{ Hour = 18.3, Color = Color3.fromRGB(37, 91, 99) },
			{ Hour = 24, Color = Color3.fromRGB(38, 88, 97) },
		},
		ColorSeconds = 0.25, -- how often: a day is only 7 minutes long
	},

	Chunk = 128, -- the ground is written in squares this wide
	FirstReach = 640, -- ground that is there before anybody wakes up; the rest follows from near to far
	GroundFoot = nil :: number?, -- solid ground down to this height, a multiple of 4; nil: a shell of a few studs
	WriteShare = 0.008, -- seconds of every frame spent on that

	ColdFull = 60, -- studs above Mountain.ColdFrom until it is fully cold

	-- A discovery counts from a little under its ground up to a giant standing or jumping there
	DiscoveryBelow = 4,
	DiscoveryAbove = 90,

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
	},

	RainFade = 0.18, -- outer share of the cloud where rain thins out
}

return table.freeze(IslandConfig)
