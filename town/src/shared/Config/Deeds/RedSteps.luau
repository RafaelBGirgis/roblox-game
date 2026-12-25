--!strict
-- Things to do in the Red Steps, all of them for the Ember and the people at his feet: his smoke holes, the smelter's fire,
-- the signal fires, the bricks. What stands there is in World/Deeds/RedSteps, what the doer sees change in client/Deeds/RedSteps.
local Types = require(script.Parent.Types)

local deeds: { Types.Deed } = {
	{
		-- Three smoke holes on the step behind the Ember have fallen shut; a golem stamps them open
		Id = "RedStepsVents",
		Name = "Let Him Breathe",
		Hint = "Stones have closed three smoke holes behind the Ember. He breathes hard.",
		Done = "Hear how deep he breathes now. The fire in him burns clear again.",
		Steps = {
			{ Kind = "Stomp", Text = "Stomp the first stone in", X = -1176, Z = 2322, Radius = 26, Count = 2 },
			{
				Kind = "Stomp",
				Text = "Now the second smoke hole",
				X = -1196,
				Z = 2262,
				Radius = 26,
				Count = 2,
				Within = 30,
			},
			{
				Kind = "Stomp",
				Text = "And the great one: three stomps",
				X = -1136,
				Z = 2264,
				Radius = 26,
				Count = 3,
				Within = 30,
			},
		},
		Reward = { Coal = 12 },
		Again = 900,
		Order = 1,
	},
	{
		-- A block of coal too heavy for any cart, carried along the shore to the smelter; the golem's weight works the bellows
		Id = "RedStepsKiln",
		Name = "Fire for the Smelter",
		Hint = "The best coal broke off in one great block. No cart can carry it.",
		Done = "The iron runs! Tonight there will be new hinges and a new plough.",
		Steps = {
			{ Kind = "Reach", Text = "Pick up the great block of coal", X = -1142, Z = 2538, Radius = 27 },
			{
				Kind = "Reach",
				Text = "Carry it along the shore to the smelter",
				X = -1000,
				Z = 2568,
				Radius = 28,
				Carry = "RedStepsCoal",
				Within = 90,
			},
			{ Kind = "Sit", Text = "Sit on the great bellows", X = -1000, Z = 2568, Radius = 30, Seconds = 8 },
		},
		Reward = { Ore = 8, Coal = 5 },
		Again = 900,
		Order = 2,
	},
	{
		-- Fire from the Ember's feet up the road to the highest step, from bowl to bowl, before it goes out
		Id = "RedStepsClimb",
		Name = "The Signal Fires",
		Hint = "Three stone bowls stand along the road. Once they told of danger, or of guests.",
		Done = "They burn! In Rustgate they have seen it, and light their own.",
		Steps = {
			{ Kind = "Reach", Text = "Take fire at the Ember's feet", X = -1012, Z = 2470, Radius = 28 },
			{
				Kind = "Reach",
				Text = "Up the road to the first bowl",
				X = -884,
				Z = 2306,
				Radius = 28,
				Carry = "RedStepsFire",
				Within = 30,
			},
			{
				Kind = "Reach",
				Text = "On to the bowl above the bend",
				X = -930,
				Z = 2196,
				Radius = 28,
				Carry = "RedStepsFire",
				Within = 24,
			},
			{
				Kind = "Stand",
				Text = "Light the highest and stand by it",
				X = -1022,
				Z = 2160,
				Radius = 28,
				Seconds = 4,
				Carry = "RedStepsFire",
				Within = 30,
			},
		},
		Reward = { Ore = 7, Stone = 20 },
		Again = 600,
		Order = 3,
	},
	{
		-- Bricks crack when they dry in the bare sun: a golem's shadow is just right
		Id = "RedStepsShade",
		Name = "Shade for the Bricks",
		Hint = "Fresh bricks crack in this sun, and the brickmakers have no roof so wide.",
		Done = "Not one has cracked. These will be a house, and it will stand long.",
		Steps = {
			{
				Kind = "Stand",
				Text = "Stand still and shade the bricks",
				X = -846,
				Z = 2738,
				Radius = 26,
				Seconds = 22,
			},
		},
		Reward = { Coal = 14 },
		Again = 900,
		Order = 4,
	},
}

return deeds
