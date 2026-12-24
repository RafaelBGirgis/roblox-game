-- Builds a blocky giant and a whole town with the game's real Deck and BuildingModels, without Roblox Studio, and
-- writes every part to JSON for page.html. Run: lune run tests/preview/dump.luau <out folder>   (see shoot.mjs)
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local out = process.args[1] or "/tmp/preview"
local SRC = "src/"
local SCALE = 4

-- A tiny stand-in for the DataModel: `script.Parent.X` walks folders, `require` loads the file behind a node
local loaded = {}
local shared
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
shared = node(SRC .. "shared")

-- Lune 0.10's CFrame.lookAt faces backwards; this one matches Roblox
local RealCFrame = setmetatable({
	lookAt = function(from, to)
		local look = (to - from).Unit
		local right = look:Cross(roblox.Vector3.yAxis).Unit
		return roblox.CFrame.fromMatrix(from, right, right:Cross(look), -look)
	end,
}, { __index = roblox.CFrame })

local environment
local function load(target)
	local path = target.Path .. ".luau"
	if loaded[path] == nil then
		local scope = table.clone(environment)
		scope.script = target
		loaded[path] = luau.load(fs.readFile(path), { debugName = path, environment = scope, injectGlobals = true })()
	end
	return loaded[path]
end
environment = {
	require = load,
	game = {
		GetService = function()
			return {
				WaitForChild = function()
					return shared
				end,
			}
		end,
	},
	Instance = roblox.Instance,
	CFrame = RealCFrame,
	Vector3 = roblox.Vector3,
	Vector2 = roblox.Vector2,
	Color3 = roblox.Color3,
	Enum = roblox.Enum,
	typeof = typeof,
}

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local Body = load(shared.Body)
local DistrictConfig = load(shared.Config.DistrictConfig)
local BuildingConfig = load(shared.Config.BuildingConfig)
local Kit = load(node(SRC .. "client/Town/Kit"))
local Deck = load(node(SRC .. "client/Town/Deck"))
local BuildingModels = load(node(SRC .. "client/Town/BuildingModels"))

local function numbers(cf)
	return { cf:GetComponents() }
end

local function dumpHandle(list, handle, counts, key)
	counts[key] = (counts[key] or 0) + #handle.Items
	for _, item in handle.Items do
		local part = item.Part
		local c = part.Color
		table.insert(list, {
			shape = item.Spec.Shape,
			size = { part.Size.X, part.Size.Y, part.Size.Z },
			cf = numbers(part.CFrame),
			color = { c.R, c.G, c.B },
			material = part.Material.Name,
			transparency = part.Transparency,
			shadow = part.CastShadow,
		})
	end
end

local function bodyBlock(list, size, cf, color, shape)
	table.insert(list, {
		shape = shape or "Block",
		size = { size.X * SCALE, size.Y * SCALE, size.Z * SCALE },
		cf = numbers(cf.Rotation + cf.Position * SCALE),
		color = color,
		material = "SmoothPlastic",
		transparency = 0,
		shadow = true,
		body = true,
	})
end

-- R15 block body at rest, or in mid-stride; torso centre is the origin
local function giant(list, stride)
	local skin, shirt, trousers = { 0.96, 0.8, 0.62 }, { 0.3, 0.46, 0.72 }, { 0.28, 0.3, 0.4 }
	bodyBlock(list, Vector3.new(2, 1.6, 1), CFrame.new(), shirt)
	bodyBlock(
		list,
		Vector3.new(1.2, 1.2, 1.2),
		CFrame.new(0, 1.4, 0) * CFrame.Angles(0, 0, math.rad(90)),
		skin,
		"Cylinder"
	)
	for _, x in { -0.22, 0.22 } do
		bodyBlock(list, Vector3.new(0.11, 0.2, 0.04), CFrame.new(x, 1.48, -0.575), { 0.12, 0.1, 0.12 })
	end
	bodyBlock(list, Vector3.new(0.34, 0.05, 0.04), CFrame.new(0, 1.18, -0.595), { 0.12, 0.1, 0.12 })
	bodyBlock(list, Vector3.new(2, 0.4, 1), CFrame.new(0, -1, 0), trousers)
	for _, side in { -1, 1 } do
		local swing = CFrame.new(side * 1.5, 0.563, 0) * CFrame.Angles(side * stride, 0, 0)
		bodyBlock(list, Vector3.new(1, 1.169, 1), swing * CFrame.new(0, -0.394, 0), shirt)
		local elbow = swing * CFrame.new(0, -0.98, 0) * CFrame.Angles(math.abs(stride) * 0.5, 0, 0)
		bodyBlock(list, Vector3.new(1, 1.05, 1), elbow * CFrame.new(0, -0.4, 0), skin)
		bodyBlock(list, Vector3.new(1, 0.3, 1), elbow * CFrame.new(0, -1.07, 0), skin)
		local hip = CFrame.new(side * 0.5, -1.2, 0) * CFrame.Angles(-side * stride, 0, 0)
		bodyBlock(list, Vector3.new(1, 1.217, 1), hip * CFrame.new(0, -0.5, 0), trousers)
		local knee = hip * CFrame.new(0, -1.1, 0) * CFrame.Angles(-math.abs(stride) * 0.6, 0, 0)
		bodyBlock(list, Vector3.new(1, 1.193, 1), knee * CFrame.new(0, -0.5, 0), trousers)
		bodyBlock(list, Vector3.new(1, 0.3, 1), knee * CFrame.new(0, -1.2, 0), { 0.2, 0.18, 0.2 })
	end
