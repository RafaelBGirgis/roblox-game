--!strict
-- What heroes wear into the mine (DEEP.md, "Gear"): three pieces from every level, of which there is one each. The guardian
-- leaves the weapon or the armour, and so does a coffer in a special room; the secret room keeps the rune stone. Finding
-- a piece again makes it better.
local PartyConfig = require(script.Parent.PartyConfig)

export type Slot = "Weapon" | "Armour" | "Rune"
export type Source = "Guardian" | "Nook" | "Room"
export type Piece = {
	Name: string,
	Text: string,
	Level: number, -- of the mine
	Slot: Slot,
	Gift: PartyConfig.Gift, -- when it is found first; see Grades
	Shape: string, -- of Ui/GearArt
	Color: Color3,
	Accent: Color3,
}

local rgb = Color3.fromRGB

local Pieces: { [string]: Piece } = {
	RootTusk = {
		Name = "Rootjaw's Tusk",
		Text = "Ground to a blade by some giant long ago.",
		Level = 1,
		Slot = "Weapon",
		Gift = { Fist = 0.08 },
		Shape = "Blade",
		Color = rgb(222, 212, 184),
		Accent = rgb(104, 128, 62),
	},
	BarkShield = {
		Name = "Barkhide Shield",
		Text = "Still grows a new ring every year.",
		Level = 1,
		Slot = "Armour",
		Gift = { Guard = 0.06 },
		Shape = "Shield",
		Color = rgb(128, 92, 58),
		Accent = rgb(126, 160, 74),
	},
	MossRune = {
		Name = "Moss Rune",
		Text = "Carved for those who wait.",
		Level = 1,
		Slot = "Rune",
		Gift = { Mend = 0.25 },
		Shape = "Stone",
		Color = rgb(108, 122, 96),
		Accent = rgb(170, 230, 120),
	},
	ForemanMaul = {
		Name = "Foreman's Maul",
		Text = "Opens any door that is made of rock.",
		Level = 2,
		Slot = "Weapon",
		Gift = { Dig = 0.12, Fist = 0.04 },
		Shape = "Hammer",
		Color = rgb(150, 132, 108),
		Accent = rgb(236, 158, 52),
	},
	RivetCoat = {
		Name = "Rivet Coat",
		Text = "Heavy leather, and more rivets than leather.",
		Level = 2,
		Slot = "Armour",
		Gift = { Health = 0.12 },
		Shape = "Coat",
		Color = rgb(134, 84, 48),
		Accent = rgb(238, 190, 92),
	},
	AmberRune = {
		Name = "Amber Rune",
		Text = "What it likes, it holds on to.",
		Level = 2,
		Slot = "Rune",
		Gift = { Loot = 0.08 },
		Shape = "Stone",
		Color = rgb(170, 104, 40),
		Accent = rgb(255, 206, 96),
	},
	MorelStaff = {
		Name = "Morel Staff",
		Text = "The runes come quicker when it hums.",
		Level = 3,
		Slot = "Weapon",
		Gift = { Quick = 0.07, Fist = 0.05 },
		Shape = "Staff",
		Color = rgb(122, 96, 74),
		Accent = rgb(110, 226, 206),
	},
	SporeCloak = {
		Name = "Sporeweave Cloak",
		Text = "Soft, damp, and very good for wounds.",
		Level = 3,
		Slot = "Armour",
		Gift = { Mend = 0.2, Health = 0.06 },
		Shape = "Cloak",
		Color = rgb(66, 118, 112),
		Accent = rgb(150, 240, 214),
	},
	DewRune = {
		Name = "Dew Rune",
		Text = "Never dry, not even by the forge.",
		Level = 3,
		Slot = "Rune",
		Gift = { Health = 0.12 },
		Shape = "Stone",
		Color = rgb(70, 108, 120),
		Accent = rgb(140, 236, 255),
	},
	WatcherGlaive = {
		Name = "Watcher's Glaive",
		Text = "It sees where to strike.",
		Level = 4,
		Slot = "Weapon",
		Gift = { Fist = 0.13 },
		Shape = "Glaive",
		Color = rgb(196, 190, 214),
		Accent = rgb(172, 104, 240),
	},
	LidlessHelm = {
		Name = "Lidless Helm",
		Text = "Nothing comes from behind any more.",
		Level = 4,
		Slot = "Armour",
		Gift = { Guard = 0.08 },
		Shape = "Helm",
		Color = rgb(116, 104, 144),
		Accent = rgb(204, 150, 255),
	},
	DuskRune = {
		Name = "Dusk Rune",
		Text = "Shortens the wait between two words.",
		Level = 4,
		Slot = "Rune",
		Gift = { Quick = 0.08 },
		Shape = "Stone",
		Color = rgb(78, 62, 112),
		Accent = rgb(196, 140, 255),
	},
	EmberBlade = {
		Name = "Last Ember Blade",
		Text = "Drawn from the forge and never cooled.",
		Level = 5,
		Slot = "Weapon",
		Gift = { Fist = 0.17 },
		Shape = "Sword",
		Color = rgb(255, 156, 72),
		Accent = rgb(82, 58, 54),
	},
	HollowMail = {
		Name = "Hollowheart Mail",
		Text = "Room for two hearts.",
		Level = 5,
		Slot = "Armour",
		Gift = { Health = 0.16, Guard = 0.04 },
		Shape = "Mail",
		Color = rgb(96, 88, 90),
		Accent = rgb(255, 120, 56),
	},
	ForgeRune = {
		Name = "Forge Rune",
		Text = "The first word that was ever hammered.",
		Level = 5,
		Slot = "Rune",
		Gift = { Fist = 0.08, Dig = 0.08 },
		Shape = "Stone",
		Color = rgb(92, 56, 50),
		Accent = rgb(255, 134, 60),
	},
}

return table.freeze({
	Pieces = table.freeze(Pieces),
	-- From these levels on a hero begins to glow; with a piece in every slot as well they are a legend (Gear.Rank)
	Ranks = table.freeze({ Known = 10, Great = 20 }),
	Slots = table.freeze({ "Weapon", "Armour", "Rune" } :: { Slot }),
	-- How often a piece has to be found for each grade
	Grades = table.freeze({ 1, 2, 4, 7, 11 }),
	PerGrade = 0.5, -- of the first gift, more with each grade
	-- The first time in a day each of the two always leaves something; the guardian again with this chance
	Again = 0.34,
	Most = table.freeze({ Guard = 0.6, Quick = 0.5 }), -- the hero's own gift with all they wear
	-- For Parties.Strength: a piece counts level * this * (1 + PerGrade * (grade - 1))
	Strength = 0.5,
	-- How a gift is told: {n} is per cent
	Words = table.freeze({
		Fist = "hits {n}% harder",
		Dig = "digs {n}% faster",
		Guard = "{n}% less harm",
		Health = "{n}% more health",
		Mend = "heals {n}% faster",
		Loot = "finds {n}% more",
		Quick = "rune {n}% sooner",
	}),
	WordOrder = table.freeze({ "Fist", "Dig", "Guard", "Health", "Mend", "Loot", "Quick" }),
})
