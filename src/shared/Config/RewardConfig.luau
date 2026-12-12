--!strict
-- Daily rewards and Sprout Index bonuses.
-- Daily: claim once per UTC day. Claiming on consecutive days advances the streak; missing a day
-- restarts it at day 1. The 7 rewards loop. Coin rewards scale with the rebirth multiplier.
-- Index: the first time you own each seed × mutation combination you get IndexBonusMultiplier × the
-- seed's price × the mutation multiplier in coins.
export type DailyReward = { Coins: number?, Seeds: { [string]: number }? }

local RewardConfig = {
	DailyRewards = table.freeze({
		table.freeze({ Coins = 100 }),
		table.freeze({ Seeds = table.freeze({ Mossling = 2 }) }),
		table.freeze({ Coins = 400 }),
		table.freeze({ Seeds = table.freeze({ Dewdrop = 2 }) }),
		table.freeze({ Coins = 1_500 }),
		table.freeze({ Coins = 500, Seeds = table.freeze({ Pebblepod = 2 }) }),
		table.freeze({ Coins = 3_000, Seeds = table.freeze({ Cloudberry = 1 }) }),
	}) :: { DailyReward },

	IndexBonusMultiplier = 0.25,
	-- Mutation variants tracked by the Index ("Normal" = no mutation), in display order.
	IndexVariants = table.freeze({ "Normal", "Rainy", "Frostbitten", "Gilded", "Starlit" }),
}

return table.freeze(RewardConfig)
