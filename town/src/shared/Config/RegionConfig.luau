--!strict
-- The overworld as numbers: how far the land reaches, its regions, rivers, roads and flat places. Shared/World/Land
-- computes with it, World/Regions/* build on it. Studs; X goes east, Z goes south, (0, 0) is where new golems wake up.
-- Battle Isle floats in the north (z -1500), so the land grows to the south.
export type RegionId = "Home" | "Fen" | "Frostcrown" | "Downs" | "Rest" | "Elderwood" | "RedSteps" | "Shallows"

export type Region = {
	Name: string,
	Text: string, -- shown when a golem walks in
	X: number,
	Z: number,
	Radius: number,
	Base: number, -- height of its lowest ground
	Levels: number, -- how many steps of high ground there can be
	Step: number, -- height of one
	Ramp: number, -- share of a step's breadth that is slope: small makes cliffs, 1 makes waves
	Rough: number, -- small bumps
	Order: number,
}

local RegionConfig = {}

RegionConfig.Seed = 41

-- The coast is an ellipse that noise pushes in and out
RegionConfig.Land = { X = 0, Z = 1150, ReachX = 2150, ReachZ = 1950, Wobble = 0.16 }
RegionConfig.Beach = 150 -- from the first sand to the full height of the land behind it
RegionConfig.Drop = 170 -- from the waterline out to the sea bed
-- Unseen: nobody swims past it. An ellipse too; in the north it stays clear of Battle Isle.
RegionConfig.SeaWall = { ReachX = 2560, ReachZ = 2250, Segments = 40, Height = 260 }

RegionConfig.Regions = {
	Home = {
		Name = "Waking Meadow",
		Text = "Where golems wake up.",
		X = 0,
		Z = 0,
		Radius = 480,
		Base = 0,
		Levels = 2.6,
		Step = 20,
		Ramp = 0.55,
		Rough = 0.4,
		Order = 1,
	},
	Fen = {
		Name = "Weeping Fen",
		Text = "It is always raining somewhere in here.",
		X = -1150,
		Z = 350,
		Radius = 600,
		Base = -3,
		Levels = 2,
		Step = 11,
		Ramp = 0.7,
		Rough = 3,
		Order = 2,
	},
	Frostcrown = {
		Name = "Frostcrown",
		Text = "Snow to the knees, and a view of everything.",
		X = 1250,
		Z = 150,
		Radius = 760,
		Base = 14,
		Levels = 2.5,
		Step = 22,
		Ramp = 0.6,
		Rough = 5,
		Order = 3,
	},
	Downs = {
		Name = "Windy Downs",
		Text = "Long hills, long grass, and wind that never sits down.",
		X = -1330,
		Z = 1400,
		Radius = 620,
		Base = 10,
		Levels = 4.4,
		Step = 24,
		Ramp = 0.85,
		Rough = 1,
		Order = 4,
	},
	Rest = {
		Name = "Giants' Rest",
		Text = "Old golems came here to lie down.",
		X = 160,
		Z = 1430,
		Radius = 560,
		Base = 2,
		Levels = 3.4,
		Step = 24,
		Ramp = 0.5,
		Rough = 1.5,
		Order = 5,
	},
	Elderwood = {
		Name = "Elderwood",
		Text = "Trees that make a golem feel small.",
		X = 1420,
		Z = 1620,
		Radius = 700,
		Base = 6,
		Levels = 3.3,
		Step = 21,
		Ramp = 0.6,
		Rough = 3,
		Order = 6,
	},
	RedSteps = {
		Name = "Red Steps",
		Text = "Hot rock, cut into steps by nobody knows whom.",
		X = -900,
		Z = 2360,
		Radius = 640,
		Base = 8,
		Levels = 4.2,
		Step = 34,
		Ramp = 0.36,
		Rough = 1.5,
		Order = 7,
	},
	Shallows = {
		Name = "Coral Shallows",
		Text = "Warm water up to the knees, and a hundred little islands.",
		X = 620,
		Z = 2680,
		Radius = 620,
		Base = -20,
		Levels = 4,
		Step = 11,
		Ramp = 0.6,
		Rough = 2,
		Order = 8,
	},
} :: { [RegionId]: Region }

-- Real mountains, on top of the hills. Ridge is how deep the gullies between their shoulders are cut, 0..1.
RegionConfig.Peaks = {
	{ X = 1290, Z = 90, Radius = 620, Height = 400, Ridge = 0.34 }, -- the Frostcrown itself
	{ X = 1690, Z = 560, Radius = 380, Height = 210, Ridge = 0.4 },
	{ X = 850, Z = -290, Radius = 330, Height = 150, Ridge = 0.35 },
	{ X = -1700, Z = 1930, Radius = 330, Height = 130, Ridge = 0.3 },
	{ X = 620, Z = 1930, Radius = 300, Height = 105, Ridge = 0.3 },
	-- Two wooded shoulders in the north of the Waking Meadow. Old Moss sits before the gap between them.
	{ X = -350, Z = -640, Radius = 250, Height = 125, Ridge = 0.3 },
	{ X = 240, Z = -610, Radius = 215, Height = 105, Ridge = 0.3 },
}
RegionConfig.SnowFrom = 215 -- height of the ground
RegionConfig.RockSlope = 0.85 -- steeper than this (rise over run) shows bare rock

-- Rivers wind by themselves between these points. Their water is as high as the sea; Half is half their width, Vale how
-- far from the bank the land has risen to its own height.
RegionConfig.Rivers = {
	{
		Name = "Long River",
		Half = 24,
		Vale = 250,
		Points = {
			{ 860, 330 },
			{ 600, 460 },
			{ 330, 560 },
			{ 40, 800 },
			{ -190, 1130 },
			{ -140, 1520 },
			{ 90, 1860 },
			{ -40, 2230 },
			{ 200, 2600 },
			{ 260, 3300 },
		},
	},
	{
		Name = "Fen Water",
		Half = 18,
		Vale = 170,
		Points = {
			{ 330, 560 },
			{ -80, 430 },
			{ -480, 420 },
			{ -840, 300 },
			{ -1230, 430 },
			{ -1620, 330 },
			{ -2500, 420 },
		},
	},
	{
		Name = "Elder Brook",
		Half = 17,
		Vale = 160,
		Points = { { 1500, 900 }, { 1270, 1220 }, { 1460, 1560 }, { 1260, 1900 }, { 1520, 2250 }, { 1900, 2800 } },
	},
	{
		Name = "Red Gorge",
		Half = 15,
		Vale = 70,
		Points = { { -140, 1520 }, { -480, 1830 }, { -760, 2100 }, { -800, 2480 }, { -1150, 2700 }, { -1500, 3100 } },
	},
}
RegionConfig.RiverDepth = 15 -- under the water's surface
RegionConfig.RiverWind = 34 -- how far they wander off their line

-- Still water, as high as the sea as well
RegionConfig.Lakes = {
	{ X = 330, Z = 560, Radius = 205, Depth = 36, Shore = 120 },
	{ X = -1210, Z = 520, Radius = 120, Depth = 12, Shore = 90 },
	{ X = -930, Z = 180, Radius = 85, Depth = 10, Shore = 80 },
	{ X = 1440, Z = 1580, Radius = 95, Depth = 20, Shore = 90 },
}

-- Roads of the tiny people. They are painted on the ground and lead from region to region.
RegionConfig.RoadHalf = 7
RegionConfig.Roads = {
	{ { 0, 40 }, { -120, 110 }, { -330, 150 }, { -620, 210 }, { -900, 330 }, { -1130, 330 } },
	{ { 30, 20 }, { 250, 60 }, { 480, 150 }, { 760, 190 }, { 930, 60 }, { 1010, -120 } },
	{ { 10, 40 }, { 60, 220 }, { 60, 500 }, { -40, 760 }, { 40, 1100 }, { 160, 1400 } },
	{ { 160, 1400 }, { 480, 1420 }, { 820, 1330 }, { 1120, 1450 }, { 1380, 1700 } },
	{ { -1130, 330 }, { -1290, 700 }, { -1240, 1050 }, { -1330, 1400 } },
	{ { 160, 1400 }, { -260, 1420 }, { -720, 1370 }, { -1060, 1480 }, { -1330, 1400 } },
	{ { -1330, 1400 }, { -1190, 1800 }, { -1010, 2100 }, { -920, 2350 } },
	{ { 160, 1400 }, { 240, 1700 }, { 260, 2050 }, { 420, 2350 }, { 600, 2620 } },
	{ { 1380, 1700 }, { 1180, 2060 }, { 860, 2380 }, { 600, 2620 } },
	-- The Waking Meadow. Straight to Old Moss's feet; from there past the farm and Firefly Hollow to the northern shore
	{ { 0, -30 }, { 0, -88 } },
	{ { 0, -72 }, { 92, -92 }, { 118, -190 }, { 128, -300 }, { 60, -470 }, { -30, -690 } },
	-- Little Yawn, and through it the path to the woodcutters and the one to the giants' table
	{ { 0, -80 }, { -58, -88 } },
	{ { -58, -88 }, { -100, -52 }, { -170, -96 } },
	{ { -170, -96 }, { -262, -200 }, { -252, -350 } },
	-- To the mine, to the ore and the stone hand, and to the landing stage at the lake
	{ { -18, 26 }, { -62, 28 } },
	{ { 250, 60 }, { 286, -70 }, { 320, -200 } },
	{ { 60, 330 }, { 150, 400 } },
	-- Up to the old keep
	{ { -330, 150 }, { -345, 194 } },
}

-- Flat ground for what stands on it: the middle, the height, and how far it is quite flat. The land blends in around it.
export type Pad = { X: number, Z: number, Y: number, Radius: number, Blend: number? }
RegionConfig.Pads = {
	{ X = 0, Z = 0, Y = 0, Radius = 175, Blend = 160 }, -- waking ring, the way down to the Deep
	{ X = -20, Z = -160, Y = 0, Radius = 120, Blend = 110 }, -- Old Moss and Little Yawn at his feet
} :: { Pad }

return RegionConfig
