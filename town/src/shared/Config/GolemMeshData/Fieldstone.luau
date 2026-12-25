--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Fieldstone golem belong, in body units from the
-- middle of the R15 part that carries them. server/Sculpture makes the meshes, by the same names.
local v = Vector3.new

return table.freeze({
	DoorLeft1 = { On = "UpperTorso", At = v(-0.2894, 0.6599, -1.1021), Size = v(0.8093, 0.5705, 0.2768) }, -- 364 triangles
	DoorLeft10 = { On = "UpperTorso", At = v(-0.201, -0.6629, -1.1565), Size = v(0.4676, 0.476, 0.3389) }, -- 260 triangles
	DoorLeft2 = { On = "UpperTorso", At = v(-0.7006, 0.4171, -1.1012), Size = v(0.6716, 0.6917, 0.2853) }, -- 326 triangles
	DoorLeft3 = { On = "UpperTorso", At = v(-0.8375, 0.0524, -1.0994), Size = v(0.6919, 0.7635, 0.3424) }, -- 448 triangles
	DoorLeft4 = { On = "UpperTorso", At = v(-0.7538, -0.4563, -1.1283), Size = v(0.6954, 0.5324, 0.3233) }, -- 338 triangles
	DoorLeft5 = { On = "UpperTorso", At = v(-0.7286, -0.9062, -1.0991), Size = v(0.5759, 0.5287, 0.231) }, -- 260 triangles
	DoorLeft6 = { On = "UpperTorso", At = v(-0.2163, -0.9495, -1.1022), Size = v(0.6373, 0.6002, 0.3097) }, -- 300 triangles
	DoorLeft7 = { On = "UpperTorso", At = v(-0.178, 0.2183, -1.1268), Size = v(0.4114, 0.4691, 0.3346) }, -- 260 triangles
	DoorLeft8 = { On = "UpperTorso", At = v(-0.2614, -0.0436, -1.1457), Size = v(0.5294, 0.401, 0.3049) }, -- 260 triangles
	DoorLeft9 = { On = "UpperTorso", At = v(-0.3358, -0.3595, -1.16), Size = v(0.4929, 0.4457, 0.3626) }, -- 260 triangles
	DoorRight1 = { On = "UpperTorso", At = v(0.423, 0.6435, -1.0987), Size = v(0.7979, 0.5844, 0.3174) }, -- 356 triangles
	DoorRight10 = { On = "UpperTorso", At = v(0.1646, -0.498, -1.1446), Size = v(0.6302, 0.6019, 0.4067) }, -- 310 triangles
	DoorRight2 = { On = "UpperTorso", At = v(0.6802, 0.5202, -1.0891), Size = v(0.6899, 0.6427, 0.282) }, -- 326 triangles
	DoorRight3 = { On = "UpperTorso", At = v(0.7578, 0.157, -1.1066), Size = v(0.6498, 0.6401, 0.2601) }, -- 278 triangles
	DoorRight4 = { On = "UpperTorso", At = v(0.7615, -0.3785, -1.1141), Size = v(0.6603, 0.6437, 0.3667) }, -- 378 triangles
	DoorRight5 = { On = "UpperTorso", At = v(0.7479, -0.8701, -1.1152), Size = v(0.6147, 0.8052, 0.2842) }, -- 384 triangles
	DoorRight6 = { On = "UpperTorso", At = v(0.235, -0.9876, -1.122), Size = v(0.6954, 0.5568, 0.2997) }, -- 318 triangles
	DoorRight7 = { On = "UpperTorso", At = v(0.1525, 0.1877, -1.1357), Size = v(0.4953, 0.6156, 0.3674) }, -- 264 triangles
	DoorRight8 = { On = "UpperTorso", At = v(0.3499, 0.0406, -1.1393), Size = v(0.48, 0.4232, 0.367) }, -- 260 triangles
	DoorRight9 = { On = "UpperTorso", At = v(0.2478, -0.3607, -1.1289), Size = v(0.4832, 0.5297, 0.3315) }, -- 260 triangles
	Head = { On = "Head", At = v(-0.0219, 0.0414, -0.311), Size = v(1.8804, 1.4861, 2.4959) }, -- 7050 triangles
	LeftFoot = { On = "LeftFoot", At = v(-0.193, 0.025, -0.2113), Size = v(1.4218, 0.4708, 2.0262) }, -- 3026 triangles
	LeftHand = { On = "LeftHand", At = v(-0.3513, -0.6658, -0.1139), Size = v(1.4424, 1.0635, 1.3683) }, -- 2912 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.443, -0.2615, -0.0534), Size = v(1.6279, 1.496, 1.6294) }, -- 4000 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.1619, -0.1448, -0.1483), Size = v(1.3707, 1.256, 1.4356) }, -- 3200 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.3136, 0.0334, -0.0307), Size = v(1.3994, 1.6991, 1.6237) }, -- 3756 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.1277, -0.2172, 0.2605), Size = v(0.9605, 1.3564, 0.8813) }, -- 1652 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.2769, -0.161, -0.3974), Size = v(1.1039, 1.044, 1.1247) }, -- 1736 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.0899, -0.1265, -0.4337), Size = v(0.9617, 0.826, 0.8577) }, -- 1384 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.2925, -0.1782, -0.415), Size = v(1.1615, 1.0406, 1.165) }, -- 1674 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.0999, -0.104, -0.4527), Size = v(0.9796, 0.8066, 0.896) }, -- 1216 triangles
	LidSkull = { On = "Head", At = v(0.0184, 0.1499, 0.4301), Size = v(1.3931, 1.2164, 1.0502) }, -- 2538 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.0019, -0.4593, 0.1027), Size = v(2.2973, 0.7431, 1.3242) }, -- 3642 triangles
	RightFoot = { On = "RightFoot", At = v(0.165, 0.0308, -0.2269), Size = v(1.3882, 0.4824, 2.058) }, -- 3044 triangles
	RightHand = { On = "RightHand", At = v(0.3132, -0.6555, -0.1058), Size = v(1.3927, 1.0664, 1.3177) }, -- 2560 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.449, -0.2781, -0.038), Size = v(1.5868, 1.4792, 1.6435) }, -- 3998 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.1241, -0.153, -0.1369), Size = v(1.3229, 1.2052, 1.5285) }, -- 3204 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.3052, -0.0047, -0.0255), Size = v(1.3413, 1.6782, 1.6892) }, -- 3866 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.1103, -0.236, 0.3046), Size = v(0.9723, 1.39, 0.8415) }, -- 1770 triangles
	UpperTorso = { On = "UpperTorso", At = v(-0.0021, -0.0285, -0.0663), Size = v(5.4101, 3.0857, 3.2516) }, -- 13998 triangles
})
