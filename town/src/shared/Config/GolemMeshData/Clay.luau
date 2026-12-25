--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Clay golem belong, in body units from the
-- middle of the R15 part that carries them. server/Sculpture makes the meshes, by the same names.
local v = Vector3.new

return table.freeze({
	DoorLeft1 = { On = "UpperTorso", At = v(-0.2839, 0.6483, -1.1013), Size = v(0.7983, 0.5496, 0.2665) }, -- 300 triangles
	DoorLeft10 = { On = "UpperTorso", At = v(-0.2031, -0.6644, -1.1476), Size = v(0.4723, 0.477, 0.3539) }, -- 260 triangles
	DoorLeft2 = { On = "UpperTorso", At = v(-0.7072, 0.4142, -1.0955), Size = v(0.683, 0.6863, 0.2528) }, -- 300 triangles
	DoorLeft3 = { On = "UpperTorso", At = v(-0.8176, 0.0601, -1.1064), Size = v(0.6579, 0.7439, 0.2836) }, -- 354 triangles
	DoorLeft4 = { On = "UpperTorso", At = v(-0.7394, -0.4578, -1.1172), Size = v(0.663, 0.533, 0.2576) }, -- 282 triangles
	DoorLeft5 = { On = "UpperTorso", At = v(-0.7243, -0.9296, -1.1076), Size = v(0.5571, 0.5307, 0.2358) }, -- 260 triangles
	DoorLeft6 = { On = "UpperTorso", At = v(-0.229, -0.965, -1.1257), Size = v(0.685, 0.6375, 0.3234) }, -- 298 triangles
	DoorLeft7 = { On = "UpperTorso", At = v(-0.1811, 0.2203, -1.1348), Size = v(0.4107, 0.4702, 0.2788) }, -- 260 triangles
	DoorLeft8 = { On = "UpperTorso", At = v(-0.2628, -0.0424, -1.1354), Size = v(0.5269, 0.3996, 0.2762) }, -- 260 triangles
	DoorLeft9 = { On = "UpperTorso", At = v(-0.3337, -0.361, -1.1327), Size = v(0.4929, 0.4494, 0.3539) }, -- 260 triangles
	DoorRight1 = { On = "UpperTorso", At = v(0.4257, 0.6423, -1.1071), Size = v(0.8022, 0.5862, 0.2981) }, -- 334 triangles
	DoorRight10 = { On = "UpperTorso", At = v(0.1672, -0.4963, -1.1509), Size = v(0.6297, 0.6021, 0.3849) }, -- 308 triangles
	DoorRight2 = { On = "UpperTorso", At = v(0.676, 0.529, -1.1144), Size = v(0.6865, 0.6681, 0.2794) }, -- 288 triangles
	DoorRight3 = { On = "UpperTorso", At = v(0.7382, 0.1311, -1.1097), Size = v(0.6195, 0.531, 0.2331) }, -- 260 triangles
	DoorRight4 = { On = "UpperTorso", At = v(0.7354, -0.3787, -1.1234), Size = v(0.6062, 0.6419, 0.3445) }, -- 334 triangles
	DoorRight5 = { On = "UpperTorso", At = v(0.7506, -0.8919, -1.1133), Size = v(0.6255, 0.8061, 0.2991) }, -- 358 triangles
	DoorRight6 = { On = "UpperTorso", At = v(0.242, -0.9934, -1.1343), Size = v(0.7026, 0.5787, 0.306) }, -- 326 triangles
	DoorRight7 = { On = "UpperTorso", At = v(0.1608, 0.1893, -1.146), Size = v(0.4788, 0.6068, 0.3708) }, -- 260 triangles
	DoorRight8 = { On = "UpperTorso", At = v(0.3489, 0.0415, -1.1495), Size = v(0.476, 0.4195, 0.3578) }, -- 260 triangles
	DoorRight9 = { On = "UpperTorso", At = v(0.2487, -0.353, -1.154), Size = v(0.4754, 0.5198, 0.3482) }, -- 260 triangles
	Head = { On = "Head", At = v(-0.0005, 0.0629, -0.298), Size = v(1.8428, 1.5455, 2.571) }, -- 5626 triangles
	LeftFoot = { On = "LeftFoot", At = v(-0.2087, 0.0434, -0.2153), Size = v(1.4578, 0.5072, 2.0338) }, -- 2516 triangles
	LeftHand = { On = "LeftHand", At = v(-0.3326, -0.6477, -0.1292), Size = v(1.4143, 1.0419, 1.3309) }, -- 2222 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.474, -0.2952, -0.0383), Size = v(1.5132, 1.4813, 1.6588) }, -- 3690 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.1536, -0.1531, -0.124), Size = v(1.4015, 1.2256, 1.4901) }, -- 2762 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.3075, 0.0155, -0.0528), Size = v(1.3589, 1.7115, 1.6257) }, -- 3112 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.1124, -0.2646, 0.2502), Size = v(0.9958, 1.373, 0.8379) }, -- 1480 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.3037, -0.1849, -0.3843), Size = v(1.0454, 1.0814, 1.0989) }, -- 1452 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.0816, -0.1257, -0.4403), Size = v(0.9868, 0.8248, 0.8734) }, -- 1222 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.3218, -0.176, -0.3857), Size = v(1.0928, 1.0389, 1.1031) }, -- 1512 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.1021, -0.1022, -0.4527), Size = v(0.9821, 0.8061, 0.8955) }, -- 1166 triangles
	LidSkull = { On = "Head", At = v(-0.0052, 0.1839, 0.4499), Size = v(1.4187, 1.1453, 1.0897) }, -- 2336 triangles
	LowerTorso = { On = "LowerTorso", At = v(0.0037, -0.4679, 0.1054), Size = v(2.2501, 0.7823, 1.3784) }, -- 2928 triangles
	RightFoot = { On = "RightFoot", At = v(0.18, 0.0325, -0.2177), Size = v(1.4494, 0.4857, 2.036) }, -- 2516 triangles
	RightHand = { On = "RightHand", At = v(0.3526, -0.6277, -0.0965), Size = v(1.3277, 1.0015, 1.3117) }, -- 2136 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.4738, -0.2824, -0.0405), Size = v(1.4888, 1.4827, 1.6165) }, -- 3708 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.1046, -0.1345, -0.1357), Size = v(1.2873, 1.1522, 1.529) }, -- 2706 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.3276, 0.0387, 0.0196), Size = v(1.3068, 1.6733, 1.6408) }, -- 3114 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.1369, -0.2304, 0.2981), Size = v(0.9518, 1.3813, 0.8688) }, -- 1380 triangles
	UpperTorso = { On = "UpperTorso", At = v(0.0187, -0.0482, 0.1398), Size = v(5.3594, 3.07, 3.6663) }, -- 14000 triangles
})
