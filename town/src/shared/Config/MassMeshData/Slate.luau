--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Slate golem belong, in body units from the
-- middle of the R15 part that carries them. server/Sculpture makes the meshes, by the same names.
local v = Vector3.new

return table.freeze({
	MassBelly1 = {
		On = "LowerTorso",
		At = v(-0.0082, -0.1735, -0.4356),
		Size = v(2.874, 1.9257, 2.7173),
		From = v(0.000, -0.200, -0.250),
	}, -- 4200 triangles
	MassHead1 = {
		On = "Head",
		At = v(0.0227, -0.1109, -1.0277),
		Size = v(2.1915, 1.6712, 1.2768),
		From = v(0.000, -0.000, -0.650),
	}, -- 4200 triangles
	MassLeftArm1 = {
		On = "LeftUpperArm",
		At = v(-0.479, -0.2567, -0.0224),
		Size = v(1.7007, 1.107, 1.6055),
		From = v(-0.300, 0.040, -0.035),
	}, -- 1800 triangles
	MassLeftArm2 = {
		On = "LeftLowerArm",
		At = v(-0.8032, -0.3773, -0.0887),
		Size = v(2.3686, 1.7904, 2.2985),
		From = v(-0.471, -0.262, -0.055),
	}, -- 3000 triangles
	MassLeftArm3 = {
		On = "LeftHand",
		At = v(-0.6965, -0.8062, -0.1673),
		Size = v(2.094, 1.5216, 2.074),
		From = v(-0.370, -0.619, -0.133),
	}, -- 3000 triangles
	MassLeftLeg1 = {
		On = "LeftUpperLeg",
		At = v(-0.2755, -0.354, 0.2271),
		Size = v(1.4686, 1.0048, 1.3016),
		From = v(-0.121, -0.233, 0.294),
	}, -- 1798 triangles
	MassLeftLeg2 = {
		On = "LeftLowerLeg",
		At = v(-0.368, -0.1266, -0.1098),
		Size = v(1.7608, 1.3791, 1.9803),
		From = v(-0.183, -0.154, -0.145),
	}, -- 3000 triangles
	MassLeftLeg3 = {
		On = "LeftFoot",
		At = v(-0.3784, 0.0562, -0.2995),
		Size = v(1.7845, 0.5372, 2.2274),
		From = v(-0.174, 0.054, -0.192),
	}, -- 3000 triangles
	MassRightArm1 = {
		On = "RightUpperArm",
		At = v(0.492, -0.2649, -0.0099),
		Size = v(1.6497, 1.0943, 1.6348),
		From = v(0.311, 0.020, -0.016),
	}, -- 1800 triangles
	MassRightArm2 = {
		On = "RightLowerArm",
		At = v(0.7422, -0.3463, -0.0665),
		Size = v(2.2415, 1.7108, 2.3016),
		From = v(0.492, -0.262, -0.032),
	}, -- 3000 triangles
	MassRightArm3 = {
		On = "RightHand",
		At = v(0.7211, -0.8179, -0.1472),
		Size = v(2.0852, 1.4843, 2.0542),
		From = v(0.364, -0.615, -0.146),
	}, -- 3000 triangles
	MassRightLeg1 = {
		On = "RightUpperLeg",
		At = v(0.27, -0.3603, 0.3014),
		Size = v(1.4734, 1.0355, 1.2348),
		From = v(0.090, -0.231, 0.300),
	}, -- 1800 triangles
	MassRightLeg2 = {
		On = "RightLowerLeg",
		At = v(0.3702, -0.1293, -0.1006),
		Size = v(1.8003, 1.2874, 1.9652),
		From = v(0.146, -0.161, -0.145),
	}, -- 3000 triangles
	MassRightLeg3 = {
		On = "RightFoot",
		At = v(0.3696, 0.0595, -0.3137),
		Size = v(1.769, 0.543, 2.3378),
		From = v(0.181, 0.049, -0.238),
	}, -- 3000 triangles
})
