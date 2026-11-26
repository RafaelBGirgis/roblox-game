--!strict
-- Game passes and developer products. Ids are 0 until they are created on the Creator Dashboard;
-- anything with Id 0 is hidden in the store UI and never granted.
-- Rule: never sell direct power over other players.
export type Item = {
	Key: string,
	Id: number,
	DisplayName: string,
	Description: string,
	PriceLabel: string, -- shown only as a hint; the real price comes from Roblox
}

local MonetizationConfig = {
	GamePasses = {
		IncomeBoost = table.freeze({
			Key = "IncomeBoost",
			Id = 0,
			DisplayName = "Double Income",
			Description = "All your pedestals earn 2x coins forever.",
			PriceLabel = "R$ 199",
		}),
		ExtraPedestals = table.freeze({
			Key = "ExtraPedestals",
			Id = 0,
			DisplayName = "Extra Pedestal Row",
			Description = "Unlocks 4 bonus pedestals on your island.",
			PriceLabel = "R$ 149",
		}),
	} :: { [string]: Item },

	Products = {
		SeedRestock = table.freeze({
			Key = "SeedRestock",
			Id = 0,
			DisplayName = "Personal Restock",
			Description = "Refill your Seed Stall stock right now.",
			PriceLabel = "R$ 25",
		}),
		InstantShield = table.freeze({
			Key = "InstantShield",
			Id = 0,
			DisplayName = "Instant Shield",
			Description = "Fully charge your Bloom Shield and raise it now.",
			PriceLabel = "R$ 15",
		}),
	} :: { [string]: Item },

	IncomeBoostMultiplier = 2,
}

table.freeze(MonetizationConfig.GamePasses)
table.freeze(MonetizationConfig.Products)
return table.freeze(MonetizationConfig)
