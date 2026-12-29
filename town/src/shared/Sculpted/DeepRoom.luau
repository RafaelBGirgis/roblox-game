--!strict
-- Written by art/sculpt.py (art/deep/rooms.py) with the meshes of the set DeepRoom.
-- Size: of the mesh's box. Offset: from its pivot (a foot, a joint) to the middle of that box.
return {
	Set = "DeepRoom",
	Meshes = {
		RoomCoffer = {
			Size = Vector3.new(15.222, 7.741, 10.236),
			Offset = Vector3.new(0.021, 3.848, -0.002),
			Triangles = 640,
		},
		RoomLid = {
			Size = Vector3.new(15.254, 2.904, 10.516),
			Offset = Vector3.new(0.001, 1.420, -0.012),
			Triangles = 420,
		},
		RoomPlate = {
			Size = Vector3.new(18.602, 1.151, 18.696),
			Offset = Vector3.new(-0.000, 0.481, 0.011),
			Triangles = 460,
		},
		RoomStele = {
			Size = Vector3.new(12.312, 21.633, 10.346),
			Offset = Vector3.new(-0.105, 10.565, -0.137),
			Triangles = 760,
		},
	},
}
