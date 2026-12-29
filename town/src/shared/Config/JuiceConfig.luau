--!strict
-- What each moment feels like: its sound, the shake and push of the camera, the buzz in the hands, and what flies.
-- JuiceController plays them. Sizes of what flies are shares of the thing it happens to.
export type Moment = {
	Sound: string?, -- a key of SoundConfig
	Shake: number?, -- 0..1
	Kick: number?, -- 0..1, the camera's push
	Buzz: string?, -- a key of Ui/Feel
	Rest: number?, -- seconds before its picture may come again; the sound has its own
	Dust: number?, -- puffs along the ground
	Sparks: number?,
	Color: Color3?, -- of the sparks
	Pop: boolean?, -- the building springs into place
	Confetti: number?, -- scraps across the screen
	Coins: number?, -- the same, but gold
}

-- Strong colours: most of them are seen by day on bright grass
local GOLD, SKY, ROSE = Color3.fromRGB(255, 180, 45), Color3.fromRGB(70, 175, 255), Color3.fromRGB(255, 115, 165)

local Moments: { [string]: Moment } = {
	-- Building
	Place = { Sound = "Place", Buzz = "Place", Dust = 8 },
	DigOut = { Sound = "DigOut" }, -- the chips are CityRenderer's
	Secret = { Sound = "Secret", Shake = 0.12, Sparks = 14, Color = GOLD },
	Found = { Sound = "Secret", Shake = 0.3, Kick = 0.4, Buzz = "Place", Sparks = 26, Color = SKY },
	Built = { Sound = "Built", Pop = true, Dust = 12, Sparks = 14, Color = GOLD, Rest = 0.1 },
	BuiltBig = {
		Sound = "BuiltBig",
		Shake = 0.35,
		Kick = 0.6,
		Buzz = "Quake",
		Pop = true,
		Dust = 16,
		Sparks = 30,
		Color = GOLD,
		Confetti = 30,
	},
	Rose = { Sound = "Rose", Shake = 0.12, Buzz = "Place", Pop = true, Dust = 12, Sparks = 22, Color = ROSE },
	Repaired = { Sound = "Repaired", Pop = true, Sparks = 6, Color = SKY, Rest = 0.1 },
	Broken = { Sound = "Broken", Dust = 12, Rest = 0.1 },

	-- People
	Arrived = { Sound = "Arrived" },
	Left = { Sound = "Left" },
	RequestNew = { Sound = "Request" },
	Warning = { Sound = "Warning" },
	Welcome = { Sound = "Cheer", Buzz = "Place", Confetti = 18 },

	-- Something comes in
	Collect = { Sound = "Collect", Buzz = "Place", Kick = 0.2, Coins = 14 },

	-- Something opens or the golem gets better
	Unlock = { Sound = "Unlocked", Shake = 0.35, Kick = 0.8, Buzz = "Quake", Confetti = 44 },
	Castle = { Sound = "Trumpets", Shake = 0.45, Kick = 1, Buzz = "Quake", Confetti = 64 },
	Stronger = { Sound = "Rose", Shake = 0.2, Kick = 0.4, Buzz = "Place", Sparks = 24, Color = ROSE },
	Mass = { Sound = "Packed", Shake = 0.22, Buzz = "Place", Dust = 12 },
	Grown = { Sound = "Grown", Shake = 0.6, Kick = 0.6, Buzz = "Quake", Dust = 30, Rest = 2 },

	Ribbon = { Sound = "Ribbon", Buzz = "Place" },
}

-- What the server tells (KingdomEvent.Kind), for the player's own town
local Events: { [string]: string } = {
	Secret = "Secret",
	Found = "Found",
	Built = "Built",
	Rose = "Rose",
	Repaired = "Repaired",
	Broken = "Broken",
	Arrived = "Arrived",
	Left = "Left",
	RequestNew = "RequestNew",
	Legend = "RequestNew",
	FloodStart = "Warning",
	Shortage = "Warning",
	Resident = "Welcome",
	Discovery = "Unlock",
	RequestDone = "Collect",
	ExpeditionBack = "Collect",
	CaravanBack = "Collect",
	RealmMet = "Unlock",
	RealmFriend = "Unlock",
	DistrictUnlocked = "Unlock",
	TierUp = "Unlock",
	RankUp = "Unlock",
	CastleUp = "Castle",
	HeartGrew = "Stronger",
	Powered = "Stronger",
	Linked = "Unlock",
}

