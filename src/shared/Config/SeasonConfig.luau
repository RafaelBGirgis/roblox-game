--!strict
-- Seasonal events. Each runs during its featured seasonal seed's window (SeedConfig Season), so the event
-- and the limited seed always line up. While active: falling particles in the sky, a HUD status line, a
-- start announcement, and one mutation is BoostMultiplier times as likely.
export type SeasonEvent = {
	Id: string,
	DisplayName: string,
	SeedId: string, -- window comes from this seed's Season
	BoostMutation: string,
	BoostMultiplier: number,
	ParticleColors: { Color3 },
	ParticleSize: number,
	FallSpeed: number, -- studs/s
	Spin: boolean,
}

local list: { SeasonEvent } = {
	{
		Id = "HarvestWinds",
		DisplayName = "Harvest Winds",
		SeedId = "MaplePuff",
		BoostMutation = "Rainy",
		BoostMultiplier = 1.5,
		ParticleColors = { Color3.fromRGB(235, 120, 50), Color3.fromRGB(220, 170, 60), Color3.fromRGB(190, 70, 40) },
		ParticleSize = 0.6,
		FallSpeed = 5,
		Spin = true,
	},
	{
		Id = "Frostfall",
		DisplayName = "Frostfall",
		SeedId = "Frostberry",
		BoostMutation = "Frostbitten",
		BoostMultiplier = 1.5,
		ParticleColors = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(220, 240, 255) },
		ParticleSize = 0.35,
		FallSpeed = 4,
		Spin = false,
	},
	{
		Id = "BlossomBreeze",
		DisplayName = "Blossom Breeze",
		SeedId = "Blossomling",
		BoostMutation = "Gilded",
		BoostMultiplier = 1.5,
		ParticleColors = { Color3.fromRGB(255, 170, 210), Color3.fromRGB(255, 220, 235) },
		ParticleSize = 0.45,
		FallSpeed = 3,
		Spin = true,
	},
	{
		Id = "Sunburst",
		DisplayName = "Sunburst Summer",
		SeedId = "SunburstMelon",
		BoostMutation = "Starlit",
		BoostMultiplier = 1.5,
		ParticleColors = { Color3.fromRGB(255, 230, 140), Color3.fromRGB(255, 200, 90) },
		ParticleSize = 0.3,
		FallSpeed = 1.5,
		Spin = false,
	},
}

local byId: { [string]: SeasonEvent } = {}
for _, event in list do
	table.freeze(event.ParticleColors)
	byId[event.Id] = table.freeze(event)
end

return table.freeze({
	List = table.freeze(list),
	ById = table.freeze(byId),
})
