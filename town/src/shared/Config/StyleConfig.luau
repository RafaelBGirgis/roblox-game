--!strict
-- How the town looks: colours, how much is drawn at which distance, and how the tiny people move.
-- Lengths marked "units" are body units (see DistrictConfig); the renderer multiplies them by the body's scale.
local Types = require(script.Parent.Parent.Types)

export type Palette = {
	Roofs: { Color3 }, -- a building picks one by its id, so streets are not all one colour
	Wall: Color3,
	Trim: Color3, -- timber, frames, doors
	Accent: Color3, -- banners, cushions, sails
}

export type Quality = {
	Level: number,
	Near: { number },
	PartsPerFrame: number,
	People: number,
	PeopleNear: number,
	PeopleRate: number,
	MotionRate: number,
	Lights: number,
	Confetti: number,
}

-- How a festival looks. Shapes that hang on the strings: see client/Town/Festive.
export type Festival = {
	Colors: { Color3 },
	Hang: "Flag" | "Pennant" | "Lantern" | "Drop" | "Snowball",
	Moves: "Sway" | "Splash" | "Lift" | "Jump" | "Wave" | "Ring", -- how the people dance
	Confetti: { Color3 },
	Rises: boolean, -- confetti floats up instead of down
}

local rgb = Color3.fromRGB

local Cultures: { [Types.CultureId]: Palette } = {
	Sun = {
		Roofs = { rgb(247, 176, 52), rgb(238, 140, 48), rgb(250, 204, 92) },
		Wall = rgb(255, 240, 208),
		Trim = rgb(150, 92, 56),
		Accent = rgb(232, 84, 62),
	},
	Rain = {
		Roofs = { rgb(62, 116, 178), rgb(84, 146, 200), rgb(58, 92, 148) },
		Wall = rgb(232, 238, 236),
		Trim = rgb(104, 84, 80),
		Accent = rgb(248, 200, 84),
	},
	Sea = {
		Roofs = { rgb(38, 164, 164), rgb(242, 122, 104), rgb(60, 190, 176) },
		Wall = rgb(252, 246, 232),
		Trim = rgb(128, 98, 78),
		Accent = rgb(255, 146, 118),
	},
	Peak = {
		Roofs = { rgb(116, 124, 182), rgb(146, 168, 210), rgb(94, 98, 152) },
		Wall = rgb(236, 230, 224),
		Trim = rgb(92, 72, 70),
		Accent = rgb(222, 82, 92),
	},
	Wind = {
		Roofs = { rgb(126, 190, 118), rgb(240, 150, 166), rgb(92, 166, 134) },
		Wall = rgb(252, 244, 224),
		Trim = rgb(142, 102, 72),
		Accent = rgb(255, 214, 96),
	},
	Rest = {
		Roofs = { rgb(156, 98, 172), rgb(190, 124, 184), rgb(118, 84, 156) },
		Wall = rgb(250, 236, 226),
		Trim = rgb(112, 78, 86),
		Accent = rgb(255, 186, 108),
	},
}

