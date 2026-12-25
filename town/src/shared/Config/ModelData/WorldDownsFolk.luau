--!strict
-- Written by art/kit/export.py from art/world/downsfolk.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	BreathStreak = {
		Size = v(7.191, 3.807, 40),
		At = v(0.551, 1.033, -2),
		Tris = 84,
		Color = c(255, 253, 242),
		Sheet = true,
	},
	Miller = { Size = v(1.093, 2.573, 0.992), At = v(0.037, 1.264, 0.012), Tris = 175, Color = c(102, 91, 60) },
	Reaper = { Size = v(1.813, 2.573, 2.349), At = v(-0.298, 1.264, -0.666), Tris = 179, Color = c(117, 108, 103) },
	Sheep = { Size = v(1.965, 3.58, 5.03), At = v(0.002, 1.74, -0.266), Tris = 216, Color = c(136, 126, 109) },
	SheepDog = { Size = v(0.871, 2.242, 3.953), At = v(0.025, 1.081, 0.132), Tris = 178, Color = c(138, 131, 118) },
	SheepGrazing = { Size = v(2.05, 3.343, 4.925), At = v(-0.006, 1.621, -0.185), Tris = 215, Color = c(135, 125, 107) },
	Shepherd = { Size = v(1.093, 3.107, 1.371), At = v(0.037, 1.531, -0.177), Tris = 179, Color = c(137, 106, 75) },
	Weaver = { Size = v(1, 2.55, 1.596), At = v(0, 1.275, -0.29), Tris = 175, Color = c(147, 121, 95) },
})
