--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Fieldstone golem belong, in body units from the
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
	Head = { On = "Head", At = v(-0.0192, 0.0465, -0.1844), Size = v(1.8746, 1.5115, 2.3439) }, -- 7154 triangles
	LeftFoot = { On = "LeftFoot", At = v(-0.1843, 0.0206, -0.21), Size = v(1.3982, 0.4618, 2.0208) }, -- 2964 triangles
	LeftHand = { On = "LeftHand", At = v(-0.2715, -0.6417, -0.1178), Size = v(1.4417, 1.0438, 1.3683) }, -- 2648 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.3277, -0.2388, 0.0054), Size = v(1.5546, 1.499, 1.5099) }, -- 4000 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.1036, -0.1993, -0.0009), Size = v(1.218, 1.1056, 1.2016) }, -- 2594 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.2682, 0.1218, 0.0208), Size = v(1.4046, 1.4909, 1.5807) }, -- 3188 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.0708, -0.2345, 0.2146), Size = v(1.0501, 1.4419, 0.9333) }, -- 1846 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.2545, -0.1627, -0.2984), Size = v(1.1885, 1.0589, 0.9267) }, -- 1338 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.0597, -0.143, -0.3217), Size = v(0.9694, 0.8017, 0.6353) }, -- 1060 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.2239, -0.17, -0.3029), Size = v(1.1863, 1.0602, 0.9355) }, -- 1350 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.0692, -0.1248, -0.3118), Size = v(0.975, 0.7579, 0.6145) }, -- 1048 triangles
	LidSkull = { On = "Head", At = v(0.006, 0.0792, 0.4593), Size = v(1.4258, 1.3146, 1.1085) }, -- 2622 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.0215, -0.4671, 0.0896), Size = v(2.2271, 0.7259, 1.3386) }, -- 3238 triangles
	RightFoot = { On = "RightFoot", At = v(0.1692, 0.0205, -0.2192), Size = v(1.3638, 0.4641, 2.008) }, -- 2690 triangles
	RightHand = { On = "RightHand", At = v(0.2832, -0.645, -0.14), Size = v(1.3877, 1.0274, 1.2941) }, -- 2442 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.3224, -0.2508, -0.0112), Size = v(1.5691, 1.486, 1.4949) }, -- 4000 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.0881, -0.1916, 0.0101), Size = v(1.1593, 1.1045, 1.2077) }, -- 2454 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.2516, 0.1062, 0.0434), Size = v(1.4182, 1.5078, 1.6332) }, -- 3348 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.0521, -0.2508, 0.2015), Size = v(1.0421, 1.4698, 0.9053) }, -- 1816 triangles
	UpperTorso = { On = "UpperTorso", At = v(0.0232, -0.243, 0.3325), Size = v(4.9305, 2.6915, 3.2797) }, -- 14000 triangles
})
