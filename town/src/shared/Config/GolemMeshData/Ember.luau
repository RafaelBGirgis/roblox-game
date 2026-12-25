--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Ember golem belong, in body units from the
-- middle of the R15 part that carries them. server/Sculpture makes the meshes, by the same names.
local v = Vector3.new

return table.freeze({
	DoorLeft1 = { On = "UpperTorso", At = v(-0.244, 0.6506, -1.1012), Size = v(0.7149, 0.5685, 0.2424) }, -- 260 triangles
	DoorLeft10 = { On = "UpperTorso", At = v(-0.2073, -0.6661, -1.1421), Size = v(0.4812, 0.474, 0.3237) }, -- 260 triangles
	DoorLeft2 = { On = "UpperTorso", At = v(-0.6611, 0.3962, -1.1092), Size = v(0.5738, 0.633, 0.2343) }, -- 260 triangles
	DoorLeft3 = { On = "UpperTorso", At = v(-0.8186, 0.0349, -1.1157), Size = v(0.6382, 0.6923, 0.2957) }, -- 302 triangles
	DoorLeft4 = { On = "UpperTorso", At = v(-0.7529, -0.4578, -1.1191), Size = v(0.6653, 0.5226, 0.2781) }, -- 284 triangles
	DoorLeft5 = { On = "UpperTorso", At = v(-0.7061, -0.9277, -1.1034), Size = v(0.5469, 0.5148, 0.2227) }, -- 260 triangles
	DoorLeft6 = { On = "UpperTorso", At = v(-0.2278, -0.9473, -1.1178), Size = v(0.6373, 0.6308, 0.3003) }, -- 278 triangles
	DoorLeft7 = { On = "UpperTorso", At = v(-0.1853, 0.2212, -1.1343), Size = v(0.4265, 0.4754, 0.3078) }, -- 260 triangles
	DoorLeft8 = { On = "UpperTorso", At = v(-0.2671, -0.0376, -1.144), Size = v(0.5416, 0.4127, 0.3031) }, -- 260 triangles
	DoorLeft9 = { On = "UpperTorso", At = v(-0.3393, -0.361, -1.1461), Size = v(0.5034, 0.4551, 0.356) }, -- 260 triangles
	DoorRight1 = { On = "UpperTorso", At = v(0.3654, 0.6421, -1.1006), Size = v(0.7026, 0.6084, 0.2651) }, -- 262 triangles
	DoorRight10 = { On = "UpperTorso", At = v(0.1645, -0.5, -1.1477), Size = v(0.6216, 0.609, 0.359) }, -- 292 triangles
	DoorRight2 = { On = "UpperTorso", At = v(0.6349, 0.4666, -1.1032), Size = v(0.5815, 0.5267, 0.2463) }, -- 260 triangles
	DoorRight3 = { On = "UpperTorso", At = v(0.7386, 0.1118, -1.1056), Size = v(0.619, 0.5002, 0.2276) }, -- 260 triangles
	DoorRight4 = { On = "UpperTorso", At = v(0.7534, -0.3657, -1.1245), Size = v(0.5995, 0.6057, 0.313) }, -- 302 triangles
	DoorRight5 = { On = "UpperTorso", At = v(0.7285, -0.8955, -1.1136), Size = v(0.5928, 0.7528, 0.2671) }, -- 292 triangles
	DoorRight6 = { On = "UpperTorso", At = v(0.2446, -0.9978, -1.1297), Size = v(0.6956, 0.5576, 0.2754) }, -- 284 triangles
	DoorRight7 = { On = "UpperTorso", At = v(0.1658, 0.1868, -1.1361), Size = v(0.493, 0.6094, 0.3359) }, -- 260 triangles
	DoorRight8 = { On = "UpperTorso", At = v(0.3532, 0.0456, -1.1389), Size = v(0.4852, 0.4318, 0.3177) }, -- 260 triangles
	DoorRight9 = { On = "UpperTorso", At = v(0.254, -0.3577, -1.1465), Size = v(0.4899, 0.5257, 0.3093) }, -- 260 triangles
	Head = { On = "Head", At = v(-0.0211, 0.0433, -0.1918), Size = v(1.9648, 1.4914, 2.3177) }, -- 7938 triangles
	LeftFoot = { On = "LeftFoot", At = v(-0.1919, 0.0417, -0.2286), Size = v(1.4168, 0.5041, 2.0323) }, -- 3336 triangles
	LeftHand = { On = "LeftHand", At = v(-0.3062, -0.628, -0.128), Size = v(1.4208, 1.1289, 1.401) }, -- 2968 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.3473, -0.2513, 0.0089), Size = v(1.5108, 1.5562, 1.4985) }, -- 4000 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.114, -0.1903, 0.0092), Size = v(1.2022, 1.1858, 1.1847) }, -- 2766 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.2822, 0.1022, 0.0319), Size = v(1.4163, 1.522, 1.625) }, -- 3502 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.0818, -0.2595, 0.2303), Size = v(1.0867, 1.5069, 0.9707) }, -- 2010 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.2597, -0.1719, -0.2897), Size = v(1.1899, 1.0837, 0.9157) }, -- 1446 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.0689, -0.1405, -0.3114), Size = v(0.9843, 0.7967, 0.6132) }, -- 1046 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.2254, -0.1633, -0.2892), Size = v(1.1961, 1.0502, 0.9116) }, -- 1492 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.0704, -0.1288, -0.3403), Size = v(1.0052, 0.7565, 0.6716) }, -- 1156 triangles
	LidSkull = { On = "Head", At = v(0.0149, 0.0864, 0.4538), Size = v(1.4073, 1.3297, 1.0976) }, -- 2736 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.0017, -0.4422, 0.1003), Size = v(2.3216, 0.8071, 1.4279) }, -- 3868 triangles
	RightFoot = { On = "RightFoot", At = v(0.1767, 0.0329, -0.2209), Size = v(1.3936, 0.4901, 2.042) }, -- 3080 triangles
	RightHand = { On = "RightHand", At = v(0.2997, -0.642, -0.0944), Size = v(1.4425, 1.0929, 1.3234) }, -- 2872 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.3316, -0.2243, 0.0065), Size = v(1.5578, 1.5458, 1.4685) }, -- 4000 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.1074, -0.1887, -0.0201), Size = v(1.2098, 1.0956, 1.2548) }, -- 2752 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.2817, 0.1088, 0.0386), Size = v(1.414, 1.538, 1.6831) }, -- 3642 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.0454, -0.2209, 0.2106), Size = v(1.034, 1.4872, 0.9564) }, -- 2248 triangles
	UpperTorso = { On = "UpperTorso", At = v(-0.0125, -0.2031, 0.2842), Size = v(4.9908, 2.7656, 3.3733) }, -- 14000 triangles
})
