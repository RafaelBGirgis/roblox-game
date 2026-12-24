--!strict
-- Tuning for the screen, the camera and touch. Pixels are layout pixels (before Ui/Screen scales big monitors).
local Types = require(script.Parent.Parent.Types)

export type DistrictView = {
	Yaw: number, -- degrees around the body: 0 looks at its face, 180 at its back
	Pitch: number, -- degrees above the horizon
	Lift: number, -- body units above the deck that the camera looks at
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
	BuildingHeight = 0.5, -- body units; a tap anywhere up to here counts for the building

	-- Camera while building
	DistrictViews = {
		LeftShoulder = { Yaw = -76, Pitch = 52, Lift = 0.1 },
		RightShoulder = { Yaw = 76, Pitch = 52, Lift = 0.1 },
		Head = { Yaw = 0, Pitch = 56, Lift = 0.1 },
		Back = { Yaw = 180, Pitch = 30, Lift = 0 },
	} :: { [Types.DistrictId]: DistrictView },
	FitMargin = 26, -- pixels kept between the outermost plots and the UI
	FitMarginShare = 0.08, -- but at most this share of the free height, for phones on their side
	NearestView = 2, -- body units; never closer than this on a big screen
	CameraSpeed = 6, -- higher catches up sooner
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

	-- Shake: studs per unit of BodyScale at strength 1. Kept tiny.
	ShakeStuds = 0.045,
	ShakeSeconds = 0.45,
	ShakeFrequency = 24,

	-- HUD
	RateSmoothing = 0.35, -- 0..1, how fast the "+1.2/s" follows new numbers
	RateShownAbove = 0.08, -- units per second
	RateJump = 7, -- faster than this is a payment or a gift, not production
	LowShare = 0.12, -- water or food under this share of what fits gets a warning
	ToastSeconds = 3.2,
	CelebrateSeconds = 3.4,
	RequestDoneSeconds = 2.6,
	WarningSeconds = 5, -- a "Shortage" event keeps the warning up at least this long

	-- Request marker
	MarkerHideShare = 0.7, -- hidden once this deep inside the place
	MarkerHeight = 46, -- studs above the ground
	MarkerBeamWidth = 7,

	-- Sound
	RainFadeStuds = 90, -- the rain loop fades out over this distance from the edge of the cloud
	QuakeHearStuds = 160, -- other giants' quakes are heard this far away
}

for _, view in UiConfig.DistrictViews do
	table.freeze(view)
end
table.freeze(UiConfig.DistrictViews)

return table.freeze(UiConfig)
