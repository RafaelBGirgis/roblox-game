--!strict
-- Rebirth perks. Each rebirth grants StarTokensPerRebirth Star Tokens; perks are bought with them, keep
-- their levels forever (rebirths don't reset them) and each level costs Cost tokens.
export type Perk = {
	Id: string,
	Name: string,
	Description: string, -- "{value}" is replaced with the total effect at the next level
	Cost: number,
	MaxLevel: number,
	PerLevel: number,
	Unit: string, -- how PerLevel is shown: "%", "coins", "tiles"
}

-- Haggler must keep SellPriceFraction x (1 + max bonus) below 1 (0.8 x 1.24 = 0.992), or buying a seed,
-- growing it and selling the plain Sprout would be a guaranteed profit.
local list: { Perk } = {
	-- stylua: ignore start
	{ Id = "RichStart",    Name = "Rich Start",    Description = "Start each rebirth with +{value} coins.",       Cost = 1, MaxLevel = 5, PerLevel = 500,  Unit = "coins" },
	{ Id = "GreenStart",   Name = "Green Start",   Description = "+{value} soil tiles unlocked from the start.",  Cost = 2, MaxLevel = 2, PerLevel = 1,    Unit = "tiles" },
	{ Id = "Haggler",      Name = "Haggler",       Description = "Sell Sprouts for +{value} more.",               Cost = 1, MaxLevel = 3, PerLevel = 0.08, Unit = "%" },
	{ Id = "BloomBattery", Name = "Bloom Battery", Description = "Bloom Shield charges +{value} faster.",         Cost = 1, MaxLevel = 3, PerLevel = 0.20, Unit = "%" },
	{ Id = "Tailwind",     Name = "Tailwind",      Description = "Glide +{value} faster.",                        Cost = 1, MaxLevel = 3, PerLevel = 0.08, Unit = "%" },
	{ Id = "LuckySky",     Name = "Lucky Sky",     Description = "Weather mutations are +{value} more likely.",   Cost = 2, MaxLevel = 3, PerLevel = 0.20, Unit = "%" },
	-- stylua: ignore end
}

local byId: { [string]: Perk } = {}
for _, perk in list do
	byId[perk.Id] = table.freeze(perk)
end

local PerkConfig = {
	List = table.freeze(list),
	ById = table.freeze(byId),
	StarTokensPerRebirth = 1,
}

-- Total effect of a perk at `level` (0 when missing).
function PerkConfig.Value(perks: { [string]: number }?, perkId: string): number
	local perk = byId[perkId]
	local level = if perks then perks[perkId] or 0 else 0
	return if perk then perk.PerLevel * level else 0
end

return table.freeze(PerkConfig)
