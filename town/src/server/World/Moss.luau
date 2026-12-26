--!strict
-- Old Moss: a golem who sat down long ago and let a town grow on him.
-- An R15 body in body units, held in a sitting pose by anchored, invisible parts that one can stand on, and dressed by
-- Shared/Golem like every other golem. What makes him Old Moss is added here (models of WorldMarks, in body units, made to
-- fit the sculpted body): a heavy brow, shut lids and a long beard of moss over his face, runes on his arms, moss and an
-- oak on his shoulders, and in his chest a dark cave with a few lit houses deep inside.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)
local Shared = ReplicatedStorage.Shared
local Golem = require(Shared.Golem)
local Models = require(Shared.Models)
local GolemConfig = require(Shared.Config.GolemConfig)
local GolemShape = require(Shared.Config.GolemShape)
local WorldConfig = require(Shared.Config.WorldConfig)

local TIER = 4
local ROOT_HEIGHT = 1.95 -- body units from the ground to the middle of the root: hips on a boulder, feet on the grass
local SET = "WorldMarks"
local UNDER = 4 -- body units from the middle of a limb down to the foot of what is laid over it (art/world/marks.py)
local ASLEEP = 1 -- his lids: shut
local AGED = Vector3.new(0.88, 0.82, 0.8) -- of the colours of a young golem: his moss is old and dull

local Moss = {
	Tier = TIER,
	Scale = WorldConfig.OldMoss.Scale,
	-- MossRune1 and 2 lie on these limbs, dark. MossLit1 and 2 are the same awake: client/Hamlets/Home shows them.
	Runes = table.freeze({ "RightUpperArm", "LeftUpperArm" }),
}

function Moss.Pose(): { [string]: CFrame }
	-- His head has sunk on his chest
	local turns: { [string]: CFrame } = { Neck = CFrame.Angles(-0.13, 0, 0.05) }
	for _, side in { -1, 1 } do
		local name = if side < 0 then "Left" else "Right"
		turns[name .. "Hip"] = CFrame.Angles(0, side * -0.36, 0) * CFrame.Angles(1.4, 0, 0)
		turns[name .. "Knee"] = CFrame.Angles(-0.58, 0, 0)
		turns[name .. "Ankle"] = CFrame.Angles(-0.82, 0, 0)
		turns[name .. "Shoulder"] = CFrame.Angles(0.12, 0, side * 0.05)
		turns[name .. "Elbow"] = CFrame.Angles(0.3, 0, 0)
	end
	return turns
end

function Moss.Build(parent: Instance): Model
	local scale = Moss.Scale
	local model = Instance.new("Model")
	model.Name = WorldConfig.OldMoss.Name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local at = WorldConfig.OldMoss.Position
	-- He looks at the place where new giants wake up.
	local base = CFrame.lookAt(at, Vector3.new(0, at.Y, 0))

	local function box(name: string, frame: CFrame, size: Vector3, color: Color3, props: Kit.Props): Part
		local given = table.clone(props) :: any
		given.Name = name
		return Kit.Box(model, base * (frame.Rotation + frame.Position * scale), size * scale, color, given)
	end
	-- frame: at the foot of the model, in body units
	local function place(name: string, set: string, kind: string, frame: CFrame, size: number, under: number?): BasePart
		local foot = base * (frame.Rotation + frame.Position * scale) * CFrame.new(0, -(under or 0) * scale, 0)
		return Models.Place(model, set, kind, foot, scale * size, { Name = name, Shadow = true })
	end
	local rock: Kit.Props = { Collide = true, Transparency = 1 }

	-- The boulder he sits on
	place("Seat", SET, "MossSeat", CFrame.new(0, -0.02, 0) * CFrame.Angles(0, 0.06, 0), 1)
	box("Seat", CFrame.new(0, 0.3, 0.4) * CFrame.Angles(0, 0.06, 0), Vector3.new(3.7, 0.72, 2.5), Palette.Rock, rock)

	-- The body: solid, but not seen
	local frames = Golem.Frames(Moss.Pose())
	local solid: Kit.Props = { Collide = true, Transparency = 1 }
	for _, joint in GolemShape.Joints do
		local frame = frames[joint.Part]
		box(joint.Part, frame + Vector3.new(0, ROOT_HEIGHT, 0), joint.Size, GolemConfig.Kinds.Fieldstone.Stone, solid)
	end
	local torso = model:FindFirstChild("UpperTorso") :: BasePart
	local function dress(): boolean
		local shell = Golem.Dress(model, scale, "Fieldstone", WorldConfig.OldMoss.TownId)
		Golem.SetLids(shell, scale, ASLEEP, 0)
		for _, stone in shell:GetDescendants() do
			if stone:IsA("MeshPart") then
				local fresh = stone.Color
				stone.Color = Color3.new(fresh.R * AGED.X, fresh.G * AGED.Y, fresh.B * AGED.Z)
			end
		end
		return shell:GetAttribute(Golem.Sculpted) == true
	end
	if not dress() then
		Golem.WhenSculpted("Fieldstone", function()
			if model.Parent then
				dress()
			end
		end)
	end

	-- What is laid over a limb of the sculpted body: made in the limb's own axes
	local function wear(name: string, kind: string, limb: string)
		place(name, SET, kind, frames[limb] + Vector3.new(0, ROOT_HEIGHT, 0), 1, UNDER)
	end
	wear("Face", "MossFace", "Head")
	wear("Cave", "MossCave", "UpperTorso")
	for index, limb in Moss.Runes do
		wear("Rune", `MossRune{index}`, limb)
	end
	-- Where nothing has moved for so long: moss on head and shoulders, and an oak that took root behind his neck
	local chest = frames.UpperTorso.Position + Vector3.new(0, ROOT_HEIGHT, 0)
	local shoulders = chest + Vector3.new(0, 1.38, 0)
	local function grow(name: string, set: string, kind: string, spot: Vector3, turn: CFrame, size: number)
		place(name, set, kind, CFrame.new(shoulders + spot) * turn, size)
	end
	for _, side in { -1, 1 } do
		grow(
			"Garden",
			SET,
			"MossGarden",
			Vector3.new(side * 1.55, -0.13, -0.2),
			CFrame.Angles(0, side * 0.5 + 0.2, 0),
			0.72
		)
	end
	grow("Tree", "WorldNature", "Oak", Vector3.new(1.75, -0.04, 0.42), CFrame.Angles(0.05, 1.1, -0.08), 0.1)
	grow("Tree", "WorldNature", "Bush", Vector3.new(-1.85, -0.04, 0.5), CFrame.Angles(0, 0.7, 0), 0.12)
	local crown = frames.Head * CFrame.new(0.05, 0.62, -0.1) * CFrame.Angles(0, 2.6, 0) + Vector3.new(0, ROOT_HEIGHT, 0)
	place("Garden", SET, "MossGarden", crown, 0.72)

	model.PrimaryPart = torso
	model:SetAttribute("BodyScale", scale)
	model:SetAttribute("TownId", WorldConfig.OldMoss.TownId)
	model:SetAttribute("ChestDoor", GolemConfig.DoorOpen)
	model:SetAttribute("OwnChest", true) -- client/City/ChestMouth draws no hollow of its own
	model:SetAttribute("Lids", ASLEEP)
	model.Parent = parent
	return model
end

return table.freeze(Moss)
