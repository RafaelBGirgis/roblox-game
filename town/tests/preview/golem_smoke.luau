-- Checks golems without Roblox Studio. Run from the town folder: lune run tests/preview/golem_smoke.luau
-- Every kind, several seeds: the number of parts near the camera and far from it (GolemConfig.Parts), that small stones
-- cast no shadow, that they weigh nothing and touch nothing, that both sides reach
-- equally far, that soles are where R15 soles are, and that no stone enters the chest room or stands on a district's
-- ground, in the poses of Roblox's animations and in wild ones that go through the limits of the client.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Rig = require("./golem_rig")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local Golem, Shape, Config = Rig.Golem, Rig.Shape, Rig.Config

local failures = 0
local function check(name, ok, detail)
	if not ok then
		failures += 1
	end
	print(`{if ok then "PASS" else "FAIL"}  {name}  ({detail})`)
end

type Zone = { Name: string, On: string, Low: any, High: any }
local v = Vector3.new
local ZONES: { Zone } = {
	{ Name = "chest room", On = "UpperTorso", Low = v(-0.92, -1.1, -0.95), High = v(0.92, 0.76, 0.33) },
	{ Name = "left shoulder", On = "UpperTorso", Low = v(-2.04, 1.43, -0.75), High = v(-0.75, 1.65, 0.75) },
	{ Name = "right shoulder", On = "UpperTorso", Low = v(0.75, 1.43, -0.75), High = v(2.04, 1.65, 0.75) },
	{ Name = "left roofs", On = "UpperTorso", Low = v(-2.04, 1.6, -0.75), High = v(-1.02, 2.25, 0.75) },
	{ Name = "right roofs", On = "UpperTorso", Low = v(1.02, 1.6, -0.75), High = v(2.04, 2.25, 0.75) },
	{ Name = "top shelf", On = "UpperTorso", Low = v(-1, 0.35, 0.5), High = v(1, 0.76, 0.97) },
	{ Name = "middle shelf", On = "UpperTorso", Low = v(-1, -0.25, 0.97), High = v(1, 0.3, 1.33) },
	{ Name = "low shelf", On = "UpperTorso", Low = v(-1, -0.85, 1.33), High = v(1, -0.3, 1.69) },
	{ Name = "head", On = "Head", Low = v(-0.75, 0.66, -0.75), High = v(0.75, 1.6, 0.75) },
}
local SLACK = 0.004

local function isInside(shape, at): boolean -- at: -0.5..0.5
	if shape == "Cylinder" then
		return at.Y * at.Y + at.Z * at.Z <= 0.25
	elseif shape == "Ball" or shape == "Blob" then
		return at.X * at.X + at.Y * at.Y + at.Z * at.Z <= 0.25
	end
	return true
end

local STEPS = 4
-- The first zone a stone is in, and how deep
local function intrusion(model, items): string?
	for _, zone in ZONES do
		local holder = model:FindFirstChild(zone.On)
		local middle, half = (zone.Low + zone.High) / 2, (zone.High - zone.Low) / 2
		for _, item in items do
			local part = item.Part
			if part.Name == "Heart" then
				continue
			end
			local frame = holder.CFrame:ToObjectSpace(item.At)
			if (frame.Position - middle).Magnitude > half.Magnitude + part.Size.Magnitude / 2 then
				continue
			end
			-- A wedge counts as the whole block it is cut from
			local shape = if part:FindFirstChildOfClass("SpecialMesh")
				then "Blob"
				elseif part.ClassName == "Part" then part.Shape.Name
				else "Block"
			for x = 0, STEPS do
				for y = 0, STEPS do
					for z = 0, STEPS do
						local at = v(x / STEPS - 0.5, y / STEPS - 0.5, z / STEPS - 0.5)
						if isInside(shape, at) then
							local off = frame * (at * part.Size) - middle
							local depth =
								math.min(half.X - math.abs(off.X), half.Y - math.abs(off.Y), half.Z - math.abs(off.Z))
							if depth > SLACK then
								return `{part.Name} on {(
									part:FindFirstChildOfClass("Weld") or part:FindFirstChildOfClass("Motor6D")
								).Part0.Name} in the {zone.Name}, {string.format("%.2f", depth)} deep`
							end
						end
					end
				end
			end
		end
	end
	return nil
