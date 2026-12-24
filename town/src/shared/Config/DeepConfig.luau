--!strict
-- The Deep: the mine under the island (KINGDOM.md). Level 0 is the camp, 1 to 5 go down. Lengths are studs, for golems
-- of scale 4; everybody has that size down there.
export type VeinKind = {
	Name: string,
	Toughness: number, -- a new golem's pick takes 10 off with every blow
	Loot: { [string]: number }, -- everyone who helped gets all of it
	Pick: number, -- level of the Sharp Pick it takes
	Color: Color3, -- of what glitters in it
	Neon: boolean?,
	Size: number,
}

-- A blow that is announced before it lands. All damage in the Deep comes from these.
export type Attack = {
	Look: "Lunge" | "Spit" | "Slam" | "Charge" | "Ring" | "Rocks",
	Damage: number,
	Warning: number, -- seconds between the mark on the ground and the blow
	Rest: number, -- seconds the mob is open afterwards
	Range: number, -- how close it wants to be
	Radius: number, -- of the circle, or half the width of the line
	Length: number?, -- of the line
	Speed: number?, -- of a ring running outwards
	Count: number?, -- of rocks
	Push: number,
}

export type MobKind = {
	Name: string,
	Text: string, -- how to beat it
	Health: number,
	Speed: number,
	Radius: number,
	Height: number,
	Loot: { [string]: number }, -- below 1 is a chance
	Attacks: { Attack },
	Keep: number?, -- likes to stay this far away
	Pack: { number }, -- how many come at once
	Firm: boolean?, -- blows don't stop its attacks
	Hides: boolean?,
	Boss: boolean?,
	Color: Color3,
	Glow: Color3,
}

export type Level = {
	Name: string,
	Text: string,
	Rooms: number,
	Veins: { [string]: number }, -- how many of each
	Mobs: { { Kind: string, Share: number, From: number } }, -- From: danger at which they begin to come
	Hidden: number, -- lurkers among the veins
	Fierce: number, -- multiplies damage
	Tough: number, -- multiplies health
	Rock: Color3,
	Floor: Color3,
	Glow: Color3,
	Fog: Color3,
	Ambient: Color3,
	Sight: number, -- where the dark swallows everything
	Boss: string?,
}

local rgb = Color3.fromRGB

local Rules = {
	-- Far out and high up, where no sea, rain or falling limit reaches; from inside nobody can tell
	Origin = Vector3.new(0, 1200, 4500),
	Apart = 1400,
	Cell = 16,
	Size = 44, -- cells along each side of a level
	CampRadius = 7, -- cells
	DaySeconds = 86400, -- the ways change this often, once a level is empty

	-- The golem, before any power
	Health = 100,
	Fist = 10,
	Pick = 10,
	Bag = 40,
	Heal = 3, -- per second, when nothing has hurt for HealAfter
	HealAfter = 6,
	LiftHeal = 5, -- times as fast in the light of a lift
	BodyRadius = 5,

	Hit = { Reach = 15, Angle = 75, Cooldown = 0.42, Most = 3, Knock = 9, Stun = 0.35 },
	-- Every third blow in a row is a big one
	Combo = { Every = 3, Within = 1.1, Force = 1.8, Stun = 0.8, Knock = 20 },
	Dash = { Speed = 130, Cooldown = 1.6, SafeSeconds = 0.45 },
	HelpShare = 0.1, -- of a vein or mob, to get its loot

	LiftRadius = 34, -- light that no mob enters
	UseRadius = 26, -- to stand at the anvil, the chest or the lift
	VeinBackSeconds = { 100, 170 },
	VeinBackApart = 70, -- nobody closer than this when a vein grows back
	StashSeconds = 240,
	StashShare = 0.5,
	StashReach = 13,
	DownSeconds = 3,

	-- Danger rises with every minute outside the light
	Danger = {
		StepSeconds = 50,
		Most = 8,
		Mobs = { 2, 0.9 }, -- near one golem: at the start, more with each step
		Pause = { 20, 6 }, -- seconds between arrivals: at the start, at most danger
		First = 9,
		Near = 230,
		Paths = { 6, 12 }, -- cells away where they rise
		Together = 24, -- in one level
	},
	CaveIn = { Every = { 32, 55 }, Faster = 0.1, Count = 4, Spread = 30 },
	RiseSeconds = 1.1,
	NoticeCells = 11,
	ForgetSeconds = 14, -- without a golem near, mobs go back into the rock

	StepRate = 20,
	MovesPerSecond = 10,
	StateSeconds = 0.5,
	SettleSeconds = 0.8, -- after being put somewhere, before the body's own place counts
	RockSlack = 7, -- how far a body may lean into the rock: walls cut corners
	RockSeconds = 0.6, -- longer than this inside it, and the body is put back
	FastestStep = 300, -- studs per second; nothing honest is faster, a dash included
	KeepSeconds = 180, -- an empty level stays as it was left for this long
	BankSeconds = 4, -- between tries to bank what did not fit
}

