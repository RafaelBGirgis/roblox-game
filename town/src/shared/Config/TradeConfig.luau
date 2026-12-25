--!strict
-- Trade with the little kingdoms (TRADE.md): what each wants and gives, how much a wagon carries, and what it fetches. Where they
-- stand is in RealmConfig.
local UnlockConfig = require(script.Parent.UnlockConfig)

export type Market = {
	Text: string, -- one short line about them
	Wants: { string }, -- goods they buy
	Offers: { string }, -- goods one can bring home instead of coins
	Color: Color3, -- of their banners, and of the pennant on wagons that go there
	Known: boolean?, -- the way is known from the start; to the others the golem has to walk once
}

-- What one of each is worth, in coins at the plainest price. Raw goods as in ExpeditionConfig.Worth; made ones what goes into
-- them and the work.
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
	Planks = 2,
	Bricks = 3,
	Flour = 1.5,
	Bread = 2.5,
	Ale = 2.5,
	Cloth = 3,
	Soap = 3,
	Stew = 2.5,
	Iron = 6,
	Tools = 10,
	Weapons = 12,
	Jewels = 40,
}

local rgb = Color3.fromRGB
local MARKETS: { [string]: Market } = {
	Harrowmead = {
		Text = "Farmers behind a stout wall. They are always building.",
		Wants = { "Wood", "Stone", "Planks" },
		Offers = { "Grain", "Wool" },
		Color = rgb(214, 158, 62),
		Known = true,
	},
	Sallowmere = {
		Text = "Reed cutters in the rain. Dry cloth is worth a lot here.",
		Wants = { "Wood", "Mushrooms", "Cloth" },
		Offers = { "Herbs", "Clay" },
		Color = rgb(78, 132, 118),
	},
	Hoarhold = {
		Text = "Miners under the snow. They ask for warm things.",
		Wants = { "Cloth", "Mushrooms", "Ale" },
		Offers = { "Ore", "Gems" },
		Color = rgb(112, 150, 196),
	},
	Larkmoor = {
		Text = "Shepherds on the high downs, far from any water.",
		Wants = { "Fish", "Bricks", "Soap" },
		Offers = { "Wool", "Cloth" },
		Color = rgb(190, 176, 84),
	},
	Thornhallow = {
		Text = "Foresters under very old trees. No grain grows there.",
		Wants = { "Bread", "Ale", "Iron" },
		Offers = { "Planks", "Mushrooms" },
		Color = rgb(74, 112, 62),
	},
	Rustgate = {
		Text = "Smiths in hot red rock, and always thirsty.",
		Wants = { "Water", "Stew", "Soap" },
		Offers = { "Coal", "Iron" },
		Color = rgb(168, 72, 52),
	},
	Saltmere = {
		Text = "Sailors with ships to fit out and pearls to set.",
		Wants = { "Tools", "Cloth", "Jewels" },
		Offers = { "Fish", "Gems" },
		Color = rgb(62, 118, 160),
	},
}
for _, market in MARKETS do
	table.freeze(market)
end

return table.freeze({
	From = "Market", -- key of CityConfig: caravans set out from there
	People = UnlockConfig.Steps.Trade.People,

	Worth = table.freeze(WORTH),
	Markets = table.freeze(MARKETS),

	Load = 30, -- worth of the goods on one wagon
	LoadShare = 0.6, -- of what the stores can hold of a good: a caravan never takes more
	LeastLoad = 0.25, -- of a full load: with less nobody sets out
	Keep = 0.25, -- of what the stores can hold: a caravan that goes again by itself leaves so much at home
	-- By the most people that ever lived here
	Wagons = {
		{ People = 0, Count = 1 },
		{ People = 120, Count = 2 },
		{ People = 250, Count = 3 },
		{ People = 500, Count = 4 },
	},
	Caravans = { { People = 0, Count = 1 }, { People = 70, Count = 2 }, { People = 180, Count = 3 } },

	Speed = 7, -- studs a second
	LeastSeconds = 60, -- one way, however near
	MarketSeconds = 30, -- they unload, bargain and load again

	-- The price: Worth, times these. The further goods were carried, the dearer they are.
	Far = { Least = 0.7, Most = 1.6, At = 3000 }, -- from no distance up to so many studs of road
	Eager = { Share = 0.35, Seconds = 900 }, -- one of the Wants, another each time
	-- Each caravan that comes fills them up, and the price falls, down to 1 - Drop when Fill is 1
	Full = { Add = 0.35, Drop = 0.5, Seconds = 1500 }, -- Seconds: from full to hungry again

	-- By caravans that arrived there
	Friends = {
		{ Trips = 0, Name = "Strangers", Share = 0, Gift = 0 },
		{ Trips = 3, Name = "Known here", Share = 0.08, Gift = 20 }, -- Gift: worth of their own goods, once
		{ Trips = 10, Name = "Friends", Share = 0.16, Gift = 50 },
		{ Trips = 25, Name = "Sworn friends", Share = 0.25, Gift = 120 },
	},

	MeetWithin = 60, -- studs from the gate, and Reach more for each unit of the golem's scale
	MeetReach = 5,

	-- What one sees
	Look = {
		Within = 900, -- studs from the camera
		Most = { High = 10, Medium = 7, Low = 3 }, -- wagons drawn at once, those of the nearest caravans first
		Realm = { Show = 1000, Hide = 1150 }, -- studs from the camera within which a kingdom stands there
		Scale = 1.35,
		Gap = 15, -- between two wagons
		Hurry = 3, -- times their pace at most, when the golem walked away from them
		Away = 150, -- the way home is looked up again when the golem moved so far
	},
})
