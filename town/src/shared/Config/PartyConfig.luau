--!strict
-- Parties into the mine (DEEP.md, "Parties"): a hero leads settlers and soldiers of the town down. The player leads them, or
-- sends them off alone for a while. The heroes themselves are in InsideConfig.Heroes, one for each kind of golem.

-- What a hero gives the whole party, always. Shares: 0.25 is a quarter more
export type Gift = {
	Guard: number?, -- less harm
	Mend: number?, -- faster healing
	Loot: number?,
	Fist: number?,
	Dig: number?,
	Health: number?, -- the hero's own; these two only from gear (GearConfig)
	Quick: number?, -- the share of the rune's wait that is saved
}
-- The rune a hero can call. What it does is in Sim/DeepSim, by Kind
export type Skill = {
	Kind: "Wall" | "Mend" | "Sleep" | "Blast" | "Song",
	Name: string,
	Text: string,
	Cooldown: number,
	Radius: number,
	Seconds: number?,
	Power: number, -- Wall: share of harm it takes away; Mend: share of health; Blast: fists; Song: picks
	Color: Color3,
}
export type Hero = {
	Job: string, -- two words for a card
	Text: string,
	Gift: Gift,
	Skill: Skill,
}
export type Kind = {
	Name: string,
	Text: string,
	Order: number,
	Health: number,
	Fist: number, -- a blow
	Every: number, -- seconds between two blows
	Reach: number, -- studs from edge to edge
	Dig: number, -- a blow at a vein; 0 does not dig
	Notice: number, -- studs from the hero to a creature it goes for
	Tempts: number, -- how much nearer it seems to a creature: 2 is twice as near
	Strength: number, -- for how ready a party is
	Carries: number, -- pieces more in the bag, or a share of what a party sent alone brings
	Figures: { string }, -- of Config/CityMeshes/People
	Army: boolean, -- comes out of KingdomState.Army instead of the settlers
}

local rgb = Color3.fromRGB

local Heroes: { [string]: Hero } = {
	Fieldstone = {
		Job = "Guards",
		Text = "Everybody takes a quarter less harm.",
		Gift = { Guard = 0.25 },
		Skill = {
			Kind = "Wall",
			Name = "Shield Wall",
			Text = "For a moment almost nothing gets through.",
			Cooldown = 20,
			Radius = 90,
			Seconds = 6,
			Power = 0.8,
			Color = rgb(196, 206, 188),
		},
	},
	Clay = {
		Job = "Heals",
		Text = "Everybody heals twice as fast.",
		Gift = { Mend = 1 },
		Skill = {
			Kind = "Mend",
			Name = "Warm Clay",
			Text = "Closes the wounds of the whole party.",
			Cooldown = 24,
			Radius = 90,
			Power = 0.45,
			Color = rgb(255, 168, 98),
		},
	},
	Slate = {
		Job = "Finds more",
		Text = "A fifth more of everything you find.",
		Gift = { Loot = 0.2 },
		Skill = {
			Kind = "Sleep",
			Name = "Word of Stillness",
			Text = "Creatures near you stand still.",
			Cooldown = 22,
			Radius = 70,
			Seconds = 4,
			Power = 0,
			Color = rgb(120, 170, 255),
		},
	},
	Ember = {
		Job = "Hits hard",
		Text = "Everybody strikes a quarter harder.",
		Gift = { Fist = 0.25 },
		Skill = {
			Kind = "Blast",
			Name = "Ember Strike",
			Text = "A ring of fire around the hero.",
			Cooldown = 14,
			Radius = 42,
			Power = 4,
			Color = rgb(255, 112, 48),
		},
	},
	Crystal = {
		Job = "Digs fast",
		Text = "Everybody digs two fifths faster.",
		Gift = { Dig = 0.4 },
		Skill = {
			Kind = "Song",
			Name = "Crystal Song",
			Text = "Cracks every vein around the hero.",
			Cooldown = 18,
			Radius = 60,
			Power = 7,
			Color = rgb(226, 164, 255),
		},
	},
}

