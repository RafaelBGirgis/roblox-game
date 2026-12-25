-- Meshes for the previews and smokes: takes the place of Shared/Meshes and has every packed set (server/Sculpture) at
-- hand, as MeshParts of the right size that know which mesh they are (attribute "Mesh"). Install it before golem_rig.
--   local Stage = require("./mesh_stage")
--   Stage.Install(Loader)              every set is there
--   Stage.Install(Loader, {})          none is; Stage.Arrive("LandMountains") brings one later, Stage.Leave takes it away
--   Stage.Shapes(names)                the geometry of these meshes ("Set/Name"), for page.html
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

local FOLDER = "src/server/Sculpture"
local Stage = {}
local folders, there, waiting = {}, {}, {}
local every = false
local Loader
local Sculpture

local function text(set, name, first)
	local all, index = "", 1
	while fs.isFile(`{FOLDER}/{set}/{name}_{index}.luau`) do
		all ..= string.match(fs.readFile(`{FOLDER}/{set}/{name}_{index}.luau`), 'return "(.-)"')
		index += 1
		if first then
			break
		end
	end
	return all
end

local function folderOf(set)
	if folders[set] == nil and fs.isDir(`{FOLDER}/{set}`) then
		local folder = roblox.Instance.new("Folder")
		folder.Name = set
		for _, file in fs.readDir(`{FOLDER}/{set}`) do
			local name = string.match(file, "^(.+)_1%.luau$")
			if name then
				local head = Sculpture.Decode(string.sub(text(set, name, true), 1, 28))
				local part = roblox.Instance.new("MeshPart")
				part.Name = name
				part.Size =
					roblox.Vector3.new(buffer.readf32(head, 8), buffer.readf32(head, 12), buffer.readf32(head, 16))
				part.Color = roblox.Color3.new(1, 1, 1)
				part:SetAttribute("Mesh", `{set}/{name}`)
				part.Parent = folder
			end
		end
		folders[set] = folder
	end
	return folders[set]
end

function Stage.Install(loader, sets)
	Loader = loader
	Sculpture = Loader.Require("src/server/Sculpture/init.luau")
	every = sets == nil
	for _, set in sets or {} do
		there[set] = true
	end
	local fake = {}
	function fake.Find(set)
		return if every or there[set] then folderOf(set) else nil
	end
	function fake.Get(set, name)
		local folder = fake.Find(set)
		return if folder then folder:FindFirstChild(name) else nil
	end
	function fake.When(set, callback)
		local folder = fake.Find(set)
		if folder then
			callback(folder)
		else
			waiting[set] = waiting[set] or {}
			table.insert(waiting[set], callback)
		end
	end
	function fake.Want() end
	Loader.Replace("src/shared/Meshes.luau", fake)
end

function Stage.Arrive(set)
	there[set] = true
	local list = waiting[set] or {}
	waiting[set] = nil
	for _, callback in list do
		callback(folderOf(set))
	end
end

function Stage.Leave(set)
	there[set] = nil
end

function Stage.Read(set, name)
	return Sculpture.Unpack(Sculpture.Decode(text(set, name)))
end

function Stage.Shapes(names)
	local shapes = {}
	for full in names do
		local set, name = string.match(full, "^(.-)/(.+)$")
		local mesh = Stage.Read(set, name)
		local size = folderOf(set):FindFirstChild(name).Size
		local V, N, C, T = {}, {}, {}, {}
		for index, point in mesh.Points do
			local normal, color = mesh.Normals[index] * size, mesh.Colors[index]
			table.insert(V, { point.X / size.X, point.Y / size.Y, point.Z / size.Z })
			table.insert(N, { normal.X, normal.Y, normal.Z })
			table.insert(C, { color.R, color.G, color.B })
		end
		for _, triangle in mesh.Triangles do
			table.insert(T, { triangle[1] - 1, triangle[2] - 1, triangle[3] - 1 })
		end
		shapes[full] = { V = V, N = N, C = C, T = T }
	end
	return shapes
end

return Stage
