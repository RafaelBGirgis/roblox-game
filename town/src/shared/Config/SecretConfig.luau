--!strict
-- What Shared/Cave hides in the rock. Each find pays once; finds never get lost in full stores.
local Types = require(script.Parent.Parent.Types)

export type Secret = {
	Gives: { [Types.ResourceId]: number },
	Mood: number?, -- at once
	Texts: { string }, -- one of these for the people to say
	Legend: ("First" | "Always")?, -- the text goes into the town's stories
}

local SecretConfig: { [string]: Secret } = {
	Ore = {
		Gives = { Ore = 3 },
		Texts = { "Ore! You had it in you all along." },
	},
	Spring = {
		Gives = { Water = 10 },
		Texts = { "A spring! You are leaking, in a good way." },
	},
	Timber = {
		Gives = { Wood = 4 },
		Texts = { "Old roots! The carpenter is crying with joy." },
	},
	Crystal = {
		Gives = { Ore = 5 },
		Mood = 0.05,
		Texts = { "We dug up a crystal. It hums the same tune as your heart." },
		Legend = "First",
	},
	Fossil = {
		Gives = {},
		Mood = 0.1,
		Texts = {
			"We found a very old fish inside you. It looked surprised.",
			"We dug up a giant snail shell. Somebody has moved in already.",
			"We found a footprint deep inside you. It is not one of ours.",
			"We dug up a tiny old spoon. Who had soup in here before us?",
		},
		Legend = "Always",
	},
}

for _, secret in SecretConfig do
	table.freeze(secret)
end

return table.freeze(SecretConfig)
