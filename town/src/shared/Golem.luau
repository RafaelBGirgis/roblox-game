--!strict
-- Draws the golem: welds a shell of stone (Config/GolemShape, colours from Config/GolemConfig) onto the parts of a body.
-- The parts are massless and touch nothing, so the body walks, swims and falls exactly as it did without them.
--
-- The shell is made at the body's present size. It holds plain Parts, Welds and Motor6Ds only, all of which
-- Model:ScaleTo resizes by itself.
local Config = script.Parent.Config
local GolemConfig = require(Config.GolemConfig)
local GolemShape = require(Config.GolemShape)

type Stone = GolemShape.Stone
type Kind = GolemConfig.Kind

local Golem = {
	Folder = "Golem", -- holds the shell, inside the host
}

local HOLLOW = Color3.fromRGB(58, 48, 46)
local PALE = Color3.fromRGB(240, 232, 214)
local GLINT = Color3.fromRGB(255, 252, 240)

local function scaled(frame: CFrame, scale: number): CFrame
	return frame.Rotation + frame.Position * scale
end

local function turned(degrees: Vector3): CFrame
	return CFrame.Angles(math.rad(degrees.X), math.rad(degrees.Y), math.rad(degrees.Z))
end

-- The same numbers for the same player, every time.
local function dice(seed: number): () -> number
	local state = (math.abs(math.floor(seed)) * 7919 + 104729) % 2147483647
	return function(): number
		state = (state * 48271 + 11) % 2147483647
		return state / 2147483647
	end
end

local function shaded(color: Color3, amount: number): Color3
	return if amount >= 0
		then color:Lerp(Color3.new(1, 1, 1), math.min(1, amount))
		else color:Lerp(Color3.new(0, 0, 0), math.min(1, -amount))
end

-- The skeleton ------------------------------------------------------------------------------------------------

-- Where the body parts of an R15 body are, in body units from the middle of its root part. `pose` turns joints, by
-- their R15 name, the way Motor6D.Transform does.
function Golem.Frames(pose: { [string]: CFrame }?): { [string]: CFrame }
	local frames: { [string]: CFrame } = { Root = CFrame.identity }
	for _, joint in GolemShape.Joints do
		local turn = pose and pose[joint.Name] or CFrame.identity
		frames[joint.Part] = frames[joint.Parent] * CFrame.new(joint.C0) * turn * CFrame.new(-joint.C1)
	end
	return frames
end

local REST = Golem.Frames()
local BENT = Golem.Frames({ LeftElbow = CFrame.Angles(0.28, 0, 0), RightElbow = CFrame.Angles(0.28, 0, 0) })

-- How a seated golem holds himself: Motor6D.Transform by joint name. The knees stay straight.
Golem.SitPose = (function()
	local pose: { [string]: CFrame } = {}
	for joint, degrees in GolemShape.Sit do
		for _, side in { -1, 1 } do
			pose[(if side < 0 then "Left" else "Right") .. joint] = CFrame.Angles(0, math.rad(degrees.Y * side), 0)
				* CFrame.Angles(math.rad(degrees.X), 0, math.rad(degrees.Z * side))
		end
	end
	return table.freeze(pose)
end)()

-- Points a limb that hangs down `held` radians forwards and `out` (a sine) sideways, without twisting it.
local function swung(held: number, out: number): CFrame
	return CFrame.Angles(held, 0, 0) * CFrame.Angles(0, 0, math.asin(out))
end

local function limit(turn: CFrame, side: number, swing: typeof(GolemShape.ArmSwing)): CFrame
	local down = turn:VectorToWorldSpace(Vector3.new(0, -1, 0))
	local aside = math.clamp(down.X, -1, 1)
	local out = math.clamp(aside * side, -math.sin(math.rad(swing.In)), math.sin(math.rad(swing.Out))) * side
	-- What is too much sideways goes down instead
	local angle = math.atan2(-down.Z, math.abs(aside - out) * 2 - down.Y)
	if angle < math.rad(-100) then
		angle += math.pi * 2 -- up over the head is reached from the front
	end
	local held = math.clamp(angle, -math.rad(swing.Back), math.rad(swing.Front))
	-- Twisted around its own length, a thick arm would turn into the chest
	local side0 = (swung(math.atan2(-down.Z, -down.Y), aside):Inverse() * turn):VectorToWorldSpace(Vector3.new(1, 0, 0))
	local most = math.rad(swing.Twist)
	local twist = math.clamp(math.atan2(-side0.Z, side0.X), -most, most)
	return swung(held, out) * CFrame.Angles(0, twist, 0) + turn.Position
end

