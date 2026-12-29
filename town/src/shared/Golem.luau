--!strict
-- Draws the golem: welds a shell of stone (Config/GolemShape, colours from Config/GolemConfig) onto the parts of a body.
-- The parts are massless and touch nothing, so the body walks, swims and falls exactly as it did without them.
--
-- The shell is made at the body's present size. It holds plain Parts and Welds only, all of which
-- Model:ScaleTo resizes by itself.
local Config = script.Parent.Config
local GolemConfig = require(Config.GolemConfig)
local GolemMeshData = require(Config.GolemMeshData)
local GolemShape = require(Config.GolemShape)
local Meshes = require(script.Parent.Meshes)

type Stone = GolemShape.Stone
type Kind = GolemConfig.Kind

local Golem = {
	Folder = "Golem", -- holds the shell, inside the host
	Sculpted = "Sculpted", -- attribute of a shell made of meshes, and of each of its meshes
	Lid = "Lid", -- attribute of the mesh that closes the cave of a grid: the grid's id
	Detail = "Detail", -- attribute of the stones that only a golem near the camera shows; see Golem.ShowDetail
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

-- Where a segment ("LeftLowerArm") of a one-part limb ("LeftArm") would be, from the limb's middle, in body units.
function Golem.InLimb(limb: string, segment: string): CFrame
	return CFrame.new(-Golem.LimbCenter(limb)) * BENT[segment]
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
	-- Small stones cast no shadow: many golems stand in the same sun
	part.CastShadow = stone.Paint ~= "Glow" and stone.Size.X * stone.Size.Y * stone.Size.Z > GolemConfig.ShadowVolume
	if not stone.Far then
		part:SetAttribute(Golem.Detail, true)
	end
	return part
end

-- The middle of the right (1) or left door
local function doorSlab(side: number): Vector3
	for _, stone in GolemShape.Chest do
		if stone.Name == "ChestDoor" then
			return Vector3.new(stone.At.X * side, stone.At.Y, stone.At.Z)
		end
	end
	return Vector3.zero
end

-- Notes on a stone of the doors where it is with shut and with open doors, in body units: see Golem.SetDoors
local function remember(part: BasePart, stone: Stone, shut: CFrame, side: number)
	local waits = GolemShape.Door
	local high = shut.Position.Y > doorSlab(side).Y
	local stays = stone.Paint == "Stone" and stone.Shape ~= "Cylinder"
	local rest = if not stays
		then Vector3.new(waits.Gone.X, shut.Position.Y, waits.Gone.Z)
		elseif high then waits.High
		else waits.Low
	part:SetAttribute("ShutAt", shut)
	part:SetAttribute("ShutSize", stone.Size)
	part:SetAttribute(
		"OpenAt",
		CFrame.new(rest.X * side, rest.Y, rest.Z)
			* shut.Rotation
			* CFrame.Angles(0, 0, side * (if high then -0.3 else 0.4))
	)
	part:SetAttribute("OpenSize", if stays then waits.Size else stone.Size * 0.1)
	part:SetAttribute("OpenGone", not stays)
end

-- The sculpted body -------------------------------------------------------------------------------------------

-- The light meshes of a kind if they are here; if not, they are on their way now. Every golem starts in these: most screens
-- never wear the full ones (GolemConfig.LightBeyond), and each shape costs time when it is first seen (client/Town/Reveal).
local function meshesOf(kind: string): Instance?
	local set = GolemConfig.Sculpted[kind]
	if not set then
		return nil
	end
	Meshes.Want(set .. "Light")
	Meshes.Want(set)
	return Meshes.Find(set .. "Light")
end

-- Calls back when the meshes of a kind have arrived, so that a body in plain stones can be dressed again
function Golem.WhenSculpted(kind: string, callback: () -> ())
	local set = GolemConfig.Sculpted[kind]
	if set then
		Meshes.When(set .. "Light", function(_: Folder)
			callback()
		end)
	end
end

-- When each stone of the chest makes way, 0..1 - DoorSpan, by kind and mesh
local OPENS: { [string]: { [string]: number } } = {}
for kind, meshes in GolemMeshData do
	local names: { string } = {}
	local far: { [string]: number } = {}
	for name, data in meshes do
		if string.sub(name, 1, 4) == "Door" then
			table.insert(names, name)
			far[name] = (data.At - GolemShape.SculptedOpens).Magnitude
		end
	end
	table.sort(names, function(a, b)
		return far[a] < far[b]
	end)
	local opens: { [string]: number } = {}
	-- By distance: first the middle, then the boulders of the rim, with a pause between them (DoorAjarSculpted)
	local first = if names[1] then far[names[1]] else 0
	local span = math.max(0.01, (if names[1] then far[names[#names]] else 0) - first)
	for _, name in names do
		opens[name] = (far[name] - first) / span * (1 - GolemConfig.DoorSpan)
	end
	OPENS[kind] = opens
end

local function addMeshes(model: Model, folder: Folder, kind: string, meshes: Instance, scale: number, tint: number)
	for name, data in GolemMeshData[kind] do
		local template = meshes:FindFirstChild(name)
		local holder, offset = carrier(model, data.On)
		if template == nil or not template:IsA("BasePart") or holder == nil then
			continue
		end
		local part = template:Clone()
		local frame = offset * CFrame.new(data.At)
		local opens = OPENS[kind][name]
		part.Name = name
		part.Size = data.Size * scale
		part.Color = shaded(Color3.new(1, 1, 1), math.min(0, tint)) -- the mesh brings its own colours
		part.Material = GolemConfig.SculptedMaterial
		part.Anchored, part.Massless, part.RootPriority = false, true, -127
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.CastShadow = opens == nil
		part:SetAttribute(Golem.Sculpted, true)
		if opens then
			local rim = Vector3.new(math.sign(data.At.X) * GolemShape.Door.Gone.X, data.At.Y, GolemShape.Door.Gone.Z)
			part:SetAttribute("ShutAt", frame)
			part:SetAttribute("ShutSize", data.Size)
			part:SetAttribute("OpenAt", offset * CFrame.new(data.At:Lerp(rim, 0.3)))
			part:SetAttribute("OpenSize", data.Size * 0.1)
			part:SetAttribute("OpenGone", true)
			part:SetAttribute("OpenFrom", opens)
		elseif string.sub(name, 1, 3) == "Lid" then
			part:SetAttribute(Golem.Lid, string.sub(name, 4))
		end
		local weld = Instance.new("Weld")
		weld.Name = "Hold"
		weld.C0 = scaled(frame, scale)
		part.CFrame = holder.CFrame * scaled(frame, scale)
		weld.Part0, weld.Part1 = holder, part
		weld.Parent = part
		part.Parent = folder
	end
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
		local holder: BasePart? = made[on]
		local base: CFrame = CFrame.identity
		local door = 0 -- which half of the doors it belongs to
		if stone.Name == "ChestDoor" then
			door = side
		elseif on == "ChestDoorLeft" or on == "ChestDoorRight" then
			-- Every stone of a door hangs on the body by itself, so that each can grow and shrink
			door = if on == "ChestDoorLeft" then -1 else 1
			on = "UpperTorso"
			holder = nil
			base = CFrame.new(doorSlab(door))
		end
		if holder == nil then
			local carried, offset = carrier(model, on)
			holder = carried
			base = offset * base
		end
		if holder == nil then
			return
		end

		local at = Vector3.new(stone.At.X * side, stone.At.Y, stone.At.Z)
		local size = stone.Size
		if stone.Name == "Eye" then
			size *= if stone.Shape == "Ball" then Vector3.one * eyes else Vector3.new(1, eyes, eyes)
		end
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

		if door ~= 0 then
			remember(part, stone, frame, door)
		end
		local weld = Instance.new("Weld")
		weld.Name = "Hold"
		weld.C0 = scaled(frame, scale)
		-- In place before it is joined: moving a joined part would move the whole giant
		part.CFrame = holder.CFrame * scaled(frame, scale)
		weld.Part0, weld.Part1 = holder, part
		weld.Parent = part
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
	local lists = { GolemShape.Chest, GolemShape.Rim, kindStones, GolemShape.Face }
	local meshes = meshesOf(id)
	if meshes then
		folder:SetAttribute(Golem.Sculpted, true)
		addMeshes(model, folder, id, meshes, scale, tint)
		lists = { GolemShape.Sculpted }
	end
	for _, list in lists do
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
		model:SetAttribute("ChestDoor", if meshes then GolemConfig.DoorAjarSculpted else GolemConfig.DoorAjar)
	end
	folder.Parent = model
	return folder
end

export type DoorStone = {
	Part: BasePart,
	Weld: Weld,
	ShutAt: CFrame,
	ShutSize: Vector3,
	OpenAt: CFrame,
	OpenSize: Vector3,
	Gone: boolean, -- not there at all while the doors are open
	From: number?, -- a sculpted stone waits until the doors are this far open
}

-- The stones of both doors; an empty list while the shell is still arriving.
function Golem.Doors(shell: Instance): { DoorStone }
	local list: { DoorStone } = {}
	for _, part in shell:GetChildren() do
		local shutAt = if part:IsA("BasePart") then part:GetAttribute("ShutAt") else nil
		local weld = part:FindFirstChild("Hold")
		if shutAt and part:IsA("BasePart") and weld and weld:IsA("Weld") then
			table.insert(list, {
				Part = part,
				Weld = weld,
				ShutAt = shutAt :: any,
				ShutSize = part:GetAttribute("ShutSize") :: any,
				OpenAt = part:GetAttribute("OpenAt") :: any,
				OpenSize = part:GetAttribute("OpenSize") :: any,
				Gone = part:GetAttribute("OpenGone") == true,
				From = part:GetAttribute("OpenFrom") :: any,
			})
		end
	end
	return list
end

-- How far one stone has made way when the doors are `open`
function Golem.DoorShare(stone: DoorStone, open: number): number
	local from = stone.From
	return if from then math.clamp((open - from) / GolemConfig.DoorSpan, 0, 1) else open
end

-- `open` from 0 (stone has grown over the whole chest) to 1 (a hole with a broken rim). Only sizes and welds change, so
-- the body does not notice.
function Golem.SetDoors(stones: { DoorStone }, scale: number, open: number)
	for _, stone in stones do
		local share = Golem.DoorShare(stone, open)
		stone.Part.Transparency = if stone.Gone and share >= 0.999 then 1 else 0
		stone.Part.Size = stone.ShutSize:Lerp(stone.OpenSize, share) * scale
		stone.Weld.C0 = scaled(stone.ShutAt:Lerp(stone.OpenAt, share), scale)
	end
end

-- Lowers the eyelids: 0 open, 1 closed. `frown` tilts them, in degrees: above 0 is cross.
function Golem.SetLids(shell: Instance, scale: number, share: number, frown: number)
	local lid = if shell:GetAttribute(Golem.Sculpted) then GolemShape.SculptedLid else GolemShape.Lid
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

-- What a sculpted golem looks like from `far` studs away: with the light meshes, and with a shadow. `light` and `shadow` say
-- how it looks already.
function Golem.Wears(level: string, far: number, scale: number, light: boolean, shadow: boolean): (boolean, boolean)
	local slack = GolemConfig.WearSlack
	local full = (GolemConfig.LightBeyond[level] or 0) * scale * (if light then 1 else slack)
	local shade = (GolemConfig.ShadowWithin[level] or 0) * scale * (if shadow then slack else 1)
	return far > full, far < shade
end

-- Gives the stones of a sculpted shell the full or the light meshes, on this screen only; parts, sizes and welds stay.
-- False while those meshes are not there: then the golem keeps what it wears.
function Golem.Wear(shell: Instance, kind: string, light: boolean): boolean
	local set = GolemConfig.Sculpted[kind]
	local meshes = if set then Meshes.Find(if light then set .. "Light" else set) else nil
	if meshes == nil then
		return false
	end
	for _, part in shell:GetChildren() do
		if part:IsA("MeshPart") and part:GetAttribute(Golem.Sculpted) == true then
			local template = meshes:FindFirstChild(part.Name)
			if template and template:IsA("MeshPart") then
				part:ApplyMesh(template)
			end
		end
	end
	return true
end

-- The shadow of a sculpted shell, on this screen only. The stones over the chest never cast one.
function Golem.Shade(shell: Instance, on: boolean)
	for _, part in shell:GetChildren() do
		if
			part:IsA("BasePart")
			and part:GetAttribute(Golem.Sculpted) == true
			and part:GetAttribute("ShutAt") == nil
		then
			part.CastShadow = on and part:GetAttribute("Shadeless") ~= true
		end
	end
end

-- Shows a golem with all his stones, or without those that nobody can make out from far away. Only for the screen it
-- is called on: it changes LocalTransparencyModifier, which the server never sets and doors and caves leave alone.
function Golem.ShowDetail(shell: Instance, shown: boolean)
	local hide = if shown then 0 else 1
	for _, part in shell:GetChildren() do
		if part:IsA("BasePart") and part:GetAttribute(Golem.Detail) == true then
			part.LocalTransparencyModifier = hide
		end
	end
end

-- Gives a player's R15 body the joints of a golem, or those of its avatar back (a hero wears no stone). Both kinds of
-- rig are held at these attachments; a Motor6D has a copy of the place in its C0.
function Golem.Hunch(character: Model, hunched: boolean)
	if (character:GetAttribute("Hunched") == true) == hunched then
		return
	end
	character:SetAttribute("Hunched", hunched)
	local by = character:GetScale() * (if hunched then 1 else -1)
	for _, joint in GolemShape.Joints do
		local shift = GolemShape.Hunch[joint.Name]
		local parent, part = character:FindFirstChild(joint.Parent), character:FindFirstChild(joint.Part)
		if shift and parent and part then
			local hold = parent:FindFirstChild(joint.Name .. "RigAttachment")
			if hold and hold:IsA("Attachment") then
				hold.Position += shift * by
			end
			local motor = part:FindFirstChild(joint.Name)
			if motor and motor:IsA("Motor6D") then
				motor.C0 += shift * by
			end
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
