--!strict
-- The Deep: the mine under the island (KINGDOM.md). Level 0 is the camp, 1 to 5 go down. Lengths are studs, for golems
-- of scale 4; everybody has that size down there.
--
-- Every level is an area with a file of its own in Config/Deep: its mobs, veins, sites, hazards and finds. Here is
-- what all of them share.
local Areas = script.Parent.Deep
local Endless = require(Areas.Endless)
local Floors = require(Areas.Floors)
local Rooms = require(Areas.Rooms)
local Types = require(Areas.DeepTypes)

export type VeinKind = Types.VeinKind
export type Attack = Types.Attack
export type Stay = { Seconds: number, Every: number, Share: number }
export type MobKind = Types.MobKind
export type Site = Types.Site
export type Effect = Types.Effect
export type Hazard = Types.Hazard
export type Level = Types.Level

-- From the top down
local AREAS: { Types.Area } = {
	require(Areas.Mossy) :: any,
	require(Areas.Amber) :: any,
	require(Areas.Glowcap) :: any,
	require(Areas.Violet) :: any,
	require(Areas.Ember) :: any,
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
	-- With a wall behind it the camera comes right up to the hero's back: nearer than From the body fades, so that
	-- the way ahead stays in sight

	Hit = { Reach = 15, Angle = 75, Cooldown = 0.42, Most = 3, Knock = 9, Stun = 0.35 },
	-- Every third blow in a row is a big one
	Combo = { Every = 3, Within = 1.1, Force = 1.8, Stun = 0.8, Knock = 20 },
	MissHint = { After = 3, Pause = 25 }, -- strikes at nothing in a row, and seconds, until the next word on where ore is
	Dash = { Speed = 130, Cooldown = 1.6, SafeSeconds = 0.45 },
	HelpShare = 0.1, -- of a vein or mob, to get its loot

	Arrive = { Aside = 20, Apart = 16, Places = 6 }, -- heroes who come while others stand on the lift: beside it, in its light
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
	-- Hazards: rocks fall this far around, danger makes those that seek a golem come faster, and places far from every
	-- golem keep still
	Hazard = { Faster = 0.1, Spread = 30, Near = 170 },
	NookBehind = 5, -- cells between a cracked wall and the middle of the secret room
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
}

local Boss = {
	Wakes = 85,
	Leash = 190,
	ForgetSeconds = 12,
	BackSeconds = 300,
	PerHelper = 0.6, -- more health for each golem beyond the first
	Angry = 0.5, -- below this share of its health it is faster and calls gnawlings
	AngryPause = 0.65,
	FurySeconds = 1.8, -- it rears up when that begins, and nothing reaches it meanwhile
	PatienceSeconds = 2.5, -- to get close enough for the attack whose turn it is
	CallSeconds = 16,
	Calls = 3,
	Beside = 44, -- studs between two who sleep in one arena
}

-- The shaft down from a level is barred until its guardian has fallen once, or the golem is this mighty: the levels of
-- Thick Skin and Heavy Fists together. That is more than most have by then, so the guardian is the shorter way. Nothing
-- but the last guardian's fall opens the last one, to the endless depths.
local GateMight: { number } = { 10, 18, 26, 34 }

-- What an attack does, by how it looks
local Likes: { [string]: string } = {}
local function learn(attack: Attack?)
	if attack then
		Likes[attack.Look] = attack.Like or attack.Look
	end
end

local Levels: { Level } = {}
for number, area in AREAS do
	Levels[number] = area.Level
	for kind, site in Rooms.Sites(number) do
		area.Level.Sites[kind] = site
	end
	table.insert(area.Level.Hazards, Rooms.Plate())
	for kind, config in area.Mobs do
		assert(Mobs[kind] == nil, `two mobs are called {kind}`)
		Mobs[kind] = config
	end
	for kind, config in area.Veins do
		assert(Veins[kind] == nil, `two veins are called {kind}`)
		Veins[kind] = config
	end
	for _, hazard in area.Level.Hazards do
		learn(hazard.Attack)
	end
	for _, site in area.Level.Sites do
		learn(site.Does.Attack)
		learn(if site.All then site.All.Does.Attack else nil)
	end
end
for _, config in Mobs do
	learn(config.Bursts)
	learn(if config.Fury then config.Fury.Attack else nil)
	for _, attack in config.Attacks do
		learn(attack)
	end
end

-- `#Levels` and loops know the five levels only. Any number after them is a floor of the endless depths, made when it is
-- first asked for
local source: Floors.Source = { Levels = table.clone(Levels), Mobs = Mobs }
local floors: { [number]: Level } = {}
setmetatable(Levels :: any, {
	__index = function(_, number: unknown): Level?
		if type(number) ~= "number" or number <= #source.Levels or number > Endless.Most or number % 1 ~= 0 then
			return nil
		end
		local floor = floors[number]
		if floor == nil then
			floor = Floors.Make(source, number)
			floors[number] = floor
		end
		return floor
	end,
})

local Camp = {
	Name = "The Camp",
	Rock = rgb(128, 108, 88),
	Floor = rgb(116, 94, 72),
	Glow = rgb(255, 196, 110),
	Fog = rgb(40, 28, 20),
	Ambient = rgb(190, 166, 140),
	Sight = 420,
	-- Where things stand, from the middle
	Lift = { X = 0, Z = -62 },
	Anvil = { X = 58, Z = 6 },
	Chest = { X = -58, Z = 6 },
	Stair = { X = 0, Z = 74 },
	Start = { X = 0, Z = 20 }, -- in front of the stair, with room for the camera behind
}

-- On the island: the stair down. Out is so far off that the camera, behind the golem's back, sees past the rocks.
local Door = { Position = Vector3.new(-86, 0, 34), Radius = 26, Out = Vector3.new(-8, 0, 3) }

-- The sets of sculptures (MeshConfig) the mine is drawn with: everywhere, and on each level
local Sets = {
	Always = { "DeepCave", "DeepShared", "DeepRoom", "DeepCamp" },
	Levels = { "DeepMossy", "DeepAmber", "DeepGlowcap", "DeepViolet", "DeepEmber" },
}

-- The sets that a level or a floor is drawn with, itself first
local function setsOf(number: number): { string }
	local list: { string } = {}
	local level = Levels[number]
	for _, area in if level then level.Sets or { number } else {} do
		table.insert(list, Sets.Levels[area])
	end
	return list
end

-- The most precious last: when the bag is full it pushes out what comes before it
local Worth = { "Stone", "Coal", "Ore", "Gems" }

return table.freeze({
	Rules = table.freeze(Rules),
	Likes = table.freeze(Likes),
	Veins = table.freeze(Veins),
	Mobs = table.freeze(Mobs),
	Boss = table.freeze(Boss),
	GateMight = table.freeze(GateMight),
	Levels = table.freeze(Levels),
	Camp = table.freeze(Camp),
	Door = table.freeze(Door),
	Sets = table.freeze(Sets),
	SetsOf = setsOf,
	Worth = table.freeze(Worth),
})
