--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Crystal golem belong, in body units from the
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
	Head = { On = "Head", At = v(-0.0031, 0.0295, -0.1964), Size = v(2.0352, 1.5385, 2.3068) }, -- 7470 triangles
	LeftFoot = { On = "LeftFoot", At = v(-0.1808, 0.056, -0.2442), Size = v(1.4393, 0.5372, 2.095) }, -- 2778 triangles
	LeftHand = { On = "LeftHand", At = v(-0.2646, -0.66, -0.1078), Size = v(1.5694, 1.1525, 1.3892) }, -- 3126 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.3093, -0.2268, 0.0161), Size = v(1.564, 1.5983, 1.5212) }, -- 4000 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.1197, -0.1887, -0.0064), Size = v(1.346, 1.2233, 1.3461) }, -- 2900 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.2704, 0.0894, -0.0218), Size = v(1.4991, 1.5876, 1.5814) }, -- 3678 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.0945, -0.2736, 0.2505), Size = v(1.2237, 1.524, 0.9623) }, -- 2076 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.2497, -0.1526, -0.3071), Size = v(1.2165, 1.0725, 0.9487) }, -- 1564 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.0883, -0.1438, -0.3539), Size = v(0.955, 0.8133, 0.6996) }, -- 1288 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.2155, -0.1656, -0.321), Size = v(1.2143, 1.0526, 0.9732) }, -- 1448 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.0893, -0.1204, -0.3534), Size = v(1.0093, 0.7584, 0.6989) }, -- 1364 triangles
	LidSkull = { On = "Head", At = v(0.0223, 0.1096, 0.4886), Size = v(1.4113, 1.3621, 1.1672) }, -- 2928 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.0334, -0.4361, 0.1045), Size = v(2.3714, 0.8666, 1.4352) }, -- 3756 triangles
	RightFoot = { On = "RightFoot", At = v(0.1841, 0.0528, -0.2398), Size = v(1.4459, 0.526, 2.056) }, -- 2676 triangles
	RightHand = { On = "RightHand", At = v(0.2554, -0.6344, -0.1248), Size = v(1.5521, 1.0581, 1.4246) }, -- 2874 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.3301, -0.2285, -0.007), Size = v(1.6982, 1.5733, 1.5338) }, -- 4000 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.0571, -0.1676, 0.0178), Size = v(1.306, 1.2348, 1.3076) }, -- 2838 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.2552, 0.0961, 0.0546), Size = v(1.5254, 1.5546, 1.6854) }, -- 3742 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.034, -0.2389, 0.1866), Size = v(1.1105, 1.5435, 1.0123) }, -- 2006 triangles
	UpperTorso = { On = "UpperTorso", At = v(0.0658, -0.2311, 0.3127), Size = v(4.9826, 2.8332, 3.4381) }, -- 14000 triangles
})
