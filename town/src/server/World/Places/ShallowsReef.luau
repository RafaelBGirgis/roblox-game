--!strict
-- What grows and lies about in the Coral Shallows: corals, sea-grass, shells, starfish, palms, arches of stone and of coral.
-- Everything is a model of art/world/shallows.py or nature.py; what stops a golem is a plain invisible part beside it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local rgb = Color3.fromRGB

local SET = "WorldShallows"
local CORAL = {
	rgb(255, 122, 138),
	rgb(255, 164, 84),
	rgb(255, 214, 96),
	rgb(246, 124, 206),
	rgb(182, 138, 250),
	rgb(84, 220, 210),
	rgb(255, 156, 186),
}
local SHAPES = { "CoralAntler", "CoralDome", "CoralPipes", "CoralTable" }
local SHELL = { rgb(255, 224, 212), rgb(255, 200, 192), rgb(255, 242, 218), rgb(228, 206, 250) }
local SOLID: Kit.Props = { Transparency = 1, Collide = true }

local ShallowsReef = {}

-- A round invisible beam that a golem walks into
local function solid(parent: Instance, from: Vector3, to: Vector3, radius: number)
	local part = Kit.Box(
		parent,
		CFrame.lookAt((from + to) / 2, to, if math.abs((to - from).Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis)
			* CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new((to - from).Magnitude, radius * 2, radius * 2),
		CORAL[1],
		SOLID
	)
	part.Shape = Enum.PartType.Cylinder
end

-- A coral of one of the four shapes, about `size` high
function ShallowsReef.Coral(parent: Instance, foot: Vector3, size: number, kind: number, dice: Kit.Dice)
	Models.Place(
		parent,
		SET,
		SHAPES[(kind - 1) % #SHAPES + 1],
		CFrame.new(foot) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0),
		size / 10,
		{ Tint = dice.Pick(CORAL), Shadow = size > 12, Name = "Coral" }
	)
end

-- A coral that stands on the bed at `foot` and reaches `above` studs over the water; `wide` is its scale across
function ShallowsReef.Reaching(
	parent: Instance,
	shape: string,
	foot: Vector3,
	surface: number,
	above: number,
	wide: number,
	turn: number,
	tint: Color3
): BasePart
	local high = math.clamp((surface + above - foot.Y) / 9.6, wide * 0.75, wide * 1.9)
	return Models.Place(
		parent,
		SET,
		shape,
		CFrame.new(foot) * CFrame.Angles(0, turn, 0),
		Vector3.new(wide, high, wide),
		{ Tint = tint, Shadow = true, Name = "Coral" }
	)
end

-- Blades that wave, `tall` high
function ShallowsReef.SeaGrass(parent: Instance, foot: Vector3, tall: number, dice: Kit.Dice)
	Models.Place(
		parent,
		SET,
		"Seagrass",
		CFrame.new(foot) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0),
		Vector3.new(math.max(1, tall / 13), tall / 10, math.max(1, tall / 13)),
		{ Name = "Leaves" }
	)
end

-- A palm that leans towards `lean`
function ShallowsReef.Palm(parent: Instance, foot: Vector3, height: number, lean: Vector3, dice: Kit.Dice)
	local out = Vector3.new(lean.X, 0, lean.Z).Unit
	Models.Place(
		parent,
		"WorldNature",
		"Palm",
		CFrame.fromMatrix(foot - Vector3.yAxis * 0.4, out, Vector3.yAxis),
		Vector3.new(1, dice.Range(0.94, 1.1), 1) * height / 18,
		{ Shadow = true, Name = "Palm" }
	)
end

-- A shell somewhere on the beach, half in the sand
function ShallowsReef.Shell(parent: Instance, frame: CFrame, size: number, dice: Kit.Dice)
	Models.Place(
		parent,
		SET,
		if dice.Range(0, 1) < 0.5 then "Whelk" else "Scallop",
		frame,
		size / 10,
		{ Tint = dice.Pick(SHELL), Shadow = true, Name = "Shell" }
	)
end

function ShallowsReef.Starfish(parent: Instance, frame: CFrame, size: number, dice: Kit.Dice)
	Models.Place(parent, SET, "Starfish", frame, size, { Tint = dice.Pick(CORAL), Name = "Starfish" })
end

-- A gate of pale stone, `wide` across. One model and the six stones that stop a golem.
function ShallowsReef.StoneArch(parent: Instance, foot: Vector3, wide: number, height: number, turn: number)
	local frame = CFrame.new(foot) * CFrame.Angles(0, turn, 0)
	local size = Vector3.new(wide / 44, height / 52, (wide / 44 + height / 52) / 2)
	Models.Place(parent, SET, "StoneArch", frame, size, { Shadow = true })
	local thick = wide * 0.28
	for _, side in { -1, 1 } do
		Kit.Box(
			parent,
			frame * CFrame.new(side * wide * 0.5, height * 0.2, 0) * CFrame.Angles(0, side * 0.3, side * 0.1),
			Vector3.new(thick * 1.15, height * 0.62, thick * 1.3),
			CORAL[1],
			SOLID
		)
		Kit.Box(
			parent,
			frame * CFrame.new(side * wide * 0.44, height * 0.62, 0) * CFrame.Angles(0, side * -0.2, side * 0.28),
			Vector3.new(thick, height * 0.42, thick * 1.1),
			CORAL[1],
			SOLID
		)
	end
	for _, side in { -1, 1 } do
		Kit.Box(
			parent,
			frame * CFrame.new(side * wide * 0.2, height * 0.88, 0) * CFrame.Angles(0, 0, side * -0.14),
			Vector3.new(wide * 0.6, height * 0.2, wide * 0.36),
			CORAL[1],
			SOLID
		)
	end
end

-- The Coral Gate: two old corals that grew into each other, about 120 studs over the water. Always loaded.
function ShallowsReef.CoralGate(parent: Instance, foot: Vector3, turn: number)
	local frame = CFrame.new(foot) * CFrame.Angles(0, turn, 0)
	Models.Place(parent, SET, "CoralGate", frame, 1, { Shadow = true })
	local line = {
		{ -50, -6, 13 },
		{ -55, 34, 11.5 },
		{ -42, 74, 10 },
		{ -16, 102, 9 },
		{ 16, 106, 9 },
		{ 42, 80, 10.5 },
		{ 52, 38, 12 },
		{ 46, -6, 13.5 },
	}
	for index = 1, #line - 1 do
		local a, b = line[index], line[index + 1]
		solid(parent, frame * Vector3.new(a[1], a[2], 0), frame * Vector3.new(b[1], b[2], 0), (a[3] + b[3]) / 2)
	end
end

return table.freeze(ShallowsReef)
