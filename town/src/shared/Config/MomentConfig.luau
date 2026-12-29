--!strict
-- Moments: every few minutes something special happens in one region, for everybody at the same time. Deeds done there
-- meanwhile pay double. Which and when follows from the WeatherClock attribute alone: Shared/MomentRules.
local RegionConfig = require(script.Parent.RegionConfig)

export type Moment = {
	Region: RegionConfig.RegionId,
	Name: string,
	Text: string, -- one line when it begins
}

local Moments: { Moment } = {
	{ Region = "Home", Name = "Morning Song", Text = "Old Moss hums in his sleep, and the larks sing along." },
	{ Region = "Fen", Name = "The Weeping", Text = "The Weeping One dreams, and his tears run as in the old days." },
	{
		Region = "Elderwood",
		Name = "The Green Breath",
		Text = "The Rooted One breathes out, and the whole Elderwood moves.",
	},
	{
		Region = "Frostcrown",
		Name = "The Long Breath",
		Text = "The Snowed-in One sighs, and fog rolls down the slope.",
	},
	{ Region = "Shallows", Name = "The Silver Tide", Text = "The Wader stirs, and the herring rise round his hand." },
	{ Region = "Downs", Name = "The Deep Breath", Text = "The Breathing One draws breath, and the wheat bows down." },
	{
		Region = "RedSteps",
		Name = "The Ember's Sigh",
		Text = "The Ember sighs in his sleep, and sparks rise from his chest.",
	},
	{ Region = "Rest", Name = "The Hum", Text = "The four sleepers of Giants' Rest hum, and their runes wake." },
}

return table.freeze({
	Moments = Moments, -- in this order, round and round
	Every = 420, -- seconds from the start of one to the start of the next
	Long = 150,
	First = 120, -- when the first one begins, after the server started
	Reward = 2, -- times the goods of a deed
})
