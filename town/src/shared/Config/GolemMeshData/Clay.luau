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
	LeftFoot = { On = "LeftFoot", At = v(-0.1926, 0.0292, -0.22), Size = v(1.4155, 0.4783, 2.0356) }, -- 2460 triangles
	LeftHand = { On = "LeftHand", At = v(-0.2569, -0.619, -0.0997), Size = v(1.4457, 1.0447, 1.368) }, -- 2278 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.3565, -0.2494, 0.0325), Size = v(1.4423, 1.5108, 1.4678) }, -- 3734 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.076, -0.1788, -0.0003), Size = v(1.1751, 1.0658, 1.1905) }, -- 2280 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.271, 0.1046, 0.0266), Size = v(1.3782, 1.4973, 1.5792) }, -- 2822 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.0817, -0.2528, 0.2225), Size = v(1.0572, 1.4383, 0.9124) }, -- 1624 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.2399, -0.1582, -0.2601), Size = v(0.9682, 0.7843, 0.8994) }, -- 1024 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.0696, -0.134, -0.2937), Size = v(0.9687, 0.6931, 0.6287) }, -- 1056 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.2402, -0.158, -0.2698), Size = v(0.9683, 0.7841, 0.9193) }, -- 1066 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.0697, -0.1341, -0.3017), Size = v(0.9689, 0.6921, 0.6435) }, -- 1090 triangles
	LidSkull = { On = "Head", At = v(-0, 0.04, 0.3977), Size = v(1.152, 1.0604, 1.0358) }, -- 2288 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.004, -0.4481, 0.0995), Size = v(2.3143, 0.7574, 1.3407) }, -- 2996 triangles
	RightFoot = { On = "RightFoot", At = v(0.1679, 0.0288, -0.2248), Size = v(1.3735, 0.4808, 2.0062) }, -- 2278 triangles
	RightHand = { On = "RightHand", At = v(0.271, -0.6232, -0.1399), Size = v(1.4604, 1.1405, 1.3176) }, -- 2220 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.3305, -0.2635, -0.0074), Size = v(1.4903, 1.4513, 1.4092) }, -- 3762 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.0813, -0.1928, -0.0103), Size = v(1.1849, 1.1101, 1.1553) }, -- 2234 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.2775, 0.1247, 0.0452), Size = v(1.342, 1.4608, 1.6541) }, -- 2862 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.0714, -0.2462, 0.2099), Size = v(1.0542, 1.4871, 0.9544) }, -- 1658 triangles
	UpperTorso = { On = "UpperTorso", At = v(0.007, -0.2322, 0.2997), Size = v(4.8955, 2.7134, 3.3681) }, -- 14000 triangles
})
