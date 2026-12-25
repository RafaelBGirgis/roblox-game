-- The tiny people and the street from Blender in a full kingdom, with plain MeshParts standing in for the meshes:
-- nobody is a mesh before the meshes are there, then everybody is; hats, limbs and loads sit where they should, parts stay
-- in their budget, props stand on free ground beside a house or a road, and nothing is left behind.
-- Run from the town folder: lune run tests/city_street.luau
-- With a folder it also writes scene.json there, the district as the game puts it together (art/city/town.py draws it).
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Rig = require("./preview/golem_rig")
local Sample = require("./preview/people_town")

local Loader = Rig.Loader
local CFrame, Vector3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance
local OUT = process.args[1]
local ID = process.args[2] or "LeftShoulder"
local SCALE = 5

local failed, passed = 0, 0
local function check(name, ok, detail)
	if ok then
		passed += 1
	else
		failed += 1
	end
	print(`{if ok then "PASS" else "FAIL"}  {name}  ({detail or ""})`)
end

-- Shared/Meshes, whose sets arrive when the test says so
local here, waiting = {}, {}
Loader.Replace("src/shared/Meshes.luau", {
	Find = function(set)
		return here[set]
	end,
	Get = function(set, name)
		return if here[set] then here[set]:FindFirstChild(name) else nil
	end,
	When = function(set, callback)
		if here[set] then
			callback(here[set])
		else
			waiting[set] = waiting[set] or {}
			table.insert(waiting[set], callback)
		end
	end,
})
local function arrive()
	local Types = Loader.Require("src/shared/Config/CityMeshes/Types.luau")
	for _, groups in { Types.Buildings, Types.Others } do
		for _, group in groups do
			local set = Types.SetPrefix .. group
			local folder = Instance.new("Folder")
			for _, asset in Loader.Require(`src/shared/Config/CityMeshes/{group}.luau`) do
				for _, piece in asset.Pieces do
					local part = Instance.new("MeshPart")
					part.Name = piece.Mesh
					part.Size = piece.Size
					part.Anchored = true
					part:SetAttribute("Mesh", piece.Mesh)
					part.Parent = folder
				end
			end
			here[set] = folder
			for _, callback in waiting[set] or {} do
				callback(folder)
			end
		end
	end
end

local clock = 100
Loader.Environment.os = setmetatable({
	clock = function()
		return clock
	end,
}, { __index = os })
local camera = { CFrame = CFrame.new() }
Loader.Environment.workspace = { GetAttribute = function() end, CurrentCamera = camera }
local real = Loader.Environment.game.GetService
Loader.Environment.game = {
	GetService = function(self, name)
		return if name == "Players" then { LocalPlayer = { UserId = 7 } } else real(self, name)
	end,
}
math.randomseed(5)
Loader.Environment.Random = {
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
}

local Grid, GridConfig = Sample.Grid, Sample.GridConfig
local People = Loader.Require("src/shared/Config/CityPeopleConfig.luau")
local Props = Loader.Require("src/shared/Config/StreetPropsConfig.luau")
local Manifest = {
	People = Loader.Require("src/shared/Config/CityMeshes/People.luau"),
	Props = Loader.Require("src/shared/Config/CityMeshes/Props.luau"),
}
local CityPeople = Loader.Require("src/client/City/CityPeople.luau")
local StreetProps = Loader.Require("src/client/City/StreetProps.luau")
local state = Sample.Full()

-- Every key that the settings name is modelled
local missing = {}
local function known(group, key)
	if Manifest[group][key] == nil then
		table.insert(missing, key)
	end
end
for _, figure in People.Figures do
	for variant = 1, math.max(figure.Grown, figure.Child) do
		known("People", `{figure.Kind}{variant}`)
	end
end
for _, key in People.SoldierFigures do
	known("People", key)
end
for _, lists in { Props.Beside, Props.BesideKind, { Props.Road, Props.Lamps } } do
	for _, list in lists do
		for _, key in list do
			known("Props", key)
		end
	end
