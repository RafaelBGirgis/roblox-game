--!strict
-- How a giant's body behaves. Lengths called "units" are multiplied by the body scale.
local BodyConfig = {
	SpeedPower = 0.5, -- speed and jump grow with (scale / 4) ^ this
	RunAfterSeconds = 1.5, -- steady walking before the walk turns into a run
	RunRampSeconds = 1,
	RunKeepShare = 0.55, -- share of the current speed that still counts as steady movement

	HeightUnits = 5.2, -- soles to crown
	StandUnits = 3, -- soles to the middle of the root part
	SitUnits = 1.46, -- the same while sitting on the ground
	SitTweenSeconds = 0.35,
	SitTurnSeconds = 0.8, -- added when it turns right round to sit
	-- Shared/Seat: where the ground rises beside a seated golem, the shelves in the rock on its arms (GridConfig, `Pack`)
	-- have to stay clear of it: from which level of rock on, and how low that shelf lies under the root
	SitShelves = { { Level = 2, Low = -0.32 }, { Level = 5, Low = -0.75 }, { Level = 8, Low = -1.36 } },
	SitSpots = { -- where the ground is felt for: to the side, and to the back
		{ Out = 2.3, Back = 0 },
		{ Out = 3.1, Back = -0.5 },
		{ Out = 3.1, Back = 0.5 },
		{ Out = 3.95, Back = -0.3 },
		{ Out = 3.95, Back = 0.7 },
	},
	SitFeet = { Out = 1.6, Back = -1.6 },
	SitStays = 0.12, -- units it may sit too high before it turns instead
	SitSunkStays = 0.3, -- the same for its feet in the hill
	SitTurns = 24, -- ways to face that are tried
	SitHangWeight = 0.4, -- a foot in the air, against sitting as much too high
	SitSunkWeight = 0.8, -- a foot in the hill, where the houses on the leg go under
	SitTurnWorth = 0.05, -- what turning has to gain at least
	SitTurnWeight = 0.02, -- keeps it from turning further than it helps
	SitRaise = 0.6, -- at most, in units: higher, and it seems to float
	SitWaitSeconds = 3, -- a sit asked for in mid-air waits this long for the ground
	GrowSeconds = 1.8,
	GrowSteps = 14,

	BaseHealth = 100, -- of a golem whose skin was never made thicker; PowerConfig.Skin adds to it

	-- Reading the body
	SampleRate = 30,
	SpeedWindow = 0.3,
	TeleportSpeed = 900, -- moving faster than this between samples is a teleport, not a fall
	TeleportQuiet = 0.8, -- seconds without impacts after one
	FallTrust = 0.45, -- share of the height a fall at that speed needs, that must really have been dropped
	SplashShare = 0.2, -- impact left when landing in water
	DeepWater = 36, -- studs; water this deep covers a grown giant as far as any water here can, so it counts as all of him

	TeleportHold = 0.15, -- seconds a body is held still where it was put

	-- Pushes: see BodyService:Push
	PushSeconds = 0.25, -- how long a push drives the body; then it slides or flies on by itself
	MaxPush = 380, -- pushes that arrive together add up to this at most

	RespawnSeconds = 2,
	LostBelow = -90, -- a body under this height is put back on the meadow, or on Battle Isle during a fight
	AppearanceSeconds = 3, -- longest wait for clothes before the body appears anyway
	-- Bodies whose parts are further off standard than this get the standard body parts (keeping colours, clothes, hair)
	TorsoTolerance = 0.2,
	HeadTolerance = 0.35,

	-- Bridges
	BridgeCloseRatio = 1.35, -- a bridge holds until the bodies are this much further apart than it takes to open
	BridgeTick = 0.25,
}

return table.freeze(BodyConfig)
