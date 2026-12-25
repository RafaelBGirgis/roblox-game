-- Pictures of soldiers boarding a golem: a real fight of BoardingSim, drawn by the client's own modules on two dressed
-- golems. Run from the town folder, then boarding.mjs:
--   lune run tests/preview/boarding.luau /tmp/boarding-preview
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Rig = require("./golem_rig")

local CFrame, Vector3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance
local Loader, Golem = Rig.Loader, Rig.Golem
local out = process.args[1] or "/tmp/boarding-preview"
if not fs.isDir(out) then
	fs.writeDir(out)
end
local GROUND, SCALE, FRAME = -15.3, 4, 1 / 30

-- What the client's modules need besides data types ------------------------------------------------------------------------
local world = Instance.new("Workspace")
local camera = { CFrame = CFrame.new(0, 0, -40) }
roblox.implementMethod("Workspace", "BulkMoveTo", function(_, parts, frames)
	for index, part in parts do
		part.CFrame = frames[index]
	end
end)
roblox.implementProperty("Workspace", "CurrentCamera", function()
	return camera
end)
Loader.Environment.workspace = world
local Enum = roblox.Enum
Loader.Environment.Enum = setmetatable({}, {
	__index = function(_, key)
		return if key == "BulkMoveMode" then { FireCFrameChanged = 1 } else Enum[key]
	end,
})
local seed = 7
Loader.Environment.Random = {
	new = function()
		local function roll()
			seed = seed * 48271 % 2147483647
			return seed / 2147483647
		end
		return {
			NextNumber = function(_, low, high)
				return (low or 0) + roll() * ((high or 1) - (low or 0))
			end,
			NextUnitVector = function()
				return Vector3.new(roll() - 0.5, roll() - 0.5, roll() - 0.5).Unit
			end,
		}
	end,
}

local Fx = Loader.Require("src/client/Boarding/BoardingFx.luau")
local Store = Loader.Require("src/client/Boarding/PartStore.luau")
local SoldierParts = Loader.Require("src/client/Boarding/SoldierParts.luau")
local FxConfig = Loader.Require("src/shared/Config/BoardingFxConfig.luau")
local Sim = Loader.Require("src/shared/Sim/BoardingSim.luau")
local Rules = Loader.Require("src/shared/Config/BoardingConfig.luau")
local Grid = Loader.Require("src/shared/Grid.luau")
local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local GolemConfig = Loader.Require("src/shared/Config/GolemConfig.luau")

local function write(list, part, at, shape)
	local c = part.Color
	table.insert(list, {
		shape = shape,
		size = { part.Size.X, part.Size.Y, part.Size.Z },
		cf = { at:GetComponents() },
		color = { c.R, c.G, c.B },
		material = part.Material.Name,
		transparency = part.Transparency,
		shadow = true,
	})
end

local function shapeOf(part)
	return if part:IsA("WedgePart")
		then "Wedge"
		elseif part:FindFirstChildOfClass("SpecialMesh") then "Ellipsoid"
		else part.Shape.Name
end

-- Two golems side by side, the attacker at the other one's left ---------------------------------------------------------------
local function golem(kind, x, yaw)
	local frame = CFrame.new(x, GROUND + 3 * SCALE, 0) * CFrame.Angles(0, math.rad(yaw), 0)
	local model = Rig.Body(SCALE, Rig.Poses.Idle, frame)
	model:SetAttribute("BodyScale", SCALE)
	Golem.Dress(model, SCALE, kind, 7)
	return model
end

local function paint(land, id, letter, c1, r1, c2, r2)
	local cells = string.split(land[id].Cells, "")
	for column = c1, c2 do
		for row = r1, r2 do
			local cell = Grid.Cell(id, column, row)
			if not Grid.IsWay(id, cell) and not Grid.IsHeart(id, cell) then
				cells[cell] = letter
			end
		end
	end
	land[id].Cells = table.concat(cells)
