--!strict
-- Written by art/kit/export.py from art/world/marks.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	Arch = { Size = v(8.818, 10.141, 2.025), At = v(3.496, 4.73, -0.023), Tris = 210, Color = c(142, 135, 120) },
	Bell = { Size = v(27.303, 20.756, 24.178), At = v(0.446, 6.391, 1.99), Tris = 630, Color = c(128, 123, 96) },
	Boat = { Size = v(2.378, 7.002, 5.8), At = v(0, 2.801, 0), Tris = 120, Color = c(172, 150, 127) },
	Buoy = { Size = v(5.4, 8.542, 5.196), At = v(0, 2.671, 0.06), Tris = 190, Color = c(181, 141, 105) },
	Buoy_glow = { Size = v(1.342, 1.5, 1.276), At = v(0, 7.4, 0), Tris = 20, Color = c(250, 231, 178), Neon = true },
	Castle = { Size = v(25.933, 17.94, 25.215), At = v(-1.158, 8.636, 0.364), Tris = 1018, Color = c(135, 113, 96) },
	Castle_glow = { Size = v(20.675, 4.25, 16.675), At = v(-0.963, 5, -0.963), Tris = 264, Color = c(249, 216, 153), Neon = true },
	Fish = { Size = v(2.547, 4.1, 5.5), At = v(0, 0.45, 0.65), Tris = 180, Color = c(200, 158, 142) },
	GlowCap = { Size = v(1.973, 3.256, 1.47), At = v(0.427, 1.443, -0.254), Tris = 60, Color = c(213, 201, 183) },
	GlowCap_glow = { Size = v(4.27, 3.434, 4.2), At = v(0.035, 3.043, 0.126), Tris = 128, Color = c(185, 208, 226), Neon = true },
	HatStump = { Size = v(33.217, 24.359, 33.037), At = v(-0.076, 10.929, -0.109), Tris = 1750, Color = c(158, 132, 120) },
	Hut = { Size = v(3.517, 3.9, 3.306), At = v(-0.001, 1.9, -0.002), Tris = 150, Color = c(160, 131, 114) },
	JarGlass = { Size = v(8, 7.4, 8), At = v(0, 4.9, 0), Tris = 130, Color = c(217, 234, 238) },
	JarStand = { Size = v(11.216, 11.541, 11.843), At = v(0.001, 5.279, -0.604), Tris = 420, Color = c(176, 155, 117) },
	Menhir = { Size = v(2.655, 5.94, 1.873), At = v(0.079, 2.47, 0.086), Tris = 120, Color = c(127, 138, 106) },
	MineMouth = { Size = v(83.933, 61.294, 83.734), At = v(0.581, 26.572, 3.216), Tris = 3656, Color = c(110, 100, 89) },
	MineMouth_glow = { Size = v(36.087, 33.6, 28.756), At = v(0, 17.4, 5.679), Tris = 332, Color = c(215, 203, 197), Neon = true },
	MossBeard = { Size = v(1.942, 0.905, 0.663), At = v(-0.001, -0.326, 0.195), Tris = 280, Color = c(125, 162, 89) },
	MossGarden = { Size = v(2.599, 0.797, 1.636), At = v(-0.024, 0.273, 0.002), Tris = 330, Color = c(163, 146, 105) },
	MossSeat = { Size = v(4.346, 0.986, 3.117), At = v(-0.051, 0.259, 0.255), Tris = 330, Color = c(98, 98, 86) },
	MossTuft = { Size = v(0.648, 0.26, 0.23), At = v(0.011, 0.027, -0.01), Tris = 60, Color = c(133, 167, 92) },
	Pier = { Size = v(6.298, 11.202, 33.832), At = v(0.338, -3.42, -14.547), Tris = 492, Color = c(126, 101, 76) },
	Pillar = { Size = v(1.917, 7.235, 1.758), At = v(0.091, 3.357, -0.044), Tris = 90, Color = c(138, 131, 117) },
	Stub = { Size = v(3.309, 3.753, 1.823), At = v(0.722, 1.51, -0.068), Tris = 90, Color = c(131, 126, 111) },
	TeaTable = { Size = v(36.563, 20.756, 35.77), At = v(0, 9.224, -0.003), Tris = 2300, Color = c(178, 174, 171) },
	Toadstools = { Size = v(0.408, 0.457, 0.332), At = v(0.048, 0.125, 0.019), Tris = 110, Color = c(205, 154, 137) },
	Waystone = { Size = v(60.986, 97.028, 60.529), At = v(-0.073, 42.789, 0.467), Tris = 2154, Color = c(116, 117, 98) },
	Waystone_glow = { Size = v(11.713, 27.516, 5.987), At = v(2.549, 48.742, -6.88), Tris = 340, Color = c(144, 227, 237), Neon = true },
})
