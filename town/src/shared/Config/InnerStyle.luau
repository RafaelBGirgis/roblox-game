--!strict
-- How the inside of the golem looks (client/City/InnerLand). Lengths are body units; lists go by level of detail, 1 to 4.
local rgb = Color3.fromRGB

local InnerStyle = {
	Tile = 5, -- cells: the blocks in which the layers of the ground rock are drawn from far away
	GroundShare = 0.45, -- of the rock's own colour in the wall; the rest is the golem's stone
	SeamShare = 0.72,
	Shade = 0.6, -- of the darkness of deeper layers
	-- The face of the rock is made of boulders. Cells from one to the next, across; upwards it is a little less.
	Boulder = { 0, 8, 6, 4.6 },
	WallBoulder = { 0, 0, 8, 6.2 }, -- the same behind the rooms
	Sunk = 0.06, -- how far the plain rock lies behind their faces
	WallSunk = 0.045,
	Crevice = 0.45, -- how dark it is there
	FloorBack = 0.05, -- the trodden floor begins behind the boulders, or every room has a straight sill
	ArchBack = 0.03,
	VaultOut = 0.8, -- of an arch: how far its boulder looks out of the corner
	FloorDark = 0.35,
	Over = 0.4, -- cells by which a boulder reaches over the edge of a hollow; less over a floor
	OverFloor = 0.34,
	Fit = 0.5, -- and over its neighbours
	Shining = { 0, 0, 6, 12 }, -- boulders at most with a splinter that shines
	Shine = {
		Emberstone = rgb(255, 128, 48),
		Dreamquartz = rgb(222, 190, 255),
	} :: { [string]: Color3 },
	Mossy = { 0.55, 0.25, 0.08 }, -- how many boulders of a layer have moss, from the outermost inwards
	Moss = rgb(104, 132, 62),
	Heart = {
		Iron = rgb(74, 62, 58),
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