local StyleConfig = {
	Cultures = Cultures,
	-- Before a town has a culture of its own
	Young = {
		Roofs = { rgb(222, 98, 70), rgb(236, 134, 74), rgb(198, 78, 72) },
		Wall = rgb(255, 239, 212),
		Trim = rgb(134, 86, 58),
		Accent = rgb(255, 202, 84),
	} :: Palette,

	Land = {
		Grass = rgb(139, 201, 68),
		GrassLight = rgb(170, 220, 104),
		Moss = rgb(100, 171, 47),
		MossDark = rgb(77, 143, 38),
		Earth = rgb(166, 112, 74),
		EarthDark = rgb(126, 82, 62),
		Rock = rgb(184, 168, 138),
		RockDark = rgb(142, 126, 100),
		Path = rgb(236, 210, 156),
		Wood = rgb(170, 116, 72),
		WoodLight = rgb(212, 160, 104),
		Water = rgb(92, 190, 226),
		Foam = rgb(228, 248, 252),
		Leaf = rgb(100, 171, 47),
		LeafLight = rgb(139, 201, 68),
		Blossom = rgb(255, 170, 190),
		Flowers = { rgb(255, 122, 132), rgb(255, 214, 86), rgb(255, 255, 255), rgb(188, 140, 238) },
	},
	-- The caves in the golem (client/Town/CaveRock). Their rock is his own stone, see GolemConfig.
	Cave = {
		Warm = rgb(140, 100, 80), -- deep layers lean towards this
		Night = rgb(34, 22, 34), -- the back of the caves
		Soil = rgb(112, 84, 64), -- trodden ground
		Dust = rgb(214, 200, 184),
		Root = rgb(140, 104, 76),
		Stem = rgb(236, 226, 204),
		Shine = rgb(92, 232, 206), -- mushrooms
		Treasure = {
			Ore = rgb(255, 164, 24),
			Spring = rgb(80, 184, 255),
			Timber = rgb(196, 134, 82),
			Crystal = rgb(196, 112, 255),
			Fossil = rgb(250, 238, 208),
		},
		RedrawSeconds = 0.14, -- while somebody digs, the rock is drawn at most this often
		GuessSeconds = 1.5, -- how long digging that the server has not confirmed yet is shown
		Lights = 3, -- of Quality.Lights go to lamps inside
		DripEvery = { 1.2, 4 }, -- seconds between drops from the ceiling
		Crumble = {
			Chips = { 0, 4, 6, 9 }, -- per cell, by level of detail
			Cells = 8, -- with chips at once; the rest just goes
			Most = 90,
			PoolMost = 260, -- together with a fight's
			Seconds = 0.75,
			Fall = 34, -- cells per second, per second
		},
	},
	Stone = rgb(196, 188, 178),
	StoneDark = rgb(146, 138, 134),
	Iron = rgb(104, 110, 124),
	Dark = rgb(58, 44, 48),
	Straw = rgb(250, 208, 96),
	Snow = rgb(246, 250, 255),
	Ice = rgb(142, 220, 246),
	Char = rgb(84, 74, 76), -- what damage fades colours towards
	Plank = rgb(248, 214, 150), -- nailed across a damaged front
	Smoke = rgb(66, 60, 68), -- over a ruin

	WindowDay = rgb(150, 206, 226),
	WindowNight = rgb(255, 112, 40), -- redder than it looks: Neon and the blue night tint pull it to gold
	WindowBroken = rgb(62, 56, 66),

	Lamp = {
		Color = rgb(255, 184, 96),
		Brightness = 0.4, -- several lamps overlap in a cave
		RangeUnits = 1.5, -- of a point light
		-- On the stage inside the golem, where a cell is 6 studs: a pool of light around the house, not a whole cavern
		CaveRange = 24, -- studs, at most
		CaveBrightness = 0.3,
		SwitchSeconds = 5, -- windows come on one house at a time over this long
	},

	-- Condition of a building, by health. Below TownConfig.BrokenBelow it is a ruin.
	DamagedBelow = 0.8,
	BuildStages = 6, -- how many times a building under construction changes its look

	MostLean = 8, -- degrees a damaged building leans further as its health runs out
	-- A building that was just finished springs into place: how much smaller it starts, how fast it swings (radians a
	-- second) and calms down, how many do so at once, and up to how many parts
	Pop = { Seconds = 0.55, Size = 0.42, Speed = 19, Calms = 7.5, Most = 5, MostParts = 60 },
	HitFrom = 0.025, -- health lost at once that makes a building shake

	-- Quality of the picture. `Level` is what the own town is drawn at (4 = everything, 3 = medium, 2 = low); `Near`
	-- gives the levels of other towns by how near they are, nearest first; the rest are blocks (1). A full town is about
	-- 760, 420, 200 and 110 parts at levels 4 to 1 without its people and caves (these add 210, 95, 55 and 15 of rock), so eight full giants in a fight come to about
	-- 2500, 1450 and 1100 parts.
	Quality = {
		High = {
			Level = 4,
			Near = { 3, 3, 2, 2 },
			PartsPerFrame = 160, -- parts created per frame, so that a big town never freezes the screen
			People = 24, -- figures on the own town, residents included
			PeopleNear = 6, -- on others at level 3 and up
			PeopleRate = 45, -- moves per second when the camera is close
			MotionRate = 60, -- sails, boats, clouds
			Lights = 6, -- point lights
			Confetti = 12, -- per second and district
		},
		Medium = {
			Level = 3,
			Near = { 2, 2 },
			PartsPerFrame = 70,
			People = 15,
			PeopleNear = 0,
			PeopleRate = 30,
			MotionRate = 30,
			Lights = 3,
			Confetti = 7,
		},
		Low = {
			Level = 2,
			Near = { 2 },
			PartsPerFrame = 40,
			People = 8,
			PeopleNear = 0,
			PeopleRate = 18,
			MotionRate = 15,
			Lights = 0,
			Confetti = 3,
		},
	} :: { [string]: Quality },
	-- How "Auto" picks one of them
	AutoQuality = {
		LowerBelow = 42, -- frames per second
		LowerSeconds = 4, -- it has to last this long
		RaiseAbove = 55,
		RaiseSeconds = 25,
		RaisePatience = 3, -- each raise that did not last makes the next one wait this many times longer
		SettleSeconds = 4, -- not measured after a change, while the town is redrawn
	},

	-- When the caves in the chest and the terraces on the back are drawn at all (client/Town/Sight). Degrees around
	-- the body from straight in front, and up from the middle of the chest.
	Sight = {
		ChestWide = 80,
		ChestRise = 62,
		Back = 54, -- from further in front than this, shoulders and arms hide the back
		BackRise = 58,
		Slack = 5,
		DoorShut = 6, -- of 100; the doors count as shut below this
		DoorSeconds = 1, -- shutting doors are given this long before the inside goes away
		ChestWithin = 260, -- studs from the camera
	},

	-- Level of detail of other players' towns, by distance in studs from the camera. A body at scale 4 is ~21 studs tall.
	Detail = {
		MediumWithin = 85, -- level 3 and up
		SimpleWithin = 200, -- level 2; beyond this only blocks
		Slack = 0.2, -- share of the distance to move back, or to be nearer than another giant, before changing again
		HoldSeconds = 2.5, -- a town keeps its level at least this long, however the giants dance around
		CheckSeconds = 0.3,
	},

	Festivals = {
		QuietFeast = {
			Colors = { rgb(255, 206, 84), rgb(255, 255, 255), rgb(240, 116, 74) },
			Hang = "Flag",
			Moves = "Sway",
			Confetti = { rgb(255, 214, 96), rgb(255, 250, 230) },
			Rises = false,
		},
		RainDance = {
			Colors = { rgb(70, 150, 226), rgb(150, 220, 246), rgb(252, 206, 84) },
			Hang = "Drop",
			Moves = "Splash",
			Confetti = { rgb(110, 190, 245), rgb(220, 244, 255) },
			Rises = false,
		},
		LanternNight = {
			Colors = { rgb(255, 170, 74), rgb(255, 116, 92), rgb(255, 214, 120) },
			Hang = "Lantern",
			Moves = "Lift",
			Confetti = { rgb(255, 190, 96), rgb(255, 230, 160) },
			Rises = true,
		},
		SnowDay = {
			Colors = { rgb(250, 252, 255), rgb(150, 206, 246), rgb(232, 82, 92) },
			Hang = "Snowball",
			Moves = "Jump",
			Confetti = { rgb(255, 255, 255), rgb(214, 236, 255) },
			Rises = false,
		},
		Regatta = {
			Colors = { rgb(38, 170, 176), rgb(255, 255, 255), rgb(255, 122, 104) },
			Hang = "Pennant",
			Moves = "Wave",
			Confetti = { rgb(120, 226, 226), rgb(255, 160, 140), rgb(255, 255, 255) },
			Rises = false,
		},
		TwoTowns = {
			Colors = { rgb(240, 92, 140), rgb(255, 208, 84), rgb(122, 104, 222) },
			Hang = "Lantern",
			Moves = "Ring",
			Confetti = { rgb(255, 120, 160), rgb(255, 214, 96), rgb(150, 136, 246), rgb(120, 214, 160) },
			Rises = false,
		},
		HearthNight = {
			Colors = { rgb(214, 74, 58), rgb(255, 196, 92), rgb(246, 240, 226) },
			Hang = "Lantern",
			Moves = "Sway",
			Confetti = { rgb(255, 170, 84), rgb(255, 236, 190) },
			Rises = true,
		},
	} :: { [string]: Festival },

	FloodDepthUnits = 0.1, -- water over the ground at Flood = 1
	FloodInside = 3, -- times deeper in the caves: it all runs down to the lowest ground
	MillTurnsPerSecond = 0.12, -- at rest; the body's speed adds to it
	MillTurnsPerSpeed = 0.012, -- extra turns per second for each stud per second of the body's speed
	MovingBitsWithin = 160, -- studs from the camera in which sails turn and boats bob

	People = {
		ResidentsLow = 12, -- of them on the own town at the lowest quality
		PerVisible = 2, -- population per figure drawn
		HeightUnits = 0.15,
		WalkUnits = 0.13, -- speed, units per second
		PanicSpeedup = 3.4,
		PanicSeconds = 3,
		WaveSeconds = 4,
		RestSeconds = 3, -- the body is still this long before the dancing starts
		StillSpeed = 1.5, -- studs per second that still count as still
		FarRate = 12, -- moves per second when the camera is far away
		NearWithin = 70,
		ResidentSize = 1.3, -- residents are bigger than the rest, to be known by their hats
		NameWithinUnits = 13, -- body units from the camera in which a resident's name shows
		HeartVisits = 0.35, -- share of the errands in the chest that lead to the heart
		Dancers = 9, -- people around each Town Square
		Shirts = {
			rgb(238, 92, 84),
			rgb(74, 144, 226),
			rgb(255, 204, 72),
			rgb(120, 200, 120),
			rgb(240, 140, 190),
			rgb(150, 110, 210),
			rgb(255, 150, 70),
		},
		Skins = { rgb(255, 219, 186), rgb(234, 186, 142), rgb(190, 132, 92), rgb(128, 86, 62), rgb(248, 204, 160) },
		Hats = { rgb(92, 62, 48), rgb(58, 46, 50), rgb(226, 168, 84), rgb(214, 84, 66), rgb(246, 240, 226) },
	},
}

return table.freeze(StyleConfig)
