--!strict
-- Written by art/kit/export.py from art/world/frostcrownfolk.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	BlownSnow = { Size = v(12.062, 6.381, 9.919), At = v(0.584, 0.696, 0.537), Tris = 118, Color = c(234, 244, 252) },
	FrostFinch = { Size = v(6.002, 2.101, 4.2), At = v(0, 0, 0.3), Tris = 170, Color = c(180, 137, 153) },
	GemGlint = { Size = v(2, 2.35, 1.732), At = v(0, -0.225, -0), Tris = 24, Color = c(208, 171, 251) },
	GemGlint_glow = {
		Size = v(4.052, 2, 4.603),
		At = v(0.594, 0, 0.01),
		Tris = 24,
		Color = c(140, 236, 255),
		Neon = true,
	},
	GreatMitten = {
		Size = v(20.718, 65.412, 10.058),
		At = v(3.059, 30.448, -0.118),
		Tris = 644,
		Color = c(209, 203, 205),
	},
	LostClimber = { Size = v(3.494, 4.971, 1.723), At = v(0.757, 2.515, 0.141), Tris = 300, Color = c(169, 127, 128) },
	Mitten = { Size = v(1.14, 1.779, 0.382), At = v(0.11, -0.7, -0.001), Tris = 80, Color = c(223, 211, 200) },
	MittenHat = { Size = v(6.734, 4, 6.825), At = v(0.118, 5.8, 0), Tris = 150, Color = c(223, 221, 221) },
	MittenHut = {
		Size = v(7.231, 10.656, 7.556),
		At = v(0, 4.528, 0.059),
		Tris = 340,
		Color = c(183, 186, 194),
		Stone = true,
	},
	MittenHut_glow = {
		Size = v(6.416, 1.1, 1.128),
		At = v(0, 2.1, -0.636),
		Tris = 56,
		Color = c(255, 208, 112),
		Neon = true,
	},
	MittenSquare = {
		Size = v(16.644, 2.755, 15.864),
		At = v(-0.301, -1.023, -0.232),
		Tris = 230,
		Color = c(188, 199, 216),
		Stone = true,
	},
	SnowDog = { Size = v(1.48, 3.253, 3.786), At = v(0, 1.6, 0.262), Tris = 240, Color = c(169, 142, 154) },
	SnowHare = { Size = v(2.127, 4.64, 4.323), At = v(-0, 2.325, 0.214), Tris = 220, Color = c(202, 200, 206) },
	WoolSled = { Size = v(2.627, 2.486, 5.014), At = v(-0.028, 1.206, -0.207), Tris = 190, Color = c(188, 110, 88) },
	WoolWheel = { Size = v(0.751, 5.171, 4.993), At = v(0, 0, 0.003), Tris = 200, Color = c(175, 130, 92) },
	Woolly = { Size = v(0.88, 1.643, 0.88), At = v(0, 0.008, 0), Tris = 130, Color = c(240, 235, 230) },
	Yarn = { Size = v(3.462, 1.997, 2.846), At = v(0.78, 0.946, -0.423), Tris = 70, Color = c(232, 231, 231) },
})
