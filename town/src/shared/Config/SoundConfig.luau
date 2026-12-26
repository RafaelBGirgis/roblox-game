--!strict
-- Sounds from the Roblox audio library, most of them by Pro Sound Effects, which every game may play. Turned into different
-- sounds by pitch, volume and layering. Loops have one layer. How loud and how late each recording is: Config/SoundTakes.
export type Layer = {
	Id: number,
	Or: { number }?, -- other takes of the same thing; one of them is played, never the same twice in a row
	Climbs: boolean?, -- goes up a note of SoundDef.Climb each time in a row
	Volume: number,
	Speed: number, -- pitch
	Delay: number?, -- seconds after the first layer
	For: number?, -- fades out after this many seconds; for notes that would ring on
}

export type SoundDef = {
	Layers: { Layer },
	Vary: number?, -- each time a little higher or lower, up to this share
	Rest: number?, -- seconds before it may play again
	Looped: boolean?,
	Climb: number?, -- played again within this many seconds, the layers with `Climbs` go up a note
	Duck: number?, -- the music steps back for this many seconds
}

local CLICK = 9119717523 -- a small switch
local ERROR = 9113402326 -- a low, soft beep
local COINS = 9113849651 -- coins thrown down
local POP = 9119669065 -- a cork
local WHOOSH = 9120716870 -- air, 0.6 s
local SHIELD = 9119072674 -- a sword on a shield
local LEVEL_UP = 9125635426 -- a sparkling run, 1.8 s
local RAIN = 9112854469 -- on water, even for 61 s; its end runs into its start
local MUSIC = 140195397978848
local NIGHT_MUSIC = 108148456754148

-- Takes of one thing each
local PEBBLE = 9118598279 -- a stone hits earth: short and dry
local PEBBLES = { 9118598469, 9118598729, 9118597103 }
local ROCK = 9125869504 -- rock cracks on rock, with crumbs
local ROCKS = { 9125869495, 9125869138, 9125869107 }
local BOULDER = 9118617342
local RUBBLE = 9118587701
local CRUMBLE = 9125893684 -- the earth groans and crumbles, 4 s
local DEEP = 9114036511 -- a deep, short impact
local BEAM = 9126267420 -- a thick beam is set down
local BEAMS = { 9120885223, 9120885460, 9120885468, 9120885640 }
local MALLET = 9114559697
local NOTE = 9117042128 -- one note of a music box, a clear B two octaves up; at half speed the B below. Chords: 0.5, 0.63, 0.75, 1
local BELL_TREE = 9119447936 -- a glittering run, 5 s
local PURSE = 9113849651 -- coins thrown down
local PURSES = { 9113849731, 9113849722 }
local BLIP = 9119668978 -- a small round pop
local SWISH = 9120709480
local ANVIL = 9113445305
local FANFARE = 1845287239
local APPLAUSE = 9113137529

