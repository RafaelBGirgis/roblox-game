--!strict
-- Tuning for the kingdom's screens and for the camera while building. Pixels are layout pixels. What it does not hold
-- (taps, pinches, camera speeds) is still in UiConfig.
local GridConfig = require(script.Parent.GridConfig)

export type View = {
	Yaw: number, -- degrees around the body: 0 looks at its face, 180 at its back
	Pitch: number, -- degrees above the horizon
	YawLimit: number,
	PitchMin: number,
	PitchMax: number,
}

local function cave(yaw: number, pitch: number, limit: number?): View
	return { Yaw = yaw, Pitch = pitch, YawLimit = limit or 34, PitchMin = -10, PitchMax = 28 }
end

local function deck(yaw: number, pitch: number): View
	return { Yaw = yaw, Pitch = pitch, YawLimit = 75, PitchMin = 16, PitchMax = 80 }
end

-- A cavern is a floor on the hero's stage: looked at from the back over the front, as Shared/InsideCamera does, and
-- turned as far as a deck
local function cavern(id: GridConfig.GridId, view: View): View
	return if GridConfig.Grids[id].Kind == "Cavern"
		then { Yaw = 180, Pitch = 55, YawLimit = 75, PitchMin = 30, PitchMax = 80 }
		else view
end

local CityUiConfig = {
	Views = {
		Chest = cavern("Chest", cave(0, 3)),
		LeftShoulder = deck(-24, 62),
		RightShoulder = deck(24, 62),
		LeftArm = cavern("LeftArm", cave(0, 4)),
		RightArm = cavern("RightArm", cave(0, 4)),
		Back = deck(180, 46),
		-- Turned less far: over a seated golem's shin the camera would swing into the chest beside it
		LeftLeg = cavern("LeftLeg", cave(0, 6, 20)),
		RightLeg = cavern("RightLeg", cave(0, 6, 20)),
		Skull = cavern("Skull", cave(180, 3)),
		Crown = deck(0, 58),
	} :: { [GridConfig.GridId]: View },
	-- Which way a point of the body lies on the little golem
	GlanceSeconds = 2.6, -- "Show me" looks at a place in the world this long
	GlanceGlide = 0.7,
	GlanceBack = 9, -- body units behind the golem while it looks there
	GlanceUp = 5,

	-- A cave whose limb lies down opens upwards (a seated golem's shins). By the sine of how steeply its open side looks
	-- up or down: below LieFrom the camera goes around the body as for all others, from LieTo on around the cave itself
	LieFrom = 0.6, -- a seated golem's forearms stay below it and go with the body
	LieTo = 0.85,
	RefitDegrees = 4, -- a limb that has turned this far from where its cave was fitted to the screen is fitted anew
	LiePitch = 6, -- degrees at least that the camera then leans away from the body the limb hangs on: the chest is near
	LiePitchMost = 10, -- and at most, however the player turns the view: further out the floors are seen from below

	DeckFieldOfView = 30, -- degrees
	-- How much of a grid is in view at zoom 1. The camera zooms between UiConfig.CaveZoomMin and CaveZoomMax of that, which is
	-- not enough for cells to touch and for all of the chest: so there are two, and zooming out leads over.
	NearShare = 0.5,
	ShelfShare = 0.5, -- the same as NearShare, on terraces
	ShelfRamp = 2, -- cells on either side of a terrace's brink over which the view climbs to the next one
	WholeShare = 0.8,
	-- Opening a district: how wide its cells look, in layout pixels. On a deck the far ones are smaller than those in the
	-- middle, and all are seen aslant.
	NearZoomMost = 1.1, -- on big screens; where cells would be smaller than this makes them, all of the grid is shown
	CavePixels = 27,
	DeckPixels = 38,
	ShelfPixels = 30, -- on terraces, which are seen from lower down: more rows fit, and the far ones stay wide enough
	PanSpeed = 620, -- layout pixels a second, for held keys and at the edge of the picture
	EdgePixels = 30, -- so near the edge a finger that paints moves the view along
	EdgeSeconds = 0.22, -- after resting there this long
	FirstGrid = "LeftShoulder" :: GridConfig.GridId, -- what "Outside" opens first

	-- Strokes
	SendSeconds = 0.15, -- cells of one stroke are collected this long before they are sent
	BatchCells = 40, -- in one Paint remote; never more than SendConfig.PaintMostCells
	UndoStrokes = 20,
	-- Finding what keeps a building from the roads (Ui/CityGap): what a square costs on the way that is looked for. Rock
	-- to dig and free ground to lay a road on count the same; a way through water or a wall is taken only to save a long one
	Gap = { Rock = 1, Ground = 1, Painted = 4 },
	Brushes = { 1, 2, 3 }, -- cells across; after them comes the box
	StuckSigns = 40, -- marked rock that nobody can get to wears a sign: on so many cells at most, spread over all of them
	StuckSignPixels = 15,

	-- The first minutes
	LearnCells = 40, -- dug since birth; until then the way inside and the digging are explained
	ArriveSeconds = 1.6, -- the new golem is seen from outside this long before the camera goes in
	ArriveWithin = 40, -- after joining; later the player has found something else to do
	HintRestSeconds = 5, -- without a stroke before the hint shows again

	-- The key on the golem's chest
	ChestPixels = 58,
	ChestFacing = 0.35, -- how far the camera must stand before the chest once the player knows the way
	PaintCalls = 14, -- where RemoteConfig says nothing else
	PaintWindow = 2,

	-- Things that show up only when they are useful, by how many people have ever lived here
	WaterFrom = 8,
	WallFrom = 32,
	BattleFrom = 8,
	DeepFrom = 18,
	AllGoodsFrom = 8, -- before, the bar holds only water, wood and food
	CastleFrom = 90,
	LockedShown = 2, -- cards that can't be built yet, for each group
	PlanFrom = 12, -- the Plan key, and rows of homes and small things
	CheckFrom = 10, -- the Check key

	-- City planning
	CoverEvery = 0.1, -- seconds between two looks at what a place reaches (KingdomSim.Cover and Around)
	ProblemsShown = 3, -- keys in the line of check mode
	PlanProgress = 0.02, -- how far along the picture draws a plan: a pale site
	HomesLit = 40, -- homes that light up for a service at most

	-- Goods
	LowShare = 0.1, -- of the limit
	EmptyMinutes = 2.5, -- a stock that will be gone this soon is short
	FlatRate = 0.25, -- per minute; less than this is standing still
	-- Warnings
	WarnEvery = 45, -- seconds before the same warning may come back after it went away
	WarnShow = 25, -- it has been read by then, and rests for WarnEvery although nothing changed
	WarnHold = 5, -- and how long it stays at least
	WarnCutOff = 1, -- this many buildings without a road are worth a word

	-- The building card
	RangeDots = 90, -- cells drawn for the range of a service
}

table.freeze(CityUiConfig.Views)
return table.freeze(CityUiConfig)
