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
	LeftFoot = { On = "LeftFoot", At = v(-0.101, 0.0703, -0.2976), Size = v(1.2278, 0.4467, 1.7742) }, -- 2414 triangles
	LeftHand = { On = "LeftHand", At = v(-0.2971, -0.6462, -0.162), Size = v(1.373, 1.1308, 1.3764) }, -- 2884 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.3158, -0.2527, 0.0404), Size = v(1.3974, 1.5082, 1.3769) }, -- 4000 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.1077, -0.1903, 0.0116), Size = v(1.1897, 1.1858, 1.1799) }, -- 2682 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.2761, 0.0168, 0.0039), Size = v(1.0442, 1.4519, 1.0917) }, -- 2158 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.0798, -0.1271, 0.2301), Size = v(1.0907, 1.2421, 0.9704) }, -- 1830 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.2396, -0.1586, -0.2578), Size = v(0.8548, 0.6716, 0.7848) }, -- 992 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.0701, -0.1338, -0.3226), Size = v(0.8542, 0.5788, 0.5712) }, -- 856 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.2401, -0.1579, -0.2798), Size = v(0.8547, 0.6726, 0.8256) }, -- 1092 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.0695, -0.1342, -0.3531), Size = v(0.8559, 0.5784, 0.6322) }, -- 950 triangles
	LidSkull = { On = "Head", At = v(0.0001, 0.0394, 0.4386), Size = v(1.0388, 0.9471, 1.0032) }, -- 1518 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.0017, -0.4422, 0.1003), Size = v(2.3216, 0.8071, 1.4279) }, -- 3868 triangles
	RightFoot = { On = "RightFoot", At = v(0.1012, 0.0627, -0.3016), Size = v(1.2171, 0.4303, 1.7566) }, -- 2332 triangles
	RightHand = { On = "RightHand", At = v(0.2951, -0.671, -0.1222), Size = v(1.3827, 1.0988, 1.2697) }, -- 2702 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.3193, -0.2266, 0.0119), Size = v(1.3705, 1.5076, 1.3848) }, -- 3860 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.0875, -0.1934, -0.019), Size = v(1.1699, 1.0862, 1.2526) }, -- 2648 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.307, 0.0287, 0.0112), Size = v(1.0698, 1.4579, 1.1075) }, -- 2042 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.0478, -0.1633, 0.2106), Size = v(1.0292, 1.3721, 0.9564) }, -- 2074 triangles
	UpperTorso = { On = "UpperTorso", At = v(0.0099, -0.1825, 0.2858), Size = v(5.7439, 2.8068, 3.3804) }, -- 14000 triangles
})
