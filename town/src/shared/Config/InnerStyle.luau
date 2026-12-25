--!strict
-- How the inside of the golem looks (client/City/InnerLand). Lengths are body units; lists go by level of detail, 1 to 4.
local rgb = Color3.fromRGB

local InnerStyle = {
	Tile = 5, -- cells: the blocks in which the layers of the ground rock are drawn
	GroundShare = 0.45, -- of the rock's own colour in the wall; the rest is the golem's stone
	SeamShare = 0.72,
	Shade = 0.6, -- of the darkness of deeper layers
	Seams = { 0, 14, 30, 46 }, -- patches at most, in the chest; the other caves are smaller and get half
	Shining = { 0, 0, 6, 12 }, -- of them, with a splinter that shines
	Shine = {
		Emberstone = rgb(255, 128, 48),
		Dreamquartz = rgb(222, 190, 255),
	} :: { [string]: Color3 },
	Heart = {
		Size = 0.25, -- the glow around the heart's own stone
		Grow = 0.05, -- for each level
		Clear = 0.55,
		Behind = 0.16, -- from the wall behind the rooms back to the middle of the heart
	},
	Colors = {
		-- Old chamber
		OldWood = rgb(122, 84, 58),
		OldStone = rgb(168, 158, 148),
		Hearth = rgb(70, 58, 60),
		Ember = rgb(255, 128, 48),
		Coin = rgb(255, 208, 84),
		Paint = rgb(196, 92, 62),
		-- Crystals
		Violet = rgb(196, 122, 255),
		Pink = rgb(255, 150, 226),
		Ice = rgb(150, 214, 255),
		-- Water
		Water = rgb(80, 184, 255),
		Foam = rgb(220, 246, 255),
		Wet = rgb(66, 84, 108),
		-- Fossils
		Bone = rgb(244, 232, 204),
		BoneDark = rgb(176, 156, 126),
		-- Ember vein
		Lava = rgb(255, 104, 36),
		LavaHot = rgb(255, 206, 96),
		Crust = rgb(62, 40, 40),
		-- Glow garden
		Cap = rgb(92, 232, 206),
		CapBlue = rgb(106, 158, 255),
		Stem = rgb(236, 226, 204),
		Moss = rgb(92, 140, 88),
		-- Root hall
		Root = rgb(150, 108, 74),
		RootDark = rgb(104, 74, 54),
		Leaf = rgb(140, 200, 96),
		-- Heart shard
		Shard = rgb(255, 92, 92),
		ShardHot = rgb(255, 190, 150),
	},
	-- Creatures (client/City/InnerLife)
	Life = {
		Most = { 0, 0, 5, 9 }, -- in one cave
		Moth = rgb(255, 226, 140),
		MothWing = rgb(168, 232, 255),
		Snail = rgb(196, 170, 140),
		SnailShell = rgb(120, 134, 158),
		Fish = rgb(246, 214, 220),
	},
}

return table.freeze(InnerStyle)