-- Animations are made for slim bodies: arms flung up or out would go through the shoulder's town. This gives the
-- nearest turn (Motor6D.Transform) of a "Shoulder" or "Hip" joint that keeps clear. `side` is -1 on the left.
function Golem.Limit(joint: string, turn: CFrame, side: number): CFrame
	return limit(turn, side, if joint == "Hip" then GolemShape.LegSwing else GolemShape.ArmSwing)
end

-- The same for an elbow, given the shoulder's turn after Limit: a raised arm may not fold back over the town.
function Golem.LimitElbow(turn: CFrame, shoulder: CFrame): CFrame
	local upper = shoulder:VectorToWorldSpace(Vector3.new(0, -1, 0))
	local bend = turn:VectorToWorldSpace(Vector3.new(0, -1, 0))
	local raised = math.deg(math.atan2(-upper.Z, -upper.Y))
	local bent = math.deg(math.atan2(-bend.Z, -bend.Y))
	local free = math.max(0, GolemShape.ForearmFront - raised)
	return if bent > free then turn:Lerp(CFrame.identity, 1 - free / bent) else turn
end

-- The part of the model that carries `name`, and where the R15 part would be from its centre.
local function carrier(model: Instance, name: string): (BasePart?, CFrame)
	local direct = model:FindFirstChild(name)
	if direct and direct:IsA("BasePart") then
		return direct, CFrame.identity
	end
	-- One part for a whole limb: it is centred between shoulder and hand, or hip and sole
	for limb, segments in GolemShape.Limbs do
		for _, segment in segments do
			for _, side in { "Left", "Right" } do
				if name == side .. segment then
					local whole = model:FindFirstChild(side .. limb)
					if whole and whole:IsA("BasePart") then
						return whole, CFrame.new(-Golem.LimbCenter(side .. limb)) * BENT[name]
					end
				end
			end
		end
	end
	return nil, CFrame.identity
end

