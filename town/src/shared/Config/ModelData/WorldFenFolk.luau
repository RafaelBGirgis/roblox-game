--!strict
-- Written by art/kit/export.py from art/world/fenfolk.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	Barrel = { Size = v(3.422, 3.7, 3.51), At = v(0.089, 1.25, 0), Tris = 84, Color = c(198, 156, 93) },
	BrollyCloth = { Size = v(12, 3.1, 12), At = v(0, 1.55, 0), Tris = 64, Color = c(224, 224, 224) },
	BrollyCream = { Size = v(12.36, 4.64, 12.416), At = v(0.06, 1.98, 0), Tris = 142, Color = c(243, 204, 114) },
	Chick = { Size = v(2.552, 4.119, 4.172), At = v(0, 2.023, -0.014), Tris = 187, Color = c(216, 173, 85) },
	Dragonfly = { Size = v(1.476, 0.894, 5.316), At = v(0, 0.093, 0.364), Tris = 88, Color = c(234, 234, 234) },
	DragonflyWings = { Size = v(6.609, 0.609, 3.072), At = v(0, 0.675, 0.015), Tris = 48, Color = c(241, 252, 255) },
	Drop = { Size = v(1.899, 3.3, 1.997), At = v(0.1, 0.45, 0), Tris = 30, Color = c(142, 208, 239) },
	FrogFace = { Size = v(8.362, 4.718, 3.461), At = v(0.006, 7.011, -3.528), Tris = 134, Color = c(176, 178, 154) },
	FrogSkin = { Size = v(13.042, 9.701, 11.491), At = v(-0.146, 4.62, -0.407), Tris = 190, Color = c(238, 238, 224) },
	Garland = { Size = v(24.038, 4.68, 0.43), At = v(0, -2.264, -0.125), Tris = 58, Color = c(207, 196, 193) },
	GreatUmbrella = { Size = v(63.35, 67.773, 63.559), At = v(0.225, 32.914, 0), Tris = 643, Color = c(202, 158, 112) },
	GreatUmbrella_glow = {
		Size = v(28.718, 19.05, 28.858),
		At = v(0.143, 36.075, 0),
		Tris = 84,
		Color = c(255, 210, 87),
		Neon = true,
	},
	Heron = { Size = v(13.801, 10.07, 9.476), At = v(0, 5.035, -1.951), Tris = 269, Color = c(205, 186, 186) },
	MillStand = { Size = v(4.959, 14.672, 11.287), At = v(0, 6.646, 3.374), Tris = 130, Color = c(153, 131, 112) },
	MillWheel = { Size = v(2.1, 8.377, 9.5), At = v(0, -0, 0), Tris = 160, Color = c(180, 146, 134) },
	Pad = { Size = v(9.877, 1.1, 9.83), At = v(0, 0.65, 0.085), Tris = 70, Color = c(229, 201, 200) },
	PaperBoat = { Size = v(1.544, 2.211, 3.421), At = v(0, 0.894, 0), Tris = 36, Color = c(252, 231, 221) },
	PuddleHouse = { Size = v(10.8, 10.186, 12.644), At = v(0, 3.43, -1.186), Tris = 330, Color = c(186, 163, 129) },
	PuddleHouse_glow = {
		Size = v(8.329, 1.8, 3.513),
		At = v(-0.223, 5.5, -1.338),
		Tris = 40,
		Color = c(255, 210, 87),
		Neon = true,
	},
	PuddleUpper = { Size = v(10, 5.457, 9.511), At = v(0, 9.328, 0), Tris = 191, Color = c(217, 185, 149) },
	PuddleUpper_glow = {
		Size = v(5.718, 1.6, 6.717),
		At = v(0.702, 9.4, -0.503),
		Tris = 40,
		Color = c(255, 210, 87),
		Neon = true,
	},
	RainHat = { Size = v(1.24, 0.72, 1.44), At = v(0, 0.18, 0.1), Tris = 72, Color = c(237, 237, 237) },
	Square = { Size = v(28.505, 2.2, 27.86), At = v(-0.052, -0.5, 0), Tris = 108, Color = c(209, 167, 114) },
})
