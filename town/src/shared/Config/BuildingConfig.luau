--!strict
-- What the tiny people can build. Effects are per second at full health unless noted.
local Types = require(script.Parent.Parent.Types)

export type Building = {
	Name: string,
	Description: string, -- at most about 60 characters: it sits on a phone card
	Cost: { [Types.ResourceId]: number },
	BuildSeconds: number,
	UnlockPopulation: number,
	Order: number,
	Housing: number?,
	Capacity: { [Types.ResourceId]: number }?,
	-- Output while the body does the thing. The sensor value (0..1) and the district's share scale it.
	Makes: { Resource: Types.ResourceId, From: "Sun" | "Rain" | "Speed" | "Submerged" | "Cold" | "Always", Rate: number }?,
	Mood: number?, -- steady push on mood
	RestMood: number?, -- extra mood while the body is still
	QuakeGuard: number?, -- share of quake damage removed from its own district
	FloodDrain: number?, -- flood removed per second, town-wide
	TradeBonus: number?, -- extra goods per second while a bridge is open
	Fragile: number, -- multiplies quake damage
}

local BuildingConfig: { [string]: Building } = {
	Hut = {
		Name = "Hut",
		Description = "Home for 4.",
		Cost = { Wood = 8 },
		BuildSeconds = 4,
		UnlockPopulation = 0,
		Order = 1,
		Housing = 4,
		Fragile = 1,
	},
	RainBarrel = {
		Name = "Rain Barrel",
		Description = "Fills with water when you stand in the rain.",
		Cost = { Wood = 6 },
		BuildSeconds = 4,
		UnlockPopulation = 0,
		Order = 2,
		Capacity = { Water = 40 },
		Makes = { Resource = "Water", From = "Rain", Rate = 2.4 },
		Fragile = 0.7,
	},
	Farm = {
		Name = "Farm",
		Description = "Grows food while the sun is on you.",
		Cost = { Wood = 10 },
		BuildSeconds = 6,
		UnlockPopulation = 0,
		Order = 3,
		Capacity = { Food = 20 },
		Makes = { Resource = "Food", From = "Sun", Rate = 0.7 },
		Fragile = 0.5,
	},
	Storehouse = {
		Name = "Storehouse",
		Description = "Holds more of everything.",
		Cost = { Wood = 14 },
		BuildSeconds = 6,
		UnlockPopulation = 6,
		Order = 4,
		Capacity = { Water = 25, Food = 40, Wood = 40, Ore = 30 },
		Fragile = 0.8,
	},
	Windmill = {
		Name = "Windmill",
		Description = "Run! The wind you make grinds food.",
		Cost = { Wood = 18 },
		BuildSeconds = 8,
		UnlockPopulation = 8,
		Order = 5,
		Makes = { Resource = "Food", From = "Speed", Rate = 1.6 },
		Fragile = 1.2,
	},
	Springs = {
		Name = "Spring Posts",
		Description = "Softens quakes for this part of town.",
		Cost = { Wood = 12, Ore = 6 },
		BuildSeconds = 6,
		UnlockPopulation = 10,
		Order = 6,
		QuakeGuard = 0.6,
		Fragile = 0,
	},
	Dock = {
		Name = "Dock",
		Description = "Catches fish while you swim.",
		Cost = { Wood = 16 },
		BuildSeconds = 7,
		UnlockPopulation = 12,
		Order = 7,
		FloodDrain = 0.02,
		Makes = { Resource = "Food", From = "Submerged", Rate = 2.2 },
		Fragile = 0.8,
	},
	Square = {
		Name = "Town Square",
		Description = "Festivals start here when you sit still.",
		Cost = { Wood = 20, Ore = 4 },
		BuildSeconds = 8,
		UnlockPopulation = 16,
		Order = 8,
		Mood = 0.04,
		RestMood = 0.2,
		Fragile = 0.6,
	},
	Cottage = {
		Name = "Tall House",
		Description = "Home for 10.",
		Cost = { Wood = 26, Ore = 10 },
		BuildSeconds = 10,
		UnlockPopulation = 20,
		Order = 9,
		Housing = 10,
		Fragile = 1.3,
	},
	IceMine = {
		Name = "Ice Mine",
		Description = "Digs ore while you stand in the cold.",
		Cost = { Wood = 24 },
		BuildSeconds = 9,
		UnlockPopulation = 24,
		Order = 10,
		Makes = { Resource = "Ore", From = "Cold", Rate = 0.8 },
		Fragile = 0.5,
	},
	Lantern = {
		Name = "Lantern Tower",
		Description = "Lights the night and lifts the mood.",
		Cost = { Wood = 18, Ore = 14 },
		BuildSeconds = 9,
		UnlockPopulation = 28,
		Order = 11,
		Mood = 0.12,
		Fragile = 1.4,
	},
	BridgeHouse = {
		Name = "Bridge House",
		Description = "Trade more with towns you stand beside.",
		Cost = { Wood = 30, Ore = 16 },
		BuildSeconds = 10,
		UnlockPopulation = 34,
		Order = 12,
		TradeBonus = 0.8,
		Fragile = 0.8,
	},
}

for _, building in BuildingConfig do
	table.freeze(building)
end

return table.freeze(BuildingConfig)
