-- The five heroes on the joints of a player's own R15 body (HERO.md, "The hero"), without Roblox Studio: the real HeroLook
-- with the packed meshes, standing and in the middle of a step. Writes scene.json for heroes.html, drawn by heroes.mjs.
--   lune run tests/preview/heroes.luau /tmp/heroes
--   THREE_DIR=/somewhere/node_modules/three NODE_PATH=$(npm root -g) node tests/preview/heroes.mjs /tmp/heroes picture.jpg
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Body = require("../hero_body")
local Rig = require("./golem_rig")

local CFrame = roblox.CFrame
local Loader = Rig.Loader
local out = process.args[1] or "/tmp/heroes"

local folder, shapes = Body.Meshes(Loader, "CityHero")
Loader.Replace("src/shared/Meshes.luau", {
	Want = function() end,
	Find = function()
		return folder
	end,
})
local GolemShape = Loader.Require("src/shared/Config/GolemShape.luau")
local HeroLook = Loader.Require("src/shared/HeroLook.luau")

-- About what Roblox's own walk and run do at their widest; elbows and knees turn too, which nobody sees here
local STEP = Rig.Merged(Rig.Poses.Walk, { Waist = Rig.Turn(-3, 6), Neck = Rig.Turn(0, -6) })
local POSES = { Stand = {}, Step = STEP, Run = Rig.Poses.Run }
local KINDS = { "Fieldstone", "Clay", "Slate", "Ember", "Crystal" }

local scene = { meshes = {}, poses = {} }
for name, shape in shapes do
	local mesh = { points = {}, normals = {}, colors = {}, faces = shape.Triangles }
	for index, point in shape.Points do
		local normal, color = shape.Normals[index], shape.Colors[index]
		mesh.points[index] = { point.X, point.Y, point.Z }
		mesh.normals[index] = { normal.X, normal.Y, normal.Z }
		mesh.colors[index] = { color.R, color.G, color.B }
	end
	scene.meshes[name] = mesh
end
for name, pose in POSES do
	local heroes = {}
	for place, kind in KINDS do
		local model = Body.New(GolemShape)
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		local worn = HeroLook.Begin(model, humanoid)
		HeroLook.Wear(worn, kind)
		assert(worn.Meshed, kind)
		-- The root is held over the ground by HipHeight, as the engine does it
		local root = CFrame.new(0, humanoid.HipHeight + model.HumanoidRootPart.Size.Y / 2, 0)
		local turned = {}
		for joint, turn in pose do
			turned[joint] = HeroLook.Turn(kind, joint, turn) -- as client/Inside/HeroPose does every frame
		end
		local parts = {}
		for _, one in Body.Kit(model, HeroLook.Folder, turned) do
			local figure = Loader.Require("src/shared/Config/InsideConfig.luau").Heroes[kind].Figure
			local mesh = `{figure}_{one.Part.Name}`
			local raw = folder:FindFirstChild(mesh).Size
			table.insert(parts, {
				mesh = mesh,
				cf = { (root * one.At):GetComponents() },
				scale = { one.Part.Size.X / raw.X, one.Part.Size.Y / raw.Y, one.Part.Size.Z / raw.Z },
			})
		end
		heroes[place] = parts
		print(string.format("%s %s: hips %.2f, %d pieces", name, kind, humanoid.HipHeight, #parts))
	end
	scene.poses[name] = heroes
end
if not fs.isDir(out) then
	fs.writeDir(out)
end
fs.writeFile(out .. "/scene.json", serde.encode("json", scene))
