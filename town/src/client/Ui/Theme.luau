--!strict
-- The look: warm paper, brown ink, chunky keys. Every colour and font on screen comes from here.
local Theme = {
	Paper = Color3.fromRGB(255, 247, 229),
	PaperDeep = Color3.fromRGB(245, 229, 196), -- wells, tracks, unpicked cards' preview
	PaperEdge = Color3.fromRGB(222, 197, 152),
	Ink = Color3.fromRGB(82, 56, 40),
	InkSoft = Color3.fromRGB(135, 104, 78), -- 5:1 on Paper
	OnColor = Color3.fromRGB(255, 252, 244),

	Persimmon = Color3.fromRGB(226, 95, 52), -- the main action
	Leaf = Color3.fromRGB(94, 153, 62),
	Sky = Color3.fromRGB(58, 142, 190),
	Honey = Color3.fromRGB(246, 184, 62),
	Berry = Color3.fromRGB(200, 62, 66),
	Plum = Color3.fromRGB(108, 72, 150), -- battle, and only battle
	Stone = Color3.fromRGB(163, 146, 128),

	Water = Color3.fromRGB(70, 160, 214),
	Food = Color3.fromRGB(226, 84, 70),
	Wood = Color3.fromRGB(176, 118, 66),
	Ore = Color3.fromRGB(122, 134, 156),

	Heading = Font.fromEnum(Enum.Font.FredokaOne),
	Body = Font.new("rbxasset://fonts/families/Nunito.json", Enum.FontWeight.ExtraBold),

	Radius = 14,
	Tap = 44, -- smallest side of anything meant for a thumb
}

return table.freeze(Theme)