end

local function town(id)
	local land = {}
	for grid in GridConfig.Grids do
		land[grid] = { Cells = Grid.Start(grid), Found = "" }
	end
	paint(land, "Chest", "1", 1, 36, 40, 37)
	paint(land, "Chest", "1", 9, 28, 32, 35)
	paint(land, "LeftShoulder", "r", 1, 18, 30, 18)
	paint(land, "RightShoulder", "r", 1, 18, 30, 18)
	return {
		TownId = id,
		Name = `Town {id}`,
		Land = land,
		Open = { Chest = true, LeftShoulder = true, RightShoulder = true },
		Buildings = {},
		Goods = {},
		Coins = 0,
		People = { Settlers = 60 },
		Castle = { Rank = 0, Walls = 0, Moat = 0 },
	}
end

-- The land itself is the owner's part of the game; here it is flat ground and a dark back wall
local function ground(list, model, state)
	for _, id in { "LeftShoulder", "RightShoulder", "Chest" } do
		local grid = GridConfig.Grids[id]
		local part = model:FindFirstChild(grid.BodyPart)
		local cave = grid.Kind == "Cave"
		for cell = 1, Grid.Count(id) do
			local letter = string.sub(state.Land[id].Cells, cell, cell)
			local at = Grid.Place(id, cell)
			local size, color = Vector3.new(1, 1, 1) * GridConfig.Cell, nil
			if cave then
				if letter == "1" then
					continue
				end
				size = Vector3.new(size.X, size.Y, grid.Depth)
				at += Vector3.new(0, GridConfig.Cell / 2, 0)
				color = { 0.4 + (cell * 7 % 5) * 0.012, 0.37, 0.34 }
			else
				at -= Vector3.new(0, 0.05, 0)
				size = Vector3.new(size.X, 0.1, size.Z)
				color = if letter == "r" then { 0.82, 0.72, 0.52 } else { 0.5, 0.7, 0.36 }
			end
			local place = part.CFrame * CFrame.new(at * SCALE)
			table.insert(list, {
				shape = "Block",
				size = { size.X * SCALE, size.Y * SCALE, size.Z * SCALE },
				cf = { place:GetComponents() },
				color = color,
				material = "SmoothPlastic",
				transparency = 0,
				shadow = true,
			})
		end
	end
end

local function stage(armies, quality, me)
	Fx.Clear()
	Fx.SetQuality(quality)
	local models = { golem("Slate", -10.5, 0), golem("Fieldstone", 10.5, 0) }
	local states = { town(1), town(2) }
	Fx.Start(function(id)
		return models[id]
	end, function()
		return me or 1
	end)
	local dice = 11
	local battle = Sim.new(function()
		dice = dice * 48271 % 2147483647
		return dice / 2147483647
	end)
	Sim.Join(battle, states[1], armies[1])
	Sim.Join(battle, states[2], armies[2])
	battle.Clock = Rules.AfterSeconds
	-- Attacker stands at the low X side: that is the other one's right hand (+X looks left when facing -Z)
	Sim.Board(battle, 1, 2, { X = -1, Y = 0, Z = 0 })
	return { Models = models, States = states, Battle = battle, Due = 0, Most = 0 }
end

local function run(set, seconds, till)
	local stepped = 0
	for _ = 1, math.round(seconds / FRAME) do
		stepped += FRAME
		if stepped >= Rules.StepSeconds then
			stepped -= Rules.StepSeconds
			Sim.Step(set.Battle, Rules.StepSeconds)
		end
		for _, event in set.Battle.Events do
			if event.Kind == "Rope" then
				event.Kinds = {}
				for index, id in event.Units do
					for _, unit in set.Battle.Units do
						if unit.Id == id then
							event.Kinds[index] = unit.Kind
						end
					end
				end
			end
			Fx.Event(event)
		end
		table.clear(set.Battle.Events)
		set.Due -= FRAME
		if set.Due <= 0 then
			set.Due = Rules.SendSeconds
			local snapshot = Sim.Snapshot(set.Battle)
			Fx.Seen(Sim.Read(snapshot), 0)
			Fx.Sides(snapshot.Sides)
		end
		Fx.Step(FRAME)
		set.Most = math.max(set.Most, Store.Count())
		if till and till(set) then
			break
		end
	end
