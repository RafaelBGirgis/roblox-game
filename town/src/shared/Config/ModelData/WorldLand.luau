--!strict
-- Written by art/kit/export.py from art/world/land.py; Shared/Models reads it.
local v, c = Vector3.new, Color3.fromRGB

return table.freeze({
	BankLip = { Size = v(16.892, 4.399, 8.064), At = v(-0.282, 0.936, -0.576), Tris = 280, Color = c(122, 143, 68) },
	CliffBand = { Size = v(49.952, 11.5, 15.883), At = v(0.027, 4.475, 0.279), Tris = 400, Color = c(155, 164, 125) },
	CliffProw = { Size = v(27.502, 28.299, 15.871), At = v(-0.861, 12.462, -0.254), Tris = 480, Color = c(156, 160, 128) },
	CliffSteps = { Size = v(38.345, 20.5, 20.683), At = v(0.011, 8.751, -0.037), Tris = 480, Color = c(158, 162, 130) },
	CliffTeeth = { Size = v(32.553, 19.752, 14.407), At = v(-0.153, 8.495, -1.33), Tris = 460, Color = c(156, 159, 128) },
	CliffWall = { Size = v(39.686, 20.624, 18.516), At = v(-0.825, 8.323, -0.094), Tris = 500, Color = c(158, 163, 130) },
	CoralWall = { Size = v(30.193, 16.708, 13.983), At = v(-0.712, 7.237, -0.305), Tris = 420, Color = c(210, 187, 174) },
	Crest = { Size = v(19.225, 8.84, 13.318), At = v(0.264, 2.058, -0.396), Tris = 300, Color = c(157, 168, 124) },
	FrostProw = { Size = v(26.827, 28.365, 16.986), At = v(-0.872, 13.109, -0.426), Tris = 468, Color = c(119, 126, 136) },
	FrostTeeth = { Size = v(34.07, 20.052, 13.839), At = v(-0.167, 9.228, -1.18), Tris = 440, Color = c(125, 131, 140) },
	FrostWall = { Size = v(40.067, 19.784, 17.879), At = v(-0.133, 8.65, -0.556), Tris = 480, Color = c(134, 140, 150) },
	Ledge = { Size = v(19.861, 7.675, 12.115), At = v(-0.074, 0.392, -0.45), Tris = 300, Color = c(156, 164, 125) },
	RedBand = { Size = v(49.611, 11.413, 15.656), At = v(0.496, 4.074, -0.133), Tris = 380, Color = c(173, 120, 88) },
	RedSteps = { Size = v(39.422, 19.902, 22.426), At = v(0.073, 8.185, 0.175), Tris = 470, Color = c(181, 130, 97) },
	RedWall = { Size = v(40.375, 19.644, 18.752), At = v(-0.597, 8.401, -0.434), Tris = 480, Color = c(183, 131, 96) },
	RiverStones = { Size = v(12.594, 2.533, 7.481), At = v(1.048, 0.677, 0.741), Tris = 230, Color = c(153, 149, 134) },
	StepStone = { Size = v(7.405, 16.352, 6.618), At = v(-0.002, -6.962, 0.009), Tris = 150, Color = c(136, 131, 114) },
})
