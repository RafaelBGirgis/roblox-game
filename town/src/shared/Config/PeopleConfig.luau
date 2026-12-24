--!strict
-- The four ranks of people. Goods are per person and minute; services are met by a building in range of the home.
export type Rank = {
	Name: string,
	Level: number, -- of their house
	PerHouse: number,
	Coins: number, -- per person and minute with every need met
	Goods: { [string]: number },
	Services: { string },
	Rise: { Cost: { [string]: number }, Coins: number, Seconds: number }?, -- to the next rank, after all needs are met this long
}

local PeopleConfig: { [string]: Rank } = {
	Settlers = {
		Name = "Settlers",
		Level = 1,
		PerHouse = 4,
		Coins = 0.5,
		Goods = { Water = 0.15, Food = 0.15 },
		Services = { "Market" },
		Rise = { Cost = { Planks = 8, Stone = 4 }, Coins = 20, Seconds = 60 },
	},
	Crafters = {
		Name = "Crafters",
		Level = 2,
		PerHouse = 7,
		Coins = 0.9,
		Goods = { Water = 0.12, Food = 0.12, Bread = 0.08, Cloth = 0.04, Soap = 0.03 },
		Services = { "Market", "Tavern", "School" },
		Rise = { Cost = { Bricks = 12, Tools = 3 }, Coins = 60, Seconds = 90 },
	},
	Guildfolk = {
		Name = "Guildfolk",
		Level = 3,
		PerHouse = 10,
		Coins = 1.5,
		Goods = { Water = 0.12, Bread = 0.08, Cloth = 0.04, Soap = 0.03, Stew = 0.06, Ale = 0.06, Tools = 0.012 },
		Services = { "Market", "Tavern", "School", "Bathhouse", "EchoHall" },
		Rise = { Cost = { Bricks = 20, Tools = 8, Jewels = 1 }, Coins = 200, Seconds = 120 },
	},
	Courtiers = {
		Name = "Courtiers",
		Level = 4,
		PerHouse = 14,
		Coins = 2.6,
		Goods = {
			Water = 0.12,
			Bread = 0.08,
			Cloth = 0.05,
			Soap = 0.04,
			Stew = 0.06,
			Ale = 0.06,
			Tools = 0.012,
			Jewels = 0.008,
		},
		Services = { "Market", "Tavern", "School", "Bathhouse", "EchoHall", "Keep" },
	},
}

-- "Food" in Goods is either of these, whichever there is more of
return table.freeze({
	Order = { "Settlers", "Crafters", "Guildfolk", "Courtiers" },
	Ranks = PeopleConfig,
	Food = { "Mushrooms", "Fish" },
})