end
check("every figure and prop in the settings is modelled", #missing == 0, table.concat(missing, " "))

-- Where things stand
local spots, wrong = 0, 0
for id, grid in GridConfig.Grids do
	local owner = Grid.Owner(id, state.Buildings)
	for _, spot in StreetProps.Plan(state, id) do
		spots += 1
		local free = string.sub(state.Land[id].Cells, spot.Cell, spot.Cell) == "." and owner[spot.Cell] == nil
		local far = (spot.At - Grid.Place(id, spot.Cell)).Magnitude
		wrong += if free and far < GridConfig.Cell / 2 and grid.Kind == "Deck" then 0 else 1
	end
end
check("props stand on free ground", spots > 20 and wrong == 0, `{spots} in the whole kingdom, {wrong} wrong`)

local host = Rig.Body(SCALE, Rig.Poses.Idle, CFrame.new())
host:SetAttribute("BodyScale", SCALE)
host:SetAttribute("ChestDoor", 100)
host.UpperTorso.AssemblyLinearVelocity = Vector3.zero
local folder = Instance.new("Folder")
CityPeople.Start(nil, folder)
CityPeople.SetState(host, state)
CityPeople.SetQuality("High")
local body = host[GridConfig.Grids[ID].BodyPart]
local middle = body.CFrame * (Grid.Place(ID, (Grid.Count(ID) + 1) // 2) * SCALE)
camera.CFrame = Loader.Environment.CFrame.lookAt(middle + Vector3.new(0, 1.8, -2.6) * SCALE, middle)

local function run(seconds, each)
	for _ = 1, seconds * 60 do
		clock += 1 / 60
		CityPeople.Step(1 / 60)
		if each then
			each()
		end
	end
end
local function meshes()
	local count, plain = 0, 0
	for _, part in folder:GetChildren() do
		if part.Name == "Person" and part:IsA("MeshPart") then
			count += 1
		elseif part.Name == "Person" then
			plain += 1
		end
	end
	return count, plain
end

run(5)
local before = meshes()
arrive()
run(0.5)
local after, plain = meshes()
check(
	"plain people until the meshes are there, then nobody waits",
	before == 0 and after > 20,
	`{after} meshes, {plain} plain`
)

-- Limbs and loads near their bodies, at every moment
local function solve(part)
	local weld = part:FindFirstChildOfClass("Weld")
	return if weld and weld.Part0 then solve(weld.Part0) * weld.C0 * weld.C1:Inverse() else part.CFrame
end
local worst, most, frames, things, thingParts = 0, 0, 0, 0, 0
local bent = 0
run(25, function()
	frames += 1
	local people, parts = CityPeople.Count()
	most = math.max(most, parts)
	things, thingParts = CityPeople.Street(7)
	if frames % 30 ~= 0 then
		return
	end
	for _, part in folder:GetChildren() do
		local weld = part:FindFirstChildOfClass("Weld")
		if part.Name == "Person" and weld and weld.Part0 and weld.Part0.Parent == folder then
			local far = (solve(part).Position - solve(weld.Part0).Position).Magnitude / SCALE / People.Height
			worst = math.max(worst, far)
			if weld.C0.UpVector.Y < 0.9 then
				bent += 1
			end
		end
	end
end)
check("limbs and loads stay on their people", worst < 1.6, string.format("%.2f body heights at most", worst))
check("they move their limbs", bent > 50, `{bent}`)
check("people keep to their parts", most <= People.Quality.High.Parts, `{most}`)
check("the street is there", things >= 10 and things <= Props.Most.High, `{things} things in {thingParts} parts`)

if OUT then
	local Kit = Loader.Require("src/client/Town/Kit.luau")
	local DeckLand = Loader.Require("src/client/City/DeckLand.luau")
	local Models = Loader.Require("src/client/City/Models/init.luau")
	local list = {}
	local function write(part, at)
		local c = part.Color
		table.insert(list, {
			mesh = part:GetAttribute("Mesh"),
			shape = if part:IsA("MeshPart")
				then "Mesh"
				elseif part:IsA("WedgePart") then "Wedge"
				elseif part:FindFirstChildOfClass("SpecialMesh") then "Ellipsoid"
				else part.Shape.Name,
			size = { part.Size.X, part.Size.Y, part.Size.Z },
			cf = { at:GetComponents() },
			color = { c.R, c.G, c.B },
			glow = part.Material.Name == "Neon",
			clear = part.Transparency,
		})
	end
	local config = GridConfig.Grids[ID]
	local taken = {}
	for cell, building in Grid.Owner(ID, state.Buildings) do
		taken[cell] = building.Kind
	end
	local b = Kit.Sketch()
	DeckLand.Draw(b, {
		Id = ID,
		Cells = state.Land[ID].Cells,
		Found = state.Land[ID].Found,
		Taken = taken,
		Golem = "Fieldstone",
		TownId = 7,
		Paved = ID == "Crown",
	}, 4)
	local origin = body.CFrame.Rotation + body.CFrame.Position / SCALE
	for _, item in Kit.Build(b, ID, SCALE, origin * CFrame.new(config.Center), nil).Items do
		write(item.Part, item.Part.CFrame)
	end
	for _, building in state.Buildings do
		if building.Grid == ID then
			local size = GridConfig.Cell * SCALE
			local model = Models.Build(building.Kind, building.Level, "Full", building.Id, size, config.Kind)
			local place = Grid.Look(host, ID, building.Plot, building.Turn)
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					write(part, place * part.CFrame)
				end
			end
		end
	end
	local function rides(part)
		local weld = part:FindFirstChildOfClass("Weld")
		return if weld and weld.Part0 then rides(weld.Part0) else part
	end
	for _, part in folder:GetDescendants() do
		-- Only who is in this district
		if part:IsA("BasePart") and rides(part) == body then
			write(part, solve(part))
		end
	end
	fs.writeFile(`{OUT}/scene.json`, serde.encode("json", { middle = { middle.X, middle.Y, middle.Z }, parts = list }))
end

CityPeople.SetQuality("Low")
run(3)
check("none of it on weak devices", CityPeople.Street(7) == 0)
CityPeople.SetQuality("High")
run(3)
CityPeople.Remove(7)
check("nothing is left behind", #folder:GetChildren() == 0, `{#folder:GetChildren()}`)
print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
