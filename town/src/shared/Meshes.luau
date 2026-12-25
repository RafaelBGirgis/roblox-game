--!strict
-- Where everybody finds the meshes that were modelled in Blender. The server makes them (SculptService) and they reach the
-- clients by themselves. They arrive a little after the start, and never if Roblox refuses, so there must always be something to
-- show without them.
--
--     Meshes.Get("Trees", "Oak")            the template, to be cloned; nil while it is not there
--     Meshes.When("Trees", callback)        calls once, now or as soon as the whole set is there
--     Meshes.Want("GolemClay")              server only: make a lazy set
--     Meshes.Listen(show)                   the client's start: a set that arrives is handed to `show` first, and counts as
--                                           there only after Meshes.Open(set) (client/Town/Reveal)
--     Meshes.SetPlaced(), Meshes.Placed()   the server has put the land's meshes into the world (Models)
--
-- Templates have the size they were packed with, white Color (it is multiplied into the mesh's colours) and no collision.
local HOLDER = "MeshSets"
local PLACED = "Placed"

local Meshes = {}

local waiting: { [string]: { (set: Folder) -> () } } = {}
local wish: ((set: string) -> ())? = nil
local gate: ((set: string, folder: Folder) -> ())? = nil
local asked: { [string]: boolean } = {} -- given to the gate
local open: { [string]: boolean } = {} -- and let through

local function whole(set: string): Folder?
	local holder = script.Parent:FindFirstChild(HOLDER)
	local folder = if holder then holder:FindFirstChild(set) else nil
	if folder and folder:IsA("Folder") and #folder:GetChildren() >= (folder:GetAttribute("Count") :: number? or 1) then
		return folder
	end
	return nil
end

function Meshes.Find(set: string): Folder?
	return if gate == nil or open[set] then whole(set) else nil
end

function Meshes.Get(set: string, name: string): MeshPart?
	local folder = Meshes.Find(set)
	return if folder then folder:FindFirstChild(name) :: MeshPart? else nil
end

function Meshes.When(set: string, callback: (set: Folder) -> ())
	local folder = Meshes.Find(set)
	if folder then
		callback(folder)
		return
	end
	local list = waiting[set] or {}
	waiting[set] = list
	table.insert(list, callback)
end

local function arrived(set: string)
	local show = gate
	if show and not asked[set] then
		local there = whole(set)
		if there then
			asked[set] = true
			show(set, there)
		end
	end
	local folder, list = Meshes.Find(set), waiting[set]
	if folder and list then
		waiting[set] = nil
		for _, callback in list do
			task.spawn(callback, folder)
		end
	end
end

function Meshes.Open(set: string)
	open[set] = true
	arrived(set)
end

function Meshes.Want(set: string)
	if wish and Meshes.Find(set) == nil then
		wish(set)
	end
end

-- For SculptService: who makes lazy sets, and a set that is ready
function Meshes.Serve(make: (set: string) -> ())
	wish = make
end

local function holderOf(): Instance
	local there = script.Parent:FindFirstChild(HOLDER)
	if there then
		return there
	end
	local holder = Instance.new("Folder")
	holder.Name = HOLDER
	holder.Parent = script.Parent
	return holder
end

function Meshes.SetPlaced()
	holderOf():SetAttribute(PLACED, true)
end

function Meshes.Placed(): boolean
	local holder = script.Parent:FindFirstChild(HOLDER)
	return holder ~= nil and holder:GetAttribute(PLACED) == true
end

function Meshes.Add(set: string, folder: Folder)
	local holder = holderOf()
	folder.Name = set
	folder:SetAttribute("Count", #folder:GetChildren())
	folder.Parent = holder
	arrived(set)
end

-- For the client's start: watch what the server sends
function Meshes.Listen(show: ((set: string, folder: Folder) -> ())?)
	gate = show
	task.spawn(function()
		local holder = script.Parent:WaitForChild(HOLDER, math.huge)
		local function watch(folder: Instance)
			folder.ChildAdded:Connect(function()
				arrived(folder.Name)
			end)
			folder:GetAttributeChangedSignal("Count"):Connect(function()
				arrived(folder.Name)
			end)
			arrived(folder.Name)
		end
		holder.ChildAdded:Connect(watch)
		for _, folder in holder:GetChildren() do
			watch(folder)
		end
	end)
end

return table.freeze(Meshes)