local CaveInAttack: Attack =
	{ Look = "Rocks", Damage = 15, Warning = 1.5, Rest = 0, Range = 0, Radius = 11, Count = 4, Push = 0 }

local Veins: { [string]: VeinKind } = {
	Stone = {
		Name = "Loose Stone",
		Toughness = 60,
		Loot = { Stone = 5 },
		Pick = 0,
		Color = rgb(176, 172, 164),
		Size = 11,
	},
	Coal = {
		Name = "Coal",
		Toughness = 70,
		Loot = { Coal = 4, Stone = 1 },
		Pick = 0,
		Color = rgb(38, 36, 42),
		Size = 11,
	},
	Ore = {
		Name = "Ore",
		Toughness = 110,
		Loot = { Ore = 3, Stone = 1 },
		Pick = 0,
		Color = rgb(226, 128, 74),
		Size = 12,
	},
	RichOre = {
		Name = "Rich Ore",
		Toughness = 280,
		Loot = { Ore = 8, Coal = 2 },
		Pick = 3,
		Color = rgb(255, 160, 70),
		Neon = true,
		Size = 15,
	},
	Gems = {
		Name = "Gems",
		Toughness = 250,
		Loot = { Gems = 2, Stone = 2 },
		Pick = 4,
		Color = rgb(178, 120, 255),
		Neon = true,
		Size = 13,
	},
	Geode = {
		Name = "Great Geode",
		Toughness = 620,
		Loot = { Gems = 9, Ore = 4 },
		Pick = 7,
		Color = rgb(120, 230, 255),
		Neon = true,
		Size = 18,
	},
}