-- The middle of a one-part limb ("LeftArm"), in body units from the middle of the root part.
function Golem.LimbCenter(limb: string): Vector3
	local side = if limb:sub(1, 4) == "Left" then "Left" else "Right"
	local segments = GolemShape.Limbs[limb:sub(#side + 1)]
	return (REST[side .. segments[1]].Position + REST[side .. segments[3]].Position) / 2
end

-- The stones --------------------------------------------------------------------------------------------------

local function makePart(name: string, stone: Stone, size: Vector3, color: Color3, material: Enum.Material): BasePart
	local part: BasePart
	if stone.Shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local plain = Instance.new("Part")
		plain.Shape = if stone.Shape == "Cylinder"
			then Enum.PartType.Cylinder
			elseif stone.Shape == "Ball" then Enum.PartType.Ball
			else Enum.PartType.Block
		if stone.Shape == "Blob" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = plain
			material = Enum.Material.SmoothPlastic
		end
		part = plain
	end
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.RootPriority = -127 -- never the root of the body it hangs on
	part.CastShadow = stone.Paint ~= "Glow" and stone.Size.X * stone.Size.Y * stone.Size.Z > 0.03
	return part
end

-- Dresses a body in stone; a shell it already has is replaced. `scale` is the body's size now, `kind` a key of
-- GolemConfig.Kinds, `seed` makes one golem differ a little from the next.
function Golem.Dress(model: Model, scale: number, kind: string, seed: number): Folder
	local id = if GolemConfig.Kinds[kind] then kind else GolemConfig.Default
	local look = GolemConfig.Kinds[id]
	local paints: { [string]: Color3 } = {
		Stone = look.Stone,
		Dark = look.Dark,
		Accent = look.Accent,
		Glow = look.Glow,
		Spot = look.Spot,
		Hollow = HOLLOW,
		Pale = PALE,
		Glint = GLINT,
	}
	local roll = dice(seed)
	local tint = (roll() - 0.5) * 0.2 -- the whole golem a little lighter or darker

	local eyes, brows = 0.88 + roll() * 0.26, (roll() - 0.5) * 18
	local pick = 1 + math.floor(roll() * GolemShape.Picks)

	Golem.Undress(model)
	local folder = Instance.new("Folder")
	folder.Name = Golem.Folder

	local made: { [string]: BasePart } = {}

	local function add(stone: Stone, side: number, lean: number)
		-- Rolled whether used or not, so that one missing stone does not change all others
		local shade = stone.Shade + (roll() - 0.5) * 0.09
		if roll() > stone.Chance or (stone.Pick and stone.Pick ~= pick) then
			return
		end
		local suffix = if stone.Pair then (if side < 0 then "Left" else "Right") else ""
		local on = if side < 0 then stone.On:gsub("Right", "Left") else stone.On
		local holder: BasePart?, base = made[on], CFrame.identity
		if holder == nil then
			holder, base = carrier(model, on)
		end
		if holder == nil then
			return
		end

		local at = Vector3.new(stone.At.X * side, stone.At.Y, stone.At.Z)
		local size = if stone.Name == "Eye" then stone.Size * Vector3.new(1, eyes, eyes) else stone.Size
		local roof = if stone.Name == "Brow" and stone.Pair then brows else 0
		local yaw = stone.Turn.Y + (if stone.Rough then lean else 0)
		local turn = Vector3.new(stone.Turn.X, yaw * side, (stone.Turn.Z + roof) * side)
		local frame = base * CFrame.new(at) * turned(turn)
		local color = paints[stone.Paint]
		local material = look.Material
		if stone.Paint == "Glow" or stone.Paint == "Glint" then
			material = Enum.Material.Neon
		elseif stone.Paint == "Pale" or stone.Paint == "Spot" then
			material = Enum.Material.SmoothPlastic
		elseif stone.Paint == "Accent" then
			material = look.AccentMaterial
			color = shaded(color, shade)
		else
			color = shaded(color, shade + tint)
		end
		local part = makePart((stone.Name or stone.Paint) .. suffix, stone, size * scale, color, material)

		local link: Weld | Motor6D
		if stone.Name == "ChestDoor" then
			-- Turned about its Y by whoever sees it (client GolemController), through Transform
			local hinge = GolemShape.Door.Hinge
			local pin = Vector3.new(hinge.X * side, hinge.Y, hinge.Z)
			local motor = Instance.new("Motor6D")
			motor.C0 = scaled(base * CFrame.new(pin), scale)
			motor.C1 = CFrame.new((pin - at) * scale)
			link = motor
		else
			local weld = Instance.new("Weld")
			weld.C0 = scaled(frame, scale)
			link = weld
		end
		link.Name = if stone.Name == "ChestDoor" then "Hinge" else "Hold"
		-- In place before it is joined: moving a joined part would move the whole giant
		part.CFrame = holder.CFrame * scaled(frame, scale)
		link.Part0, link.Part1 = holder, part
		link.Parent = part
		part.Parent = folder
		if stone.Name == "Heart" then
			local light = Instance.new("PointLight")
			light.Color = color
			light.Brightness = GolemConfig.HeartLight
			light.Range = GolemConfig.HeartRange * scale
			light.Shadows = false
			light.Parent = part
		end
		if stone.Name then
			made[stone.Name .. suffix] = part
		end
	end

	local kindStones = GolemShape.Kinds[id] or GolemShape.Kinds[GolemConfig.Default]
	for _, list in { GolemShape.Chest, GolemShape.Core, kindStones, GolemShape.Face } do
		for _, stone in list do
			local lean = (roll() - 0.5) * 9 -- the same on both sides
			if stone.Pair then
				add(stone, -1, lean)
			end
			add(stone, 1, lean)
		end
	end

	model:SetAttribute("GolemKind", id)
	if model:GetAttribute("ChestDoor") == nil then
		model:SetAttribute("ChestDoor", GolemConfig.DoorAjar)
	end
	folder.Parent = model
	return folder
end

-- Lowers the eyelids: 0 open, 1 closed. `frown` tilts them, in degrees: above 0 is cross.
function Golem.SetLids(shell: Instance, scale: number, share: number, frown: number)
	local lid = GolemShape.Lid
	for _, side in { -1, 1 } do
		local part = shell:FindFirstChild(if side < 0 then "LidLeft" else "LidRight")
		local weld = part and part:FindFirstChild("Hold")
		if part and part:IsA("BasePart") and weld and weld:IsA("Weld") then
			local at = lid.Open:Lerp(lid.Shut, share)
			local height = lid.Size.Y + (lid.ShutHeight - lid.Size.Y) * share
			part.Size = Vector3.new(lid.Size.X, height, lid.Size.Z) * scale
			weld.C0 = CFrame.new(Vector3.new(at.X * side, at.Y, at.Z) * scale)
				* CFrame.Angles(0, 0, math.rad(frown) * side)
		end
	end
end

-- Call after Model:ScaleTo. Parts, welds and motors follow it by themselves; the rounding meshes must stay at the size
-- of their part.
function Golem.Settle(model: Model)
	local shell = model:FindFirstChild(Golem.Folder)
	for _, item in if shell then shell:GetDescendants() else {} do
		if item:IsA("SpecialMesh") and item.Scale ~= Vector3.one then
			item.Scale = Vector3.one
		end
	end
end

function Golem.Undress(model: Model)
	local shell = model:FindFirstChild(Golem.Folder)
	if shell then
		shell:Destroy()
	end
end

return table.freeze(Golem)
