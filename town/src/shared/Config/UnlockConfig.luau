--!strict
-- The way through the game: what opens when so many people have lived on the golem (UNLOCKS.md). Shared/Unlocks turns this
-- into one list, together with the districts of the body, whose numbers stay in GridConfig.
-- To add a step: one row here, then ask Unlocks.IsOpen(state, id) on the server, and before its key is shown.
local RegionConfig = require(script.Parent.RegionConfig)

export type Step = {
	People: number, -- the most that ever lived here
	Name: string, -- "The Deep"
	Text: string, -- what one can do there, one short sentence
	Icon: string, -- of Ui/Icons
	Region: RegionConfig.RegionId?, -- mist lies over it until then
	Quiet: boolean?, -- another part of the game already makes a moment of it, or it is there from the start
}

local Steps: { [string]: Step } = {
	Home = {
		People = 0,
		Name = "Waking Meadow",
		Text = "Trees, a lake, and Old Moss with a town of his own.",
		Icon = "Outside",
		Region = "Home",
		Quiet = true,
	},
	Fen = {
		People = 12,
		Name = "Weeping Fen",
		Text = "Rain for your barrels, herbs and clay, in the west.",
		Icon = "Water",
		Region = "Fen",
	},
	Deep = {
		People = 18,
		Name = "The Deep",
		Text = "A mine under the meadow: coal, ore and gems, and things with teeth.",
		Icon = "Deep",
	},
	Trips = {
		People = 24,
		Name = "Trips",
		Text = "Build a Wayfarers' Hall and send people out to gather, even while you are away.",
		Icon = "Expedition",
	},
	Trade = {
		People = 33,
		Name = "Trade",
		Text = "Send caravans from your Market to the little kingdoms, for coins or for goods you lack.",
		Icon = "Caravan",
	},
	Battle = {
		People = 36,
		Name = "Battle Isle",
		Text = "Fight other golems. Your buildings are your weapons.",
		Icon = "Swords",
	},
	Mass = {
		People = 40,
		Name = "Your shape",
		Text = "Pack rock onto your golem, wherever you like. See your town book.",
		Icon = "Dig",
	},
	Frostcrown = {
		People = 52,
		Name = "Frostcrown",
		Text = "A mountain of snow in the east, with ore and gems.",
		Icon = "SnowDay",
		Region = "Frostcrown",
	},
	Downs = {
		People = 62,
		Name = "Windy Downs",
		Text = "Wool and grain, and wind that turns your mills.",
		Icon = "Grain",
		Region = "Downs",
	},
	Rest = {
		People = 80,
		Name = "Giants' Rest",
		Text = "Old golems lie here. Their runes make you stronger.",
		Icon = "FallenGiant",
		Region = "Rest",
	},
	Soldiers = {
		People = 110,
		Name = "Soldiers",
		Text = "Build barracks, and send soldiers over to other golems.",
		Icon = "Boarding",
	},
	Elderwood = {
		People = 135,
		Name = "Elderwood",
		Text = "Trees that make a golem feel small.",
		Icon = "Wood",
		Region = "Elderwood",
	},
	RedSteps = {
		People = 170,
		Name = "Red Steps",
		Text = "Hot red rock with coal, ore and clay.",
		Icon = "EchoArch",
		Region = "RedSteps",
	},
	Castle = {
		People = 200,
		Name = "A castle",
		Text = "Build a Keep, then walls and a moat around it.",
		Icon = "Castle",
	},
	Shallows = {
		People = 250,
		Name = "Coral Shallows",
		Text = "Warm water, full of fish and wrecks, far in the south.",
		Icon = "Fish",
		Region = "Shallows",
	},
}

for _, step in Steps do
	table.freeze(step)
end

local UnlockConfig = {
	Steps = table.freeze(Steps),

	-- Where requests lead that lie in a region which is not open from the start (KingdomRequestConfig.Place)
	Places = table.freeze({ RainValley = "Fen", Mountain = "Frostcrown" }) :: { [string]: string },

	-- The mist at the edge of a region that is still shut. The player's own machine draws it and holds the golem there.
	Mist = table.freeze({
		Cell = 48, -- studs between two looks at the land
		Reach = 6, -- cells to each side of the golem
		Bottom = -120,
		Top = 700,
		Thick = 6,
		SayWithin = 34, -- studs from the golem's side to the wall when a word appears
		SayEvery = 12, -- seconds between two of these words
		Rate = 1.6, -- puffs a second for each piece of wall; WeatherConfig.TouchShare of it on phones
		Lifetime = 7,
		Size = 46,
		Height = 40, -- of the bank of mist over the ground
		Color = Color3.fromRGB(236, 240, 248),
	}),
	-- The server looks as well: whoever stands further in than Slack is put back where they last stood on open land
	Guard = table.freeze({ Every = 0.5, Slack = 70 }),
}

return table.freeze(UnlockConfig)
