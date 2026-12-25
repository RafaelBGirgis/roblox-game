--!strict
-- Written by art/kit/export.py from art/world/restfolk.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	FieldWall = { Size = v(10.614, 2.92, 1.754), At = v(-0.054, 0.821, -0.019), Tris = 130, Color = c(148, 138, 116) },
	Hind = { Size = v(1.08, 3.457, 4.901), At = v(-0.007, 1.715, -0.571), Tris = 208, Color = c(149, 112, 83) },
	Hood = { Size = v(0.874, 0.86, 0.897), At = v(0.023, 0.07, 0.07), Tris = 35, Color = c(236, 233, 230) },
	HouseSlate = {
		Size = v(16.077, 15.661, 12.348),
		At = v(-0.001, 6.565, -0.226),
		Tris = 613,
		Color = c(125, 122, 118),
		Stone = true,
	},
	HouseSlate_glow = {
		Size = v(9.54, 1.184, 0.08),
		At = v(0, 2.5, -5.05),
		Tris = 48,
		Color = c(255, 180, 94),
		Neon = true,
	},
	HouseTurf = {
		Size = v(14.063, 13.952, 11.945),
		At = v(-0.006, 5.7, -0.127),
		Tris = 464,
		Color = c(124, 121, 91),
		Stone = true,
	},
	HouseTurf_glow = {
		Size = v(8.34, 1.184, 0.08),
		At = v(0, 2.5, -4.75),
		Tris = 48,
		Color = c(255, 180, 94),
		Neon = true,
	},
	KeepersHall = {
		Size = v(23.359, 28.011, 13.333),
		At = v(0.64, 12.594, 0.003),
		Tris = 808,
		Color = c(139, 134, 124),
		Stone = true,
	},
	KeepersHall_glow = {
		Size = v(18.87, 8.7, 11.62),
		At = v(2.535, 6.85, 0),
		Tris = 84,
		Color = c(255, 180, 94),
		Neon = true,
	},
	Rook = { Size = v(3.508, 0.634, 2.471), At = v(0, 0.053, 0.079), Tris = 77, Color = c(56, 58, 67) },
	Stag = { Size = v(1.812, 7.001, 4.757), At = v(0.013, 3.487, -0.499), Tris = 268, Color = c(169, 141, 110) },
})
