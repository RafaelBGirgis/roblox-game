--!strict
-- Written by art/city/build.py: the Walls made in Blender (art/city). Everything is in cells from the middle of the
-- footprint on the ground; the front looks to -Z. The meshes are the set "CityWalls" (Shared/Meshes). Types: CityMeshes/Types.
local v = Vector3.new

return table.freeze({
	WallStraight_1_1 = {
		Kind = "WallStraight",
		Level = 1,
		Variant = 1,
		Triangles = 156,
		Tints = { Roof = "RoofBlue" },
		Smoke = {  },
		Marks = {  },
		Pieces = {
			{ Name = "Trim", Mesh = "WallStraight_1_1_Trim", At = v(0, 0.8342, -0.0437), Size = v(1, 1.7316, 1.0434) },
		},
	},
	WallStraight_1_2 = {
		Kind = "WallStraight",
		Level = 1,
		Variant = 2,
		Triangles = 276,
		Tints = { Roof = "RoofBlue" },
		Smoke = {  },
		Marks = {  },
		Pieces = {
			{ Name = "Trim", Mesh = "WallStraight_1_2_Trim", At = v(0, 0.8335, -0.0038), Size = v(1, 1.733, 1.0554) },
		},
	},
	WallStraight_1_3 = {
		Kind = "WallStraight",
		Level = 1,
		Variant = 3,
		Triangles = 346,
		Tints = { Roof = "RoofBlue" },
		Smoke = {  },
		Marks = {  },
		Pieces = {
			{ Name = "Trim", Mesh = "WallStraight_1_3_Trim", At = v(-0.0201, 1.2868, -0.0545), Size = v(1.0401, 2.6465, 1.0309) },
			{ Name = "Roof", Mesh = "WallStraight_1_3_Roof", At = v(0, 2.14, 0), Size = v(0.6505, 0.68, 0.6505), Tint = "Roof" },
		},
	},
	WallCorner_1_1 = {
		Kind = "WallCorner",
		Level = 1,
		Variant = 1,
		Triangles = 390,
		Tints = { Roof = "RoofBlue" },
		Smoke = {  },
		Marks = {  },
		Pieces = {
			{ Name = "Trim", Mesh = "WallCorner_1_1_Trim", At = v(-0.0094, 1.4723, 0.0074), Size = v(0.9813, 2.9553, 0.9852) },
			{ Name = "Roof", Mesh = "WallCorner_1_1_Roof", At = v(0, 2.4, 0), Size = v(0.85, 0.84, 0.85), Tint = "Roof" },
		},
	},
	WallTee_1_1 = {
		Kind = "WallTee",
		Level = 1,
		Variant = 1,
		Triangles = 348,
		Tints = { Roof = "RoofBlue" },
		Smoke = {  },
		Marks = {  },
		Pieces = {
			{ Name = "Trim", Mesh = "WallTee_1_1_Trim", At = v(-0.0103, 1.0238, -0.0265), Size = v(1.0206, 2.1925, 1.053) },
		},
	},
	WallCross_1_1 = {
		Kind = "WallCross",
		Level = 1,
		Variant = 1,
		Triangles = 388,
		Tints = { Roof = "RoofBlue" },
		Smoke = {  },
		Marks = {  },
		Pieces = {
			{ Name = "Trim", Mesh = "WallCross_1_1_Trim", At = v(0, 1.06, 0), Size = v(1, 2.12, 1) },
		},
	},
	WallEnd_1_1 = {
		Kind = "WallEnd",
		Level = 1,
		Variant = 1,
		Triangles = 350,
		Tints = { Roof = "RoofBlue" },
		Smoke = {  },
		Marks = {  },
		Pieces = {
			{ Name = "Trim", Mesh = "WallEnd_1_1_Trim", At = v(0.0409, 1.4653, 0), Size = v(1.0818, 2.9694, 0.9128) },
			{ Name = "Roof", Mesh = "WallEnd_1_1_Roof", At = v(0, 2.4, 0), Size = v(0.85, 0.84, 0.85), Tint = "Roof" },
		},
	},
	WallPost_1_1 = {
		Kind = "WallPost",
		Level = 1,
		Variant = 1,
		Triangles = 334,
		Tints = { Roof = "RoofBlue" },
		Smoke = {  },
		Marks = {  },
		Pieces = {
			{ Name = "Trim", Mesh = "WallPost_1_1_Trim", At = v(-0.0162, 1.4633, -0.0068), Size = v(1.0077, 2.9733, 0.9264) },
			{ Name = "Roof", Mesh = "WallPost_1_1_Roof", At = v(0, 2.4, 0), Size = v(0.85, 0.84, 0.85), Tint = "Roof" },
		},
	},
	Bridge_1_1 = {
		Kind = "Bridge",
		Level = 1,
		Variant = 1,
		Triangles = 260,
		Tints = {  },
		Smoke = {  },
		Marks = {  },
		Pieces = {
			{ Name = "Trim", Mesh = "Bridge_1_1_Trim", At = v(-0.0138, 0.31, 0), Size = v(1.0376, 0.62, 1) },
		},
	},
})
