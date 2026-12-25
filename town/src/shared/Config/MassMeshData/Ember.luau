--!strict
-- Written by art/golem/export.py: where the meshes of a sculpted Ember golem belong, in body units from the
-- middle of the R15 part that carries them. server/Sculpture makes the meshes, by the same names.
local v = Vector3.new

return table.freeze({
	MassBelly1 = {
		On = "LowerTorso",
		At = v(0.0486, -0.1568, -0.4598),
		Size = v(2.8452, 1.9645, 2.7706),
		From = v(0.000, -0.200, -0.250),
	}, -- 4200 triangles
	MassHead1 = {
		On = "Head",
		At = v(-0.0131, -0.1623, -1.0482),
		Size = v(2.1542, 1.6895, 1.2241),
		From = v(0.000, -0.000, -0.650),
	}, -- 4200 triangles
	MassLeftArm1 = {
		On = "LeftUpperArm",
		At = v(-0.4654, -0.2636, 0.0183),
		Size = v(1.6704, 1.1635, 1.5643),
		From = v(-0.310, 0.009, -0.016),
	}, -- 1800 triangles
	MassLeftArm2 = {
		On = "LeftLowerArm",
		At = v(-0.7736, -0.3784, -0.0655),
		Size = v(2.2622, 1.7759, 2.2547),
		From = v(-0.463, -0.280, -0.018),
	}, -- 3000 triangles
	MassLeftArm3 = {
		On = "LeftHand",
		At = v(-0.6818, -0.8404, -0.1429),
		Size = v(2.0619, 1.5428, 2.0447),
		From = v(-0.370, -0.613, -0.136),
	}, -- 3000 triangles
	MassLeftLeg1 = {
		On = "LeftUpperLeg",
		At = v(-0.2527, -0.3532, 0.1916),
		Size = v(1.426, 1.0334, 1.2076),
		From = v(-0.104, -0.238, 0.273),
	}, -- 1800 triangles
	MassLeftLeg2 = {
		On = "LeftLowerLeg",
		At = v(-0.3502, -0.1262, -0.1043),
		Size = v(1.7412, 1.3184, 1.9672),
		From = v(-0.184, -0.153, -0.139),
	}, -- 3000 triangles
	MassLeftLeg3 = {
		On = "LeftFoot",
		At = v(-0.3617, 0.0585, -0.2806),
		Size = v(1.7735, 0.5432, 2.263),
		From = v(-0.195, 0.045, -0.223),
	}, -- 3000 triangles
	MassRightArm1 = {
		On = "RightUpperArm",
		At = v(0.503, -0.2836, -0.0391),
		Size = v(1.67, 1.1434, 1.558),
		From = v(0.323, 0.034, 0.011),
	}, -- 1800 triangles
	MassRightArm2 = {
		On = "RightLowerArm",
		At = v(0.7976, -0.3471, -0.084),
		Size = v(2.3185, 1.7496, 2.3516),
		From = v(0.494, -0.282, -0.029),
	}, -- 3000 triangles
	MassRightArm3 = {
		On = "RightHand",
		At = v(0.6901, -0.8442, -0.1508),
		Size = v(2.0807, 1.565, 2.0022),
		From = v(0.351, -0.631, -0.121),
	}, -- 3000 triangles
	MassRightLeg1 = {
		On = "RightUpperLeg",
		At = v(0.2353, -0.3328, 0.2702),
		Size = v(1.4229, 0.9945, 1.2524),
		From = v(0.098, -0.255, 0.275),
	}, -- 1800 triangles
	MassRightLeg2 = {
		On = "RightLowerLeg",
		At = v(0.3584, -0.1662, -0.1187),
		Size = v(1.799, 1.3156, 1.9726),
		From = v(0.130, -0.146, -0.112),
	}, -- 2998 triangles
	MassRightLeg3 = {
		On = "RightFoot",
		At = v(0.3651, 0.0509, -0.2987),
		Size = v(1.821, 0.5277, 2.2557),
		From = v(0.166, 0.049, -0.221),
	}, -- 3000 triangles
})
