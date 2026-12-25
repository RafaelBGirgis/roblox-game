--!strict
-- Things to do in Elderwood: wood and mushrooms. What stands there is in server/World/Deeds/Elderwood, what the doer
-- sees change in client/Deeds/Elderwood.
local Types = require(script.Parent.Types)

local deeds: { Types.Deed } = {
	{
		Id = "ElderwoodSawmill",
		Name = "A Log for the Little Sawmill",
		Hint = "A fallen log at the west edge of the wood. The sawmill is far too small to fetch it.",
		Done = "Forty planks from one log! The sawyer wants to know if you take holidays.",
		Steps = {
			{ Kind = "Reach", Text = "Pick up the fallen log", X = 840, Z = 1520, Radius = 30 },
			{
				Kind = "Reach",
				Text = "Carry it to the little sawmill",
				X = 920,
				Z = 1430,
				Radius = 30,
				Carry = "Log",
				Within = 90,
			},
			{
				Kind = "Stand",
				Text = "Hold still while they saw",
				X = 920,
				Z = 1430,
				Radius = 30,
				Seconds = 6,
				Within = 60,
			},
		},
		Reward = { Wood = 55 },
		Again = 900,
		Order = 1,
	},
	{
		Id = "ElderwoodCones",
		Name = "Cone Rain",
		Hint = "The tallest pine in the north of Elderwood keeps its cones where no ladder reaches.",
		Done = "It rained cones! We wore pots on our heads. Best weather all year.",
		Steps = {
			{
				Kind = "Stomp",
				Text = "Jump and stomp under the pine",
				X = 1690,
				Z = 1040,
				Radius = 45,
				Count = 4,
				Within = 90,
			},
		},
		Reward = { Wood = 40 },
		Again = 720,
		Order = 2,
	},
	{
		Id = "ElderwoodShy",
		Name = "The Shy Ones",
		Hint = "A mossy hollow in the east of Elderwood. Somebody lives there, but only after dark.",
		Done = "They left mushrooms at your feet. They think you are a very polite hill.",
		Steps = {
			{
				Kind = "Sit",
				Text = "Sit very still in the hollow",
				X = 1740,
				Z = 1780,
				Radius = 35,
				Seconds = 25,
				Within = 150,
				NightOnly = true,
			},
		},
		Reward = { Mushrooms = 40 },
		Again = 900,
		Order = 3,
	},
	{
		Id = "ElderwoodCaps",
		Name = "Follow the Glowing Caps",
		Hint = "Blue caps on the high ground in the south-east. They light up for whoever is quick.",
		Done = "A whole ring came up behind you! The cook is already frying.",
		Steps = {
			{ Kind = "Reach", Text = "Touch the first blue cap", X = 1880, Z = 2010, Radius = 30 },
			{ Kind = "Reach", Text = "Quick, to the next cap!", X = 1900, Z = 1950, Radius = 30, Within = 14 },
			{ Kind = "Reach", Text = "And the last one!", X = 1925, Z = 1885, Radius = 30, Within = 14 },
			{ Kind = "Run", Text = "Run rings around it", X = 1925, Z = 1885, Radius = 45, Seconds = 8, Within = 40 },
		},
		Reward = { Mushrooms = 38, Wood = 8 },
		Again = 720,
		Order = 4,
	},
}

return deeds
