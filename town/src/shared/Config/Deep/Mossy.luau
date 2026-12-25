--!strict
-- Mossy Halls: level 1 of the Deep. How it looks is in client/Deep/Areas/Mossy.
local Types = require(script.Parent.DeepTypes)

local rgb = Color3.fromRGB

local Mobs: { [string]: Types.MobKind } = {}

local Veins: { [string]: Types.VeinKind } = {}

local Level: Types.Level = {
	Key = "Mossy",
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
