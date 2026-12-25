--!strict
-- Old Moss: a golem who sat down long ago and let a town grow on him.
-- An R15 body in body units, held in a sitting pose by anchored, invisible parts that one can stand on, and dressed by
-- Shared/Golem like every other golem. What makes him Old Moss is added here: beard, brows, mushrooms, half-shut eyes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)
local Shared = ReplicatedStorage.Shared
local Golem = require(Shared.Golem)
local GolemConfig = require(Shared.Config.GolemConfig)
local GolemShape = require(Shared.Config.GolemShape)
local WorldConfig = require(Shared.Config.WorldConfig)

local TIER = 4
local ROOT_HEIGHT = 1.95 -- body units from the ground to the middle of the root: hips on a boulder, feet on the grass
local STEM = Color3.fromRGB(236, 224, 204)
local CAP = Color3.fromRGB(214, 92, 70)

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
	local dice = Kit.Dice(11)

	local function box(name: string, frame: CFrame, size: Vector3, color: Color3, props: Kit.Props): Part
		local given = table.clone(props) :: any
		given.Name = name
		return Kit.Box(model, base * (frame.Rotation + frame.Position * scale), size * scale, color, given)
	end
	local rock: Kit.Props = { Material = Enum.Material.Slate, Collide = true, Shadow = true }
	local fuzz: Kit.Props = { Material = Enum.Material.Grass }

	-- The boulder he sits on
	box("Seat", CFrame.new(0, 0.3, 0.4) * CFrame.Angles(0, 0.06, 0), Vector3.new(3.7, 0.72, 2.5), Palette.Rock, rock)
	box(
		"Seat",
		CFrame.new(0.1, 0.1, 0.35) * CFrame.Angles(0, 0.7, 0),
		Vector3.new(3.2, 0.5, 3.2),
		Palette.RuinDark,
		rock
	)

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
	-- His brows and beard hang in front of the sculpted face and chest, which stand further out
	local hair: { [BasePart]: number } = {}
	local function comb()
		for part, out in hair do
			if part.Name == "Moss" then
				part:Destroy() -- the sculpted brows have moss of their own
				continue
			end
			part.CFrame += base:VectorToWorldSpace(Vector3.new(0, 0, -out * scale))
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
		local brow = box(
			"Moss",
			CFrame.new(head + Vector3.new(side * 0.33, 0.4, -0.68)) * CFrame.Angles(0, 0, side * -0.26),
			Vector3.new(0.62, 0.22, 0.3),
			Kit.Shade(Palette.Moss, 0.12),
			fuzz
		)
		hair[brow] = 0.47
		-- Moustache, off to both sides of the smile
		local moustache = box(
			"Beard",
			CFrame.new(head + Vector3.new(side * 0.22, -0.23, -0.74)) * CFrame.Angles(0, 0, side * -0.3),
			Vector3.new(0.4, 0.13, 0.16),
			Kit.Shade(Palette.Moss, 0.06),
			fuzz
		)
		hair[moustache] = 0.38
	end
	-- The beard flows over his collar and parts in front of the chest like a curtain, so that his heart can look out
	local collar = box(
		"Beard",
		CFrame.new(chest + Vector3.new(0, 1.01, -0.96)) * CFrame.Angles(-0.1, 0, 0),
		Vector3.new(1.24, 0.14, 0.62),
		Palette.Moss,
		fuzz
	)
	hair[collar] = 0.12
	for strand = -4, 4 do
		local far = math.abs(strand) / 4
		local length = 0.2 + far * 0.5 + dice.Range(-0.04, 0.06)
		box(
			"Beard",
			CFrame.new(chest + Vector3.new(strand * 0.2, 1.02 - length / 2, -1.29 + far * 0.03))
				* CFrame.Angles(0, 0, strand * 0.02),
			Vector3.new(0.21, length, 0.15),
			Kit.Shade(Palette.Moss, dice.Range(-0.14, 0.1)),
			fuzz
		)
	end
	if sculpted then
		comb()
	end
	-- Mushrooms on his knee and at his feet, where nobody has moved for years
	local spots: { Vector3 } = {
		Vector3.new(-1.0, 1.0, -1.3),
		Vector3.new(-0.84, 0.98, -1.42),
		Vector3.new(1.75, 0.62, -0.5),
		Vector3.new(1.95, 0.62, -0.3),
	}
	for index, spot in spots do
		local size = scale * (if index % 2 == 1 then 0.2 else 0.13)
		local foot = base * (spot * scale)
		Kit.Drum(model, foot, size * 0.3, size, STEM, { Name = "Mushroom" })
		Kit.Drum(model, foot + Vector3.new(0, size, 0), size * 0.85, size * 0.3, CAP, { Name = "Mushroom" })
		Kit.Drum(model, foot + Vector3.new(0, size * 1.3, 0), size * 0.5, size * 0.22, CAP, { Name = "Mushroom" })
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
