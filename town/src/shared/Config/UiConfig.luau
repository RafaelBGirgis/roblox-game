--!strict
-- Tuning for the screen, the camera and touch. Pixels are layout pixels (before Ui/Screen scales big monitors).
local Types = require(script.Parent.Parent.Types)

export type CultureText = { Name: string, How: string }

export type DistrictView = {
	Yaw: number, -- degrees around the body: 0 looks at its face, 180 at its back
	Pitch: number, -- degrees above the horizon
	Lift: number, -- body units above the deck that the camera looks at
	-- How far it can be turned there, where that is not OrbitYawLimit, PitchMin and PitchMax
	YawLimit: number?,
	PitchMin: number?,
	PitchMax: number?,
}

local UiConfig = {
	-- Tapping plots
	TapSlop = 14, -- a finger may wander this far and still be a tap
	TapSeconds = 0.6,
	PlotReach = 64, -- the nearest plot within this many pixels of a tap is the one meant (44 is the minimum)
	SwipeDistance = 40, -- across the district bar
	PendingSeconds = 4, -- a placed building with no answer from the server goes away after this
	ConfirmSeconds = 3, -- how long "Really remove?" waits for the second tap
	LockedCardsShown = 2,
	WondersFromPeople = 8, -- wonders join the cards once this many live here
	InsidePlaces = { Inside = "Only inside", Outside = "Only outside" } :: { [string]: string },
	BuildingHeight = 0.5, -- body units; a tap anywhere up to here counts for the building

	-- Digging
	DigSendSeconds = 0.15, -- cells of one stroke are collected this long before they are sent
	UndoStrokes = 30,
	StrokeWander = 7, -- pixels a finger moves, or
	StrokeSeconds = 0.13, -- seconds it stays, before it digs: it may be the first finger of a pinch
	PinchSeconds = 0.35, -- a second finger this soon takes back what the first one did
	StrokeOutside = 14, -- pixels around the free part of the screen where a finger still digs
	KeyRepeatFirst = 0.26, -- a held arrow key
	KeyRepeat = 0.075,
	ThingDepth = -0.12, -- body units: how deep in the cave things seem to stand, where a finger points at them
	HintRestSeconds = 7, -- the hand shows how to dig again after this long without a stroke
	HintStrokeSeconds = 2.6,
	DugSoundCells = 3, -- this many cells at once sound as loud as it gets

	-- Camera while building
	DistrictViews = {
		LeftShoulder = { Yaw = -76, Pitch = 52, Lift = 0.1 },
		RightShoulder = { Yaw = 76, Pitch = 52, Lift = 0.1 },
		Head = { Yaw = 0, Pitch = 56, Lift = 0.1 },
		-- Straight in through the opening, at the middle of the cave
		Chest = { Yaw = 0, Pitch = 3, Lift = 0.93, YawLimit = 34, PitchMin = -8, PitchMax = 26 },
		Back = { Yaw = 180, Pitch = 30, Lift = 0 },
	} :: { [Types.DistrictId]: DistrictView },
	FitMargin = 26, -- pixels kept between the outermost plots and the UI
	FitMarginShare = 0.08, -- but at most this share of the free height, for phones on their side
	NearestView = 2, -- body units; never closer than this on a big screen
	CaveFieldOfView = 40, -- degrees; from further away less of each room hides behind the rock's edge
	CaveNearest = 1, -- body units from the rock's face
	CaveMargin = 5, -- pixels around a cave that fills the screen
	CaveCellPixels = 22, -- layout pixels; where a whole cave would have smaller cells, the view starts nearer
	CaveZoomMin = 0.34, -- close enough for one room
	CaveZoomMax = 1.25,
	CursorEdge = 0.72, -- the view follows a cursor further out than this share of the screen
	CameraSpeed = 6, -- higher catches up sooner
	-- Scenery in front of the body fades away
	ClearView = {
		Reach = 320, -- scenery further than this from the body is never in the way
		Keep = { "Ground", "BattleIsle" }, -- parts of the island that always stay
		LookSeconds = 0.15,
		With = 0.6, -- on a battlefield what is so much smaller and stands on or before something hidden goes too
		Beside = Vector3.new(3, 3, 3),
		ListSeconds = 4, -- a battlefield is listed again so often
		FadeSeconds = 0.25,
		Steps = 12, -- places looked at between the camera and the body
		EyeShare = 0.25, -- of the radius at the body, how wide it is right at the camera
	},
	EnterSeconds = 0.8,
	LeaveSeconds = 0.5,
	OrbitDegreesPerPixel = 0.35,
	OrbitYawLimit = 75, -- degrees either side of the district's own view
	PitchMin = 14,
	PitchMax = 78,
	ZoomMin = 0.6, -- times the distance that fits the district
	ZoomMax = 1.8,
	WheelZoom = 0.88,
	StickOrbitSpeed = 110, -- degrees per second
	StickZoomSpeed = 1.2,

	-- Camera while walking, in studs per unit of BodyScale
	WalkDistance = 11,
	WalkDistanceMin = 5,
	WalkDistanceMax = 26,
	-- On a screen narrower than this (width by height: a phone or tablet held upright) the camera stands further back by as much
	-- as is missing, or a grown golem fills it from side to side; at most so many times as far
	WalkNarrow = 0.83,
	WalkNarrowMost = 1.8,
	WalkRoot = 3, -- the middle of the hips, above the ground
	WalkHeight = 1.5, -- what the camera looks at, above the middle of the hips
	RobloxCameraHeight = 2, -- studs; where Roblox's camera looks by itself when the Humanoid does not scale the body
	WalkHoldSeconds = 0.2, -- the distance stays put this long after it was set
	WalkGrowStep = 1, -- a body that changes by more at once has not grown but was given another size
	WalkLearnSeconds = 2.5, -- nearer than before for this long: the player wants it so, it is not a wall
	TeleportStuds = 100, -- a body that moves this far between two frames was teleported
	ArriveSeconds = 0.35, -- so long the camera then stays right behind the body
	-- On a narrow screen there is no room beside the golem for the place it travelled to. The camera then looks down over
	-- its shoulder: degrees, and Aside to the right of the middle
	ArrivePitch = 45,
	ArriveAside = 8,
	ArriveRise = 8, -- the place is at most this far above the middle: 40 % from the top, below the bars; Pitch gives way
	ArriveRoom = 3, -- studs that scenery and ground stay away from the line between that camera and the golem
	ArriveSteps = 12, -- places on that line where the height of the ground is looked at
	ArriveReach = 500, -- studs: a place further away than this is not what the golem came to

	-- Shake: share of the camera's distance at strength 1. Kept tiny: 0.012 is about 7 pixels on a screen 780 high.
	ShakeShare = 0.012,
	ShakeSeconds = 0.45,
	ShakeFrequency = 24,
	-- The camera's push for big moments: share of its distance at strength 1
	KickShare = 0.06,
	KickSeconds = 0.5,
	-- The picture drops as something heavy comes down, and rises again: share of the camera's distance at strength 1
	ThudShare = 0.011,
	ThudSeconds = 0.42,

	-- HUD
	RateSmoothing = 0.35, -- 0..1, how fast the "+1.2/s" follows new numbers
	RateShownAbove = 0.08, -- units per second
	RateJump = 7, -- faster than this is a payment or a gift, not production
	LowShare = 0.12, -- water or food under this share of what fits gets a warning
	GolemPickSeconds = 4, -- a stone that was picked shows at once, and goes back if the server says nothing for this long
	ToastSeconds = 3.2,
	CelebrateSeconds = 3.4,
	StorySeconds = 4.6, -- moments with something to read
	AwayTellSeconds = 600, -- away for less than this is not worth a word on coming back
	-- Quiet: nothing that the player didn't cause speaks up in this long after joining, only what goes wrong for good
	QuietSeconds = 90,
	NewsPeople = 12, -- what goes on elsewhere in the world is told once so many have lived here
	NewsEvery = 90, -- and this seldom at most
	GatherSeconds = 0.5, -- big moments that come together within this become one
	MomentGap = 0.4, -- seconds between two moments
	MaxMoments = 4, -- waiting; more than this only leave a mark on the town book
	RequestDoneSeconds = 2.6,
	WarningSeconds = 5, -- a "Shortage" event keeps the warning up at least this long

	-- What to do for each culture, on wonder cards
	Cultures = {
		Sun = { Name = "Sun", How = "Enjoy the sun to earn it." },
		Rain = { Name = "Rain", How = "Stand in the rain to earn it." },
		Sea = { Name = "Sea", How = "Swim in the lake to earn it." },
		Peak = { Name = "Peak", How = "Go up in the cold to earn it." },
		Wind = { Name = "Wind", How = "Run a lot to earn it." },
		Rest = { Name = "Rest", How = "Sit still to earn it." },
	} :: { [Types.CultureId]: CultureText },

	-- Request marker
	MarkerHideShare = 0.7, -- hidden once this deep inside the place
	MarkerHeight = 84, -- studs above the ground
	MarkerBeamWidth = 7,

	-- Sound
	RainInsideShare = 0.35, -- how loud rain is while looking into the chest
	RainFadeStuds = 90, -- the rain loop fades out over this distance from the edge of the cloud
	QuakeHearStuds = 280, -- other giants' quakes are heard this far away
}

for _, view in UiConfig.DistrictViews do
	table.freeze(view)
end
table.freeze(UiConfig.DistrictViews)
for _, culture in UiConfig.Cultures do
	table.freeze(culture)
end
table.freeze(UiConfig.Cultures)

return table.freeze(UiConfig)