end

local HEAD_FROM_TORSO = CFrame.new(0, 1.4, 0)
local function partOrigin(districtId)
	return if DistrictConfig[districtId].BodyPart == "Head" then HEAD_FROM_TORSO else CFrame.new()
end

local TOWN = {
	LeftShoulder = { "Hut", "RainBarrel", "Farm", "Cottage", "Hut", "Storehouse" },
	RightShoulder = { "Windmill", "Hut", "Square", "Dock", "Cottage", "Springs" },
	Back = { "Hut", "IceMine", "Cottage", "Farm", "BridgeHouse", "Hut", "Storehouse", "Square" },
	Head = { "Lantern", "Windmill", "Hut", "Cottage", "Farm" },
}

local function town(night, level, options)
	options = options or {}
	local list, counts = {}, {}
	giant(list, options.Stride or 0)
	local id = 0
	for _, districtId in { "LeftShoulder", "RightShoulder", "Back", "Head" } do
		if options.Only and not options.Only[districtId] then
			continue
		end
		local origin = partOrigin(districtId)
		local deck = Deck.Build(districtId, SCALE, level, nil, origin * Body.DeckOffset(districtId, 1))
		Kit.SetNight(deck, night)
		dumpHandle(list, deck, counts, "Deck " .. districtId)
		if options.Flood then
			dumpHandle(
				list,
				Deck.BuildFlood(
					districtId,
					SCALE,
					nil,
					origin * Body.DeckOffset(districtId, 1) * CFrame.new(0, 0.07, 0)
				),
				counts,
				"Flood"
			)
		end
		for plot, kind in TOWN[districtId] do
			id += 1
			local handle = BuildingModels.Build(kind, {
				Culture = options.Culture,
				Variant = id,
				Level = level,
				Condition = if options.Condition then options.Condition(id) else nil,
				Progress = if options.Progress then options.Progress(id) else nil,
			}, SCALE, origin * Body.PlotOffset(districtId, plot, 1), nil)
			Kit.SetNight(handle, night)
			dumpHandle(list, handle, counts, "Buildings")
		end
	end
	local total = 0
	for _, count in counts do
		total += count
	end
	counts.Total = total
	return { parts = list, counts = counts }
end

local function lineup(night, look)
	local list, counts = {}, {}
	local kinds = {}
	for kind, config in BuildingConfig do
		kinds[config.Order] = kind
	end
	for i, kind in kinds do
		local place = CFrame.new(((i - 1) % 6 - 2.5) * 0.56, 0, if i > 6 then -0.35 else 0.35)
		local l = table.clone(look)
		l.Variant = i
		local handle = BuildingModels.Build(kind, l, SCALE, place, nil)
		Kit.SetNight(handle, night)
		dumpHandle(list, handle, counts, kind)
	end
	return { parts = list, counts = counts }
end

local scenes = {
	day = town(false, 3),
	night = town(true, 3),
	stride = town(false, 3, { Stride = 0.9 }),
	simple = town(false, 2, { Culture = "Sea" }),
	blocks = town(true, 1),
	young = town(false, 3, { Only = { LeftShoulder = true } }),
	hurt = town(false, 3, {
		Culture = "Rain",
		Flood = true,
		Condition = function(id)
			return if id % 3 == 0 then "Broken" elseif id % 3 == 1 then "Damaged" else nil
		end,
		Progress = function(id)
			return if id % 6 == 5 then 0.55 else nil
		end,
	}),
	kinds = lineup(false, {}),
	kindsNight = lineup(true, { Culture = "Sea" }),
	kindsBuild = lineup(false, { Progress = 0.6 }),
	kindsDamaged = lineup(false, { Condition = "Damaged" }),
	kindsBroken = lineup(false, { Condition = "Broken" }),
	kindsSimple = lineup(false, { Level = 2, Culture = "Sun" }),
	kindsBlocks = lineup(false, { Level = 1, Culture = "Rest" }),
}

-- Every kind must have a body at every level, stage and condition
for kind in BuildingConfig do
	for level = 1, 3 do
		for _, look in { { Progress = 0 }, { Progress = 0.3 }, { Condition = "Damaged" }, { Condition = "Broken" }, {} } do
			look.Level = level
			for variant = 1, 4 do
				look.Variant = variant
				BuildingModels.Build(kind, look, SCALE, CFrame.new(), nil)
			end
		end
	end
end

fs.writeFile(out .. "/scenes.json", serde.encode("json", scenes))
for _, name in { "day", "simple", "blocks", "kinds" } do
	local names = {}
	for key, count in scenes[name].counts do
		table.insert(names, `{key}={count}`)
	end
	table.sort(names)
	print(name, table.concat(names, " "))
end
