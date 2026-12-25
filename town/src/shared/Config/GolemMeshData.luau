--!strict
-- Written by art/golem/export.py: where the meshes of the golem's sculpted body belong, in body units from the middle of
-- the R15 part that carries them. server/Sculpture makes the meshes, by the same names.
export type Mesh = { On: string, At: Vector3, Size: Vector3 }

local v = Vector3.new

local GolemMeshData: { [string]: Mesh } = {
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
	Head = { On = "Head", At = v(-0.0103, 0.0122, -0.2116), Size = v(1.8894, 1.3952, 2.2895) }, -- 7224 triangles
	LeftFoot = { On = "LeftFoot", At = v(-0.1049, 0.0507, -0.2902), Size = v(1.1876, 0.4021, 1.7278) }, -- 2068 triangles
	LeftHand = { On = "LeftHand", At = v(-0.2641, -0.6654, -0.1426), Size = v(1.3641, 1.0493, 1.3117) }, -- 2434 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.3266, -0.2411, 0.0259), Size = v(1.3383, 1.4349, 1.4254) }, -- 3706 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.1037, -0.2077, 0.0047), Size = v(1.194, 1.0908, 1.2195) }, -- 2404 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.2801, 0.0449, 0.008), Size = v(1.0539, 1.3955, 0.9753) }, -- 1802 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.0652, -0.1182, 0.2161), Size = v(0.9849, 1.2183, 0.9052) }, -- 1610 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.2396, -0.1579, -0.2768), Size = v(0.8547, 0.6702, 0.8225) }, -- 1014 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.0698, -0.1342, -0.333), Size = v(0.8544, 0.5784, 0.5919) }, -- 872 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.2401, -0.1572, -0.2601), Size = v(0.8542, 0.6717, 0.7863) }, -- 996 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.0699, -0.1344, -0.3226), Size = v(0.8544, 0.579, 0.573) }, -- 848 triangles
	LidSkull = { On = "Head", At = v(0.0001, 0.0392, 0.4126), Size = v(1.0382, 0.9476, 0.9512) }, -- 1456 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.0112, -0.4736, 0.0891), Size = v(2.2218, 0.7189, 1.3159) }, -- 3166 triangles
	RightFoot = { On = "RightFoot", At = v(0.111, 0.0704, -0.2632), Size = v(1.1988, 0.4431, 1.6859) }, -- 2000 triangles
	RightHand = { On = "RightHand", At = v(0.2753, -0.6745, -0.1627), Size = v(1.3598, 1.0705, 1.3048) }, -- 2478 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.3271, -0.2661, 0.0024), Size = v(1.3395, 1.4787, 1.3914) }, -- 3730 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.0908, -0.2037, 0.0243), Size = v(1.1698, 1.1569, 1.2343) }, -- 2420 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.3148, 0.0326, -0.0122), Size = v(1.046, 1.404, 1.0678) }, -- 1822 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.0711, -0.2136, 0.1883), Size = v(1.0322, 1.3442, 0.9395) }, -- 1656 triangles
	UpperTorso = { On = "UpperTorso", At = v(-0.0021, -0.2043, 0.3157), Size = v(5.6353, 2.7355, 3.3376) }, -- 14000 triangles
}

return table.freeze(GolemMeshData)
