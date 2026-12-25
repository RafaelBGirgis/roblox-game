--!strict
-- Things to do in the Red Steps: hot rock, coal and ore. What stands there is in World/Deeds/RedSteps, what the doer sees
-- change in client/Deeds/RedSteps. All four are on flat ground beside the ramps and steps.
local Types = require(script.Parent.Types)

local deeds: { Types.Deed } = {
	{
		-- Three steam vents on the hot plateau, stamped shut one after the other
		Id = "RedStepsVents",
		Name = "Put a Lid on It",
		Hint = "Three vents hiss on the hot plateau. A heavy foot could shut them.",
		Done = "Quiet at last! Now we can hear the soup boil.",
		Steps = {
			{ Kind = "Stomp", Text = "Stomp the first vent shut", X = -1215, Z = 2330, Radius = 26, Count = 2 },
			{
				Kind = "Stomp",
				Text = "Now the second, before it blows",
				X = -1232,
				Z = 2270,
				Radius = 26,
				Count = 2,
				Within = 25,
			},
			{
				Kind = "Stomp",
				Text = "And the big one: three stomps",
				X = -1185,
				Z = 2290,
				Radius = 26,
				Count = 3,
				Within = 25,
			},
		},
		Reward = { Coal = 12 },
		Again = 900,
		Order = 1,
	},
	{
		-- A boulder of coal from the heap to the kiln, then the golem's weight works the bellows
		Id = "RedStepsKiln",
		Name = "Gerald Goes to the Kiln",
		Hint = "The coal heap has one lump that no cart can carry. The kiln is cold.",
		Done = "The kiln roars! We named the boulder Gerald. We will miss him.",
		Steps = {
			{ Kind = "Reach", Text = "Pick up the big lump of coal", X = -442, Z = 2285, Radius = 28 },
			{
				Kind = "Reach",
				Text = "Carry it south to the kiln",
				X = -432,
				Z = 2462,
				Radius = 30,
				Carry = "RedStepsCoal",
				Within = 90,
			},
			{ Kind = "Sit", Text = "Sit on the bellows to fan it", X = -432, Z = 2462, Radius = 34, Seconds = 8 },
		},
		Reward = { Ore = 8, Coal = 5 },
		Again = 900,
		Order = 2,
	},
	{
		-- From the beach up all four steps against the clock, a flag on each
		Id = "RedStepsClimb",
		Name = "Four Steps Up",
		Hint = "A chalk line on the beach, and a flag on every step above it.",
		Done = "A giant on the top step! We counted the steps for you: four.",
		Steps = {
			{ Kind = "Reach", Text = "Toe the chalk line", X = -1100, Z = 2550, Radius = 28 },
			{ Kind = "Reach", Text = "Up the ramp to the first flag", X = -1084, Z = 2440, Radius = 30, Within = 16 },
			{ Kind = "Reach", Text = "East, and up to the second flag", X = -1010, Z = 2332, Radius = 30, Within = 20 },
			{ Kind = "Reach", Text = "Round the cliff to the top flag", X = -1040, Z = 2150, Radius = 30, Within = 24 },
			{
				Kind = "Stomp",
				Text = "Stomp on the summit gong",
				X = -1040,
				Z = 2150,
				Radius = 30,
				Count = 1,
				Within = 20,
			},
		},
		Reward = { Ore = 7, Stone = 20 },
		Again = 600,
		Order = 3,
	},
	{
		-- The charcoal rakers cannot work in the noon heat: the golem is their cloud
		Id = "RedStepsShade",
		Name = "A Cloud with Knees",
		Hint = "The charcoal rakers hide under their awning. It is too hot to rake.",
		Done = "Best cloud we ever had. It even has knees.",
		Steps = {
			{ Kind = "Stand", Text = "Stand still and be their shade", X = -655, Z = 2440, Radius = 26, Seconds = 22 },
		},
		Reward = { Coal = 14 },
		Again = 900,
		Order = 4,
	},
}

return deeds
