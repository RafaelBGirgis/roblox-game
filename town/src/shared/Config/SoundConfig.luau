--!strict
-- Sounds from the Roblox audio library, most of them by Pro Sound Effects, which every game may play. Turned into different
-- sounds by pitch, volume and layering. Loops have one layer.
export type Layer = {
	Id: number,
	Or: { number }?, -- other takes of the same thing; one of them is played, never the same twice in a row
	Climbs: boolean?, -- goes up a note of SoundDef.Climb each time in a row
	Volume: number,
	Speed: number, -- pitch
	Delay: number?, -- seconds after the first layer
}

export type SoundDef = {
	Layers: { Layer },
	Vary: number?, -- each time a little higher or lower, up to this share
	Rest: number?, -- seconds before it may play again
	Looped: boolean?,
	Climb: number?, -- played again within this many seconds, the layers with `Climbs` go up a note
	Duck: number?, -- the music steps back for this many seconds
}

local CLICK = 88442833509532
local ERROR = 87519554692663
local COINS = 135483737426662
local POP = 140323850218372
local WHOOSH = 138890894929151
local SHIELD = 135542215299934
local LEVEL_UP = 112485797063762
local RAIN = 5911952995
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
local DING = 9126073001 -- a small clear bell
local CHIME = 9116394545
local CHIMES = { 9116394876, 9116395089 }
local BELL_TREE = 9119447936 -- a glittering run, 5 s
local JINGLE = 9113849492 -- coins in a hand
local JINGLES = { 9113849445, 9113849651 }
local ANVIL = 9113445305
local FANFARE = 1845287239
local APPLAUSE = 9113137529

