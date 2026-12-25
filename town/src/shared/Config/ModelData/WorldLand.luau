--!strict
-- Written by art/kit/export.py from art/world/land.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	BankLip = { Size = v(16.892, 4.399, 8.064), At = v(-0.282, 0.936, -0.576), Tris = 280, Color = c(122, 143, 68) },
	CliffBand = { Size = v(49.834, 11.651, 16.58), At = v(0.363, 4.544, 0.319), Tris = 444, Color = c(173, 175, 146) },
	CliffProw = { Size = v(26.934, 28.562, 16.991), At = v(-0.851, 12.506, -0.715), Tris = 480, Color = c(176, 175, 151) },
	CliffSteps = { Size = v(39.465, 20.708, 22.208), At = v(0.245, 8.533, -0.442), Tris = 540, Color = c(173, 173, 147) },
	CliffTeeth = { Size = v(33.868, 20.12, 14.669), At = v(-0.362, 8.47, -1.289), Tris = 449, Color = c(170, 171, 144) },
	CliffWall = { Size = v(40.141, 20.63, 19.07), At = v(-0.349, 8.246, -0.019), Tris = 560, Color = c(175, 174, 150) },
	CoralWall = { Size = v(31.203, 16.915, 14.532), At = v(-0.524, 6.779, -0.266), Tris = 469, Color = c(214, 194, 180) },
	Crest = { Size = v(19.216, 9.4, 14.216), At = v(0.147, 2.277, -0.187), Tris = 340, Color = c(173, 172, 147) },
	FrostProw = { Size = v(27.275, 28.526, 16.835), At = v(-0.676, 12.715, -0.488), Tris = 509, Color = c(159, 171, 188) },
	FrostTeeth = { Size = v(34.56, 20.005, 14.565), At = v(-0.807, 8.685, -1.253), Tris = 460, Color = c(151, 163, 182) },
	FrostWall = { Size = v(39.539, 20.483, 18.297), At = v(-0.282, 8.694, -0.6), Tris = 539, Color = c(160, 172, 190) },
	Ledge = { Size = v(20.171, 7.798, 12.467), At = v(0.135, 0.538, -0.007), Tris = 299, Color = c(174, 177, 148) },
	RedBand = { Size = v(50.169, 11.862, 15.769), At = v(0.182, 4.298, -0.211), Tris = 436, Color = c(196, 133, 95) },
	RedSteps = { Size = v(39.958, 20.391, 22.407), At = v(0.284, 8.118, 0.222), Tris = 530, Color = c(199, 136, 97) },
	RedWall = { Size = v(40.501, 20.446, 19.32), At = v(0.132, 8.666, -0.611), Tris = 540, Color = c(197, 133, 94) },
	RiverStones = { Size = v(12.594, 2.533, 7.481), At = v(1.048, 0.677, 0.741), Tris = 230, Color = c(183, 181, 168) },
	StepStone = { Size = v(7.405, 16.352, 6.618), At = v(-0.002, -6.962, 0.009), Tris = 150, Color = c(163, 162, 148) },
})
