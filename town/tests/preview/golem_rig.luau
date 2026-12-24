-- Shared by golem.luau (pictures) and golem_smoke.luau (checks): loads the game's modules in Lune, builds a bare R15
-- body in any pose, and works out where every welded part is.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local Loader = require("../roblox_loader")

local CFrame, Vector3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance

local Rig = {}

-- The client's modules ask with WaitForChild
local shared = Loader.Environment.game:GetService("ReplicatedStorage").Shared
Loader.Environment.game = {
	GetService = function(_, name)
		return if name == "ReplicatedStorage"
			then {
				Shared = shared,
				WaitForChild = function()
					return shared
				end,
			}
			else {}
	end,
}
Loader.Environment.typeof = typeof

Rig.Loader = Loader
Rig.Golem = Loader.Require("src/shared/Golem.luau")
Rig.Shape = Loader.Require("src/shared/Config/GolemShape.luau")
Rig.Config = Loader.Require("src/shared/Config/GolemConfig.luau")

local function turn(x, y, z)
	return CFrame.Angles(math.rad(x), math.rad(y or 0), math.rad(z or 0))
end

local function both(name, x, y, z)
	return {
		["Left" .. name] = turn(x, -(y or 0), -(z or 0)),
		["Right" .. name] = turn(x, y, z),
	}
end

local function merged(...)
	local all = {}
	for _, list in { ... } do
		for name, frame in list do
			all[name] = frame
		end
	end
	return all
end

-- About what Roblox's R15 animations do to a body at their widest. A positive turn lifts a limb forwards.
Rig.Poses = {
	Rest = {},
	Idle = merged(both("Shoulder", 4, 0, 4), both("Elbow", 14)),
	Walk = {
		Waist = turn(-3, 6),
		RightShoulder = turn(34, 0, 3),
		RightElbow = turn(28),
		LeftShoulder = turn(-30, 0, -3),
		LeftElbow = turn(12),
		RightHip = turn(-26),
		RightKnee = turn(-18),
		LeftHip = turn(32),
		LeftKnee = turn(-20),
		LeftAnkle = turn(-6),
	},
	Run = {
		Waist = turn(-8, 8),
		RightShoulder = turn(62, 0, 4),
		RightElbow = turn(48),
		LeftShoulder = turn(-48, 0, -4),
		LeftElbow = turn(38),
		RightHip = turn(-38),
		RightKnee = turn(-52),
		LeftHip = turn(62),
		LeftKnee = turn(-64),
	},
	Jump = merged(both("Shoulder", 90, 0, 6), both("Elbow", 12), both("Hip", 24), both("Knee", -40)),
	Swim = {
		RightShoulder = turn(95),
		RightElbow = turn(15),
		LeftShoulder = turn(-20, 0, -8),
		LeftElbow = turn(20),
		RightHip = turn(18),
		LeftHip = turn(-18),
		LeftKnee = turn(-20),
	},
	Sit = Rig.Golem.SitPose,
}

Rig.Turn = turn
Rig.Both = both
Rig.Merged = merged

-- What the server's builders need besides data types
function Rig.Stage()
	Rig.Workspace = Instance.new("Folder")
	roblox.implementProperty("Instance", "Gravity", function()
		return 196.2
	end)
	roblox.implementMethod("Instance", "SetNetworkOwner", function() end)
	Loader.Environment.workspace = Rig.Workspace
	-- Lune knows this property but has no value for it
	local path = "src/server/World/RivalBody.luau"
	local own = table.clone(Loader.Environment)
	own.script = { Parent = { Kit = "Kit" } }
	own.require = function(target)
		return Loader.Require(if target == "Kit" then "src/server/World/Kit.luau" else target.__path)
	end
	local source = fs.readFile(path):gsub("root%.AssemblyMass", "1")
	Loader.Replace(path, luau.load(source, { debugName = path, environment = own, injectGlobals = true })())
end

-- An invisible R15 body in a pose, unparented. `frame` is where its root part is, in studs.
function Rig.Body(scale, pose, frame)
	local model = Instance.new("Model")
	model.Name = "Golem"
	for name, at in Rig.Golem.Frames(pose) do
		local part = Instance.new("Part")
		part.Name = if name == "Root" then "HumanoidRootPart" else name
		part.Transparency = 1
		part.CFrame = (frame or CFrame.identity) * (at.Rotation + at.Position * scale)
		for _, joint in Rig.Shape.Joints do
			if joint.Part == name then
				part.Size = joint.Size * scale
			end
		end
		part.Parent = model
	end
	return model
end

-- Every visible part of the model with its place, doors opened by `degrees`; `limbs` turns a rival's motors (radians).
function Rig.Solve(model, degrees, limbs)
	local function solve(part)
		local motor = limbs and limbs[part.Name] and model.UpperTorso:FindFirstChild(part.Name)
		if motor then
			return motor.Part0.CFrame * motor.C0 * CFrame.Angles(0, 0, limbs[part.Name]) * motor.C1:Inverse()
		end
		local link = part:FindFirstChildOfClass("Weld") or part:FindFirstChildOfClass("Motor6D")
		if link == nil or link.Part0 == nil then
			return part.CFrame
		end
		local swing = CFrame.identity
		if link.Name == "Hinge" then
			swing = turn(0, if part.Name:find("Left") then degrees or 0 else -(degrees or 0))
		end
		return solve(link.Part0) * link.C0 * swing * link.C1:Inverse()
	end
	local list = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			table.insert(list, { Part = part, At = solve(part) })
		end
	end
	return list
end

return Rig
