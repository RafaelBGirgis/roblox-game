--!strict
-- The body of a stone giant who can walk and fight. Built in body units with the standard R15 torso and head, like
-- Old Moss, so the town renderer treats it as any other body. It has no Humanoid: RivalService moves it.
--
-- Everything hangs on one invisible Root, which collides and has all the weight. Arms and legs are Motor6Ds turned
-- with DesiredAngle: one property change makes a smooth swing on every client.

local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)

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
}

local STONES = {
	Color3.fromRGB(150, 146, 158),
	Color3.fromRGB(170, 152, 132),
	Color3.fromRGB(138, 156, 150),
	Color3.fromRGB(164, 160, 146),
	Color3.fromRGB(146, 134, 128),
}

function RivalBody.Build(name: string, townId: number, scale: number, look: number): RivalBody
	local dice = Kit.Dice(look)
	local stone = dice.Pick(STONES)
	local dark = Kit.Shade(stone, -0.18)
	local moss = Kit.Shade(Palette.Moss, dice.Range(-0.15, 0.15))
	local rock: Kit.Props = { Material = Enum.Material.Slate, Shadow = true }
	local fuzz: Kit.Props = { Material = Enum.Material.Grass }

	local model = Instance.new("Model")
	model.Name = name

	-- Offsets are from the middle of the soles
	local function box(partName: string, at: CFrame, size: Vector3, color: Color3, props: Kit.Props): Part
		local given = table.clone(props) :: any
		given.Name = partName
		local part = Kit.Box(model, CFrame.new(at.Position * scale) * at.Rotation, size * scale, color, given)
		part.Massless = true
		return part
	end
	local function join(from: BasePart, to: BasePart)
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = from, to
		weld.C0 = from.CFrame:ToObjectSpace(to.CFrame)
		weld.Parent = to
	end

	local root =
		box("Root", CFrame.new(0, RivalBody.RootHeight, 0), Vector3.new(2, 2.4, 1.6), stone, { Transparency = 1 })
	root.Massless = false
	root.CanCollide = true
	root.CollisionGroup = GIANTS
	root.CustomPhysicalProperties = PhysicalProperties.new(1, 0, 0, 100, 1)

	local torso = box("UpperTorso", CFrame.new(0, 3.2, 0), Vector3.new(2, 1.6, 1), stone, rock)
	local head = box("Head", CFrame.new(0, 4.62, 0), Vector3.new(1.2, 1.2, 1.2), stone, rock)
	join(root, torso)
	join(torso, head)
	join(torso, box("Neck", CFrame.new(0, 4, 0), Vector3.new(0.9, 0.2, 0.8), dark, rock))
	join(torso, box("LowerTorso", CFrame.new(0, 2.2, 0), Vector3.new(1.9, 0.6, 1.05), dark, rock))
	join(torso, box("Belt", CFrame.new(0, 2.42, 0), Vector3.new(2.06, 0.16, 1.1), moss, fuzz))

	-- Face: brows that mean business, over a grin
	local eyes: { BasePart } = {}
	for _, side in { -1, 1 } do
		local eye = box(
			"Eye",
			CFrame.new(side * 0.27, 4.7, -0.6),
			Vector3.new(0.19, 0.19, 0.06),
			Palette.Glow,
			{ Material = Enum.Material.Neon }
		)
		join(head, eye)
		table.insert(eyes, eye)
		join(
			head,
			box(
				"Brow",
				CFrame.new(side * 0.28, 4.89, -0.65) * CFrame.Angles(0, 0, side * dice.Range(0.18, 0.4)),
				Vector3.new(0.44, 0.13, 0.18),
				moss,
				fuzz
			)
		)
		join(
			head,
			box(
				"Grin",
				CFrame.new(side * 0.16, 4.34, -0.61) * CFrame.Angles(0, 0, side * 0.3),
				Vector3.new(0.3, 0.06, 0.05),
				Color3.fromRGB(70, 70, 66),
				{}
			)
		)
	end
	join(head, box("Nose", CFrame.new(0, 4.52, -0.68), Vector3.new(0.26, 0.26, 0.24), dark, rock))
	join(head, box("Chin", CFrame.new(0, 4.06, -0.5), Vector3.new(0.7, 0.24, 0.3), dark, rock))

	-- Limbs swing around the body's X axis; a positive angle lifts them forwards.
	local limbs = {} :: { [Limb]: Motor6D }
	local quarter = CFrame.Angles(0, math.pi / 2, 0)
	local function limb(id: Limb, joint: Vector3, size: Vector3, tip: Vector3, tipSize: Vector3)
		local middle = joint - UP * (size.Y / 2 - 0.1)
		local part = box(id, CFrame.new(middle), size, dark, rock)
		local motor = Instance.new("Motor6D")
		motor.Name = id
		motor.Part0, motor.Part1 = torso, part
		motor.C0 = CFrame.new((joint - Vector3.new(0, 3.2, 0)) * scale) * quarter
		motor.C1 = CFrame.new((joint - middle) * scale) * quarter
		motor.MaxVelocity = 0.12
		motor.Parent = torso
		limbs[id] = motor
		join(part, box("Tip", CFrame.new(tip), tipSize, stone, rock))
	end
	for _, side in { -1, 1 } do
		limb(
			if side < 0 then "LeftArm" else "RightArm",
			Vector3.new(side * 1.42, 3.7, 0),
			Vector3.new(0.78, 1.7, 0.8),
			Vector3.new(side * 1.42, 1.95, 0),
			Vector3.new(0.9, 0.62, 0.92)
		)
		limb(
			if side < 0 then "LeftLeg" else "RightLeg",
			Vector3.new(side * 0.52, 2, 0),
			Vector3.new(0.86, 1.9, 0.9),
			Vector3.new(side * 0.52, 0.2, -0.12),
			Vector3.new(0.94, 0.4, 1.2)
		)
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
	model:SetAttribute("TownId", townId)
	model.Parent = workspace
	float.Force = UP * root.AssemblyMass * workspace.Gravity
	root:SetNetworkOwner(nil)
	return { Model = model, Root = root, Turn = turn, Limbs = limbs, Eyes = eyes }
end

return table.freeze(RivalBody)
