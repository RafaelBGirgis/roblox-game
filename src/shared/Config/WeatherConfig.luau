--!strict
-- Server-wide weather. Between weather events the sky is Clear for a random time. While a weather
-- event runs, every growing (not yet ripe, not yet mutated) plant rolls ChancePerRoll each RollIntervalSeconds.
-- At night every growing plant also rolls StarlitChancePerRoll for the Starlit mutation.
export type WeatherType = {
	Id: string,
	DisplayName: string,
	Description: string,
	DurationSeconds: number,
	Mutation: string,
	ChancePerRoll: number,
	Weight: number,
}

local WeatherConfig = {
	ClearSecondsMin = 120,
	ClearSecondsMax = 210,
	RollIntervalSeconds = 5,
	StarlitChancePerRoll = 0.004,

	Types = {
		Rain = table.freeze({
			Id = "Rain",
			DisplayName = "Sky Shower",
			Description = "Growing Sprouts may turn Rainy (x1.5)!",
			DurationSeconds = 60,
			Mutation = "Rainy",
			ChancePerRoll = 0.07,
			Weight = 5,
		}),
		Snow = table.freeze({
			Id = "Snow",
			DisplayName = "Frost Drift",
			Description = "Growing Sprouts may turn Frostbitten (x2)!",
			DurationSeconds = 50,
			Mutation = "Frostbitten",
			ChancePerRoll = 0.05,
			Weight = 3,
		}),
		Gold = table.freeze({
			Id = "Gold",
			DisplayName = "Gilded Breeze",
			Description = "Growing Sprouts may turn Gilded (x5)!",
			DurationSeconds = 40,
			Mutation = "Gilded",
			ChancePerRoll = 0.04,
			Weight = 1,
		}),
	} :: { [string]: WeatherType },
	-- Bloom Festival: every weekend (UTC). Weekday numbers follow os.date("!*t").wday (1 = Sunday).
	FestivalWeekdays = { [1] = true, [7] = true } :: { [number]: boolean },
	FestivalMutationMultiplier = 1.5,
	FestivalForce = false, -- true = festival always on (testing)
}

table.freeze(WeatherConfig.Types)
return table.freeze(WeatherConfig)
