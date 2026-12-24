-- Pictures of golems: writes scenes for page.html. Run from the town folder, then golem.mjs:
--   lune run tests/preview/golem.luau /tmp/golem-preview
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Rig = require("./golem_rig")

local CFrame, Vector3, Color3 = roblox.CFrame, roblox.Vector3, roblox.Color3
local Loader, Golem = Rig.Loader, Rig.Golem
local out = process.args[1] or "/tmp/golem-preview"
local GROUND = -15.3 -- of page.html

local Body = Loader.Require("src/shared/Body.luau")
local DistrictConfig = Loader.Require("src/shared/Config/DistrictConfig.luau")
local Kit = Loader.Require("src/client/Town/Kit.luau")
local Deck = Loader.Require("src/client/Town/Deck.luau")
local BuildingModels = Loader.Require("src/client/Town/BuildingModels.luau")

local TOWN = {
	LeftShoulder = { "Hut", "RainBarrel", "Farm", "Cottage", "Hut", "Storehouse" },
	RightShoulder = { "Windmill", "Hut", "Square", "Dock", "Cottage", "Springs" },
	Back = { "Hut", "IceMine", "Cottage", "Farm", "BridgeHouse", "Hut", "Storehouse", "Square" },
	Head = { "Lantern", "Windmill", "Hut", "Cottage", "Farm" },
	Chest = { "Storehouse", "Cottage", "Hut", "Hut", "Springs", "Cottage", "Lantern", "Hut" },
}

local function write(list, part, at, shape, material)
	local c = part.Color
	table.insert(list, {
		shape = shape,
		size = { part.Size.X, part.Size.Y, part.Size.Z },
		cf = { at:GetComponents() },
		color = { c.R, c.G, c.B },
		material = material or part.Material.Name,
		transparency = part.Transparency,
		shadow = part.CastShadow,
	})
end

local function shapeOf(part)
	return if part:IsA("WedgePart")
		then "Wedge"
		elseif part:FindFirstChildOfClass("SpecialMesh") then "Ellipsoid"
		else part.Shape.Name
end

local function plain(list, scale, frame, size, color)
	local part = roblox.Instance.new("Part")
	part.Size = size * scale
	part.Color = color
	part.CastShadow = true
	write(list, part, frame, "Block")
end

-- The land and houses of the districts in `only`; the floors inside are stand-ins until Deck has them.
local function addTown(list, model, scale, only)
	for id in only do
		local part = Body.Part(model, id)
		local place = part.CFrame
		local origin = (place.Rotation + place.Position / scale) * Body.DeckOffset(id, 1)
		if id == "Chest" then
			for floor = 0, 2 do
				plain(
					list,
					scale,
					place * CFrame.new(Vector3.new(0, -1.13 + floor * 0.62, -0.31) * scale),
					Vector3.new(1.84, 0.06, 1.28),
					Color3.fromRGB(178, 128, 82)
				)
			end
		else
			for _, item in Deck.Build(id, scale, 4, nil, origin).Items do
				write(list, item.Part, item.Part.CFrame, item.Spec.Shape)
			end
		end
		for plot, kind in TOWN[id] do
			local at = (place.Rotation + place.Position / scale) * Body.PlotOffset(id, plot, 1)
			local size = if id == "Chest" then 0.62 else 1
			local handle = BuildingModels.Build(kind, { Variant = plot, Level = 4 }, scale * size, CFrame.new(), nil)
			for _, item in handle.Items do
				local frame = item.Part.CFrame
				write(
					list,
					item.Part,
					(at.Rotation + at.Position * scale) * (frame.Rotation + frame.Position),
					item.Spec.Shape
				)
			end
		end
	end
end

local ALL = {}
for id in DistrictConfig do
	ALL[id] = true
end

local function golem(list, options)
	local scale = options.Scale or 4
	local height = if options.Sit then 1.46 else 3
	local frame = CFrame.new(options.X or 0, GROUND + height * scale, options.Z or 0)
		* CFrame.Angles(0, math.rad(options.Yaw or 0), 0)
	local model = Rig.Body(scale, options.Pose or Rig.Poses.Idle, frame)
	Golem.Dress(model, scale, options.Kind or "Fieldstone", options.Seed or 7)
	for _, item in Rig.Solve(model, options.Door or 70) do
		write(list, item.Part, item.At, shapeOf(item.Part))
	end
	addTown(list, model, scale, options.Town or {})
	return list
