--!strict
-- Rarity tiers. StockChance = chance a seed of this rarity appears in a Seed Stall restock;
-- StockMin/StockMax = how many each player may buy from that restock.
export type Rarity = {
	Name: string,
	Order: number,
	Color: Color3,
	StockChance: number,
	StockMin: number,
	StockMax: number,
	Glow: boolean,
	Sparkles: boolean,
}

local function rarity(
	name: string,
	order: number,
	color: Color3,
	chance: number,
	min: number,
	max: number,
	glow: boolean,
	sparkles: boolean
): Rarity
	return table.freeze({
		Name = name,
		Order = order,
		Color = color,
		StockChance = chance,
		StockMin = min,
		StockMax = max,
		Glow = glow,
		Sparkles = sparkles,
	})
end

local RarityConfig: { [string]: Rarity } = {
	Common = rarity("Common", 1, Color3.fromRGB(190, 196, 204), 1, 4, 8, false, false),
	Uncommon = rarity("Uncommon", 2, Color3.fromRGB(110, 214, 120), 0.85, 2, 5, false, false),
	Rare = rarity("Rare", 3, Color3.fromRGB(80, 160, 255), 0.55, 1, 3, false, false),
	Epic = rarity("Epic", 4, Color3.fromRGB(180, 100, 255), 0.3, 1, 2, true, false),
	Legendary = rarity("Legendary", 5, Color3.fromRGB(255, 190, 60), 0.12, 1, 1, true, true),
	Mythic = rarity("Mythic", 6, Color3.fromRGB(255, 80, 150), 0.04, 1, 1, true, true),
}

return table.freeze(RarityConfig)
