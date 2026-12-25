--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Clay golem belong, in body units from the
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
	Head = { On = "Head", At = v(0.0065, 0.0341, -0.221), Size = v(1.859, 1.4306, 2.2688) }, -- 6340 triangles
	LeftFoot = { On = "LeftFoot", At = v(-0.0911, 0.0596, -0.2964), Size = v(1.1901, 0.4215, 1.7149) }, -- 1774 triangles
	LeftHand = { On = "LeftHand", At = v(-0.2503, -0.6402, -0.1274), Size = v(1.3976, 1.0463, 1.3291) }, -- 2194 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.3169, -0.2489, 0.0354), Size = v(1.3024, 1.4695, 1.3953) }, -- 3332 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.076, -0.1788, -0.0003), Size = v(1.1751, 1.0658, 1.1905) }, -- 2280 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.2929, 0.0353, 0.0303), Size = v(1.0484, 1.3516, 1.0113) }, -- 1596 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.0825, -0.138, 0.2225), Size = v(1.0555, 1.2087, 0.9124) }, -- 1524 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.2399, -0.158, -0.2608), Size = v(0.8541, 0.6701, 0.7901) }, -- 918 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.07, -0.1347, -0.314), Size = v(0.8541, 0.5795, 0.5544) }, -- 804 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.24, -0.158, -0.2761), Size = v(0.854, 0.6702, 0.8189) }, -- 940 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.07, -0.134, -0.326), Size = v(0.854, 0.578, 0.5794) }, -- 832 triangles
	LidSkull = { On = "Head", At = v(-0, 0.04, 0.4142), Size = v(1.0381, 0.9462, 0.9543) }, -- 1352 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.004, -0.4481, 0.0995), Size = v(2.3143, 0.7574, 1.3407) }, -- 2996 triangles
	RightFoot = { On = "RightFoot", At = v(0.0887, 0.0581, -0.3262), Size = v(1.183, 0.4213, 1.6796) }, -- 1698 triangles
	RightHand = { On = "RightHand", At = v(0.2684, -0.6496, -0.1664), Size = v(1.4109, 1.1458, 1.2756) }, -- 2172 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.2881, -0.2637, -0.0121), Size = v(1.3404, 1.4109, 1.3471) }, -- 3348 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.0813, -0.1928, -0.0103), Size = v(1.1849, 1.1101, 1.1553) }, -- 2234 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.2957, 0.0396, -0.0002), Size = v(1.0408, 1.3842, 1.0357) }, -- 1612 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.0714, -0.1784, 0.2099), Size = v(1.0542, 1.3513, 0.9544) }, -- 1572 triangles
	UpperTorso = { On = "UpperTorso", At = v(-0.0036, -0.2151, 0.3013), Size = v(5.7212, 2.7528, 3.3651) }, -- 14000 triangles
})
