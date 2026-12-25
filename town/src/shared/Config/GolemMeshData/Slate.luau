--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Slate golem belong, in body units from the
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
	Head = { On = "Head", At = v(0.0182, 0.0183, -0.1992), Size = v(1.9215, 1.472, 2.3597) }, -- 7524 triangles
	LeftFoot = { On = "LeftFoot", At = v(-0.178, 0.0284, -0.2229), Size = v(1.3872, 0.4807, 2.0534) }, -- 2980 triangles
	LeftHand = { On = "LeftHand", At = v(-0.2556, -0.6334, -0.117), Size = v(1.4701, 1.1647, 1.4004) }, -- 2852 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.3506, -0.2417, 0.0177), Size = v(1.5294, 1.5006, 1.5244) }, -- 4000 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.0864, -0.1757, 0.0085), Size = v(1.2113, 1.0967, 1.2459) }, -- 2560 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.2789, 0.0976, 0.0195), Size = v(1.4034, 1.5206, 1.6128) }, -- 3532 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.1086, -0.2458, 0.1972), Size = v(1.1429, 1.4767, 0.9959) }, -- 2182 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.2401, -0.1582, -0.2808), Size = v(0.9705, 0.7845, 0.9408) }, -- 1246 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.0691, -0.1354, -0.3114), Size = v(0.9705, 0.6948, 0.6651) }, -- 1256 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.24, -0.1596, -0.2875), Size = v(0.9728, 0.7885, 0.9544) }, -- 1272 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.0712, -0.1328, -0.3172), Size = v(0.9738, 0.6953, 0.6784) }, -- 1238 triangles
	LidSkull = { On = "Head", At = v(0.0005, 0.0401, 0.43), Size = v(1.1533, 1.0601, 1.1006) }, -- 2514 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.026, -0.4683, 0.1102), Size = v(2.2821, 0.7627, 1.3963) }, -- 3456 triangles
	RightFoot = { On = "RightFoot", At = v(0.1898, 0.018, -0.2347), Size = v(1.4288, 0.4604, 2.0488) }, -- 2778 triangles
	RightHand = { On = "RightHand", At = v(0.282, -0.644, -0.1027), Size = v(1.4775, 1.0992, 1.3429) }, -- 2888 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.324, -0.2242, 0.0106), Size = v(1.5552, 1.524, 1.4395) }, -- 4000 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.0963, -0.1825, -0.0288), Size = v(1.2368, 1.1097, 1.1948) }, -- 2746 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.2916, 0.1133, 0.0327), Size = v(1.4379, 1.4494, 1.5902) }, -- 3470 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.0699, -0.2463, 0.2174), Size = v(1.0857, 1.4739, 0.9729) }, -- 2090 triangles
	UpperTorso = { On = "UpperTorso", At = v(0.0269, -0.2106, 0.3215), Size = v(4.9836, 2.6818, 3.4059) }, -- 13998 triangles
})
