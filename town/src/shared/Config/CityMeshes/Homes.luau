--!strict
-- Written by art/city/build.py: the Homes made in Blender (art/city). Everything is in cells from the middle of the
-- footprint on the ground; the front looks to -Z. The meshes are the set "CityHomes" (Shared/Meshes). Types: CityMeshes/Types.
local v = Vector3.new

return table.freeze({
	House_2_1 = {
		Kind = "House",
		Level = 2,
		Variant = 1,
		Triangles = 1084,
		Tints = { Wall = "Plaster", Roof = "RoofRed" },
		Smoke = { v(0.45, 2.7, 0.4) },
		Marks = {  },
		Pieces = {
			{ Name = "Trim", Mesh = "House_2_1_Trim", At = v(0.0095, 1.3165, -0.0761), Size = v(1.6925, 2.6969, 1.7156) },
			{ Name = "Wall", Mesh = "House_2_1_Wall", At = v(0.01, 1.275, 0.0651), Size = v(1.6396, 2.23, 1.49), Tint = "Wall" },
			{ Name = "Roof", Mesh = "House_2_1_Roof", At = v(0.0112, 1.908, 0.0718), Size = v(1.9594, 1.1519, 1.687), Tint = "Roof" },
			{ Name = "Glass", Mesh = "House_2_1_Glass", At = v(0.0049, 1.19, -0.179), Size = v(1.6064, 1.56, 1.098), Glass = true },
		},
	},
	House_3_1 = {
		Kind = "House",
		Level = 3,
		Variant = 1,
		Triangles = 1144,
		Tints = { Wall = "PlasterWarm", Roof = "RoofBlue" },
		Smoke = { v(0.5, 3.86, 0.25) },
		Marks = {  },
		Pieces = {
			{ Name = "Trim", Mesh = "House_3_1_Trim", At = v(-0.1418, 1.8864, -0.0351), Size = v(1.9186, 3.8772, 1.671) },
			{ Name = "Wall", Mesh = "House_3_1_Wall", At = v(-0.0315, 2.265, 0.0334), Size = v(1.6247, 2.37, 1.5361), Tint = "Wall" },
			{ Name = "Roof", Mesh = "House_3_1_Roof", At = v(-0.0432, 2.886, 0.0373), Size = v(1.8242, 1.328, 1.8832), Tint = "Roof" },
			{ Name = "Glass", Mesh = "House_3_1_Glass", At = v(0.0061, 1.705, -0.7094), Size = v(1.2233, 2.55, 0.1077), Glass = true },
			{ Name = "Sign", Mesh = "House_3_1_Sign", At = v(-0.97, 1.8, -0), Size = v(0.03, 0.26, 0.34), Sway = v(-1, 0, 0), Amount = 8, Pivot = v(-0.95, 1.95, 0) },
		},
	},
	House_2_2 = {
		Kind = "House",
		Level = 2,
		Variant = 2,
		Triangles = 1084,
		Tints = { Wall = "Plaster", Roof = "RoofRed" },
		Smoke = { v(-0.45, 2.7, 0.4) },
		Marks = {  },
		Pieces = {
			{ Name = "Trim", Mesh = "House_2_2_Trim", At = v(-0.0069, 1.314, -0.0815), Size = v(1.7103, 2.702, 1.7161) },
			{ Name = "Wall", Mesh = "House_2_2_Wall", At = v(-0.0073, 1.275, 0.0654), Size = v(1.6595, 2.23, 1.4627), Tint = "Wall" },
			{ Name = "Roof", Mesh = "House_2_2_Roof", At = v(-0.0138, 1.908, 0.0741), Size = v(1.9661, 1.1519, 1.6555), Tint = "Roof" },
			{ Name = "Glass", Mesh = "House_2_2_Glass", At = v(0.0109, 1.19, -0.1802), Size = v(1.6055, 1.56, 1.0939), Glass = true },
		},
	},
})
