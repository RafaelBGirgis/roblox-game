-- Runs the real TownStore, TownRenderer and PeopleController against a pretend client, without Roblox Studio:
-- quality levels, residents, festivals, a fight, a town growing, being hurt, flooding, the body growing and respawning, distance changes and removal.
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
-- The one side from which both the open chest and the terraces on the back can be seen
local SIDE = CFrame.new(33.9, 6, -21.2)
local FRONT, BEHIND = CFrame.new(-6, 10, -40), CFrame.new(6, 10, 40)
local eye = SIDE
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
	return { CFrame = eye, ViewportSize = roblox.Vector2.new(1280, 720) }
end)

roblox.implementMethod("Instance", "BulkMoveTo", function(_, parts, frames)
	for i, part in parts do
		part.CFrame = frames[i]
	end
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
	if path == "src/client/Town/Hollow.luau" and not fs.isFile(path) then
		-- The floors are gone; this stands in for as long as PeopleController still asks where they were
		return { HeartGround = Vector3.new(0, 1.24, 0), HeartRing = 0.2 }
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
	UserInputService = { TouchEnabled = false, MouseEnabled = true },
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
	UDim2 = roblox.UDim2,
	NumberRange = roblox.NumberRange,
	NumberSequence = roblox.NumberSequence,
	NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
	ColorSequence = roblox.ColorSequence,
	typeof = typeof,
}

local Maps = require("./cave_maps")
local HOME = Maps.Dug(Maps.home.Rock)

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
	for _ = 1, math.ceil(seconds * 60) do
		clock += 1 / 60
		sinceCheck += 1 / 60
		if sinceCheck > 0.3 then
			sinceCheck = 0
			local ok, problem = coroutine.resume(checker)
			assert(ok, problem)
		end
		stepped:Fire(1 / 60)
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
	for _, entry in Maps.home.Town do
		table.insert(plan, { entry[1], "Chest", (entry[3] - 1) * 12 + entry[2] })
	end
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
		Unlocked = { LeftShoulder = true, RightShoulder = true, Back = true, Head = true, Chest = true },
		Caves = { Chest = { Dug = HOME, Found = string.rep("0", 144) } },
		Golem = "Fieldstone",
		MostPeople = 60,
		Culture = { Sun = 0, Rain = 0, Sea = 0, Peak = 0, Wind = 0, Rest = 0 },
		Tier = 3,
		Flood = 0,
		Legends = {},
		NextBuildingId = 99,
		NextRequestId = 1,
		Clock = 0,
		Residents = {},
		Festivals = {},
		Discoveries = {},
	}
end

local function count(id)
	local folder = workspace.Towns:FindFirstChild(`Town_{id}`)
	local result = { Parts = 0, Draws = 0, People = 0, Residents = 0, Festive = 0, Names = 0, Lights = 0, Models = 0 }
	if folder then
		for _, thing in folder:GetDescendants() do
			if thing:IsA("BasePart") then
				result.Parts += 1
				result.Draws += if thing.Transparency < 1 then 1 else 0
				assert(thing:FindFirstChildOfClass("Weld"), "a part without a weld would fall off")
				assert(not thing.CanCollide and not thing.CanQuery and not thing.CanTouch and thing.Massless)
			elseif thing:IsA("PointLight") then
				result.Lights += 1
			elseif thing:IsA("BillboardGui") then
				result.Names += 1
			end
		end
		for _, model in folder:GetChildren() do
			result.Models += if model.Name == "Ladder" or model.Name == "Pick" then 0 else 1
			if model.Name == "Person" then
				result.People += 1
			elseif model.Name == "Resident" then
				result.Residents += 1
			elseif model.Name == "Festival" then
				result.Festive += 1
			end
		end
	end
	return result