local Mobs: { [string]: MobKind } = {
	Gnawling = {
		Name = "Gnawling",
		Text = "Bites in packs. Hit it while it crouches.",
		Health = 26,
		Speed = 40,
		Radius = 4.5,
		Height = 7,
		Loot = { Coal = 0.5, Stone = 0.5 },
		Attacks = {
			{
				Look = "Lunge",
				Damage = 8,
				Warning = 0.6,
				Rest = 1.1,
				Range = 20,
				Radius = 5,
				Length = 27,
				Push = 25,
			},
		},
		Pack = { 2, 4 },
		Color = rgb(122, 84, 72),
		Glow = rgb(255, 190, 90),
	},
	Spitcap = {
		Name = "Spitcap",
		Text = "Lobs spores from afar. Get close to it.",
		Health = 38,
		Speed = 22,
		Radius = 5,
		Height = 13,
		Loot = { Ore = 0.6, Coal = 0.6 },
		Attacks = {
			{ Look = "Spit", Damage = 12, Warning = 1.25, Rest = 1.6, Range = 92, Radius = 10, Push = 10 },
		},
		Keep = 55,
		Pack = { 1, 2 },
		Color = rgb(206, 92, 116),
		Glow = rgb(150, 255, 150),
	},
	Lurkstone = {
		Name = "Lurkstone",
		Text = "Looks like ore, but it blinks.",
		Health = 90,
		Speed = 26,
		Radius = 6.5,
		Height = 12,
		Loot = { Ore = 4, Gems = 0.4 },
		Attacks = {
			{ Look = "Slam", Damage = 20, Warning = 0.85, Rest = 1.3, Range = 12, Radius = 17, Push = 50 },
		},
		Pack = { 1, 1 },
		Hides = true,
		Color = rgb(108, 96, 100),
		Glow = rgb(255, 120, 60),
	},
	Grumblehide = {
		Name = "Grumblehide",
		Text = "Slow and heavy. Step out of the mark, then hit.",
		Health = 210,
		Speed = 20,
		Radius = 9,
		Height = 20,
		Loot = { Ore = 4, Gems = 0.6 },
		Attacks = {
			{ Look = "Slam", Damage = 30, Warning = 1.15, Rest = 2, Range = 16, Radius = 24, Push = 80 },
			{
				Look = "Charge",
				Damage = 26,
				Warning = 1.1,
				Rest = 2.2,
				Range = 70,
				Radius = 10,
				Length = 95,
				Push = 95,
			},
		},
		Pack = { 1, 1 },
		Firm = true,
		Color = rgb(88, 98, 116),
		Glow = rgb(110, 220, 255),
	},
	Hollowheart = {
		Name = "Hollowheart",
		Text = "A golem whose heart went out.",
		Health = 900,
		Speed = 24,
		Radius = 13,
		Height = 38,
		Loot = { Gems = 14, Ore = 20 },
		Attacks = {
			{ Look = "Slam", Damage = 30, Warning = 1.1, Rest = 1.5, Range = 22, Radius = 32, Push = 95 },
			{
				Look = "Ring",
				Damage = 22,
				Warning = 1.2,
				Rest = 1.6,
				Range = 90,
				Radius = 125,
				Speed = 62,
				Push = 60,
			},
			{ Look = "Rocks", Damage = 20, Warning = 1.4, Rest = 1.4, Range = 130, Radius = 13, Count = 7, Push = 20 },
			{
				Look = "Charge",
				Damage = 32,
				Warning = 1.05,
				Rest = 2,
				Range = 100,
				Radius = 14,
				Length = 125,
				Push = 100,
			},
		},
		Pack = { 1, 1 },
		Firm = true,
		Boss = true,
		Color = rgb(58, 52, 66),
		Glow = rgb(255, 70, 90),
	},
}

local Boss = {
	Wakes = 85,
	Leash = 190,
	ForgetSeconds = 12,
	BackSeconds = 300,
	PerHelper = 0.6, -- more health for each golem beyond the first
	Angry = 0.5, -- below this share of its health it is faster and calls gnawlings
	AngryPause = 0.65,
	PatienceSeconds = 2.5, -- to get close enough for the attack whose turn it is
	CallSeconds = 16,
	Calls = 3,
}

