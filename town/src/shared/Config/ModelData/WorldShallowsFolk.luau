--!strict
-- Written by art/kit/export.py from art/world/shallowsfolk.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	BoatHouse = { Size = v(4.268, 2.55, 9.95), At = v(0, 0.975, -0.475), Tris = 130, Color = c(204, 185, 160) },
	BoatRoof = { Size = v(4.688, 3.36, 9.901), At = v(0, 2.088, 0.435), Tris = 146, Color = c(208, 203, 196) },
	Crab = { Size = v(8.836, 4.097, 7.319), At = v(0.195, 2.015, -1.347), Tris = 200, Color = c(225, 127, 110) },
	Dolphin = { Size = v(6.4, 5.2, 14.302), At = v(0, 0.9, 0.249), Tris = 146, Color = c(106, 136, 166) },
	Gull = { Size = v(18.808, 3.85, 11.41), At = v(0, 0.575, -0.305), Tris = 114, Color = c(201, 192, 186) },
	Jelly = { Size = v(5, 7.415, 5), At = v(0, -1.308, 0), Tris = 88, Color = c(238, 235, 253) },
	Pennants = { Size = v(0.075, 1.771, 10.026), At = v(0.012, -0.844, -5), Tris = 54, Color = c(227, 208, 190) },
	Puff = { Size = v(0.988, 1.003, 1.031), At = v(0.007, 0.007, -0.01), Tris = 44, Color = c(240, 249, 253) },
	Rack = { Size = v(5.511, 2.954, 1.267), At = v(0, 1.247, -0.044), Tris = 112, Color = c(217, 187, 177) },
	ReefFish = { Size = v(1.4, 3.75, 6.15), At = v(0, 0.525, 0.325), Tris = 100, Color = c(188, 183, 182) },
	ShellHat = { Size = v(0.9, 0.837, 0.779), At = v(0, 0.499, -0), Tris = 66, Color = c(242, 231, 230) },
	ShellHouse = { Size = v(6.7, 7.805, 7.609), At = v(0, 3.273, -0.646), Tris = 255, Color = c(214, 198, 184) },
	ShellLighthouse = {
		Size = v(13.708, 51.316, 13.443),
		At = v(-0.095, 24.613, -0.279),
		Tris = 506,
		Color = c(223, 197, 185),
	},
	ShellLighthouse_glow = {
		Size = v(4.103, 29.85, 5.33),
		At = v(0.101, 27.975, -0.976),
		Tris = 48,
		Color = c(255, 223, 139),
		Neon = true,
	},
	Stilts = { Size = v(7.511, 5.662, 7.18), At = v(0.947, 2.216, 0), Tris = 100, Color = c(183, 155, 125) },
	StrawHat = { Size = v(1.516, 0.56, 1.512), At = v(0.004, 0.246, 0.006), Tris = 67, Color = c(245, 179, 112) },
	Turtle = { Size = v(16.008, 3.798, 13.267), At = v(0, 0.701, -1.009), Tris = 150, Color = c(192, 211, 156) },
	WhaleBody = { Size = v(33.538, 34.2, 93.984), At = v(0, 0.3, -0.992), Tris = 540, Color = c(183, 183, 193) },
	WhaleFin = { Size = v(23, 1.8, 12), At = v(9.5, 0, 1.5), Tris = 24, Color = c(110, 165, 221) },
	WhaleTail = { Size = v(52.177, 7.7, 32.031), At = v(0, 1.05, 11.015), Tris = 92, Color = c(146, 179, 219) },
	WhaleVillage = {
		Size = v(13.284, 13.055, 18.526),
		At = v(-0.054, 3.074, 0.003),
		Tris = 190,
		Color = c(217, 193, 149),
	},
	WhaleVillage_glow = {
		Size = v(1.5, 1.6, 1.299),
		At = v(0, 9.8, -3),
		Tris = 24,
		Color = c(255, 216, 120),
		Neon = true,
	},
})
