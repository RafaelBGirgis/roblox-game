--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Crystal golem belong, in body units from the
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
	Head = { On = "Head", At = v(-0.0031, 0.0295, -0.1781), Size = v(2.0352, 1.5385, 2.3433) }, -- 7530 triangles
	LeftFoot = { On = "LeftFoot", At = v(-0.1808, 0.056, -0.2442), Size = v(1.4393, 0.5372, 2.095) }, -- 2778 triangles
	LeftHand = { On = "LeftHand", At = v(-0.2646, -0.66, -0.1078), Size = v(1.5694, 1.1525, 1.3892) }, -- 3126 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.3301, -0.2268, 0.0267), Size = v(1.5224, 1.5983, 1.5) }, -- 3998 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.0904, -0.1862, -0.0075), Size = v(1.2711, 1.2181, 1.3482) }, -- 2806 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.2704, 0.0894, -0.0218), Size = v(1.4991, 1.5876, 1.5814) }, -- 3678 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.0945, -0.2736, 0.2505), Size = v(1.2237, 1.524, 0.9623) }, -- 2076 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.24, -0.1588, -0.2796), Size = v(0.9712, 0.787, 0.9384) }, -- 1332 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.0698, -0.1345, -0.3416), Size = v(0.9701, 0.6936, 0.7242) }, -- 1370 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.2402, -0.1596, -0.3016), Size = v(0.9686, 0.7896, 0.9824) }, -- 1218 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.0698, -0.134, -0.3414), Size = v(0.9705, 0.6928, 0.723) }, -- 1470 triangles
	LidSkull = { On = "Head", At = v(0, 0.0403, 0.4376), Size = v(1.1524, 1.0613, 1.1158) }, -- 2698 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.0334, -0.4361, 0.1045), Size = v(2.3714, 0.8666, 1.4352) }, -- 3756 triangles
	RightFoot = { On = "RightFoot", At = v(0.1841, 0.0528, -0.2398), Size = v(1.4459, 0.526, 2.056) }, -- 2676 triangles
	RightHand = { On = "RightHand", At = v(0.2554, -0.6344, -0.1248), Size = v(1.5521, 1.0581, 1.4246) }, -- 2874 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.3554, -0.2285, 0.0026), Size = v(1.6476, 1.5733, 1.5147) }, -- 4000 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.0696, -0.1913, 0.0244), Size = v(1.2396, 1.1874, 1.2944) }, -- 2694 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.2552, 0.0961, 0.0546), Size = v(1.5254, 1.5546, 1.6854) }, -- 3742 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.034, -0.2389, 0.1866), Size = v(1.1105, 1.5435, 1.0123) }, -- 2006 triangles
	UpperTorso = { On = "UpperTorso", At = v(0.0658, -0.2319, 0.3018), Size = v(4.9826, 2.8317, 3.46) }, -- 13998 triangles
})