end

-- Lune gives an error for a property that was never set
local function gone(part)
	local set, value = pcall(function()
		return part.LocalTransparencyModifier
	end)
	return set and value >= 1
end

local function picture(set, door)
	local list = {}
	for index, model in set.Models do
		for _, item in Rig.Solve(model, if index == 2 then door or 100 else 0) do
			if not gone(item.Part) then
				write(list, item.Part, item.At, shapeOf(item.Part))
			end
		end
		ground(list, model, set.States[index])
	end
	for _, part in world.Boarding:GetChildren() do
		if part.CFrame.Position.Y < 5000 and part.Transparency < 1 then
			write(list, part, part.CFrame, shapeOf(part))
		end
	end
	return { parts = list }
end

local scenes = {}
local STRONG = { Spears = 8, Archers = 6, Climbers = 6 }
local FEW = { Spears = 3, Archers = 3, Climbers = 1 }

for _, quality in { "High", "Medium", "Low" } do
	camera.CFrame = CFrame.new(0, 0, -30)
	local set = stage({ STRONG, STRONG }, quality)
	run(set, 0.3)
	if quality == "High" then
		scenes.throw = picture(set)
	end
	run(set, 0.65)
	scenes["ropes" .. quality] = picture(set)
	run(set, 40, function()
		local fighting = 0
		for _, unit in set.Battle.Units do
			fighting += if unit.On == 2 and unit.Fighting then 1 else 0
		end
		return fighting >= 9
	end)
	run(set, 0.8)
	scenes["fight" .. quality] = picture(set)
	run(set, 0.5)
	scenes["fightLater" .. quality] = picture(set)
	run(set, 25, function()
		Sim.Board(set.Battle, 1, 2, { X = -1, Y = 0, Z = 0 })
		return false
	end)
	print(quality, "most parts at once", set.Most, "limit", FxConfig.Quality[quality].Parts)
end

local set = stage({ STRONG, {} }, "High")
run(set, 90, function()
	Sim.Board(set.Battle, 1, 2, { X = -1, Y = 0, Z = 0 })
	local grip = set.Battle.Sides[2].Grip
	return grip ~= nil and grip.Share > 0.6
end)
scenes.held = picture(set)
run(set, 60, function()
	return set.Battle.Winner ~= nil
end)
run(set, 0.45)
scenes.burst = picture(set)
run(set, 2.4)
scenes.taken = picture(set)

local lineup = {}
for row, team in { FxConfig.Teams.Mine, FxConfig.Teams.Foe } do
	for index, kind in { "Spears", "Archers", "Climbers", "Militia" } do
		for near = 1, 2 do
			local place = CFrame.new((2.5 - index) * 1.5 + (near - 1.5) * 0.2, 0, (row - 1.5) * 1.8 + (near - 1) * 4.5)
				* CFrame.Angles(0, math.rad(25), 0)
			for _, piece in SoldierParts.List(kind, team, index + row, near == 1) do
				table.insert(lineup, {
					shape = piece.Shape,
					size = { piece.Size.X, piece.Size.Y, piece.Size.Z },
					cf = { (place * piece.At):GetComponents() },
					color = { piece.Color.R, piece.Color.G, piece.Color.B },
					material = "SmoothPlastic",
					transparency = 0,
					shadow = true,
				})
			end
		end
	end
end
scenes.kindsSoldiers = { parts = lineup }

Fx.Clear()
print("parts after Clear", Store.Count())
fs.writeFile(out .. "/scenes.json", serde.encode("json", scenes))
