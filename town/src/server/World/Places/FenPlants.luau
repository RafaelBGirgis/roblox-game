--!strict
-- What grows in the Weeping Fen: willows whose leaves hang to the water, toadstools, reeds, lilies, humps of moss, logs, mist.
-- The models are of art/world/fen.py and nature.py; nothing here is built of parts but water and what must be solid.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local rgb = Color3.fromRGB

local SET, NATURE = "WorldFen", "WorldNature"
local LEAVES = { rgb(255, 255, 255), rgb(226, 255, 246), rgb(255, 252, 214), rgb(236, 255, 226) }
local CAPS = { rgb(255, 255, 255), rgb(255, 238, 190), rgb(214, 240, 255), rgb(240, 222, 255) }
local WATER = rgb(64, 204, 214)
local UPRIGHT = 40 -- studs: willows from here on stand upright, smaller ones lean

local FenPlants = {}

local function turned(foot: Vector3, turn: number): CFrame
	return CFrame.new(foot) * CFrame.Angles(0, turn, 0)
end

local function height(set: string, name: string): number
	return Models.Data(set, name).Size.Y
end

-- An unseen solid log from one point to another, where a model must not be walked through
function FenPlants.Solid(parent: Instance, from: Vector3, to: Vector3, radius: number)
	local upright = math.abs((to - from).Unit.Y) > 0.99
	local part = Kit.Box(
		parent,
		CFrame.lookAt((from + to) / 2, to, if upright then Vector3.xAxis else Vector3.yAxis)
			* CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new((to - from).Magnitude, radius * 2, radius * 2),
		WATER,
		{ Name = "Trunk", Collide = true, Transparency = 1 }
	)
	part.Shape = Enum.PartType.Cylinder
end

function FenPlants.Willow(parent: Instance, foot: Vector3, tall: number, dice: Kit.Dice)
	local name = if tall >= UPRIGHT or dice.Range(0, 1) < 0.25 then "WillowTall" else "WillowBent"
	local frame = turned(foot, dice.Range(0, math.pi * 2))
	Models.Place(parent, SET, name, frame, tall / 40, { Shadow = true, Tint = dice.Pick(LEAVES) })
end

-- The Weeping Mother, about 120 studs: the thing in the fen that can be seen from everywhere. People live in her.
function FenPlants.Mother(parent: Instance, foot: Vector3)
	local mother = Models.Place(parent, SET, "Mother", CFrame.new(foot), 1, { Shadow = true })
	local glow = Instance.new("PointLight")
	glow.Color = rgb(255, 214, 120)
	glow.Range = 60
	glow.Brightness = 1.2
	glow.Parent = mother
	local spine = {
		Vector3.new(0, -5, 0),
		Vector3.new(7, 24, 3),
		Vector3.new(-3, 50, -2),
		Vector3.new(-20, 72, 4),
		Vector3.new(-14, 96, 2),
	}
	for index = 1, 4 do
		FenPlants.Solid(parent, foot + spine[index], foot + spine[index + 1], 11.5 - index * 1.8)
	end
end

function FenPlants.Toadstool(parent: Instance, foot: Vector3, tall: number, dice: Kit.Dice)
	local name = if tall > 9 then "BigMushroom" else "Mushrooms"
	local frame = turned(foot, dice.Range(0, math.pi * 2))
	Models.Place(parent, NATURE, name, frame, tall / height(NATURE, name), {
		Shadow = tall > 16,
		Tint = dice.Pick(CAPS),
	})
end

-- A bed of reeds. `foot` may be under water; `surface` is where they come out, `size` how tall they stand above it.
function FenPlants.Reeds(parent: Instance, foot: Vector3, surface: number, dice: Kit.Dice, size: number?)
	local tall = size or dice.Range(8, 12)
	local low = math.max(math.min(foot.Y, surface), surface - 2.5) - 0.3
	local frame = turned(Vector3.new(foot.X, low, foot.Z), dice.Range(0, math.pi * 2))
	Models.Place(parent, NATURE, "Reeds", frame, (tall + surface - low) / height(NATURE, "Reeds"))
end

-- Mossy humps that lie together like sleeping animals, a big one and a small one
function FenPlants.Humps(
	parent: Instance,
	at: (x: number, z: number) -> Vector3,
	x: number,
	z: number,
	size: number,
	dice: Kit.Dice
)
	local turn = dice.Range(0, math.pi * 2)
	local small = size * dice.Range(0.45, 0.65)
	local beside = at(x + math.cos(turn) * size * 1.25, z + math.sin(turn) * size * 1.25)
	Models.Place(parent, SET, "Hump", turned(at(x, z) - Vector3.yAxis * 0.6, turn), size * 0.24, { Shadow = true })
	Models.Place(parent, SET, "Hump", turned(beside - Vector3.yAxis * 0.5, turn * 2), small * 0.24)
end

-- Mist that lies low over the wet ground
function FenPlants.Mist(parent: Instance, at: Vector3, radius: number, turn: number)
	Models.Place(parent, SET, "Mist", turned(at, turn), radius / 40, { Name = "Mist", Transparency = 0.76 })
end

-- Pads with flowers on them; each model has three pads
function FenPlants.Lilies(parent: Instance, at: Vector3, surface: number, count: number, dice: Kit.Dice)
	local turn = dice.Range(0, math.pi * 2)
	for index = 1, math.ceil(count / 3) do
		local out = (index - 1) * 11
		local spot = Vector3.new(at.X + math.cos(turn) * out, surface - 0.1, at.Z + math.sin(turn) * out)
		Models.Place(parent, NATURE, "Lily", turned(spot, turn + index), dice.Range(2, 3))
	end
end

-- Clear water in a rim of wet stones
function FenPlants.Puddle(parent: Instance, at: Vector3, size: number, dice: Kit.Dice)
	Models.Place(parent, SET, "PoolRim", turned(at, dice.Range(0, math.pi * 2)), size / 10)
	Kit.Drum(parent, at - Vector3.new(0, 0.9, 0), size, 1.15, WATER, {
		Name = "Puddle",
		Material = Enum.Material.Glass,
		Transparency = 0.2,
	})
end

function FenPlants.Log(parent: Instance, frame: CFrame, long: number, dice: Kit.Dice)
	local lying = frame * CFrame.new(0, -0.6, 0) * CFrame.Angles(0, 0, dice.Range(-0.05, 0.05))
	Models.Place(parent, NATURE, "Log", lying, long / Models.Data(NATURE, "Log").Size.X, { Shadow = true })
end

return table.freeze(FenPlants)
