--!strict
-- Tuning for the kingdom's screens and for the camera while building. Pixels are layout pixels. What it does not hold
-- (taps, pinches, camera speeds) is still in UiConfig.
local GridConfig = require(script.Parent.GridConfig)
local ShelfData = require(script.Parent.ShelfData)

export type View = {
	Yaw: number, -- degrees around the body: 0 looks at its face, 180 at its back
	Pitch: number, -- degrees above the horizon
	YawLimit: number,
	PitchMin: number,
	PitchMax: number,
}

export type Box = { Low: Vector3, High: Vector3 }

local function cave(yaw: number, pitch: number, limit: number?): View
	return { Yaw = yaw, Pitch = pitch, YawLimit = limit or 34, PitchMin = -10, PitchMax = 28 }
end

local function deck(yaw: number, pitch: number): View
	return { Yaw = yaw, Pitch = pitch, YawLimit = 75, PitchMin = 16, PitchMax = 80 }
end

-- A cavern is a floor on the hero's stage: looked at from the back over the front, as Shared/InsideCamera does, and
-- turned as far as a deck
local function cavern(id: GridConfig.GridId, view: View): View
	return if GridConfig.Grids[id].Kind == "Cavern" or GridConfig.Grids[id].Kind == "Storey"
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
	LieFrom = 0.6, -- a seated golem's forearms stay below it: the camera goes around the body, and leans with them
	LieTo = 0.85,
	RefitDegrees = 4, -- a limb that has turned this far from where its cave was fitted to the screen is fitted anew
	LiePitch = 6, -- degrees at least that the camera then leans away from the body the limb hangs on: the chest is near
	LiePitchMost = 10, -- and at most, however the player turns the view: further out the floors are seen from below

	-- How the camera leans with a limb that is propped up (ViewMath.Lean); body units and degrees
	-- FitShare: of the turn to the side, when the cave is fitted to the screen; its near end may then stick out a little
	Lean = { FitShare = 0.75, Least = 0.35, Out = 24, OutFrom = 0.7, OutMost = 20, Whole = 28 },
	-- From one district to another the camera swings around the body; from further away than this, in body units, it cuts
	SwingSeconds = 0.9,
	SwingMost = 30,
	SwingClear = 1.4, -- body units further out, halfway on a swing to the other side

	DeckFieldOfView = 30, -- degrees
	-- The city view: the free camera over an open district (Ui/CityOrbit). Degrees, and body units of the grid's body
	-- part. Yaw 0 looks from the part's front to its back.
	Orbit = {
		FieldOfView = 40,
		PitchMin = 20, -- above the horizon
		PitchMax = 78,
		PitchOver = 88, -- as steep as the eye is lifted when ground or a roof is in its way
		-- The tilt the camera takes by itself, until the player tilts it: at street level, near enough to put things on cells, from far away
		PitchNear = 34, -- hardly lower than it opens: coming nearer must not feel like falling over
		PitchFirst = 40,
		PitchFar = 58,
		Lift = 9, -- degrees the camera looks higher than at its place when tilted lowest: the sky is in the picture
		Turned = 30,
		-- North of each district, and how it opens: turned a little, on the side away from the head
		North = { LeftShoulder = 0, RightShoulder = 0, Back = 180, Crown = 0 } :: { [string]: number },
		First = { LeftShoulder = -30, RightShoulder = 30, Back = 150, Crown = 30 } :: { [string]: number },
		-- Under another shelf the camera stays lower, or that one would hide the houses next to the rock
		Under = { First = 30, Far = 32, Most = 44 },
		HouseCells = 3, -- a house, so many cells high,
		HouseShare = 1 / 3, -- fills this much of the picture's height at street level
		-- Layout pixels for a cell in the middle of the view as it opens: this share of the screen's shorter side, so that
		-- a phone shows a street or two as well, and enough to tap buildings
		FirstShare = 0.038,
		FirstLeast = 15,
		FirstMost = 34,
		HandPixels = 34, -- and at least while a finger has something in hand to put on a cell
		Around = 1.3, -- zoomed out: the district, and so much of what lies around it
		Clear = 0.05, -- the eye stays this far above ground and roofs, and from the golem's stone
		EaseQuick = 2, -- it makes way so much quicker than the view glides otherwise
		PullMost = 0.6, -- of the distance at street level: no nearer is the eye pulled in before the golem's stone
		BrinkCells = 1, -- on either side of a terrace's brink the view sinks to the next one
		-- Over hills the camera keeps its height; up a mountain it goes along (CityMath.Climb): from where the land, seen
		-- as smoothly as a brush of SmoothCells paints it, is higher than HillMost, and within HillSoft more all the way
		HillMost = 0.16,
		HillFrom = 0.04,
		HillSoft = 0.04,
		SmoothCells = 2,
		SightMost = 0.7, -- a mountain may not stand in the way over this much of the way from the eye to its place
		-- Over a mountain's brow the land can't stay under a finger. When that would hold the view back to less than
		-- BrowLeast of a slide over level ground, it goes on by BrowSlide of it.
		BrowLeast = 0.1,
		BrowSlide = 0.3,
		Peak = 0.35, -- a castle stands on it: so much over a mountain's top is in the picture of the whole district
		Reach = 3, -- a finger on the sky or far beside the district counts as this many distances away at most
		ZoomReach = 1.6, -- and when zooming towards it as no more than this
		HoldPixels = 4, -- layout pixels a pointer may tremble between two turns of the wheel, still zooming at the same place
		RoofCells = 24, -- so far before the ground, along the look, a house may stand that is zoomed at
		EavesFrom = 3, -- cells: buildings at least this wide and deep are lower at the rim, for a pointer
		EavesLower = 1.5, -- by this many cells, and by half their height at most
		ZoomStray = 1, -- times the way zoomed: so much nearer or further may the eye go to keep its height over a slope
		RiseCells = 3, -- a height it could not keep is mostly made up for once the view has slid so far
		TwistFrom = 12, -- degrees two fingers must twist before the view turns with them
		PinchApart = 24, -- layout pixels two fingers are apart at least to pinch or twist
		KeyZoom = 0.8, -- one press of a zoom key
		EdgeSeconds = 0.12, -- the mouse rests at the edge of the screen this long before the view slides
		-- Signs over buildings thin out with distance: a cell narrower than this many layout pixels shows only the
		-- signs that tell of trouble, and none of the small ones
		SignsFrom = 13,
		GridCells = 5, -- the grid of cells shows this far around the thing or brush in hand
		-- Stone of the golem beside a deck that the eye must not go into: his head between the shoulders, and his
		-- trunk and head before the back. Measured as GolemShape does.
		Body = {
			LeftShoulder = { { Low = Vector3.new(-0.7, 0.2, -0.95), High = Vector3.new(0.7, 2.3, 0.95) } },
			RightShoulder = { { Low = Vector3.new(-0.7, 0.2, -0.95), High = Vector3.new(0.7, 2.3, 0.95) } },
			Back = { { Low = Vector3.new(-2.2, -2.4, -1.3), High = Vector3.new(2.2, 2.3, 0.45) } },
		} :: { [string]: { Box } },
	},
	-- How much of a grid is in view at zoom 1. The camera zooms between UiConfig.CaveZoomMin and CaveZoomMax of that, which is
	-- not enough for cells to touch and for all of the chest: so there are two, and zooming out leads over.
	NearShare = 0.5,
	ShelfShare = 0.5, -- the same as NearShare, on terraces
	ShelfRamp = 2, -- cells on either side of a terrace's brink over which the view climbs to the next one
	MountainRamp = 2, -- cells on every side of a place whose heights run together for the view over a mountain
	WholeShare = 0.8,
	-- Opening a district: how wide its cells look, in layout pixels. On a deck the far ones are smaller than those in the
	-- middle, and all are seen aslant.
	NearZoomMost = 1.1, -- on big screens; where cells would be smaller than this makes them, all of the grid is shown
	CavePixels = 27,
	DeckPixels = 38,
	ShelfPixels = 30, -- on terraces, which are seen from lower down: more rows fit, and the far ones stay wide enough
	PanSpeed = 620, -- layout pixels a second, for held keys and at the edge of the picture
	GridFrom = 11, -- layout pixels a cell is wide at least for the lines of the grid to show
	UnfoldBelow = 12, -- people who ever lived here: below, the city view opens with the whole request, not its short line
	AsideSeconds = 0.6, -- the view glides this long before it slides again to show a building beside its card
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
	-- While a building is in hand: so far from where it was pointed at it looks for a place that fits, in cells; and so many
	-- squares of road at most are offered to join it to the town
	SnapCells = 3,
	RoadOffer = 8,
	CrossSeconds = 8, -- going in or out of the golem on the way to something: after this long it is forgotten
	Brushes = { 1, 2, 3 }, -- cells across; after them comes the box
	-- The round brush in caverns (CityCarve): the same keys stand for CarveConfig.Radius, without the box
	Carve = {
		Apart = 0.75, -- cells between two points of a stroke
		Rim = 26, -- dots of the ring that shows the brush on the ground
		CoverDots = 160, -- at most so many dots show what will be filled
	},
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
	RaiseFrom = 10, -- the brush that raises a cavern's ceiling; what needs it before says so and asks for it
	FloorAskSeconds = 8, -- so long the first press on a new floor, which names its price, waits for the second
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
	WarnWait = 8, -- it must have been wrong for so long: what mends itself is not worth a word
	WarnHold = 5, -- and how long it stays at least
	WarnCutOff = 1, -- this many buildings without a road are worth a word

	-- The building card
	RangeDots = 90, -- cells drawn for the range of a service
}

