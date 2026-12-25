--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Clay golem belong, in body units from the
-- middle of the R15 part that carries them. server/Sculpture makes the meshes, by the same names.
local v = Vector3.new

return table.freeze({
	MassBack1 = { On = "UpperTorso", At = v(0.0013, -0.4445, 0.8306), Size = v(3.016, 2.077, 1.8126), From = v(0.000, -0.400, 0.600) }, -- 4200 triangles
	MassBelly1 = { On = "LowerTorso", At = v(0.0049, -0.1555, -0.4451), Size = v(2.8069, 2.0036, 2.6701), From = v(0.000, -0.200, -0.250) }, -- 4200 triangles
	MassHead1 = { On = "Head", At = v(-0.0103, -0.1205, -1.074), Size = v(2.1212, 1.7156, 1.2398), From = v(0.000, -0.000, -0.650) }, -- 4120 triangles
	MassLeftArm1 = { On = "LeftUpperArm", At = v(-0.4883, -0.2578, -0.0127), Size = v(1.6664, 1.0911, 1.5877), From = v(-0.307, 0.015, -0.053) }, -- 1800 triangles
	MassLeftArm2 = { On = "LeftLowerArm", At = v(-0.7907, -0.357, -0.1106), Size = v(2.2857, 1.6827, 2.3015), From = v(-0.474, -0.295, -0.038) }, -- 3000 triangles
	MassLeftArm3 = { On = "LeftHand", At = v(-0.6912, -0.8517, -0.165), Size = v(2.0234, 1.4944, 2.0451), From = v(-0.333, -0.648, -0.129) }, -- 3000 triangles
	MassLeftLeg1 = { On = "LeftUpperLeg", At = v(-0.2784, -0.3631, 0.2459), Size = v(1.4105, 0.9268, 1.2052), From = v(-0.112, -0.265, 0.250) }, -- 1760 triangles
	MassLeftLeg2 = { On = "LeftLowerLeg", At = v(-0.311, -0.1465, -0.1085), Size = v(1.7951, 1.2589, 1.8699), From = v(-0.154, -0.153, -0.124) }, -- 3000 triangles
	MassLeftLeg3 = { On = "LeftFoot", At = v(-0.3775, 0.0521, -0.3119), Size = v(1.7113, 0.524, 2.229), From = v(-0.209, 0.043, -0.215) }, -- 3000 triangles
	MassRightArm1 = { On = "RightUpperArm", At = v(0.479, -0.2602, 0.0033), Size = v(1.6018, 1.0688, 1.5581), From = v(0.328, 0.038, 0.020) }, -- 1800 triangles
	MassRightArm2 = { On = "RightLowerArm", At = v(0.7976, -0.3814, -0.0938), Size = v(2.219, 1.6807, 2.3305), From = v(0.474, -0.282, -0.041) }, -- 3000 triangles
	MassRightArm3 = { On = "RightHand", At = v(0.694, -0.8337, -0.151), Size = v(1.9841, 1.4835, 2.0184), From = v(0.353, -0.628, -0.097) }, -- 3000 triangles
	MassRightLeg1 = { On = "RightUpperLeg", At = v(0.2854, -0.3491, 0.215), Size = v(1.3897, 0.8979, 1.1901), From = v(0.137, -0.230, 0.298) }, -- 1792 triangles
	MassRightLeg2 = { On = "RightLowerLeg", At = v(0.3194, -0.1327, -0.1004), Size = v(1.8066, 1.2231, 1.9442), From = v(0.105, -0.135, -0.136) }, -- 3000 triangles
	MassRightLeg3 = { On = "RightFoot", At = v(0.3832, 0.0432, -0.2993), Size = v(1.7265, 0.5061, 2.2886), From = v(0.180, 0.033, -0.218) }, -- 3000 triangles
})
