--!strict
-- How weather looks on screen. Rates are particles per second and are cut on touch devices.
local WeatherConfig = {
	TouchShare = 0.45, -- of every rate, on phones and tablets

	RainRate = 520,
	RainSpeed = 120,
	RainSplashRate = 70, -- where drops hit the ground around the player
	SplashRadius = 34,
	SnowRate = 90,
	SnowFrom = 55, -- height of the body where the first flakes fall
	FireflyRate = 7,

	WindFrom = 0.68, -- share of running speed where streaks begin
	WindStreaks = 9,
	SwimSprayRate = 60,
	EntrySplash = 45, -- droplets for a fast plunge
	Rings = 5,
}

return table.freeze(WeatherConfig)
