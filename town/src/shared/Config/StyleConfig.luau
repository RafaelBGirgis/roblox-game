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
		Grass = rgb(134, 200, 88),
		GrassLight = rgb(170, 220, 104),
		Moss = rgb(82, 154, 80),
		MossDark = rgb(56, 118, 74),
		Earth = rgb(166, 112, 74),
		EarthDark = rgb(126, 82, 62),
		Rock = rgb(164, 154, 146),
		RockDark = rgb(124, 114, 114),
		Path = rgb(236, 210, 156),
		Wood = rgb(170, 116, 72),
		WoodLight = rgb(212, 160, 104),
		Water = rgb(92, 190, 226),
		Foam = rgb(228, 248, 252),
		Leaf = rgb(98, 176, 82),
		LeafLight = rgb(142, 204, 88),
		Blossom = rgb(255, 170, 190),
		Flowers = { rgb(255, 122, 132), rgb(255, 214, 86), rgb(255, 255, 255), rgb(188, 140, 238) },
	},
	Stone = rgb(196, 188, 178),
	StoneDark = rgb(146, 138, 134),
	Iron = rgb(104, 110, 124),
	Dark = rgb(58, 44, 48),
	Straw = rgb(250, 208, 96),
	Snow = rgb(246, 250, 255),
	Ice = rgb(142, 220, 246),
	Char = rgb(92, 82, 82), -- what damage fades colours towards

	WindowDay = rgb(150, 206, 226),
	WindowNight = rgb(255, 112, 40), -- redder than it looks: Neon and the blue night tint pull it to gold
	WindowBroken = rgb(62, 56, 66),

	Lamp = {
		Color = rgb(255, 184, 96),
		Brightness = 1.6,
		RangeUnits = 1.5, -- of a point light
		MaxPerTown = 6, -- point lights, on the player's own town only
		SwitchSeconds = 5, -- windows come on one house at a time over this long
	},

	-- Condition of a building, by health. Below TownConfig.BrokenBelow it is a ruin.
	DamagedBelow = 0.8,
	BuildStages = 6, -- how many times a building under construction changes its look

	-- Level of detail of other players' towns, by distance in studs from the camera. A body at scale 4 is ~21 studs tall.
	Detail = {
		FullWithin = 85,
		SimpleWithin = 200, -- beyond this only blocks
		Slack = 0.1, -- share of the distance to move back before changing again
		CheckSeconds = 0.3,
		PartsPerFrame = 160, -- building parts created per frame, so that a big town never freezes a phone
	},

	FloodDepthUnits = 0.1, -- water over the ground at Flood = 1
	MillTurnsPerSecond = 0.12, -- at rest; the body's speed adds to it
	MillTurnsPerSpeed = 0.012, -- extra turns per second for each stud per second of the body's speed
	MovingBitsWithin = 160, -- studs from the camera in which sails turn and boats bob

	People = {
		PerVisible = 2, -- population per figure drawn
		MaxMine = 24,
		MaxNear = 6, -- on other towns at full detail
		HeightUnits = 0.15,
		WalkUnits = 0.13, -- speed, units per second
		PanicSpeedup = 3.4,
		PanicSeconds = 3,
		WaveSeconds = 4,
		RestSeconds = 3, -- the body is still this long before the dancing starts
		StillSpeed = 1.5, -- studs per second that still count as still
		NearRate = 45, -- moves per second when the camera is close
		FarRate = 12,
		NearWithin = 70,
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
