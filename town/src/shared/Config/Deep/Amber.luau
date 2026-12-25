--!strict
-- Amber Tunnels: level 2 of the Deep. How it looks is in client/Deep/Areas/Amber.
local Types = require(script.Parent.DeepTypes)

local rgb = Color3.fromRGB

local Mobs: { [string]: Types.MobKind } = {}

local Veins: { [string]: Types.VeinKind } = {}

local Level: Types.Level = {
	Key = "Amber",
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
