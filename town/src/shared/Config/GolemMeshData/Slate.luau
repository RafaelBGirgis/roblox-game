--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Slate golem belong, in body units from the
-- middle of the R15 part that carries them. server/Sculpture makes the meshes, by the same names.
local v = Vector3.new

return table.freeze({
	DoorLeft1 = { On = "UpperTorso", At = v(-0.2701, 0.6678, -1.0847), Size = v(0.7804, 0.5787, 0.2522) }, -- 300 triangles
	DoorLeft10 = { On = "UpperTorso", At = v(-0.2031, -0.6614, -1.1637), Size = v(0.469, 0.4769, 0.344) }, -- 260 triangles
	DoorLeft2 = { On = "UpperTorso", At = v(-0.7284, 0.3994, -1.111), Size = v(0.7243, 0.6585, 0.3177) }, -- 340 triangles
	DoorLeft3 = { On = "UpperTorso", At = v(-0.835, 0.0547, -1.1105), Size = v(0.6909, 0.8076, 0.374) }, -- 484 triangles
	DoorLeft4 = { On = "UpperTorso", At = v(-0.7552, -0.4588, -1.1318), Size = v(0.6935, 0.5285, 0.354) }, -- 364 triangles
	DoorLeft5 = { On = "UpperTorso", At = v(-0.7341, -0.9245, -1.1122), Size = v(0.5772, 0.5174, 0.296) }, -- 260 triangles
	DoorLeft6 = { On = "UpperTorso", At = v(-0.222, -0.9761, -1.1268), Size = v(0.6895, 0.6572, 0.3467) }, -- 356 triangles
	DoorLeft7 = { On = "UpperTorso", At = v(-0.1841, 0.2201, -1.1358), Size = v(0.4043, 0.4689, 0.3433) }, -- 260 triangles
	DoorLeft8 = { On = "UpperTorso", At = v(-0.2605, -0.0433, -1.1337), Size = v(0.5312, 0.4065, 0.3995) }, -- 260 triangles
	DoorLeft9 = { On = "UpperTorso", At = v(-0.3333, -0.3613, -1.1577), Size = v(0.4962, 0.455, 0.4037) }, -- 260 triangles
	DoorRight1 = { On = "UpperTorso", At = v(0.4284, 0.664, -1.0651), Size = v(0.8064, 0.6208, 0.2823) }, -- 370 triangles
	DoorRight10 = { On = "UpperTorso", At = v(0.1638, -0.4963, -1.1644), Size = v(0.6311, 0.5991, 0.4132) }, -- 328 triangles
	DoorRight2 = { On = "UpperTorso", At = v(0.6563, 0.5362, -1.088), Size = v(0.6463, 0.6622, 0.2213) }, -- 288 triangles
	DoorRight3 = { On = "UpperTorso", At = v(0.7587, 0.1474, -1.1125), Size = v(0.6287, 0.6226, 0.3019) }, -- 286 triangles
	DoorRight4 = { On = "UpperTorso", At = v(0.763, -0.3787, -1.1136), Size = v(0.6618, 0.642, 0.3379) }, -- 362 triangles
	DoorRight5 = { On = "UpperTorso", At = v(0.7543, -0.9107, -1.0977), Size = v(0.6295, 0.789, 0.2989) }, -- 410 triangles
	DoorRight6 = { On = "UpperTorso", At = v(0.2424, -1.013, -1.127), Size = v(0.7045, 0.6006, 0.3313) }, -- 370 triangles
	DoorRight7 = { On = "UpperTorso", At = v(0.1433, 0.1891, -1.1422), Size = v(0.5034, 0.6082, 0.4102) }, -- 260 triangles
	DoorRight8 = { On = "UpperTorso", At = v(0.3502, 0.0418, -1.1349), Size = v(0.4722, 0.4228, 0.3663) }, -- 260 triangles
	DoorRight9 = { On = "UpperTorso", At = v(0.2441, -0.3565, -1.1543), Size = v(0.4719, 0.5247, 0.3817) }, -- 260 triangles
	Head = { On = "Head", At = v(0.0053, 0.0773, -0.2885), Size = v(1.8843, 1.5241, 2.5503) }, -- 6866 triangles
	LeftFoot = { On = "LeftFoot", At = v(-0.1737, 0.0539, -0.1919), Size = v(1.3974, 0.5282, 1.9896) }, -- 2874 triangles
	LeftHand = { On = "LeftHand", At = v(-0.3703, -0.6189, -0.1327), Size = v(1.4531, 1.1234, 1.3722) }, -- 2920 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.4712, -0.2623, -0.0547), Size = v(1.6394, 1.4712, 1.6884) }, -- 4000 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.1829, -0.1545, -0.1447), Size = v(1.3632, 1.1734, 1.5005) }, -- 3182 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.3004, 0.0408, -0.0332), Size = v(1.3666, 1.7763, 1.6926) }, -- 3896 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.1212, -0.2325, 0.294), Size = v(1.0533, 1.3804, 0.9179) }, -- 1784 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.3034, -0.1677, -0.3929), Size = v(1.1064, 1.0543, 1.1156) }, -- 1692 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.0838, -0.1227, -0.4526), Size = v(0.9665, 0.8303, 0.8962) }, -- 1266 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.332, -0.1601, -0.413), Size = v(1.104, 1.0236, 1.157) }, -- 1666 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.09, -0.109, -0.4526), Size = v(0.9913, 0.8123, 0.8956) }, -- 1354 triangles
	LidSkull = { On = "Head", At = v(0.0154, 0.1612, 0.4529), Size = v(1.4573, 1.2373, 1.0957) }, -- 2638 triangles
	LowerTorso = { On = "LowerTorso", At = v(0.0127, -0.4773, 0.1333), Size = v(2.3315, 0.7807, 1.4148) }, -- 3638 triangles
	RightFoot = { On = "RightFoot", At = v(0.1811, 0.0494, -0.2376), Size = v(1.4314, 0.5189, 2.0633) }, -- 3010 triangles
	RightHand = { On = "RightHand", At = v(0.3638, -0.6146, -0.1456), Size = v(1.4301, 1.0845, 1.3801) }, -- 2856 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.4925, -0.2618, -0.0317), Size = v(1.5997, 1.4179, 1.6844) }, -- 4000 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.1459, -0.1612, -0.1449), Size = v(1.2908, 1.1128, 1.5113) }, -- 3184 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.3112, 0.0196, -0.0156), Size = v(1.434, 1.7069, 1.7587) }, -- 3920 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.0904, -0.2313, 0.2996), Size = v(1.0091, 1.3852, 0.877) }, -- 1858 triangles
	UpperTorso = { On = "UpperTorso", At = v(0.0046, -0.0509, -0.0792), Size = v(5.4308, 3.0664, 3.3512) }, -- 14000 triangles
})
