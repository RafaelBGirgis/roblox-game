--!strict
-- The look: plates of dark carved stone with a thin line of old gold, bone-white words, and the giants' cyan for what is
-- chosen or awake. Every colour and font on screen comes from here.
local Theme = {
	-- Stone
	Slate = Color3.fromRGB(39, 42, 47), -- a plate
	Card = Color3.fromRGB(56, 60, 67), -- something raised on a plate
	Well = Color3.fromRGB(27, 29, 33), -- something cut into it: tracks, unpicked cards
	Edge = Color3.fromRGB(128, 107, 71), -- the line of old gold round a plate
	Shade = Color3.fromRGB(13, 14, 17), -- behind sheets, under keys, round words in the world

	-- Words
	Text = Color3.fromRGB(240, 232, 213),
	TextSoft = Color3.fromRGB(182, 174, 156), -- 6:1 on Slate
	OnColor = Color3.fromRGB(255, 250, 238), -- on keys and pictures
	Good = Color3.fromRGB(164, 208, 122),
	Bad = Color3.fromRGB(245, 138, 116),
	Accent = Color3.fromRGB(238, 194, 112),
	Rune = Color3.fromRGB(127, 230, 242), -- glows by itself: chosen, awake, magic

	-- Washes for a whole row
	GoodWash = Color3.fromRGB(50, 66, 48),
	BadWash = Color3.fromRGB(80, 46, 44),
	TipWash = Color3.fromRGB(76, 63, 38),
	RuneWash = Color3.fromRGB(36, 66, 74),
	Picture = Color3.fromRGB(118, 142, 150), -- behind a building's picture

	-- Keys and signs
	Persimmon = Color3.fromRGB(178, 86, 40), -- the main action
	Leaf = Color3.fromRGB(86, 126, 64),
	Sky = Color3.fromRGB(46, 112, 130),
	Honey = Color3.fromRGB(206, 154, 66),
	Berry = Color3.fromRGB(166, 54, 50),
	Plum = Color3.fromRGB(98, 72, 136), -- battle, and only battle
	Stone = Color3.fromRGB(78, 82, 90), -- a key that is nothing special, or can't be used

	Water = Color3.fromRGB(70, 160, 214),
	Food = Color3.fromRGB(226, 84, 70),
	Wood = Color3.fromRGB(176, 118, 66),
	Ore = Color3.fromRGB(122, 134, 156),

	Heading = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Heavy),
	Body = Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.Bold),

	Radius = 6, -- cut stone has no round corners
	Tap = 44, -- smallest side of anything meant for a thumb
}

return table.freeze(Theme)
