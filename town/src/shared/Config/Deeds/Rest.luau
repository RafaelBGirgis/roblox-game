--!strict
-- The deeds of Giants' Rest: one for each sleeper. Beside each stands the rune stone he was given when he lay down; the first
-- time a deed gives his rune (RuneConfig), every time it gives stone, ore or herbs.
local Types = require(script.Parent.Types)

-- Rain falls only under the clouds, and the nearest drift over the Weeping Fen. The step's own place is the farthest
-- of them, so that the way back from any cloud is never "too far" (DeedRules.Reach).
local FAR_CLOUD_X, FAR_CLOUD_Z = -1420, 520

local Rest: { Types.Deed } = {
	{
		Id = "RestRunner",
		Name = "The Runner's Round",
		Hint = "Touch the Runner's stone, then run his old round before the marks go dark.",
		Done = "He stirred when you passed. We think he was running, too.",
		Steps = {
			{ Kind = "Reach", Text = "Touch the Runner's stone", X = -26, Z = 1206, Radius = 30 },
			-- Round the open river meadow south of him. The times are about twice what a golem at scale 4 needs.
			{ Kind = "Reach", Text = "Run to the mark by the river", X = -96, Z = 1280, Radius = 28, Within = 18 },
			{ Kind = "Reach", Text = "On, to the mark in the south", X = -50, Z = 1374, Radius = 28, Within = 18 },
			{ Kind = "Reach", Text = "The third, under the slope", X = -6, Z = 1296, Radius = 28, Within = 18 },
			{ Kind = "Reach", Text = "Back to his stone!", X = -26, Z = 1206, Radius = 30, Within = 20 },
			{ Kind = "Stand", Text = "Stand still and get your breath", X = -26, Z = 1206, Radius = 30, Seconds = 4 },
		},
		Reward = { Stone = 30 },
		Again = 600,
		Rune = "Runner",
		Order = 1,
	},
	{
		Id = "RestDigger",
		Name = "The Digger's Shaft",
		Hint = "His last shaft is closed with a stone lid. Only a giant's feet can open it.",
		Done = "Cold air came up, and far below we heard him breathe. Thank you.",
		Steps = {
			{ Kind = "Reach", Text = "Step up to the great lid", X = 410, Z = 1524, Radius = 30 },
			{ Kind = "Stomp", Text = "Jump on the east wedge, 3 times", X = 448, Z = 1524, Radius = 26, Count = 3 },
			{ Kind = "Stomp", Text = "Jump on the west wedge, 3 times", X = 372, Z = 1524, Radius = 26, Count = 3 },
			{ Kind = "Stomp", Text = "Now break the great lid: 5 jumps", X = 410, Z = 1524, Radius = 28, Count = 5 },
			{ Kind = "Sit", Text = "Sit down and listen into the shaft", X = 410, Z = 1524, Radius = 34, Seconds = 8 },
		},
		Reward = { Stone = 30, Ore = 9 },
		Again = 720,
		Rune = "Digger",
		Order = 2,
	},
	{
		Id = "RestGatherer",
		Name = "Three New Stones",
		Hint = "The keepers have hewn three rune stones, too heavy for their sledge.",
		Done = "They stand! Our children's children will walk between them.",
		Steps = {
			{ Kind = "Reach", Text = "Go to the keepers' stone yard", X = 338, Z = 1158, Radius = 28 },
			{
				Kind = "Reach",
				Text = "Set the first at the valley's mouth",
				X = 334,
				Z = 1050,
				Radius = 28,
				Carry = "RestStone",
			},
			{ Kind = "Reach", Text = "Fetch the second stone", X = 338, Z = 1158, Radius = 28 },
			{
				Kind = "Reach",
				Text = "Set it on the path to the herbs",
				X = 452,
				Z = 1212,
				Radius = 28,
				Carry = "RestStone",
			},
			{ Kind = "Reach", Text = "Fetch the last stone", X = 338, Z = 1158, Radius = 28 },
			{
				Kind = "Reach",
				Text = "Set it at the feet of the Eldest",
				X = 600,
				Z = 1290,
				Radius = 28,
				Carry = "RestStone",
			},
			{ Kind = "Stand", Text = "Stand before the Eldest's stone", X = 396, Z = 1254, Radius = 28, Seconds = 4 },
		},
		Reward = { Herbs = 24 },
		Again = 720,
		Rune = "Gatherer",
		Order = 3,
	},
	{
		Id = "RestRain",
		Name = "The Rain Caller's Bowl",
		Hint = "His bowl is dry since he sleeps. Somebody tall must fetch rain from the fen.",
		Done = "The bowl is full, and the herbs round it stand up again. He smiles, look.",
		Steps = {
			{ Kind = "Reach", Text = "Go to the Rain Caller's bowl", X = 122, Z = 1612, Radius = 30 },
			{
				Kind = "Rain",
				Text = "Stand in rain till your hands are full",
				X = FAR_CLOUD_X,
				Z = FAR_CLOUD_Z,
				Radius = 90,
				Seconds = 30,
				Within = 600,
				Carry = "RestBowl",
			},
			{
				Kind = "Reach",
				Text = "Carry the rain home to his bowl",
				X = 122,
				Z = 1612,
				Radius = 30,
				Within = 420,
				Carry = "RestBowlFull",
			},
			{ Kind = "Stand", Text = "Stand still and pour it out", X = 122, Z = 1612, Radius = 30, Seconds = 5 },
		},
		Reward = { Herbs = 40, Stone = 20 },
		Again = 900,
		Rune = "Rain",
		Order = 4,
	},
}

return Rest
