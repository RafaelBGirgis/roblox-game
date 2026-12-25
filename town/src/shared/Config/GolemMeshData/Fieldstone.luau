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
	LeftFoot = { On = "LeftFoot", At = v(-0.1843, 0.0206, -0.21), Size = v(1.3982, 0.4618, 2.0208) }, -- 2964 triangles
	LeftHand = { On = "LeftHand", At = v(-0.2715, -0.6417, -0.1178), Size = v(1.4417, 1.0438, 1.3683) }, -- 2648 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.3669, -0.2388, 0.0194), Size = v(1.4762, 1.499, 1.4819) }, -- 4000 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.1102, -0.2003, 0.0001), Size = v(1.2047, 1.1036, 1.1996) }, -- 2510 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.2682, 0.1218, 0.0208), Size = v(1.4046, 1.4909, 1.5807) }, -- 3188 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.0708, -0.2345, 0.2146), Size = v(1.0501, 1.4419, 0.9333) }, -- 1846 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.24, -0.158, -0.2686), Size = v(0.968, 0.784, 0.9165) }, -- 1126 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.0698, -0.1333, -0.3095), Size = v(0.9708, 0.6935, 0.6599) }, -- 1142 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.2399, -0.1583, -0.266), Size = v(0.9686, 0.7847, 0.9117) }, -- 1126 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.0709, -0.1339, -0.2986), Size = v(0.9718, 0.6923, 0.6382) }, -- 1162 triangles
	LidSkull = { On = "Head", At = v(0.0001, 0.0401, 0.4012), Size = v(1.153, 1.0602, 1.0428) }, -- 2412 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.0215, -0.4671, 0.0896), Size = v(2.2271, 0.7259, 1.3386) }, -- 3238 triangles
	RightFoot = { On = "RightFoot", At = v(0.1692, 0.0205, -0.2192), Size = v(1.3638, 0.4641, 2.008) }, -- 2690 triangles
	RightHand = { On = "RightHand", At = v(0.2832, -0.645, -0.14), Size = v(1.3877, 1.0274, 1.2941) }, -- 2442 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.343, -0.2508, 0.0097), Size = v(1.5226, 1.486, 1.453) }, -- 4000 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.0771, -0.1919, 0.0099), Size = v(1.1386, 1.104, 1.2081) }, -- 2384 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.2516, 0.1062, 0.0434), Size = v(1.4182, 1.5078, 1.6332) }, -- 3348 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.0521, -0.2508, 0.2015), Size = v(1.0421, 1.4698, 0.9053) }, -- 1816 triangles
	UpperTorso = { On = "UpperTorso", At = v(0.0232, -0.243, 0.313), Size = v(4.9305, 2.6915, 3.3187) }, -- 13998 triangles
})
