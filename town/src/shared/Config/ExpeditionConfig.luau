--!strict
-- Expeditions from the Wayfarers' Hall (KINGDOM.md): safe, slow, and they go on while the player is idle or away.
-- What they bring is worked out from one number, what an hour in the Deep is worth, so they always stay behind it.
export type Place = {
	Name: string,
	Text: string,
	People: number, -- how many must have lived in the town before the way is known
	Mix: { [string]: number }, -- good → share of what the trip is worth; adds up to 1
	Order: number,
}

-- What one of each is worth, measured in Stone
local WORTH: { [string]: number } = {
	Water = 0.5,
	Wood = 1,
	Mushrooms = 1,
	Fish = 1.2,
	Grain = 1,
	Herbs = 1.5,
	Wool = 1.5,
	Clay = 1.2,
	Stone = 1,
	Coal = 2,
	Ore = 2.5,
	Gems = 20,
}

local order = 0
local function place(name: string, people: number, mix: { [string]: number }, text: string): Place
	order += 1
	return { Name = name, Text = text, People = people, Mix = mix, Order = order }
end

local PLACES: { [string]: Place } = {
	Wood = place("Whisper Wood", 20, { Wood = 0.6, Mushrooms = 0.4 }, "Old trees, soft moss."),
	Meadow = place("Golden Meadow", 20, { Grain = 0.4, Wool = 0.3, Herbs = 0.3 }, "Farm work in the sun."),
	Shore = place("Pebble Shore", 30, { Fish = 0.5, Clay = 0.5 }, "Nets out, buckets ready."),
	Quarry = place("Grey Steps", 40, { Stone = 0.5, Coal = 0.5 }, "Rock and coal, cut in steps."),
	Gems = place("Glimmer Grotto", 50, { Gems = 0.6, Stone = 0.4 }, "The walls sparkle here."),
	Hills = place("Rusty Hills", 70, { Ore = 0.7, Coal = 0.3 }, "Red hills full of ore."),
}

return table.freeze({
	-- What an hour in the Deep brings a new golem, in Stone: 900 stone, 600 coal and 250 ore, from simulated players. A
	-- strong golem brings two to three times as much, so for them expeditions fall further behind.
	DeepWorthPerHour = 2700,
	Share = 0.2, -- of that, for everybody who may be out together
	MostPeople = 12, -- out at once, over all parties; this many bring the full share
	LeastPeople = 2, -- in one party: nobody walks alone
	MostParties = 3, -- out, or back and waiting to be unpacked
	Seconds = table.freeze({ 900, 1800, 3600, 7200, 14400, 28800 }), -- 15 minutes to 8 hours
	Hall = "WayfarersHall", -- key of CityConfig
	Worth = table.freeze(WORTH),
	Places = table.freeze(PLACES),
})
