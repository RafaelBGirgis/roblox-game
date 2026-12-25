--!strict
-- The deeds of Giants' Rest: one at each rune stone. The first time a deed gives its rune (RuneConfig), every time it
-- gives what the old giants left lying about: stone, ore, herbs.
local Types = require(script.Parent.Types)

-- Rain falls only under the clouds, and the nearest drift over the Weeping Fen. The step's own place is the farthest
-- of them, so that the way back from any cloud is never "too far" (DeedRules.Reach).
local FAR_CLOUD_X, FAR_CLOUD_Z = -1420, 520

local Rest: { Types.Deed } = {
	{
		Id = "RestRunner",
		Name = "The Old Runners' Round",
		Hint = "Touch the stone, then run the round of waymarks before their lights go out.",
		Done = "We held on to the chimneys the whole way round. Again!",
		Steps = {
			{ Kind = "Reach", Text = "Touch the runners' stone", X = 120, Z = 1340, Radius = 30 },
			-- The round goes north, over open ground: west and south of the stone lie sleepers that a big golem
			-- cannot pass in a straight line. The times are about twice what a golem at scale 4 needs.
			{ Kind = "Reach", Text = "Run to the first waymark!", X = 220, Z = 1160, Radius = 30, Within = 11 },
			{ Kind = "Reach", Text = "On to the second waymark!", X = 80, Z = 1060, Radius = 30, Within = 10 },
			{ Kind = "Reach", Text = "The third, across the hill!", X = 320, Z = 1020, Radius = 30, Within = 12 },
			{ Kind = "Reach", Text = "Back down to the stone!", X = 120, Z = 1340, Radius = 30, Within = 18 },
			{ Kind = "Stand", Text = "Stand still and get your breath", X = 120, Z = 1340, Radius = 30, Seconds = 4 },
		},
		Reward = { Stone = 30 },
		Again = 600,
		Rune = "Runner",
		Order = 1,
	},
	{
		Id = "RestDigger",
		Name = "The Sealed Shaft",
		Hint = "Old diggers shut their shaft with three stones. Only a giant's feet open it.",
		Done = "It goes down and down! We dropped a pebble and are still listening.",
		Steps = {
			{ Kind = "Reach", Text = "Step up to the great lid", X = 300, Z = 1450, Radius = 30 },
			{ Kind = "Stomp", Text = "Jump on the east wedge, 3 times", X = 340, Z = 1410, Radius = 26, Count = 3 },
			{ Kind = "Stomp", Text = "Jump on the west wedge, 3 times", X = 260, Z = 1450, Radius = 26, Count = 3 },
			{ Kind = "Stomp", Text = "Now break the great lid: 5 jumps", X = 300, Z = 1450, Radius = 28, Count = 5 },
			{ Kind = "Sit", Text = "Sit down and listen into the shaft", X = 300, Z = 1450, Radius = 34, Seconds = 8 },
		},
		Reward = { Stone = 30, Ore = 9 },
		Again = 720,
		Rune = "Digger",
		Order = 2,
	},
	{
		Id = "RestGatherer",
		Name = "What the Hand Let Go",
		Hint = "A sleeper's hand lies open. Three stones rolled out of it, long ago.",
		Done = "The hand is full again. We think the fingers moved. We are not going to check.",
		Steps = {
			{ Kind = "Reach", Text = "Look into the open hand", X = 180, Z = 1560, Radius = 30 },
			{ Kind = "Reach", Text = "Find the stone in the meadow", X = 120, Z = 1620, Radius = 28 },
			{
				Kind = "Reach",
				Text = "Carry it back into the hand",
				X = 180,
				Z = 1560,
				Radius = 28,
				Carry = "RestStone",
			},
			{ Kind = "Reach", Text = "Find the stone by the path", X = 200, Z = 1500, Radius = 28 },
			{
				Kind = "Reach",
				Text = "Carry it back into the hand",
				X = 180,
				Z = 1560,
				Radius = 28,
				Carry = "RestStone",
			},
			{ Kind = "Reach", Text = "Find the last stone, to the east", X = 240, Z = 1620, Radius = 28 },
			{
				Kind = "Reach",
				Text = "Carry it back into the hand",
				X = 180,
				Z = 1560,
				Radius = 28,
				Carry = "RestStone",
			},
			{ Kind = "Stand", Text = "Stand by while the hand closes", X = 180, Z = 1560, Radius = 30, Seconds = 4 },
		},
		Reward = { Herbs = 24 },
		Again = 720,
		Rune = "Gatherer",
		Order = 3,
	},
	{
		Id = "RestRain",
		Name = "A Bowl for the Dry Garden",
		Hint = "It never rains on the rain callers' garden. Somebody tall has to fetch it.",
		Done = "It rained out of a bowl! The old rain callers would have fallen over laughing.",
		Steps = {
			{ Kind = "Reach", Text = "Take the bowl from the dry garden", X = 100, Z = 1450, Radius = 30 },
			{
				Kind = "Rain",
				Text = "Stand in rain till the bowl is full",
				X = FAR_CLOUD_X,
				Z = FAR_CLOUD_Z,
				Radius = 90,
				Seconds = 30,
				Within = 600,
				Carry = "RestBowl",
			},
			{
				Kind = "Reach",
				Text = "Carry the rain home to the garden",
				X = 100,
				Z = 1450,
				Radius = 30,
				Within = 420,
				Carry = "RestBowlFull",
			},
			{ Kind = "Stand", Text = "Stand still and pour it out", X = 100, Z = 1450, Radius = 30, Seconds = 5 },
		},
		Reward = { Herbs = 40, Stone = 20 },
		Again = 900,
		Rune = "Rain",
		Order = 4,
	},
}

return Rest
