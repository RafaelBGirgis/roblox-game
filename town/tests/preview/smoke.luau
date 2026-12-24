-- Runs the real TownStore, TownRenderer and PeopleController against a pretend client, without Roblox Studio:
-- a town growing, being hurt, flooding, the body growing and respawning, distance changes and removal.
-- It also poses the welds by hand and writes the picture to live.json. Run: lune run tests/preview/smoke.luau [out]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local CFrame, Vector3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance
local clock = 100
local ME = 7

local function signal()
	local handlers = {}
	return {
		Connect = function(_, fn)
			handlers[fn] = true
			return {
				Disconnect = function()
					handlers[fn] = nil
				end,
			}
		end,
		Fire = function(_, ...)
			for fn in table.clone(handlers) do
				fn(...)
			end
		end,
	}
end

-- What Lune's instances lack
local signals = {}
local function signalFor(id, name)
	signals[id] = signals[id] or {}
	signals[id][name] = signals[id][name] or signal()
	return signals[id][name]
end
local lastId = 0
local function signalOf(thing, name)
	-- Lune hands out a new reference each time, so instances cannot be table keys
	local id = thing:GetAttribute("TestId")
	if id == nil then
		lastId += 1
		id = lastId
		thing:SetAttribute("TestId", id)
	end
	return signalFor(id, name)
end
local velocity = Vector3.zero
local eye = CFrame.new(0, 10, -40)
roblox.implementProperty("Instance", "AncestryChanged", function(self)
	return signalOf(self, "Ancestry")
end)
roblox.implementProperty("Instance", "Died", function(self)
	return signalOf(self, "Died")
end)
roblox.implementMethod("Instance", "GetAttributeChangedSignal", function(self, name)
	return signalOf(self, "Attribute" .. name)
end)
roblox.implementProperty("Instance", "TestVelocity", function()
	return velocity
end)
roblox.implementProperty("Instance", "TestCamera", function()
	return { CFrame = eye }
end)

local workspace = Instance.new("Folder")
workspace.Name = "Workspace"
local stepped = signal()
local remotes = {}
local shared
local tagged = {}

local environment
local loaded = {}
local function node(path)
	return setmetatable({ Path = path }, {
		__index = function(_, key)
			if key == "Parent" then
				return node((string.gsub(path, "/[^/]+$", "")))
			elseif key == "WaitForChild" then
				return function(self, name)
					return self[name]
				end
			end
			return node(path .. "/" .. key)
		end,
	})
end
shared = node("src/shared")
local function load(target)
	local path = string.gsub(target.Path, "src/shared/Util", "../src/shared/Util") .. ".luau"
	if path == "src/shared/Remotes.luau" then
		return {
			OnClientEvent = function(name, fn)
				remotes[name] = fn
			end,
			FireServer = function() end,
		}
	end
	if loaded[path] == nil then
		local scope = table.clone(environment)
		-- Lune knows these properties but cannot give them a value
		local source = fs.readFile(path)
		source = string.gsub(source, "workspace%.CurrentCamera", "workspace.TestCamera")
		source = string.gsub(source, "AssemblyLinearVelocity", "TestVelocity")
		source = string.gsub(source, "chest%.Position", "chest.CFrame.Position")
		source = string.gsub(source, "part%.Position%)", "part.CFrame.Position)")
		scope.script = target
		loaded[path] = { luau.load(source, { debugName = path, environment = scope, injectGlobals = true })() }
	end
	return loaded[path][1]
end
local services = {
	ReplicatedStorage = {
		WaitForChild = function()
			return shared
		end,
	},
	RunService = { RenderStepped = stepped },
	Players = { LocalPlayer = { UserId = ME } },
	CollectionService = {
		GetTagged = function()
			return tagged
		end,
	},
}
local RealCFrame = setmetatable({
	lookAt = function(from, to)
		local look = (to - from).Unit
		local right = look:Cross(Vector3.yAxis).Unit
		return CFrame.fromMatrix(from, right, right:Cross(look), -look)
	end,
}, { __index = CFrame })
environment = {
	require = load,
	game = {
		GetService = function(_, name)
			return services[name]
		end,
	},
	workspace = workspace,
	os = {
		clock = function()
			return clock
		end,
	},
	task = {
		spawn = function(fn, ...)
			fn(...)
		end,
		wait = function()
			coroutine.yield()
		end,
	},
	Random = {
		new = function()
			return {
				NextNumber = function(_, a, b)
					return if a then a + math.random() * (b - a) else math.random()
				end,
				NextInteger = function(_, a, b)
					return math.random(a, b)
				end,
			}
		end,
	},
	Instance = Instance,
	CFrame = RealCFrame,
	Vector3 = Vector3,
	Vector2 = roblox.Vector2,
	Color3 = roblox.Color3,
	Enum = roblox.Enum,
	typeof = typeof,
}