local SoundConfig: { [string]: SoundDef } = {
	Click = { Layers = { { Id = CLICK, Volume = 0.35, Speed = 1.1 } }, Vary = 0.05 },
	Pick = { Layers = { { Id = POP, Volume = 0.3, Speed = 1.5 } }, Vary = 0.06 },
	No = { Layers = { { Id = ERROR, Volume = 0.9, Speed = 0.9 } }, Rest = 0.25 },
	Sit = { Layers = { { Id = WHOOSH, Volume = 0.3, Speed = 0.75 } } },
	Stand = { Layers = { { Id = WHOOSH, Volume = 0.3, Speed = 1.1 } } },

	Place = {
		Layers = {
			{ Id = BEAM, Or = BEAMS, Volume = 0.75, Speed = 1.05 },
			{ Id = BLIP, Volume = 0.45, Speed = 0.95, Delay = 0.03, Climbs = true },
		},
		Vary = 0.05,
		Climb = 2.5,
	},
	-- A handful of stones, and stones put back
	Dig = {
		Layers = {
			{ Id = PEBBLE, Or = PEBBLES, Volume = 0.35, Speed = 1.1 },
			{ Id = BLIP, Volume = 0.25, Speed = 0.8, Climbs = true },
		},
		Vary = 0.08,
		Rest = 0.07,
		Climb = 0.7,
	},
	-- The people got a piece of rock out
	DigOut = {
		Layers = {
			{ Id = ROCK, Or = ROCKS, Volume = 1.5, Speed = 1.05 },
			{ Id = NOTE, Volume = 0.08, Speed = 0.5, Delay = 0.05, For = 0.6, Climbs = true },
		},
		Vary = 0.07,
		Rest = 0.12,
		Climb = 2.2,
	},
	Fill = {
		Layers = {
			{ Id = PEBBLE, Or = PEBBLES, Volume = 0.32, Speed = 0.7 },
			{ Id = BLIP, Volume = 0.28, Speed = 0.6, Delay = 0.06 },
		},
		Vary = 0.12,
		Rest = 0.08,
	},
	Undo = { Layers = { { Id = WHOOSH, Volume = 0.3, Speed = 1.7 } }, Vary = 0.05 },
	Secret = {
		Layers = {
			{ Id = BOULDER, Volume = 0.25, Speed = 1.2 },
			{ Id = NOTE, Volume = 0.4, Speed = 0.75, Delay = 0.06, For = 1.2 },
			{ Id = NOTE, Volume = 0.45, Speed = 1, Delay = 0.15, For = 1.2 },
			{ Id = PURSE, Or = PURSES, Volume = 0.6, Speed = 1.25, Delay = 0.12 },
		},
		Vary = 0.04,
		Rest = 0.2,
	},
	Built = {
		Layers = {
			{ Id = MALLET, Volume = 0.8, Speed = 1.05 },
			{ Id = MALLET, Volume = 1, Speed = 1.2, Delay = 0.11 },
			{ Id = NOTE, Volume = 0.35, Speed = 0.5, Delay = 0.2, For = 1, Climbs = true },
		},
		Vary = 0.02,
		Rest = 0.15,
		Climb = 4,
	},
	-- A wonder or something of the kingdom's
	BuiltBig = {
		Layers = {
			{ Id = DEEP, Volume = 0.4, Speed = 0.8 },
			{ Id = BEAM, Or = BEAMS, Volume = 0.9, Speed = 0.7, Delay = 0.05 },
			{ Id = NOTE, Volume = 0.5, Speed = 0.5, Delay = 0.2, For = 1.6 },
			{ Id = NOTE, Volume = 0.5, Speed = 0.63, Delay = 0.29, For = 1.6 },
			{ Id = NOTE, Volume = 0.55, Speed = 0.75, Delay = 0.38, For = 1.6 },
			{ Id = BELL_TREE, Volume = 3, Speed = 1.1, Delay = 0.45 },
		},
		Rest = 1,
		Duck = 3,
	},
	-- A house gets its next level: set down, then three notes up
	Rose = {
		Layers = {
			{ Id = BEAM, Or = BEAMS, Volume = 0.8, Speed = 0.8 },
			{ Id = SWISH, Volume = 0.8, Speed = 1.3 },
			{ Id = NOTE, Volume = 0.4, Speed = 0.5, Delay = 0.1, For = 1 },
			{ Id = NOTE, Volume = 0.42, Speed = 0.63, Delay = 0.19, For = 1 },
			{ Id = NOTE, Volume = 0.46, Speed = 0.75, Delay = 0.28, For = 1.2 },
		},
		Rest = 0.25,
	},
	Repaired = {
		Layers = {
			{ Id = MALLET, Volume = 0.8, Speed = 1.3 },
			{ Id = NOTE, Volume = 0.2, Speed = 0.63, Delay = 0.1, For = 0.8 },
		},
		Vary = 0.06,
		Rest = 0.1,
	},
	Removed = { Layers = { { Id = WHOOSH, Volume = 0.4, Speed = 1.4 } }, Vary = 0.05 },
	Broken = {
		Layers = { { Id = RUBBLE, Volume = 0.7, Speed = 0.95 }, { Id = BOULDER, Volume = 0.25, Speed = 0.8 } },
		Vary = 0.08,
		Rest = 0.15,
	},
	Arrived = { Layers = { { Id = BLIP, Volume = 0.4, Speed = 1.6 } }, Vary = 0.15, Rest = 0.3 },
	Left = { Layers = { { Id = BLIP, Volume = 0.4, Speed = 0.6 } }, Vary = 0.05, Rest = 0.5 },

	-- Volume follows how hard the landing was.
	Quake = {
		Layers = {
			{ Id = CRUMBLE, Volume = 2.5, Speed = 1.1 },
			{ Id = RUBBLE, Volume = 0.6, Speed = 0.7, Delay = 0.08 },
		},
		Vary = 0.06,
		Rest = 0.6,
	},

	-- The golem's own weight. Loudness and pitch follow its size and speed.
	StepStone = {
		Layers = { { Id = PEBBLE, Or = PEBBLES, Volume = 0.2, Speed = 0.62 }, { Id = DEEP, Volume = 0.16, Speed = 1 } },
		Vary = 0.06,
		Rest = 0.1,
	},
	-- After the step of a big golem
	StepCrumbs = {
		Layers = {
			{ Id = BOULDER, Volume = 0.07, Speed = 0.5 },
			{ Id = RUBBLE, Volume = 0.16, Speed = 0.9, Delay = 0.12 },
		},
		Vary = 0.08,
		Rest = 0.2,
	},
	StepSoft = {
		Layers = {
			{ Id = PEBBLE, Or = PEBBLES, Volume = 0.12, Speed = 0.48 },
			{ Id = DEEP, Volume = 0.17, Speed = 0.85 },
		},
		Vary = 0.06,
		Rest = 0.1,
	},
	StepWater = {
		Layers = { { Id = BLIP, Volume = 0.3, Speed = 0.6 }, { Id = SWISH, Volume = 0.45, Speed = 1.6 } },
		Vary = 0.14,
		Rest = 0.1,
	},
	Landed = {
		Layers = {
			{ Id = DEEP, Volume = 0.38, Speed = 0.7 },
			{ Id = BOULDER, Volume = 0.18, Speed = 0.6, Delay = 0.02 },
			{ Id = RUBBLE, Volume = 0.35, Speed = 1, Delay = 0.1 },
		},
		Vary = 0.05,
		Rest = 0.25,
	},
	-- The whole golem gets bigger
	Grown = {
		Layers = {
			{ Id = CRUMBLE, Volume = 3, Speed = 0.85 },
			{ Id = DEEP, Volume = 0.45, Speed = 0.6, Delay = 0.1 },
			{ Id = BELL_TREE, Volume = 3, Speed = 0.9, Delay = 0.3 },
		},
		Rest = 2,
		Duck = 3,
	},
	-- Rock is packed onto the body
	Packed = {
		Layers = {
			{ Id = BOULDER, Volume = 0.3, Speed = 0.75 },
			{ Id = DEEP, Volume = 0.25, Speed = 0.9, Delay = 0.03 },
			{ Id = NOTE, Volume = 0.18, Speed = 0.5, Delay = 0.08, For = 0.8, Climbs = true },
		},
		Vary = 0.04,
		Rest = 0.1,
		Climb = 2.5,
	},
	-- Goods or coins come in
	Collect = {
		Layers = {
			{ Id = PURSE, Or = PURSES, Volume = 1.1, Speed = 1.05 },
			{ Id = NOTE, Volume = 0.35, Speed = 0.75, Delay = 0.08, For = 1, Climbs = true },
		},
		Vary = 0.02,
		Rest = 0.12,
		Climb = 3,
	},
	Ribbon = {
		Layers = {
			{ Id = SWISH, Volume = 1, Speed = 1.35 },
			{ Id = NOTE, Volume = 0.35, Speed = 0.75, Delay = 0.12, For = 1 },
		},
		Rest = 0.4,
	},
	-- Something new opens
	Unlocked = {
		Layers = {
			{ Id = DEEP, Volume = 0.32, Speed = 0.75 },
			{ Id = NOTE, Volume = 0.4, Speed = 0.5, Delay = 0.06, For = 2 },
			{ Id = NOTE, Volume = 0.4, Speed = 0.63, Delay = 0.16, For = 2 },
			{ Id = NOTE, Volume = 0.44, Speed = 0.75, Delay = 0.26, For = 2 },
			{ Id = NOTE, Volume = 0.55, Speed = 1, Delay = 0.36, For = 2 },
			{ Id = BELL_TREE, Volume = 3, Speed = 1, Delay = 0.45 },
		},
		Rest = 1,
		Duck = 3.5,
	},
	Trumpets = {
		Layers = {
			{ Id = DEEP, Volume = 0.45, Speed = 0.7 },
			{ Id = FANFARE, Volume = 1.7, Speed = 1, Delay = 0.1 },
			{ Id = APPLAUSE, Volume = 0.35, Speed = 1.1, Delay = 0.8 },
		},
		Rest = 4,
		Duck = 5.5,
	},
	Warning = { Layers = { { Id = ERROR, Volume = 1, Speed = 0.7 } }, Rest = 6 },
	Request = {
		Layers = { { Id = BLIP, Volume = 0.5, Speed = 1.2 }, { Id = BLIP, Volume = 0.5, Speed = 1.6, Delay = 0.12 } },
	},
	Cheer = {
		Layers = {
			{ Id = PURSE, Or = PURSES, Volume = 0.8, Speed = 1 },
			{ Id = NOTE, Volume = 0.4, Speed = 0.75, Delay = 0.1, For = 1.2 },
			{ Id = NOTE, Volume = 0.45, Speed = 1, Delay = 0.22, For = 1.2 },
		},
		Rest = 0.5,
	},
	BigCheer = {
		Layers = {
			{ Id = LEVEL_UP, Volume = 1.3, Speed = 0.9 },
			{ Id = COINS, Volume = 0.45, Speed = 0.9, Delay = 0.2 },
			{ Id = LEVEL_UP, Volume = 0.8, Speed = 1.35, Delay = 0.45 },
		},
		Rest = 1,
	},
	Bridge = {
		Layers = { { Id = SHIELD, Volume = 0.45, Speed = 0.9 }, { Id = COINS, Volume = 0.3, Speed = 1.1, Delay = 0.2 } },
	},

	-- Fighting
	BattleSwing = { Layers = { { Id = WHOOSH, Volume = 0.45, Speed = 1.5 } }, Vary = 0.1 },
	BattleHit = {
		Layers = {
			{ Id = BOULDER, Volume = 0.32, Speed = 0.9 },
			{ Id = DEEP, Volume = 0.3, Speed = 1.1 },
		},
		Vary = 0.1,
		Rest = 0.05,
	},
	-- Heroes in the mine (Config/Deep/Feel)
	DeepSwing = {
		Layers = { { Id = SWISH, Volume = 1, Speed = 1.35 }, { Id = WHOOSH, Volume = 0.25, Speed = 1.8 } },
		Vary = 0.1,
	},
	DeepSwingBig = {
		Layers = { { Id = SWISH, Volume = 1.2, Speed = 0.85 }, { Id = WHOOSH, Volume = 0.45, Speed = 1 } },
		Vary = 0.05,
	},
	DeepHit = {
		Layers = {
			{ Id = BOULDER, Volume = 0.34, Speed = 1.15 },
			{ Id = MALLET, Volume = 0.9, Speed = 0.8 },
			{ Id = DEEP, Volume = 0.2, Speed = 1.4 },
		},
		Vary = 0.1,
		Rest = 0.04,
	},
	DeepHitBig = {
		Layers = {
			{ Id = DEEP, Volume = 0.5, Speed = 0.8 },
			{ Id = BOULDER, Volume = 0.42, Speed = 0.75 },
			{ Id = ANVIL, Volume = 0.35, Speed = 0.6 },
			{ Id = RUBBLE, Volume = 0.6, Speed = 1.1, Delay = 0.05 },
		},
		Vary = 0.05,
		Rest = 0.06,
	},
	DeepDown = {
		Layers = {
			{ Id = RUBBLE, Volume = 0.8, Speed = 1.15 },
			{ Id = DEEP, Volume = 0.35, Speed = 1 },
			{ Id = BLIP, Volume = 0.35, Speed = 1.2, Delay = 0.05, Climbs = true },
		},
		Vary = 0.06,
		Rest = 0.06,
		Climb = 2.5,
	},
	DeepWarn = { Layers = { { Id = ERROR, Volume = 1, Speed = 1.7 } }, Rest = 0.6 },
	DeepWakes = {
		Layers = {
			{ Id = CRUMBLE, Volume = 4, Speed = 0.8 },
			{ Id = DEEP, Volume = 0.5, Speed = 0.45 },
			{ Id = WHOOSH, Volume = 0.5, Speed = 0.35, Delay = 0.1 },
		},
		Duck = 2,
	},
	DeepFury = {
		Layers = {
			{ Id = DEEP, Volume = 0.6, Speed = 0.4 },
			{ Id = SHIELD, Volume = 0.45, Speed = 0.35 },
			{ Id = CRUMBLE, Volume = 4, Speed = 1.1, Delay = 0.05 },
			{ Id = RUBBLE, Volume = 0.8, Speed = 0.6, Delay = 0.2 },
		},
		Duck = 2,
	},
	DeepRuneWall = {
		Layers = {
			{ Id = BOULDER, Volume = 0.45, Speed = 0.6 },
			{ Id = BEAM, Or = BEAMS, Volume = 1, Speed = 0.6, Delay = 0.08 },
			{ Id = SHIELD, Volume = 0.35, Speed = 0.7, Delay = 0.16 },
		},
	},
	DeepRuneMend = {
		Layers = {
			{ Id = NOTE, Volume = 0.4, Speed = 0.5, For = 1.4 },
			{ Id = NOTE, Volume = 0.42, Speed = 0.63, Delay = 0.1, For = 1.4 },
			{ Id = NOTE, Volume = 0.45, Speed = 0.75, Delay = 0.2, For = 1.4 },
			{ Id = BELL_TREE, Volume = 2.5, Speed = 1, Delay = 0.1 },
		},
	},
	DeepRuneSleep = {
		Layers = {
			{ Id = DEEP, Volume = 0.4, Speed = 0.5 },
			{ Id = NOTE, Volume = 0.45, Speed = 0.38, Delay = 0.05, For = 1.8 },
			{ Id = NOTE, Volume = 0.3, Speed = 0.25, Delay = 0.12, For = 2 },
		},
	},
	DeepRuneBlast = {
		Layers = {
			{ Id = DEEP, Volume = 0.65, Speed = 0.6 },
			{ Id = ANVIL, Volume = 0.6, Speed = 0.7 },
			{ Id = WHOOSH, Volume = 0.6, Speed = 0.7, Delay = 0.05 },
			{ Id = RUBBLE, Volume = 0.8, Speed = 0.8, Delay = 0.1 },
		},
	},
	DeepRuneSong = {
		Layers = {
			{ Id = BELL_TREE, Volume = 4, Speed = 1.25 },
			{ Id = NOTE, Volume = 0.45, Speed = 1, Delay = 0.05, For = 1.2 },
			{ Id = NOTE, Volume = 0.45, Speed = 0.75, Delay = 0.2, For = 1.4 },
			{ Id = ROCK, Or = ROCKS, Volume = 1.6, Speed = 1.2, Delay = 0.3 },
		},
	},
	BattleClank = {
		Layers = { { Id = ANVIL, Volume = 0.45, Speed = 0.9 }, { Id = BOULDER, Volume = 0.3, Speed = 1.3 } },
		Vary = 0.08,
		Rest = 0.08,
	},
	BattleWindUp = { Layers = { { Id = WHOOSH, Volume = 0.35, Speed = 0.6 } }, Vary = 0.05 },
	BattleStomp = {
		Layers = {
			{ Id = DEEP, Volume = 0.4, Speed = 0.65 },
			{ Id = RUBBLE, Volume = 0.6, Speed = 0.8, Delay = 0.04 },
		},
		Vary = 0.06,
		Rest = 0.1,
	},
	BattleThrow = {
		Layers = { { Id = POP, Volume = 0.45, Speed = 0.8 }, { Id = WHOOSH, Volume = 0.35, Speed = 1.2, Delay = 0.04 } },
		Vary = 0.1,
		Rest = 0.1,
	},
	BattleThud = { Layers = { { Id = PEBBLE, Or = PEBBLES, Volume = 0.6, Speed = 0.6 } }, Vary = 0.12, Rest = 0.05 },
	BattleSplash = {
		Layers = { { Id = POP, Volume = 0.4, Speed = 0.9 }, { Id = WHOOSH, Volume = 0.3, Speed = 1.9 } },
		Vary = 0.15,
		Rest = 0.05,
	},
	BattleBang = {
		Layers = {
			{ Id = SHIELD, Volume = 0.55, Speed = 0.55 },
			{ Id = COINS, Volume = 0.25, Speed = 1.7, Delay = 0.06 },
		},
		Vary = 0.1,
		Rest = 0.05,
	},
	BattleDash = { Layers = { { Id = WHOOSH, Volume = 0.5, Speed = 1.15 } }, Vary = 0.08 },
	BattleBrace = { Layers = { { Id = SHIELD, Volume = 0.35, Speed = 1.15 } }, Vary = 0.05 },
	BattleDown = {
		Layers = {
			{ Id = DEEP, Volume = 0.42, Speed = 0.55 },
			{ Id = CRUMBLE, Volume = 2.5, Speed = 1, Delay = 0.05 },
			{ Id = COINS, Volume = 0.35, Speed = 1.4, Delay = 0.25 },
		},
	},
	BattleFall = { Layers = { { Id = WHOOSH, Volume = 0.6, Speed = 0.4 } } },
	BattleBack = { Layers = { { Id = COINS, Volume = 0.3, Speed = 1.2 } } },
	BattleReady = { Layers = { { Id = POP, Volume = 0.16, Speed = 1.7 } }, Rest = 0.1 },
	BattleEdge = { Layers = { { Id = ERROR, Volume = 0.8, Speed = 0.8 } }, Rest = 1.5 },
	BattleTick = { Layers = { { Id = CLICK, Volume = 0.35, Speed = 0.8 } }, Rest = 0.5 },
	BattleStart = {
		Layers = {
			{ Id = LEVEL_UP, Volume = 1.1, Speed = 1.1 },
			{ Id = SHIELD, Volume = 0.4, Speed = 0.7, Delay = 0.1 },
		},
	},
	BattleWin = {
		Layers = {
			{ Id = FANFARE, Volume = 1.5, Speed = 1 },
			{ Id = COINS, Volume = 0.4, Speed = 1, Delay = 0.2 },
			{ Id = APPLAUSE, Volume = 0.3, Speed = 1.1, Delay = 0.6 },
		},
		Duck = 5.5,
	},

	RainLoop = { Layers = { { Id = RAIN, Volume = 0.45, Speed = 1 } }, Looped = true },
	Music = { Layers = { { Id = MUSIC, Volume = 0.2, Speed = 1 } }, Looped = true },
	NightMusic = { Layers = { { Id = NIGHT_MUSIC, Volume = 0.2, Speed = 1 } }, Looped = true },
}

-- The areas of the Deep bring their own
local Deep = script.Parent.Deep
for _, area in
	{
		require(Deep.Mossy) :: any,
		require(Deep.Amber) :: any,
		require(Deep.Glowcap) :: any,
		require(Deep.Violet) :: any,
		require(Deep.Ember) :: any,
	}
do
	for name, def in area.Sounds or {} do
		SoundConfig[name] = def
	end
end

for _, def in SoundConfig do
	for _, layer in def.Layers do
		if layer.Or and not table.isfrozen(layer.Or) then
			table.freeze(layer.Or)
		end
		table.freeze(layer)
	end
	table.freeze(def.Layers)
	table.freeze(def)
end

return table.freeze(SoundConfig)
