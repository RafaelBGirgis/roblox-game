--!strict
-- Written by art/kit/export.py from art/world/frostcrownfolk.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	Fence = { Size = v(6.206, 2.816, 0.563), At = v(0, 1.1, 0), Tris = 48, Color = c(135, 120, 113) },
	Hall = { Size = v(19.253, 28.6, 26.4), At = v(-0.098, 13.1, -0.4), Tris = 433, Color = c(114, 107, 103) },
	Hall_glow = {
		Size = v(13.9, 21.3, 18.3),
		At = v(-0, 12.55, -2.45),
		Tris = 108,
		Color = c(255, 190, 106),
		Neon = true,
	},
	Ibex = { Size = v(1.765, 7.736, 6.781), At = v(-0.013, 3.825, -1.105), Tris = 216, Color = c(108, 92, 75) },
	IbexGrazing = { Size = v(1.757, 4.636, 6.766), At = v(-0.009, 2.268, -1.097), Tris = 179, Color = c(107, 90, 73) },
	Miner = { Size = v(1.08, 2.675, 1.579), At = v(0, 1.262, -0.322), Tris = 116, Color = c(97, 92, 92) },
	Porter = { Size = v(1.08, 2.555, 1.631), At = v(0, 1.202, 0.174), Tris = 112, Color = c(131, 88, 60) },
	SnowHare = { Size = v(2.029, 4.423, 3.604), At = v(0.006, 2.215, 0.09), Tris = 144, Color = c(179, 182, 185) },
	Snowflake = { Size = v(10.75, 4.5, 7.634), At = v(0.06, -0.04, -0.458), Tris = 50, Color = c(231, 239, 247) },
	Woman = { Size = v(1.08, 2.555, 1.109), At = v(0, 1.202, -0.087), Tris = 94, Color = c(111, 92, 67) },
	Woodpile = { Size = v(4.926, 4.466, 2.892), At = v(0.137, 2.267, 0), Tris = 140, Color = c(136, 110, 88) },
})