local store = load(node("src/client/Controllers/TownStore"))
local renderer = load(node("src/client/Controllers/TownRenderer"))
local people = load(node("src/client/Controllers/PeopleController"))
local all = { TownStore = store, TownRenderer = renderer, PeopleController = people }
renderer:Init(all)
people:Init(all)
store:Start()
local checker = coroutine.create(function()
	renderer:Start()
end)
assert(coroutine.resume(checker))
people:Start()

local function run(seconds)
	local sinceCheck = 0
	for _ = 1, math.ceil(seconds * 30) do
		clock += 1 / 30
		sinceCheck += 1 / 30
		if sinceCheck > 0.3 then
			sinceCheck = 0
			local ok, problem = coroutine.resume(checker)
			assert(ok, problem)
		end
		stepped:Fire(1 / 30)
	end
end

local function makeHost(id, x)
	local host = Instance.new("Model")
	host.Name = "Giant"
	host:SetAttribute("TownId", id)
	host:SetAttribute("BodyScale", 4)
	for name, y in { UpperTorso = 0, Head = 5.6 } do
		local part = Instance.new("Part")
		part.Name = name
		part.CFrame = CFrame.new(x, y, 0)
		part.Parent = host
	end
	Instance.new("Humanoid").Parent = host
	local hat = Instance.new("Accessory")
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(5, 3, 5)
	handle.CFrame = CFrame.new(x, 8, 0)
	handle.Parent = hat
	hat.Parent = host
	host.Parent = workspace
	table.insert(tagged, host)
	return host, handle
end

local function makeState(id)
	local plan = {
		{ "Hut", "LeftShoulder", 1 },
		{ "RainBarrel", "LeftShoulder", 2 },
		{ "Farm", "LeftShoulder", 3 },
		{ "Cottage", "LeftShoulder", 4 },
		{ "Hut", "LeftShoulder", 5 },
		{ "Storehouse", "LeftShoulder", 6 },
		{ "Windmill", "RightShoulder", 1 },
		{ "Square", "RightShoulder", 3 },
		{ "Dock", "RightShoulder", 4 },
		{ "Springs", "RightShoulder", 6 },
		{ "Hut", "RightShoulder", 2 },
		{ "Cottage", "RightShoulder", 5 },
		{ "IceMine", "Back", 2 },
		{ "BridgeHouse", "Back", 5 },
		{ "Hut", "Back", 1 },
		{ "Lantern", "Head", 1 },
	}
	local buildings = {}
	for i, entry in plan do
		table.insert(
			buildings,
			{ Id = i, Kind = entry[1], District = entry[2], Plot = entry[3], Health = 1, Progress = 1 }
		)
	end
	return {
		TownId = id,
		Name = "Test",
		Population = 60,
		Housing = 80,
		Mood = 1,
		Resources = {},
		Capacity = {},
		Buildings = buildings,
		Unlocked = { LeftShoulder = true, RightShoulder = true, Back = true, Head = true },
		Culture = { Sun = 0, Rain = 0, Sea = 0, Peak = 0, Wind = 0, Rest = 0 },
		Tier = 3,
		Flood = 0,
		Legends = {},
		NextBuildingId = 99,
		NextRequestId = 1,
		Clock = 0,
	}
end

local function count(id)
	local folder = workspace.Towns:FindFirstChild(`Town_{id}`)
	local result = { Parts = 0, People = 0, Lights = 0, Models = 0 }
	if folder then
		for _, thing in folder:GetDescendants() do
			if thing:IsA("BasePart") then
				result.Parts += 1
				assert(thing:FindFirstChildOfClass("Weld"), "a part without a weld would fall off")
				assert(not thing.CanCollide and not thing.CanQuery and not thing.CanTouch and thing.Massless)
			elseif thing:IsA("PointLight") then
				result.Lights += 1
			end
		end
		for _, model in folder:GetChildren() do
			result.Models += 1
			if model.Name == "Person" then
				result.People += 1
			end
		end
	end
	return result
