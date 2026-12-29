--!strict
-- Written by art/kit/export.py from art/world/army.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	Archers = { Size = v(1.519, 2.602, 1.621), At = v(0.006, 1.301, -0.119), Tris = 335, Color = c(159, 122, 91) },
	ArchersCloth = {
		Size = v(1.463, 2.319, 1.176),
		At = v(-0.018, 1.679, -0.027),
		Tris = 221,
		Color = c(228, 228, 229),
	},
	Climbers = { Size = v(1.668, 2.601, 1.612), At = v(0, 1.327, -0.173), Tris = 357, Color = c(180, 156, 128) },
	ClimbersCloth = { Size = v(1.677, 1.81, 1.103), At = v(0, 1.425, 0), Tris = 217, Color = c(236, 236, 236) },
	Flag = { Size = v(0.277, 1.26, 1.725), At = v(0.001, -0.47, 0.851), Tris = 44, Color = c(247, 247, 247) },
	Hammer = { Size = v(1.333, 3.23, 1.32), At = v(0.253, 1.615, -0.31), Tris = 300, Color = c(146, 116, 94) },
	HammerCloth = { Size = v(1.681, 2.16, 1.331), At = v(0, 1.6, 0), Tris = 173, Color = c(227, 227, 228) },
	Shield = { Size = v(1.813, 3.52, 1.246), At = v(-0.017, 1.76, -0.147), Tris = 320, Color = c(156, 144, 137) },
	ShieldCloth = { Size = v(1.643, 1.64, 1.507), At = v(0, 1.25, -0.107), Tris = 157, Color = c(242, 242, 242) },
	Spears = { Size = v(2.01, 4.12, 1.279), At = v(-0.115, 2.06, -0.165), Tris = 400, Color = c(173, 162, 157) },
	SpearsCloth = { Size = v(1.912, 2.56, 1.19), At = v(-0.104, 1.8, -0.005), Tris = 210, Color = c(231, 231, 232) },
})
