--!strict
-- Makes the meshes of MeshConfig from the shapes in Sculpture, one set after the other, and hands them to Shared/Meshes, where
-- everybody finds them. No asset is uploaded for them. If a set can't be made, the game goes on without it.
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MeshConfig = require(ReplicatedStorage.Shared.Config.MeshConfig)
local Meshes = require(ReplicatedStorage.Shared.Meshes)
local Sculpture = require(script.Parent.Parent.Sculpture)

local SculptService = { Priority = 15 }

local function meshPart(sculpted: Sculpture.Sculpted): MeshPart
	local mesh = (AssetService :: any):CreateEditableMesh()
	assert(mesh, "no memory left for editable meshes")
	local result: MeshPart? = nil
	local ok, problem = pcall(function(): ()
		local corners = mesh:BatchAdd(Enum.MeshAttribute.Vertex, sculpted.Points)
		local normals = mesh:BatchAdd(Enum.MeshAttribute.Normal, sculpted.Normals)
		local colors = mesh:BatchAdd(Enum.MeshAttribute.Color, sculpted.Colors, table.create(#sculpted.Colors, 1))
		local function ids(from: { any }): { { any } }
			local list: { { any } } = {}
			for index, triangle in sculpted.Triangles do
				list[index] = { from[triangle[1]], from[triangle[2]], from[triangle[3]] }
			end
			return list
		end
		local faces = mesh:BatchAdd(Enum.MeshAttribute.Face, ids(corners))
		mesh:BatchSetFaceAttributes(faces, ids(normals))
		mesh:BatchSetFaceAttributes(faces, ids(colors))
		-- selene: allow(undefined_variable)
		local made, content = (AssetService :: any):CreateDataModelContentAsync(Content.fromObject(mesh))
		assert(made == Enum.CreateContentResult.Success, tostring(made))
		result = AssetService:CreateMeshPartAsync(content, {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Automatic,
		})
	end)
	mesh:Destroy()
	assert(ok and result, tostring(problem))
	return result :: MeshPart
end

local asked: { [string]: boolean } = {}
local queue: { string } = {}
local working = false

local function make(set: string)
	local started = os.clock()
	local folder = Instance.new("Folder")
	local ok, problem = pcall(function(): ()
		local slice = os.clock()
		for _, name in Sculpture.Names(set) do
			local part = meshPart(Sculpture.Read(set, name))
			part.Name = name
			part.Anchored = true
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
			part.Color, part.Material = Color3.new(1, 1, 1), Enum.Material.SmoothPlastic
			part.Parent = folder
			if os.clock() - slice > MeshConfig.FrameSeconds then
				task.wait() -- the server has other things to do as well
				slice = os.clock()
			end
		end
	end)
	if ok then
		Meshes.Add(set, folder)
		print(`[SculptService] {set} is ready after {math.floor((os.clock() - started) * 10) / 10} s`)
	else
		folder:Destroy()
		warn(`[SculptService] {set} can't be made, the game goes on without it: {problem}`)
	end
end

local function want(set: string)
	if asked[set] or MeshConfig.Sets[set] == nil then
		return
	end
	-- Named in MeshConfig before its shapes were written: nothing to make, and nothing to warn about
	if script.Parent.Parent.Sculpture:FindFirstChild(set) == nil then
		return
	end
	asked[set] = true
	table.insert(queue, set)
	if working then
		return
	end
	working = true
	task.spawn(function()
		while #queue > 0 do
			make(table.remove(queue, 1) :: string)
		end
		working = false
	end)
end

function SculptService:Init()
	Meshes.Serve(want)
end

function SculptService:Start()
	local sets: { string } = {}
	for set, config in MeshConfig.Sets do
		if not config.Lazy then
			table.insert(sets, set)
		end
	end
	table.sort(sets, function(a, b)
		local first, second = MeshConfig.Sets[a].Order, MeshConfig.Sets[b].Order
		return if first == second then a < b else first < second
	end)
	for _, set in sets do
		want(set)
	end
end

return SculptService
