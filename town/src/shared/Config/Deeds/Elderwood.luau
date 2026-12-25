--!strict
-- Things to do in Elderwood, for the foresters of Rootfold: wood, seeds, mushrooms, and the runes along the root of
-- their giant. What stands there is in server/World/Deeds/Elderwood, what the doer sees change in client/Deeds/Elderwood.
local Types = require(script.Parent.Types)

local deeds: { Types.Deed } = {
	{
		Id = "ElderwoodSawmill",
		Name = "A Trunk for the Saw Pit",
		Hint = "The last storm felled a tree by the brook, south of Rootfold. Forty of them cannot move it.",
		Done = "Boards for a whole winter, from one trunk. The sawyers take their hoods off to you.",
		Steps = {
			{ Kind = "Reach", Text = "Pick up the fallen trunk", X = 1345, Z = 1858, Radius = 30 },
			{
				Kind = "Reach",
				Text = "Carry it to the saw pit",
				X = 1400,
				Z = 1770,
				Radius = 30,
				Carry = "Log",
				Within = 90,
			},
			{
				Kind = "Stand",
				Text = "Hold it still while they saw",
				X = 1400,
				Z = 1770,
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
		Name = "Seeds of the Old Trees",
		Hint = "The foresters plant a tree for each they fell. The cones hang high, on the ridge by the west road.",
		Done = "Four are in the ground already. Our grandchildren will sit in their shade.",
		Steps = {
			{
				Kind = "Stomp",
				Text = "Jump, and shake the cones down",
				X = 1216,
				Z = 1612,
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
		Name = "Night at the Water",
		Hint = "After dark the red deer come to drink, north of the lake. They wait until nothing moves.",
		Done = "They drank beside you. Where the deer have stood the best mushrooms come up, and we picked them.",
		Steps = {
			{
				Kind = "Sit",
				Text = "Sit by the water until they come",
				X = 1338,
				Z = 1544,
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
		Name = "The Light in the Root",
		Hint = "One root of the giant runs down the valley of the brook, past three stones. Touch the first.",
		Done = "The light went all the way along! And look what came up out of the ground behind it.",
		Steps = {
			{ Kind = "Reach", Text = "Touch the first root stone", X = 1340, Z = 1952, Radius = 30 },
			{ Kind = "Reach", Text = "Run with the light to the next", X = 1354, Z = 2004, Radius = 30, Within = 14 },
			{ Kind = "Reach", Text = "And on to the last stone", X = 1392, Z = 2044, Radius = 30, Within = 14 },
			{
				Kind = "Run",
				Text = "Run round it until it stays",
				X = 1392,
				Z = 2044,
				Radius = 45,
				Seconds = 8,
				Within = 40,
			},
		},
		Reward = { Mushrooms = 38, Wood = 8 },
		Again = 720,
		Order = 4,
	},
}

return deeds
