-- The cliff villages (Shared/GolemCliffs) on a sculpted body, with blocks standing in for the meshes: they hang on the limb,
-- follow the rock and the size of the golem, and keep off all land and rooms. Run from the town folder:
-- lune run tests/cliff_body.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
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
local GolemCliffs = Loader.Require("src/shared/GolemCliffs.luau")
local Cliffs = Loader.Require("src/shared/Cliffs.luau")
local CliffConfig = Loader.Require("src/shared/Config/CliffConfig.luau")
local CliffData = Loader.Require("src/shared/Config/CliffMeshData/init.luau")
local GolemConfig = Loader.Require("src/shared/Config/GolemConfig.luau")
local GolemData = Loader.Require("src/shared/Config/GolemMeshData/init.luau")
local MassConfig = Loader.Require("src/shared/Config/MassConfig.luau")
local MeshConfig = Loader.Require("src/shared/Config/MeshConfig.luau")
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
local HELD: { [string]: { string } } = {}
for part, every in CliffConfig.LevelsPerLedge do
	FULL[part], HELD[part] = MOST, table.create(MOST // every, "Homes")
end
HELD.LeftArm[2], HELD.LeftArm[3] = "Garden", "Quarry"

local function villages(shell: any): ({ [string]: any }, number)
	local list, count = {}, 0
	for _, part in shell:GetChildren() do
		if part:GetAttribute("CliffShape") then
			list[part.Name] = part
			count += 1
		end
	end
	return list, count
end

-- Every kind has its shapes and a place for each ledge at each level
local function hasShapes(set: string, shapes: any)
	for _, more in { "", "Light" } do
		check(MeshConfig.Sets[set .. more] and MeshConfig.Sets[set .. more].Lazy, `{set}{more} is made when asked for`)
		for name in shapes do
			check(fs.isFile(`src/server/Sculpture/{set}{more}/{name}_1.luau`), `{set}{more} {name} has a shape`)
		end
	end
end
hasShapes("CliffTown", CliffData.Town)
for kind in GolemConfig.Kinds do
	local data = CliffData.Kinds[kind]
	hasShapes("Cliff" .. kind, data.Shapes)
	for part, every in CliffConfig.LevelsPerLedge do
		local ledges = data.Limbs[part].Ledges
		check(#ledges == MOST // every, `{kind} {part}: a ledge for each time one opens`)
		for index, ledge in ledges do
			check(#ledge.At == MOST - index * every + 1, `{kind} {part} {index}: a place for each level`)
			check(ledge.From < index, `{kind} {part} {index}: its stairs come from an earlier ledge`)
		end
	end
end

-- Dressing
local SCALE = 6
local model = Rig.Body(SCALE, {})
Golem.Dress(model, SCALE, "Fieldstone", 5)
GolemCliffs.Show(model, SCALE, FULL, HELD)
check(wanted.CliffTown == nil, "plain stones have no cliffs")
sets.GolemFieldstoneLight = blocks(GolemData.Fieldstone)
local shell = Golem.Dress(model, SCALE, "Fieldstone", 5)
GolemCliffs.Show(model, SCALE, {}, {})
check(wanted.CliffTown == nil, "a golem without rock asks for no meshes")
GolemCliffs.Show(model, SCALE, { LeftArm = 1 }, {})
check(
	wanted.CliffTown and wanted.CliffFieldstoneLight and select(2, villages(shell)) == 0,
	"the first ledge asks for them"
)
sets.CliffTownLight, sets.CliffFieldstoneLight = blocks(CliffData.Town), blocks(CliffData.Kinds.Fieldstone.Shapes)
GolemCliffs.Show(model, SCALE, { LeftArm = 1 }, {})
local list, count = villages(shell)
check(count == 1 and list.CliffLeftArm1, "an empty ledge")
local first = list.CliffLeftArm1
check(
	first.Hold.Part0 == model.LeftLowerArm and first.Massless and not first.CanCollide and not first.CanQuery,
	"it hangs on the arm and touches nothing"
)
local before, size = first.Hold.C0.Position, first.Size
GolemCliffs.Show(model, SCALE, { LeftArm = MOST }, { LeftArm = { "Homes" } })
list = villages(shell)
check(list.CliffLeftArm1 == first and first.Size == size, "the same ledge, no bigger")
check(first.Hold.C0.Position.X < before.X, "it moved out with the rock")
check(list.CliffLeftArm1Town and list.CliffLeftArm2Stairs and not list.CliffLeftArm2Town, "homes, stairs, a free ledge")
local homes = list.CliffLeftArm1Town
GolemCliffs.Show(model, SCALE, { LeftArm = MOST }, { LeftArm = { "Garden" } })
check(villages(shell).CliffLeftArm1Town ~= homes, "something else on the same ledge is another mesh")
GolemCliffs.Show(model, SCALE * 2, { LeftArm = MOST }, {})
check((first.Size - size * 2).Magnitude < 1e-2, "a bigger golem has bigger ledges")
GolemCliffs.Show(model, SCALE, FULL, HELD)
list, count = villages(shell)
check(list.CliffLeftArm2Town:GetAttribute("CliffShape") == "Garden1", "the garden")
print(`  {count} pieces with everything settled`)

-- Looking into the cave of an arm
for _, part in list do
	part.LocalTransparencyModifier = 0
end
local doors = LimbDoors.new(model, "LeftArm", SCALE)
LimbDoors.Set(doors, SCALE, 1, true)
check(list.CliffLeftArm1Town.LocalTransparencyModifier == 1, "the villages make way for the cave")
LimbDoors.Set(doors, SCALE, 1, false)
LimbDoors.Destroy(doors)
check(list.CliffLeftArm1Town.LocalTransparencyModifier == 0, "and come back")
GolemCliffs.Show(model, SCALE, {}, {})
check(select(2, villages(shell)) == 0, "all gone with the rock")

-- No ledge, house or stairs in a room or over a deck, except in the cave of its own limb, which opens while they are hidden
local rest = Golem.Frames()
local AIR = 0.6
for kind in GolemConfig.Kinds do
	for level = 1, MOST do
		local levels, held = {}, {}
		for part in FULL do
			levels[part] = level
			held[part] = table.create(Cliffs.Open(part, level), "Homes")
		end
		for name, piece in GolemCliffs.Pieces(kind, levels, held) do
			check(piece.Size.X > 0 and piece.Size.Y > 0 and piece.Size.Z > 0, `{kind} {name} {level}: has a size`)
			for _, id in Grid.Ids do
				if string.find(name, "Cliff" .. id, 1, true) == 1 then
					continue
				end
				local grid = GridConfig.Grids[id]
				local from = (rest[grid.BodyPart] :: any):Inverse() * rest[piece.On] * piece.At
				local low, high = Grid.Room(id)
				if grid.Kind == "Deck" then
					low, high =
						Vector3.new(low.X, grid.Center.Y + 0.02, low.Z),
						Vector3.new(high.X, grid.Center.Y + AIR, high.Z)
				end
				local at = from.Position
				local half = piece.Size / 2 * 0.8
				local reach = Vector3.new(
					math.abs(from.RightVector.X) * half.X
						+ math.abs(from.UpVector.X) * half.Y
						+ math.abs(from.LookVector.X) * half.Z,
					math.abs(from.RightVector.Y) * half.X
						+ math.abs(from.UpVector.Y) * half.Y
						+ math.abs(from.LookVector.Y) * half.Z,
					math.abs(from.RightVector.Z) * half.X
						+ math.abs(from.UpVector.Z) * half.Y
						+ math.abs(from.LookVector.Z) * half.Z
				)
				local apart = at.X - reach.X > high.X
					or at.X + reach.X < low.X
					or at.Y - reach.Y > high.Y
					or at.Y + reach.Y < low.Y
					or at.Z - reach.Z > high.Z
					or at.Z + reach.Z < low.Z
				check(apart, `{kind} {name} at level {level} reaches into {id}`)
			end
		end
	end
end

print(if failed == 0 then `CLIFF BODY: all fine, {passed} checks` else `CLIFF BODY: {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
