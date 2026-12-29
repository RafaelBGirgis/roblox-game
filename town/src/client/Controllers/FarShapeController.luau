--!strict
-- Trees and boulders far from the camera wear a simple mesh, on this screen only: a wood of oaks on the horizon had 1,041 triangles
-- for each of them. Which ones: DetailConfig.FarShapes; from where on: DetailRules.Simple. In the overworld and on battlefields.
-- A few are looked at in every frame, one after the other, so it costs next to nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DetailConfig = require(Shared.Config.DetailConfig)
local DetailRules = require(Shared.DetailRules)
local Meshes = require(Shared.Meshes)
local Settings = require(script.Parent.Parent:WaitForChild("Ui").Settings)

local SET = "WorldFar"
local PLACES = { Island = true, Battlefield = true } -- of workspace

local FarShapeController = { Priority = 96 }

type Tree = { Part: MeshPart, Set: string, Name: string, At: Vector3, Longest: number, Far: boolean }

local trees: { Tree } = {}
local slots: { [Instance]: number } = {}
local worn: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any -- parts in the simple mesh, wherever they are
local nextOne = 1
local simple = 0
local warned = false

local function add(instance: Instance)
	if not instance:IsA("MeshPart") or slots[instance] then
		return
	end
	local model = instance:GetAttribute("Model")
	if type(model) ~= "string" or not DetailConfig.FarShapes[model] then
		return
	end
	local set, name = string.match(model, "^(%w+)/(%w+)$")
	if set == nil or name == nil then
		return
	end
	local size = instance.Size
	table.insert(trees, {
		Part = instance,
		Set = set,
		Name = name,
		At = instance.Position,
		Longest = DetailRules.Longest(size.X, size.Y, size.Z),
		Far = worn[instance] == true,
	})
	simple += if worn[instance] then 1 else 0
	slots[instance] = #trees
end

-- True when it could be done: a mesh may not be there yet
local function wear(tree: Tree, far: boolean): boolean
	local template = if far then Meshes.Get(SET, `{tree.Set}_{tree.Name}`) else Meshes.Get(tree.Set, tree.Name)
	if template == nil then
		return false
	end
	local part = tree.Part
	local both = part.DoubleSided
	part:ApplyMesh(template)
	part.DoubleSided = both
	tree.Far = far
	worn[part] = if far then true else nil
	simple += if far then 1 else -1
	return true
end

local function remove(instance: Instance)
	local slot = slots[instance]
	if slot == nil then
		return
	end
	slots[instance] = nil
	local tree, last = trees[slot], trees[#trees]
	trees[#trees] = nil
	if tree ~= last then
		trees[slot] = last
		slots[last.Part] = slot
	end
	simple -= if tree.Far then 1 else 0
end

local function step()
	local camera = workspace.CurrentCamera
	if camera == nil or #trees == 0 then
		return
	end
	local eye, level = camera.CFrame.Position, Settings.Level()
	local changes = 0
	for _ = 1, math.min(DetailConfig.FarPerFrame, #trees) do
		if nextOne > #trees then
			nextOne = 1
		end
		local tree = trees[nextOne]
		nextOne += 1
		local far = DetailRules.Simple(level, (tree.At - eye).Magnitude, tree.Longest, tree.Far)
		if far ~= tree.Far and wear(tree, far) then
			changes += 1
			if changes >= DetailConfig.FarChanges then
				return
			end
		end
	end
end

-- For the console and for tests: trees looked after, and how many of them are simple now
function FarShapeController.Counts(): (number, number)
	return #trees, simple
end

function FarShapeController:Start()
	local function watch(root: Instance)
		if not PLACES[root.Name] then
			return
		end
		root.DescendantAdded:Connect(add)
		root.DescendantRemoving:Connect(remove)
		for _, instance in root:GetDescendants() do
			add(instance)
		end
	end
	workspace.ChildAdded:Connect(watch)
	for _, root in workspace:GetChildren() do
		watch(root)
	end
	RunService.Heartbeat:Connect(function()
		local ok, problem = pcall(step)
		if not ok and not warned then
			warned = true
			warn(`[FarShapes] {problem}`)
		end
	end)
end

return FarShapeController
