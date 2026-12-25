--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Fieldstone golem belong, in body units from the
-- middle of the R15 part that carries them. server/Sculpture makes the meshes, by the same names.
local v = Vector3.new

return table.freeze({
	DoorLeft1 = { On = "UpperTorso", At = v(-0.6535, -0.786, -1.1161), Size = v(0.5927, 0.6656, 0.2722) }, -- 284 triangles
	DoorLeft2 = { On = "UpperTorso", At = v(-0.7651, 0.2674, -1.074), Size = v(0.3443, 0.4693, 0.1637) }, -- 260 triangles
	DoorLeft3 = { On = "UpperTorso", At = v(-0.3992, 0.527, -1.1059), Size = v(0.8129, 0.5095, 0.2757) }, -- 310 triangles
	DoorLeft4 = { On = "UpperTorso", At = v(-0.2219, -0.0411, -1.1469), Size = v(0.4838, 0.8928, 0.3329) }, -- 348 triangles
	DoorLeft5 = { On = "UpperTorso", At = v(-0.6965, -0.2343, -1.1165), Size = v(0.4808, 0.4391, 0.2478) }, -- 260 triangles
	DoorLeft6 = { On = "UpperTorso", At = v(-0.2308, -0.8092, -1.1419), Size = v(0.5857, 0.6655, 0.3476) }, -- 334 triangles
	DoorLeft7 = { On = "UpperTorso", At = v(-0.5628, 0.0266, -1.1187), Size = v(0.4145, 0.5369, 0.2764) }, -- 260 triangles
	DoorRight1 = { On = "UpperTorso", At = v(0.6594, -0.7792, -1.1173), Size = v(0.605, 0.6789, 0.2985) }, -- 294 triangles
	DoorRight2 = { On = "UpperTorso", At = v(0.7329, 0.2648, -1.0873), Size = v(0.433, 0.4979, 0.2147) }, -- 260 triangles
	DoorRight3 = { On = "UpperTorso", At = v(0.3716, 0.5081, -1.1097), Size = v(0.7184, 0.4988, 0.2353) }, -- 260 triangles
	DoorRight4 = { On = "UpperTorso", At = v(0.188, -0.1054, -1.1489), Size = v(0.6096, 0.9388, 0.3614) }, -- 436 triangles
	DoorRight5 = { On = "UpperTorso", At = v(0.7144, -0.2317, -1.114), Size = v(0.4702, 0.4705, 0.2675) }, -- 260 triangles
	DoorRight6 = { On = "UpperTorso", At = v(0.2937, -0.8439, -1.1342), Size = v(0.5289, 0.548, 0.2839) }, -- 260 triangles
	DoorRight7 = { On = "UpperTorso", At = v(0.5142, -0.0632, -1.1257), Size = v(0.4717, 0.623, 0.3156) }, -- 260 triangles
	Head = { On = "Head", At = v(-0.0192, 0.0039, -0.2093), Size = v(1.8746, 1.4263, 2.2942) }, -- 7128 triangles
	LeftFoot = { On = "LeftFoot", At = v(-0.1051, 0.0495, -0.2825), Size = v(1.2092, 0.4016, 1.7083) }, -- 2074 triangles
	LeftHand = { On = "LeftHand", At = v(-0.2694, -0.6659, -0.1442), Size = v(1.3817, 1.0648, 1.3308) }, -- 2496 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.3231, -0.2357, 0.0298), Size = v(1.325, 1.458, 1.4117) }, -- 3776 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.1102, -0.2003, 0.0001), Size = v(1.2047, 1.1036, 1.1996) }, -- 2510 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.275, 0.0432, -0.0028), Size = v(1.0549, 1.4134, 0.9869) }, -- 1846 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.0708, -0.1208, 0.2128), Size = v(1.0501, 1.2154, 0.9371) }, -- 1700 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.2403, -0.1576, -0.2731), Size = v(0.8545, 0.6731, 0.812) }, -- 1014 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.0699, -0.1347, -0.3336), Size = v(0.8542, 0.5794, 0.5932) }, -- 872 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.2399, -0.158, -0.2539), Size = v(0.8542, 0.6702, 0.777) }, -- 988 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.0699, -0.134, -0.3236), Size = v(0.8543, 0.5782, 0.5747) }, -- 854 triangles
	LidSkull = { On = "Head", At = v(-0.0004, 0.0407, 0.4233), Size = v(1.0387, 0.9477, 0.9725) }, -- 1456 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.0215, -0.4671, 0.0896), Size = v(2.2271, 0.7259, 1.3386) }, -- 3238 triangles
	RightFoot = { On = "RightFoot", At = v(0.0861, 0.0505, -0.2867), Size = v(1.1616, 0.402, 1.6687) }, -- 2000 triangles
	RightHand = { On = "RightHand", At = v(0.2725, -0.6631, -0.1669), Size = v(1.3386, 1.0529, 1.2506) }, -- 2330 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.3216, -0.2547, 0.0148), Size = v(1.3152, 1.452, 1.379) }, -- 3704 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.0771, -0.1919, 0.0099), Size = v(1.1386, 1.104, 1.2081) }, -- 2384 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.3023, 0.0126, -0.002), Size = v(1.0498, 1.4065, 1.0661) }, -- 1808 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.0521, -0.1936, 0.1991), Size = v(1.0421, 1.3553, 0.9102) }, -- 1692 triangles
	UpperTorso = { On = "UpperTorso", At = v(0.013, -0.2056, 0.313), Size = v(5.6596, 2.7637, 3.3187) }, -- 13998 triangles
})