local SoundConfig: { [string]: SoundDef } = {
	Click = { Layers = { { Id = CLICK, Volume = 0.35, Speed = 1.1 } }, Vary = 0.05 },
	Pick = { Layers = { { Id = POP, Volume = 0.3, Speed = 1.5 } }, Vary = 0.06 },
	No = { Layers = { { Id = ERROR, Volume = 0.35, Speed = 0.9 } }, Rest = 0.25 },
	Sit = { Layers = { { Id = WHOOSH, Volume = 0.3, Speed = 0.75 } } },
	Stand = { Layers = { { Id = WHOOSH, Volume = 0.3, Speed = 1.1 } } },

	Place = {
		Layers = {
			{ Id = BEAM, Or = BEAMS, Volume = 0.6, Speed = 1.05 },
			{ Id = POP, Volume = 0.35, Speed = 0.95, Delay = 0.03, Climbs = true },
		},
		Vary = 0.05,
		Climb = 2.5,
	},
	-- A handful of stones, and stones put back
	Dig = {
		Layers = {
			{ Id = PEBBLE, Or = PEBBLES, Volume = 0.55, Speed = 1.1 },
			{ Id = POP, Volume = 0.16, Speed = 0.8, Climbs = true },
		},
		Vary = 0.08,
		Rest = 0.07,
		Climb = 0.7,
	},
	-- The people got a piece of rock out
	DigOut = {
		Layers = {
			{ Id = ROCK, Or = ROCKS, Volume = 0.5, Speed = 1.05 },
			{ Id = DING, Volume = 0.07, Speed = 0.8, Delay = 0.05, Climbs = true },
		},
		Vary = 0.07,
		Rest = 0.12,
		Climb = 2.2,
	},
	Fill = {
		Layers = {
			{ Id = PEBBLE, Or = PEBBLES, Volume = 0.5, Speed = 0.7 },
			{ Id = POP, Volume = 0.22, Speed = 0.6, Delay = 0.06 },
		},
		Vary = 0.12,
		Rest = 0.08,
	},
	Undo = { Layers = { { Id = WHOOSH, Volume = 0.3, Speed = 1.7 } }, Vary = 0.05 },
	Secret = {
		Layers = {
			{ Id = BOULDER, Volume = 0.4, Speed = 1.2 },
			{ Id = CHIME, Or = CHIMES, Volume = 0.5, Speed = 1.1, Delay = 0.06 },
			{ Id = COINS, Volume = 0.3, Speed = 1.25, Delay = 0.12 },
		},
		Vary = 0.04,
		Rest = 0.2,
	},
	Built = {
		Layers = {
			{ Id = MALLET, Volume = 0.45, Speed = 1.05 },
			{ Id = MALLET, Volume = 0.55, Speed = 1.2, Delay = 0.11 },
			{ Id = DING, Volume = 0.22, Speed = 0.9, Delay = 0.2, Climbs = true },
		},
		Vary = 0.02,
		Rest = 0.15,
		Climb = 4,
	},
	-- A wonder or something of the kingdom's
	BuiltBig = {
		Layers = {
			{ Id = DEEP, Volume = 0.7, Speed = 0.8 },
			{ Id = BEAM, Or = BEAMS, Volume = 0.6, Speed = 0.7, Delay = 0.05 },
			{ Id = LEVEL_UP, Volume = 0.45, Speed = 1, Delay = 0.2 },
			{ Id = BELL_TREE, Volume = 0.35, Speed = 1.1, Delay = 0.35 },
		},
		Rest = 1,
		Duck = 3,
	},
	-- A house gets its next level: set down, then three notes up
	Rose = {
		Layers = {
			{ Id = BEAM, Or = BEAMS, Volume = 0.55, Speed = 0.8 },
			{ Id = WHOOSH, Volume = 0.25, Speed = 1.3 },
			{ Id = DING, Volume = 0.3, Speed = 0.794, Delay = 0.1 },
			{ Id = DING, Volume = 0.32, Speed = 1, Delay = 0.19 },
			{ Id = DING, Volume = 0.36, Speed = 1.189, Delay = 0.28 },
		},
		Rest = 0.25,
	},
	Repaired = {
		Layers = {
			{ Id = MALLET, Volume = 0.45, Speed = 1.3 },
			{ Id = DING, Volume = 0.16, Speed = 1.1, Delay = 0.1 },
		},
		Vary = 0.06,
		Rest = 0.1,
	},
	Removed = { Layers = { { Id = WHOOSH, Volume = 0.4, Speed = 1.4 } }, Vary = 0.05 },
	Broken = {
		Layers = {
			{ Id = RUBBLE, Volume = 0.6, Speed = 0.95 },
			{ Id = BOULDER, Volume = 0.4, Speed = 0.8 },
		},
		Vary = 0.08,
		Rest = 0.15,
	},
	Arrived = { Layers = { { Id = POP, Volume = 0.22, Speed = 1.9 } }, Vary = 0.15, Rest = 0.3 },
	Left = { Layers = { { Id = POP, Volume = 0.25, Speed = 0.6 } }, Vary = 0.05, Rest = 0.5 },

	-- Volume follows how hard the landing was.
	Quake = {
		Layers = {
			{ Id = CRUMBLE, Volume = 0.6, Speed = 1.1 },
			{ Id = RUBBLE, Volume = 0.5, Speed = 0.7, Delay = 0.08 },
		},
		Vary = 0.06,
		Rest = 0.6,
	},

	-- The golem's own weight. Loudness and pitch follow its size and speed.
	StepStone = {
		Layers = {
			{ Id = PEBBLE, Or = PEBBLES, Volume = 0.42, Speed = 0.62 },
			{ Id = DEEP, Volume = 0.3, Speed = 1 },
		},
		Vary = 0.06,
		Rest = 0.1,
	},
	StepSoft = {
		Layers = {
			{ Id = PEBBLE, Or = PEBBLES, Volume = 0.26, Speed = 0.48 },
			{ Id = DEEP, Volume = 0.32, Speed = 0.85 },
		},
		Vary = 0.06,
		Rest = 0.1,
	},
	StepWater = {
		Layers = { { Id = POP, Volume = 0.25, Speed = 0.6 }, { Id = WHOOSH, Volume = 0.22, Speed = 1.6 } },
		Vary = 0.14,
		Rest = 0.1,
	},
	Landed = {
		Layers = {
			{ Id = DEEP, Volume = 0.95, Speed = 0.7 },
			{ Id = BOULDER, Volume = 0.55, Speed = 0.6, Delay = 0.02 },
			{ Id = RUBBLE, Volume = 0.35, Speed = 1, Delay = 0.1 },
		},
		Vary = 0.05,
		Rest = 0.25,
	},
	-- The whole golem gets bigger
	Grown = {
		Layers = {
			{ Id = CRUMBLE, Volume = 0.6, Speed = 0.85 },
			{ Id = DEEP, Volume = 0.8, Speed = 0.6, Delay = 0.1 },
			{ Id = BELL_TREE, Volume = 0.4, Speed = 0.9, Delay = 0.3 },
		},
		Rest = 2,
		Duck = 3,
	},
	-- Rock is packed onto the body
	Packed = {
		Layers = {
			{ Id = BOULDER, Volume = 0.6, Speed = 0.75 },
			{ Id = DEEP, Volume = 0.45, Speed = 0.9, Delay = 0.03 },
			{ Id = DING, Volume = 0.12, Speed = 0.7, Delay = 0.08, Climbs = true },
		},
		Vary = 0.04,
		Rest = 0.1,
		Climb = 2.5,
	},
	-- Goods or coins come in
	Collect = {
		Layers = {
			{ Id = JINGLE, Or = JINGLES, Volume = 0.5, Speed = 1.05 },
			{ Id = COINS, Volume = 0.35, Speed = 1, Delay = 0.06, Climbs = true },
			{ Id = DING, Volume = 0.2, Speed = 1, Delay = 0.14, Climbs = true },
		},
		Vary = 0.02,
		Rest = 0.12,
		Climb = 3,
	},
	Ribbon = {
		Layers = {
			{ Id = WHOOSH, Volume = 0.35, Speed = 1.35 },
			{ Id = DING, Volume = 0.25, Speed = 1.189, Delay = 0.12 },
		},
		Rest = 0.4,
	},
	-- Something new opens
	Unlocked = {
		Layers = {
			{ Id = DEEP, Volume = 0.7, Speed = 0.75 },
			{ Id = LEVEL_UP, Volume = 0.55, Speed = 1, Delay = 0.05 },
			{ Id = DING, Volume = 0.3, Speed = 0.794, Delay = 0.18 },
			{ Id = DING, Volume = 0.3, Speed = 1, Delay = 0.28 },
			{ Id = DING, Volume = 0.32, Speed = 1.189, Delay = 0.38 },
			{ Id = DING, Volume = 0.36, Speed = 1.587, Delay = 0.48 },
			{ Id = BELL_TREE, Volume = 0.35, Speed = 1, Delay = 0.55 },
		},
		Rest = 1,
		Duck = 3.5,
	},
	Trumpets = {
		Layers = {
			{ Id = DEEP, Volume = 0.8, Speed = 0.7 },
			{ Id = FANFARE, Volume = 0.6, Speed = 1, Delay = 0.1 },
			{ Id = APPLAUSE, Volume = 0.25, Speed = 1.1, Delay = 0.8 },
		},
		Rest = 4,
		Duck = 5.5,
	},
	Warning = { Layers = { { Id = ERROR, Volume = 0.4, Speed = 0.7 } }, Rest = 6 },
	Request = {
		Layers = { { Id = POP, Volume = 0.3, Speed = 1.35 }, { Id = POP, Volume = 0.3, Speed = 1.7, Delay = 0.12 } },
	},
	Cheer = {
		Layers = {
			{ Id = COINS, Volume = 0.4, Speed = 1 },
			{ Id = LEVEL_UP, Volume = 0.35, Speed = 1.25, Delay = 0.1 },
			{ Id = POP, Volume = 0.25, Speed = 1.7, Delay = 0.25 },
		},
		Rest = 0.5,
	},
	BigCheer = {
		Layers = {
			{ Id = LEVEL_UP, Volume = 0.6, Speed = 0.9 },
			{ Id = COINS, Volume = 0.45, Speed = 0.9, Delay = 0.2 },
			{ Id = LEVEL_UP, Volume = 0.35, Speed = 1.35, Delay = 0.45 },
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
			{ Id = BOULDER, Volume = 0.7, Speed = 0.9 },
			{ Id = DEEP, Volume = 0.55, Speed = 1.1 },
		},
		Vary = 0.1,
		Rest = 0.05,
	},
	BattleClank = {
		Layers = { { Id = ANVIL, Volume = 0.45, Speed = 0.9 }, { Id = BOULDER, Volume = 0.3, Speed = 1.3 } },
		Vary = 0.08,
		Rest = 0.08,
	},
	BattleWindUp = { Layers = { { Id = WHOOSH, Volume = 0.35, Speed = 0.6 } }, Vary = 0.05 },
	BattleStomp = {
		Layers = {
			{ Id = DEEP, Volume = 1, Speed = 0.65 },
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
			{ Id = DEEP, Volume = 0.9, Speed = 0.55 },
			{ Id = CRUMBLE, Volume = 0.6, Speed = 1, Delay = 0.05 },
			{ Id = COINS, Volume = 0.35, Speed = 1.4, Delay = 0.25 },
		},
	},
	BattleFall = { Layers = { { Id = WHOOSH, Volume = 0.6, Speed = 0.4 } } },
	BattleBack = { Layers = { { Id = COINS, Volume = 0.3, Speed = 1.2 } } },
	BattleReady = { Layers = { { Id = POP, Volume = 0.16, Speed = 1.7 } }, Rest = 0.1 },
	BattleEdge = { Layers = { { Id = ERROR, Volume = 0.3, Speed = 0.8 } }, Rest = 1.5 },
	BattleTick = { Layers = { { Id = CLICK, Volume = 0.35, Speed = 0.8 } }, Rest = 0.5 },
	BattleStart = {
		Layers = {
			{ Id = LEVEL_UP, Volume = 0.5, Speed = 1.1 },
			{ Id = SHIELD, Volume = 0.4, Speed = 0.7, Delay = 0.1 },
		},
	},
	BattleWin = {
		Layers = {
			{ Id = FANFARE, Volume = 0.6, Speed = 1 },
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
