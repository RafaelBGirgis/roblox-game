--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Fieldstone golem belong, in body units from the
-- middle of the R15 part that carries them. server/Sculpture makes the meshes, by the same names.
local v = Vector3.new

return table.freeze({
	MassBelly1 = {
		On = "LowerTorso",
		At = v(-0.0232, -0.1578, -0.4447),
		Size = v(2.8483, 1.9471, 2.7286),
		From = v(0.000, -0.200, -0.250),
	}, -- 4200 triangles
	MassHead1 = {
		On = "Head",
		At = v(0.0001, -0.1259, -1.0388),
		Size = v(2.1833, 1.7328, 1.2753),
		From = v(0.000, -0.000, -0.650),
	}, -- 4200 triangles
	MassLeftArm1 = {
		On = "LeftUpperArm",
		At = v(-0.4856, -0.2472, -0.0058),
		Size = v(1.6639, 1.1568, 1.582),
		From = v(-0.314, 0.034, -0.031),
	}, -- 1800 triangles
	MassLeftArm2 = {
		On = "LeftLowerArm",
		At = v(-0.7629, -0.374, -0.0953),
		Size = v(2.2209, 1.7595, 2.3206),
		From = v(-0.443, -0.262, -0.053),
	}, -- 3000 triangles
	MassLeftArm3 = {
		On = "LeftHand",
		At = v(-0.695, -0.8235, -0.1557),
		Size = v(2.0801, 1.526, 2.0373),
		From = v(-0.351, -0.666, -0.114),
	}, -- 3000 triangles
	MassLeftLeg1 = {
		On = "LeftUpperLeg",
		At = v(-0.2748, -0.3684, 0.2185),
		Size = v(1.5162, 1.0237, 1.2725),
		From = v(-0.128, -0.217, 0.261),
	}, -- 1800 triangles
	MassLeftLeg2 = {
		On = "LeftLowerLeg",
		At = v(-0.3749, -0.1427, -0.0868),
		Size = v(1.7785, 1.3674, 1.9275),
		From = v(-0.162, -0.145, -0.148),
	}, -- 3000 triangles
	MassLeftLeg3 = {
		On = "LeftFoot",
		At = v(-0.3862, 0.0474, -0.2858),
		Size = v(1.7584, 0.518, 2.2864),
		From = v(-0.193, 0.025, -0.211),
	}, -- 3000 triangles
	MassRightArm1 = {
		On = "RightUpperArm",
		At = v(0.4941, -0.2715, -0.0074),
		Size = v(1.6707, 1.1351, 1.5756),
		From = v(0.305, -0.005, -0.025),
	}, -- 1800 triangles
	MassRightArm2 = {
		On = "RightLowerArm",
		At = v(0.7664, -0.3381, -0.0759),
		Size = v(2.2343, 1.7158, 2.2797),
		From = v(0.449, -0.278, -0.038),
	}, -- 3000 triangles
	MassRightArm3 = {
		On = "RightHand",
		At = v(0.6995, -0.8377, -0.1454),
		Size = v(1.9907, 1.5337, 2.0055),
		From = v(0.313, -0.655, -0.106),
	}, -- 3000 triangles
	MassRightLeg1 = {
		On = "RightUpperLeg",
		At = v(0.2635, -0.3235, 0.2433),
		Size = v(1.4251, 0.9672, 1.2626),
		From = v(0.110, -0.236, 0.305),
	}, -- 1800 triangles
	MassRightLeg2 = {
		On = "RightLowerLeg",
		At = v(0.3482, -0.1562, -0.1278),
		Size = v(1.7274, 1.2818, 1.8849),
		From = v(0.124, -0.153, -0.137),
	}, -- 3000 triangles
	MassRightLeg3 = {
		On = "RightFoot",
		At = v(0.3778, 0.0479, -0.3024),
		Size = v(1.7337, 0.5215, 2.246),
		From = v(0.165, 0.031, -0.227),
	}, -- 3000 triangles
})
