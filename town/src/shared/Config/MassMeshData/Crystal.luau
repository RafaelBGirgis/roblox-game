--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Crystal golem belong, in body units from the
-- middle of the R15 part that carries them. server/Sculpture makes the meshes, by the same names.
local v = Vector3.new

return table.freeze({
	MassBack1 = { On = "UpperTorso", At = v(0.039, -0.4412, 0.8039), Size = v(2.9402, 2.1419, 1.8283), From = v(0.000, -0.400, 0.600) }, -- 4200 triangles
	MassBelly1 = { On = "LowerTorso", At = v(0.0486, -0.1532, -0.4598), Size = v(2.8452, 1.9646, 2.7706), From = v(0.000, -0.200, -0.250) }, -- 4200 triangles
	MassHead1 = { On = "Head", At = v(-0.013, -0.1623, -1.0482), Size = v(2.1541, 1.6895, 1.2241), From = v(0.000, -0.000, -0.650) }, -- 4200 triangles
	MassLeftArm1 = { On = "LeftUpperArm", At = v(-0.4654, -0.2636, 0.0213), Size = v(1.6704, 1.1635, 1.5582), From = v(-0.309, 0.011, -0.029) }, -- 1800 triangles
	MassLeftArm2 = { On = "LeftLowerArm", At = v(-0.7744, -0.3784, -0.0634), Size = v(2.2605, 1.7759, 2.259), From = v(-0.469, -0.284, -0.015) }, -- 3000 triangles
	MassLeftArm3 = { On = "LeftHand", At = v(-0.6818, -0.8404, -0.1376), Size = v(2.0619, 1.5428, 2.0342), From = v(-0.344, -0.657, -0.123) }, -- 3000 triangles
	MassLeftLeg1 = { On = "LeftUpperLeg", At = v(-0.2508, -0.3532, 0.1916), Size = v(1.4297, 1.0334, 1.2076), From = v(-0.123, -0.216, 0.302) }, -- 1800 triangles
	MassLeftLeg2 = { On = "LeftLowerLeg", At = v(-0.3502, -0.1262, -0.1043), Size = v(1.7412, 1.3184, 1.9672), From = v(-0.121, -0.135, -0.133) }, -- 3000 triangles
	MassLeftLeg3 = { On = "LeftFoot", At = v(-0.3617, 0.0585, -0.2806), Size = v(1.7735, 0.5432, 2.263), From = v(-0.193, 0.063, -0.202) }, -- 3000 triangles
	MassRightArm1 = { On = "RightUpperArm", At = v(0.503, -0.2836, -0.0391), Size = v(1.67, 1.1434, 1.558), From = v(0.329, 0.020, -0.031) }, -- 1800 triangles
	MassRightArm2 = { On = "RightLowerArm", At = v(0.7968, -0.3456, -0.084), Size = v(2.3169, 1.7465, 2.3516), From = v(0.442, -0.289, -0.032) }, -- 3000 triangles
	MassRightArm3 = { On = "RightHand", At = v(0.6938, -0.8442, -0.1508), Size = v(2.0733, 1.565, 2.0022), From = v(0.367, -0.650, -0.084) }, -- 3000 triangles
	MassRightLeg1 = { On = "RightUpperLeg", At = v(0.2353, -0.3328, 0.2711), Size = v(1.4229, 0.9945, 1.2541), From = v(0.119, -0.226, 0.269) }, -- 1800 triangles
	MassRightLeg2 = { On = "RightLowerLeg", At = v(0.3584, -0.1666, -0.1158), Size = v(1.799, 1.3147, 1.9785), From = v(0.091, -0.151, -0.121) }, -- 3000 triangles
	MassRightLeg3 = { On = "RightFoot", At = v(0.3631, 0.0515, -0.2987), Size = v(1.817, 0.5266, 2.2557), From = v(0.196, 0.056, -0.206) }, -- 3000 triangles
	MassBack2 = { On = "UpperTorso", At = v(-0.4232, -0.1727, 1.7965), Size = v(2.0596, 0.6664, 1.3042), From = v(-0.4232, -0.1727, 1.7965), Level = 2 }, -- 2600 triangles
	MassBack3 = { On = "UpperTorso", At = v(0.4402, -0.7128, 1.8055), Size = v(2.2736, 0.6735, 1.3502), From = v(0.4402, -0.7128, 1.8055), Level = 5 }, -- 2600 triangles
	MassBack4 = { On = "UpperTorso", At = v(-0.3498, -1.2276, 1.5047), Size = v(2.1093, 0.663, 1.4814), From = v(-0.3498, -1.2276, 1.5047), Level = 8 }, -- 2600 triangles
	MassLeftArm4 = { On = "LeftLowerArm", At = v(-1.607, -0.027, -1.1846), Size = v(1.8789, 0.6515, 1.6626), From = v(-1.607, -0.027, -1.1846), Level = 2 }, -- 2600 triangles
	MassLeftArm5 = { On = "LeftLowerArm", At = v(-2.061, -0.633, -0.7603), Size = v(1.4877, 0.7106, 1.9348), From = v(-2.061, -0.633, -0.7603), Level = 5 }, -- 2600 triangles
	MassLeftArm6 = { On = "LeftLowerArm", At = v(-1.5495, -1.1797, -1.3202), Size = v(2.0756, 0.6436, 1.3914), From = v(-1.5495, -1.1797, -1.3202), Level = 8 }, -- 2600 triangles
	MassRightArm4 = { On = "RightLowerArm", At = v(1.607, -0.027, -1.1846), Size = v(1.8789, 0.6515, 1.6626), From = v(1.607, -0.027, -1.1846), Level = 2 }, -- 2600 triangles
	MassRightArm5 = { On = "RightLowerArm", At = v(2.061, -0.633, -0.7603), Size = v(1.4877, 0.7106, 1.9348), From = v(2.061, -0.633, -0.7603), Level = 5 }, -- 2600 triangles
	MassRightArm6 = { On = "RightLowerArm", At = v(1.5495, -1.1797, -1.3202), Size = v(2.0756, 0.6436, 1.3914), From = v(1.5495, -1.1797, -1.3202), Level = 8 }, -- 2600 triangles
})
