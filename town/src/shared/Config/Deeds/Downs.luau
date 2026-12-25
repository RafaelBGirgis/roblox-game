--!strict
-- Things to do in the Windy Downs: a golem is a wall, a slow hill, a kite runner, a flail and a tree. Grain and wool.
-- What stands at each is in server/World/Deeds/Downs, what changes for the one who does it in client/Deeds/Downs.
local Types = require(script.Parent.Types)

local DEEDS: { Types.Deed } = {
	{
		Id = "DownsWindbreak",
		Name = "The Windbreak",
		Hint = "The wind keeps taking the little haystacks apart.",
		Done = "Not one straw lost! You make a lovely wall. Ever thought of a door?",
		Steps = {
			{
				Kind = "Stand",
				Text = "Stand still. Be a wall against the wind.",
				X = -1460,
				Z = 1232,
				Radius = 28,
				Seconds = 12,
			},
			{
				Kind = "Stand",
				Text = "Now shelter the other yard. Quick!",
				X = -1392,
				Z = 1286,
				Radius = 28,
				Seconds = 12,
				Within = 60,
			},
		},
		Reward = { Grain = 30 },
		Again = 900,
		Order = 1,
	},
	{
		Id = "DownsThresh",
		Name = "The Threshing Floor",
		Hint = "Sheaves lie ready on a round floor. Flails are so small.",
		Done = "Six stomps, a week of flailing. The floor asks for a day off.",
		Steps = {
			{ Kind = "Stomp", Text = "Jump and land on the sheaves", X = -1650, Z = 1470, Radius = 28, Count = 6 },
			{
				Kind = "Stand",
				Text = "Hold still while they sweep up",
				X = -1650,
				Z = 1470,
				Radius = 28,
				Seconds = 5,
				Within = 60,
			},
		},
		Reward = { Grain = 34 },
		Again = 900,
		Order = 2,
	},
	{
		Id = "DownsRoundUp",
		Name = "Wide Round the Flock",
		Hint = "Sheep run from anything big. Walk wide round them.",
		Done = "All in! The sheep say you are a very slow hill.",
		Steps = {
			{ Kind = "Reach", Text = "Begin west of the flock", X = -1132, Z = 1524, Radius = 26 },
			{ Kind = "Reach", Text = "Walk wide round the south side", X = -1075, Z = 1580, Radius = 26, Within = 60 },
			{ Kind = "Reach", Text = "Now round to the east", X = -1018, Z = 1530, Radius = 26, Within = 60 },
			{
				Kind = "Stand",
				Text = "Be the gate until they latch it",
				X = -1075,
				Z = 1500,
				Radius = 26,
				Seconds = 4,
				Within = 60,
			},
		},
		Reward = { Wool = 24 },
		Again = 900,
		Order = 3,
	},
	{
		Id = "DownsKite",
		Name = "The Long Kite",
		Hint = "A kite too big for anybody to launch waits on a hilltop.",
		Done = "It's up! Highest kite we ever flew. We let go of you long ago.",
		Steps = {
			{ Kind = "Reach", Text = "Take the kite on the hilltop", X = -944, Z = 1264, Radius = 28 },
			{
				Kind = "Reach",
				Text = "Run downhill with it!",
				X = -1060,
				Z = 1050,
				Radius = 34,
				Carry = "DownsKite",
				Within = 25,
			},
			{
				Kind = "Run",
				Text = "Keep running, it is nearly up",
				X = -1060,
				Z = 1050,
				Radius = 70,
				Seconds = 7,
				Carry = "DownsKite",
				Within = 40,
			},
		},
		Reward = { Wool = 22 },
		Again = 900,
		Order = 4,
	},
	{
		Id = "DownsShade",
		Name = "Shade for Shepherds",
		Hint = "No tree on this hill, and three shepherds who are much too warm.",
		Done = "Best nap this summer. You are a very good tree.",
		Steps = {
			{ Kind = "Sit", Text = "Sit down and be shade", X = -1600, Z = 1290, Radius = 28, Seconds = 18 },
		},
		Reward = { Wool = 18, Grain = 8 },
		Again = 900,
		Order = 5,
	},
}

return DEEDS
