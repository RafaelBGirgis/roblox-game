--!strict
-- The body of a stone giant who can walk and fight: a golem like the players' (Shared/Golem), on a simpler skeleton with
-- one invisible part per limb and the standard R15 torso and head, so the town renderer treats it as any other body.
-- It has no Humanoid: RivalService moves it. War paint and a frown tell it from a player.
--
-- Everything hangs on one invisible Root, which collides and has all the weight. Arms and legs are Motor6Ds turned
-- with DesiredAngle: one property change makes a smooth swing on every client.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Shared = ReplicatedStorage.Shared
local Golem = require(Shared.Golem)
local GolemConfig = require(Shared.Config.GolemConfig)
local GolemShape = require(Shared.Config.GolemShape)

local GIANTS = "Giants" -- collision group made by BodyService: giants walk through each other
local UP = Vector3.yAxis

local RivalBody = {
	RootHeight = 2.5, -- body units from the soles to the middle of the Root
}

export type Limb = "LeftArm" | "RightArm" | "LeftLeg" | "RightLeg"

export type RivalBody = {
	Model: Model,
	Root: BasePart,
	Turn: AlignOrientation,
	Limbs: { [Limb]: Motor6D },
	Eyes: { BasePart },
	EyeColor: Color3, -- when calm
}

local FROWN = 20 -- degrees the eyelids lean inwards
local LIDS = 0.2
local PAINTS = {
	Color3.fromRGB(226, 78, 66),
	Color3.fromRGB(62, 132, 214),
	Color3.fromRGB(246, 238, 220),
	Color3.fromRGB(248, 184, 50),
}

local function pickKind(dice: Kit.Dice): string
	local kinds = {}
	for id in GolemConfig.Kinds do
		table.insert(kinds, id)
	end
	table.sort(kinds)
	return dice.Pick(kinds)
end