local JuiceConfig = {
	Moments = Moments,
	Events = Events,

	HearSizes = 90, -- things of the own town fade out over this many times their size
	HearLeast = 0.3, -- but are never quieter than this
	OutOfSight = 0.35, -- loudness of what happens in a part of the golem that is not on screen

	-- Confetti: scraps in front of the camera. Sizes, speeds and falling are shares of half the screen's height
	Confetti = {
		Depth = 2, -- studs; nearer than the houses are while building
		Size = { 0.04, 0.07 },
		Speed = { 2.4, 5 },
		Fall = 1.9,
		Drag = 1.7, -- share of its speed lost in a second
		Seconds = { 1.6, 2.6 },
		Most = 80,
		PoolMost = 420, -- with everything else that uses the pool of parts
		Colors = {
			Color3.fromRGB(255, 200, 80),
			Color3.fromRGB(120, 205, 110),
			Color3.fromRGB(110, 190, 245),
			Color3.fromRGB(245, 120, 150),
			Color3.fromRGB(255, 250, 235),
		},
		Gold = Color3.fromRGB(255, 196, 60),
	},

	-- Dust and sparks
	Puffs = {
		Pool = 8,
		DustSeconds = { 0.45, 0.9 },
		DustSize = 0.55, -- of the thing
		DustClear = { 0.15, 0.5 }, -- how see-through at first and halfway
		DustSpeed = 1.6, -- sizes a second
		-- Drawn this many sizes nearer to the camera, or the house they fly out of hides them
		DustFront = 0.3,
		SparkFront = 1,
		SparkSeconds = { 0.5, 1 },
		SparkGlow = 0.15, -- more is prettier at night and cannot be seen on sunny grass
		SparkSize = 0.3,
		SparkSpeed = 4.4,
		SparkSpread = 50, -- degrees; the wider, the less of them clears the roof
		SparkFall = 1.3, -- of their speed, in a second
		Color = Color3.fromRGB(214, 200, 176),
	},

	-- Steps of giants
	Steps = {
		Hears = 150, -- studs per 4 units of BodyScale, for other giants
		OthersShare = 0.45,
		OthersMost = 3, -- how many others are listened to
		SmallScale = 4,
		BigScale = 14,
		Loud = { 0.5, 1 }, -- of a small and of a big golem
		Pitch = { 1, 0.66 },
		Shake = { 0.05, 0.18 },
		Thud = { 0.22, 0.5 }, -- how far the picture drops with it
		Dust = 10,
		CrumbsFrom = 0.2, -- from this size on, 0..1, crumbs fall after a step
		SlowSpeed = 0.35, -- studs/s per unit of scale under which it stands
		LeastRest = 0.16, -- seconds between two steps
		RunSpeed = 3.75, -- studs/s per unit of scale at which a step is at its loudest
	},
	-- Falling speeds (studs/s, at scale 4) at which a landing is just felt and at its hardest
	-- Gap: how far under the soles the ground is when it has landed and when it has left it, per unit of scale
	Landing = {
		Soft = 22,
		Hard = 115,
		Shake = { 0.12, 0.8 },
		Thud = { 0.4, 1 },
		Dust = { 14, 34 },
		Kick = 0.5,
		Gap = { 0.2, 0.35 },
	},

	-- What the ground sounds like, and the colour of its dust. Others are stone.
	Soft = {
		Grass = true,
		LeafyGrass = true,
		Ground = true,
		Mud = true,
		Sand = true,
		Snow = true,
	} :: { [string]: boolean },
	GroundDust = {
		Grass = Color3.fromRGB(232, 224, 190),
		LeafyGrass = Color3.fromRGB(222, 220, 180),
		Snow = Color3.fromRGB(245, 250, 255),
		Sand = Color3.fromRGB(240, 220, 170),
		Water = Color3.fromRGB(225, 245, 255),
	} :: { [string]: Color3 },
}

for _, moment in Moments do
	table.freeze(moment)
end
table.freeze(Moments)
table.freeze(Events)

return table.freeze(JuiceConfig)
