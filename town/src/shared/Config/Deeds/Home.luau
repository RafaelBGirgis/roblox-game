--!strict
-- Things to do in the Waking Meadow. They teach the body: stomp, sit, run, carry, stand still. Short, and near the start.
-- Each helps a place that is there anyway: the spring, the wheat, the mill, the mine, the old stones (THEME.md).
local Types = require(script.Parent.Types)

local deeds: { Types.Deed } = {
	{
		Id = "HomeDrum",
		Name = "The Dry Spring",
		Hint = "A giant's footprint, and the spring in it has silted up. Stomp it free.",
		Done = "The spring runs again. There is water for the whole village.",
		Steps = {
			{
				Kind = "Stomp",
				Text = "Jump and land in the footprint, 3 times",
				X = 118,
				Z = 128,
				Radius = 30,
				Count = 3,
			},
		},
		Reward = { Stone = 24, Ore = 6 },
		Again = 600,
		Order = 1,
	},
	{
		Id = "HomeWash",
		Name = "Shelter for the Wheat",
		Hint = "The wind flattens the young wheat. Sit down beside it and be a wall.",
		Done = "The wheat stands. Out of the wind it grew a hand while you sat there.",
		Steps = {
			{ Kind = "Sit", Text = "Sit down beside the wheat", X = 196, Z = -112, Radius = 30, Seconds = 12 },
		},
		Reward = { Wood = 40 },
		Again = 600,
		Order = 2,
	},
	{
		Id = "HomeWhirl",
		Name = "The Still Mill",
		Hint = "No wind today, and no flour. Run round the mill and make some.",
		Done = "The sails turn and the flour runs. Bread for everybody tomorrow.",
		Steps = {
			{ Kind = "Run", Text = "Run round the windmill", X = 196, Z = -240, Radius = 45, Seconds = 15 },
		},
		Reward = { Wood = 55 },
		Again = 720,
		Order = 3,
	},
	{
		Id = "HomeBell",
		Name = "A Beam for the Mine",
		Hint = "The miners' hoist has no beam. The woodcutters have one ready, but it is too heavy for them.",
		Done = "The hoist stands. The miners lift their hats to you, and then the first bucket.",
		Steps = {
			{ Kind = "Reach", Text = "Pick up the beam at the woodcutters", X = -236, Z = -36, Radius = 30 },
			{
				Kind = "Reach",
				Text = "Carry it to the hoist beside the mine",
				X = -158,
				Z = 66,
				Radius = 30,
				Carry = "Log",
				Within = 120,
			},
		},
		Reward = { Stone = 36, Ore = 9 },
		Again = 900,
		Order = 4,
	},
	{
		Id = "HomeSundial",
		Name = "The Listening Stones",
		Hint = "A ring of old stones that only wake for a giant. Stand still among them.",
		Done = "The runes woke one by one. The giants put these stones here. They know you.",
		Steps = {
			{
				Kind = "Stand",
				Text = "Stand still in the ring of stones",
				X = -40,
				Z = 262,
				Radius = 30,
				Seconds = 10,
			},
		},
		Reward = { Stone = 24, Wood = 20 },
		Again = 600,
		Order = 5,
	},
}

return deeds