end

local KINDS = {}
for id, kind in Rig.Config.Kinds do
	KINDS[kind.Order] = id
end

local scenes = {
	bare = { parts = golem({}, { Door = 0 }) },
	open = { parts = golem({}, { Door = 70, Town = { Chest = true } }) },
	town = { parts = golem({}, { Door = 125, Town = ALL }) },
	young = { parts = golem({}, { Door = 70, Town = { LeftShoulder = true, Chest = true } }) },
	walk = { parts = golem({}, { Pose = Rig.Poses.Walk, Town = ALL }) },
	run = { parts = golem({}, { Pose = Rig.Poses.Run, Town = { LeftShoulder = true, Chest = true } }) },
	jump = { parts = golem({}, { Pose = Rig.Poses.Jump, Town = ALL }) },
	sit = { parts = golem({}, { Pose = Rig.Poses.Sit, Sit = true, Door = 125, Town = ALL }) },
}
for name, look in
	{
		lineup = { Door = 70 },
		lineupShut = { Door = 0 },
		lineupTown = { Door = 100, Town = ALL },
		seeds = { Door = 20 },
	}
do
	local list = {}
	for i = 1, 5 do
		golem(list, {
			X = (3 - i) * 6.2,
			Scale = 1.25,
			Kind = if name == "seeds" then "Fieldstone" else KINDS[i],
			Seed = if name == "seeds" then i * 1237 else 7,
			Door = look.Door,
			Town = look.Town,
		})
	end
	scenes[name] = { parts = list }
end
for _, kind in KINDS do
	scenes[kind] = { parts = golem({}, { Kind = kind, Door = 35, Town = { Chest = true } }) }
end

-- Old Moss and a rival, built by the server's own code and moved in front of the camera
Rig.Stage()
local Moss = Loader.Require("src/server/World/Moss.luau")
local RivalBody = Loader.Require("src/server/World/RivalBody.luau")
local WorldConfig = Loader.Require("src/shared/Config/WorldConfig.luau")

-- `from` is the middle of the soles now
local function show(model, from, door, limbs, town)
	local list = {}
	local move = CFrame.new(0, GROUND, 0) * from:Inverse()
	for _, item in Rig.Solve(model, door, limbs) do
		write(list, item.Part, move * item.At, shapeOf(item.Part))
	end
	for id in town do
		local part = Body.Part(model, id)
		part.CFrame = if part:GetAttribute("Moved") then part.CFrame else move * part.CFrame
		part:SetAttribute("Moved", true)
	end
	addTown(list, model, Body.Scale(model), town)
	return { parts = list }
end
local spot = WorldConfig.OldMoss.Position
local mossAt = Loader.Environment.CFrame.lookAt(spot, Vector3.new(0, spot.Y, 0))
scenes.moss = show(Moss.Build(Rig.Workspace), mossAt, 125, nil, {})
scenes.mossTown = show(Moss.Build(Rig.Workspace), mossAt, 125, nil, ALL)
scenes.rival = show(RivalBody.Build("Rival", -10, 4, 3).Model, CFrame.identity, 0, nil, {})
scenes.rivalWalk = show(
	RivalBody.Build("Rival", -10, 4, 12).Model,
	CFrame.identity,
	0,
	{ LeftArm = 0.55, RightArm = -0.55, LeftLeg = -0.5, RightLeg = 0.5 },
	{ LeftShoulder = true, RightShoulder = true }
)
local group = {}
for i = 1, 5 do
	local model = RivalBody.Build("Rival", -10, 1.25, i * 7 + 2).Model
	local place = CFrame.new((3 - i) * 6.2, GROUND, 0)
	for _, item in Rig.Solve(model, 0) do
		write(group, item.Part, place * item.At, shapeOf(item.Part))
	end
end
scenes.rivals = { parts = group }

fs.writeFile(out .. "/scenes.json", serde.encode("json", scenes))
