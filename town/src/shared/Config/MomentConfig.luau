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
	{ Region = "Fen", Name = "Frog Choir", Text = "All the frogs of the Weeping Fen sing at once." },
	{ Region = "Elderwood", Name = "Seedfall", Text = "Glowing seeds drift down in the Elderwood." },
	{ Region = "Frostcrown", Name = "Sky Ribbons", Text = "Ribbons of light wave over the Frostcrown." },
	{ Region = "Shallows", Name = "The Old Whale", Text = "The old whale is back in the Coral Shallows." },
	{ Region = "Downs", Name = "The Long Gust", Text = "A great wind rolls over the Windy Downs." },
	{ Region = "RedSteps", Name = "Steam Hour", Text = "The Red Steps let off steam, all at once." },
	{ Region = "Rest", Name = "The Hum", Text = "The sleepers of Giants' Rest are humming." },
}

return table.freeze({
	Moments = Moments, -- in this order, round and round
	Every = 420, -- seconds from the start of one to the start of the next
	Long = 150,
	First = 120, -- when the first one begins, after the server started
	Reward = 2, -- times the goods of a deed
})
