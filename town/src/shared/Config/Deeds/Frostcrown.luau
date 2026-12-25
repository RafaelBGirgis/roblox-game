--!strict
-- Things to do on the Frostcrown, all for the Snowed-in One and those who live under his hand: his watch fires, the shafts that the
-- snow shut, the road house in the ice, the cairn at the pass. What stands there is in World/Deeds/Frostcrown, what the doer
-- sees change in client/Deeds/Frostcrown. Within is three to five times what the smallest golem needs (scale 4, 29 studs a
-- second, 0.7 of that uphill): quick, but never unfair.
local Types = require(script.Parent.Types)

local deeds: { Types.Deed } = {
	{
		Id = "FrostcrownBeacons",
		Name = "The Watch Fires",
		Hint = "Four cold fire bowls stand along the giant's back. Once they led people home.",
		Done = "Four fires on his back! Nobody will lose the way tonight.",
		Steps = {
			{ Kind = "Stomp", Text = "Stomp to strike the first spark", X = 884, Z = 34, Radius = 32, Count = 1 },
			{ Kind = "Reach", Text = "Carry the fire to the next bowl", X = 910, Z = -80, Radius = 30, Within = 30 },
			{
				Kind = "Reach",
				Text = "On along the ridge, before it dies",
				X = 920,
				Z = -190,
				Radius = 30,
				Within = 26,
			},
			{ Kind = "Reach", Text = "The last bowl", X = 910, Z = -270, Radius = 30, Within = 22 },
		},
		Reward = { Ore = 8 },
		Again = 900,
		Order = 1,
	},
	{
		Id = "FrostcrownShake",
		Name = "The Snowed-in Shafts",
		Hint = "Snow came down and shut the two old shafts north of the mine.",
		Done = "Both shafts are open. And look what the frost has loosened!",
		Steps = {
			{ Kind = "Stomp", Text = "Stomp until the snow slides away", X = 636, Z = -84, Radius = 32, Count = 3 },
			{ Kind = "Stomp", Text = "Now the upper shaft", X = 582, Z = -150, Radius = 32, Count = 3 },
		},
		Reward = { Gems = 1 },
		Again = 1200,
		Order = 2,
	},
	{
		Id = "FrostcrownEmber",
		Name = "An Ember for the Road House",
		Hint = "The road house froze shut in one night. The herders' fire by the river still burns.",
		Done = "The door opens again. All are well, and the kettle is on.",
		Steps = {
			{ Kind = "Stand", Text = "Stand still and take up an ember", X = 690, Z = 228, Radius = 30, Seconds = 4 },
			{
				Kind = "Reach",
				Text = "Bring it to the road house",
				X = 888,
				Z = 226,
				Radius = 32,
				Carry = "Ember",
				Within = 52,
			},
			{
				Kind = "Stand",
				Text = "Hold the ember to the ice",
				X = 888,
				Z = 226,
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
		Name = "The Cairn at the Pass",
		Hint = "Masons want to set a way mark where the road ends, but the wind takes their hands.",
		Done = "It stands. Whoever comes over the pass in snow will find the road.",
		Steps = {
			{
				Kind = "Sit",
				Text = "Sit down and keep the wind off them",
				X = 922,
				Z = -132,
				Radius = 32,
				Seconds = 14,
			},
		},
		Reward = { Ore = 6, Stone = 20 },
		Again = 900,
		Order = 4,
	},
}

return deeds