local Kinds: { [string]: Kind } = {
	Spears = {
		Name = "Spears",
		Text = "Hold the front",
		Order = 1,
		Health = 90,
		Fist = 6,
		Every = 0.95,
		Reach = 13,
		Dig = 0,
		Notice = 60,
		Tempts = 2,
		Strength = 3,
		Carries = 0.3,
		Figures = { "Soldier_3_1" },
		Army = true,
	},
	Archers = {
		Name = "Archers",
		Text = "Shoot from behind",
		Order = 2,
		Health = 45,
		Fist = 6,
		Every = 1.3,
		Reach = 62,
		Dig = 0,
		Notice = 80,
		Tempts = 0.7,
		Strength = 3,
		Carries = 0.3,
		Figures = { "Soldier_1_1" },
		Army = true,
	},
	Climbers = {
		Name = "Climbers",
		Text = "Quick, fight and dig",
		Order = 3,
		Health = 60,
		Fist = 5,
		Every = 0.7,
		Reach = 10,
		Dig = 4,
		Notice = 70,
		Tempts = 1,
		Strength = 2.7,
		Carries = 0.6,
		Figures = { "Soldier_5_1" },
		Army = true,
	},
	Settlers = {
		Name = "Settlers",
		Text = "Dig and carry",
		Order = 4,
		Health = 55,
		Fist = 2.5,
		Every = 1.1,
		Reach = 9,
		Dig = 5,
		Notice = 26, -- they defend themselves and the hero, nothing more
		Tempts = 0.8,
		Strength = 1.2,
		Carries = 1,
		Figures = { "Settler_1_1", "Crafter_1_1", "Settler_1_3", "Crafter_1_2", "Settler_1_2", "Carrier_1_1" },
		Army = false,
	},
}

-- What a party sent alone brings from a level, and how strong it should be
export type Depth = { Need: number, Worth: number, Mix: { [string]: number } }
local Depths: { Depth } = {
	{ Need = 14, Worth = 1, Mix = { Stone = 0.6, Coal = 0.4 } },
	{ Need = 30, Worth = 1.25, Mix = { Stone = 0.3, Coal = 0.3, Ore = 0.4 } },
	{ Need = 46, Worth = 1.5, Mix = { Coal = 0.4, Ore = 0.6 } },
	{ Need = 62, Worth = 1.8, Mix = { Ore = 0.5, Gems = 0.5 } },
	{ Need = 80, Worth = 2.1, Mix = { Coal = 0.2, Ore = 0.3, Gems = 0.5 } },
}

return table.freeze({
	Least = 2, -- beside the hero
	Most = 12,
	PeopleShare = 0.5, -- of a town's settlers, who may be away or resting at once
	Order = table.freeze({ "Spears", "Archers", "Climbers", "Settlers" }),
	Kinds = table.freeze(Kinds),
	Heroes = table.freeze(Heroes),
	Depths = table.freeze(Depths),
	HeroOrder = table.freeze({ "Fieldstone", "Clay", "Slate", "Ember", "Crystal" }),

	-- A hero's level: Step * n ^ Power experience for the step from level n to the next
	Level = table.freeze({ Most = 20, Step = 60, Power = 1.4, Health = 0.06, Fist = 0.05, Pick = 0.04, Skill = 0.03 }),
	-- Experience: of a creature a share of its health, of a guardian this many times that, of a vein
	Experience = table.freeze({ Health = 0.1, Boss = 1.5, Vein = 1.5 }),

	Hurt = table.freeze({
		RestSeconds = 300, -- a small town has nobody else to send
		HappyMood = 0.7, -- a town happier than this
		HappyShare = 0.6, -- needs only this share of the time
	}),

	-- Sent alone
	Alone = table.freeze({
		-- Of ExpeditionConfig.DeepWorthPerHour, when twelve settlers go. More than safe trips bring, less than leading
		Share = 0.6,
		Full = 12, -- carriers for the full share
		Power = 1.5, -- what they bring falls with how ready they are, to this power
		Hurt = { 0.04, 0.6 }, -- chance for each: when they are ready, and more the less they are
		HurtMost = 0.8,
		ExperiencePerHour = 60, -- on level 1; deeper that many times more
	}),
	-- Strength of the hero alone, for each level of the hero, and for each level of Thick Skin and Heavy Fists
	Strength = table.freeze({ Hero = 8, Level = 1, Might = 0.8, Fed = 0.2 }),

	-- In the mine, in studs and seconds
	Size = 3, -- the hero's body, times a player's
	Cell = 14.5, -- a cell of the people's figures
	HeroSpeed = 46,
	Speed = 58, -- everybody else, to catch up
	Radius = 3.5,
	HurtShare = 0.35, -- of a blow's harm: they can't jump out of the way like the hero does
	BagEach = 8, -- pieces for each carrier
	HealAfter = 5,
	Heal = 0.04, -- of their health per second
	DigReach = 46, -- veins this near the hero
	FightReach = 70, -- further from the hero nobody goes
	LostAt = 170, -- or behind walls for LostSeconds: they come running out of the dark beside the hero
	LostSeconds = 4,
	-- They walk in files on both sides of the hero: how far out, how far apart, and how far ahead the first ones are
	Files = table.freeze({ Across = { 13, 23 }, Along = 11, Ahead = 5 }),
	Round = table.freeze({ 65, 110, 150 }), -- degrees from the hero's side at which they stand round a creature
	MorePerMate = 0.1, -- creatures more at a time, for each of the party
	MovesPerSecond = 10,
})
