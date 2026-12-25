--!strict
-- How the ten grids of the golem look, and how much of a kingdom is drawn (client/City). Lengths are body units.
local rgb = Color3.fromRGB

export type QualityName = "High" | "Medium" | "Low"

local LandStyle = {
	-- Heights over a deck's ground
	GrassThick = 0.05,
	-- A river is shallow: the golem's own stones lie in the meadow under a deck (GolemShape: the moss mats of head and
	-- shoulders 0.01 under the ground, Slate's snow 0.008), and water below them would be hidden by them
	-- (tests/preview/city_smoke checks every kind of golem)
	WaterTop = -0.005,
	BaseTop = -0.042, -- the ledge under the grass
	-- The sand along a shore lies in the water's own cells: its width at levels of detail 3 and 4, at level 2, and beside
	-- water one cell wide, where it has to leave most of the cell to the water
	BankTop = -0.002,
	BankWide = 0.012,
	BankWideFar = 0.014,
	BankNarrow = 0.006,
	Shallows = { 0.007, 0.011 }, -- lighter water beside a bank, close up: how wide
	ShallowsNarrow = 0.004,
	CornerCut = 3, -- cells a shore's corner may be cut off by; never more than leaves a narrow stream open
	RoadTop = 0.009,
	BridgeTop = 0.02,

	Colors = {
		Water = rgb(58, 158, 214),
		Shallow = rgb(126, 214, 236),
		Foam = rgb(234, 250, 253),
		Sand = rgb(238, 214, 160),
		Bed = rgb(96, 140, 92),
		-- Trodden earth at first, laid stone once Guildfolk live here
		Road = rgb(226, 194, 138),
		RoadEdge = rgb(186, 146, 98),
		Paved = rgb(214, 206, 196),
		PavedEdge = rgb(150, 142, 140),
		Wall = rgb(214, 204, 190),
		WallDark = rgb(168, 158, 152),
		WallTop = rgb(236, 228, 214),
		TowerRoof = rgb(70, 96, 170),
		TowerTip = rgb(255, 206, 92),
		Hole = rgb(40, 30, 38),
		CaveFloor = rgb(206, 150, 94), -- trodden earth inside
		Plank = rgb(224, 172, 104), -- floors that people have built
		Beam = rgb(128, 82, 50),
		Chalk = rgb(246, 244, 232), -- around what is to be dug
		Rubble = rgb(150, 132, 116),
		Good = rgb(112, 226, 122), -- a building that may stand here
		Bad = rgb(255, 92, 84),
	},
	PavedTier = 3,

	-- The caves. Depths along Z from the middle of the rooms, the viewer is on the minus side.
	Rock = {
		Face = -0.2, -- of the rock at the bottom; it leans back by Lean up to the top
		Lean = 0.03,
		Wall = 0.1, -- behind the rooms
		Glow = rgb(150, 100, 66), -- the colour of that wall
		HeartWall = rgb(190, 120, 60), -- and of the one behind the heart
		Dark = 0.2, -- how much darker than its outside the golem is within
		Band = 10, -- rows of one layer
		ArchAlong = 2.5, -- cells of a vault's corner at most
		ArchUp = 1.8,
	},
	MarkParts = { High = 48, Medium = 28, Low = 14 } :: { [QualityName]: number },

	Hills = {
		Sample = 0.5, -- cells between two looks at the ground under a road
		Close = 0.005, -- how far a straight piece may be off it
		Foot = 1.04, -- the darker ground round a hill, times the hill
		FootHigh = 0.91,
		RockFoot = 1.05, -- the same for the rock round a rocky hill
		RockFootHigh = 0.9,
		RockShade = 0.55, -- of the darker rock in it, so that it is no road
		-- Crags on the side of a rocky hill, where nothing is built or painted: how many round it by level of detail (3, 4),
		-- how far from its middle (of 1) each may lie, and their size
		Crags = { 9, 16 },
		CragFar = { 0.96, 0.85, 0.72 },
		CragSize = { 0.036, 0.058 },
		Top = 0.93, -- the lighter ground on top, times the hill
		TopOver = 0.003,
		Steep = 0.022, -- a slope from cell to cell from which rock shows
		StandColor = rgb(176, 166, 150), -- the base under a building on a slope
		EdgeEvery = 0.2,
		EdgeCoarse = { 2.6, 1.35, 1 }, -- times that at level 2, 3, 4
		EdgeOut = { 0.02, 0.1 }, -- how far the meadow hangs over a deck's edge
	},
	-- The terraced mountains of shoulders and crown (GridConfig.Mountains). Lengths in body units unless cells are named.
	Mountain = {
		WaterLift = 0.009, -- water, banks and falls lie this much higher than on a flat deck: over the terrace, not in it
		Darker = 0.05, -- each step below the summit: this much towards moss
		Shade = 0.1, -- and every other step this much more, so that the steps can be told apart
		Far = { 0.66, 0.8 }, -- at level 0 a terrace is a dome: where on it (of 1) the next one begins, and the summit ends
		Chunk = 5, -- cells of a riser that are dressed as one
		-- Share of them where a grass bank slants down, as long as nothing is built at its foot (level 2, 3, 4)
		Banks = { 0.18, 0.5, 0.7 },
		BankDeep = { 0.55, 0.85 }, -- cells
		BankFar = { 0.9, 1.3 }, -- where the second row from the riser is free as well
		BankHigh = { 0.8, 1 }, -- of the step
		Crags = { 0, 0.05, 0.07 }, -- share of them with an outcrop of rock instead (level 2, 3, 4)
		CragSize = { 0.05, 0.085 },
		RockMoss = 0.25, -- how mossy the rock is
		Lips = { 0.85, 0.75 }, -- dice over this: meadow rolls over the brim of a bank (level 3, level 4)
		LipOut = 0.014,
		Notch = { 0.55, 0.95 }, -- how high (of the step) the meadow is that cuts off a corner
		Notches = { 0, 3, 2 }, -- every so many corners have one (level 2, 3, 4; 0 is none)
		Grove = 7, -- cells: trees stand in groups about this far apart
		GroveFrom = 0.55, -- dice of a group's place over this: trees
		GroveTree = 0.5, -- and of a spot in it
		Open = { 9, 3 }, -- at level 1 and 2 a step is a few slabs, round ones at level 1: so many of its cells may stay a step too low
		SlabOver = 8, -- and a round one at level 1 reaches over fewer lower cells than this
		-- A road over the steps is one slant, as long as nobody on it would wade deeper in it than this (levels 1 to 4). The
		-- people climb a step within CityPeopleConfig.StairRun and walk level to the next, so close up there is a slope for
		-- each step. At level 1 the deck is far away and nobody can be told apart
		RoadOver = { 0.085, 0.02, 0.02, 0.02 },
		RoadPoke = 0.016, -- how far a brim may stand out of such a slant at level 1
		RoadRun = 0.6, -- cells from a riser to the foot of a road's slope
		Fall = 0.86, -- of a cell: how wide water falls from terrace to terrace
		FallRun = 0.4, -- of a cell: how far out it lands
		-- A stream that falls over two steps or more runs in slanting sheets over their brims: level stretches between them may
		-- be this many cells long, and the sheet this high over the ground
		ChuteFlat = 2,
		ChuteOver = 0.045,
		ChutePoke = 0.005,
		ChuteThick = 0.07,
		-- At level 0 water and walls are long straight pieces: shorter ones than so many cells are left out, and the ground may
		-- stand out so far
		AfarCells = 5,
		AfarPoke = 0.1,
		BankTall = 0.016, -- the sand along water: a lip on the brim of a terrace, and how far it hangs over
		BankOut = 0.0015,
		-- Under a building that stands across a step the terrace reaches out, as wide as this share of its outermost cells
		StandFit = 0.95,
		StandBank = { 0.8, 0.95 }, -- grass that runs down from it: how high (of the base) and how far out (cells)
		Course = rgb(190, 182, 160), -- or a course of stone round its brim: as wide as this, how high, how far below it
		CourseFit = 1.01,
		CourseHigh = 0.014,
		CourseUnder = 0.008,
	},
	Wall = { Width = 0.7, Height = 1.7, Tower = 1.7, TowerHeight = 2.8 }, -- cells
	FallLength = 0.5, -- of water over the rim
	-- The ladder down from a terrace, which the people climb as well (Walks). Its top is just past the ledge of the land
	-- (DeckLand), its foot in the second row below: no further, or it stands in whatever is built beside the road.
	LadderOut = 0.075, -- from the middle of a terrace's last cell to the top of the ladder
	LadderLean = 0.017, -- its foot stands this much further out
	Reeds = 0.9, -- of 1: a dice over this grows something
	TreeFrom = 0.72,
	RockFrom = 0.4, -- on a steep slope
	MeadowFrom = 0.58,

	-- Parts of one golem, land and buildings together. The people have their own share on top (150, 70, 40).
	Parts = { High = 1350, Medium = 630, Low = 340 } :: { [QualityName]: number },
	-- Every other golem, people included
	OtherParts = { High = 250, Medium = 120, Low = 60 } :: { [QualityName]: number },
	Rest = 0.03, -- of the parts, kept free for painting
	OtherLandShare = 0.45,
	LandShare = 0.42, -- of the parts, at most, as long as there is something built
	-- Levels of the land (Kit.Level; 0 is less than that): where the camera works, and everywhere else
	LandFocus = { High = 4, Medium = 3, Low = 2 } :: { [QualityName]: number },
	LandRest = { High = 3, Medium = 2, Low = 1 } :: { [QualityName]: number },
	BuiltPerFrame = { High = 110, Medium = 80, Low = 60 } :: { [QualityName]: number }, -- parts
	Lights = { High = 6, Medium = 3, Low = 0 } :: { [QualityName]: number },
	Spins = { High = 40, Medium = 16, Low = 6 } :: { [QualityName]: number }, -- moving bits at most

	ShadowFrom = 0.0007, -- cubic body units: smaller bits of land cast no shadow
	BuildCost = 3, -- every model counts as so many parts more than it has
	PlanCost = 40, -- sharing out the parts anew
	SketchCost = 45, -- a slice of thinking about land counts as so many parts of BuiltPerFrame
	WakeCost = 0.35, -- and so does each part of a building that comes back into sight

	-- When a grid can be seen. Degrees between the way a cave opens and the eye.
	CaveWide = 78,
	BackWide = 126, -- further round to the front than this the body hides the terraces
	Slack = 5,
	FrameSlack = 0.12, -- of a view's half width: a grid just outside the picture stays
	HideSeconds = 0.8, -- out of the picture this long before it goes
	CaveWithin = 520, -- studs from the camera, of the chest
	LimbWithin = 110, -- the limbs open when one is this near
	LimbWithinOther = { High = 60, Medium = 0, Low = 0 } :: { [QualityName]: number },
	OtherFar = 200, -- from here on another golem gets half
	DoorShut = 6,
	DoorSeconds = 1,
	RedrawSeconds = 0.1, -- land being painted is drawn at most this often
}

return table.freeze(LandStyle)
