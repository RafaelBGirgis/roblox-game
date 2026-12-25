--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Ember golem belong, in body units from the
-- middle of the R15 part that carries them. server/Sculpture makes the meshes, by the same names.
local v = Vector3.new

return table.freeze({
	DoorLeft1 = { On = "UpperTorso", At = v(-0.2842, 0.6754, -1.0852), Size = v(0.8153, 0.5917, 0.3057) }, -- 386 triangles
	DoorLeft10 = { On = "UpperTorso", At = v(-0.206, -0.6692, -1.1449), Size = v(0.4666, 0.4743, 0.3887) }, -- 260 triangles
	DoorLeft2 = { On = "UpperTorso", At = v(-0.7051, 0.4136, -1.1106), Size = v(0.6703, 0.6968, 0.2699) }, -- 310 triangles
	DoorLeft3 = { On = "UpperTorso", At = v(-0.8238, 0.0362, -1.1121), Size = v(0.6647, 0.794, 0.3779) }, -- 426 triangles
	DoorLeft4 = { On = "UpperTorso", At = v(-0.7652, -0.4556, -1.1241), Size = v(0.7178, 0.5335, 0.3444) }, -- 370 triangles
	DoorLeft5 = { On = "UpperTorso", At = v(-0.7092, -0.9243, -1.1091), Size = v(0.5486, 0.5492, 0.2601) }, -- 260 triangles
	DoorLeft6 = { On = "UpperTorso", At = v(-0.2305, -0.9693, -1.117), Size = v(0.6672, 0.6536, 0.3579) }, -- 346 triangles
	DoorLeft7 = { On = "UpperTorso", At = v(-0.1782, 0.2173, -1.1263), Size = v(0.4148, 0.4687, 0.3812) }, -- 260 triangles
	DoorLeft8 = { On = "UpperTorso", At = v(-0.2613, -0.0419, -1.1489), Size = v(0.5308, 0.4049, 0.339) }, -- 260 triangles
	DoorLeft9 = { On = "UpperTorso", At = v(-0.3345, -0.3659, -1.1585), Size = v(0.4937, 0.4525, 0.4168) }, -- 260 triangles
	DoorRight1 = { On = "UpperTorso", At = v(0.4222, 0.6608, -1.0865), Size = v(0.8129, 0.619, 0.3065) }, -- 364 triangles
	DoorRight10 = { On = "UpperTorso", At = v(0.1668, -0.4974, -1.1269), Size = v(0.6291, 0.5985, 0.3874) }, -- 302 triangles
	DoorRight2 = { On = "UpperTorso", At = v(0.6796, 0.5242, -1.0929), Size = v(0.6965, 0.6692, 0.3125) }, -- 340 triangles
	DoorRight3 = { On = "UpperTorso", At = v(0.7398, 0.1679, -1.1017), Size = v(0.6307, 0.6588, 0.3179) }, -- 292 triangles
	DoorRight4 = { On = "UpperTorso", At = v(0.7489, -0.3755, -1.1186), Size = v(0.6357, 0.6445, 0.3847) }, -- 380 triangles
	DoorRight5 = { On = "UpperTorso", At = v(0.7247, -0.8641, -1.1139), Size = v(0.5649, 0.7731, 0.3086) }, -- 370 triangles
	DoorRight6 = { On = "UpperTorso", At = v(0.2296, -0.9721, -1.1338), Size = v(0.6926, 0.52, 0.3171) }, -- 346 triangles
	DoorRight7 = { On = "UpperTorso", At = v(0.1585, 0.1895, -1.129), Size = v(0.4854, 0.6124, 0.3762) }, -- 260 triangles
	DoorRight8 = { On = "UpperTorso", At = v(0.3522, 0.0388, -1.1142), Size = v(0.4848, 0.43, 0.3597) }, -- 260 triangles
	DoorRight9 = { On = "UpperTorso", At = v(0.2474, -0.3523, -1.1214), Size = v(0.4827, 0.5156, 0.3337) }, -- 260 triangles
	Head = { On = "Head", At = v(-0.0149, 0.0788, -0.3067), Size = v(1.894, 1.5296, 2.5051) }, -- 7106 triangles
	LeftFoot = { On = "LeftFoot", At = v(-0.1946, 0.0455, -0.2228), Size = v(1.4542, 0.5128, 2.0467) }, -- 3090 triangles
	LeftHand = { On = "LeftHand", At = v(-0.3697, -0.613, -0.1355), Size = v(1.4238, 1.0335, 1.3426) }, -- 2780 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.4625, -0.2802, -0.0182), Size = v(1.562, 1.5385, 1.5886) }, -- 4000 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.1844, -0.153, -0.1391), Size = v(1.3351, 1.1987, 1.5224) }, -- 3190 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.3105, 0.0096, -0.0159), Size = v(1.3562, 1.701, 1.6746) }, -- 3890 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.1036, -0.2385, 0.2729), Size = v(1.0084, 1.4128, 0.8642) }, -- 1746 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.3082, -0.1743, -0.3859), Size = v(1.0602, 1.0759, 1.1022) }, -- 1694 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.0883, -0.128, -0.4534), Size = v(0.9694, 0.84, 0.8967) }, -- 1388 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.3124, -0.169, -0.4147), Size = v(1.112, 1.032, 1.159) }, -- 1826 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.0765, -0.1076, -0.4316), Size = v(0.9824, 0.8028, 0.8576) }, -- 1364 triangles
	LidSkull = { On = "Head", At = v(0.0056, 0.1546, 0.4307), Size = v(1.4222, 1.2272, 1.0513) }, -- 2636 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.0126, -0.4632, 0.1168), Size = v(2.2363, 0.8186, 1.3471) }, -- 3854 triangles
	RightFoot = { On = "RightFoot", At = v(0.166, 0.0486, -0.2206), Size = v(1.4418, 0.5227, 2.0248) }, -- 3134 triangles
	RightHand = { On = "RightHand", At = v(0.3509, -0.6308, -0.1209), Size = v(1.4425, 1.0294, 1.3153) }, -- 2776 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.4941, -0.2816, -0.029), Size = v(1.5941, 1.4715, 1.5821) }, -- 4000 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.1295, -0.1462, -0.1118), Size = v(1.3163, 1.2256, 1.4736) }, -- 3190 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.3231, 0.0335, 0.0115), Size = v(1.4085, 1.7051, 1.6952) }, -- 3950 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.0983, -0.2547, 0.2748), Size = v(0.8845, 1.3923, 0.885) }, -- 1612 triangles
	UpperTorso = { On = "UpperTorso", At = v(-0.0137, -0.0293, -0.0639), Size = v(5.3681, 3.1182, 3.2616) }, -- 14000 triangles
})
