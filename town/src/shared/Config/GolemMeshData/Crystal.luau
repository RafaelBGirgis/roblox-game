--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Crystal golem belong, in body units from the
-- middle of the R15 part that carries them. server/Sculpture makes the meshes, by the same names.
local v = Vector3.new

return table.freeze({
	DoorLeft1 = { On = "UpperTorso", At = v(-0.2752, 0.6762, -1.0946), Size = v(0.8027, 0.6124, 0.3614) }, -- 422 triangles
	DoorLeft10 = { On = "UpperTorso", At = v(-0.2087, -0.6671, -1.164), Size = v(0.4651, 0.4581, 0.3916) }, -- 260 triangles
	DoorLeft2 = { On = "UpperTorso", At = v(-0.6831, 0.4039, -1.0875), Size = v(0.6407, 0.6782, 0.3204) }, -- 330 triangles
	DoorLeft3 = { On = "UpperTorso", At = v(-0.8334, 0.0548, -1.0892), Size = v(0.6932, 0.7245, 0.365) }, -- 420 triangles
	DoorLeft4 = { On = "UpperTorso", At = v(-0.7349, -0.4564, -1.0939), Size = v(0.6529, 0.5375, 0.299) }, -- 312 triangles
	DoorLeft5 = { On = "UpperTorso", At = v(-0.7008, -0.9252, -1.0718), Size = v(0.5165, 0.5288, 0.2298) }, -- 260 triangles
	DoorLeft6 = { On = "UpperTorso", At = v(-0.2106, -0.9709, -1.1228), Size = v(0.6498, 0.6466, 0.4103) }, -- 362 triangles
	DoorLeft7 = { On = "UpperTorso", At = v(-0.1811, 0.2185, -1.094), Size = v(0.4063, 0.4717, 0.3613) }, -- 260 triangles
	DoorLeft8 = { On = "UpperTorso", At = v(-0.2632, -0.0444, -1.1457), Size = v(0.5311, 0.4116, 0.397) }, -- 260 triangles
	DoorLeft9 = { On = "UpperTorso", At = v(-0.3251, -0.3583, -1.1555), Size = v(0.5122, 0.4467, 0.463) }, -- 260 triangles
	DoorRight1 = { On = "UpperTorso", At = v(0.4218, 0.6669, -1.0923), Size = v(0.7957, 0.6306, 0.3717) }, -- 418 triangles
	DoorRight10 = { On = "UpperTorso", At = v(0.1672, -0.5001, -1.1447), Size = v(0.63, 0.6046, 0.4823) }, -- 352 triangles
	DoorRight2 = { On = "UpperTorso", At = v(0.7053, 0.5254, -1.101), Size = v(0.747, 0.6582, 0.3583) }, -- 408 triangles
	DoorRight3 = { On = "UpperTorso", At = v(0.7701, 0.1908, -1.1132), Size = v(0.6748, 0.7217, 0.3275) }, -- 328 triangles
	DoorRight4 = { On = "UpperTorso", At = v(0.7485, -0.379, -1.1213), Size = v(0.6442, 0.6414, 0.4096) }, -- 382 triangles
	DoorRight5 = { On = "UpperTorso", At = v(0.7429, -0.9021, -1.118), Size = v(0.6145, 0.9047, 0.3238) }, -- 406 triangles
	DoorRight6 = { On = "UpperTorso", At = v(0.2389, -1.013, -1.1305), Size = v(0.7174, 0.6162, 0.3283) }, -- 368 triangles
	DoorRight7 = { On = "UpperTorso", At = v(0.1577, 0.1839, -1.1497), Size = v(0.501, 0.6213, 0.4238) }, -- 288 triangles
	DoorRight8 = { On = "UpperTorso", At = v(0.3475, 0.0415, -1.1503), Size = v(0.4775, 0.4259, 0.3846) }, -- 260 triangles
	DoorRight9 = { On = "UpperTorso", At = v(0.2455, -0.3547, -1.1433), Size = v(0.4782, 0.5253, 0.4359) }, -- 260 triangles
	Head = { On = "Head", At = v(-0.0025, 0.0808, -0.2778), Size = v(1.9687, 1.6557, 2.586) }, -- 7118 triangles
	LeftFoot = { On = "LeftFoot", At = v(-0.1932, 0.063, -0.2016), Size = v(1.4593, 0.5545, 2.0114) }, -- 2918 triangles
	LeftHand = { On = "LeftHand", At = v(-0.3438, -0.6569, -0.1234), Size = v(1.5472, 1.1805, 1.4681) }, -- 3088 triangles
	LeftLowerArm = { On = "LeftLowerArm", At = v(-0.4687, -0.2844, -0.015), Size = v(1.5733, 1.5442, 1.654) }, -- 4000 triangles
	LeftLowerLeg = { On = "LeftLowerLeg", At = v(-0.1215, -0.1349, -0.1326), Size = v(1.5142, 1.203, 1.5389) }, -- 3354 triangles
	LeftUpperArm = { On = "LeftUpperArm", At = v(-0.3088, 0.0115, -0.0293), Size = v(1.4583, 1.8144, 1.7982) }, -- 4000 triangles
	LeftUpperLeg = { On = "LeftUpperLeg", At = v(-0.1231, -0.216, 0.3021), Size = v(1.1377, 1.4452, 0.93) }, -- 2318 triangles
	LidLeftArm = { On = "LeftLowerArm", At = v(-0.3113, -0.2081, -0.3719), Size = v(1.0639, 1.0581, 1.0739) }, -- 1672 triangles
	LidLeftLeg = { On = "LeftLowerLeg", At = v(-0.089, -0.1272, -0.4524), Size = v(0.9575, 0.8208, 0.8973) }, -- 1314 triangles
	LidRightArm = { On = "RightLowerArm", At = v(0.2901, -0.2123, -0.4176), Size = v(1.1838, 0.9823, 1.1654) }, -- 1770 triangles
	LidRightLeg = { On = "RightLowerLeg", At = v(0.0893, -0.1065, -0.4511), Size = v(0.9947, 0.8126, 0.8991) }, -- 1354 triangles
	LidSkull = { On = "Head", At = v(-0.0151, 0.1641, 0.4708), Size = v(1.3935, 1.2428, 1.1315) }, -- 2594 triangles
	LowerTorso = { On = "LowerTorso", At = v(-0.0209, -0.4347, 0.1244), Size = v(2.3995, 0.8308, 1.4301) }, -- 3794 triangles
	RightFoot = { On = "RightFoot", At = v(0.1964, 0.0561, -0.2063), Size = v(1.4978, 0.5377, 2.0167) }, -- 2832 triangles
	RightHand = { On = "RightHand", At = v(0.367, -0.6496, -0.0839), Size = v(1.4146, 1.1398, 1.3615) }, -- 2668 triangles
	RightLowerArm = { On = "RightLowerArm", At = v(0.4423, -0.2888, -0.0315), Size = v(1.6106, 1.5998, 1.6957) }, -- 4000 triangles
	RightLowerLeg = { On = "RightLowerLeg", At = v(0.0908, -0.1508, -0.1206), Size = v(1.46, 1.2858, 1.5601) }, -- 3590 triangles
	RightUpperArm = { On = "RightUpperArm", At = v(0.3285, 0.0204, -0.0311), Size = v(1.4327, 1.8185, 1.7038) }, -- 3774 triangles
	RightUpperLeg = { On = "RightUpperLeg", At = v(0.1192, -0.2261, 0.2693), Size = v(1.0291, 1.5278, 0.9156) }, -- 1920 triangles
	UpperTorso = { On = "UpperTorso", At = v(-0.0128, -0.0339, -0.082), Size = v(5.4833, 3.1739, 3.3997) }, -- 13998 triangles
})
