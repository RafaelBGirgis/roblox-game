--!strict
-- The shapes of the sculpted golems, one folder for each kind of stone, written by art/golem/export.py.
--
-- A mesh is text (base64), cut into the ModuleScripts <Name>_1, <Name>_2, .. Decoded, little-endian:
--     u32 corners, u32 triangles
--     each corner: 3 u16 place in the mesh's box, 3 i8 normal * 127, 3 u8 color
--     each triangle: 3 u16 corners, from 0, counterclockwise from outside
export type Sculpted = {
	Points: { Vector3 }, -- from the middle of the mesh
	Normals: { Vector3 },
	Colors: { Color3 },
	Triangles: { { number } }, -- corners from 1
}

local CORNER, TRIANGLE = 12, 6 -- bytes

local VALUES = table.create(256, 0)
for index = 1, 64 do
	VALUES[string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", index) + 1] = index - 1
end

local Sculpture = {}

function Sculpture.Decode(text: string): buffer
	local from = buffer.fromstring(text)
	local groups = #text // 4
	local out = buffer.create(groups * 3) -- up to two zeros too many at the end
	for group = 0, groups - 1 do
		local four = buffer.readu32(from, group * 4)
		local bits = VALUES[bit32.band(four, 255) + 1] * 262144
			+ VALUES[bit32.extract(four, 8, 8) + 1] * 4096
			+ VALUES[bit32.extract(four, 16, 8) + 1] * 64
			+ VALUES[bit32.rshift(four, 24) + 1]
		buffer.writeu8(out, group * 3, bit32.rshift(bits, 16))
		buffer.writeu8(out, group * 3 + 1, bit32.extract(bits, 8, 8))
		buffer.writeu8(out, group * 3 + 2, bit32.band(bits, 255))
	end
	return out
end

function Sculpture.Unpack(data: buffer, size: Vector3): Sculpted
	local corners, triangles = buffer.readu32(data, 0), buffer.readu32(data, 4)
	local result: Sculpted = {
		Points = table.create(corners) :: any,
		Normals = table.create(corners) :: any,
		Colors = table.create(corners) :: any,
		Triangles = table.create(triangles) :: any,
	}
	for index = 0, corners - 1 do
		local at = 8 + index * CORNER
		result.Points[index + 1] = Vector3.new(
			buffer.readu16(data, at) / 65535 - 0.5,
			buffer.readu16(data, at + 2) / 65535 - 0.5,
			buffer.readu16(data, at + 4) / 65535 - 0.5
		) * size
		result.Normals[index + 1] =
			Vector3.new(buffer.readi8(data, at + 6), buffer.readi8(data, at + 7), buffer.readi8(data, at + 8)).Unit
		result.Colors[index + 1] =
			Color3.fromRGB(buffer.readu8(data, at + 9), buffer.readu8(data, at + 10), buffer.readu8(data, at + 11))
	end
	for index = 0, triangles - 1 do
		local at = 8 + corners * CORNER + index * TRIANGLE
		result.Triangles[index + 1] = {
			buffer.readu16(data, at) + 1,
			buffer.readu16(data, at + 2) + 1,
			buffer.readu16(data, at + 4) + 1,
		}
	end
	return result
end

-- `size` is the size of the mesh's box, see GolemMeshData
function Sculpture.Read(kind: string, name: string, size: Vector3): Sculpted
	local folder = script:FindFirstChild(kind)
	assert(folder, `no shapes for {kind}`)
	local texts: { string } = {}
	while true do
		local module = folder:FindFirstChild(`{name}_{#texts + 1}`)
		if module == nil then
			break
		end
		table.insert(texts, (require :: any)(module) :: string)
	end
	assert(#texts > 0, `no shape {name} for {kind}`)
	return Sculpture.Unpack(Sculpture.Decode(table.concat(texts)), size)
end

return table.freeze(Sculpture)
