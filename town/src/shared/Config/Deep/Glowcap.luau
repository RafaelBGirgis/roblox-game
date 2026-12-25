--!strict
-- Glowcap Hollows: level 3 of the Deep. How it looks is in client/Deep/Areas/Glowcap.
local Types = require(script.Parent.DeepTypes)

local rgb = Color3.fromRGB

local Mobs: { [string]: Types.MobKind } = {}

local Veins: { [string]: Types.VeinKind } = {}

local Level: Types.Level = {
	Key = "Glowcap",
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
