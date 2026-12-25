--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Ember golem belong, in body units from the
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
	Head = { On = "Head", At = v(-0.0211, 0.0292, -0.2021), Size = v(1.9648, 1.4632, 2.2972) }, -- 7890 triangles
	LeftFoot = { On = "LeftFoot", At = v(-0.1919, 0.0417, -0.2286), Size = v(1.4168, 0.5041, 2.0323) }, -- 3336 triangles
	LeftHand = { On = "LeftHand", At = v(-0.3062, -0.628, -0.128), Size = v(1.4208, 1.1289, 1.401) }, -- 2968 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.3473, -0.2513, 0.0299), Size = v(1.5108, 1.5562, 1.4566) }, -- 4000 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.1077, -0.1903, 0.0116), Size = v(1.1897, 1.1858, 1.1799) }, -- 2682 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.2822, 0.1022, 0.0319), Size = v(1.4163, 1.522, 1.625) }, -- 3502 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.0818, -0.2595, 0.2303), Size = v(1.0867, 1.5069, 0.9707) }, -- 2010 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.2403, -0.1579, -0.2717), Size = v(0.9686, 0.7846, 0.9227) }, -- 1232 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.0704, -0.1327, -0.2989), Size = v(0.9688, 0.6948, 0.6381) }, -- 1132 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.2393, -0.1592, -0.2777), Size = v(0.9686, 0.7865, 0.9346) }, -- 1278 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.0695, -0.134, -0.3266), Size = v(0.9714, 0.6921, 0.6944) }, -- 1280 triangles
	LidSkull = { On = "Head", At = v(-0.0001, 0.04, 0.4203), Size = v(1.1528, 1.061, 1.0811) }, -- 2504 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.0017, -0.4422, 0.1003), Size = v(2.3216, 0.8071, 1.4279) }, -- 3868 triangles
	RightFoot = { On = "RightFoot", At = v(0.1767, 0.0329, -0.2209), Size = v(1.3936, 0.4901, 2.042) }, -- 3080 triangles
	RightHand = { On = "RightHand", At = v(0.2997, -0.642, -0.0944), Size = v(1.4425, 1.0929, 1.3234) }, -- 2872 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.357, -0.2243, 0.008), Size = v(1.507, 1.5458, 1.4655) }, -- 3998 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.0875, -0.1934, -0.019), Size = v(1.1699, 1.0862, 1.2526) }, -- 2648 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.2817, 0.1088, 0.0386), Size = v(1.414, 1.538, 1.6831) }, -- 3642 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.0454, -0.2209, 0.2106), Size = v(1.034, 1.4872, 0.9564) }, -- 2248 triangles
	UpperTorso = { On = "UpperTorso", At = v(-0.0125, -0.209, 0.2851), Size = v(4.9908, 2.7537, 3.3716) }, -- 13998 triangles
})
