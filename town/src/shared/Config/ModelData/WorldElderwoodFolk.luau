--!strict
-- Written by art/kit/export.py from art/world/elderwoodfolk.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	Cabin = { Size = v(10.942, 15.358, 14.161), At = v(-0.096, 6.579, -0.12), Tris = 488, Color = c(116, 104, 82) },
	Cabin_glow = {
		Size = v(8.2, 5.268, 9.82),
		At = v(-0, 5.884, -0.76),
		Tris = 84,
		Color = c(255, 198, 107),
		Neon = true,
	},
	Hind = { Size = v(1, 3.332, 3.906), At = v(0, 1.644, -0.59), Tris = 170, Color = c(139, 86, 56) },
	Jay = { Size = v(2.3, 0.487, 1.634), At = v(0, 0.016, 0.137), Tris = 66, Color = c(143, 130, 139), Sheet = true },
	Leaf = { Size = v(0.48, 0.11, 1), At = v(0, 0.035, 0), Tris = 8, Color = c(220, 171, 75), Sheet = true },
	Longhouse = { Size = v(16.924, 14.758, 12.145), At = v(-0.015, 6.279, -0.328), Tris = 498, Color = c(120, 106, 83) },
	Longhouse_glow = {
		Size = v(14.34, 4.96, 8.8),
		At = v(0, 5.63, -0),
		Tris = 60,
		Color = c(255, 198, 107),
		Neon = true,
	},
	Moothall = { Size = v(18.965, 24.322, 21.1), At = v(0.035, 11.061, -0.65), Tris = 680, Color = c(108, 95, 73) },
	Moothall_glow = {
		Size = v(13.2, 14.05, 13.72),
		At = v(-0, 10.575, -1.31),
		Tris = 156,
		Color = c(255, 198, 107),
		Neon = true,
	},
	Stag = { Size = v(2.159, 4.733, 3.888), At = v(-0.002, 2.345, -0.581), Tris = 230, Color = c(170, 136, 103) },
})
