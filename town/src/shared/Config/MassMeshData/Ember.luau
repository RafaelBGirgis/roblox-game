--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Ember golem belong, in body units from the
-- middle of the R15 part that carries them. server/Sculpture makes the meshes, by the same names.
local v = Vector3.new

return table.freeze({
	MassBack1 = { On = "UpperTorso", At = v(0.039, -0.4412, 0.8039), Size = v(2.9402, 2.1419, 1.8283), From = v(0.000, -0.400, 0.600) }, -- 4200 triangles
	MassBelly1 = { On = "LowerTorso", At = v(0.0486, -0.1532, -0.4598), Size = v(2.8452, 1.9646, 2.7706), From = v(0.000, -0.200, -0.250) }, -- 4200 triangles
	MassHead1 = { On = "Head", At = v(-0.013, -0.1623, -1.0482), Size = v(2.1541, 1.6895, 1.2241), From = v(0.000, -0.000, -0.650) }, -- 4200 triangles
	MassLeftArm1 = { On = "LeftUpperArm", At = v(-0.4654, -0.2636, 0.0213), Size = v(1.6704, 1.1635, 1.5582), From = v(-0.310, 0.010, -0.016) }, -- 1800 triangles
	MassLeftArm2 = { On = "LeftLowerArm", At = v(-0.7744, -0.3784, -0.0634), Size = v(2.2605, 1.7759, 2.259), From = v(-0.463, -0.280, -0.018) }, -- 3000 triangles
	MassLeftArm3 = { On = "LeftHand", At = v(-0.6818, -0.8404, -0.1376), Size = v(2.0619, 1.5428, 2.0342), From = v(-0.370, -0.613, -0.136) }, -- 3000 triangles
	MassLeftLeg1 = { On = "LeftUpperLeg", At = v(-0.2508, -0.3532, 0.1916), Size = v(1.4297, 1.0334, 1.2076), From = v(-0.104, -0.238, 0.273) }, -- 1800 triangles
	MassLeftLeg2 = { On = "LeftLowerLeg", At = v(-0.3502, -0.1262, -0.1043), Size = v(1.7412, 1.3184, 1.9672), From = v(-0.184, -0.153, -0.139) }, -- 3000 triangles
	MassLeftLeg3 = { On = "LeftFoot", At = v(-0.3617, 0.0585, -0.2806), Size = v(1.7735, 0.5432, 2.263), From = v(-0.195, 0.045, -0.223) }, -- 3000 triangles
	MassRightArm1 = { On = "RightUpperArm", At = v(0.503, -0.2836, -0.0391), Size = v(1.67, 1.1434, 1.558), From = v(0.323, 0.034, 0.011) }, -- 1800 triangles
	MassRightArm2 = { On = "RightLowerArm", At = v(0.7968, -0.3456, -0.084), Size = v(2.3169, 1.7465, 2.3516), From = v(0.494, -0.282, -0.029) }, -- 3000 triangles
	MassRightArm3 = { On = "RightHand", At = v(0.6938, -0.8442, -0.1508), Size = v(2.0733, 1.565, 2.0022), From = v(0.351, -0.631, -0.121) }, -- 3000 triangles
	MassRightLeg1 = { On = "RightUpperLeg", At = v(0.2353, -0.3328, 0.2711), Size = v(1.4229, 0.9945, 1.2541), From = v(0.098, -0.255, 0.275) }, -- 1800 triangles
	MassRightLeg2 = { On = "RightLowerLeg", At = v(0.3584, -0.1666, -0.1158), Size = v(1.799, 1.3147, 1.9785), From = v(0.130, -0.146, -0.112) }, -- 3000 triangles
	MassRightLeg3 = { On = "RightFoot", At = v(0.3631, 0.0515, -0.2987), Size = v(1.817, 0.5266, 2.2557), From = v(0.166, 0.049, -0.221) }, -- 3000 triangles
	MassBack2 = { On = "UpperTorso", At = v(-0.4495, -0.1471, 1.8181), Size = v(1.8889, 0.5535, 1.3323), From = v(-0.4495, -0.1471, 1.8181), Level = 2 }, -- 2600 triangles
	MassBack3 = { On = "UpperTorso", At = v(0.4265, -0.6891, 1.7954), Size = v(2.2621, 0.5655, 1.2404), From = v(0.4265, -0.6891, 1.7954), Level = 5 }, -- 2600 triangles
	MassBack4 = { On = "UpperTorso", At = v(-0.3438, -1.2442, 1.5048), Size = v(2.1209, 0.6104, 1.4081), From = v(-0.3438, -1.2442, 1.5048), Level = 8 }, -- 2600 triangles
	MassLeftArm4 = { On = "LeftLowerArm", At = v(-1.5935, -0.0399, -1.2305), Size = v(1.87, 0.6732, 1.7587), From = v(-1.5935, -0.0399, -1.2305), Level = 2 }, -- 2600 triangles
	MassLeftArm5 = { On = "LeftLowerArm", At = v(-1.996, -0.606, -0.7803), Size = v(1.3997, 0.6083, 2.0511), From = v(-1.996, -0.606, -0.7803), Level = 5 }, -- 2600 triangles
	MassLeftArm6 = { On = "LeftLowerArm", At = v(-1.5256, -1.1739, -1.2732), Size = v(2.0281, 0.5965, 1.3017), From = v(-1.5256, -1.1739, -1.2732), Level = 8 }, -- 2600 triangles
	MassRightArm4 = { On = "RightLowerArm", At = v(1.5935, -0.0399, -1.2305), Size = v(1.87, 0.6732, 1.7587), From = v(1.5935, -0.0399, -1.2305), Level = 2 }, -- 2600 triangles
	MassRightArm5 = { On = "RightLowerArm", At = v(1.996, -0.606, -0.7803), Size = v(1.3997, 0.6083, 2.0511), From = v(1.996, -0.606, -0.7803), Level = 5 }, -- 2600 triangles
	MassRightArm6 = { On = "RightLowerArm", At = v(1.5256, -1.1739, -1.2732), Size = v(2.0281, 0.5965, 1.3017), From = v(1.5256, -1.1739, -1.2732), Level = 8 }, -- 2600 triangles
})
