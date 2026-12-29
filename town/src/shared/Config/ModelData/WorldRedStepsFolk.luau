--!strict
-- Written by art/kit/export.py from art/world/redstepsfolk.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	Bricks = { Size = v(7.766, 1.85, 2.446), At = v(0.146, 0.975, 0), Tris = 120, Color = c(175, 115, 79) },
	ClayDome = {
		Size = v(17.525, 23.283, 12.29),
		At = v(0, 1.241, 0),
		Tris = 326,
		Color = c(188, 150, 122),
		Stone = true,
	},
	ClayDome_glow = {
		Size = v(14.889, 2.8, 6.089),
		At = v(0.331, 5.4, -1.869),
		Tris = 15,
		Color = c(255, 192, 97),
		Neon = true,
	},
	ClayLow = {
		Size = v(13.428, 20.834, 12.322),
		At = v(0, 0.017, -0.585),
		Tris = 302,
		Color = c(170, 128, 100),
		Stone = true,
	},
	ClayLow_glow = {
		Size = v(8.481, 2, 4.119),
		At = v(-1.266, 5.6, -2.484),
		Tris = 10,
		Color = c(255, 192, 97),
		Neon = true,
	},
	ClayTower = {
		Size = v(12.746, 30.915, 12.746),
		At = v(0, 5.057, 0),
		Tris = 459,
		Color = c(190, 158, 130),
		Stone = true,
	},
	ClayTower_glow = {
		Size = v(8.102, 6.2, 4.634),
		At = v(-0.6, 13.9, -0.942),
		Tris = 20,
		Color = c(255, 192, 97),
		Neon = true,
	},
	ClayTwo = {
		Size = v(15.704, 25.05, 14.858),
		At = v(0, 2.125, -0.715),
		Tris = 398,
		Color = c(174, 141, 114),
		Stone = true,
	},
	ClayTwo_glow = {
		Size = v(12.73, 7.8, 7.89),
		At = v(0.118, 8.5, -1.57),
		Tris = 20,
		Color = c(255, 192, 97),
		Neon = true,
	},
	Goat = { Size = v(1.62, 6.477, 5.537), At = v(0, 3.164, -0.188), Tris = 242, Color = c(166, 152, 133) },
	GoatGrazing = { Size = v(1.62, 4.092, 5.831), At = v(0, 1.972, -0.335), Tris = 242, Color = c(167, 153, 134) },
	Hawk = { Size = v(7, 0.964, 3.6), At = v(0, 0.118, 0.5), Tris = 54, Color = c(149, 105, 74), Sheet = true },
	HeadScarf = { Size = v(0.718, 0.999, 0.843), At = v(0.001, -0.059, 0.157), Tris = 32, Color = c(248, 247, 246) },
	Stairs = { Size = v(5.619, 20, 12.3), At = v(0.018, 6, -6), Tris = 96, Color = c(191, 113, 76), Stone = true },
})
