--!strict
-- Things to do in the Windy Downs. Each helps the people of Breathlee with their grain and wool, or keeps the Breathing
-- One company. What stands at each is in server/World/Deeds/Downs, what changes for the one who does it in
-- client/Deeds/Downs.
local Types = require(script.Parent.Types)

local DEEDS: { Types.Deed } = {
	{
		Id = "DownsWindbreak",
		Name = "The Fallen Stooks",
		Hint = "The sheaves were set up to dry, and his breath blew them over.",
		Done = "Every stook stands again. Two more dry days and we can bring them in.",
		Steps = {
			{
				Kind = "Stand",
				Text = "Stand still and keep the wind off",
				X = -1552,
				Z = 1456,
				Radius = 28,
				Seconds = 12,
			},
			{
				Kind = "Stand",
				Text = "Now the other strip, before he breathes",
				X = -1616,
				Z = 1486,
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
		Hint = "The sheaves lie ready on the old stone floor. We have only flails.",
		Done = "Six steps of yours, and a week of work is done. There will be bread.",
		Steps = {
			{ Kind = "Stomp", Text = "Jump and land on the sheaves", X = -1398, Z = 1548, Radius = 28, Count = 6 },
			{
				Kind = "Stand",
				Text = "Hold still while they fill the sacks",
				X = -1398,
				Z = 1548,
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
		Name = "Home to the Fold",
		Hint = "The flock is all over the low pasture. Walk wide round it, never through.",
		Done = "All of them are in the fold, and not one is lame. The dog admires you.",
		Steps = {
			{ Kind = "Reach", Text = "Begin west of the flock", X = -1132, Z = 1524, Radius = 26 },
			{ Kind = "Reach", Text = "Walk wide round the south side", X = -1075, Z = 1580, Radius = 26, Within = 60 },
			{ Kind = "Reach", Text = "Now round to the east", X = -1018, Z = 1530, Radius = 26, Within = 60 },
			{
				Kind = "Stand",
				Text = "Stand at the gap until the gate is shut",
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
		Name = "New Sails",
		Hint = "The weavers have made sailcloth for the bare mill at his feet.",
		Done = "Look, she turns! The mill has not ground a grain since my father's time.",
		Steps = {
			{ Kind = "Reach", Text = "Fetch the cloth at the weavers' house", X = -1090, Z = 1180, Radius = 28 },
			{
				Kind = "Reach",
				Text = "Carry it to the bare mill at his feet",
				X = -1628,
				Z = 1308,
				Radius = 30,
				Carry = "DownsKite",
				Within = 60,
			},
			{
				Kind = "Stand",
				Text = "Stand still while they bend it on",
				X = -1628,
				Z = 1308,
				Radius = 30,
				Seconds = 6,
				Within = 40,
			},
		},
		Reward = { Wool = 22 },
		Again = 900,
		Order = 4,
	},
	{
		Id = "DownsShade",
		Name = "Breathe with Him",
		Hint = "Three old stones before his face. Whoever rests there breathes as he does.",
		Done = "He breathed more slowly while you sat there. The whole valley felt it.",
		Steps = {
			{
				Kind = "Sit",
				Text = "Sit down with him and be quiet",
				X = -1270,
				Z = 1362,
				Radius = 28,
				Seconds = 18,
			},
		},
		Reward = { Wool = 18, Grain = 8 },
		Again = 900,
		Order = 5,
	},
}

return DEEDS