end
local function show(label, id)
	local c = count(id)
	print(`{label}: parts {c.Parts}, people {c.People}, residents {c.Residents}, lights {c.Lights}`)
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
assert(full.People == 24 and full.Models == 24 + 5 + 25, "everything is standing")
assert(full.Lights > 0 and full.Lights <= 6)
assert(select(2, renderer.GetQuality()) == "High" and renderer.GetQuality() == "Auto")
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
local scenes = {}
local function capture(name)
	local list, labels = {}, {}
	for _, part in workspace.Towns:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local color = part.Color
			local place = solve(part)
			table.insert(list, {
				shape = if part:IsA("WedgePart")
					then "Wedge"
					elseif part:FindFirstChildOfClass("SpecialMesh") then "Ellipsoid"
					else part.Shape.Name,
				size = { part.Size.X, part.Size.Y, part.Size.Z },
				cf = { place:GetComponents() },
				color = { color.R, color.G, color.B },
				material = part.Material.Name,
				transparency = part.Transparency,
				shadow = part.CastShadow,
			})
			local sign = part:FindFirstChildOfClass("BillboardGui")
			if sign then
				local at = place.Position + sign.StudsOffsetWorldSpace
				local text = sign:FindFirstChildOfClass("TextLabel")
				local ink = text.TextColor3
				table.insert(labels, { text = text.Text, at = { at.X, at.Y, at.Z }, color = { ink.R, ink.G, ink.B } })
			end
		end
	end
	-- A plain body, so that the towns do not float
	for _, block in
		{
			{ { 2.1, 2, 0.17 }, { 0, -0.17, 0.415 }, { 0.6, 0.59, 0.55 } },
			{ { 0.14, 2, 1.34 }, { -0.99, -0.17, -0.28 }, { 0.6, 0.59, 0.55 } },
			{ { 0.14, 2, 1.34 }, { 0.99, -0.17, -0.28 }, { 0.6, 0.59, 0.55 } },
			{ { 2.1, 0.12, 1.4 }, { 0, 0.82, -0.26 }, { 0.6, 0.59, 0.55 } },
			{ { 2.1, 0.3, 1.5 }, { 0, -1.265, -0.28 }, { 0.46, 0.45, 0.43 } },
			{ { 0.2, 0.26, 0.2 }, { 0, 0.36, -0.05 }, { 1, 0.77, 0.36 } },
			{ { 1.15, 1.2, 1.15 }, { 0, 1.4, 0 }, { 0.6, 0.59, 0.55 } },
			{ { 1, 2.2, 1 }, { -1.5, -0.4, 0 }, { 0.6, 0.59, 0.55 } },
			{ { 1, 2.2, 1 }, { 1.5, -0.4, 0 }, { 0.6, 0.59, 0.55 } },
			{ { 2, 1.7, 1 }, { 0, -2.26, 0 }, { 0.46, 0.45, 0.43 } },
		}
	do
		local scale = renderer.GetView(ME).Scale
		local size, at = block[1], block[2]
		table.insert(list, {
			shape = "Block",
			size = { size[1] * scale, size[2] * scale, size[3] * scale },
			cf = { CFrame.new(at[1] * scale, at[2] * scale, at[3] * scale):GetComponents() },
			color = block[3],
			material = "SmoothPlastic",
			transparency = 0,
			shadow = true,
		})
	end
	scenes[name] = { parts = list, labels = labels }
end
capture("live")

-- Residents: one figure each, in the look the config gives them, with a name
for scale = 4.9, 4, -0.1 do
	host:SetAttribute("BodyScale", scale)
	signalOf(host, "AttributeBodyScale"):Fire()
end
workspace:SetAttribute("IsNight", false)
local ResidentConfig = load(node("src/shared/Config/ResidentConfig"))
for id in ResidentConfig do
	table.insert(mine.Residents, id)
end
table.sort(mine.Residents, function(a, b)
	return ResidentConfig[a].Order < ResidentConfig[b].Order
end)
remotes.TownState(mine)
run(8)
local lively = show("with residents", ME)
assert(
	lively.Residents == #mine.Residents and lively.Names == #mine.Residents and lively.People == 24 - #mine.Residents
)
capture("residents")

-- Festivals come and go without a trace
local FestivalConfig = load(node("src/shared/Config/FestivalConfig"))
local StyleConfig = load(node("src/shared/Config/StyleConfig"))
local before = count(ME)
for id in FestivalConfig do
	assert(StyleConfig.Festivals[id], `no look for {id}`)
	workspace:SetAttribute("IsNight", id == "LanternNight" or id == "TwoTowns")
	mine.Festival = id
	remotes.TownState(mine)
	run(9)
	assert(count(ME).Festive == 5, "a festival in every district")
	capture(id)
	show(id, ME)
end
workspace:SetAttribute("IsNight", false)

