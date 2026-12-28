--!strict
-- The endless depths (DEEP.md, "Endless depths"): the numbers of the floors below the last level. No floor is written down:
-- Deep/Floors mixes each one from the five areas, a colour, a shape, a twist and a goal, always the same for its number.

-- Colours over the rock of an area
export type Tint = { Name: string, Rock: Color3, Glow: Color3 }
-- How wide its halls and ways are, in cells
export type Shape = { Rooms: number, Small: number, Large: number, Way: number, Loops: number }
-- What is different on a floor. Shares: 2 is twice as much
export type Twist = {
	Text: string,
	Tough: number?,
	Fierce: number?,
	Crowd: number?, -- creatures at a time
	Haste: number?, -- how fast danger rises
	Sight: number?,
	Falls: number?, -- how often the roof comes down
	Traps: number?, -- dangerous places in the ground
	Veins: number?,
	Hidden: number?, -- that many more lurkers
	Guests: boolean?, -- creatures of every area
}

local rgb = Color3.fromRGB

local Tints: { Tint } = {
	{ Name = "Frozen", Rock = rgb(120, 150, 178), Glow = rgb(150, 230, 255) },
	{ Name = "Sunken", Rock = rgb(48, 100, 106), Glow = rgb(80, 240, 210) },
	{ Name = "Rusted", Rock = rgb(140, 80, 52), Glow = rgb(255, 150, 90) },
	{ Name = "Ashen", Rock = rgb(112, 110, 114), Glow = rgb(255, 110, 80) },
	{ Name = "Golden", Rock = rgb(158, 126, 64), Glow = rgb(255, 220, 110) },
	{ Name = "Moonlit", Rock = rgb(90, 98, 146), Glow = rgb(190, 200, 255) },
	{ Name = "Thorned", Rock = rgb(82, 108, 56), Glow = rgb(190, 255, 90) },
	{ Name = "Crimson", Rock = rgb(118, 46, 58), Glow = rgb(255, 90, 120) },
}

local Shapes: { Shape } = {
	{ Rooms = 8, Small = 3, Large = 5.2, Way = 1.55, Loops = 3 }, -- halls, as on the levels above
	{ Rooms = 12, Small = 2.6, Large = 3.4, Way = 1.55, Loops = 6 }, -- a warren
	{ Rooms = 6, Small = 5, Large = 6.4, Way = 2.3, Loops = 2 }, -- a few great caverns
	{ Rooms = 9, Small = 3, Large = 4, Way = 2.2, Loops = 8 }, -- broad ways everywhere
}

local Twists: { Twist } = {
	{ Text = "Small ones, and far too many of them.", Tough = 0.6, Crowd = 1.7 },
	{ Text = "Few live here, and each is worth three.", Tough = 2, Fierce = 1.15, Crowd = 0.6 },
	{ Text = "The dark is thicker here.", Sight = 0.6 },
	{ Text = "The roof never rests.", Falls = 3 },
	{ Text = "Riches in every wall. Not all of it is ore.", Veins = 1.4, Hidden = 5 },
	{ Text = "Mind your feet. The ground itself bites.", Traps = 2 },
	{ Text = "They heard you coming.", Haste = 2 },
	{ Text = "Creatures from everywhere meet here.", Guests = true },
}

return table.freeze({
	Most = 999, -- only so that a number from a client has an end
	Block = 5, -- floors from one landmark to the next: two guardians keep its last floor, and one may start behind it
	Nouns = table.freeze({ "Halls", "Tunnels", "Hollows", "Galleries", "Forges" }), -- by area
	Keepers = "Two guardians keep the way down.",
	Tints = table.freeze(Tints),
	Shapes = table.freeze(Shapes),
	Twists = table.freeze(Twists),
	-- Of the area's own colours, what gives way to the tint: a floor has to look like its name
	TintShare = 0.85,
	LightShare = 0.35,

	-- The first floor is a little harder than the last level, and every one these times harder than the one before
	Tough = 1.11,
	Fierce = 1.07,
	BossHealth = 1900, -- of one guardian before that, whoever it is; of two, each has the share Pair
	Pair = 0.65,
	-- What is found grows by this share with every floor, up to that many times
	Loot = table.freeze({ Each = 0.06, Most = 3 }),
	Veins = table.freeze({ Ore = 8, RichOre = 8, Gems = 10, Geode = 4 }),
	Hidden = 4,

	-- What opens the shaft: how much of it on the first floor, one more every so many floors, and at most
	Goals = table.freeze({
		Hunt = table.freeze({ First = 12, Every = 2, Most = 24 }),
		Dig = table.freeze({ First = 9, Every = 3, Most = 18, Spare = 3 }), -- Spare: veins more than that for any pick
		Seals = table.freeze({ First = 3, Every = 15, Most = 5 }),
		Waves = table.freeze({ First = 3, Every = 15, Most = 5 }), -- of guards at one coffer
	}),
	HuntHaste = 1.8, -- times as fast danger rises where creatures have to be beaten
	HuntEager = 5, -- and times as fast the next ones come there while none is near
	Seal = "RuneSeal", -- the site of Seals

	GroundSeconds = 60, -- the ground of a floor is taken away that long after anybody was close to it
	KeepSeconds = 10, -- a floor that everybody left is soon a new one, with its shaft barred
	-- A lasting mark for every landmark behind one: that much more health and force, in the mine
	Mark = table.freeze({ Health = 0.03, Fist = 0.03 }),
	-- For how ready a party is (PartyConfig.Depths): what the last level needs, these times more with every floor
	Need = 1.07,

	-- Where they lie, seen from the levels: so many side by side, so many rows, then from the start again
	Grid = table.freeze({ Across = 12, Rows = 12 }),
})
