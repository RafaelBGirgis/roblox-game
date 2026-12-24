--!strict
-- Places on the island worth walking to. Found once, by being there. WorldService builds what stands at each.
export type Discovery = {
	Name: string,
	Hint: string,
	Story: string, -- legend when found
	Position: Vector3, -- on the ground (or the bed of the lake) that World/Discoveries builds on
	Radius: number,
	NightOnly: boolean?,
	Order: number,
}

local DiscoveryConfig: { [string]: Discovery } = {
	OldBoot = {
		Name = "The Old Boot",
		Hint = "Another giant lost it by the western shore.",
		Story = "We found a boot bigger than our town hall. We measured twice.",
		Position = Vector3.new(-426, 0, -40),
		Radius = 34,
		Order = 1,
	},
	TeaTable = {
		Name = "Giant's Tea Table",
		Hint = "Flat stones and cups, north-west of the meadow.",
		Story = "Somebody's tea went cold a hundred years ago.",
		Position = Vector3.new(-212, 0, -227),
		Radius = 32,
		Order = 2,
	},
	SingingStones = {
		Name = "Singing Stones",
		Hint = "Hum along, between the lake and the valley.",
		Story = "The stones sing in the key of slightly flat.",
		Position = Vector3.new(-152, 0, 272),
		Radius = 30,
		Order = 3,
	},
	SunkenBell = {
		Name = "Sunken Bell",
		Hint = "Something rings under the lake.",
		Story = "We rang the drowned bell. A fish answered.",
		Position = Vector3.new(40, -42, 280),
		Radius = 30,
		Order = 4,
	},
	SummitChair = {
		Name = "The Summit Chair",
		Hint = "Someone used to sit on top of the mountain.",
		Story = "From the chair you can see everyone we know.",
		Position = Vector3.new(250, 150, -190),
		Radius = 30,
		Order = 5,
	},
	Lighthouse = {
		Name = "Knee-high Lighthouse",
		Hint = "It still blinks on the eastern shore.",
		Story = "The lighthouse keeper waved. He thought we were weather.",
		Position = Vector3.new(438, 0, 14),
		Radius = 32,
		Order = 6,
	},
	FallenGiant = {
		Name = "The Fallen Statue",
		Hint = "Half buried, south-east.",
		Story = "He had a town once. We left flowers on his thumb.",
		Position = Vector3.new(345, 0, 230),
		Radius = 36,
		Order = 7,
	},
	FireflyHollow = {
		Name = "Firefly Hollow",
		Hint = "Go north of the meadow, at night.",
		Story = "We bottled one firefly. It is mayor of the bottle.",
		Position = Vector3.new(-35, 0, -375),
		Radius = 32,
		NightOnly = true,
		Order = 8,
	},
	HatStump = {
		Name = "The Hat Stump",
		Hint = "A stump with a hat. South, past the lake.",
		Story = "It isn't anybody's hat. We asked everybody.",
		Position = Vector3.new(-30, 0, 416),
		Radius = 30,
		Order = 9,
	},
	MarbleRing = {
		Name = "The Marble Ring",
		Hint = "Giants played here once, far to the south-west.",
		Story = "One marble was still rolling when we arrived.",
		Position = Vector3.new(-295, 0, 285),
		Radius = 34,
		Order = 10,
	},
}

for _, discovery in DiscoveryConfig do
	table.freeze(discovery)
end

return table.freeze(DiscoveryConfig)
