--!strict
-- What the people ask their giant for. One request is open at a time; Sim/TownSim picks the next.
local Types = require(script.Parent.Parent.Types)

export type Request = {
	Text: string, -- the people talking to you, under about 60 characters
	Done: string,
	Place: "Meadow" | "RainValley" | "Lake" | "Mountain" | "Grove" | "Outcrop" | "OldMoss" | nil, -- where the marker points
	Goal: string, -- how TownSim measures it; see Sim/TownSim
	Amount: number,
	Reward: { [Types.ResourceId]: number },
	Order: number, -- the first requests teach the game in this order
	Repeat: boolean, -- may come back later
}

local RequestConfig: { [string]: Request } = {
	FirstHome = {
		Text = "Hello, giant! May we live here? Sit and build us a hut.",
		Done = "A home! On a giant!",
		Goal = "Build:Hut",
		Amount = 1,
		Reward = { Wood = 10 },
		Order = 1,
		Repeat = false,
	},
	FirstBarrel = {
		Text = "We're thirsty. Could you build a rain barrel?",
		Done = "Now we just need rain...",
		Goal = "Build:RainBarrel",
		Amount = 1,
		Reward = { Wood = 10 },
		Order = 2,
		Repeat = false,
	},
	FindRain = {
		Text = "There's a cloud to the west. Stand under it!",
		Done = "Rain! Glorious rain!",
		Place = "RainValley",
		Goal = "Gain:Water",
		Amount = 20,
		Reward = { Wood = 10 },
		Order = 3,
		Repeat = false,
	},
	FirstFarm = {
		Text = "Our bellies rumble. Build a farm, then find sun.",
		Done = "The soil on you is wonderful.",
		Goal = "Build:Farm",
		Amount = 1,
		Reward = { Wood = 10 },
		Order = 4,
		Repeat = false,
	},
	GatherWood = {
		Text = "Stand by the big trees and we'll climb down.",
		Done = "Timber!",
		Place = "Grove",
		Goal = "Gain:Wood",
		Amount = 40,
		Reward = { Food = 10 },
		Order = 5,
		Repeat = true,
	},
	MeetMoss = {
		Text = "Someone else has a town! Stand beside Old Moss.",
		Done = "We made friends!",
		Place = "OldMoss",
		Goal = "Friend",
		Amount = 8,
		Reward = { Wood = 20, Ore = 10 },
		Order = 6,
		Repeat = false,
	},
	GoSwim = {
		Text = "Teach us to swim! Wade into the lake.",
		Done = "Splash! Again, again!",
		Place = "Lake",
		Goal = "Feel:Submerged",
		Amount = 6,
		Reward = { Food = 15 },
		Order = 7,
		Repeat = true,
	},
	GoClimb = {
		Text = "We've never seen snow. Climb the mountain?",
		Done = "It's cold! It's perfect!",
		Place = "Mountain",
		Goal = "Feel:Cold",
		Amount = 8,
		Reward = { Ore = 15 },
		Order = 8,
		Repeat = true,
	},
	HoldStill = {
		Text = "Festival tonight. Please hold very still.",
		Done = "Best festival ever.",
		Goal = "Rest",
		Amount = 12,
		Reward = { Food = 10 },
		Order = 9,
		Repeat = true,
	},
	GatherOre = {
		Text = "Those grey rocks shine. Stand beside them.",
		Done = "Shiny!",
		Place = "Outcrop",
		Goal = "Gain:Ore",
		Amount = 20,
		Reward = { Wood = 20 },
		Order = 10,
		Repeat = true,
	},
	RunFast = {
		Text = "Faster, giant! We want wind in our hair!",
		Done = "WHEEEE!",
		Goal = "Feel:Speed",
		Amount = 10,
		Reward = { Food = 10 },
		Order = 11,
		Repeat = true,
	},
}

for _, request in RequestConfig do
	table.freeze(request)
end

return table.freeze(RequestConfig)
