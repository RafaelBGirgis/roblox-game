--!strict
-- The look: things the townspeople could have made. Deep blue cloth in oak edges, painted oak keys, parchment for what
-- somebody writes, the golem's own stone for the ways into it. The pictures are in Ui/Skin; every colour and font is here.
local Theme = {
	-- Cloth
	Slate = Color3.fromRGB(32, 61, 77), -- a panel
	Card = Color3.fromRGB(43, 77, 95), -- something raised on it
	Well = Color3.fromRGB(22, 43, 55), -- something cut into it: tracks, unpicked cards
	Seam = Color3.fromRGB(74, 112, 130), -- between the entries of a list
	Edge = Color3.fromRGB(150, 104, 62), -- oak
	Shade = Color3.fromRGB(33, 21, 15), -- behind sheets, under keys, round words in the world
	Paper = Color3.fromRGB(240, 222, 180), -- parchment
	Ink = Color3.fromRGB(66, 41, 25), -- words on parchment
	InkSoft = Color3.fromRGB(126, 88, 54),

	-- Words
	Text = Color3.fromRGB(250, 240, 216),
	TextSoft = Color3.fromRGB(186, 200, 200), -- 6:1 on Slate
	OnColor = Color3.fromRGB(255, 249, 232), -- on keys and pictures
	Good = Color3.fromRGB(174, 217, 116),
	Bad = Color3.fromRGB(255, 157, 130),
	Accent = Color3.fromRGB(250, 203, 98),
	Rune = Color3.fromRGB(127, 230, 242), -- glows by itself: awake, magic, and only that

	-- Washes for a whole row
	GoodWash = Color3.fromRGB(52, 92, 66),
	BadWash = Color3.fromRGB(116, 56, 50),
	TipWash = Color3.fromRGB(96, 78, 48),
	RuneWash = Color3.fromRGB(34, 96, 112),
	Picture = Color3.fromRGB(118, 160, 172), -- behind a building's picture

	-- Keys and signs
	Persimmon = Color3.fromRGB(226, 104, 44), -- the main action, and what is chosen
	Leaf = Color3.fromRGB(104, 160, 62),
	Sky = Color3.fromRGB(58, 140, 170),
	Honey = Color3.fromRGB(240, 178, 62),
	Berry = Color3.fromRGB(200, 62, 48),
	Plum = Color3.fromRGB(132, 88, 170), -- battle, and only battle
	Stone = Color3.fromRGB(168, 116, 70), -- plain oak: a key that is nothing special
	Idle = Color3.fromRGB(110, 118, 120), -- a key that can't be used now

	Water = Color3.fromRGB(70, 160, 214),
	Food = Color3.fromRGB(226, 84, 70),
	Wood = Color3.fromRGB(176, 118, 66),
	Ore = Color3.fromRGB(122, 134, 156),

	Title = Font.new("rbxasset://fonts/families/GrenzeGotisch.json", Enum.FontWeight.Heavy), -- only from 24 pixels up
	Heading = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Heavy),
	Body = Font.new("rbxasset://fonts/families/SourceSansPro.json", Enum.FontWeight.Bold),

	Radius = 7,
	Tap = 44, -- smallest side of anything meant for a thumb
}

return table.freeze(Theme)
