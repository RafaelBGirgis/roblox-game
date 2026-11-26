--!strict
-- Island themes: bought once with coins, switched freely. A theme recolours the owner's island
-- (grass, grass lip, tree leaves, flowers) for everyone. "Meadow" is the free default.
export type Theme = {
	Id: string,
	Name: string,
	Description: string,
	Price: number,
	Grass: Color3,
	Lip: Color3,
	Leaves: { Color3 },
	Flowers: { Color3 },
	GlowFlowers: boolean?,
}

local list: { Theme } = {
	{
		Id = "Meadow",
		Name = "Meadow",
		Description = "Fresh green grass and wildflowers.",
		Price = 0,
		Grass = Color3.fromRGB(116, 196, 96),
		Lip = Color3.fromRGB(86, 160, 74),
		Leaves = { Color3.fromRGB(96, 176, 90), Color3.fromRGB(122, 196, 104), Color3.fromRGB(80, 150, 80) },
		Flowers = {
			Color3.fromRGB(255, 120, 160),
			Color3.fromRGB(255, 210, 90),
			Color3.fromRGB(170, 140, 255),
			Color3.fromRGB(255, 255, 255),
		},
	},
	{
		Id = "Autumn",
		Name = "Autumn Grove",
		Description = "Golden grass and fiery red trees.",
		Price = 5_000,
		Grass = Color3.fromRGB(196, 170, 84),
		Lip = Color3.fromRGB(160, 120, 60),
		Leaves = { Color3.fromRGB(220, 110, 50), Color3.fromRGB(240, 160, 60), Color3.fromRGB(190, 70, 50) },
		Flowers = { Color3.fromRGB(255, 160, 60), Color3.fromRGB(200, 60, 50), Color3.fromRGB(255, 220, 120) },
	},
	{
		Id = "Frost",
		Name = "Frost Garden",
		Description = "Snowy grass and silver-blue trees.",
		Price = 15_000,
		Grass = Color3.fromRGB(225, 238, 245),
		Lip = Color3.fromRGB(180, 205, 225),
		Leaves = { Color3.fromRGB(170, 210, 235), Color3.fromRGB(205, 230, 245), Color3.fromRGB(140, 185, 220) },
		Flowers = { Color3.fromRGB(140, 200, 255), Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 170, 255) },
	},
	{
		Id = "Desert",
		Name = "Desert Bloom",
		Description = "Warm sand with bright cactus flowers.",
		Price = 25_000,
		Grass = Color3.fromRGB(226, 196, 140),
		Lip = Color3.fromRGB(196, 160, 104),
		Leaves = { Color3.fromRGB(120, 170, 90), Color3.fromRGB(100, 150, 80), Color3.fromRGB(140, 180, 100) },
		Flowers = { Color3.fromRGB(255, 90, 140), Color3.fromRGB(255, 180, 60), Color3.fromRGB(255, 120, 200) },
	},
	{
		Id = "Twilight",
		Name = "Twilight Glade",
		Description = "Violet grass and glowing flowers.",
		Price = 40_000,
		Grass = Color3.fromRGB(110, 90, 170),
		Lip = Color3.fromRGB(80, 64, 140),
		Leaves = { Color3.fromRGB(80, 70, 160), Color3.fromRGB(120, 90, 200), Color3.fromRGB(60, 120, 170) },
		Flowers = { Color3.fromRGB(120, 255, 230), Color3.fromRGB(255, 140, 255), Color3.fromRGB(200, 255, 120) },
		GlowFlowers = true,
	},
	{
		Id = "Blossom",
		Name = "Cherry Blossom",
		Description = "Soft pink canopies and petal-strewn grass.",
		Price = 60_000,
		Grass = Color3.fromRGB(150, 205, 120),
		Lip = Color3.fromRGB(110, 170, 96),
		Leaves = { Color3.fromRGB(255, 180, 205), Color3.fromRGB(255, 205, 220), Color3.fromRGB(240, 150, 185) },
		Flowers = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 170, 200), Color3.fromRGB(255, 220, 235) },
	},
}

local byId: { [string]: Theme } = {}
for _, theme in list do
	byId[theme.Id] = table.freeze(theme)
end

return table.freeze({ List = table.freeze(list), ById = table.freeze(byId), Default = "Meadow" })
