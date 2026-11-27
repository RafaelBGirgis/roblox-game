--!strict
-- Island upgrades. Costs[n] is the price of going from level n-1 to level n; #Costs is the max level.
-- Soil/Pedestals: Base unlocked + 1 per level. Growth: each level cuts grow time by GrowthPercentPerLevel.
export type Upgrade = {
	Id: string,
	DisplayName: string,
	Description: string,
	Costs: { number },
}

local UpgradeConfig = {
	BaseSoil = 4,
	BasePedestals = 4,
	GrowthPercentPerLevel = 0.1,
	PassPedestals = 4, -- extra pedestals from the Extra Pedestals game pass (built beyond the upgradeable 12)
	TotalPedestals = 16, -- physical pedestals built on every island
	TotalSoil = 12,

	Upgrades = {
		Soil = table.freeze({
			Id = "Soil",
			DisplayName = "More Soil",
			Description = "Unlock another soil tile.",
			Costs = table.freeze({ 100, 300, 800, 2_000, 5_000, 12_000, 30_000, 75_000 }),
		}),
		Pedestals = table.freeze({
			Id = "Pedestals",
			DisplayName = "More Pedestals",
			Description = "Unlock another pedestal.",
			Costs = table.freeze({ 150, 450, 1_200, 3_000, 8_000, 20_000, 50_000, 120_000 }),
		}),
		Growth = table.freeze({
			Id = "Growth",
			DisplayName = "Faster Growth",
			Description = "Seeds grow 10% faster.",
			Costs = table.freeze({ 500, 2_500, 10_000, 40_000, 150_000 }),
		}),
		Sprite = table.freeze({
			Id = "Sprite",
			DisplayName = "Orchard Sprite",
			Description = "A helper that harvests ripe plants and replants them.",
			Costs = table.freeze({ 2_000 }),
		}),
		-- Automation: expensive one-time helpers (like every upgrade, a rebirth resets them).
		Courier = table.freeze({
			Id = "Courier",
			DisplayName = "Seed Courier",
			Description = "Buys the seed your Sprite needs when you run out (Rare or lower, +25% price).",
			Costs = table.freeze({ 40_000 }),
		}),
		Porter = table.freeze({
			Id = "Porter",
			DisplayName = "Pedestal Porter",
			Description = "Puts harvested Sprouts on free pedestals and swaps in better ones.",
			Costs = table.freeze({ 90_000 }),
		}),
		Cart = table.freeze({
			Id = "Cart",
			DisplayName = "Market Cart",
			Description = "Sells spare plain Sprouts that are too weak for your pedestals.",
			Costs = table.freeze({ 200_000 }),
		}),
		-- Land: the one upgrade a rebirth keeps (decorations are kept too, and they stand on it).
		Land = table.freeze({
			Id = "Land",
			DisplayName = "Bigger Island",
			Description = "Widens your island with a new terrace: more room and more decorations. Kept through rebirths.",
			Costs = table.freeze({ 25_000, 120_000, 500_000 }),
		}),
	} :: { [string]: Upgrade },

	Order = { "Soil", "Pedestals", "Growth", "Land", "Sprite", "Courier", "Porter", "Cart" },
	SpriteIntervalSeconds = 4, -- the sprite handles one ripe plant this often
	-- Automation tuning
	CourierPriceMultiplier = 1.25, -- convenience fee on seeds the courier buys
	CourierMaxRarity = "Rare", -- dearer seeds stay limited by the Seed Stall's stock
	AutomationIntervalSeconds = 3, -- the porter and cart each act once per island this often
	CartSalesPerTick = 3,
}

table.freeze(UpgradeConfig.Upgrades)
table.freeze(UpgradeConfig.Order)
return table.freeze(UpgradeConfig)