end

-- What the client does to every pose
local function limited(pose)
	local result = table.clone(pose)
	for side, sign in { Left = -1, Right = 1 } do
		local shoulder = Golem.Limit("Shoulder", pose[side .. "Shoulder"] or CFrame.identity, sign)
		result[side .. "Shoulder"] = shoulder
		result[side .. "Elbow"] = Golem.LimitElbow(pose[side .. "Elbow"] or CFrame.identity, shoulder)
		result[side .. "Hip"] = Golem.Limit("Hip", pose[side .. "Hip"] or CFrame.identity, sign)
	end
	return result
end

local wild = {}
for pitch = -180, 150, 30 do
	for roll = -90, 90, 30 do
		for _, elbow in { 0, 60, 120 } do
			table.insert(
				wild,
				Rig.Merged(
					Rig.Both("Shoulder", pitch, 0, roll),
					Rig.Both("Elbow", elbow),
					Rig.Both("Hip", pitch / 1.5),
					Rig.Both("Knee", -elbow * 0.75)
				)
			)
		end
	end
end

local function corners(item, visit)
	local half = item.Part.Size / 2
	for i = 0, 7 do
		visit(
			item.At
				* v(
					if i % 2 == 0 then half.X else -half.X,
					if i % 4 < 2 then half.Y else -half.Y,
					if i < 4 then half.Z else -half.Z
				)
		)
	end
end

