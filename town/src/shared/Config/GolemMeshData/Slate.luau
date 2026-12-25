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
	LeftFoot = { On = "LeftFoot", At = v(-0.1041, 0.0572, -0.3048), Size = v(1.2204, 0.4231, 1.7645) }, -- 2136 triangles
	LeftHand = { On = "LeftHand", At = v(-0.2492, -0.653, -0.1629), Size = v(1.4187, 1.1656, 1.3792) }, -- 2730 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.3335, -0.2319, 0.0222), Size = v(1.4174, 1.4762, 1.451) }, -- 3998 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.0864, -0.1757, 0.0085), Size = v(1.2113, 1.0967, 1.2459) }, -- 2560 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.2856, 0.031, -0.0355), Size = v(1.095, 1.4815, 1.0569) }, -- 1972 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.1086, -0.1274, 0.1972), Size = v(1.1429, 1.2408, 0.9959) }, -- 1938 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.24, -0.1581, -0.2773), Size = v(0.854, 0.6718, 0.8237) }, -- 1072 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.0696, -0.1348, -0.3364), Size = v(0.8549, 0.5801, 0.5986) }, -- 902 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.2387, -0.1578, -0.2685), Size = v(0.8566, 0.6703, 0.8067) }, -- 1056 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.07, -0.1348, -0.3415), Size = v(0.8556, 0.5801, 0.6105) }, -- 912 triangles
	LidSkull = { On = "Head", At = v(-0.0012, 0.0402, 0.4509), Size = v(1.0411, 0.9464, 1.0278) }, -- 1540 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.026, -0.4683, 0.1102), Size = v(2.2821, 0.7627, 1.3963) }, -- 3456 triangles
	RightFoot = { On = "RightFoot", At = v(0.0867, 0.0484, -0.2892), Size = v(1.1878, 0.3995, 1.7464) }, -- 1882 triangles
	RightHand = { On = "RightHand", At = v(0.278, -0.6658, -0.1297), Size = v(1.4254, 1.1004, 1.2983) }, -- 2730 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.3034, -0.2205, 0.0129), Size = v(1.4054, 1.4832, 1.3676) }, -- 3946 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.0963, -0.1825, -0.0288), Size = v(1.2368, 1.1097, 1.1948) }, -- 2746 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.3023, 0.0545, 0.0054), Size = v(1.0625, 1.4097, 1.0572) }, -- 2124 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.0699, -0.1776, 0.2174), Size = v(1.0857, 1.3365, 0.9729) }, -- 1934 triangles
	UpperTorso = { On = "UpperTorso", At = v(-0.0041, -0.1668, 0.3215), Size = v(5.7043, 2.7695, 3.4059) }, -- 14000 triangles
})