local Levels: { Level } = {
	{
		Name = "Mossy Halls",
		Text = "Stone and coal. A few gnawlings.",
		Rooms = 7,
		Veins = { Stone = 13, Coal = 10, Ore = 7 },
		Mobs = { { Kind = "Gnawling", Share = 1, From = 0 }, { Kind = "Spitcap", Share = 0.4, From = 4 } },
		Hidden = 0,
		Fierce = 1,
		Tough = 1,
		Rock = rgb(112, 116, 104),
		Floor = rgb(92, 98, 80),
		Glow = rgb(170, 255, 140),
		Fog = rgb(22, 32, 28),
		Ambient = rgb(98, 112, 100),
		Sight = 330,
	},
	{
		Name = "Amber Tunnels",
		Text = "Plenty of ore. Spitcaps shoot from afar.",
		Rooms = 8,
		Veins = { Stone = 6, Coal = 12, Ore = 15, RichOre = 2 },
		Mobs = {
			{ Kind = "Gnawling", Share = 1, From = 0 },
			{ Kind = "Spitcap", Share = 0.8, From = 0 },
			{ Kind = "Grumblehide", Share = 0.25, From = 5 },
		},
		Hidden = 2,
		Fierce = 1.55,
		Tough = 1.5,
		Rock = rgb(134, 98, 70),
		Floor = rgb(108, 80, 58),
		Glow = rgb(255, 186, 84),
		Fog = rgb(38, 24, 16),
		Ambient = rgb(114, 92, 74),
		Sight = 300,
	},
	{
		Name = "Glowcap Hollows",
		Text = "Rich ore and the first gems. Some rocks blink.",
		Rooms = 8,
		Veins = { Coal = 8, Ore = 13, RichOre = 6, Gems = 5 },
		Mobs = {
			{ Kind = "Gnawling", Share = 0.8, From = 0 },
			{ Kind = "Spitcap", Share = 1, From = 0 },
			{ Kind = "Grumblehide", Share = 0.4, From = 2 },
		},
		Hidden = 4,
		Fierce = 2.2,
		Tough = 2.1,
		Rock = rgb(74, 92, 112),
		Floor = rgb(58, 72, 88),
		Glow = rgb(90, 240, 230),
		Fog = rgb(12, 26, 38),
		Ambient = rgb(78, 100, 116),
		Sight = 270,
	},
	{
		Name = "Violet Depths",
		Text = "Gems everywhere. So are grumblehides.",
		Rooms = 9,
		Veins = { Ore = 9, RichOre = 10, Gems = 11, Geode = 1 },
		Mobs = {
			{ Kind = "Gnawling", Share = 0.8, From = 0 },
			{ Kind = "Spitcap", Share = 0.8, From = 0 },
			{ Kind = "Grumblehide", Share = 0.7, From = 0 },
		},
		Hidden = 5,
		Fierce = 2.9,
		Tough = 2.9,
		Rock = rgb(84, 70, 112),
		Floor = rgb(64, 54, 86),
		Glow = rgb(214, 130, 255),
		Fog = rgb(24, 14, 38),
		Ambient = rgb(108, 94, 132),
		Sight = 240,
	},
	{
		Name = "The Last Ember",
		Text = "Great geodes, and what guards them.",
		Rooms = 8,
		Veins = { RichOre = 10, Gems = 15, Geode = 5 },
		Mobs = {
			{ Kind = "Gnawling", Share = 0.8, From = 0 },
			{ Kind = "Spitcap", Share = 0.8, From = 0 },
			{ Kind = "Grumblehide", Share = 1, From = 0 },
		},
		Hidden = 6,
		Fierce = 3.7,
		Tough = 3.8,
		Rock = rgb(78, 52, 54),
		Floor = rgb(60, 42, 44),
		Glow = rgb(255, 96, 72),
		Fog = rgb(34, 10, 12),
		Ambient = rgb(132, 96, 92),
		Sight = 230,
		Boss = "Hollowheart",
	},
}

local Camp = {
	Name = "The Camp",
	Rock = rgb(128, 108, 88),
	Floor = rgb(116, 94, 72),
	Glow = rgb(255, 196, 110),
	Fog = rgb(40, 28, 20),
	Ambient = rgb(140, 122, 102),
	Sight = 420,
	-- Where things stand, from the middle
	Lift = { X = 0, Z = -62 },
	Anvil = { X = 58, Z = 6 },
	Chest = { X = -58, Z = 6 },
	Stair = { X = 0, Z = 74 },
	Start = { X = 0, Z = 20 }, -- in front of the stair, with room for the camera behind
}

-- On the island: the stair down
local Door = { Position = Vector3.new(-86, 0, 34), Radius = 26, Out = Vector3.new(-60, 0, 24) }

-- The most precious last: when the bag is full it pushes out what comes before it
local Worth = { "Stone", "Coal", "Ore", "Gems" }

return table.freeze({
	Rules = table.freeze(Rules),
	CaveIn = table.freeze(CaveInAttack),
	Veins = table.freeze(Veins),
	Mobs = table.freeze(Mobs),
	Boss = table.freeze(Boss),
	Levels = table.freeze(Levels),
	Camp = table.freeze(Camp),
	Door = table.freeze(Door),
	Worth = table.freeze(Worth),
})