for id, grid in GridConfig.Grids do
	if grid.Kind == "Storey" and grid.Over then
		CityUiConfig.Views[id] = cavern(id, CityUiConfig.Views[grid.Over]) -- seen as the cavern it lies in
	end
end

-- A shelf in packed rock is looked at from where it looks, and the limb it runs round is stone to the camera
for id, grid in GridConfig.Grids do
	if grid.Pack then
		local shelf = ShelfData[grid.Pack.Part .. string.sub(id, -1)]
		local x = (shelf.Axis.Column - (grid.Columns + 1) / 2) * GridConfig.Cell
		local z = (shelf.Axis.Row - (grid.Rows + 1) / 2) * GridConfig.Cell
		local yaw = math.round(math.deg(math.atan2(-x, z)))
		local wide = shelf.Wall * GridConfig.Cell * 0.7
		CityUiConfig.Views[id] = deck(yaw, if grid.Roof then 40 else 50)
		CityUiConfig.Orbit.First[id] = yaw
		CityUiConfig.Orbit.North[id] = if grid.Pack.Part == "Back" then 180 else 0
		CityUiConfig.Orbit.Body[id] =
			{ { Low = Vector3.new(x - wide, -1.5, z - wide), High = Vector3.new(x + wide, 2, z + wide) } }
	end
end
table.freeze(CityUiConfig.Views)
return table.freeze(CityUiConfig)
