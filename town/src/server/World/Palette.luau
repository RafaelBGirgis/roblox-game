--!strict
local rgb = Color3.fromRGB

return table.freeze({
	Grass = rgb(126, 190, 84),
	Meadow = rgb(150, 208, 92),
	Valley = rgb(82, 152, 104),
	Hill = rgb(116, 180, 82),
	HillTop = rgb(142, 202, 92),
	Litter = rgb(122, 142, 66),
	Gravel = rgb(158, 156, 150),
	Sand = rgb(246, 220, 160),
	SeaBed = rgb(58, 132, 158),
	LakeBed = rgb(198, 188, 140),
	LakeDeep = rgb(92, 142, 140),
	Rock = rgb(150, 138, 132),
	RockWarm = rgb(172, 148, 128),
	RockHigh = rgb(134, 142, 162),
	Snow = rgb(246, 250, 255),
	Path = rgb(222, 194, 142),
	Trunk = rgb(128, 88, 60),
	Leaves = { rgb(82, 160, 72), rgb(108, 182, 78), rgb(66, 142, 84), rgb(138, 192, 74) },
	Pine = { rgb(52, 124, 88), rgb(66, 140, 92) },
	Fence = rgb(236, 220, 188),
	Ruin = rgb(212, 200, 176),
	RuinDark = rgb(168, 158, 142),
	Roof = rgb(214, 102, 78),
	Moss = rgb(112, 160, 74),
	Flowers = { rgb(255, 128, 148), rgb(255, 214, 84), rgb(255, 255, 255), rgb(178, 136, 240), rgb(255, 160, 80) },
	Elders = { rgb(255, 176, 66), rgb(255, 142, 172), rgb(232, 96, 72) }, -- one landmark colour per grove
	Crystals = { rgb(108, 226, 244), rgb(188, 140, 255) },
	Puddle = rgb(112, 178, 206),
	Glow = rgb(255, 214, 128),
})
