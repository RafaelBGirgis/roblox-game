--!strict
-- Written by art/kit/export.py from art/world/trade.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	Cover = { Size = v(2.597, 1.795, 5.261), At = v(0, 2.842, 0), Tris = 320, Color = c(217, 204, 177) },
	Drover = { Size = v(1.067, 2.686, 0.861), At = v(0.008, 1.357, -0.036), Tris = 329, Color = c(114, 90, 68) },
	Guard = { Size = v(1.247, 3.406, 0.864), At = v(-0.084, 1.717, -0.038), Tris = 339, Color = c(118, 103, 95) },
	Ox = { Size = v(1.448, 2.408, 3.932), At = v(-0.004, 1.196, -0.403), Tris = 620, Color = c(136, 102, 77) },
	Pennant = { Size = v(0.07, 1, 2.2), At = v(0, -0.45, 1.1), Tris = 24, Color = c(249, 249, 249) },
	Pole = { Size = v(0.25, 4.49, 0.238), At = v(0, 2.245, 0), Tris = 40, Color = c(137, 106, 47) },
	Raft = { Size = v(5.6, 0.963, 12.8), At = v(0, -0.402, -2), Tris = 252, Color = c(121, 85, 53) },
	Wagon = { Size = v(2.689, 1.226, 9.003), At = v(-0.001, 1.627, -1.816), Tris = 420, Color = c(115, 81, 51) },
	Wheels = { Size = v(3.104, 1.74, 1.736), At = v(0, 0, 0.002), Tris = 420, Color = c(118, 84, 54) },
})
