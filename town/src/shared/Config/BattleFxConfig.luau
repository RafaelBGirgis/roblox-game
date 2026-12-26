--!strict
-- How a fight looks, feels and is aimed. The rules of the fight are in BattleConfig.
-- Lengths marked "units" are body units: multiplied by the giant's BodyScale.
local Types = require(script.Parent.Parent.Types)

export type Paint = { Main: Color3, Second: Color3, Third: Color3 }

local rgb = Color3.fromRGB

local BattleFxConfig = {
	-- Aim help. Angles are degrees between where the camera looks and where the giant stands, seen from above.
	Aim = {
		Snap = 9, -- inside this a volley goes straight at the giant
		Reach = 24, -- from here inwards it is pulled towards him, more and more
		TouchFactor = 1.4, -- a thumb gets this much more help
		ShoveAngle = 80, -- a shove turns to a giant this far off to the side
		ShoveReach = 1.7, -- times BattleConfig.Shove.Range
		FarCost = 0.04, -- degrees added per stud of distance when choosing between two giants
		PitchMin = 0, -- without a target nobody shoots at his own feet; sine of the angle
		PitchMax = 0.6,
	},

	-- Screen
	CameraUnits = 15, -- distance of the camera during a fight, against UiConfig.WalkDistance
	EdgeWarnStuds = 48, -- this close to the edge of the isle a warning shows
	TagStuds = 640, -- names over giants are shown up to this far away
	FeedSeconds = 6,
	FeedMergeSeconds = 1.5, -- a fall right after a knockout is one line, not two
	BannerSeconds = 2.4,
	WinnerSeconds = 5,
	EnterWaitSeconds = 8, -- no answer from the server: give the button back
	StaleSeconds = 4, -- no news for this long, and the body is not on the isle: the fight is over
	IsleReach = 2.5, -- times the isle's radius that still counts as being there
	TrustServerAfter = 0.3, -- seconds after a press before the server's cooldown replaces our own guess
	LeaveGraceSeconds = 3, -- after LeaveSeconds the leave button comes back if we are still here
	AimSeconds = 0.08, -- how often the target is looked for

	-- Limits. A phone must never notice the fourth volley.
	MaxParts = 260,
	MaxDecorParts = 200, -- dust, planks and people stop here, so shots always find a part
	MaxPeople = 9,
	DrawWithin = 1400, -- studs from the camera
	FarFrom = 440, -- studs; beyond this only half of the dust and planks
	ReducedShare = 0.35, -- share of dust and planks when reduced motion is on

	PersonUnits = 0.24, -- height of a tiny person in the air; a bit bigger than at home, to be seen
	ChuteFallSpeed = 26, -- studs per second under a parachute
	CheerSeconds = 1.4, -- after landing
	Gravity = 180, -- studs/s² for planks and people
	ShotUnits = 0.42, -- size of an ordinary shot
	ShotHitReach = 80, -- studs: a Hit takes away its giant's nearest shot within this distance

	ShotMemorySeconds = 0.6, -- a shot that burst still explains hits for this long

	ShakeHit = 0.55, -- of CameraController.Shake, for a hit of ShakeDamage on yourself
	ShakeDamage = 20,
	ShakeStomp = 0.35, -- standing next to somebody's stomp
	HearStuds = 520,

	Colors = {
		Dust = rgb(240, 226, 200),
		Plank = rgb(196, 140, 86),
		Star = rgb(255, 214, 84),
		Brace = rgb(116, 196, 240),
		Safe = rgb(255, 224, 130),
		Ring = rgb(255, 244, 214),
		Chute = { rgb(238, 92, 84), rgb(255, 204, 72), rgb(74, 144, 226), rgb(120, 200, 120) },
		Confetti = { rgb(246, 184, 62), rgb(94, 173, 72), rgb(58, 142, 190), rgb(255, 252, 244), rgb(226, 95, 52) },
	},

	-- Main colour, detail colour, and the colour of the splash
	Shots = {
		Pumpkin = { Main = rgb(240, 134, 40), Second = rgb(96, 142, 58), Third = rgb(255, 178, 84) },
		Water = { Main = rgb(84, 178, 230), Second = rgb(196, 234, 250), Third = rgb(150, 214, 244) },
		Ice = { Main = rgb(158, 224, 248), Second = rgb(236, 250, 255), Third = rgb(214, 244, 255) },
		Firework = { Main = rgb(224, 70, 70), Second = rgb(255, 238, 206), Third = rgb(255, 206, 92) },
		Fish = { Main = rgb(244, 134, 108), Second = rgb(255, 206, 160), Third = rgb(170, 222, 240) },
		Crate = { Main = rgb(190, 132, 78), Second = rgb(128, 84, 52), Third = rgb(214, 166, 112) },
		Star = { Main = rgb(255, 216, 84), Second = rgb(255, 248, 206), Third = rgb(255, 228, 130) },
		Kite = { Main = rgb(236, 92, 112), Second = rgb(255, 214, 96), Third = rgb(250, 190, 200) },
		Pebble = { Main = rgb(164, 154, 146), Second = rgb(124, 114, 114), Third = rgb(214, 206, 196) },
	} :: { [string]: Paint },

	-- Keys. Y, B, M and the D-pad's top belong to building and the town book.
	Keys = {
		Shove = { Keyboard = nil, Mouse = true, Gamepad = Enum.KeyCode.ButtonR2, KeyName = "Click", PadName = "RT" },
		Stomp = {
			Keyboard = Enum.KeyCode.E,
			Mouse = false,
			Gamepad = Enum.KeyCode.ButtonX,
			KeyName = "E",
			PadName = "X",
		},
		Volley = {
			Keyboard = Enum.KeyCode.Q,
			Mouse = false,
			Gamepad = Enum.KeyCode.ButtonR1,
			KeyName = "Q",
			PadName = "RB",
		},
		Dash = {
			Keyboard = Enum.KeyCode.F,
			Mouse = false,
			Gamepad = Enum.KeyCode.ButtonL1,
			KeyName = "F",
			PadName = "LB",
		},
		Brace = {
			Keyboard = Enum.KeyCode.R,
			Mouse = false,
			Gamepad = Enum.KeyCode.ButtonL2,
			KeyName = "R",
			PadName = "LT",
		},
	} :: {
		[Types.BattleMove]: {
			Keyboard: Enum.KeyCode?,
			Mouse: boolean,
			Gamepad: Enum.KeyCode,
			KeyName: string,
			PadName: string,
		},
	},
	LeavePad = Enum.KeyCode.DPadDown,
}

return table.freeze(BattleFxConfig)
