-- The rock that players pack onto their golem (Shared/GolemMass) on a sculpted body, with blocks standing in for the meshes:
-- it grows level by level, follows the size of the golem, draws back from open caves and keeps off all land and rooms.
-- Run from the town folder: lune run tests/mass_body.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Loader = require("./roblox_loader")

local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame

local failed, passed = 0, 0
local function check(ok: any, what: string)
	if ok then
		passed += 1
	else
		failed += 1
		print(`FAIL  {what}`)
	end
end

local wanted: { [string]: boolean } = {}
local sets: { [string]: any } = {}
Loader.Replace("src/shared/Meshes.luau", {
	Want = function(set: string)
		wanted[set] = true
	end,
	Find = function(set: string)
		return sets[set]
	end,
	When = function() end,
})
local Rig = require("./preview/golem_rig")
local Golem = Rig.Golem
local GolemMass = Loader.Require("src/shared/GolemMass.luau")
local GolemConfig = Loader.Require("src/shared/Config/GolemConfig.luau")
local MassConfig = Loader.Require("src/shared/Config/MassConfig.luau")
local MeshConfig = Loader.Require("src/shared/Config/MeshConfig.luau")
local MassData = Loader.Require("src/shared/Config/MassMeshData/init.luau")
local GolemData = Loader.Require("src/shared/Config/GolemMeshData/init.luau")
local Grid = Loader.Require("src/shared/Grid.luau")
local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local LimbDoors = Loader.Require("src/client/City/LimbDoors.luau")

local function blocks(data: any): any
	local folder = Instance.new("Folder")
	for name in data do
		local part = Instance.new("Part")
		part.Name, part.Parent = name, folder
	end
	return folder
end

local MOST = MassConfig.MostLevel
local FULL: { [string]: number } = {}
for part in MassConfig.Parts do
	FULL[part] = MOST
end

local function rockOf(shell: any): { [string]: any }
	local list = {}
	for _, part in shell:GetChildren() do
		if string.sub(part.Name, 1, 4) == "Mass" then
			list[part.Name] = part
		end
	end
	return list
end

local function count(list: { [string]: any }): number
	local n = 0
	for _ in list do
		n += 1
	end
	return n
end

local function near(a: any, b: any): boolean
	return (a - b).Magnitude < 1e-2
end

-- Every kind has its rock: data, shapes and a set to make them
for kind in GolemConfig.Kinds do
	local data = MassData[kind]
	local set = MeshConfig.Sets["Mass" .. kind]
	check(data and set and set.Lazy, `{kind} has a set of rock, made when it is asked for`)
	local parts: { [string]: boolean } = {}
	for name, mesh in data or {} do
		check(fs.isFile(`src/server/Sculpture/Mass{kind}/{name}_1.luau`), `{kind} {name} has a shape`)
		local part = string.match(name, "^Mass(%a+)%d+$") or ""
		check(MassConfig.Parts[part], `{name} belongs to a part of MassConfig`)
		parts[part] = true
	end
	for part in MassConfig.Parts do
		check(parts[part], `{kind} has rock for {part}`)
	end
end

-- Dressing
local SCALE = 6
local model = Rig.Body(SCALE, {})
Golem.Dress(model, SCALE, "Fieldstone", 5)
GolemMass.Show(model, SCALE, { LeftArm = 3 })
check(count(rockOf(model.Golem)) == 0 and not wanted.MassFieldstone, "plain stones wear no rock")

sets.GolemFieldstoneLight = blocks(GolemData.Fieldstone)
local shell = Golem.Dress(model, SCALE, "Fieldstone", 5)
GolemMass.Show(model, SCALE, {})
check(not wanted.MassFieldstone, "a golem without rock asks for no meshes")
GolemMass.Show(model, SCALE, { LeftArm = 3 })
check(wanted.MassFieldstone and count(rockOf(shell)) == 0, "the first rock asks for them")
sets.MassFieldstoneLight = blocks(MassData.Fieldstone)
GolemMass.Show(model, SCALE, { LeftArm = 3 })
local rock = rockOf(shell)
check(count(rock) == 4 and rock.MassLeftArm2, "three pieces and a shelf on the left arm, none elsewhere")
local arm = rock.MassLeftArm2
check(
	arm.Hold.Part0 == model.LeftLowerArm and arm.Massless and not arm.CanCollide and not arm.CanQuery,
	"it hangs on the arm and touches nothing"
)
check(arm.Color == shell.LowerTorso.Color, "as light or dark as the body")

local last = Vector3.zero
for level = 1, MOST do
	GolemMass.Show(model, SCALE, { LeftArm = level })
	check(rockOf(shell).MassLeftArm2 == arm and arm.Size.X > last.X, `level {level} is bigger, and the same piece`)
	last = arm.Size
end
local data = MassData.Fieldstone.MassLeftArm2
check(
	near(arm.Size, data.Size * SCALE) and near(arm.Hold.C0.Position, data.At * SCALE),
	"the last level is the full mesh"
)

GolemMass.Show(model, SCALE * 2, { LeftArm = MOST })
check(near(arm.Size, data.Size * SCALE * 2), "a bigger golem has bigger rock")
GolemMass.Show(model, SCALE, FULL)
check(count(rockOf(shell)) == count(MassData.Fieldstone), "everything packed: all pieces")

-- Looking into a cave
for _, part in rockOf(shell) do
	part.LocalTransparencyModifier = 0 -- Lune has no value of its own for it
