--!strict
-- Central tuning values. Keep all balance numbers here, not scattered in services.
local GameConfig = {
	StartingCoins = 50,
	MaxPlotsPerServer = 8,
	ShieldDurationSeconds = 60,
	ShieldCooldownSeconds = 120,
}

return table.freeze(GameConfig)
