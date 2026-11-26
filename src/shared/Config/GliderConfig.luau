--!strict
-- Glider skins. Bought with coins (Price) or earned from an achievement (Achievement); "Classic" is free.
-- GliderService builds the wings from these colours so every player sees your skin.
export type Skin = {
	Id: string,
	Name: string,
	Description: string,
	Price: number,
	Achievement: string?,
	Wing: Color3,
	Stripe: Color3,
	WingMaterial: Enum.Material,
	StripeMaterial: Enum.Material,
	Trail: Color3?,
}

local list: { Skin } = {
	{
		Id = "Classic",
		Name = "Classic",
		Description = "Cream canvas with sky-teal stripes.",
		Price = 0,
		Wing = Color3.fromRGB(255, 245, 225),
		Stripe = Color3.fromRGB(120, 200, 190),
		WingMaterial = Enum.Material.Fabric,
		StripeMaterial = Enum.Material.Fabric,
	},
	{
		Id = "Sunset",
		Name = "Sunset Kite",
		Description = "Warm orange canvas with pink stripes.",
		Price = 2_500,
		Wing = Color3.fromRGB(255, 160, 90),
		Stripe = Color3.fromRGB(255, 110, 160),
		WingMaterial = Enum.Material.Fabric,
		StripeMaterial = Enum.Material.Fabric,
	},
	{
		Id = "Leaf",
		Name = "Leafwing",
		Description = "A giant living leaf.",
		Price = 8_000,
		Wing = Color3.fromRGB(110, 190, 90),
		Stripe = Color3.fromRGB(70, 140, 60),
		WingMaterial = Enum.Material.Grass,
		StripeMaterial = Enum.Material.SmoothPlastic,
	},
	{
		Id = "Royal",
		Name = "Royal Banner",
		Description = "Deep purple silk trimmed with gold.",
		Price = 30_000,
		Wing = Color3.fromRGB(110, 60, 170),
		Stripe = Color3.fromRGB(255, 205, 80),
		WingMaterial = Enum.Material.Fabric,
		StripeMaterial = Enum.Material.Foil,
	},
	{
		Id = "Storm",
		Name = "Stormwing",
		Description = "Earned: Wind Rider achievement.",
		Price = 0,
		Achievement = "WindRider",
		Wing = Color3.fromRGB(40, 50, 90),
		Stripe = Color3.fromRGB(140, 230, 255),
		WingMaterial = Enum.Material.SmoothPlastic,
		StripeMaterial = Enum.Material.Neon,
		Trail = Color3.fromRGB(140, 230, 255),
	},
	{
		Id = "Comet",
		Name = "Comet Tail",
		Description = "Earned: Comet Catcher achievement.",
		Price = 0,
		Achievement = "CometCatcher",
		Wing = Color3.fromRGB(235, 245, 255),
		Stripe = Color3.fromRGB(150, 220, 255),
		WingMaterial = Enum.Material.Neon,
		StripeMaterial = Enum.Material.Neon,
		Trail = Color3.fromRGB(200, 240, 255),
	},
}

local byId: { [string]: Skin } = {}
for _, skin in list do
	byId[skin.Id] = table.freeze(skin)
end

return table.freeze({ List = table.freeze(list), ById = table.freeze(byId), Default = "Classic" })
