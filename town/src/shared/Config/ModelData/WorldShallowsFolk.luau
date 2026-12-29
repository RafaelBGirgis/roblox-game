--!strict
-- Written by art/kit/export.py from art/world/shallowsfolk.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	Boat = { Size = v(5.441, 5.201, 15.935), At = v(0, 2.632, 0), Tris = 222, Color = c(102, 85, 67), Sheet = true },
	Creels = { Size = v(5.85, 1.5, 3.555), At = v(-0.125, 0.65, -0.851), Tris = 177, Color = c(161, 135, 93) },
	FishRack = { Size = v(10.4, 5.539, 3.775), At = v(0, 2.3, 0), Tris = 156, Color = c(171, 163, 145) },
	Gull = { Size = v(9.2, 1.257, 4.495), At = v(0, 0.221, 0.052), Tris = 85, Color = c(203, 190, 174), Sheet = true },
	GullSits = { Size = v(1.2, 1.945, 3.099), At = v(0, 0.972, 0.153), Tris = 95, Color = c(204, 185, 163) },
	House = { Size = v(15.834, 14.382, 13.993), At = v(0, 6.109, -0.018), Tris = 659, Color = c(126, 112, 88) },
	House_glow = {
		Size = v(13.74, 5.466, 5.743),
		At = v(-0, 5.353, -1.998),
		Tris = 10,
		Color = c(255, 196, 106),
		Neon = true,
	},
	LongHouse = { Size = v(22.388, 17.741, 14.767), At = v(0, 7.785, -0.018), Tris = 676, Color = c(126, 111, 87) },
	LongHouse_glow = {
		Size = v(16.74, 5.682, 5.762),
		At = v(-0, 5.661, -2.289),
		Tris = 10,
		Color = c(255, 196, 106),
		Neon = true,
	},
	Mast = { Size = v(10.066, 12.406, 14.877), At = v(-0.1, 6.799, -0.001), Tris = 118, Color = c(164, 142, 108) },
	NetRack = { Size = v(28.006, 11.01, 3.662), At = v(0, 4.699, -1.556), Tris = 108, Color = c(158, 144, 122) },
	Seal = { Size = v(3, 1.976, 5.836), At = v(0, 0.822, 0.104), Tris = 203, Color = c(102, 99, 92) },
	Shed = {
		Size = v(13.609, 10.545, 12.964),
		At = v(-0.096, 3.931, 0),
		Tris = 258,
		Color = c(117, 98, 68),
		Sheet = true,
	},
})
