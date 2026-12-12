--!strict
-- Sounds from the Roblox Creator Store audio library (free, verified uploads). Played by the client
-- SoundController; the server asks for one with the "Effect" remote.
export type SoundDef = { Id: number, Volume: number, Looped: boolean? }

local SoundConfig: { [string]: SoundDef } = {
	Click = { Id = 88442833509532, Volume = 0.5 },
	Error = { Id = 87519554692663, Volume = 0.5 },
	Coins = { Id = 135483737426662, Volume = 0.45 },
	Pop = { Id = 140323850218372, Volume = 0.6 },
	Whoosh = { Id = 138890894929151, Volume = 0.6 },
	Shield = { Id = 135542215299934, Volume = 0.6 },
	LevelUp = { Id = 112485797063762, Volume = 0.55 },
	Alarm = { Id = 87519554692663, Volume = 0.8 },
	RainLoop = { Id = 5911952995, Volume = 0.35, Looped = true },
	Music = { Id = 140195397978848, Volume = 0.25, Looped = true },
	NightMusic = { Id = 108148456754148, Volume = 0.22, Looped = true }, -- "Soft Tranquility" (APM library)
}

for _, def in SoundConfig do
	table.freeze(def)
end

return table.freeze(SoundConfig)
