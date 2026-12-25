--!strict
-- Written by art/land/mountains.py: the meshes of the set LandMountains, in body units from the middle of their deck.
-- Lane, Stream and Bank are as wide as they are here in cells, one unit high and long; the level top of a knoll is one unit wide.
local v = Vector3.new

export type Mesh = { At: Vector3, Size: Vector3 }

local LandMeshData: { [string]: Mesh } = {
	LeftShoulder = { At = v(-0.01697, 0.08127, 0.00174), Size = v(1.5945, 0.67047, 1.8123) }, -- 3830 triangles
	RightShoulder = { At = v(0.01697, 0.08127, 0.00174), Size = v(1.5945, 0.67047, 1.8123) }, -- 3830 triangles
	Crown = { At = v(0.00649, 0.1307, 0.00143), Size = v(1.7495, 0.6626, 1.7369) }, -- 3710 triangles
	Lane = { At = v(0, 0, 0), Size = v(0.84, 1, 1) }, -- 36 triangles
	Stream = { At = v(0, 0, 0), Size = v(1.36, 1, 1) }, -- 60 triangles
	StreamBend = { At = v(0.00658, 0, 0), Size = v(1.3732, 1, 1.1733) }, -- 156 triangles
	Bank = { At = v(-0.1, 0, 0), Size = v(0.4, 1, 1) }, -- 24 triangles
	Knoll = { At = v(0.00085, 0, 0.00292), Size = v(1.4096, 1, 1.3913) }, -- 392 triangles
	KnollSide = { At = v(0.00085, 0, 0.13454), Size = v(1.4096, 1, 1.6546) }, -- 392 triangles
	KnollCorner = { At = v(0.13381, 0, 0.13454), Size = v(1.6755, 1, 1.6546) }, -- 392 triangles
	Stone = { At = v(-0.01208, -0.02605, -0.0359), Size = v(1, 1, 1) }, -- 144 triangles
}

return table.freeze(LandMeshData)
