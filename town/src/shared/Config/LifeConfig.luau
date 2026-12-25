--!strict
-- Small life of the regions (see OVERWORLD.md, "Life"): what `client/Life/<Region>` returns, how much of it
-- LifeController shows, and the extra sounds of the regions.
local SoundConfig = require(script.Parent.SoundConfig)

export type State = {
	Home: Vector3, -- where it lives: on the ground, on the water, or in the air above either
	At: CFrame, -- where it was put last (the home, before the first Move)
	Clock: number, -- seconds it has been drawn, the sum of dt
	Seed: number, -- 0..1, always the same for the same home
	Memory: { [string]: any }, -- the kind's own, empty at first
}

export type Kind = {
	Name: string,
	Most: number, -- at most this many near a player
	Apart: number, -- studs between two homes of this kind
	Where: "Ground" | "Water" | "Air",
	Night: boolean?, -- true: only at night, false: only by day, nil: always
	Build: () -> Model, -- at most 6 parts, with a PrimaryPart; the framework anchors it and turns off collisions
	Move: (state: State, dt: number, golem: Vector3) -> CFrame, -- where the PrimaryPart shall be
	Meshes: string?, -- the set of Shared/Meshes it is built from: it waits for that set, so nobody sees plain boxes
}

export type Sound = {
	Key: string, -- a key of SoundConfig or of LifeConfig.Sounds
	Volume: number, -- times the volume of the sound's layer
	Speed: number, -- times its pitch
	Night: boolean?, -- as with Kind
	Every: { number }?, -- { least, most } seconds between two; without it the sound is a loop
}

export type Region = {
	Kinds: { Kind },
	Sounds: { Sound },
}

local CLICK = 88442833509532
local COINS = 135483737426662
local POP = 140323850218372
local WHOOSH = 138890894929151
local SHIELD = 135542215299934
local LEVEL_UP = 112485797063762
local RAIN = 5911952995

-- The same few recordings as SoundConfig at other pitches: no new audio ids.
local Sounds: { [string]: SoundConfig.SoundDef } = {
	-- Loops (one layer each)
	LifeWind = { Layers = { { Id = RAIN, Volume = 0.1, Speed = 0.32 } }, Looped = true },
	LifeHighWind = { Layers = { { Id = RAIN, Volume = 0.09, Speed = 0.55 } }, Looped = true },
	LifeLeaves = { Layers = { { Id = RAIN, Volume = 0.07, Speed = 1.45 } }, Looped = true },
	LifeReeds = { Layers = { { Id = RAIN, Volume = 0.06, Speed = 1.9 } }, Looped = true },
	LifeSurf = { Layers = { { Id = RAIN, Volume = 0.11, Speed = 0.22 } }, Looped = true },
	LifeDrip = { Layers = { { Id = RAIN, Volume = 0.05, Speed = 0.8 } }, Looped = true },
	LifeHum = { Layers = { { Id = RAIN, Volume = 0.05, Speed = 0.14 } }, Looped = true },

	-- Single sounds
	LifeChirp = {
		Layers = { { Id = POP, Volume = 0.1, Speed = 3.2 }, { Id = POP, Volume = 0.08, Speed = 3.8, Delay = 0.09 } },
		Vary = 0.18,
	},
	LifeTrill = {
		Layers = {
			{ Id = POP, Volume = 0.09, Speed = 3.4 },
			{ Id = POP, Volume = 0.09, Speed = 3.1, Delay = 0.07 },
			{ Id = POP, Volume = 0.08, Speed = 3.6, Delay = 0.14 },
		},
		Vary = 0.15,
	},
	LifeCroak = {
		Layers = { { Id = POP, Volume = 0.14, Speed = 0.4 }, { Id = POP, Volume = 0.1, Speed = 0.46, Delay = 0.16 } },
		Vary = 0.2,
	},
	LifePlop = { Layers = { { Id = POP, Volume = 0.14, Speed = 0.9 } }, Vary = 0.25 },
	LifeSplash = {
		Layers = { { Id = WHOOSH, Volume = 0.1, Speed = 1.9 }, { Id = POP, Volume = 0.1, Speed = 0.7, Delay = 0.05 } },
		Vary = 0.2,
	},
	LifeCricket = {
		Layers = {
			{ Id = CLICK, Volume = 0.07, Speed = 2.6 },
			{ Id = CLICK, Volume = 0.07, Speed = 2.6, Delay = 0.08 },
			{ Id = CLICK, Volume = 0.07, Speed = 2.6, Delay = 0.16 },
		},
		Vary = 0.08,
	},
	LifeTick = { Layers = { { Id = CLICK, Volume = 0.08, Speed = 1.6 } }, Vary = 0.3 },
	LifeKnock = {
		Layers = { { Id = CLICK, Volume = 0.1, Speed = 0.7 }, { Id = CLICK, Volume = 0.1, Speed = 0.7, Delay = 0.11 } },
		Vary = 0.15,
	},
	LifeOwl = {
		Layers = {
			{ Id = WHOOSH, Volume = 0.1, Speed = 0.5 },
			{ Id = WHOOSH, Volume = 0.09, Speed = 0.42, Delay = 0.5 },
		},
		Vary = 0.06,
	},
	LifeGust = { Layers = { { Id = WHOOSH, Volume = 0.16, Speed = 0.4 } }, Vary = 0.2 },
	LifeFlutter = {
		Layers = {
			{ Id = WHOOSH, Volume = 0.07, Speed = 2.4 },
			{ Id = WHOOSH, Volume = 0.06, Speed = 2.7, Delay = 0.1 },
		},
		Vary = 0.15,
	},
	LifeChime = { Layers = { { Id = COINS, Volume = 0.07, Speed = 1.9 } }, Vary = 0.2 },
	LifeIce = {
		Layers = {
			{ Id = SHIELD, Volume = 0.07, Speed = 2.6 },
			{ Id = COINS, Volume = 0.04, Speed = 2.2, Delay = 0.06 },
		},
		Vary = 0.2,
	},
	LifeBell = { Layers = { { Id = LEVEL_UP, Volume = 0.06, Speed = 0.55 } }, Vary = 0.05 },
	LifeRumble = { Layers = { { Id = SHIELD, Volume = 0.12, Speed = 0.28 } }, Vary = 0.15 },
	LifeCrackle = {
		Layers = { { Id = CLICK, Volume = 0.06, Speed = 0.5 }, { Id = POP, Volume = 0.05, Speed = 2.2, Delay = 0.05 } },
		Vary = 0.35,
	},
}

