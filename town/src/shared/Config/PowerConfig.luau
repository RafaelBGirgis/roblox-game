--!strict
-- What makes the golem stronger, bought at the anvil in the camp of the Deep. Level 0 is a new golem.
-- A step costs Cost * Growth ^ level, rounded: goods that round to nothing join in later (DeepSim.PowerCost).
export type Power = {
	Name: string,
	Text: string,
	PerLevel: number, -- share added per level
	MostLevel: number,
	Cost: { [string]: number }, -- of the first level
	Growth: number, -- each level costs this many times the one before
	InBattle: number, -- share of the bonus that counts on Battle Isle
	Order: number,
}

local PowerConfig: { [string]: Power } = {
	Skin = {
		Name = "Thick Skin",
		Text = "More health",
		PerLevel = 0.1,
		MostLevel = 20,
		Cost = { Ore = 6, Stone = 15, Iron = 0.45 },
		Growth = 1.19,
		InBattle = 0.4,
		Order = 1,
	},
	Fists = {
		Name = "Heavy Fists",
		Text = "Harder hits",
		PerLevel = 0.08,
		MostLevel = 20,
		Cost = { Ore = 7, Coal = 8, Tools = 0.4 },
		Growth = 1.19,
		InBattle = 0.3,
		Order = 2,
	},
	Pick = {
		Name = "Sharp Pick",
		Text = "Breaks rock faster and reaches richer veins",
		PerLevel = 0.12,
		MostLevel = 15,
		Cost = { Ore = 8, Wood = 15, Tools = 0.4 },
		Growth = 1.22,
		InBattle = 0,
		Order = 3,
	},
	Bag = {
		Name = "Big Bag",
		Text = "Carries more out of the Deep",
		PerLevel = 0.2,
		MostLevel = 10,
		Cost = { Wood = 20, Stone = 20, Iron = 0.5 },
		Growth = 1.35,
		InBattle = 0,
		Order = 4,
	},
	Core = {
		Name = "Bright Core",
		Text = "Heals faster",
		PerLevel = 0.1,
		MostLevel = 10,
		Cost = { Gems = 1.5, Coal = 10, Jewels = 0.2 },
		Growth = 1.35,
		InBattle = 0.3,
		Order = 5,
	},
}

return table.freeze(PowerConfig)
