--!strict
-- Written by art/kit/export.py from art/world/downsfolk.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	FeltHat = { Size = v(2, 0.813, 1.902), At = v(0, 0.373, 0), Tris = 100, Color = c(214, 212, 210) },
	FluffySheep = { Size = v(4.997, 5.848, 7.837), At = v(0.04, 2.916, -0.18), Tris = 250, Color = c(175, 171, 169) },
	GreatStand = { Size = v(27.029, 59.225, 25.59), At = v(-1.26, 27.889, 0), Tris = 530, Color = c(181, 141, 102) },
	GreatStand_glow = {
		Size = v(3.977, 13.6, 5.884),
		At = v(0.034, 16, 0.021),
		Tris = 80,
		Color = c(255, 222, 140),
		Neon = true,
	},
	Gust_glow = {
		Size = v(91.035, 8.429, 9.916),
		At = v(-4.502, 2.573, 2.737),
		Tris = 132,
		Color = c(255, 255, 255),
		Neon = true,
	},
	Hare = { Size = v(2.377, 5.816, 4.116), At = v(0.004, 2.911, 0.2), Tris = 260, Color = c(186, 148, 120) },
	HatBand = { Size = v(9.59, 3.029, 6.591), At = v(1.445, 0.385, 0), Tris = 96, Color = c(242, 241, 239) },
	HatHouse = { Size = v(7.64, 5.813, 8.36), At = v(-0.044, 2.1, -0.42), Tris = 270, Color = c(174, 168, 160) },
	HatRoof = { Size = v(11.883, 5.193, 11.739), At = v(-0.019, 1.13, 0.019), Tris = 208, Color = c(228, 194, 113) },
	HatSails = { Size = v(1.35, 10, 10), At = v(0.175, 0, 0), Tris = 150, Color = c(195, 134, 105) },
	KiteLine = { Size = v(0.105, 10.087, 10.082), At = v(0.017, 4.993, -5.008), Tris = 30, Color = c(255, 250, 240) },
	KiteSail = { Size = v(7.043, 9.619, 1.17), At = v(0, -0.798, -0.34), Tris = 84, Color = c(221, 211, 196) },
	KiteTail = { Size = v(2.487, 1.846, 10.044), At = v(0.018, -0.007, 5), Tris = 112, Color = c(244, 234, 215) },
	Leaf = { Size = v(10.022, 1.588, 5.112), At = v(0.006, 0.245, -0), Tris = 28, Color = c(240, 239, 237) },
	MayorHat = { Size = v(20.545, 14.217, 19.577), At = v(-0.211, 6.384, 0.034), Tris = 230, Color = c(200, 169, 183) },
	MillHouse = { Size = v(7.255, 9.698, 8.324), At = v(-0.1, 3.956, -0.638), Tris = 324, Color = c(173, 156, 133) },
	StrawHat = { Size = v(1.56, 0.565, 1.484), At = v(0, 0.267, 0), Tris = 80, Color = c(227, 172, 105) },
	Thistledown = { Size = v(2.259, 2.42, 2.294), At = v(0.034, -0.29, 0.001), Tris = 56, Color = c(242, 234, 220) },
	Windbreak = { Size = v(13.231, 3.509, 2.96), At = v(0, 1.148, 1.18), Tris = 170, Color = c(198, 157, 96) },
})