-- Every quality, by hand. The town is redrawn, nothing is left over.
mine.Festival = "SnowDay"
for _, name in { "Low", "Medium", "High" } do
	renderer.SetQuality(name)
	assert(renderer.GetQuality() == name)
	mine.Festival = "SnowDay"
	remotes.TownState(mine)
	run(5)
	if name ~= "High" then
		capture("SnowDay" .. name)
	end
	show(`{name}, festival`, ME)
	mine.Festival = nil
	remotes.TownState(mine)
	run(5)
	local plain = show(`{name}`, ME)
	assert(plain.Festive == 0 and plain.Residents == (if name == "Low" then 12 else #mine.Residents))
	if name ~= "High" then
		local most = if name == "Low" then 255 else 515
		for label, place in { ["from the front"] = FRONT, ["from behind"] = BEHIND } do
			eye = place
			run(1)
			assert(show(`{name}, {label}`, ME).Parts <= most, "too many parts")
		end
		eye = SIDE
		run(1)
	end
	capture("residents" .. name)
end
assert(count(ME).Models == before.Models, "the festival was cleared away")
renderer.SetQuality("Auto")
if process.args[1] then
	fs.writeFile(process.args[1] .. "/live.json", serde.encode("json", scenes))
end

-- A fight: a blow moves one weld; only a change of condition draws the building again
local fighter = renderer.BuildingModel(ME, 1)
mine.Buildings[1].Health = 0.7
remotes.TownState(mine)
run(1)
local hurt = renderer.BuildingModel(ME, 1)
assert(hurt ~= fighter)
mine.Buildings[1].Health = 0.45
remotes.TownState(mine)
run(1)
assert(renderer.BuildingModel(ME, 1) == hurt, "losing health within a condition draws nothing new")
mine.Buildings[1].Health = 1
remotes.TownState(mine)
run(1)

-- Automatic quality: down when it stutters, back up only after a long smooth stretch
local Quality = load(node("src/client/Town/Quality"))
local function watch(picker, rate, seconds)
	for _ = 1, seconds * rate do
		Quality.Step(picker, 1 / rate)
	end
	return Quality.Name(picker)
end
local picker = Quality.new("High", "High")
assert(watch(picker, 60, 60) == "High")
assert(watch(picker, 38, 9) == "Medium", "one step down")
assert(watch(picker, 50, 120) == "Medium", "neither good nor bad: stay")
assert(watch(picker, 60, 20) == "Medium" and watch(picker, 60, 15) == "High")
assert(watch(picker, 38, 9) == "Medium" and watch(picker, 60, 60) == "Medium", "burnt once, waits longer")
assert(watch(Quality.new("Medium", "Medium"), 60, 300) == "Medium", "a phone stays at medium")
assert(watch(Quality.new("Medium", "Medium"), 30, 120) == "Medium", "held at 30 by the device")
assert(watch(Quality.new("Medium", "Medium"), 20, 60) == "Low")
local loadingPicker = Quality.new("Medium", "Medium")
for _ = 1, 25 * 12 do -- 25 slow seconds behind the cover
	Quality.Hold(loadingPicker)
end
assert(watch(loadingPicker, 60, 10) == "Medium", "loading alone lowers nothing")

-- Every building has a model of its own, at every level, standing on its plot
local BuildingConfig = load(node("src/shared/Config/BuildingConfig"))
local BuildingModels = load(node("src/client/Town/BuildingModels"))
for kind, config in BuildingConfig do
	assert(BuildingModels.Has(kind), `BuildingModels has no model for {kind}`)
	local last = 0
	for level = 1, 4 do
		for _, condition in { "Broken", "Damaged", "Good" } do
			local sketch = BuildingModels.Sketch(kind, { Level = level, Condition = condition })
			assert(#sketch.Specs > 0)
			if condition == "Good" then
				assert(#sketch.Specs >= last, `{kind}: level {level} has less than the one below`)
				last = #sketch.Specs
				for _, spec in sketch.Specs do
					assert(
						config.Place ~= "Inside" or config.Hangs or spec.At.Position.Y > -0.02,
						`{kind} sinks into the floor below`
					)
					local reach = math.max(math.abs(spec.At.Position.X), math.abs(spec.At.Position.Z))
					assert(
						reach < 0.25 or config.Fit and config.Fit.W > 3,
						`{kind}: {spec.Shape} {reach} from the middle of its plot`
					)
				end
			end
		end
	end
	if config.Culture then
		assert(BuildingModels.Height(kind) > 0.85, `{kind} is no taller than a house`)
	end
end -- (cave_smoke.luau checks that what stands inside fits its cells)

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
eye = SIDE
run(1)

-- The inside of the chest: gone from behind, behind shut doors and from far away; back again whole
local function inWorld(id)
	return renderer.BuildingModel(ME, id).Parent ~= nil
end
local cellar, terrace = 17, 13
assert(inWorld(cellar) and inWorld(terrace), "both can be seen from the side")
local cellarModel = renderer.BuildingModel(ME, cellar)
eye = BEHIND
run(0.1)
assert(not inWorld(cellar) and inWorld(terrace), "from behind only the back")
eye = FRONT
run(0.1)
assert(inWorld(cellar) and not inWorld(terrace), "from the front only the chest")
assert(renderer.BuildingModel(ME, cellar) == cellarModel, "nothing was built again")
host = workspace:FindFirstChild("Giant")
host:SetAttribute("ChestDoor", 0)
run(0.5)
assert(inWorld(cellar), "the doors are still closing")
run(1)
assert(not inWorld(cellar), "the doors are shut")
local shut = count(ME)
mine.Buildings[cellar].Health = 0.2
remotes.TownState(mine)
run(1)
assert(count(ME).Parts <= shut.Parts + 1, "what nobody sees is not built")
host:SetAttribute("ChestDoor", 100)
run(1)
assert(inWorld(cellar) and renderer.BuildingModel(ME, cellar) ~= cellarModel, "caught up with the damage")
mine.Buildings[cellar].Health = 1
remotes.TownState(mine)
run(1)

-- Digging: only the rock near by changes, the houses stay, and the effect plays once
local Body = load(node("src/shared/Body"))
local Cave = load(node("src/shared/Cave"))
local PartPool = load(node("src/client/Battle/PartPool"))
local cellarNow = renderer.BuildingModel(ME, cellar)
local function rock() -- how many parts there are of each look
	local looks = {}
	for _, thing in workspace.Towns:FindFirstChild(`Town_{ME}`):FindFirstChild("Chest"):GetDescendants() do
		if thing:IsA("BasePart") then
			local at = solve(thing).Position
			local look =
				string.format("%s %.3f %.3f %.3f %s", tostring(thing.Size), at.X, at.Y, at.Z, tostring(thing.Color))
			looks[look] = (looks[look] or 0) + 1
		end
	end
	return looks
end
local function changes(old, new)
	local total = 0
	for look, count in new do
		total += math.max(0, count - (old[look] or 0))
	end
	for look, count in old do
		total += math.max(0, count - (new[look] or 0))
	end
	return total
end
local CELL = 6 * 12 + 7 -- rock between two hollows
assert(string.sub(HOME, CELL, CELL) == "0")
run(6)
local still = PartPool.Count()
local untouched = rock()
assert(changes(untouched, rock()) == 0)
renderer.Crumble("Chest", { CELL }, false)
run(0.2)
local flying = PartPool.Count()
assert(flying > still, "chips fly at once")
local guessed = rock()
local moved = changes(untouched, guessed)
print(`one dug cell: {moved} parts of the rock changed, {flying - still} bits fly`)
assert(moved > 0 and moved < 60, "the rock gives way at once, and only there")
mine.Caves.Chest.Dug = Cave.Set(HOME, CELL, true)
remotes.TownEvents(ME, { { Kind = "Dug", District = "Chest", Cells = { CELL }, Amount = 1 } })
remotes.TownState(mine)
run(1 / 60)
assert(PartPool.Count() <= flying, "one's own digging is not played twice")
run(3)
assert(changes(guessed, rock()) == 0, "the server agreed, nothing moves")
assert(renderer.BuildingModel(ME, cellar) == cellarNow, "houses stay as they are")
renderer.Crumble("Chest", { CELL }, true)
run(0.3)
assert(changes(untouched, rock()) == 0 or changes(guessed, rock()) > 0, "filled at once")
run(3)
assert(changes(guessed, rock()) == 0, "the server said no: it is as it was")
local quiet = PartPool.Count()
mine.Caves.Chest.Dug = HOME
remotes.TownEvents(ME, { { Kind = "Dug", District = "Chest", Cells = { CELL }, Amount = 0 } })
remotes.TownEvents(ME, { { Kind = "Secret", District = "Chest", Amount = CELL, Id = "Crystal", Text = "" } })
remotes.TownState(mine)
run(0.1)
assert(PartPool.Count() > quiet, "a friend's digging is played")
run(6)
assert(PartPool.Count() <= quiet + 2, "all chips are put away")
local strokes = os.clock()
for i = 1, 30 do -- a stroke with the finger: a cell every frame
	renderer.Crumble("Chest", { 3 * 12 + 1 + i % 10 }, i % 2 == 0)
	run(1 / 60)
end
print(`30 strokes took {math.floor((os.clock() - strokes) * 1000)} ms`)
run(4)

-- People inside keep to what is dug (once PeopleController knows the caves)
local function insiders()
	local list = {}
	local torso = host.UpperTorso.CFrame * Body.DeckOffset("Chest", 4)
	for _, model in workspace.Towns:FindFirstChild(`Town_{ME}`):GetChildren() do
		if model.Name == "Person" or model.Name == "Resident" then
			local at = torso:PointToObjectSpace(solve(model:FindFirstChildWhichIsA("BasePart")).Position) / 4
			if math.abs(at.X) < 0.93 and math.abs(at.Z) < 0.66 and at.Y > 0 and at.Y < 1.86 then
				table.insert(list, at)
			end
		end
	end
	return list
end
velocity = Vector3.new(0, 0, 9)
if fs.isFile("src/client/Town/CavePaths.luau") then
	local shape = Cave.Shape("Chest")
	local seen, lost = 0, 0
	for _ = 1, 240 do
		run(0.5)
		for _, at in insiders() do
			local column, row = math.floor(at.X / shape.Cell.X + 6) + 1, math.floor(at.Y / shape.Cell.Y) + 1
			seen += 1
			lost += if Cave.IsOpen(shape, HOME, column, row) then 0 else 1
		end
	end
	print(`in the caves: {seen / 240} people, {lost} of {seen} times inside the rock`)
	assert(lost <= seen * 0.02, "people keep to the caves")
end
run(1)
capture("chestLive")
mine.Flood = 1
remotes.TownState(mine)
run(25)
capture("chestFlood")
velocity = Vector3.zero
mine.Flood = 0
mine.Festival = "TwoTowns"
remotes.TownState(mine)
run(9)
capture("chestFestival")
mine.Festival = nil

-- Before anybody has moved in it is a small cave, and a server that knows no caves yet is no trouble
mine.Unlocked.Chest = nil
mine.Golem = "Clay"
mine.Caves = nil
remotes.TownState(mine)
run(3)
local cave = workspace.Towns:FindFirstChild(`Town_{ME}`):FindFirstChild("Chest")
assert(cave and #cave:GetChildren() > 20 and #cave:GetChildren() < 200, "the cave is there")
mine.Unlocked.Chest = true
mine.Caves = { Chest = { Dug = HOME, Found = "" } }
mine.Golem = nil -- a server that knows no golems yet
remotes.TownState(mine)
run(3)
mine.Golem = "Fieldstone"
remotes.TownState(mine)
if process.args[1] then
	fs.writeFile(process.args[1] .. "/live.json", serde.encode("json", scenes))
end
eye = SIDE
run(1)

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
assert(again.People + again.Residents == 24 and again.Models == 54)

-- Eight giants close together: what they cost all in all
for id = 10, 15 do
	makeHost(id, (id - 12) * 12)
	remotes.TownState(makeState(id))
end
eye = FRONT
for _, name in { "High", "Medium", "Low" } do
	renderer.SetQuality(name)
	run(6)
	local total = 0
	for _, id in { ME, 9, 10, 11, 12, 13, 14, 15 } do
		total += count(id).Parts
	end
	print(`eight giants, {name}: {total} parts`)
	assert(total <= (if name == "High" then 2400 elseif name == "Medium" then 1500 else 1100))
end

remotes.TownRemoved(9)
run(1)
assert(workspace.Towns:FindFirstChild("Town_9") == nil)

local preview = renderer.PreviewModel("Windmill", 2)
assert(preview.Parent == nil and preview:FindFirstChildWhichIsA("BasePart").Anchored)
print("PASS")
