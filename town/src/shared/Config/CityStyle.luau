--!strict
-- The paint box of the kingdom (client/City/Models). Models name a colour, never a number, so the whole kingdom can be
-- tuned here: warm plaster and honey wood, soft stone with moss on it, and roofs like berries and mushroom caps.
local rgb = Color3.fromRGB

local Colors: { [string]: Color3 } = {
	-- Walls
	Plaster = rgb(255, 238, 208),
	PlasterWarm = rgb(250, 218, 172),
	PlasterRose = rgb(248, 206, 184),
	PlasterMint = rgb(214, 232, 200),
	Stone = rgb(184, 168, 138),
	StoneLight = rgb(214, 198, 164),
	StoneDark = rgb(142, 126, 100),
	StoneShade = rgb(108, 93, 72),
	Brick = rgb(206, 118, 86),
	BrickDark = rgb(166, 86, 68),
	Sand = rgb(236, 210, 158),
	Marble = rgb(250, 244, 232),
	-- Timber
	Beam = rgb(134, 86, 58),
	BeamDark = rgb(96, 62, 48),
	Wood = rgb(176, 120, 74),
	WoodLight = rgb(218, 168, 110),
	Bark = rgb(120, 84, 66),
	-- Roofs
	RoofRed = rgb(222, 92, 68),
	RoofRedDark = rgb(182, 66, 58),
	RoofOrange = rgb(240, 144, 70),
	RoofOrangeDark = rgb(204, 108, 54),
	RoofBlue = rgb(74, 128, 184),
	RoofBlueDark = rgb(54, 96, 150),
	RoofTeal = rgb(52, 158, 154),
	RoofTealDark = rgb(38, 122, 124),
	RoofPlum = rgb(150, 96, 160),
	RoofPlumDark = rgb(116, 72, 130),
	RoofGreen = rgb(112, 168, 100),
	RoofGreenDark = rgb(82, 134, 80),
	Thatch = rgb(238, 196, 104),
	ThatchDark = rgb(206, 158, 78),
	-- Green things and ground
	Grass = rgb(139, 201, 68),
	GrassLight = rgb(172, 220, 106),
	Moss = rgb(100, 171, 47),
	MossDark = rgb(77, 143, 38),
	Leaf = rgb(100, 171, 47),
	LeafLight = rgb(139, 201, 68),
	LeafDark = rgb(77, 143, 38),
	Soil = rgb(126, 86, 64),
	SoilDark = rgb(92, 62, 52),
	Path = rgb(236, 210, 156),
	Straw = rgb(250, 208, 96),
	-- Water
	Water = rgb(92, 190, 226),
	WaterDeep = rgb(58, 146, 200),
	Foam = rgb(228, 248, 252),
	-- Metal and precious things
	Iron = rgb(112, 118, 132),
	IronDark = rgb(76, 80, 94),
	Coal = rgb(58, 54, 64),
	Ore = rgb(228, 142, 62),
	Copper = rgb(216, 132, 84),
	Gold = rgb(255, 200, 66),
	Gem = rgb(196, 112, 255),
	GemTeal = rgb(92, 232, 206),
	Crystal = rgb(150, 226, 246),
	-- Bright bits
	Red = rgb(232, 82, 72),
	Yellow = rgb(255, 206, 84),
	Blue = rgb(74, 144, 226),
	Pink = rgb(255, 158, 178),
	Purple = rgb(168, 120, 214),
	Coral = rgb(255, 126, 108),
	White = rgb(255, 252, 244),
	Dark = rgb(62, 46, 50),
	-- Food
	Bread = rgb(222, 150, 78),
	Mushroom = rgb(226, 92, 76),
	MushroomStem = rgb(240, 228, 206),
	Pumpkin = rgb(255, 146, 54),
	-- People and animals
	Skin = rgb(255, 219, 186),
	Wool = rgb(250, 244, 232),
	-- Light. Window is glass by day; the renderer lights parts with the attribute "Window" with WindowNight.
	Window = rgb(142, 202, 224),
	WindowNight = rgb(255, 112, 40),
	WindowCave = rgb(176, 118, 52), -- where it is always night, a whole town of them side by side
	Glow = rgb(255, 190, 92),
	GlowTeal = rgb(96, 236, 208),
	GlowHot = rgb(255, 116, 44),
}

local CityStyle = {
	Colors = Colors,
	-- Colours that are more than smooth plastic
	Materials = {
		Glow = Enum.Material.Neon,
		GlowTeal = Enum.Material.Neon,
		GlowHot = Enum.Material.Neon,
	} :: { [string]: Enum.Material },
	Transparency = {} :: { [string]: number },
	-- A roof colour and its darker brother, for Ctx:Pick
	Roofs = {
		{ "RoofRed", "RoofRedDark" },
		{ "RoofOrange", "RoofOrangeDark" },
		{ "RoofBlue", "RoofBlueDark" },
		{ "RoofTeal", "RoofTealDark" },
		{ "RoofPlum", "RoofPlumDark" },
		{ "RoofGreen", "RoofGreenDark" },
	},
	Walls = { "Plaster", "PlasterWarm", "PlasterRose", "PlasterMint" },
	Flowers = { "Pink", "Yellow", "White", "Purple", "Red" },
	-- The kingdom's own flag
	Flag = "Red",
	FlagSecond = "Yellow",
	Shadows = { Full = 2, Simple = 1, Block = 1 }, -- how many parts of a model cast one
	CaveDepth = 3, -- cells; a model in a cave is never deeper
}

return table.freeze(CityStyle)
