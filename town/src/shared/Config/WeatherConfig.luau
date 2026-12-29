--!strict
-- How weather looks on screen. Rates are particles per second and are cut on touch devices.
local WeatherConfig = {
	TouchShare = 0.45, -- of every rate, on phones and tablets
	LowShare = 0.5, -- and of that, while the picture is drawn at Low

	RainRate = 520,
	RainSpeed = 120,
	RainSplashRate = 70, -- where drops hit the ground around the player
	SplashRadius = 34,
	SnowRate = 90,
	SnowBelow = 45, -- the first flakes fall this far below where it gets cold
	FireflyRate = 7,

	WindFrom = 0.68, -- share of running speed where streaks begin
	WindStreaks = 9,
	WindWay = Vector3.new(-0.27, 0, 0.963), -- where the wind of the Windy Downs blows to; the grass there leans the same way
	SwimSprayRate = 60,
	EntrySplash = 45, -- droplets for a fast plunge
	Rings = 5,
	RingStrength = 0.14, -- how much of a ring on the water is seen at most, 0..1
}

return table.freeze(WeatherConfig)
