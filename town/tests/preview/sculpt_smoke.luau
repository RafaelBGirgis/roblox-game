-- Dresses a body in the sculpted meshes, with blocks standing in for them, and opens chest and limbs.
-- From the town folder: lune run tests/preview/sculpt_smoke.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Rig = require("./golem_rig")
local Loader = Rig.Loader
local Instance = roblox.Instance

local GolemConfig = Loader.Require("src/shared/Config/GolemConfig.luau")
local GolemShape = Loader.Require("src/shared/Config/GolemShape.luau")
local Data = Loader.Require("src/shared/Config/GolemMeshData/init.luau")
local Grid = Loader.Require("src/shared/Grid.luau")

local failed = 0
local function check(ok, what)
	failed += if ok then 0 else 1
	print(`{if ok then "PASS" else "FAIL"}  {what}`)
end

local meshes = Instance.new("Folder")
for name in Data.Fieldstone do
	local part = Instance.new("Part")
	part.Name, part.Parent = name, meshes
end
local own = table.clone(Loader.Environment)
own.script = {
	Parent = {
		Config = { GolemConfig = GolemConfig, GolemShape = GolemShape, GolemMeshData = Data },
		Meshes = {
			Want = function() end,
			Find = function(set)
				return if set == "GolemFieldstoneLight" then meshes else nil
			end,
		},
	},
}
own.require = function(module)
	return module
end
local source = fs.readFile("src/shared/Golem.luau")
local Golem = luau.load(source, { debugName = "Golem", environment = own, injectGlobals = true })()
Loader.Replace("src/shared/Golem.luau", Golem)
local LimbDoors = Loader.Require("src/client/City/LimbDoors.luau")

local SCALE = 14
local model = Rig.Body(SCALE, {})
local shell = Golem.Dress(model, SCALE, "Fieldstone", 5)
local count, there = 0, 0
for name in Data.Fieldstone do
	count += 1
	there += if shell:FindFirstChild(name) then 1 else 0
end
check(there == count, `{there} of {count} meshes are worn`)
check(#shell:GetChildren() == count + 5, `{#shell:GetChildren()} parts in all`)
check(
	shell:FindFirstChild("Heart") and shell:FindFirstChild("EyeLeft") and shell:FindFirstChild("LidRight"),
	"heart, eyes, lids"
)
check(model:GetAttribute("ChestDoor") == GolemConfig.DoorAjarSculpted, "a hole in the chest while walking about")

local doors = Golem.Doors(shell)
check(#doors == 20, `{#doors} stones close the chest`)
local function gone()
	local n = 0
	for _, stone in doors do
		n += stone.Part.Transparency
	end
	return n
end
Golem.SetDoors(doors, SCALE, 0)
check(gone() == 0, "shut: all are there")
Golem.SetDoors(doors, SCALE, GolemConfig.DoorAjarSculpted / 100)
check(gone() == 8, `ajar: {gone()} have made way`)
Golem.SetDoors(doors, SCALE, 1)
check(gone() == 20, "open: all have")
Golem.SetLids(shell, SCALE, 1, 0)
check(math.abs(shell.LidLeft.Size.Y - GolemShape.SculptedLid.ShutHeight * SCALE) < 1e-3, "eyes shut")

for _, id in Grid.Ids do
	if Grid.Of(id).Kind == "Cave" and id ~= "Chest" then
		local before = #shell:GetChildren()
		local limb = LimbDoors.new(model, id, SCALE)
		local lid = shell:FindFirstChild("Lid" .. id)
		local size = lid.Size
		LimbDoors.Set(limb, SCALE, 1, true)
		check(lid.Transparency == 1 and #limb.Stones == 1 and #shell:GetChildren() == before, `{id} opens`)
		LimbDoors.Destroy(limb)
		check(lid.Transparency == 0 and (lid.Size - size).Magnitude < 1e-3, `{id} closes`)
	end
end

-- Standing, the whole body is seen although a cave is open; seated, one leg's shut door does not bring back the other's veil
do
	local torso = shell:FindFirstChild("UpperTorso")
	local left, right = LimbDoors.new(model, "LeftLeg", SCALE), LimbDoors.new(model, "RightLeg", SCALE)
	LimbDoors.Set(left, SCALE, 1, false)
	check((torso.LocalTransparencyModifier or 0) == 0, "standing: the chest is seen")
	LimbDoors.Set(left, SCALE, 1, true)
	LimbDoors.Set(right, SCALE, 0.3, true)
	LimbDoors.Set(right, SCALE, 0, true)
	check(torso.LocalTransparencyModifier == 1, "seated: the chest stays away while one leg is open")
	LimbDoors.Set(left, SCALE, 1, false)
	check(torso.LocalTransparencyModifier == 0, "he stands up: the chest is back")
	LimbDoors.Set(left, SCALE, 1, true)
	LimbDoors.Destroy(left)
	LimbDoors.Destroy(right)
	check(torso.LocalTransparencyModifier == 0, "both shut: the chest is back")
end
-- Lighter meshes and shadows, by distance and quality
do
	check(select(1, Golem.Wears("Medium", 5, 4, false, true)), "Medium: light even near by")
	check(not select(1, Golem.Wears("High", 5, 4, true, true)), "High: full near by")
	check(select(1, Golem.Wears("High", 500, 4, false, true)), "High: light far away")
	check(select(2, Golem.Wears("Medium", 60, 4, true, true)), "Medium: the golem near by has a shadow")
	check(not select(2, Golem.Wears("Medium", 400, 4, true, true)), "Medium: none far away")
	check(not select(2, Golem.Wears("Low", 1, 4, true, true)), "Low: no shadow")
	local edge = GolemConfig.LightBeyond.High * 4 * 1.07
	check(not select(1, Golem.Wears("High", edge, 4, false, true)), "it stays full a little further out")
	check(select(1, Golem.Wears("High", edge, 4, true, true)), "and light until it is nearer")
	Golem.Shade(shell, false)
	check(not shell.UpperTorso.CastShadow, "the shadow goes")
	Golem.Shade(shell, true)
	check(
		shell.UpperTorso.CastShadow and not shell.DoorLeft1.CastShadow,
		"and comes back, but not for the chest's stones"
	)
	check(not Golem.Wear(shell, "Fieldstone", false), "without the full set it keeps what it wears")
end
local other = Golem.Dress(Rig.Body(4, {}), 4, "Slate", 5)
check(other:FindFirstChild("LidSkull") == nil and #other:GetChildren() > 60, "other kinds keep their stones")
print(if failed == 0 then "SCULPT: all fine" else `SCULPT: {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
