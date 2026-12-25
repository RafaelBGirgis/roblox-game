--!strict
-- What there is to do in the Coral Shallows: for the fishers of Waderslee, and one for the Wader himself. What stands at each
-- deed is built in World/Deeds/Shallows, what the player sees change in client/Deeds/Shallows.
local Types = require(script.Parent.Types)

local Shallows: { Types.Deed } = {
	{
		Id = "ShallowsSplash",
		Name = "The Herring Behind the Tower",
		Hint = "The herring stand in deep water, out of reach of every net. A giant could drive them in.",
		Done = "The nets are full to the floats. There will be smoke over the racks for a week.",
		Steps = {
			{
				Kind = "Stomp",
				Text = "Jump in the water behind the shoal",
				X = 1046,
				Z = 2876,
				Radius = 32,
				Count = 3,
			},
			{
				Kind = "Run",
				Text = "Run and drive the shoal to the shore",
				X = 1002,
				Z = 2890,
				Radius = 48,
				Seconds = 8,
			},
			{ Kind = "Stomp", Text = "One last jump beside the nets", X = 958, Z = 2902, Radius = 30, Count = 1 },
		},
		Reward = { Fish = 36 },
		Again = 900,
		Order = 1,
	},
	{
		Id = "ShallowsTow",
		Name = "The Boat on the Sand",
		Hint = "The storm threw a boat high on the southern beach. Her crew cannot move her.",
		Done = "She floats, and nothing is broken. Her crew sends you the first catch.",
		Steps = {
			{ Kind = "Reach", Text = "Lift the boat off the sand", X = 716, Z = 3088, Radius = 28 },
			{
				Kind = "Reach",
				Text = "Carry her to the harbour of Waderslee",
				X = 974,
				Z = 2808,
				Radius = 25,
				Carry = "Boat",
				Within = 150,
			},
			{ Kind = "Sit", Text = "Sit down while they tie her up", X = 974, Z = 2808, Radius = 28, Seconds = 4 },
		},
		Reward = { Fish = 30 },
		Again = 900,
		Order = 2,
	},
	{
		Id = "ShallowsShells",
		Name = "The Stones Behind Him",
		Hint = "Four rune stones lead down to the Wader's back. The sand has nearly swallowed them.",
		Done = "All four are awake. The oldest fisher says he saw the Wader breathe in.",
		Steps = {
			{
				Kind = "Stomp",
				Text = "Stomp beside the first sunken stone",
				X = 1088,
				Z = 2590,
				Radius = 25,
				Count = 1,
			},
			{
				Kind = "Stomp",
				Text = "On to the second, while the first glows",
				X = 1094,
				Z = 2640,
				Radius = 25,
				Count = 1,
				Within = 25,
			},
			{
				Kind = "Stomp",
				Text = "The third, at the edge of the sea",
				X = 1088,
				Z = 2690,
				Radius = 25,
				Count = 1,
				Within = 25,
			},
			{
				Kind = "Stomp",
				Text = "The last one, close behind his back",
				X = 1072,
				Z = 2738,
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
		Name = "The Fire on the Last Sand",
		Hint = "On dark nights the boats miss the last sand in the south. Its fire ring is cold.",
		Done = "All boats are home. The keeper will tell his children who stood beside his fire.",
		Steps = {
			{
				Kind = "Stand",
				Text = "Stand still beside the fire ring",
				X = 520,
				Z = 3162,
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
