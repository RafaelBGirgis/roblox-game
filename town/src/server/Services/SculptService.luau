--!strict
-- Makes the meshes of the sculpted golems when the server starts (Sculpture, art/golem) and puts them into Shared, where
-- Shared/Golem finds them. No asset is uploaded for them. Bodies that were dressed before that are in plain stones;
-- whoever dressed them hears of it (Golem.WhenSculpted) and dresses them again. If a mesh can't be made, everybody stays in stones.
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Golem = require(ReplicatedStorage.Shared.Golem)
local GolemConfig = require(ReplicatedStorage.Shared.Config.GolemConfig)
local GolemMeshData = require(ReplicatedStorage.Shared.Config.GolemMeshData)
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

function SculptService:Start()
	for kind in GolemConfig.Sculpted do
		local started = os.clock()
		local folder = Instance.new("Folder")
		local ok, problem = pcall(function(): ()
			for name, data in GolemMeshData do
				local part = meshPart(Sculpture.Read(kind, name, data.Size))
				part.Name = name
				part.Anchored = true
				part.Parent = folder
				task.wait() -- the server has other things to do as well
			end
		end)
		if ok then
			Golem.AddMeshes(kind, folder)
			print(`[SculptService] {kind} is ready after {math.floor((os.clock() - started) * 10) / 10} s`)
		else
			folder:Destroy()
			warn(`[SculptService] {kind} stays in plain stones: {problem}`)
		end
	end
end

return SculptService
