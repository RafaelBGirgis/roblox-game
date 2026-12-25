-- A player's R15 body as Roblox loads it, out of real instances (Lune): for hero_run.luau and preview/heroes.luau.
--   Body.New(options) -> Model with a Humanoid, parts on Motor6Ds, a face and BodyColors
--     Size     Vector3, how much wider, higher and deeper than the plain body every part and joint is
--     Limbs    number, how much longer the arms and legs are on top of that
--     Bent     every part and joint is turned its own way, as in some avatar bundles (the rest pose is the same)
--     Modern   joined by AnimationConstraints between attachments instead of Motor6Ds
--   Body.Solve(model, pose?) -> { [part name or kit part]: CFrame } from the root, joints turned by `pose` as animations do
local roblox = require("@lune/roblox")
local CFrame, Vector3, Color3, Instance = roblox.CFrame, roblox.Vector3, roblox.Color3, roblox.Instance

local Body = {}
local TURN = CFrame.Angles(0.3, -0.5, 0.2)

local function limb(name)
	for _, word in { "Upper", "Lower", "Hand", "Foot" } do
		if string.find(name, word) and not string.find(name, "Torso") then
			return true
		end
	end
	return false
end

function Body.New(shape, options)
	options = options or {}
	local wide, long = options.Size or Vector3.one, options.Limbs or 1
	local model = Instance.new("Model")
	model.Name = "Body"
	local parts = {}
	local function part(name, size)
		local made = Instance.new("Part")
		made.Name = name
		made.Size = size
		made.Color = Color3.fromRGB(163, 162, 165)
		made.Transparency = 1
		made.CanCollide = not limb(name)
		made.Parent = model
		parts[name] = made
		return made
	end
	local root = part("HumanoidRootPart", Vector3.new(2, 2, 1) * wide)
	root.CFrame = CFrame.new(10, 20, 30)
	model.PrimaryPart = root
	local bends = {}
	for _, joint in shape.Joints do
		local child = part(joint.Part, joint.Size * wide * Vector3.new(1, if limb(joint.Part) then long else 1, 1))
		local from = if joint.Parent == "Root" then "HumanoidRootPart" else joint.Parent
		local longer = if limb(from) then Vector3.new(1, long, 1) else Vector3.one
		local own = if limb(joint.Part) then Vector3.new(1, long, 1) else Vector3.one
		-- A turned part has its joints turned the other way, so that nothing moves
		local bend = if options.Bent then TURN else CFrame.identity
		bends[joint.Part] = bend
		local c0 = (bends[from] or CFrame.identity):Inverse() * CFrame.new(joint.C0 * wide * longer)
		local c1 = bend:Inverse() * CFrame.new(joint.C1 * wide * own)
		if options.Bent then
			-- And the two ends of a joint may share a turn of their own
			c0, c1 = c0 * TURN, c1 * TURN
		end
		child.CFrame = parts[from].CFrame * c0 * c1:Inverse()
		if options.Modern then
			local link = Instance.new("AnimationConstraint")
			link.Name = joint.Name
			local first, second = Instance.new("Attachment"), Instance.new("Attachment")
			first.Name, second.Name = `{joint.Name}RigAttachment`, `{joint.Name}RigAttachment`
			first.CFrame, second.CFrame = c0, c1
			first.Parent, second.Parent = parts[from], child
			link.Attachment0, link.Attachment1 = first, second
			link.Parent = child
		else
			local motor = Instance.new("Motor6D")
			motor.Name = joint.Name
			motor.C0, motor.C1 = c0, c1
			motor.Part0, motor.Part1 = parts[from], child
			motor.Parent = child
		end
	end
	local face = Instance.new("Decal")
	face.Name = "face"
	face.Transparency = 1
	face.Parent = parts.Head
	Instance.new("BodyColors").Parent = model
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = roblox.Enum.HumanoidRigType.R15
	humanoid.AutomaticScalingEnabled = false
	-- As the engine measures it: the soles on the ground
	local places = Body.Solve(model)
	local foot = places.LeftFoot
	local sole = (foot * (bends.LeftFoot:Inverse())).Position.Y - parts.LeftFoot.Size.Y / 2
	humanoid.HipHeight = -sole - root.Size.Y / 2
	humanoid.Parent = model
	return model
end

