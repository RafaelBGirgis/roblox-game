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
	LeftFoot = { On = "LeftFoot", At = v(-0.1141, 0.0861, -0.2541), Size = v(1.2635, 0.4769, 1.7764) }, -- 2022 triangles
	LeftHand = { On = "LeftHand", At = v(-0.2528, -0.6772, -0.1454), Size = v(1.5181, 1.1483, 1.3242) }, -- 3062 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.2951, -0.2298, 0.0269), Size = v(1.3924, 1.5612, 1.4519) }, -- 4000 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.0904, -0.1862, -0.0075), Size = v(1.2711, 1.2181, 1.3482) }, -- 2806 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.3049, 0.0091, 0.0023), Size = v(1.0805, 1.5384, 1.0191) }, -- 1896 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.0945, -0.1635, 0.2505), Size = v(1.2237, 1.3038, 0.9623) }, -- 1920 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.2386, -0.1576, -0.286), Size = v(0.8575, 0.672, 0.8395) }, -- 1194 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.07, -0.134, -0.3637), Size = v(0.8541, 0.5809, 0.6534) }, -- 1032 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.2404, -0.1577, -0.3026), Size = v(0.8553, 0.6731, 0.8757) }, -- 1092 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.0697, -0.1347, -0.364), Size = v(0.8546, 0.5795, 0.6554) }, -- 1128 triangles
	LidSkull = { On = "Head", At = v(-0.0002, 0.0403, 0.4522), Size = v(1.0383, 0.9476, 1.0303) }, -- 1712 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.0334, -0.4361, 0.1045), Size = v(2.3714, 0.8666, 1.4352) }, -- 3756 triangles
	RightFoot = { On = "RightFoot", At = v(0.0875, 0.0819, -0.2884), Size = v(1.2527, 0.4677, 1.81) }, -- 2208 triangles
	RightHand = { On = "RightHand", At = v(0.2528, -0.6563, -0.1472), Size = v(1.5056, 1.0608, 1.3864) }, -- 2704 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.3409, -0.2271, 0.0002), Size = v(1.4461, 1.5328, 1.4497) }, -- 3960 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.0696, -0.1913, 0.0244), Size = v(1.2396, 1.1874, 1.2944) }, -- 2694 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.2742, -0.0055, -0.0018), Size = v(1.1497, 1.4771, 1.0792) }, -- 2156 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.034, -0.17, 0.1869), Size = v(1.1105, 1.4057, 1.0117) }, -- 1884 triangles
	UpperTorso = { On = "UpperTorso", At = v(-0.0043, -0.2062, 0.3034), Size = v(5.7607, 2.883, 3.4569) }, -- 14000 triangles
})
