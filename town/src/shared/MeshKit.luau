--!strict
-- Sculpted shapes without any upload: the numbers are in Shared/Meshes (written by art/sculpt.py), and the game makes
-- MeshParts of them while it runs. Building yields (about 16 ms each), so build what a place needs before drawing it;
-- copies are nearly free. Where the engine will not make one (Lune, a full budget, a place without the mesh APIs)
-- MeshKit.Part gives nil and whoever asked draws something plain instead.
--
-- A sculpture is made around its pivot: put a part at pivot * CFrame.new(Offset * scale) with Size * scale.
-- The part's Color multiplies the painted colours: white shows them as they are.
local AssetService = game:GetService("AssetService")

export type Info = { Size: Vector3, Offset: Vector3, Corners: number, Triangles: number, Data: string }
-- Places in studs around the middle, normals, colours 0..1; three numbers for each corner. Triangles: corners from 1.
export type Shape = { V: { number }, N: { number }, C: { number }, T: { number } }

local Meshes = script.Parent:FindFirstChild("Meshes")

local MeshKit = {
	-- Set by the previews, which draw the sculptures by their numbers: everything known counts as made
	Pretend = false,
}

local infos: { [string]: Info | false } = {}
local templates: { [string]: MeshPart | false } = {}
local building: { [string]: boolean } = {}
local refused = false -- the engine does not make meshes here at all

function MeshKit.Info(name: string): Info?
	local known = infos[name]
	if known == nil then
		local module = if Meshes then Meshes:FindFirstChild(name) else nil
		local found: Info | false = if module then (require :: any)(module) :: Info else false
		infos[name] = found
		return found or nil
	end
	return known or nil
end

local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local values: { [number]: number } = {}
for index = 1, #LETTERS do
	values[string.byte(LETTERS, index)] = index - 1
end

local function decode(text: string): buffer
	local long = #text
	local pad = if string.sub(text, -2) == "==" then 2 elseif string.sub(text, -1) == "=" then 1 else 0
	local out = buffer.create(long // 4 * 3 - pad)
	local size = buffer.len(out)
	local at = 0
	for index = 1, long, 4 do
		local a, b, c, d = string.byte(text, index, index + 3)
		local word = values[a] * 262144 + values[b] * 4096 + (values[c] or 0) * 64 + (values[d] or 0)
		if at + 2 < size then
			buffer.writeu8(out, at, word // 65536)
			buffer.writeu8(out, at + 1, word // 256 % 256)
			buffer.writeu8(out, at + 2, word % 256)
		else
			buffer.writeu8(out, at, word // 65536)
			if at + 1 < size then
				buffer.writeu8(out, at + 1, word // 256 % 256)
			end
		end
		at += 3
	end
	return out
end

-- The numbers of a sculpture, for whoever draws it by other means.
function MeshKit.Shape(name: string): Shape?
	local info = MeshKit.Info(name)
	if info == nil then
		return nil
	end
	local data = decode(info.Data)
	local corners, size = info.Corners, info.Size
	local shape: Shape = {
		V = table.create(corners * 3, 0),
		N = table.create(corners * 3, 0),
		C = table.create(corners * 3, 0),
		T = {},
	}
	local sizes = { size.X, size.Y, size.Z }
	for index = 0, corners * 3 - 1 do
		shape.V[index + 1] = (buffer.readu16(data, index * 2) / 65535 - 0.5) * sizes[index % 3 + 1]
		shape.N[index + 1] = buffer.readi8(data, corners * 6 + index) / 127
		shape.C[index + 1] = buffer.readu8(data, corners * 9 + index) / 255
	end
	for index = 0, info.Triangles * 3 - 1 do
		shape.T[index + 1] = buffer.readu16(data, corners * 12 + index * 2) + 1
	end
	return shape
end

local function make(name: string): MeshPart?
	local shape = MeshKit.Shape(name)
	if shape == nil then
		return nil
	end
	local service = AssetService :: any
	local ok, mesh = pcall(function()
		return service:CreateEditableMesh()
	end)
	if not ok or not mesh then
		refused = not ok
		return nil
	end
	local corners: { number }, colors: { number } = {}, {}
	local V, C, T = shape.V, shape.C, shape.T
	for index = 1, #V, 3 do
		corners[#corners + 1] = mesh:AddVertex(Vector3.new(V[index], V[index + 1], V[index + 2]))
		colors[#colors + 1] = mesh:AddColor(Color3.new(C[index], C[index + 1], C[index + 2]), 1)
	end
	for index = 1, #T, 3 do
		local a, b, c = T[index], T[index + 1], T[index + 2]
		local face = mesh:AddTriangle(corners[a], corners[b], corners[c])
		mesh:SetFaceColors(face, { colors[a], colors[b], colors[c] })
	end
	-- selene: allow(undefined_variable)
	local content = (Content :: any).fromObject(mesh)
	local baked, result, kept = pcall(function()
		return service:CreateDataModelContentAsync(content)
	end)
	local source = if baked and result == Enum.CreateContentResult.Success then kept else content
	local made, part = pcall(function()
		return service:CreateMeshPartAsync(source, {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Precise,
		})
	end)
	if source == kept or not made then
		mesh:Destroy() -- frees the editable memory; it has to stay when the baking failed
	end
	if not made or part == nil then
		return nil
	end
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Color = Color3.new(1, 1, 1)
	return part
end

-- Yields until each of these has been tried once. Safe to call again, and from several places at once.
function MeshKit.Build(names: { string })
	for _, name in names do
		while building[name] do
			task.wait()
		end
		if templates[name] == nil and not refused then
			building[name] = true
			local ok, part = pcall(make, name)
			templates[name] = if ok and part then part else false
			building[name] = nil
		end
	end
end

-- A copy, or nil when there is none (yet).
function MeshKit.Part(name: string): MeshPart?
	local template = templates[name]
	return if template then template:Clone() else nil
end

function MeshKit.Has(name: string): boolean
	if MeshKit.Pretend then
		return MeshKit.Info(name) ~= nil
	end
	return templates[name] ~= nil and templates[name] ~= false
end

return MeshKit
