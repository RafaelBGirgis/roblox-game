--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Clay golem belong, in body units from the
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
	Head = { On = "Head", At = v(0.0065, 0.038, -0.192), Size = v(1.859, 1.4809, 2.3269) }, -- 6348 triangles
	LeftFoot = { On = "LeftFoot", At = v(-0.1926, 0.0292, -0.22), Size = v(1.4155, 0.4783, 2.0356) }, -- 2460 triangles
	LeftHand = { On = "LeftHand", At = v(-0.2569, -0.619, -0.0997), Size = v(1.4457, 1.0447, 1.368) }, -- 2278 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.3289, -0.2494, 0.015), Size = v(1.4973, 1.5108, 1.5085) }, -- 3748 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.0589, -0.1774, -0.0025), Size = v(1.2116, 1.0686, 1.1948) }, -- 2358 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.271, 0.1046, 0.0266), Size = v(1.3782, 1.4973, 1.5792) }, -- 2822 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.0817, -0.2528, 0.2225), Size = v(1.0572, 1.4383, 0.9124) }, -- 1624 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.2505, -0.1653, -0.2924), Size = v(1.194, 1.0598, 0.9147) }, -- 1208 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.0484, -0.1477, -0.3053), Size = v(0.9983, 0.7829, 0.6009) }, -- 990 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.2129, -0.1736, -0.2947), Size = v(1.1839, 1.0441, 0.9193) }, -- 1252 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.0617, -0.1283, -0.314), Size = v(0.9953, 0.7645, 0.6192) }, -- 1010 triangles
	LidSkull = { On = "Head", At = v(0.0044, 0.0856, 0.4472), Size = v(1.4047, 1.3256, 1.0844) }, -- 2478 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.004, -0.4481, 0.0995), Size = v(2.3143, 0.7574, 1.3407) }, -- 2996 triangles
	RightFoot = { On = "RightFoot", At = v(0.1679, 0.0288, -0.2248), Size = v(1.3735, 0.4808, 2.0062) }, -- 2278 triangles
	RightHand = { On = "RightHand", At = v(0.271, -0.6232, -0.1399), Size = v(1.4604, 1.1405, 1.3176) }, -- 2220 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.2913, -0.2635, -0.02), Size = v(1.5685, 1.4513, 1.4344) }, -- 3792 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.0639, -0.1799, -0.0166), Size = v(1.2616, 1.1345, 1.1679) }, -- 2336 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.2775, 0.1247, 0.0452), Size = v(1.342, 1.4608, 1.6541) }, -- 2862 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.0714, -0.2462, 0.2099), Size = v(1.0542, 1.4871, 0.9544) }, -- 1658 triangles
	UpperTorso = { On = "UpperTorso", At = v(0.007, -0.2322, 0.3059), Size = v(4.8955, 2.7134, 3.3558) }, -- 14000 triangles
})
