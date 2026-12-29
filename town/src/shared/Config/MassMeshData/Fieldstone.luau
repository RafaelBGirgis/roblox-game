--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Fieldstone golem belong, in body units from the
-- middle of the R15 part that carries them. server/Sculpture makes the meshes, by the same names.
local v = Vector3.new

return table.freeze({
	MassBack1 = { On = "UpperTorso", At = v(0.0317, -0.4518, 0.8422), Size = v(3.0564, 2.1064, 1.8731), From = v(0.000, -0.400, 0.600) }, -- 4200 triangles
	MassBelly1 = { On = "LowerTorso", At = v(-0.0232, -0.1578, -0.4465), Size = v(2.8483, 1.9471, 2.725), From = v(0.000, -0.200, -0.250) }, -- 4200 triangles
	MassHead1 = { On = "Head", At = v(0.0001, -0.1262, -1.0419), Size = v(2.1833, 1.7334, 1.2816), From = v(0.000, -0.000, -0.650) }, -- 4200 triangles
	MassLeftArm1 = { On = "LeftUpperArm", At = v(-0.4856, -0.2472, -0.0058), Size = v(1.6639, 1.1568, 1.582), From = v(-0.314, 0.033, -0.031) }, -- 1800 triangles
	MassLeftArm2 = { On = "LeftLowerArm", At = v(-0.7629, -0.374, -0.0953), Size = v(2.2209, 1.7595, 2.3206), From = v(-0.443, -0.262, -0.053) }, -- 3000 triangles
	MassLeftArm3 = { On = "LeftHand", At = v(-0.6962, -0.8235, -0.1542), Size = v(2.084, 1.526, 2.0402), From = v(-0.351, -0.666, -0.114) }, -- 3000 triangles
	MassLeftLeg1 = { On = "LeftUpperLeg", At = v(-0.2741, -0.3684, 0.2185), Size = v(1.5176, 1.0237, 1.2725), From = v(-0.128, -0.217, 0.261) }, -- 1800 triangles
	MassLeftLeg2 = { On = "LeftLowerLeg", At = v(-0.3791, -0.1434, -0.0868), Size = v(1.7749, 1.3636, 1.9275), From = v(-0.162, -0.145, -0.148) }, -- 3000 triangles
	MassLeftLeg3 = { On = "LeftFoot", At = v(-0.386, 0.0478, -0.2858), Size = v(1.7588, 0.5172, 2.2864), From = v(-0.193, 0.025, -0.211) }, -- 3000 triangles
	MassRightArm1 = { On = "RightUpperArm", At = v(0.4933, -0.27, -0.0075), Size = v(1.6722, 1.1355, 1.5753), From = v(0.305, -0.005, -0.025) }, -- 1800 triangles
	MassRightArm2 = { On = "RightLowerArm", At = v(0.7664, -0.3381, -0.0759), Size = v(2.2343, 1.7158, 2.2797), From = v(0.449, -0.278, -0.038) }, -- 3000 triangles
	MassRightArm3 = { On = "RightHand", At = v(0.6995, -0.8386, -0.1454), Size = v(1.9907, 1.5354, 2.0055), From = v(0.313, -0.655, -0.106) }, -- 3000 triangles
	MassRightLeg1 = { On = "RightUpperLeg", At = v(0.2635, -0.3235, 0.2426), Size = v(1.4251, 0.9672, 1.264), From = v(0.110, -0.236, 0.305) }, -- 1800 triangles
	MassRightLeg2 = { On = "RightLowerLeg", At = v(0.3482, -0.1561, -0.1266), Size = v(1.7274, 1.2822, 1.8826), From = v(0.124, -0.153, -0.137) }, -- 3000 triangles
	MassRightLeg3 = { On = "RightFoot", At = v(0.3778, 0.0479, -0.3024), Size = v(1.7337, 0.5215, 2.246), From = v(0.165, 0.031, -0.227) }, -- 3000 triangles
	MassBack2 = { On = "UpperTorso", At = v(-0.455, -0.1345, 1.8086), Size = v(1.9125, 0.5324, 1.3132), From = v(-0.455, -0.1345, 1.8086), Level = 2 }, -- 2600 triangles
	MassBack3 = { On = "UpperTorso", At = v(0.4928, -0.711, 1.7827), Size = v(2.2733, 0.6026, 1.3618), From = v(0.4928, -0.711, 1.7827), Level = 5 }, -- 2600 triangles
	MassBack4 = { On = "UpperTorso", At = v(-0.353, -1.2436, 1.5368), Size = v(2.0641, 0.5822, 1.3939), From = v(-0.353, -1.2436, 1.5368), Level = 8 }, -- 2600 triangles
	MassLeftArm4 = { On = "LeftLowerArm", At = v(-1.5859, -0.0493, -1.1829), Size = v(1.8556, 0.5696, 1.68), From = v(-1.5859, -0.0493, -1.1829), Level = 2 }, -- 2600 triangles
	MassLeftArm5 = { On = "LeftLowerArm", At = v(-1.9474, -0.6334, -0.7373), Size = v(1.3761, 0.5765, 2.0185), From = v(-1.9474, -0.6334, -0.7373), Level = 5 }, -- 2600 triangles
	MassLeftArm6 = { On = "LeftLowerArm", At = v(-1.5353, -1.1782, -1.2139), Size = v(2.1631, 0.6031, 1.2984), From = v(-1.5353, -1.1782, -1.2139), Level = 8 }, -- 2600 triangles
	MassRightArm4 = { On = "RightLowerArm", At = v(1.5859, -0.0493, -1.1829), Size = v(1.8556, 0.5696, 1.68), From = v(1.5859, -0.0493, -1.1829), Level = 2 }, -- 2600 triangles
	MassRightArm5 = { On = "RightLowerArm", At = v(1.9474, -0.6334, -0.7373), Size = v(1.3761, 0.5765, 2.0185), From = v(1.9474, -0.6334, -0.7373), Level = 5 }, -- 2600 triangles
	MassRightArm6 = { On = "RightLowerArm", At = v(1.5353, -1.1782, -1.2139), Size = v(2.1631, 0.6031, 1.2984), From = v(1.5353, -1.1782, -1.2139), Level = 8 }, -- 2600 triangles
})
