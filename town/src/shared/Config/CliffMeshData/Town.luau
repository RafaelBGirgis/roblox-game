--!strict
-- Written by art/golem/cliffs.py: what stands on the ledges of a cliff village.
local v = Vector3.new

return table.freeze({
	Homes1 = { At = v(0.0041, -0.0817, -0.1079), Size = v(0.4839, 0.6123, 0.2963) }, -- 1500 triangles, light 216
	Homes2 = { At = v(-0.0058, -0.0852, -0.1079), Size = v(0.4752, 0.6053, 0.2963) }, -- 1499 triangles, light 216
	Homes3 = { At = v(0.0033, -0.0884, -0.1079), Size = v(0.4716, 0.5989, 0.2963) }, -- 1500 triangles, light 216
	Garden1 = { At = v(0.0066, -0.1395, -0.1079), Size = v(0.4632, 0.4966, 0.2963) }, -- 1302 triangles, light 264
	Quarry1 = { At = v(-0.0058, -0.0796, -0.1558), Size = v(0.4616, 0.6164, 0.3921) }, -- 983 triangles, light 264
	Stairs = { At = v(0, 0.1629, 0), Size = v(1.0636, 1.5095, 1) }, -- 228 triangles, light 108
	Ladder = { At = v(0, 0, 0), Size = v(1, 1, 1) }, -- 120 triangles, light 84
})