for id in Config.Kinds do
	local most, far, sole, lopsided, wrong, shadows = 0, 0, 0, 0, 0, 0
	local trouble = {}
	local looks = {}
	for seed = 1, 12 do
		local model = Rig.Body(1, {})
		Golem.Dress(model, 1, id, seed * 7919)
		local items = Rig.Solve(model, 0)
		most = math.max(most, #items)
		local left, right, low = 0, 0, 0
		local sum, kept = 0, 0
		for _, item in items do
			local part = item.Part
			if not part:GetAttribute(Golem.Detail) then
				kept += 1
			end
			if part.CastShadow and part.Size.X * part.Size.Y * part.Size.Z <= Config.ShadowVolume then
				shadows += 1
			end
			if part.Anchored or part.CanCollide or part.CanQuery or part.CanTouch or not part.Massless then
				wrong += 1
			end
			if part:FindFirstChildOfClass("Weld") == nil and part:FindFirstChildOfClass("Motor6D") == nil then
				wrong += 1
			end
			sum += part.Color.R + part.Size.Y
			-- Crystals and mushrooms may stick out on one side
			local big = part.CastShadow and part.Color ~= Config.Kinds[id].Spot
			corners(item, function(at)
				if big then
					left, right = math.max(left, -at.X), math.max(right, at.X)
				end
				low = math.min(low, at.Y)
			end)
		end
		far = math.max(far, kept)
		looks[string.format("%.3f", sum)] = true
		lopsided = math.max(lopsided, math.abs(left - right))
		sole = math.max(sole, math.abs(low + Shape.RootHeight))
	end
	check(`{id}: parts`, most <= Config.Parts.Near, `{most} at most, {Config.Parts.Near} allowed`)
	check(`{id}: parts from far away`, far <= Config.Parts.Far, `{far} at most, {Config.Parts.Far} allowed`)
	check(`{id}: small stones cast no shadow`, shadows == 0, `{shadows} do`)
	check(`{id}: weightless and welded`, wrong == 0, `{wrong} wrong`)
	check(`{id}: both sides reach equally far`, lopsided < 0.02, string.format("%.3f", lopsided))
	check(`{id}: stands on R15 soles`, sole < 0.035, string.format("off by %.3f", sole))
	local different = 0
	for _ in looks do
		different += 1
	end
	check(`{id}: no two alike`, different == 12, `{different} of 12`)

	local tried = 0
	local function try(name, pose, doors)
		for _, seed in { 1, 2 } do
			local model = Rig.Body(1, pose)
			Golem.Dress(model, 1, id, seed * 7919)
			for _, door in doors do
				tried += 1
				local problem = intrusion(model, Rig.Solve(model, door))
				if problem then
					local key = problem:match("^(.+), ")
					if trouble[key] == nil or problem > trouble[key] then
						trouble[key] = `{problem} ({name})`
					end
				end
			end
		end
	end
	for name, pose in Rig.Poses do
		try(name, if name == "Sit" then pose else limited(pose), { 0, 50, 100 })
	end
	for index, pose in wild do
		if index % 5 == 0 then
			try("wild", limited(pose), { 100 })
		end
	end
	local list = {}
	for _, problem in trouble do
		table.insert(list, problem)
	end
	check(
		`{id}: town and room stay free`,
		#list == 0,
		`{tried} tried; {table.concat(list, "; ", 1, math.min(12, #list))}`
	)
end

-- Limits leave ordinary walking alone
local walk = limited(Rig.Poses.Walk)
local moved = 0
for name, frame in Rig.Poses.Walk do
	moved = math.max(moved, (walk[name] * v(0, -1, 0) - frame * v(0, -1, 0)).Magnitude)
end
check("limits leave a walk as it is", moved < 0.01, string.format("%.3f", moved))

-- Dressing again replaces the shell and keeps the doors' place
local model = Rig.Body(4, {})
Golem.Dress(model, 4, "Fieldstone", 1)
model:SetAttribute("ChestDoor", 0)
Golem.Dress(model, 4, "Clay", 1)
local shells = 0
for _, item in model:GetChildren() do
	if item.Name == Golem.Folder then
		shells += 1
	end
end
check(
	"dressing again",
	shells == 1 and model:GetAttribute("GolemKind") == "Clay" and model:GetAttribute("ChestDoor") == 0,
	`{shells} shell`
)
Golem.Dress(model, 4, "Cheese", 1)
check("an unknown stone is fieldstone", model:GetAttribute("GolemKind") == Config.Default, "")

-- Rivals and Old Moss
Rig.Stage()
local RivalBody = Rig.Loader.Require("src/server/World/RivalBody.luau")
local Moss = Rig.Loader.Require("src/server/World/Moss.luau")
local trouble = {}
local kinds = {}
for look = 1, 40 do
	local rival = RivalBody.Build("Rival", -10, 1, look)
	kinds[rival.Model:GetAttribute("GolemKind")] = true
	if #rival.Eyes ~= 2 then
		trouble["eyes missing"] = true
	end
	for _, limbs in
		{
			{ LeftArm = 0, RightArm = 0, LeftLeg = 0, RightLeg = 0 },
			{ LeftArm = 0.55, RightArm = -0.55, LeftLeg = -0.5, RightLeg = 0.5 },
			{ LeftArm = 1.4, RightArm = 1.4, LeftLeg = 0.2, RightLeg = -0.2 },
			{ LeftArm = 1.42, RightArm = -0.5, LeftLeg = 0, RightLeg = 0 },
			{ LeftArm = -0.9, RightArm = -0.9, LeftLeg = 0, RightLeg = 1.1 },
			{ LeftArm = 0.7, RightArm = 0.7, LeftLeg = 1.4, RightLeg = 1.4 },
		}
	do
		local problem = intrusion(rival.Model, Rig.Solve(rival.Model, 0, limbs))
		if problem then
			trouble[problem] = true
		end
	end
end
local list = {}
for problem in trouble do
	table.insert(list, problem)
end
local count = 0
for _ in kinds do
	count += 1
end
check("rivals keep their towns free", #list == 0, table.concat(list, "; "))
check("rivals come in every stone", count == 5, `{count}`)
local moss = Moss.Build(Rig.Workspace)
-- Zones are in body units
local small = {}
for _, item in Rig.Solve(moss, 125) do
	table.insert(small, item)
end
for _, zone in ZONES do
	zone.Low *= Moss.Scale
	zone.High *= Moss.Scale
end
local problem = intrusion(moss, small)
check("Old Moss keeps his town free", problem == nil, `{#small} parts; {problem or ""}`)

-- The client's controller, run by hand on a walking, then sitting golem and a rival
do
	local step
	local clock, speed = 100, 0
	local fields = {} -- by instance and property; Lune knows these properties but not their values
	local function field(name, default)
		return function(self)
			local id = self:GetAttribute("TestId")
			local value = id and fields[id .. name]
			return if value == nil then default else value
		end, function(self, value)
			if self:GetAttribute("TestId") == nil then
				self:SetAttribute("TestId", tostring(math.random()))
			end
			fields[self:GetAttribute("TestId") .. name] = value
		end
	end
	roblox.implementProperty("Instance", "TestTransform", field("Transform", CFrame.identity))
	roblox.implementProperty("Instance", "TestVelocity", function()
		return v(speed, 0, 0)
	end)
	local cameraAt = CFrame.new()
	roblox.implementProperty("Instance", "TestCamera", function()
		return { CFrame = cameraAt }
	end)
	local tagged = {}
	local found = {
		ReplicatedStorage = Rig.Loader.Environment.game:GetService("ReplicatedStorage"),
		CollectionService = {
			GetTagged = function()
				return tagged
			end,
		},
		RunService = {
			PreSimulation = {
				Connect = function(_, fn)
					step = fn
				end,
			},
		},
	}
	local path = "src/client/Controllers/GolemController.luau"
	local own = table.clone(Rig.Loader.Environment)
	own.require = function(target)
		return Rig.Loader.Require(target.__path)
	end
	-- The controller asks for its neighbour, the City folder
	own.script = {
		Parent = {
			Parent = {
				WaitForChild = function(_, folder)
					return {
						WaitForChild = function(_, name)
							return { __path = `src/client/{folder}/{name}.luau` }
						end,
					}
				end,
			},
		},
	}
	own.game = {
		GetService = function(_, name)
			return found[name]
		end,
	}
	own.os = {
		clock = function()
			return clock
		end,
	}
	own.Random = {
		new = function()
			return {
				NextNumber = function(_, low, high)
					return (low or 0) + math.random() * ((high or 1) - (low or 0))
				end,
			}
		end,
	}
	local source = fs.readFile(path)
	for from, to in
		{
			["%.Transform"] = ".TestTransform",
			["%.AssemblyLinearVelocity"] = ".TestVelocity",
			["%.CurrentCamera"] = ".TestCamera",
			["torso%.Position"] = "torso.CFrame.Position",
		}
	do
		source = source:gsub(from, to)
	end
	local controller = luau.load(source, { debugName = path, environment = own, injectGlobals = true })()

	local body = Rig.Body(4, {})
	for _, joint in Shape.Joints do
		local motor = roblox.Instance.new("Motor6D")
		motor.Name = joint.Name
		motor.Parent = body:FindFirstChild(joint.Part)
	end
	body:SetAttribute("BodyScale", 4)
	body:SetAttribute("TownId", 5)
	local shell = Golem.Dress(body, 4, "Fieldstone", 5)
	body.Parent = Rig.Workspace
	local rival = RivalBody.Build("Rival", -10, 4, 3).Model
	tagged = { body, rival }
	local courage = 100
	controller:Init({
		TownStore = {
			Get = function(id)
				return if id == 5 then { Mood = 0.8 } else nil
			end,
		},
		BattleController = {
			State = function()
				return {
					Fighters = {
						{
							TownId = -10,
							Courage = courage,
							MaxCourage = 100,
							Status = if courage > 0 then "Fighting" else "Down",
						},
					},
				}
			end,
		},
	})
	controller:Start()
	local shoulder = body.LeftUpperArm.LeftShoulder
	local least, most, blinks, shut = math.huge, 0, 0, false
	local function run(seconds, swing)
		for _ = 1, seconds * 60 do
			clock += 1 / 60
			shoulder.TestTransform = swing
			step(1 / 60)
			least = math.min(least, shell.Heart.Size.X)
			most = math.max(most, shell.Heart.Size.X)
			local down = shell.LidLeft.Size.Y > 1
			if down and not shut then
				blinks += 1
			end
			shut = down
		end
	end
	local function opened(): number
		-- How much of the way from its shut to its open size a door stone has gone
		local slab = shell.ChestDoorRight
		local shut, waits = slab:GetAttribute("ShutSize").Y, slab:GetAttribute("OpenSize").Y
		return (slab.Size.Y / 4 - shut) / (waits - shut) * 100
	end
	run(20, Rig.Turn(170, 0, 0))
	check(
		"heart beats",
		least < 0.23 * 4 * 1.01 and most > 0.23 * 4 * 1.1,
		string.format("%.2f to %.2f studs", least, most)
	)
	check("eyes blink", blinks >= 2 and blinks <= 9, `{blinks} times in 20 s`)
	check("the chest is open", math.abs(opened() - Config.DoorAjar) < 1, string.format("%.0f", opened()))
	local raised = shoulder.TestTransform * v(0, -1, 0)
	check("an arm flung up is held below the town", raised.Y < 0, string.format("%.2f", raised.Y))
	body:SetAttribute("Sitting", true)
	body:SetAttribute("ChestDoor", Config.DoorOpen)
	run(3, CFrame.identity)
	check("sitting opens the doors", math.abs(opened() - Config.DoorOpen) < 1, string.format("%.0f", opened()))
	local hip = body.LeftUpperLeg.LeftHip.TestTransform
	check("sitting spreads the legs", (hip * v(0, -1, 0)).X < -0.4, string.format("%.2f", (hip * v(0, -1, 0)).X))
	body:SetAttribute("Sitting", false)
	body:SetAttribute("ChestDoor", Config.DoorShut)
	courage = 0
	run(3, CFrame.identity)
	check("a shut door is there to be seen", shell.ChestDoorRight.Transparency == 0, "")
	check("doors shut", math.abs(opened()) < 1, string.format("%.0f", opened()))
	check("a beaten rival shuts its eyes", rival.Golem.LidLeft.Size.Y > 1, `{rival.Golem.LidLeft.Size.Y}`)

	-- Far from the camera only the big stones are shown, and all of them again when it comes back
	local function shown(): number
		local stones = 0
		for _, part in shell:GetChildren() do
			-- Lune cannot read this property before it was set
			local read, hidden = pcall(function()
				return part.LocalTransparencyModifier
			end)
			if not read or hidden < 1 then
				stones += 1
			end
		end
		return stones
	end
	local all, finger = shown(), shell.FingerLeft.Size
	cameraAt = CFrame.new(0, 0, Config.DetailWithin * 4 * 1.5)
	run(1, CFrame.identity)
	local few = shown()
	check(
		"far away the small stones are not shown",
		few < all and few <= Config.Parts.Far and shell.FingerLeft.LocalTransparencyModifier == 1,
		`{few} of {all} stones`
	)
	check(
		"and nothing else about them changes",
		shell.FingerLeft.Transparency == 0 and shell.FingerLeft.Size == finger and shell.FingerLeft.Parent == shell,
		""
	)
	cameraAt = CFrame.new(0, 0, Config.AnimateWithin * 2)
	run(1, CFrame.identity)
	check("nor further away, where nothing moves any more", shown() == few, `{shown()}`)
	cameraAt = CFrame.new(0, 0, Config.DetailWithin * 4 * 1.1)
	run(1, CFrame.identity)
	check("they stay away a little longer than they came", shown() == few, `{shown()}`)
	cameraAt = CFrame.new(0, 0, Config.DetailWithin * 4 * 0.9)
	run(1, CFrame.identity)
	check("near the camera every stone is shown again", shown() == all, `{shown()} of {all}`)
end

process.exit(if failures == 0 then 0 else 1)
