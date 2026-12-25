--!strict
-- Things to do in the Weeping Fen: rain, herbs and clay. What stands there is in server/World/Deeds/Fen, what the
-- player sees change in client/Deeds/Fen.
local Types = require(script.Parent.Types)

-- The frog stones sit in a row on the north bank of Fen Water, smallest first.
local FROGS = { { -1560, 270 }, { -1480, 290 }, { -1400, 300 }, { -1320, 310 } }

local deeds: { Types.Deed } = {
	{
		Id = "FenBowl",
		Name = "The Great Rain Bowl",
		Hint = "A dry bowl as big as a pond. The cloud never stops over it for long.",
		Done = "You are the best gutter we ever had. The boats are out already!",
		Steps = {
			{ Kind = "Reach", Text = "Come to the great bowl", X = -752, Z = 188, Radius = 30 },
			{ Kind = "Rain", Text = "Find the cloud and get soaked", X = -752, Z = 188, Radius = 30, Seconds = 30 },
			{
				Kind = "Stand",
				Text = "Stand at the bowl and drip",
				X = -752,
				Z = 188,
				Radius = 30,
				Seconds = 6,
				Within = 150,
			},
		},
		Reward = { Herbs = 28 },
		Again = 900,
		Order = 1,
	},
	{
		Id = "FenBricks",
		Name = "The Brickyard",
		Hint = "The brickmakers have clay, but nobody heavy enough.",
		Done = "Six flat bricks and one footprint. We are keeping the footprint.",
		Steps = {
			{ Kind = "Reach", Text = "Come to the clay pit", X = -880, Z = 30, Radius = 28 },
			{
				Kind = "Reach",
				Text = "Carry the clay to the brickyard",
				X = -1080,
				Z = 70,
				Radius = 30,
				Carry = "FenClay",
			},
			{ Kind = "Stomp", Text = "Jump on the lumps: stomp them flat", X = -1080, Z = 70, Radius = 30, Count = 6 },
		},
		Reward = { Clay = 28 },
		Again = 900,
		Order = 2,
	},
	{
		Id = "FenFrogs",
		Name = "The Frog Chorus",
		Hint = "Four frogs of stone, asleep in a row. The small one wakes first.",
		Done = "They sing again! Grandmother says the tune is about soup.",
		Steps = {
			{
				Kind = "Stomp",
				Text = "Stomp to wake the smallest frog",
				X = FROGS[1][1],
				Z = FROGS[1][2],
				Radius = 26,
				Count = 2,
			},
			{
				Kind = "Stomp",
				Text = "Quick, the next one, before he nods off",
				X = FROGS[2][1],
				Z = FROGS[2][2],
				Radius = 26,
				Count = 2,
				Within = 45,
			},
			{
				Kind = "Stomp",
				Text = "And the third, she sleeps deeper",
				X = FROGS[3][1],
				Z = FROGS[3][2],
				Radius = 26,
				Count = 3,
				Within = 45,
			},
			{
				Kind = "Stomp",
				Text = "Now the old big one",
				X = FROGS[4][1],
				Z = FROGS[4][2],
				Radius = 28,
				Count = 4,
				Within = 45,
			},
		},
		Reward = { Herbs = 14, Clay = 10 },
		Again = 1200,
		Order = 3,
	},
	{
		Id = "FenFord",
		Name = "The Leg Bridge",
		Hint = "The herb pickers wait at the water with full baskets and dry feet.",
		Done = "Nobody got wet, and only one of us tickled you. Sorry about that.",
		Steps = {
			{ Kind = "Reach", Text = "Come to the pickers at the bank", X = -1445, Z = 408, Radius = 28 },
			{
				Kind = "Sit",
				Text = "Sit down: be their bridge",
				X = -1445,
				Z = 408,
				Radius = 28,
				Seconds = 16,
			},
		},
		Reward = { Herbs = 18 },
		Again = 600,
		Order = 4,
	},
}

return deeds
