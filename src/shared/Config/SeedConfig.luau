--!strict
-- Every seed. A seed grows into a Sprout of the same name. Income is coins/second while on a pedestal.
-- Shape picks the primitive body built by SproutModel.
export type Shape = "Round" | "Tall" | "Spiky" | "Star" | "Melon" | "Crystal"

export type Seed = {
	Id: string,
	DisplayName: string,
	Rarity: string,
	Price: number,
	GrowSeconds: number,
	Income: number,
	Color: Color3,
	AccentColor: Color3,
	Shape: Shape,
}

local list: { Seed } = {
	-- stylua: ignore start
	{ Id = "Puffbud",     DisplayName = "Puffbud",      Rarity = "Common",    Price = 10,      GrowSeconds = 15,  Income = 0.5,   Color = Color3.fromRGB(255, 170, 200), AccentColor = Color3.fromRGB(120, 200, 110), Shape = "Round" },
	{ Id = "Mossling",    DisplayName = "Mossling",     Rarity = "Common",    Price = 25,      GrowSeconds = 25,  Income = 0.8,   Color = Color3.fromRGB(120, 190, 90),  AccentColor = Color3.fromRGB(80, 130, 60),   Shape = "Tall" },
	{ Id = "Dewdrop",     DisplayName = "Dewdrop Sprig", Rarity = "Uncommon", Price = 75,      GrowSeconds = 40,  Income = 1.5,   Color = Color3.fromRGB(110, 190, 255), AccentColor = Color3.fromRGB(90, 200, 140),  Shape = "Round" },
	{ Id = "Pebblepod",   DisplayName = "Pebblepod",    Rarity = "Uncommon",  Price = 150,     GrowSeconds = 55,  Income = 2.5,   Color = Color3.fromRGB(160, 150, 135), AccentColor = Color3.fromRGB(110, 170, 90),  Shape = "Melon" },
	{ Id = "Cloudberry",  DisplayName = "Cloudberry",   Rarity = "Rare",      Price = 500,     GrowSeconds = 80,  Income = 6,    Color = Color3.fromRGB(235, 225, 255), AccentColor = Color3.fromRGB(170, 140, 230), Shape = "Round" },
	{ Id = "Emberroot",   DisplayName = "Emberroot",    Rarity = "Rare",      Price = 900,     GrowSeconds = 100, Income = 9,    Color = Color3.fromRGB(255, 130, 60),  AccentColor = Color3.fromRGB(200, 60, 40),   Shape = "Spiky" },
	{ Id = "Thunderleaf", DisplayName = "Thunderleaf",  Rarity = "Epic",      Price = 3_000,   GrowSeconds = 150, Income = 25,   Color = Color3.fromRGB(255, 230, 80),  AccentColor = Color3.fromRGB(90, 80, 200),   Shape = "Spiky" },
	{ Id = "Frostfern",   DisplayName = "Frostfern",    Rarity = "Epic",      Price = 5_000,   GrowSeconds = 180, Income = 36,   Color = Color3.fromRGB(170, 235, 255), AccentColor = Color3.fromRGB(230, 250, 255), Shape = "Crystal" },
	{ Id = "Sunpetal",    DisplayName = "Sunpetal",     Rarity = "Legendary", Price = 18_000,  GrowSeconds = 240, Income = 100,  Color = Color3.fromRGB(255, 200, 50),  AccentColor = Color3.fromRGB(255, 120, 40),  Shape = "Star" },
	{ Id = "Moonmelon",   DisplayName = "Moonmelon",    Rarity = "Legendary", Price = 30_000,  GrowSeconds = 300, Income = 150,  Color = Color3.fromRGB(90, 90, 200),   AccentColor = Color3.fromRGB(200, 210, 255), Shape = "Melon" },
	{ Id = "AuroraBloom", DisplayName = "Aurora Bloom", Rarity = "Mythic",    Price = 120_000, GrowSeconds = 420, Income = 500,   Color = Color3.fromRGB(80, 230, 200), AccentColor = Color3.fromRGB(230, 90, 220),  Shape = "Star" },
	{ Id = "CometCore",   DisplayName = "Comet Core",   Rarity = "Mythic",    Price = 250_000, GrowSeconds = 600, Income = 900,   Color = Color3.fromRGB(245, 245, 255), AccentColor = Color3.fromRGB(120, 200, 255), Shape = "Crystal" },
	-- stylua: ignore end
}

local byId: { [string]: Seed } = {}
local order: { string } = {}
for _, seed in list do
	byId[seed.Id] = table.freeze(seed)
	table.insert(order, seed.Id)
end

return table.freeze({
	ById = table.freeze(byId),
	Order = table.freeze(order), -- cheapest first
})
