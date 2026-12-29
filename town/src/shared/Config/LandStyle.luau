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
		Paved = rgb(208, 194, 164),
		PavedEdge = rgb(162, 146, 118),
		Wall = rgb(214, 198, 164),
		WallDark = rgb(184, 168, 138),
		WallTop = rgb(230, 216, 186),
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
	-- The hollow behind the chest's doors while the caves are caverns (client/City/ChestMouth), in body units
	ChestMouth = {
		Front = -0.2, -- from the middle of the cave's old room
		Back = 0.36,
		Thick = 0.08,
		Arch = { Wide = 0.8, High = 1.15, Deep = 0.14, At = 0.1 },
		Shade = 0.45, -- of black in the stone
		Dark = 0.68,
		Warm = rgb(255, 170, 96),
		WarmShare = 0.7, -- the rest is the golem's own glow
		GlowShade = 0.25,
		Path = rgb(128, 96, 72),
		Range = 2.4, -- of its light
		Brightness = 1.6,
		Cost = 14, -- parts, counted as land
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
	-- Bridges, stairs and gates between the towns (client/City/LinkShapes), in body units
	Links = {
		Wide = 0.078, -- two people pass each other
		Plank = 0.026,
		Fine = { 0.2, 0.5, 0.8, 1 }, -- by detail: share of the planks and steps
		Pieces = 4, -- of a bridge that is drawn plainly
		Sag = 0.09, -- of a bridge's length
		Top = 0.008, -- what one walks on, over the ground at its ends
		GateIn = 7, -- who goes through the rock is all inside after 1 / this of the way
		GateDown = 0.15, -- and so far under the straight line between the doors
		Slack = 0.002, -- so far the head may move before a bridge follows
		LongLeast = 0.6, -- a bridge to the head is drawn together or out to no less and no more than this share of its length
		LongMost = 1.8,
		Aside = 45, -- degrees: a head that looks so far aside pulls its bridges all the way up,
		Lift = 2, -- by so many times what it sags: over the slope that the head turns under it
		Step = 0.03,
		Rise = 0.022,
		Detail = { High = 2, Medium = 1, Low = 0 } :: { [QualityName]: number }, -- of the player's own; others' are plain
		Rope = rgb(206, 176, 124),
		Chain = rgb(92, 92, 104),
		Lantern = rgb(255, 214, 120),
	},

	-- The mountains of shoulders and crown (GridConfig.Mountains, client/City/Mountain). Lengths in body units unless cells
	-- are named. The first three belong to the shapes of art/land/mountains.py
	Mountain = {
		Set = "LandMountains",
		Turn = 0.853, -- cells: how wide a lane or stream turns
		LaneWide = 0.84, -- cells
		StreamWide = 0.74, -- cells: water between its banks

		Green = rgb(138, 192, 54), -- the ground: at half height,
		GreenFoot = rgb(128, 184, 49), -- at the rim
		GreenTop = rgb(146, 199, 59), -- and at the summit
		Ground = Enum.Material.Plaster, -- like the golem's skin

		-- How far a straight piece on the ground may be off it, by level of detail from 0
		Close = { [0] = 0.03, [1] = 0.016, [2] = 0.008, [3] = 0.006, [4] = 0.005 } :: { [number]: number },
		LaneThick = 0.03,
		LaneMore = 0.006, -- pieces of a lane overlap by this much
		LaneRound = 1.2, -- cells: so much of a straight lane goes into the turn at its end
		LaneSmooth = 0.16, -- cells: a lane does not follow wiggles smaller than this
		Kerb = 0.13, -- cells: the darker edge of a lane, close up
		KerbUnder = 0.004,
		-- Water lies on the ground between banks that swell up a little
		WaterTop = 0.01,
		WaterThick = 0.03,
		StreamHigh = 0.03, -- the whole shape of a stream, and how much of it is over the ground
		StreamOver = 0.014,
		StreamMore = 0.01, -- pieces of a stream overlap by this much, so that its banks close where the ground bulges
		BankOut = 0.1, -- cells from the edge of broad water to the crest of its bank
		FoamFrom = 0.5, -- a stream that falls more than this for its length has foam
		FallOut = 0.05, -- how far beyond the turf of the rim water falls free
		FallDown = 0.26, -- and how far: down to the golem's own rock
		FallShelf = 0.5, -- from a shelf on an arm
		FallGround = 3.4, -- on the back: where the last fall ends, under the middle of the chest
		AfarCells = 5, -- at level 0 shorter walls and streams are left out

		-- A house on a slope stands on a knoll of meadow: where the ground falls by more than this under it
		KnollFrom = 0.01,
		KnollFit = 0.97, -- its level top is as wide as this share of the house's cells
		KnollFar = 0.45, -- of the house's width: a side with nothing beside it runs out so far (art/land)
		KnollOver = 0.002, -- over the ground of the house, and how far its foot goes down under the lowest ground
		KnollUnder = 0.02,

		-- Towers of a wall: at its ends and forks, and at a bend when the next one is at least this far, in cells
		TowerEvery = 6,

		-- Without the meshes the ground is tilted slabs: how far one may be off the slope, by level, and how much they overlap
		SlabClose = { [0] = 0.05, [1] = 0.03, [2] = 0.018, [3] = 0.014, [4] = 0.014 } :: { [number]: number },
		SlabThick = 0.09,
		SlabMore = 0.35, -- cells
		SlabAskew = 0.6, -- so many cells at most its ends may lie aside of the cells it stands for

		Grove = 7, -- cells: trees stand in groups about this far apart
		GroveFrom = 0.55, -- dice of a group's place over this: trees
		GroveTree = 0.5, -- and of a spot in it
		Stray = 1.25, -- cells: how far trees and bushes stand from the middle of their nine cells
		BushFrom = 0.64, -- dice over this: a bush
		Steep = 0.044, -- a slope from cell to cell from which rock breaks out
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
	-- And without a touch screen: from 1000 on the parts next to the one being worked on have roofs and walls too
	ComputerParts = { High = 1350, Medium = 1000, Low = 340 } :: { [QualityName]: number },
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
	ShelfWide = 104, -- the same for a shelf in packed rock, from the way it looks
	Slack = 5,
	FrameSlack = 0.12, -- of a view's half width: a grid just outside the picture stays
	HideSeconds = 0.8, -- out of the picture this long before it goes
	CaveWithin = 520, -- studs from the camera, of the chest
	LimbWithin = 110, -- in the inside view, limbs and skull open when one is this near
	OtherFar = 200, -- from here on another golem gets half
	DoorShut = 6,
	DoorSeconds = 1,
	ScaleSeconds = 0.45, -- while the golem grows, his town and its people are fitted to him at most this often
	ResizeSeconds = 0.002, -- of a frame, for that: whole grids with their houses, at least one, and then the sizes of the houses' parts
	RedrawSeconds = 0.1, -- land being painted is drawn at most this often
}

return table.freeze(LandStyle)