return {
	Sounds = Sounds,

	-- How many and how far
	Creatures = 40, -- drawn near a player at once, all kinds together, however far they are seen
	MaxParts = 6, -- in one creature
	SpawnDistance = 260, -- homes nearer than this to the golem get a creature
	DropDistance = 320, -- and lose it beyond this, or earlier where nobody looks (LifeRules.Keeps)
	-- Both distances grow with the golem and with how far the camera is from it (LifeRules.Stretch)
	StretchScale = 16, -- once more for each this much body scale above StretchFrom
	StretchFrom = 4,
	StretchCamera = 200, -- and once more for each this many studs of the camera
	StretchMost = 2.5,
	NearDistance = 110, -- nearer: moved every frame
	FarEvery = 4, -- beyond NearDistance: moved every this many frames
	ScanSeconds = 0.5, -- between two looks for homes
	BuildsPerScan = 8, -- new models in one look
	PoolPerKind = 12, -- hidden models kept for reuse
	PoolTotal = 20, -- of all kinds together: with the drawn ones at most (40 + 20) * 6 parts exist
	PoolGraceSeconds = 20, -- a region out of sight for this long loses its hidden models (walking along a border keeps them)

	-- By Ui/Settings.GetQuality(): share of the creatures and of the distances. Phones are one step lower.
	Quality = {
		Auto = { Share = 1, Distance = 1 },
		High = { Share = 1, Distance = 1 },
		Medium = { Share = 0.6, Distance = 0.8 },
		Low = { Share = 0.3, Distance = 0.6 },
	} :: { [string]: { Share: number, Distance: number } },
	TouchStep = { Auto = "Medium", High = "Medium", Medium = "Low", Low = "Low" } :: { [string]: string },
	MeshPatience = 180, -- seconds a kind waits for its meshes; then it comes in plain shapes
	CellsPerScan = 80, -- homes worked out anew in one look (each asks Land for heights)
	Rings = 12, -- cells around the golem that are looked at, each way

	-- The rabbit of the meadow (model WorldHomeFolk.Rabbit): its size, and how far it ducks into the grass near a golem,
	-- in studs. Its head ends 3.3 above its feet at this size and its ears 4.7, so only the ears are left to see.
	Rabbit = { Scale = 0.95, Duck = 3.8 },

	MaxSlope = 0.6, -- ground homes: no steeper land
	AirHeight = { 14, 40 }, -- studs above the land or water for homes in the air
	Hidden = CFrame.new(0, -2000, 0), -- where pooled models wait

	-- Sounds
	Setting = "Music", -- the switch of Ui/Settings that silences them
	FadeSeconds = 2.5, -- loops, when the region changes
	MaxLoops = 4,
	FirstWait = { 2, 8 }, -- seconds before a region's first single sound
}
