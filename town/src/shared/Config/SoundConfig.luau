--!strict
-- Sounds from the Roblox audio library: the same few recordings as Sky Orchard, turned into different sounds by
-- pitch, volume and layering. Loops have one layer.
export type Layer = {
	Id: number,
	Volume: number,
	Speed: number, -- pitch
	Delay: number?, -- seconds after the first layer
}

export type SoundDef = {
	Layers: { Layer },
	Vary: number?, -- each time a little higher or lower, up to this share
	Rest: number?, -- seconds before it may play again
	Looped: boolean?,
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

local SoundConfig: { [string]: SoundDef } = {
	Click = { Layers = { { Id = CLICK, Volume = 0.35, Speed = 1.1 } }, Vary = 0.05 },
	Pick = { Layers = { { Id = POP, Volume = 0.3, Speed = 1.5 } }, Vary = 0.06 },
	No = { Layers = { { Id = ERROR, Volume = 0.35, Speed = 0.9 } }, Rest = 0.25 },
	Sit = { Layers = { { Id = WHOOSH, Volume = 0.3, Speed = 0.75 } } },
	Stand = { Layers = { { Id = WHOOSH, Volume = 0.3, Speed = 1.1 } } },

	Place = {
		Layers = { { Id = POP, Volume = 0.6, Speed = 0.8 }, { Id = POP, Volume = 0.35, Speed = 1.25, Delay = 0.08 } },
		Vary = 0.08,
	},
	Built = {
		Layers = { { Id = POP, Volume = 0.5, Speed = 1.1 }, { Id = COINS, Volume = 0.2, Speed = 1.3, Delay = 0.1 } },
		Vary = 0.1,
		Rest = 0.1,
	},
	Repaired = { Layers = { { Id = SHIELD, Volume = 0.4, Speed = 1.35 } }, Vary = 0.08, Rest = 0.1 },
	Removed = { Layers = { { Id = WHOOSH, Volume = 0.4, Speed = 1.4 } }, Vary = 0.05 },
	Broken = { Layers = { { Id = SHIELD, Volume = 0.5, Speed = 0.6 } }, Vary = 0.12, Rest = 0.15 },
	Arrived = { Layers = { { Id = POP, Volume = 0.22, Speed = 1.9 } }, Vary = 0.15, Rest = 0.3 },
	Left = { Layers = { { Id = POP, Volume = 0.25, Speed = 0.6 } }, Vary = 0.05, Rest = 0.5 },

	-- Volume follows how hard the landing was.
	Quake = {
		Layers = {
			{ Id = WHOOSH, Volume = 0.9, Speed = 0.35 },
			{ Id = SHIELD, Volume = 0.6, Speed = 0.35, Delay = 0.04 },
		},
		Vary = 0.08,
		Rest = 0.4,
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

	RainLoop = { Layers = { { Id = RAIN, Volume = 0.45, Speed = 1 } }, Looped = true },
	Music = { Layers = { { Id = MUSIC, Volume = 0.2, Speed = 1 } }, Looped = true },
	NightMusic = { Layers = { { Id = NIGHT_MUSIC, Volume = 0.2, Speed = 1 } }, Looped = true },
}

for _, def in SoundConfig do
	for _, layer in def.Layers do
		table.freeze(layer)
	end
	table.freeze(def.Layers)
	table.freeze(def)
end

return table.freeze(SoundConfig)
