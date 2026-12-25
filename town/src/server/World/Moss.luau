--!strict
-- Old Moss: a golem who sat down long ago and let a town grow on him.
-- An R15 body in body units, held in a sitting pose by anchored, invisible parts that one can stand on, and dressed by
-- Shared/Golem like every other golem. What makes him Old Moss is added here (models of WorldMarks, in body units):
-- a beard and brows of moss, toadstools, half-shut eyes, and on his back a garden with a tree that took root there.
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
local OUT = "Out" -- how far a thing moves when the sculpted body arrives, which is stouter; in body units

local Moss = { Tier = TIER, Scale = WorldConfig.OldMoss.Scale }

local function pose(): { [string]: CFrame }
	local turns: { [string]: CFrame } = {}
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
	local function place(name: string, set: string, kind: string, frame: CFrame, size: number): BasePart
		local foot = base * (frame.Rotation + frame.Position * scale)
		return Models.Place(model, set, kind, foot, scale * size, { Name = name, Shadow = true })
	end
	local rock: Kit.Props = { Collide = true, Transparency = 1 }

	-- The boulder he sits on
	place("Seat", SET, "MossSeat", CFrame.new(0, -0.02, 0) * CFrame.Angles(0, 0.06, 0), 1)
	box("Seat", CFrame.new(0, 0.3, 0.4) * CFrame.Angles(0, 0.06, 0), Vector3.new(3.7, 0.72, 2.5), Palette.Rock, rock)

	-- The body: solid, but not seen
	local frames = Golem.Frames(pose())
	local solid: Kit.Props = { Collide = true, Transparency = 1 }
	for _, joint in GolemShape.Joints do
		local frame = frames[joint.Part]
		box(joint.Part, frame + Vector3.new(0, ROOT_HEIGHT, 0), joint.Size, GolemConfig.Kinds.Fieldstone.Stone, solid)
	end
	local torso = model:FindFirstChild("UpperTorso") :: BasePart
	local function dress(): boolean
		local shell = Golem.Dress(model, scale, "Fieldstone", WorldConfig.OldMoss.TownId)
		Golem.SetLids(shell, scale, GolemConfig.SleepyLids, -8)
		return shell:GetAttribute(Golem.Sculpted) == true
	end
	-- The sculpted face stands further out and the sculpted shoulders are higher: beard and garden move along
	local function comb()
		for _, part in model:GetChildren() do
			local out = part:GetAttribute(OUT)
			if not part:IsA("BasePart") or typeof(out) ~= "Vector3" then
				continue
			end
			if part.Name == "Moss" then
				part:Destroy() -- the sculpted brows have moss of their own
				continue
			end
			part.CFrame += base:VectorToWorldSpace(out * scale)
			part:SetAttribute(OUT, nil)
		end
	end
	local sculpted = dress()
	if not sculpted then
		Golem.WhenSculpted("Fieldstone", function()
			if model.Parent and dress() then
				comb()
			end
		end)
	end

	-- `at` is from the middle of the head or torso
	local head = frames.Head.Position + Vector3.new(0, ROOT_HEIGHT, 0)
	local chest = frames.UpperTorso.Position + Vector3.new(0, ROOT_HEIGHT, 0)
	for _, side in { -1, 1 } do
		local mirror = if side > 0 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
		local brow = place(
			"Moss",
			SET,
			"MossTuft",
			CFrame.new(head + Vector3.new(side * 0.33, 0.4, -0.68)) * CFrame.Angles(0, 0, side * -0.26) * mirror,
			1
		)
		brow:SetAttribute(OUT, Vector3.new(0, 0, -0.47))
		-- Moustache, off to both sides of the smile
		local moustache = place(
			"Beard",
			SET,
			"MossTuft",
			CFrame.new(head + Vector3.new(side * 0.22, -0.23, -0.74)) * CFrame.Angles(0, 0, side * -0.3) * mirror,
			0.66
		)
		moustache:SetAttribute(OUT, Vector3.new(0, 0, -0.6))
	end
	-- The beard flows over his collar and parts in front of the chest like a curtain, so that his heart can look out
	place("Beard", SET, "MossBeard", CFrame.new(head + Vector3.new(0, -0.45, -0.95)), 1):SetAttribute(
		OUT,
		Vector3.new(0, 0, -0.5)
	)
	-- Toadstools on his knee and at his feet, where nobody has moved for years
	local spots: { Vector3 } = {
		Vector3.new(-1.0, 1.0, -1.3),
		Vector3.new(1.75, 0.62, -0.5),
	}
	for index, spot in spots do
		place("Mushroom", SET, "Toadstools", CFrame.new(spot) * CFrame.Angles(0, index * 2.2, 0), 1)
	end
	-- A hundred years of sitting still: moss on both shoulders, and a tree that took root behind his neck
	local torsoSize = Vector3.new(2, 2, 1)
	for _, joint in GolemShape.Joints do
		if joint.Part == "UpperTorso" then
			torsoSize = joint.Size
		end
	end
	local shoulders = chest + Vector3.new(0, torsoSize.Y / 2 + 0.35, 0)
	local function grow(name: string, set: string, kind: string, spot: Vector3, turn: CFrame, size: number)
		local part = place(name, set, kind, CFrame.new(shoulders + spot) * turn, size)
		part:SetAttribute(OUT, Vector3.new(0, 0.2, 0))
	end
	for _, side in { -1, 1 } do
		grow(
			"Garden",
			SET,
			"MossGarden",
			Vector3.new(side * 1.72, 0, -0.35),
			CFrame.Angles(0, side * 0.5 + 0.2, side * -0.04),
			0.72
		)
	end
	grow("Tree", "WorldNature", "Oak", Vector3.new(1.75, -0.04, 0.42), CFrame.Angles(0.05, 1.1, -0.08), 0.1)
	grow("Tree", "WorldNature", "Bush", Vector3.new(-1.85, -0.04, 0.5), CFrame.Angles(0, 0.7, 0), 0.17)
	-- And a cap of moss, a little askew
	grow("Garden", SET, "MossGarden", Vector3.new(0.1, 1.06, 0.05), CFrame.Angles(0, 2.6, 0.05), 0.6)
	if sculpted then
		comb()
	end

	model.PrimaryPart = torso
	model:SetAttribute("BodyScale", scale)
	model:SetAttribute("TownId", WorldConfig.OldMoss.TownId)
	model:SetAttribute("ChestDoor", GolemConfig.DoorOpen)
	model:SetAttribute("Lids", GolemConfig.SleepyLids)
	model.Parent = parent
	return model
end

return table.freeze(Moss)
