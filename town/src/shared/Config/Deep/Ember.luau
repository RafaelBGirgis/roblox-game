--!strict
-- The Last Ember: level 5 of the Deep. How it looks is in client/Deep/Areas/Ember.
local Types = require(script.Parent.DeepTypes)

local rgb = Color3.fromRGB

local Mobs: { [string]: Types.MobKind } = {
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

local Veins: { [string]: Types.VeinKind } = {}

local Level: Types.Level = {
	Key = "Ember",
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
	Hazards = {
		{
			Name = "Cave-in",
			Notice = "Look out, rocks are falling!",
			Where = "Golem",
			Count = 0,
			Every = { 32, 55 },
			Attack = {
				Look = "Rocks",
				Damage = 15,
				Warning = 1.5,
				Rest = 0,
				Range = 0,
				Radius = 11,
				Count = 4,
				Push = 0,
			},
		},
	},
	Sites = {},
	Nook = nil,
	Finds = {},
	Reward = { Name = "", Text = "", Stat = "Health", Share = 0 },
}

return table.freeze({ Level = Level, Mobs = Mobs, Veins = Veins, Sounds = {} })
