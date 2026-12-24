--!strict
-- The golem every player is: an animated R15 body whose own parts are invisible, dressed in stone (Shared/Golem).
export type Kind = {
	Name: string,
	Text: string,
	Stone: Color3,
	Dark: Color3,
	Accent: Color3, -- what grows or lies on it: moss, sand, snow
	Glow: Color3, -- eyes, cracks and heart
	Material: Enum.Material,
	AccentMaterial: Enum.Material,
	UnlockPopulation: number, -- most people the town has ever had
	Order: number,
}

local rgb = Color3.fromRGB
local GolemConfig = {
	Default = "Fieldstone",
	Kinds = {
		Fieldstone = {
			Name = "Fieldstone",
			Text = "Mossy, steady, a little slow to wake.",
			Stone = rgb(158, 156, 146),
			Dark = rgb(118, 116, 110),
			Accent = rgb(112, 164, 82),
			Glow = rgb(255, 196, 92),
			Material = Enum.Material.Slate,
			AccentMaterial = Enum.Material.Grass,
			UnlockPopulation = 0,
			Order = 1,
		},
		Clay = {
			Name = "River Clay",
			Text = "Still has a thumbprint from somewhere.",
			Stone = rgb(196, 122, 86),
			Dark = rgb(150, 86, 62),
			Accent = rgb(232, 190, 130),
			Glow = rgb(120, 226, 214),
			Material = Enum.Material.Sandstone,
			AccentMaterial = Enum.Material.Sand,
			UnlockPopulation = 0,
			Order = 2,
		},
		Slate = {
			Name = "Blue Slate",
			Text = "Came down from the mountain for the view.",
			Stone = rgb(104, 122, 146),
			Dark = rgb(72, 86, 108),
			Accent = rgb(232, 240, 246),
			Glow = rgb(132, 208, 255),
			Material = Enum.Material.Slate,
			AccentMaterial = Enum.Material.Snow,
			UnlockPopulation = 0,
			Order = 3,
		},
		Ember = {
			Name = "Ember Rock",
			Text = "Warm to live on. Do not lick.",
			Stone = rgb(78, 70, 74),
			Dark = rgb(52, 46, 52),
			Accent = rgb(140, 62, 44),
			Glow = rgb(255, 118, 48),
			Material = Enum.Material.Basalt,
			AccentMaterial = Enum.Material.Slate,
			UnlockPopulation = 30,
			Order = 4,
		},
		Crystal = {
			Name = "Rose Quartz",
			Text = "Rings softly when it walks.",
			Stone = rgb(226, 168, 190),
			Dark = rgb(180, 116, 150),
			Accent = rgb(250, 226, 238),
			Glow = rgb(255, 140, 210),
			Material = Enum.Material.Marble,
			AccentMaterial = Enum.Material.Marble,
			UnlockPopulation = 60,
			Order = 5,
		},
	} :: { [string]: Kind },
	-- The chest's stone doors
	DoorAjar = 70, -- degrees while walking about: people see in and out
	DoorOpen = 125, -- while sitting to build
	DoorShut = 0, -- in a fight
}

return table.freeze(GolemConfig)
