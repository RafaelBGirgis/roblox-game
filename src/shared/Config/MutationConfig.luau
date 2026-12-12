--!strict
-- Mutations rolled onto growing Sprouts by weather. Multiplier applies to income and sell price.
export type Mutation = {
	Id: string,
	DisplayName: string,
	Multiplier: number,
	Color: Color3,
}

local MutationConfig: { [string]: Mutation } = {
	Rainy = table.freeze({
		Id = "Rainy",
		DisplayName = "Rainy",
		Multiplier = 1.5,
		Color = Color3.fromRGB(90, 170, 255),
	}),
	Frostbitten = table.freeze({
		Id = "Frostbitten",
		DisplayName = "Frostbitten",
		Multiplier = 2,
		Color = Color3.fromRGB(190, 240, 255),
	}),
	Gilded = table.freeze({
		Id = "Gilded",
		DisplayName = "Gilded",
		Multiplier = 5,
		Color = Color3.fromRGB(255, 205, 60),
	}),
	Starlit = table.freeze({
		Id = "Starlit",
		DisplayName = "Starlit",
		Multiplier = 10,
		Color = Color3.fromRGB(150, 120, 255),
	}),
}

return table.freeze(MutationConfig)
