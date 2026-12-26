--!strict
-- How the tiny people get about in caves (client/Town/CavePaths, CaveWalk). Lengths are body units around the district's
-- deck, Z towards the body's back; times are seconds.

export type Act = "Door" | "Stand" | "Sleep" | "Read" | "Sit" | "Water" | "Swing" | "Look"
export type Use = { Act: Act, Y: number?, Z: number }

-- What people do at a building, and where: `Y` above its floor, `Z` in the district. Everything else has a door to go through.
local Uses: { [string]: Use } = {
	Square = { Act = "Stand", Z = -0.12 },
	DreamGarden = { Act = "Stand", Z = -0.14 },
	Bunk = { Act = "Sleep", Y = 0.045, Z = 0.02 },
	Bookshelf = { Act = "Read", Z = -0.08 },
	LongTable = { Act = "Sit", Z = -0.1 },
	Pond = { Act = "Sit", Z = -0.11 },
	Fern = { Act = "Water", Z = -0.08 },
	GlowCaps = { Act = "Look", Z = -0.1 },
	Statue = { Act = "Look", Z = -0.12 },
	CaveLamp = { Act = "Look", Z = -0.12 },
	Banner = { Act = "Look", Z = -0.12 },
	Swing = { Act = "Swing", Y = 0.07, Z = 0.1 },
}

local CavePeopleConfig = {
	Uses = Uses,
	DoorZ = 0.1, -- through the front wall and out of sight

	-- Everybody walks in front of the buildings, whose fronts reach out to about -0.15
	Lane = -0.3,
	LaneSpread = 0.05, -- to either side, so that people pass each other
	LadderZ = -0.2,
	ClimbZ = -0.25,
	DeepZ = 0.3, -- how far back people gather where nothing stands
	OutZ = -0.72, -- in front of all rock

	RopeFrom = 4, -- a climb of this many cells gets a rope ladder
	LadderNoise = 3, -- a ladder in front of a building counts as this many cells longer, twice that before its door
	HangRows = 6, -- how far under a hanging thing the ground may be, for people to come and look at it

	-- Share of the walking speed
	ClimbSpeed = 0.8,
	HurrySpeed = 2.4,
	SideSpeed = 0.35, -- units per second towards the front or the back
	DropSpeed = 0.6, -- units per second, at most
	DropGain = 1.6, -- and how quickly they get there
	DuckSpeed = 1.5, -- down from under rock that was filled in right above them
	HopSeconds = 0.5,
	JumpHeight = 0.07,

	-- What they feel like doing, as shares of the errands; the heart has its own share in StyleConfig.People.HeartVisits
	VisitShare = 0.7, -- of the rest
	PickShare = 0.2, -- of what is left then

	-- When the player digs
	SeenWithin = 0.75, -- units from the fresh rock
	CheerSeconds = 0.9,
	CheerAgain = 3, -- not more often than this
	Diggers = 4, -- run there with their picks
	DigWithin = 7, -- cells from the change
	PickSeconds = 3.5,
	SwingsPerSecond = 1.5,
	NewCaveCells = 24, -- more changed at once than anybody digs: another cave, nothing to cheer about
	RebuildSeconds = 0.15, -- the paths are not worked out more often than this

	HeartZ = 0.26,
	HatRoom = 1.3, -- how much higher than their body a resident is with a hat on
	ResidentSize = 1.1, -- smaller than outside: low tunnels are one person high
	DecorDraws = 0.25, -- a small thing draws this share of the people a house does
	GroundDraws = 0.06, -- and so does each cell of ground, as the dug caves fill with life
	Sway = 0.35, -- radians of the rope swing, to the front and back
	SwayPace = 2, -- radians of its phase per second
}

return table.freeze(CavePeopleConfig)
