--!strict
-- Written by art/kit/export.py from art/world/realm.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	Flag = { Size = v(0.12, 3.1, 4.6), At = v(0, 7.45, 2.3), Tris = 24, Color = c(254, 254, 254) },
	FlagPole = { Size = v(0.266, 9, 0.253), At = v(0, 4.5, -0.013), Tris = 20, Color = c(89, 60, 39) },
	Gate = { Size = v(25.291, 21.243, 15.722), At = v(0.033, 6.953, -2.789), Tris = 600, Color = c(165, 154, 121) },
	Gate_glow = { Size = v(16.184, 1.1, 0.936), At = v(0, 9, -4.8), Tris = 40, Color = c(255, 180, 78), Neon = true },
	Hall = { Size = v(17.197, 34.72, 23.972), At = v(0, 13.69, -0), Tris = 600, Color = c(167, 156, 122) },
	Hall_glow = { Size = v(15.5, 5.1, 19.5), At = v(0, 12.65, -1.6), Tris = 484, Color = c(255, 207, 122), Neon = true },
	House = { Size = v(8.417, 11.3, 9.616), At = v(0, 4.65, 0.003), Tris = 600, Color = c(112, 94, 73) },
	House_glow = { Size = v(4.5, 1.1, 0.25), At = v(0, 2.53, -4.08), Tris = 88, Color = c(255, 217, 138), Neon = true },
	Keep = { Size = v(17.236, 57.511, 17.476), At = v(-0.396, 24.232, -0.717), Tris = 600, Color = c(165, 153, 122) },
	Keep_glow = {
		Size = v(12.617, 1.7, 12.617),
		At = v(0, 24.48, 0),
		Tris = 176,
		Color = c(255, 207, 122),
		Neon = true,
	},
	SlateHouse = { Size = v(9.53, 13.8, 12.008), At = v(0, 5.9, 0.002), Tris = 600, Color = c(109, 91, 73) },
	SlateHouse_glow = {
		Size = v(5.1, 1.1, 0.25),
		At = v(0, 3.52, -5.08),
		Tris = 88,
		Color = c(255, 217, 138),
		Neon = true,
	},
	SmallHouse = { Size = v(7.625, 10.28, 8.416), At = v(0, 4.14, 0.003), Tris = 600, Color = c(112, 94, 73) },
	SmallHouse_glow = {
		Size = v(4.14, 1.1, 0.25),
		At = v(0, 2.2, -3.58),
		Tris = 88,
		Color = c(255, 217, 138),
		Neon = true,
	},
	TallTower = { Size = v(13.123, 41.545, 13.503), At = v(-0.128, 16.245, 0), Tris = 600, Color = c(162, 151, 118) },
	TallTower_glow = {
		Size = v(9.268, 1.7, 9.268),
		At = v(0, 16.32, 0),
		Tris = 176,
		Color = c(255, 207, 122),
		Neon = true,
	},
	Tower = { Size = v(11.213, 32.324, 12.062), At = v(0, 11.859, 0), Tris = 600, Color = c(163, 151, 120) },
	Tower_glow = { Size = v(8.524, 1.7, 8.524), At = v(0, 11.56, 0), Tris = 176, Color = c(255, 207, 122), Neon = true },
	Wall = { Size = v(11.019, 16.444, 3.458), At = v(0.111, 4.065, -0.028), Tris = 599, Color = c(170, 158, 125) },
})
