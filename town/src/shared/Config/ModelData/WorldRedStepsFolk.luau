--!strict
-- Written by art/kit/export.py from art/world/redstepsfolk.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	ClayHouse = {
		Size = v(9.844, 8.935, 9.765),
		At = v(-0.017, 2.775, -0.174),
		Tris = 214,
		Color = c(220, 186, 160),
		Stone = true,
	},
	ClayHouse_glow = {
		Size = v(0.905, 1, 0.951),
		At = v(0.048, 7.45, 0),
		Tris = 20,
		Color = c(255, 112, 48),
		Neon = true,
	},
	ClayTall = {
		Size = v(9.793, 10.8, 9.722),
		At = v(-0.029, 3.743, -0.196),
		Tris = 300,
		Color = c(198, 171, 144),
		Stone = true,
	},
	ClayTall_glow = {
		Size = v(0.724, 0.9, 0.761),
		At = v(-0.662, 9.45, 0.7),
		Tris = 20,
		Color = c(255, 112, 48),
		Neon = true,
	},
	ClayTrim = { Size = v(2.446, 3.579, 2.401), At = v(-0.008, 2.409, -3.887), Tris = 80, Color = c(237, 235, 234) },
	CoalBeetle = { Size = v(4.438, 3.262, 7.141), At = v(0, 1.544, -1.927), Tris = 212, Color = c(157, 145, 145) },
	DustWhirl = { Size = v(8.642, 14.392, 8.82), At = v(-0.411, 7.156, -0.158), Tris = 140, Color = c(249, 211, 166) },
	Emberfly = { Size = v(4.226, 1.707, 1.379), At = v(0, 0.473, -0.486), Tris = 44, Color = c(231, 216, 190) },
	Emberfly_glow = { Size = v(1.4, 1.212, 2), At = v(0, 0, 0.5), Tris = 24, Color = c(255, 160, 64), Neon = true },
	FifthStep = {
		Size = v(27.201, 59.483, 26.805),
		At = v(-0.169, 26.505, -0.067),
		Tris = 734,
		Color = c(217, 187, 158),
		Stone = true,
	},
	FifthStep_glow = {
		Size = v(11.993, 43.3, 14.037),
		At = v(0.87, 35.15, -1.916),
		Tris = 152,
		Color = c(255, 190, 99),
		Neon = true,
	},
	HeadScarf = { Size = v(0.827, 0.999, 1.049), At = v(-0.002, -0.059, 0.054), Tris = 48, Color = c(238, 235, 230) },
	Square = { Size = v(34.8, 2.42, 34.8), At = v(0, -0.79, 0), Tris = 112, Color = c(228, 155, 100), Stone = true },
	SteamJet = { Size = v(9.836, 10.599, 9.724), At = v(-0.059, 5.044, -0.256), Tris = 84, Color = c(249, 242, 234) },
	SteamPipe = { Size = v(14.133, 24.193, 14.061), At = v(0.044, 7.898, -0.143), Tris = 124, Color = c(209, 161, 90) },
	StepBegun = {
		Size = v(27.314, 32.757, 27.184),
		At = v(-0.041, 13.127, -0.174),
		Tris = 364,
		Color = c(211, 169, 133),
		Stone = true,
	},
	SunHat = { Size = v(1.483, 0.592, 1.521), At = v(0.039, 0.326, 0), Tris = 74, Color = c(229, 172, 114) },
	SunLizard = { Size = v(4.38, 2.77, 8.904), At = v(-0.002, 1.265, 0.499), Tris = 246, Color = c(161, 170, 138) },
	Sunkite = { Size = v(19, 3.484, 9.604), At = v(0, 0.758, 0.299), Tris = 194, Color = c(219, 170, 143) },
})
