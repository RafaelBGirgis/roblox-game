--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Slate golem belong, in body units from the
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
	Head = { On = "Head", At = v(0.0182, 0.046, -0.1903), Size = v(1.9215, 1.5274, 2.3775) }, -- 7600 triangles
	LeftFoot = { On = "LeftFoot", At = v(-0.178, 0.0284, -0.2229), Size = v(1.3872, 0.4807, 2.0534) }, -- 2980 triangles
	LeftHand = { On = "LeftHand", At = v(-0.2556, -0.6334, -0.117), Size = v(1.4701, 1.1647, 1.4004) }, -- 2852 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.3394, -0.2417, -0.0005), Size = v(1.5519, 1.5006, 1.5608) }, -- 3998 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.1156, -0.1743, 0.0083), Size = v(1.2695, 1.0939, 1.2463) }, -- 2640 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.2789, 0.0976, 0.0195), Size = v(1.4034, 1.5206, 1.6128) }, -- 3532 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.1086, -0.2458, 0.1972), Size = v(1.1429, 1.4767, 0.9959) }, -- 2182 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.2579, -0.1639, -0.3155), Size = v(1.1987, 1.0824, 0.9609) }, -- 1494 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.0618, -0.141, -0.3244), Size = v(1.0104, 0.8002, 0.6391) }, -- 1144 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.2158, -0.1559, -0.2999), Size = v(1.206, 1.0564, 0.9362) }, -- 1484 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.0606, -0.1258, -0.3305), Size = v(0.9909, 0.7693, 0.6519) }, -- 1110 triangles
	LidSkull = { On = "Head", At = v(0.0109, 0.0865, 0.4599), Size = v(1.423, 1.3333, 1.1098) }, -- 2766 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.026, -0.4683, 0.1102), Size = v(2.2821, 0.7627, 1.3963) }, -- 3456 triangles
	RightFoot = { On = "RightFoot", At = v(0.1898, 0.018, -0.2347), Size = v(1.4288, 0.4604, 2.0488) }, -- 2778 triangles
	RightHand = { On = "RightHand", At = v(0.282, -0.644, -0.1027), Size = v(1.4775, 1.0992, 1.3429) }, -- 2888 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.2961, -0.2242, 0.0079), Size = v(1.6188, 1.524, 1.445) }, -- 4000 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.092, -0.1719, -0.0267), Size = v(1.2454, 1.1309, 1.1905) }, -- 2852 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.2916, 0.1133, 0.0327), Size = v(1.4379, 1.4494, 1.5902) }, -- 3470 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.0699, -0.2463, 0.2174), Size = v(1.0857, 1.4739, 0.9729) }, -- 2090 triangles
	UpperTorso = { On = "UpperTorso", At = v(0.0269, -0.2106, 0.3375), Size = v(4.9836, 2.6818, 3.3738) }, -- 14000 triangles
})
