--!strict
-- What there is to do in the Coral Shallows. All of it is about fish and the people who catch them; what stands at each
-- deed is built in World/Deeds/Shallows, what the player sees change in client/Deeds/Shallows.
local Types = require(script.Parent.Types)

local Shallows: { Types.Deed } = {
	{
		Id = "ShallowsSplash",
		Name = "The Big Splash",
		Hint = "A school of fat fish hides in the weeds. The nets wait a little way west.",
		Done = "Best net day ever! Grandma says do it again, but with less wave on the washing.",
		Steps = {
			{
				Kind = "Stomp",
				Text = "Jump in the weeds to scare the fish out",
				X = 410,
				Z = 2415,
				Radius = 32,
				Count = 3,
			},
			{ Kind = "Run", Text = "Run and splash to drive them west", X = 364, Z = 2447, Radius = 48, Seconds = 8 },
			{ Kind = "Stomp", Text = "One last big jump beside the nets", X = 318, Z = 2478, Radius = 30, Count = 1 },
		},
		Reward = { Fish = 36 },
		Again = 900,
		Order = 1,
	},
	{
		Id = "ShallowsTow",
		Name = "The Ship That Sat Down",
		Hint = "A tiny ship sits high and dry on the sand, a long way from its harbour.",
		Done = "The captain says he was never stuck, only resting. He left you his whole catch anyway.",
		Steps = {
			{ Kind = "Reach", Text = "Pick the little ship up off the sand", X = 400, Z = 3000, Radius = 28 },
			{
				Kind = "Reach",
				Text = "Carry it east to the two mooring posts",
				X = 620,
				Z = 2990,
				Radius = 30,
				Carry = "Ship",
				Within = 150,
			},
			{ Kind = "Sit", Text = "Sit down while they tie her up", X = 620, Z = 2990, Radius = 34, Seconds = 4 },
		},
		Reward = { Fish = 30 },
		Again = 900,
		Order = 2,
	},
	{
		Id = "ShallowsShells",
		Name = "Four Sleepy Shells",
		Hint = "Four big shells sleep in a row. They wake one by one, and only in order.",
		Done = "They are singing! It is one note, and they are very proud of it.",
		Steps = {
			{ Kind = "Stomp", Text = "Stomp beside the pink shell", X = 1080, Z = 2460, Radius = 25, Count = 1 },
			{
				Kind = "Stomp",
				Text = "Quick, the yellow one, before pink naps",
				X = 1090,
				Z = 2520,
				Radius = 25,
				Count = 1,
				Within = 25,
			},
			{ Kind = "Stomp", Text = "Now the green shell", X = 1100, Z = 2580, Radius = 25, Count = 1, Within = 25 },
			{
				Kind = "Stomp",
				Text = "And the lilac one, last in the row",
				X = 1150,
				Z = 2625,
				Radius = 25,
				Count = 1,
				Within = 25,
			},
		},
		Reward = { Fish = 26 },
		Again = 720,
		Order = 3,
	},
	{
		Id = "ShallowsBeacon",
		Name = "The Tallest Lighthouse",
		Hint = "At night the boats cannot find the last sand in the south. Someone tall should stand there.",
		Done = "All boats home! The children ask if you can be a lighthouse every night. And a slide by day.",
		Steps = {
			{
				Kind = "Stand",
				Text = "Stand still in the ring. Be a light.",
				X = 520,
				Z = 3170,
				Radius = 26,
				Seconds = 20,
				NightOnly = true,
			},
		},
		Reward = { Fish = 32 },
		Again = 900,
		Order = 4,
	},
}

return Shallows
