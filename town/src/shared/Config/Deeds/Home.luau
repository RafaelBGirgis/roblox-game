--!strict
-- Things to do in the Waking Meadow. They teach the body: stomp, sit, run, carry, stand still. Short, and near the start.
local Types = require(script.Parent.Types)

local deeds: { Types.Deed } = {
	{
		Id = "HomeDrum",
		Name = "The Wake-up Drum",
		Hint = "A drum as big as a pond. Jump on it.",
		Done = "Three thumps! Every cup in town jumped and landed full.",
		Steps = {
			{ Kind = "Stomp", Text = "Jump and land on the drum, 3 times", X = -70, Z = -150, Radius = 30, Count = 3 },
		},
		Reward = { Stone = 24, Ore = 6 },
		Again = 600,
		Order = 1,
	},
	{
		Id = "HomeWash",
		Name = "Washing Day",
		Hint = "The washing keeps blowing away. Sit down and be a wall.",
		Done = "You sat so still that we dried the whole town's socks behind you.",
		Steps = {
			{ Kind = "Sit", Text = "Sit on the moss cushion", X = 180, Z = -30, Radius = 30, Seconds = 12 },
		},
		Reward = { Wood = 40 },
		Again = 600,
		Order = 2,
	},
	{
		Id = "HomeWhirl",
		Name = "The Still Pinwheels",
		Hint = "No wind today. Run in the ring and make some.",
		Done = "The pinwheels sawed a week of planks. And one hat. Sorry, hat.",
		Steps = {
			{ Kind = "Run", Text = "Run round inside the pinwheels", X = 40, Z = -225, Radius = 45, Seconds = 15 },
		},
		Reward = { Wood = 55 },
		Again = 720,
		Order = 3,
	},
	{
		Id = "HomeBell",
		Name = "A Beam for the Bell",
		Hint = "The miners' bell has no beam to hang from. There are logs in the south.",
		Done = "The shift bell rings again! Nobody is glad of it but the bell.",
		Steps = {
			{ Kind = "Reach", Text = "Pick up a log", X = -30, Z = 300, Radius = 30 },
			{
				Kind = "Reach",
				Text = "Carry it to the bell posts",
				X = -120,
				Z = 190,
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
		Name = "Half Past Golem",
		Hint = "A sundial with nothing to cast the shadow. You would do.",
		Done = "It is half past golem. Every clock in town is set by your shadow now.",
		Steps = {
			{
				Kind = "Stand",
				Text = "Stand still in the ring of stones",
				X = 190,
				Z = -190,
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
