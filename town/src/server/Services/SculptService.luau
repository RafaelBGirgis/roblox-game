--!strict
-- Makes the meshes of MeshConfig from the shapes in Sculpture, one set after the other, and hands them to Shared/Meshes, where
-- everybody finds them. No asset is uploaded for them. If a set can't be made, the game goes on without it.
local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MeshConfig = require(ReplicatedStorage.Shared.Config.MeshConfig)
local Meshes = require(ReplicatedStorage.Shared.Meshes)
local Models = require(ReplicatedStorage.Shared.Models)
local Sculpture = require(script.Parent.Parent.Sculpture)

local SculptService = { Priority = 15 }

-- Unpacking all shapes takes seconds. It may use a few milliseconds of each frame, all workers together, or the game stutters
-- as long as meshes are being made (in Studio the picture too, which shares the server's thread).
local slice = MeshConfig.First.Slice
local spent = 0 -- seconds of this frame

-- For one worker: call it often while unpacking
local function pacer(): () -> ()
	local since = os.clock()
	return function()
		local now = os.clock()
		spent += now - since
		while spent > slice do
			task.wait()
		end
		since = os.clock()
	end
end

local function meshPart(sculpted: Sculpture.Sculpted, rest: () -> ()): MeshPart
	local mesh = (AssetService :: any):CreateEditableMesh()
	for _ = 1, MeshConfig.Tries do
		if mesh then
			break
		end
		task.wait(MeshConfig.TryAgainSeconds) -- others are being made, and give their memory back when they are done
		mesh = (AssetService :: any):CreateEditableMesh()
	end
	assert(mesh, "no memory left for editable meshes")
	local result: MeshPart? = nil
	local ok, problem = pcall(function(): ()
		rest()
		local corners = mesh:BatchAdd(Enum.MeshAttribute.Vertex, sculpted.Points)
		local normals = mesh:BatchAdd(Enum.MeshAttribute.Normal, sculpted.Normals)
		local colors = mesh:BatchAdd(Enum.MeshAttribute.Color, sculpted.Colors, table.create(#sculpted.Colors, 1))
		rest()
		local function ids(from: { any }): { { any } }
			local list: { { any } } = {}
			for index, triangle in sculpted.Triangles do
				list[index] = { from[triangle[1]], from[triangle[2]], from[triangle[3]] }
			end
			return list
		end
		local faces = mesh:BatchAdd(Enum.MeshAttribute.Face, ids(corners))
		rest()
		mesh:BatchSetFaceAttributes(faces, ids(normals))
		rest()
		mesh:BatchSetFaceAttributes(faces, ids(colors))
		rest()
		-- selene: allow(undefined_variable)
		local made, content = (AssetService :: any):CreateDataModelContentAsync(Content.fromObject(mesh))
		assert(made == Enum.CreateContentResult.Success, tostring(made))
		result = AssetService:CreateMeshPartAsync(content, {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Automatic, -- Precise takes twice as long to show for the first time on Windows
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
	local names: { string } = {}
	local problem: any = nil
	local ok, missing = pcall(function(): ()
		names = Sculpture.Names(set)
	end)
	if not ok then
		problem = missing
	end
	-- Making a mesh is mostly waiting for the engine, so several are made side by side
	local known = MeshConfig.Sets[set]
	local soon = known.Order <= (if known.Lazy then MeshConfig.First.Upto else MeshConfig.First.UptoEager)
	local pace = if soon then MeshConfig.First else MeshConfig.Later
	slice = pace.Slice
	local after, busy = 0, 0
	local caller = coroutine.running()
	local waits = false
	local function work()
		while problem == nil and after < #names do
			after += 1
			local name = names[after]
			local made, why = pcall(function(): ()
				local rest = pacer()
				local part = meshPart(Sculpture.Read(set, name, rest), rest)
				part.Name = name
				part:SetAttribute("MeshSet", set) -- copies keep it; PaceController counts by it
				part.Anchored = true
				part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
				part.Color, part.Material = Color3.new(1, 1, 1), Enum.Material.SmoothPlastic
				part.Parent = folder
			end)
			if not made then
				problem = why
			end
		end
		busy -= 1
		if busy == 0 and waits then
			task.spawn(caller)
		end
	end
	for _ = 1, math.min(pace.Workers, #names) do
		busy += 1
		task.spawn(work)
		task.wait() -- not all of them unpack their first mesh in the same frame
	end
	if busy > 0 then
		waits = true
		coroutine.yield()
	end
	if problem == nil then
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
			-- What matters first goes first, also when somebody asked for something else before
			local first = 1
			for index, waiting in queue do
				if MeshConfig.Sets[waiting].Order < MeshConfig.Sets[queue[first]].Order then
					first = index
				end
			end
			make(table.remove(queue, first) :: string)
		end
		working = false
	end)
end

function SculptService:Init()
	Meshes.Serve(want)
	RunService.Heartbeat:Connect(function()
		spent = 0
	end)
end

-- Where the land is seen from: the meadow where everybody wakes up, and every golem
local function eyes(): { Vector3 }
	local places = { Vector3.zero }
	for _, host in CollectionService:GetTagged("TownHost") do
		if host:IsA("Model") and host:IsDescendantOf(workspace) then
			table.insert(places, host:GetPivot().Position)
		end
	end
	return places
end

function SculptService:Start()
	Models.HoldLand(eyes)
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
