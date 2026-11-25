--!strict
-- Every seed. A seed grows into a Sprout of the same name. Income is coins/second while on a pedestal.
-- Shape picks the primitive body built by SproutModel.
-- Season (optional): a UTC month/day window (may wrap past New Year). Seasonal seeds only appear in the
-- Seed Stall during their window, and are always stocked then. Sprouts already grown keep working forever.
export type Season = { FromMonth: number, FromDay: number, ToMonth: number, ToDay: number }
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
	Season: Season?,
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
	-- Seasonal
	{ Id = "MaplePuff",     DisplayName = "Maple Puff",     Rarity = "Rare", Price = 700,   GrowSeconds = 90,  Income = 8,  Color = Color3.fromRGB(235, 120, 50),  AccentColor = Color3.fromRGB(170, 60, 30),   Shape = "Round",   Season = { FromMonth = 11, FromDay = 1,  ToMonth = 11, ToDay = 30 } },
	{ Id = "Frostberry",    DisplayName = "Frostberry",     Rarity = "Epic", Price = 4_000, GrowSeconds = 160, Income = 32, Color = Color3.fromRGB(150, 210, 255), AccentColor = Color3.fromRGB(255, 255, 255), Shape = "Crystal", Season = { FromMonth = 12, FromDay = 1,  ToMonth = 1,  ToDay = 7 } },
	{ Id = "Blossomling",   DisplayName = "Blossomling",    Rarity = "Rare", Price = 800,   GrowSeconds = 95,  Income = 9,  Color = Color3.fromRGB(255, 160, 210), AccentColor = Color3.fromRGB(255, 230, 120), Shape = "Star",    Season = { FromMonth = 3,  FromDay = 20, ToMonth = 4,  ToDay = 30 } },
	{ Id = "SunburstMelon", DisplayName = "Sunburst Melon", Rarity = "Epic", Price = 4_500, GrowSeconds = 170, Income = 36, Color = Color3.fromRGB(255, 190, 60),  AccentColor = Color3.fromRGB(255, 110, 60),  Shape = "Melon",   Season = { FromMonth = 6,  FromDay = 21, ToMonth = 8,  ToDay = 31 } },
	-- stylua: ignore end
}

local byId: { [string]: Seed } = {}
local order: { string } = {}
for _, seed in list do
	if seed.Season then
		table.freeze(seed.Season)
	end
	byId[seed.Id] = table.freeze(seed)
	table.insert(order, seed.Id)
end
table.sort(order, function(a, b)
	return byId[a].Price < byId[b].Price
end)

return table.freeze({
	ById = table.freeze(byId),
	Order = table.freeze(order), -- cheapest first
})
