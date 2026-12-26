--!strict
-- Written by art/land/mountains.py: the meshes of the set LandMountains, in body units from the middle of their deck.
-- Lane, Stream and Bank are as wide as they are here in cells, one unit high and long; the level top of a knoll is one unit wide.
local v = Vector3.new

export type Mesh = { At: Vector3, Size: Vector3 }

local LandMeshData: { [string]: Mesh } = {
	LeftShoulder = { At = v(-0.02818, 0.08407, -0.01001), Size = v(1.693, 0.70142, 1.882) }, -- 3848 triangles
	RightShoulder = { At = v(0.02818, 0.08407, -0.01001), Size = v(1.693, 0.70142, 1.882) }, -- 3848 triangles
	Crown = { At = v(0.02866, 0.11076, 0.02709), Size = v(1.7913, 0.63848, 1.7809) }, -- 3634 triangles
	Back = { At = v(0.00559, 0.16553, 0.05155), Size = v(2.1595, 0.81697, 0.89446) }, -- 2477 triangles
	BackCliff1 = { At = v(-0.00207, -0.02488, 0.01549), Size = v(1.7812, 0.18958, 0.58106) }, -- 1647 triangles
	LeftCliff1 = { At = v(-0.00116, -0.02378, 0.01988), Size = v(1.5931, 0.18756, 1.3553) }, -- 2064 triangles
	RightCliff1 = { At = v(0.00116, -0.02378, 0.01988), Size = v(1.5931, 0.18756, 1.3553) }, -- 2064 triangles
	BackCliff2 = { At = v(0.00645, -0.025, 0.01498), Size = v(2.0892, 0.19, 0.67506) }, -- 2086 triangles
	LeftCliff2 = { At = v(0.00157, -0.02378, 0.01769), Size = v(1.2215, 0.18756, 1.6361) }, -- 1978 triangles
	RightCliff2 = { At = v(-0.00157, -0.02378, 0.01769), Size = v(1.2215, 0.18756, 1.6361) }, -- 1978 triangles
	BackCliff3 = { At = v(-0.00782, -0.02489, 0.0218), Size = v(1.9396, 0.18953, 0.93751) }, -- 2129 triangles
	LeftCliff3 = { At = v(0.00575, -0.025, 0.01642), Size = v(1.8368, 0.19, 1.1727) }, -- 2163 triangles
	RightCliff3 = { At = v(-0.00575, -0.025, 0.01642), Size = v(1.8368, 0.19, 1.1727) }, -- 2163 triangles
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