-- `stone`: a key of GolemConfig.Kinds; without it the dice choose.
function RivalBody.Build(name: string, townId: number, scale: number, look: number, stoneKind: string?): RivalBody
	local dice = Kit.Dice(look)
	local picked = pickKind(dice)
	local kind = if stoneKind and GolemConfig.Kinds[stoneKind] then stoneKind else picked
	local paint = dice.Pick(PAINTS)
	local stone = GolemConfig.Kinds[kind].Stone
	local hidden: Kit.Props = { Transparency = 1 }

	local model = Instance.new("Model")
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model.Name = name

	-- Offsets are from the middle of the soles
	local function box(partName: string, at: CFrame, size: Vector3, color: Color3, props: Kit.Props): Part
		local given = table.clone(props) :: any
		given.Name = partName
		local part = Kit.Box(model, CFrame.new(at.Position * scale) * at.Rotation, size * scale, color, given)
		part.Massless = true
		return part
	end
	local function join(from: BasePart, to: BasePart): Weld
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = from, to
		weld.C0 = from.CFrame:ToObjectSpace(to.CFrame)
		weld.Parent = to
		return weld
	end

	local root = box("Root", CFrame.new(0, RivalBody.RootHeight, 0), Vector3.new(2, 2.4, 1.6), stone, hidden)
	root.Massless = false
	root.CanCollide = true
	root.CollisionGroup = GIANTS
	root.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 1)

	local rest = Golem.Frames() -- from the root part, 3 above the soles
	local torso = box("UpperTorso", CFrame.new(0, 3.2, 0), Vector3.new(2, 1.6, 1), stone, hidden)
	local head = box("Head", rest.Head + UP * 3, Vector3.new(1.2, 1.2, 1.2), stone, hidden)
	join(root, torso)
	join(torso, head)
	join(torso, box("LowerTorso", CFrame.new(0, 2.2, 0), Vector3.new(2, 0.4, 1), stone, hidden))

	-- Limbs swing around the body's X axis; a positive angle lifts them forwards.
	local limbs = {} :: { [Limb]: Motor6D }
	local quarter = CFrame.Angles(0, math.pi / 2, 0)
	local function limb(id: Limb, joint: Vector3, size: Vector3)
		local middle = Golem.LimbCenter(id) + UP * 3 -- from the soles
		local part = box(id, CFrame.new(middle), size, stone, hidden)
		local motor = Instance.new("Motor6D")
		motor.Name = id
		motor.Part0, motor.Part1 = torso, part
		motor.C0 = CFrame.new((joint - Vector3.new(0, 3.2, 0)) * scale) * quarter
		motor.C1 = CFrame.new((joint - middle) * scale) * quarter
		motor.MaxVelocity = 0.12
		motor.Parent = torso
		limbs[id] = motor
	end
	for _, side in { -1, 1 } do
		-- The joints of a golem
		local arm, leg = GolemShape.Hunch.RightShoulder.X + 1, GolemShape.Hunch.RightHip.X + 0.5
		limb(if side < 0 then "LeftArm" else "RightArm", Vector3.new(side * arm, 3.763, 0), Vector3.new(1, 2.19, 1))
		limb(if side < 0 then "LeftLeg" else "RightLeg", Vector3.new(side * leg, 2, 0), Vector3.new(1, 2, 1))
	end

	model:SetAttribute("ChestDoor", GolemConfig.DoorShut)
	local eyes: { BasePart } = {} -- RivalService colours them; the list stays the same when the body changes
	local function dress(): boolean
		local shell = Golem.Dress(model, scale, kind, look)
		Golem.SetLids(shell, scale, LIDS, FROWN)
		table.clear(eyes)
		for _, eyeName in { "EyeLeft", "EyeRight" } do
			local eye = shell:FindFirstChild(eyeName)
			if eye and eye:IsA("BasePart") then
				table.insert(eyes, eye)
			end
		end
		return shell:GetAttribute(Golem.Sculpted) == true
	end
	local sculpted = dress()
	-- War paint: two strokes down each cheek. The sculpted face stands further out
	local function cheek(further: boolean): number
		return if further then -1.87 else -1.155
	end
	local strokes: { Weld } = {}
	for _, side in { -1, 1 } do
		for stroke = 0, 1 do
			local at = CFrame.new(side * (0.5 + stroke * 0.13), 4.2 + stroke * 0.03, cheek(sculpted))
				* CFrame.Angles(0, 0, side * 0.2)
			table.insert(strokes, join(head, box("Paint", at, Vector3.new(0.075, 0.3, 0.07), paint, {})))
		end
	end
	if not sculpted then
		-- The first giant of its kind asks for the meshes, which come a little later
		Golem.WhenSculpted(kind, function()
			if model.Parent and dress() then
				for _, weld in strokes do
					weld.C0 = CFrame.new(0, 0, (cheek(true) - cheek(false)) * scale) * weld.C0
				end
			end
		end)
	end

	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = false
		end
	end

	local hold = Instance.new("Attachment")
	hold.Parent = root
	local turn = Instance.new("AlignOrientation")
	turn.Mode = Enum.OrientationAlignmentMode.OneAttachment
	turn.Attachment0 = hold
	turn.MaxTorque = math.huge
	turn.Responsiveness = 30
	turn.Parent = root
	-- RivalService does the falling itself
	local float = Instance.new("VectorForce")
	float.Attachment0 = hold
	float.RelativeTo = Enum.ActuatorRelativeTo.World
	float.ApplyAtCenterOfMass = true
	float.Parent = root

	model.PrimaryPart = root
	model:SetAttribute("BodyScale", scale)
	model:SetAttribute("Lids", LIDS)
	model:SetAttribute("Frown", FROWN)
	model:SetAttribute("TownId", townId)
	model.Parent = workspace
	float.Force = UP * root.AssemblyMass * workspace.Gravity
	root:SetNetworkOwner(nil)
	return {
		Model = model,
		Root = root,
		Turn = turn,
		Limbs = limbs,
		Eyes = eyes,
		EyeColor = GolemConfig.Kinds[kind].Glow,
	}
end

return table.freeze(RivalBody)
