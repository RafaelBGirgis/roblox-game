--!strict
-- Violet Depths: level 4 of the Deep. How it looks is in client/Deep/Areas/Violet.
local Types = require(script.Parent.DeepTypes)

local rgb = Color3.fromRGB

local Mobs: { [string]: Types.MobKind } = {}

local Veins: { [string]: Types.VeinKind } = {}

local Level: Types.Level = {
	Key = "Violet",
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