end
for id in GridConfig.Shells do
	local doors = LimbDoors.new(model, id, SCALE)
	LimbDoors.Set(doors, SCALE, 1, true)
	local own = if id == "Skull" then nil else "Mass" .. id
	for name, part in rockOf(shell) do
		if own and string.sub(name, 1, #own) == own then
			check(part.LocalTransparencyModifier == 1, `{name} makes way for {id}`)
		end
	end
	LimbDoors.Set(doors, SCALE, 1, false)
	LimbDoors.Destroy(doors)
end
for name, part in rockOf(shell) do
	check(part.LocalTransparencyModifier == 0, `{name} is back`)
end

-- Light meshes, by the names GolemController asks for. Lune's parts know no ApplyMesh, so these only count who asks
do
	local asked = 0
	local worn: { [string]: any } = {}
	local each = 0
	for name in MassData.Fieldstone do
		each += 1
		worn[name] = {
			IsA = function()
				return true
			end,
			ApplyMesh = function(_, template)
				asked += if template.Name == name then 1 else 0
			end,
		}
	end
	local fake = {
		FindFirstChild = function(_, name)
			return worn[name]
		end,
	}
	local function set()
		return {
			FindFirstChild = function(_, name)
				return { Name = name, IsA = worn[name].IsA }
			end,
		}
	end
	check(wanted.MassFieldstoneLight, "the light rock is asked for with the full one")
	check(not GolemMass.Wear(fake, "Fieldstone", false) and asked == 0, "without full meshes it keeps the light ones")
	local before = sets.MassFieldstoneLight
	sets.MassFieldstoneLight, sets.MassFieldstone = set(), set()
	check(GolemMass.Wear(fake, "Fieldstone", true) and asked == each, "light: every piece changes")
	check(GolemMass.Wear(fake, "Fieldstone", false) and asked == 2 * each, "full: every piece changes back")
	worn = {}
	sets.MassFieldstoneLight, sets.MassFieldstone = before, nil
	check(GolemMass.Wear(fake, "Fieldstone", true), "no rock: nothing to wait for")
end
Golem.Shade(shell, false)
check(not arm.CastShadow, "no shadow when the golem has none")
Golem.Shade(shell, true)
check(not arm.CastShadow, "a lump on the body never has one: nobody would see it")
check(rockOf(shell).MassLeftArm2 == arm and shell.LowerTorso.CastShadow, "the body has, when it is on")

-- What the server knows of the shelves on a seated golem's arms fits where they are
do
	local Grid = Loader.Require("src/shared/Grid.luau")
	local BodyConfig = Loader.Require("src/shared/Config/BodyConfig.luau")
	local seated = Rig.Body(1, Rig.Poses.Sit)
	local root = seated.HumanoidRootPart.CFrame
	for index, shelf in BodyConfig.SitShelves do
		for _, side in { "Left", "Right" } do
			local id = `{side}Cliff{index}`
			local grid, lowest = GridConfig.Grids[id], math.huge
			for cell = 1, Grid.Count(id) do
				if string.sub(Grid.Start(id), cell, cell) ~= "x" then
					local at = root:Inverse() * seated[grid.BodyPart].CFrame * Grid.Place(id, cell)
					lowest = math.min(lowest, at.Y)
				end
			end
			check(shelf.Level == grid.Pack.Level, `{id}: the level that opens it`)
			check(shelf.Low <= lowest and shelf.Low > lowest - 0.06, `{id} lies {lowest} low, not {shelf.Low}`)
		end
	end
	local last = BodyConfig.SitShelves[#BodyConfig.SitShelves].Low
	check(last > -BodyConfig.SitUnits, "on level ground nobody has to sit higher")
end

GolemMass.Show(model, SCALE, { Head = 2 })
check(count(rockOf(shell)) == 1, "taken off again")
Golem.Dress(model, SCALE, "Fieldstone", 5)
check(count(rockOf(model.Golem)) == 0, "a new shell starts without")

-- The land: no corner of the full rock stands in a room or over a deck, except in the caves of its own limb, which only
-- open while that limb's rock is hidden
local own = table.clone(Loader.Environment)
own.script = {}
own.Vector3 = Vector3
own.Color3 = roblox.Color3
local Sculpture = luau.load(fs.readFile("src/server/Sculpture/init.luau"), {
	debugName = "Sculpture",
	environment = own,
	injectGlobals = true,
})()
local rest = Golem.Frames()
local AIR = 0.6 -- body units over a deck where its houses stand
for kind, meshes in MassData do
	for name, mesh in meshes do
		local text = ""
		local index = 1
		while fs.isFile(`src/server/Sculpture/Mass{kind}/{name}_{index}.luau`) do
			local module = fs.readFile(`src/server/Sculpture/Mass{kind}/{name}_{index}.luau`)
			text ..= string.match(module, "return%s*[%[\"']+([%w%+/=]+)") or ""
			index += 1
		end
		local shape = Sculpture.Unpack(Sculpture.Decode(text))
		check(#shape.Points > 100, `{kind} {name} can be read`)
		for _, id in Grid.Ids do
			local grid = GridConfig.Grids[id]
			local limb = string.sub(name, 5, -2)
			if id == limb then
				continue
			end
			local from = (rest[grid.BodyPart] :: any):Inverse() * rest[mesh.On] * CFrame.new(mesh.At)
			local low, high = Grid.Room(id)
			if grid.Kind == "Deck" then
				low, high =
					Vector3.new(low.X, grid.Center.Y + 0.02, low.Z), Vector3.new(high.X, grid.Center.Y + AIR, high.Z)
			end
			local inside = 0
			for _, point in shape.Points do
				local at = from * point
				if
					at.X > low.X
					and at.X < high.X
					and at.Y > low.Y
					and at.Y < high.Y
					and at.Z > low.Z
					and at.Z < high.Z
				then
					inside += 1
				end
			end
			check(inside == 0, `{kind} {name}: {inside} of {#shape.Points} corners in {id}`)
		end
	end
end

print(if failed == 0 then `MASS BODY: all fine, {passed} checks` else `MASS BODY: {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
