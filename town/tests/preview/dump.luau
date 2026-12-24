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
local WONDERS = { "SunTemple", "RainOrgan", "CoralPalace", "StarDome", "KiteTower", "DreamGarden" }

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

-- A stand-in for the golem (Shared/Golem draws the real one): R15 blocks at rest, or in mid-stride, with the hollow
-- chest of DistrictConfig.Chest, its doors `door` degrees open and the heart. Torso centre is the origin.
local HEART = { 1, 0.77, 0.36 }
local function giant(list, stride, door)
	local skin, shirt, trousers = { 0.62, 0.61, 0.57 }, { 0.62, 0.61, 0.57 }, { 0.46, 0.45, 0.43 }
	for _, side in { -1, 1 } do
		bodyBlock(list, Vector3.new(0.14, 2, 1.34), CFrame.new(side * 0.99, -0.17, -0.28), shirt)
		local hinge = CFrame.new(side * 0.99, -0.17, -0.97) * CFrame.Angles(0, math.rad(side * (door or 70)), 0)
		bodyBlock(list, Vector3.new(0.96, 1.9, 0.1), hinge * CFrame.new(side * -0.48, 0, 0), { 0.56, 0.55, 0.51 })
	end
	bodyBlock(list, Vector3.new(2.1, 2, 0.17), CFrame.new(0, -0.17, 0.415), shirt)
	bodyBlock(list, Vector3.new(2.1, 0.12, 1.4), CFrame.new(0, 0.82, -0.26), shirt)
	bodyBlock(list, Vector3.new(2.1, 0.3, 1.5), CFrame.new(0, -1.265, -0.28), trousers)
	bodyBlock(list, Vector3.new(0.2, 0.26, 0.2), CFrame.new(0, 0.36, -0.05) * CFrame.Angles(0.6, 0.7, 0.6), HEART)
	list[#list].material = "Neon"
	list[#list].heart = true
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
	Chest = { "MushroomCellar", "Storehouse", "DripWell", "Cottage", "HeartForge", "Hut", "Burrow", "EchoHall" },
}

-- What else may stand in the chest
local OTHERS = { "Springs", "Square", "Lantern", "Burrow", "DreamGarden", "MushroomCellar", "Hut", "EchoHall" }
local INDOOR = { "MushroomCellar", "DripWell", "Burrow", "HeartForge", "EchoHall", "Cottage", "Lantern", "DreamGarden" }

-- The same town once it has every wonder
local GRAND = {
	LeftShoulder = { "SunTemple", "RainBarrel", "Farm", "Cottage", "RainOrgan", "Storehouse" },
	RightShoulder = { "CoralPalace", "Hut", "Square", "Dock", "Cottage", "KiteTower" },
	Back = { "Hut", "DreamGarden", "Cottage", "Farm", "BridgeHouse", "Hut", "Storehouse", "Square" },
	Head = { "Lantern", "Windmill", "Hut", "StarDome", "Farm" },
	Chest = TOWN.Chest,
}

local function town(night, level, options)
	options = options or {}
	local list, counts = {}, {}
	giant(list, options.Stride or 0, options.Door)
	local id = 0
	for _, districtId in { "LeftShoulder", "RightShoulder", "Back", "Head", "Chest" } do
		if options.Only and not options.Only[districtId] then
			continue
		end
		local origin = partOrigin(districtId)
		local inside = DistrictConfig[districtId].Inside == true
		local lit = night or inside
		local deck = Deck.Build(
			districtId,
			SCALE,
			level,
			nil,
			origin * Body.DeckOffset(districtId, 1),
			{ Empty = options.Empty }
		)
		Kit.SetNight(deck, lit)
		if options.Backlit then
			Kit.SetBacklit(deck, true)
		end
		dumpHandle(list, deck, counts, "Deck " .. districtId)
		if options.Empty then
			continue
		end
		if options.Flood and inside then
			local water = Deck.BuildFlood(districtId, SCALE, nil, origin * Body.DeckOffset(districtId, 1))
			local part, height = water.Root.Part, 0.24
			part.Size = Vector3.new(part.Size.X, height * SCALE, part.Size.Z)
			part.CFrame *= CFrame.new(0, height / 2 * SCALE, 0)
			dumpHandle(list, water, counts, "Flood")
		elseif options.Flood then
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
		for plot, kind in (options.Plan or TOWN)[districtId] do
			id += 1
			local handle = BuildingModels.Build(kind, {
				Culture = options.Culture,
				Variant = id,
				Level = level,
				Condition = if options.Condition then options.Condition(id) else nil,
				Progress = if options.Progress then options.Progress(id) else nil,
				Inside = inside,
			}, SCALE, origin * Body.PlotOffset(districtId, plot, 1), nil)
			Kit.SetNight(handle, lit)
			dumpHandle(
				list,
				handle,
				counts,
				if inside or districtId == "Back" then `{districtId} buildings` else "Buildings"
			)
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
		if config.Culture == nil and config.Place ~= "Inside" then
			table.insert(kinds, kind) -- the wonders and the chest's own have pictures of their own
		end
	end
	table.sort(kinds, function(a, b)
		return BuildingConfig[a].Order < BuildingConfig[b].Order
	end)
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

local function wonders(night, level, look)
	local list, counts = {}, {}
	for i, kind in WONDERS do
		local l = table.clone(look or {})
		l.Variant, l.Level = i, level
		local place = CFrame.new((i - 3.5) * 0.62, 0, 0)
		local handle = BuildingModels.Build(kind, l, SCALE, place, nil)
		Kit.SetNight(handle, night)
		dumpHandle(list, handle, counts, kind)
	end
	return { parts = list, counts = counts }
end

-- Everything made for the chest, the low versions included
local function indoor(night, look)
	local list, counts = {}, {}
	for i, kind in INDOOR do
		local l = table.clone(look)
		l.Variant, l.Inside = i, true
		local place = CFrame.new(((i - 1) % 4 - 1.5) * 0.56, 0, if i > 4 then -0.35 else 0.35)
		local handle = BuildingModels.Build(kind, l, SCALE, place, nil)
		Kit.SetNight(handle, night)
		dumpHandle(list, handle, counts, kind)
	end
	return { parts = list, counts = counts }
end

local CHEST = { Only = { Chest = true }, Door = 125 }
local function chest(night, level, extra)
	local options = table.clone(CHEST)
	for key, value in extra or {} do
		options[key] = value
	end
	return town(night, level, options)
end
local function hurt(id)
	return if id % 3 == 0 then "Broken" elseif id % 3 == 1 then "Damaged" else nil
end

local scenes = {
	shut = town(false, 4, { Door = 0 }),
	chest4 = chest(false, 4),
	chest3 = chest(false, 3),
	chest2 = chest(false, 2),
	chest1 = chest(false, 1),
	chestNight = chest(true, 4),
	chestNight2 = chest(true, 2, { Backlit = true }),
	chestOthers = chest(false, 4, { Plan = { Chest = OTHERS }, Culture = "Rest" }),
	chestBare = chest(false, 4, { Plan = { Chest = {} } }),
	chestEmpty4 = chest(false, 4, { Empty = true }),
	chestEmpty3 = chest(false, 3, { Empty = true }),
	chestEmpty2 = chest(false, 2, { Empty = true }),
	chestHurt = chest(false, 4, { Condition = hurt, Flood = true }),
	chestBuild = chest(false, 4, {
		Progress = function(id)
			return id / 9
		end,
	}),
	indoor4 = indoor(true, {}),
	indoor3 = indoor(true, { Level = 3 }),
	indoor2 = indoor(true, { Level = 2 }),
	indoor1 = indoor(true, { Level = 1 }),
	indoorDamaged = indoor(true, { Condition = "Damaged" }),
	indoorBroken = indoor(true, { Condition = "Broken" }),
	medium = town(false, 3),
	low = town(false, 2),
	grand = town(false, 4, { Plan = GRAND }),
	grandNight = town(true, 4, { Plan = GRAND }),
	grandMedium = town(false, 3, { Plan = GRAND }),
	grandLow = town(false, 2, { Plan = GRAND }),
	fightLow = town(false, 2, {
		Condition = function(id)
			return if id % 3 == 0 then "Broken" elseif id % 3 == 1 then "Damaged" else nil
		end,
	}),
	fightBlocks = town(false, 1, {
		Condition = function(id)
			return if id % 3 == 0 then "Broken" elseif id % 3 == 1 then "Damaged" else nil
		end,
	}),
	wonders4 = wonders(false, 4),
	wonders3 = wonders(false, 3),
	wonders2 = wonders(false, 2),
	wonders1 = wonders(false, 1),
	wondersNight = wonders(true, 4),
	wondersDamaged = wonders(false, 4, { Condition = "Damaged" }),
	wondersBroken = wonders(false, 4, { Condition = "Broken" }),
	wondersBuild = wonders(false, 4, { Progress = 0.6 }),
	day = town(false, 4),
	night = town(true, 4),
	stride = town(false, 4, { Stride = 0.9 }),
	blocks = town(true, 1),
	young = town(false, 4, { Only = { LeftShoulder = true } }),
	hurt = town(false, 4, {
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
	kindsMedium = lineup(false, { Level = 3 }),
	kindsSimple = lineup(false, { Level = 2, Culture = "Sun" }),
	kindsBlocks = lineup(false, { Level = 1, Culture = "Rest" }),
}

-- Every kind must have a body at every level, stage and condition
for kind in BuildingConfig do
	for level = 1, 4 do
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
for _, name in
	{
		"chest4",
		"chest3",
		"chest2",
		"chest1",
		"chestEmpty4",
		"chestEmpty3",
		"chestEmpty2",
		"indoor4",
		"indoor3",
		"indoor2",
		"indoor1",
		"day",
		"medium",
		"low",
		"blocks",
		"grand",
		"grandMedium",
		"grandLow",
		"kinds",
		"kindsMedium",
		"kindsSimple",
		"kindsBlocks",
		"wonders4",
		"wonders3",
		"wonders2",
		"wonders1",
	}
do
	local names = {}
	for key, count in scenes[name].counts do
		table.insert(names, `{key}={count}`)
	end
	table.sort(names)
	print(name, table.concat(names, " "))
end
