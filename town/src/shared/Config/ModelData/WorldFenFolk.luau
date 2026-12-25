--!strict
-- Written by art/kit/export.py from art/world/fenfolk.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	Heron = { Size = v(1.32, 6.16, 4.334), At = v(0, 2.472, -0.434), Tris = 240, Color = c(141, 135, 123) },
	HeronFlying = { Size = v(9.206, 1.498, 7.407), At = v(0, 0.41, 0.501), Tris = 124, Color = c(124, 131, 133) },
	Hood = { Size = v(1.179, 1.12, 1.209), At = v(0.031, -0.06, 0.08), Tris = 76, Color = c(212, 196, 184) },
	Hut = { Size = v(14.532, 20.767, 13.42), At = v(-0.03, 2.367, -0.943), Tris = 642, Color = c(93, 77, 56) },
	HutLong = { Size = v(18.537, 21.315, 13.943), At = v(0.029, 2.643, -0.978), Tris = 642, Color = c(92, 76, 56) },
	HutLong_glow = {
		Size = v(14.9, 1.65, 6.793),
		At = v(0, 2.925, -0.884),
		Tris = 48,
		Color = c(255, 159, 66),
		Neon = true,
	},
	HutSmall = { Size = v(11.581, 19.466, 12.346), At = v(0.038, 1.717, -0.886), Tris = 642, Color = c(92, 76, 56) },
	HutSmall_glow = {
		Size = v(7.9, 1.65, 5.705),
		At = v(0, 2.925, -0.677),
		Tris = 48,
		Color = c(255, 159, 66),
		Neon = true,
	},
	Hut_glow = { Size = v(10.9, 1.65, 6.43), At = v(0, 2.925, -0.815), Tris = 48, Color = c(255, 159, 66), Neon = true },
	Nets = { Size = v(9.303, 7.609, 2.517), At = v(0.052, 0.8, -0.305), Tris = 140, Color = c(103, 87, 63) },
	RainHouse = { Size = v(13, 33.905, 13), At = v(0, 8.926, 0), Tris = 590, Color = c(97, 82, 59) },
	RainHouse_glow = {
		Size = v(8.8, 1.7, 5.15),
		At = v(0, 3.6, -1.825),
		Tris = 48,
		Color = c(255, 159, 66),
		Neon = true,
	},
	Teal = { Size = v(0.92, 1.418, 2.683), At = v(0, 0.511, -0.168), Tris = 104, Color = c(106, 91, 78) },
})
