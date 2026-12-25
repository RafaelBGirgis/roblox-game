--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Crystal golem belong, in body units from the
-- middle of the R15 part that carries them. server/Sculpture makes the meshes, by the same names.
local v = Vector3.new

return table.freeze({
	MassBelly1 = {
		On = "LowerTorso",
		At = v(-0.011, -0.1426, -0.4779),
		Size = v(2.9974, 2.0704, 2.8259),
		From = v(0.000, -0.200, -0.250),
	}, -- 4200 triangles
	MassHead1 = {
		On = "Head",
		At = v(-0.0108, -0.1318, -1.0728),
		Size = v(2.2315, 1.7942, 1.3746),
		From = v(0.000, -0.000, -0.650),
	}, -- 4200 triangles
	MassLeftArm1 = {
		On = "LeftUpperArm",
		At = v(-0.51, -0.2579, 0.0238),
		Size = v(1.731, 1.2349, 1.5703),
		From = v(-0.309, 0.012, -0.029),
	}, -- 1800 triangles
	MassLeftArm2 = {
		On = "LeftLowerArm",
		At = v(-0.7885, -0.3742, -0.093),
		Size = v(2.3526, 1.8584, 2.3514),
		From = v(-0.469, -0.284, -0.015),
	}, -- 3000 triangles
	MassLeftArm3 = {
		On = "LeftHand",
		At = v(-0.7092, -0.8482, -0.1658),
		Size = v(2.1637, 1.6371, 2.1248),
		From = v(-0.344, -0.657, -0.123),
	}, -- 3000 triangles
	MassLeftLeg1 = {
		On = "LeftUpperLeg",
		At = v(-0.3182, -0.3161, 0.2472),
		Size = v(1.4039, 1.0872, 1.2829),
		From = v(-0.123, -0.216, 0.302),
	}, -- 1800 triangles
	MassLeftLeg2 = {
		On = "LeftLowerLeg",
		At = v(-0.4033, -0.1464, -0.0967),
		Size = v(1.8077, 1.4201, 1.9515),
		From = v(-0.121, -0.135, -0.133),
	}, -- 3000 triangles
	MassLeftLeg3 = {
		On = "LeftFoot",
		At = v(-0.399, 0.0727, -0.3238),
		Size = v(1.8457, 0.5768, 2.3489),
		From = v(-0.193, 0.063, -0.202),
	}, -- 3000 triangles
	MassRightArm1 = {
		On = "RightUpperArm",
		At = v(0.4918, -0.2482, 0.0232),
		Size = v(1.7468, 1.2114, 1.6656),
		From = v(0.329, 0.020, -0.031),
	}, -- 1800 triangles
	MassRightArm2 = {
		On = "RightLowerArm",
		At = v(0.8104, -0.3419, -0.1102),
		Size = v(2.3475, 1.7587, 2.415),
		From = v(0.442, -0.289, -0.032),
	}, -- 3000 triangles
	MassRightArm3 = {
		On = "RightHand",
		At = v(0.69, -0.8545, -0.1496),
		Size = v(2.1212, 1.6108, 2.1312),
		From = v(0.367, -0.650, -0.084),
	}, -- 3000 triangles
	MassRightLeg1 = {
		On = "RightUpperLeg",
		At = v(0.316, -0.3524, 0.2031),
		Size = v(1.4343, 1.1202, 1.2738),
		From = v(0.119, -0.226, 0.269),
	}, -- 1800 triangles
	MassRightLeg2 = {
		On = "RightLowerLeg",
		At = v(0.434, -0.1412, -0.1517),
		Size = v(1.7536, 1.3849, 2.0962),
		From = v(0.091, -0.151, -0.121),
	}, -- 3000 triangles
	MassRightLeg3 = {
		On = "RightFoot",
		At = v(0.4005, 0.0719, -0.3122),
		Size = v(1.8021, 0.5673, 2.39),
		From = v(0.196, 0.056, -0.206),
	}, -- 3000 triangles
})
