--!strict
-- Old Moss: a giant of stone who sat down long ago and let a town grow on him.
-- Built in body units with the standard R15 torso and head, so the town renderer treats him like any other body.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Palette = require(script.Parent.Palette)
local Config = ReplicatedStorage.Shared.Config
local TownConfig = require(Config.TownConfig)
local WorldConfig = require(Config.WorldConfig)

local TIER = 4
local STONE = Color3.fromRGB(162, 164, 150)
local STONE_DARK = Color3.fromRGB(132, 136, 126)

local Moss = { Tier = TIER, Scale = TownConfig.Tiers[TIER].Scale }

function Moss.Build(parent: Instance): Model
	local scale = Moss.Scale
	local model = Instance.new("Model")
	model.Name = WorldConfig.OldMoss.Name
	local at = WorldConfig.OldMoss.Position
	-- He looks at the place where new giants wake up.
	local base = CFrame.lookAt(at, Vector3.new(0, at.Y, 0))
	local dice = Kit.Dice(11)

	local function box(name: string, offset: CFrame, size: Vector3, color: Color3, props: Kit.Props?): Part
		local given = table.clone(props or {}) :: any
		given.Name = name
		return Kit.Box(model, base * CFrame.new(offset.Position * scale) * offset.Rotation, size * scale, color, given)
	end
	local rock: Kit.Props = { Material = Enum.Material.Slate, Collide = true, Shadow = true }
	local fuzz: Kit.Props = { Material = Enum.Material.Grass }
	local glow: Kit.Props = { Material = Enum.Material.Neon }

	-- The boulder he sits on
	box("Seat", CFrame.new(0, 0.12, 0.35) * CFrame.Angles(0, 0.06, 0), Vector3.new(3.4, 0.6, 2.7), Palette.Rock, rock)
	box("Seat", CFrame.new(0.1, 0, 0.3) * CFrame.Angles(0, 0.7, 0), Vector3.new(3, 0.4, 3), Palette.RuinDark, rock)

	box("LowerTorso", CFrame.new(0, 0.65, 0), Vector3.new(1.9, 0.6, 1.1), STONE_DARK, rock)
	local torso = box("UpperTorso", CFrame.new(0, 1.7, 0), Vector3.new(2, 1.6, 1), STONE, rock)
	box("Head", CFrame.new(0, 3.12, 0), Vector3.new(1.2, 1.2, 1.2), STONE, rock)
	box("Neck", CFrame.new(0, 2.5, 0), Vector3.new(0.9, 0.2, 0.8), STONE_DARK, rock)

	for _, side in { -1, 1 } do
		-- Legs bent over the edge, hands resting on the knees
		box(
			"Thigh",
			CFrame.new(side * 0.6, 0.72, -1.15) * CFrame.Angles(0.06, side * -0.08, 0),
			Vector3.new(0.92, 0.82, 1.9),
			STONE_DARK,
			rock
		)
		box("Shin", CFrame.new(side * 0.68, 0.3, -1.92), Vector3.new(0.86, 1, 0.8), STONE, rock)
		box("Foot", CFrame.new(side * 0.72, 0.14, -2.3), Vector3.new(0.96, 0.42, 1.2), STONE_DARK, rock)
		box(
			"UpperArm",
			CFrame.new(side * 1.42, 1.86, -0.12) * CFrame.Angles(0.25, 0, side * 0.08),
			Vector3.new(0.8, 1.1, 0.85),
			STONE_DARK,
			rock
		)
		box(
			"Forearm",
			CFrame.new(side * 1.2, 1.28, -0.86) * CFrame.Angles(-0.22, side * 0.3, 0),
			Vector3.new(0.7, 0.62, 1.5),
			STONE,
			rock
		)
		box("Hand", CFrame.new(side * 0.95, 1.22, -1.68), Vector3.new(0.74, 0.3, 0.7), STONE_DARK, rock)
		-- Moss where rain collects
		box("Moss", CFrame.new(side * 0.68, 1.2, -1.98), Vector3.new(0.7, 0.16, 0.5), Palette.Moss, fuzz)
		box(
			"Moss",
			CFrame.new(side * 1.24, 1.62, -0.72) * CFrame.Angles(-0.22, side * 0.3, 0),
			Vector3.new(0.6, 0.12, 0.7),
			Palette.Moss,
			fuzz
		)
		box("Moss", CFrame.new(side * 0.72, 0.37, -2.6), Vector3.new(0.8, 0.12, 0.5), Palette.Moss, fuzz)
		-- A sleepy, friendly face
		box("Eye", CFrame.new(side * 0.27, 3.2, -0.6), Vector3.new(0.17, 0.2, 0.06), Palette.Glow, glow)
		box("Eyelid", CFrame.new(side * 0.27, 3.31, -0.63), Vector3.new(0.26, 0.1, 0.1), STONE_DARK, fuzz)
		box(
			"Brow",
			CFrame.new(side * 0.29, 3.46, -0.66) * CFrame.Angles(0, 0, side * -0.18),
			Vector3.new(0.42, 0.13, 0.18),
			Palette.Moss,
			fuzz
		)
		box(
			"Smile",
			CFrame.new(side * 0.17, 2.87, -0.61) * CFrame.Angles(0, 0, side * 0.35),
			Vector3.new(0.2, 0.05, 0.05),
			Color3.fromRGB(84, 84, 78)
		)
		box("Ear", CFrame.new(side * 0.64, 3.1, 0.05), Vector3.new(0.16, 0.34, 0.3), STONE_DARK, rock)
	end
	box(
		"Nose",
		CFrame.new(0, 3.06, -0.68),
		Vector3.new(0.26, 0.24, 0.22),
		STONE_DARK,
		{ Material = Enum.Material.Slate }
	)
	-- Beard: strands of moss hanging from the chin
	for strand = -2, 2 do
		local length = 0.62 - math.abs(strand) * 0.12 + dice.Range(-0.04, 0.04)
		box(
			"Beard",
			CFrame.new(strand * 0.2, 2.74 - length / 2, -0.6 - (2 - math.abs(strand)) * 0.03),
			Vector3.new(0.19, length, 0.16),
			Kit.Shade(Palette.Moss, dice.Range(-0.12, 0.12)),
			fuzz
		)
	end
	-- A stone in his chest that glows: his town's oldest lantern
	box(
		"Heart",
		CFrame.new(0.42, 1.95, -0.5) * CFrame.Angles(0, 0, 0.78),
		Vector3.new(0.2, 0.2, 0.08),
		Palette.Glow,
		glow
	)

	model.PrimaryPart = torso
	model:SetAttribute("BodyScale", scale)
	model:SetAttribute("TownId", WorldConfig.OldMoss.TownId)
	model.Parent = parent
	return model
end

return table.freeze(Moss)
