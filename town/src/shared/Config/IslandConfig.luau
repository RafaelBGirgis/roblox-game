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
		Color = Color3.fromRGB(41, 95, 105), -- looks like the water around noon and at night
		-- Under a low sun a flat part loses light and water does not, so the colour is then made up for it: measured on the
		-- screen in Studio from 8 in the morning to midnight, within 3 of 255 but for dusk (8)
		Sun = { Full = 4.33, Water = 0.262, Shade = 0.083, Light = 0.21 },
		SunSeconds = 1,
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
