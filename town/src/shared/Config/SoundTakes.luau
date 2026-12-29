--!strict
-- What was measured of the recordings, with Sound.PlaybackLoudness in the running game. Many of them begin with silence or a
-- soft run-up, which makes a step or a hammer sound late.
--   From   seconds into the recording at which it is heard; SoundController starts it there
--   Level  its loudest moment, 0..1000. Times the Volume of a layer, that is how loud the layer is in the game: a step about
--          50 to 120, building about 200, an unlock 250 to 350. The Volume alone says nothing, since recordings differ 80 times.
export type Take = { From: number, Level: number }

local SoundTakes: { [number]: Take } = {
	[9119717523] = { From = 0, Level = 157 },
	[9113402326] = { From = 0, Level = 70 },
	[9119669065] = { From = 0, Level = 151 },
	[9120716870] = { From = 0.16, Level = 348 },
	[9119072674] = { From = 0, Level = 485 },
	[9125635426] = { From = 0.22, Level = 184 },
	[9112854469] = { From = 0, Level = 58 },
	[9118598279] = { From = 0, Level = 300 },
	[9118598469] = { From = 0, Level = 379 },
	[9118598729] = { From = 0, Level = 457 },
	[9118597103] = { From = 0, Level = 380 },
	[9125869504] = { From = 0, Level = 83 },
	[9125869495] = { From = 0, Level = 80 },
	[9125869138] = { From = 0, Level = 72 },
	[9125869107] = { From = 0, Level = 88 },
	[9118617342] = { From = 0.065, Level = 868 },
	[9118587701] = { From = 0.255, Level = 306 },
	[9125893684] = { From = 0.46, Level = 69 },
	[9114036511] = { From = 0.145, Level = 751 },
	[9126267420] = { From = 0, Level = 205 },
	[9120885223] = { From = 0, Level = 290 },
	[9120885460] = { From = 0, Level = 209 },
	[9120885468] = { From = 0, Level = 278 },
	[9120885640] = { From = 0, Level = 270 },
	[9114559697] = { From = 0, Level = 196 },
	[9117042128] = { From = 0.365, Level = 393 },
	[9119447936] = { From = 0.46, Level = 41 },
	[9113849651] = { From = 0, Level = 267 },
	[9113849731] = { From = 0, Level = 212 },
	[9113849722] = { From = 0, Level = 183 },
	[9119668978] = { From = 0, Level = 253 },
	[9120709480] = { From = 0.065, Level = 149 },
	[9113445305] = { From = 0, Level = 186 },
	[1845287239] = { From = 0.28, Level = 213 },
	[9113137529] = { From = 0.44, Level = 387 },
}

for _, take in SoundTakes do
	table.freeze(take)
end

return table.freeze(SoundTakes)
