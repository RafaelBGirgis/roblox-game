--!strict
-- How boarding looks: the soldiers, their ropes and the gemstone. The rules are in BoardingConfig.
-- Lengths marked "units" are body units: multiplied by the golem's BodyScale.
export type Quality = {
	Parts: number, -- soldiers, ropes, arrows and gems together never use more
	Soldiers: number, -- their share of it
	Near: number, -- so many soldiers in full, the others as a coat and a head
	NearStuds: number,
	Ropes: number, -- per wave
	RopeBits: number,
	RingBits: number, -- of the ring round a gem that is held
	Sparks: number, -- in a burst
}

local rgb = Color3.fromRGB

local BoardingFxConfig = {
	SoldierUnits = 0.12, -- height; a cottage is 0.14 wide
	StepSeconds = 0.2, -- expected time between two snapshots
	FarStuds = 660, -- soldiers further than this from the camera are not drawn
	RankSeconds = 0.25, -- how often it is decided who is drawn in full
	HeartBonus = 90, -- studs that a soldier in the chest counts as nearer
	OwnBonus = 60, -- and one on the player's own golem
	FrontUnits = 0.1, -- how far behind a cave's opening they walk
	-- Where they walk behind a golem's doors when its caves are caverns (LandStyle.ChestMouth), in body units from the middle
	-- of the hollow: from its opening to before its arch, and how far from its sides
	Recess = { Front = -0.16, Back = -0.03, Side = 0.14 },
	Scatter = { Deck = 1.8, Side = 0.35, Depth = 1.2, Heart = { 5.2, 10 } }, -- cells beside the middle of theirs; in a cave to the side, and into it; in
	-- the heart to the left and right of the gem
	TurnSpeed = 10,

	WalkBob = 0.09, -- of their height
	WalkRate = 13,
	LungeRate = 8,
	Lunge = 0.24,
	Daze = 16, -- degrees of wobble
	HurtSeconds = 0.18,
	HurtLeap = 0.16,

	-- The viewer's own soldiers, the ones against the viewer; others wear their golem's glow
	Teams = {
		Mine = rgb(38, 128, 224),
		Foe = rgb(214, 46, 58),
	},
	OtherDeep = 0.12, -- how much darker than the glow
	Colors = {
		Skins = { rgb(255, 219, 186), rgb(234, 186, 142), rgb(190, 132, 92), rgb(128, 86, 62), rgb(248, 204, 160) },
		Wood = rgb(142, 92, 54),
		Steel = rgb(214, 222, 232),
		Iron = rgb(62, 60, 70),
		Rope = rgb(232, 200, 136),
		Cloth = rgb(255, 248, 232),
		Star = rgb(255, 214, 84),
		Dust = rgb(240, 226, 200),
		RingRest = rgb(66, 54, 62),
		Chute = { rgb(255, 204, 72), rgb(255, 248, 232), rgb(120, 200, 120) },
	},

	Rope = {
		ThrowShare = 0.3, -- of the crossing, until the hooks bite
		HoldSeconds = 0.5, -- after everybody is over
		TearSeconds = 0.7,
		SagUnits = 0.45,
		Thick = 0.035, -- units
	},
	ArrowSeconds = 0.22,
	ArrowUnits = 0.2,

	Out = { Seconds = 2.6, ChuteAfter = 0.55, Up = 1.5, Side = 0.9, Fall = 0.55, Spin = 11 }, -- speeds in units per second
	HomeSeconds = 1.6,
	MostFlying = 10, -- soldiers in the air at the same time

	Gem = {
		Units = 0.42, -- height in the chest
		Out = 0.5, -- units it comes forward out of the heart's hollow when somebody holds it
		RingUnits = 0.27, -- radius
		Up = 0.1, -- units it rises, over the heads of those who hold it
		PulseSlow = 1.2, -- per second, when it was just taken hold of
		PulseFast = 5,
		Swell = 0.1,
		Spin = 40, -- degrees per second
		-- Taken
		FlySeconds = 1.5,
		WonUnits = 1,
		AboveUnits = 1.5, -- over the head's centre
		WonSpin = 110,
		SparkEvery = 0.16,
	},

	-- Free of the moves' keys in BattleFxConfig. Kinds have no gamepad button: everybody goes, unless told otherwise.
	Keys = {
		Board = { Keyboard = Enum.KeyCode.G, Gamepad = Enum.KeyCode.DPadRight, KeyName = "G", PadName = "D>" },
		Home = { Keyboard = Enum.KeyCode.H, Gamepad = Enum.KeyCode.DPadLeft, KeyName = "H", PadName = "<D" },
		Spears = { Keyboard = Enum.KeyCode.One, Gamepad = nil, KeyName = "1", PadName = nil },
		Archers = { Keyboard = Enum.KeyCode.Two, Gamepad = nil, KeyName = "2", PadName = nil },
		Climbers = { Keyboard = Enum.KeyCode.Three, Gamepad = nil, KeyName = "3", PadName = nil },
	} :: { [string]: { Keyboard: Enum.KeyCode, Gamepad: Enum.KeyCode?, KeyName: string, PadName: string? } },

	Quality = {
		High = {
			Parts = 280,
			Soldiers = 190,
			Near = 30,
			NearStuds = 320,
			Ropes = 4,
			RopeBits = 7,
			RingBits = 18,
			Sparks = 12,
		},
		Medium = {
			Parts = 160,
			Soldiers = 104,
			Near = 14,
			NearStuds = 220,
			Ropes = 3,
			RopeBits = 6,
			RingBits = 14,
			Sparks = 8,
		},
		Low = {
			Parts = 84,
			Soldiers = 52,
			Near = 5,
			NearStuds = 140,
			Ropes = 2,
			RopeBits = 4,
			RingBits = 10,
			Sparks = 4,
		},
	} :: { [string]: Quality },
}

return table.freeze(BoardingFxConfig)
