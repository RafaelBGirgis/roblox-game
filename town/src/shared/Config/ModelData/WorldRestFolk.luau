--!strict
-- Written by art/kit/export.py from art/world/restfolk.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	Cushion = { Size = v(1.478, 0.66, 1.478), At = v(0, 0.33, 0), Tris = 44, Color = c(235, 233, 238) },
	Duster = { Size = v(1.863, 5.856, 1.477), At = v(0.81, 2.608, -0.059), Tris = 64, Color = c(190, 179, 172) },
	DusterWheel = {
		Size = v(1.694, 11.768, 11.848),
		At = v(-0.004, 0.086, -0.046),
		Tris = 108,
		Color = c(211, 188, 156),
	},
	Hare = { Size = v(2.761, 6.44, 4.559), At = v(0.065, 3.212, 0.181), Tris = 220, Color = c(197, 181, 159) },
	Hood = { Size = v(1, 1.131, 1.095), At = v(0, 0.107, 0.079), Tris = 90, Color = c(235, 232, 235) },
	Horn = { Size = v(1.435, 1.83, 2.018), At = v(0.022, 0.738, -0.203), Tris = 100, Color = c(209, 174, 98) },
	HushBell = { Size = v(2.851, 3.202, 2.925), At = v(0.074, 0.061, 0), Tris = 95, Color = c(235, 185, 118) },
	HushHall = {
		Size = v(6.63, 7.474, 6.208),
		At = v(-0.388, 3.106, -0.225),
		Tris = 389,
		Color = c(165, 157, 127),
		Stone = true,
	},
	HushHouse = {
		Size = v(7.166, 4.362, 7.003),
		At = v(0.035, 1.641, -0.698),
		Tris = 339,
		Color = c(164, 159, 125),
		Stone = true,
	},
	HushQuilt = { Size = v(6.3, 2.677, 6.439), At = v(0, 1.162, -0.077), Tris = 134, Color = c(225, 222, 229) },
	Moon = { Size = v(10.678, 12.889, 3.162), At = v(-1.161, -0, 0), Tris = 64, Color = c(255, 255, 255) },
	Moth = { Size = v(4.63, 1.114, 3.03), At = v(0, 0.575, -0.014), Tris = 68, Color = c(220, 211, 245) },
	Moth_glow = { Size = v(0.572, 0.68, 1.616), At = v(0, 0, 0), Tris = 20, Color = c(226, 214, 255), Neon = true },
	Mouse = { Size = v(2.3, 2.239, 5.02), At = v(0.015, 0.971, 0.391), Tris = 130, Color = c(176, 133, 120) },
	NightLight = {
		Size = v(16.005, 52.913, 12.934),
		At = v(0.063, 24.179, -0.407),
		Tris = 850,
		Color = c(173, 163, 146),
	},
	NightLight_glow = {
		Size = v(4.505, 12.7, 1.728),
		At = v(0.066, 21.75, -3.963),
		Tris = 40,
		Color = c(255, 222, 140),
		Neon = true,
	},
	Petal = { Size = v(1.329, 0.468, 2.223), At = v(0, 0.149, -0.001), Tris = 16, Color = c(255, 255, 255) },
	Star = { Size = v(1.997, 1.899, 0.9), At = v(0, 0.1, 0), Tris = 20, Color = c(255, 255, 255) },
	Vein_glow = {
		Size = v(1.09, 9.122, 9.172),
		At = v(-0.004, -0.037, 0.086),
		Tris = 64,
		Color = c(255, 255, 255),
		Neon = true,
	},
	Washing = { Size = v(9.14, 3.811, 0.456), At = v(0, 1.499, 0.002), Tris = 76, Color = c(198, 182, 195) },
	Wave_glow = { Size = v(10, 0.1, 10), At = v(0, 0.05, 0), Tris = 40, Color = c(255, 255, 255), Neon = true },
	Wren = { Size = v(5.063, 3.149, 4.219), At = v(0, 1.565, -0.14), Tris = 134, Color = c(192, 174, 165) },
})