end
local function show(label, id)
	local c = count(id)
	print(`{label}: parts {c.Parts}, people {c.People}, lights {c.Lights}`)
	return c
end

-- The state arrives before the body does
local mine = makeState(ME)
remotes.TownState(mine)
run(1)
assert(count(ME).Parts == 0)
local host, hat = makeHost(ME, 0)
run(3)
local full = show("own town", ME)
assert(full.People == 24 and full.Models == 24 + 4 + 16, "everything is standing")
assert(full.Lights > 0 and full.Lights <= 6)
assert(hat.Transparency == 1, "the hat gave way to the head's town")

-- Nothing is rebuilt when nothing changed
local hut = renderer.BuildingModel(ME, 1)
remotes.TownState(mine)
run(1)
assert(renderer.BuildingModel(ME, 1) == hut, "unchanged buildings are left alone")

-- Damage touches only the damaged one
local cottage = renderer.BuildingModel(ME, 4)
mine.Buildings[1].Health = 0.2
mine.Buildings[2].Health = 0.6
mine.Flood = 0.8
remotes.TownState(mine)
remotes.TownEvents(ME, { { Kind = "Quake", Amount = 0.8 }, { Kind = "Broken", BuildingId = 1 } })
run(1.2)
assert(renderer.BuildingModel(ME, 1) ~= hut and renderer.BuildingModel(ME, 4) == cottage)
show("hurt and flooded", ME)
mine.Buildings[1].Health, mine.Flood = 1, 0
remotes.TownState(mine)
remotes.TownEvents(ME, { { Kind = "Repaired", BuildingId = 1 }, { Kind = "RequestDone", Text = "" } })
run(8)

-- The body grows in place
for scale = 4.1, 5, 0.1 do
	host:SetAttribute("BodyScale", scale)
	signalOf(host, "AttributeBodyScale"):Fire()
	run(0.05)
end
assert(renderer.BuildingModel(ME, 4) == cottage, "growing does not rebuild")
assert(math.abs(renderer.GetView(ME).Scale - 5) < 0.01)

-- Night, then resting: the dancers gather
workspace:SetAttribute("IsNight", true)
run(20)

-- Pose the welds and look at the result
local function solve(part)
	if part.Name == "UpperTorso" or part.Name == "Head" then
		return part.CFrame
	end
	local weld = part:FindFirstChildOfClass("Weld")
	return solve(weld.Part0) * weld.C0
end
local list = {}
for _, part in workspace.Towns:GetDescendants() do
	if part:IsA("BasePart") then
		local color = part.Color
		table.insert(list, {
			shape = if part:IsA("WedgePart")
				then "Wedge"
				elseif part:FindFirstChildOfClass("SpecialMesh") then "Ellipsoid"
				else part.Shape.Name,
			size = { part.Size.X, part.Size.Y, part.Size.Z },
			cf = { solve(part):GetComponents() },
			color = { color.R, color.G, color.B },
			material = part.Material.Name,
			transparency = part.Transparency,
			shadow = part.CastShadow,
		})
	end
end
local out = process.args[1]
if out then
	fs.writeFile(out .. "/live.json", serde.encode("json", { live = { parts = list } }))
end

-- Somebody else's town, near and then far
local other = makeState(9)
makeHost(9, 60)
remotes.TownState(other)
run(3)
assert(show("neighbour, near", 9).People == 6)
eye = CFrame.new(0, 10, -160)
run(2)
assert(show("neighbour, further", 9).People == 0)
eye = CFrame.new(0, 10, -600)
run(2)
show("neighbour, far", 9)
eye = CFrame.new(0, 10, -40)

-- Respawn
local oldHost = host
oldHost.Parent = nil
signalOf(oldHost, "Ancestry"):Fire()
table.remove(tagged, table.find(tagged, oldHost))
assert(workspace.Towns:FindFirstChild(`Town_{ME}`) == nil, "gone at once with the body")
run(1)
makeHost(ME, 0)
run(3)
local again = show("after respawn", ME)
assert(again.People == 24 and again.Models == 44)

remotes.TownRemoved(9)
run(1)
assert(workspace.Towns:FindFirstChild("Town_9") == nil)

local preview = renderer.PreviewModel("Windmill", 2)
assert(preview.Parent == nil and preview:FindFirstChildWhichIsA("BasePart").Anchored)
print("PASS")
