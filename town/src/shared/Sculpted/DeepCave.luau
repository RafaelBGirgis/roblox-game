--!strict
-- Written by art/sculpt.py (art/deep/cave.py) with the meshes of the set DeepCave.
-- Size: of the mesh's box. Offset: from its pivot (a foot, a joint) to the middle of that box.
return {
	Set = "DeepCave",
	Meshes = {
		CaveColumn = {
			Size = Vector3.new(27.173, 91.796, 23.323),
			Offset = Vector3.new(-0.107, 42.589, -2.901),
			Triangles = 520,
		},
		CaveHeap1 = {
			Size = Vector3.new(28.584, 11.471, 15.743),
			Offset = Vector3.new(-0.043, 5.333, -2.547),
			Triangles = 260,
		},
		CaveHeap2 = {
			Size = Vector3.new(27.564, 11.377, 14.764),
			Offset = Vector3.new(0.267, 5.246, -2.045),
			Triangles = 260,
		},
		CaveSlabs = {
			Size = Vector3.new(44.665, 4.275, 44.658),
			Offset = Vector3.new(0.166, -1.167, 0.210),
			Triangles = 380,
		},
		CaveSpikes = {
			Size = Vector3.new(26.118, 31.402, 26.116),
			Offset = Vector3.new(-0.104, -10.797, 0.001),
			Triangles = 320,
		},
		CaveWall1 = {
			Size = Vector3.new(54.433, 91.436, 20.257),
			Offset = Vector3.new(0.210, 42.786, -3.511),
			Triangles = 1000,
		},
		CaveWall2 = {
			Size = Vector3.new(54.373, 91.561, 18.845),
			Offset = Vector3.new(0.205, 42.682, -2.752),
			Triangles = 1000,
		},
		CaveWall3 = {
			Size = Vector3.new(54.552, 91.481, 17.808),
			Offset = Vector3.new(0.127, 42.743, -2.307),
			Triangles = 1000,
		},
	},
}