-- Where everything is from the root: only by what joins it, not by where the parts were put
function Body.Solve(model, pose)
	local by = {}
	for _, item in model:GetDescendants() do
		if item:IsA("Motor6D") then
			by[item.Part1.Name] =
				{ From = item.Part0.Name, C0 = item.C0, C1 = item.C1, Turn = pose and pose[item.Name] }
		elseif item:IsA("AnimationConstraint") then
			local a, b = item.Attachment0, item.Attachment1
			by[b.Parent.Name] = { From = a.Parent.Name, C0 = a.CFrame, C1 = b.CFrame, Turn = pose and pose[item.Name] }
		end
	end
	local places = { HumanoidRootPart = CFrame.identity }
	local function place(name)
		if places[name] == nil then
			local link = by[name]
			places[name] = place(link.From) * link.C0 * (link.Turn or CFrame.identity) * link.C1:Inverse()
		end
		return places[name]
	end
	for name in by do
		place(name)
	end
	return places
end

-- The parts a hero wears (HeroLook.Folder): { Part, At } from the root
function Body.Kit(model, folderName, pose)
	local places, list = Body.Solve(model, pose), {}
	local folder = model:FindFirstChild(folderName)
	for _, part in if folder then folder:GetChildren() else {} do
		local weld = part:FindFirstChild("Hold")
		assert(weld and weld.Part1.Name == part.Name, `{part.Name} hangs on nothing`)
		table.insert(list, { Part = part, At = places[weld.Part0.Name] * weld.C0 * weld.C1:Inverse() })
	end
	return list
end

-- Every property of the body that dressing a hero could touch, as text by place in the tree
function Body.Dump(model, without)
	local lines = {}
	local function number(value)
		local text = string.format("%.4f", value)
		return if text == "-0.0000" then "0.0000" else text
	end
	local function frame(value)
		local all = { value:GetComponents() }
		for index, one in all do
			all[index] = number(one)
		end
		return table.concat(all, " ")
	end
	local function walk(item, path)
		if without and without[item.Name] then
			return
		end
		local text = `{path}/{item.Name} {item.ClassName}`
		if item:IsA("BasePart") then
			local p = if item.Name == "HumanoidRootPart" then nil else item
			text ..= ` {number(item.Size.X)} {number(item.Size.Y)} {number(item.Size.Z)} t{item.Transparency} c{item.CanCollide}`
			text ..= if p then ` {p.Color:ToHex()} {p.Material.Name}` else ""
		elseif item:IsA("Motor6D") or item:IsA("Weld") then
			text ..= ` {frame(item.C0)} | {frame(item.C1)}`
		elseif item:IsA("Attachment") then
			text ..= ` {frame(item.CFrame)}`
		elseif item:IsA("Decal") then
			text ..= ` t{item.Transparency}`
		elseif item:IsA("Humanoid") then
			text ..= ` hip {number(item.HipHeight)} {item.AutomaticScalingEnabled} {number(item.WalkSpeed)} {number(
				item.JumpHeight
			)}`
		end
		table.insert(lines, text)
		for _, child in item:GetChildren() do
			walk(child, `{path}/{item.Name}`)
		end
	end
	walk(model, "")
	table.sort(lines)
	return table.concat(lines, "\n")
end

-- The meshes of a set as the game has them, out of the packed shapes of server/Sculpture: a folder of MeshParts, and the
-- shapes by name
function Body.Meshes(Loader, set)
	local fs = require("@lune/fs")
	local Sculpture = Loader.Require("src/server/Sculpture/init.luau")
	local folder, shapes = Instance.new("Folder"), {}
	folder.Name = set
	for _, file in fs.readDir(`src/server/Sculpture/{set}`) do
		local name = string.match(file, "^(.+)_1%.luau$")
		if name and string.find(name, "_1_1_") then
			local texts = {}
			while fs.isFile(`src/server/Sculpture/{set}/{name}_{#texts + 1}.luau`) do
				table.insert(texts, Loader.Require(`src/server/Sculpture/{set}/{name}_{#texts + 1}.luau`))
			end
			local shape = Sculpture.Unpack(Sculpture.Decode(table.concat(texts)))
			local low, high = shape.Points[1], shape.Points[1]
			for _, point in shape.Points do
				low, high = low:Min(point), high:Max(point)
			end
			shapes[name] = shape
			local part = Instance.new("MeshPart")
			part.Name = name
			part.Size = high - low
			part.Anchored = true
			part.CanCollide = false
			part.Parent = folder
		end
	end
	return folder, shapes
end

return Body
