--!strict
-- Things to do on the Frostcrown: fire, snow and cold, for gems and ore. What stands there is in World/Deeds/Frostcrown,
-- what the doer sees change in client/Deeds/Frostcrown. Every step's middle is on ground a golem stands on well.
-- Within: the smallest golem (scale 4, 58 studs a second, 0.7 of that uphill) walks from the far edge of one circle
-- into the next in 3.3, 3.0 and 2.2 seconds for the bowls and 5.7 for the ember, round what is too steep (measured on
-- Land, 2026-12-25). The times are four to five times that: quick, but never unfair.
local Types = require(script.Parent.Types)

local deeds: { Types.Deed } = {
	{
		Id = "FrostcrownBeacons",
		Name = "Fire up the Mountain",
		Hint = "Four cold fire bowls climb the west side. A fire only jumps if you are quick.",
		Done = "Four fires! The miners can see their soup again.",
		Steps = {
			{ Kind = "Stomp", Text = "Stomp to strike the first spark", X = 870, Z = 40, Radius = 34, Count = 1 },
			{ Kind = "Reach", Text = "Run the fire to the next bowl!", X = 910, Z = -80, Radius = 30, Within = 15 },
			{ Kind = "Reach", Text = "And the next, before it dies!", X = 920, Z = -190, Radius = 30, Within = 13 },
			{ Kind = "Reach", Text = "The last bowl, at the top!", X = 910, Z = -270, Radius = 30, Within = 11 },
		},
		Reward = { Ore = 8 },
		Again = 900,
		Order = 1,
	},
	{
		Id = "FrostcrownShake",
		Name = "Shake the Snow Off",
		Hint = "Two snow heaps glitter a little. Something under them wants out.",
		Done = "Our gems! We only buried them to keep them fresh.",
		Steps = {
			{ Kind = "Stomp", Text = "Stomp until the snow slides off", X = 1660, Z = 510, Radius = 36, Count = 3 },
			{ Kind = "Stomp", Text = "Now the heap down the slope", X = 1700, Z = 650, Radius = 36, Count = 3 },
		},
		Reward = { Gems = 1 },
		Again = 1200,
		Order = 2,
	},
	{
		Id = "FrostcrownEmber",
		Name = "An Ember for the Frozen Hut",
		Hint = "One hut up the slope is a block of ice. The fire pit below still glows.",
		Done = "Granny is thawed. She would like to finish her sentence now.",
		Steps = {
			{ Kind = "Stand", Text = "Hold still, let an ember hop on", X = 1270, Z = 500, Radius = 32, Seconds = 4 },
			{
				Kind = "Reach",
				Text = "Carry it up before it goes cold",
				X = 1140,
				Z = 360,
				Radius = 32,
				Carry = "Ember",
				Within = 26,
			},
			{
				Kind = "Stand",
				Text = "Hold the ember to the hut",
				X = 1140,
				Z = 360,
				Radius = 32,
				Seconds = 7,
				Carry = "Ember",
			},
		},
		Reward = { Gems = 1, Ore = 3 },
		Again = 900,
		Order = 3,
	},
	{
		Id = "FrostcrownSnowman",
		Name = "The Patient Model",
		Hint = "High in the snow, tiny sculptors wait for somebody big who can sit still.",
		Done = "We gave him your nose. It is a good nose, do not be sad.",
		Steps = {
			{ Kind = "Sit", Text = "Sit still and be their model", X = 1380, Z = 220, Radius = 34, Seconds = 14 },
		},
		Reward = { Ore = 6, Stone = 20 },
		Again = 900,
		Order = 4,
	},
}

return deeds
