--!strict
-- Things to do in the Weeping Fen, for the people of Reedwake and for the Weeping One. What stands there is in
-- server/World/Deeds/Fen, what the player sees change in client/Deeds/Fen.
local Types = require(script.Parent.Types)

-- The listening stones stand in a row on the north bank of Fen Water, smallest first.
local STONES = { { -1560, 270 }, { -1480, 290 }, { -1400, 300 }, { -1320, 310 } }
local BOWL = { X = -858, Z = 474 }
local YARD = { X = -867, Z = 217 }
local BANK = { X = -1445, Z = 408 }

local deeds: { Types.Deed } = {
	{
		Id = "FenBowl",
		Name = "Sweet Water",
		Hint = "The pool is salt with tears. Only the sky gives water that one can drink.",
		Done = "Sweet water, to the brim! Enough for every garden until the moon turns.",
		Steps = {
			{ Kind = "Reach", Text = "Come to the giants' stone bowl", X = BOWL.X, Z = BOWL.Z, Radius = 30 },
			{
				Kind = "Rain",
				Text = "Find a cloud and let it soak you",
				X = BOWL.X,
				Z = BOWL.Z,
				Radius = 30,
				Seconds = 30,
			},
			{
				Kind = "Stand",
				Text = "Stand at the bowl and let it run off",
				X = BOWL.X,
				Z = BOWL.Z,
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
		Name = "Clay for the Hearths",
		Hint = "The old pit has the best clay in the fen, and it is too heavy for us.",
		Done = "Pressed hard as stone. Every house will have a hearth before winter.",
		Steps = {
			{ Kind = "Reach", Text = "Come to the old clay pit", X = -786, Z = 78, Radius = 28 },
			{
				Kind = "Reach",
				Text = "Carry the clay to the yard at the pool",
				X = YARD.X,
				Z = YARD.Z,
				Radius = 30,
				Carry = "FenClay",
			},
			{
				Kind = "Stomp",
				Text = "Jump, and press the clay into bricks",
				X = YARD.X,
				Z = YARD.Z,
				Radius = 30,
				Count = 6,
			},
		},
		Reward = { Clay = 28 },
		Again = 900,
		Order = 2,
	},
	{
		Id = "FenFrogs",
		Name = "The Four Listeners",
		Hint = "Four stones at the river, set up to listen for giants. They heard none for an age.",
		Done = "All four have answered. Across the fen he drew one deep, quiet breath.",
		Steps = {
			{
				Kind = "Stomp",
				Text = "Let the smallest stone feel your step",
				X = STONES[1][1],
				Z = STONES[1][2],
				Radius = 26,
				Count = 2,
			},
			{
				Kind = "Stomp",
				Text = "On to the next, while it still rings",
				X = STONES[2][1],
				Z = STONES[2][2],
				Radius = 26,
				Count = 2,
				Within = 45,
			},
			{
				Kind = "Stomp",
				Text = "The third stands deeper: tread harder",
				X = STONES[3][1],
				Z = STONES[3][2],
				Radius = 26,
				Count = 3,
				Within = 45,
			},
			{
				Kind = "Stomp",
				Text = "Now wake the eldest",
				X = STONES[4][1],
				Z = STONES[4][2],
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
		Name = "A Bridge That Breathes",
		Hint = "The herb pickers wait at the river. The flood has taken their planks.",
		Done = "All over, and all dry. While you sat there we could lay new planks.",
		Steps = {
			{ Kind = "Reach", Text = "Come to the pickers at the bank", X = BANK.X, Z = BANK.Z, Radius = 28 },
			{ Kind = "Sit", Text = "Sit down: be their bridge", X = BANK.X, Z = BANK.Z, Radius = 28, Seconds = 16 },
		},
		Reward = { Herbs = 18 },
		Again = 600,
		Order = 4,
	},
}

return deeds
