--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Slate golem belong, in body units from the
-- middle of the R15 part that carries them. server/Sculpture makes the meshes, by the same names.
local v = Vector3.new

return table.freeze({
	MassBack1 = { On = "UpperTorso", At = v(0.039, -0.4412, 0.8039), Size = v(2.9402, 2.1419, 1.8283), From = v(0.000, -0.400, 0.600) }, -- 4200 triangles
	MassBelly1 = { On = "LowerTorso", At = v(0.0486, -0.1532, -0.4598), Size = v(2.8452, 1.9646, 2.7706), From = v(0.000, -0.200, -0.250) }, -- 4200 triangles
	MassHead1 = { On = "Head", At = v(-0.013, -0.1623, -1.0482), Size = v(2.1541, 1.6895, 1.2241), From = v(0.000, -0.000, -0.650) }, -- 4200 triangles
	MassLeftArm1 = { On = "LeftUpperArm", At = v(-0.4654, -0.2636, 0.0213), Size = v(1.6704, 1.1635, 1.5582), From = v(-0.300, 0.041, -0.033) }, -- 1800 triangles
	MassLeftArm2 = { On = "LeftLowerArm", At = v(-0.7744, -0.3784, -0.0634), Size = v(2.2605, 1.7759, 2.259), From = v(-0.471, -0.262, -0.055) }, -- 3000 triangles
	MassLeftArm3 = { On = "LeftHand", At = v(-0.6818, -0.8404, -0.1376), Size = v(2.0619, 1.5428, 2.0342), From = v(-0.370, -0.619, -0.133) }, -- 3000 triangles
	MassLeftLeg1 = { On = "LeftUpperLeg", At = v(-0.2508, -0.3532, 0.1916), Size = v(1.4297, 1.0334, 1.2076), From = v(-0.121, -0.233, 0.294) }, -- 1800 triangles
	MassLeftLeg2 = { On = "LeftLowerLeg", At = v(-0.3502, -0.1262, -0.1043), Size = v(1.7412, 1.3184, 1.9672), From = v(-0.183, -0.154, -0.145) }, -- 3000 triangles
	MassLeftLeg3 = { On = "LeftFoot", At = v(-0.3617, 0.0585, -0.2806), Size = v(1.7735, 0.5432, 2.263), From = v(-0.174, 0.054, -0.192) }, -- 3000 triangles
	MassRightArm1 = { On = "RightUpperArm", At = v(0.503, -0.2836, -0.0391), Size = v(1.67, 1.1434, 1.558), From = v(0.311, 0.020, -0.016) }, -- 1800 triangles
	MassRightArm2 = { On = "RightLowerArm", At = v(0.7968, -0.3456, -0.084), Size = v(2.3169, 1.7465, 2.3516), From = v(0.492, -0.262, -0.032) }, -- 3000 triangles
	MassRightArm3 = { On = "RightHand", At = v(0.6938, -0.8442, -0.1508), Size = v(2.0733, 1.565, 2.0022), From = v(0.364, -0.615, -0.146) }, -- 3000 triangles
	MassRightLeg1 = { On = "RightUpperLeg", At = v(0.2353, -0.3328, 0.2711), Size = v(1.4229, 0.9945, 1.2541), From = v(0.090, -0.231, 0.300) }, -- 1800 triangles
	MassRightLeg2 = { On = "RightLowerLeg", At = v(0.3584, -0.1666, -0.1158), Size = v(1.799, 1.3147, 1.9785), From = v(0.146, -0.161, -0.145) }, -- 3000 triangles
	MassRightLeg3 = { On = "RightFoot", At = v(0.3631, 0.0515, -0.2987), Size = v(1.817, 0.5266, 2.2557), From = v(0.181, 0.049, -0.238) }, -- 3000 triangles
	MassBack2 = { On = "UpperTorso", At = v(-0.4495, -0.1704, 1.7724), Size = v(1.9408, 0.6009, 1.3587), From = v(-0.4495, -0.1704, 1.7724), Level = 2 }, -- 2600 triangles
	MassBack3 = { On = "UpperTorso", At = v(0.5068, -0.716, 1.726), Size = v(2.2677, 0.6168, 1.4522), From = v(0.5068, -0.716, 1.726), Level = 5 }, -- 2600 triangles
	MassBack4 = { On = "UpperTorso", At = v(-0.3632, -1.2525, 1.5561), Size = v(2.0604, 0.6267, 1.496), From = v(-0.3632, -1.2525, 1.5561), Level = 8 }, -- 2600 triangles
	MassLeftArm4 = { On = "LeftLowerArm", At = v(-1.5421, -0.0503, -1.2418), Size = v(1.7681, 0.5573, 1.7779), From = v(-1.5421, -0.0503, -1.2418), Level = 2 }, -- 2600 triangles
	MassLeftArm5 = { On = "LeftLowerArm", At = v(-1.9834, -0.6506, -0.8127), Size = v(1.373, 0.6187, 2.116), From = v(-1.9834, -0.6506, -0.8127), Level = 5 }, -- 2600 triangles
	MassLeftArm6 = { On = "LeftLowerArm", At = v(-1.4998, -1.1934, -1.2692), Size = v(1.9769, 0.6387, 1.2832), From = v(-1.4998, -1.1934, -1.2692), Level = 8 }, -- 2600 triangles
	MassRightArm4 = { On = "RightLowerArm", At = v(1.5421, -0.0503, -1.2418), Size = v(1.7681, 0.5573, 1.7779), From = v(1.5421, -0.0503, -1.2418), Level = 2 }, -- 2600 triangles
	MassRightArm5 = { On = "RightLowerArm", At = v(1.9834, -0.6506, -0.8127), Size = v(1.373, 0.6187, 2.116), From = v(1.9834, -0.6506, -0.8127), Level = 5 }, -- 2600 triangles
	MassRightArm6 = { On = "RightLowerArm", At = v(1.4998, -1.1934, -1.2692), Size = v(1.9769, 0.6387, 1.2832), From = v(1.4998, -1.1934, -1.2692), Level = 8 }, -- 2600 triangles
})
