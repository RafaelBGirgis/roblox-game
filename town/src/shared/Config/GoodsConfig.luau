--!strict
-- Everything the town stores. Coins are counted apart.
export type Good = {
	Name: string,
	Group: "Raw" | "Made",
	Color: Color3,
	Start: number,
	Limit: number, -- before any storehouse
	Order: number,
	Hint: string, -- where it comes from
	-- People pick up a little by themselves while there is almost none, so a town that spent everything recovers slowly
	Wild: { PerMinute: number, Below: number }?,
}

local rgb = Color3.fromRGB
local order = 0
local function good(
	name: string,
	group: "Raw" | "Made",
	color: Color3,
	start: number,
	limit: number,
	hint: string,
	wild: { PerMinute: number, Below: number }?
): Good
	order += 1
	return {
		Name = name,
		Group = group,
		Color = color,
		Start = start,
		Limit = limit,
		Order = order,
		Hint = hint,
		Wild = wild,
	}
end

local GoodsConfig: { [string]: Good } = {
	Water = good("Water", "Raw", rgb(86, 160, 220), 40, 80, "Rain barrels, drip wells", { PerMinute = 3, Below = 8 }),
	Wood = good(
		"Wood",
		"Raw",
		rgb(140, 98, 62),
		80,
		160,
		"Tree nurseries, or stand by a grove",
		{ PerMinute = 4, Below = 24 }
	),
	Mushrooms = good(
		"Mushrooms",
		"Raw",
		rgb(200, 120, 105),
		30,
		80,
		"Mushroom cellars, in the dark",
		{ PerMinute = 3, Below = 8 }
	),
	Fish = good("Fish", "Raw", rgb(120, 170, 185), 10, 80, "Fishing docks beside painted water, or a swim"),
	Grain = good("Grain", "Raw", rgb(226, 190, 90), 0, 80, "Grain farms in the sun"),
	Herbs = good("Herbs", "Raw", rgb(120, 170, 90), 0, 80, "Herb gardens"),
	Wool = good("Wool", "Raw", rgb(236, 228, 212), 0, 80, "Sheepfolds"),
	Clay = good("Clay", "Raw", rgb(186, 112, 82), 0, 80, "Clay pits"),
	Stone = good(
		"Stone",
		"Raw",
		rgb(150, 150, 146),
		20,
		160,
		"Quarries, digging, the Deep",
		{ PerMinute = 2, Below = 20 }
	),
	Coal = good("Coal", "Raw", rgb(62, 60, 66), 0, 80, "Coal pits, the Deep"),
	Ore = good("Ore", "Raw", rgb(176, 104, 74), 0, 80, "Ore mines, the Deep"),
	Gems = good("Gems", "Raw", rgb(150, 110, 220), 0, 40, "The Deep, treasures in your rock, expeditions"),
	Planks = good("Planks", "Made", rgb(190, 146, 96), 0, 80, "Sawmill, from wood"),
	Bricks = good("Bricks", "Made", rgb(176, 84, 62), 0, 80, "Brickworks, from clay and coal"),
	Flour = good("Flour", "Made", rgb(242, 234, 214), 0, 60, "Windmill, from grain"),
	Bread = good("Bread", "Made", rgb(212, 152, 84), 0, 60, "Bakery, from flour and water"),
	Ale = good("Ale", "Made", rgb(214, 150, 50), 0, 60, "Brewery, from grain and herbs"),
	Cloth = good("Cloth", "Made", rgb(150, 140, 200), 0, 60, "Weaver, from wool"),
	Soap = good("Soap", "Made", rgb(180, 220, 210), 0, 60, "Soap maker, from herbs and water"),
	Stew = good("Stew", "Made", rgb(190, 100, 60), 0, 60, "Cookhouse, from mushrooms and fish"),
	Iron = good("Iron", "Made", rgb(140, 150, 165), 0, 60, "Heart forge, from ore and coal"),
	Tools = good("Tools", "Made", rgb(110, 125, 145), 0, 60, "Toolsmith, from iron and planks"),
	Weapons = good("Weapons", "Made", rgb(170, 175, 190), 0, 60, "Armory, from iron and planks"),
	Jewels = good("Jewels", "Made", rgb(230, 120, 170), 0, 30, "Jeweller, from gems and iron"),
}

return table.freeze(GoodsConfig)
