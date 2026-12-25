--!strict
-- The trees of Elderwood, 90 to 240 studs tall, and what grows between their roots. All models (art/world/elderwood.py);
-- what has to be solid is a plain unseen part inside.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Parent.Kit)
local Models = require(ReplicatedStorage.Shared.Models)

local rgb = Color3.fromRGB

local ElderTrees = {}

local SET, NATURE = "WorldElderwood", "WorldNature"
local TALL = 130 -- of the three big models
local GLOW = rgb(255, 214, 128)
local WHITE = Color3.new(1, 1, 1)
-- Multiplied into the greens of the models, so that no two groves are quite the same
local LEAVES = { WHITE, rgb(255, 250, 214), rgb(228, 255, 226), rgb(255, 242, 200), rgb(240, 255, 240) }
local CAPS = { WHITE, rgb(255, 236, 176), rgb(255, 214, 236), rgb(255, 246, 214) }

-- An unseen solid beam inside a model
function ElderTrees.Solid(parent: Instance, from: Vector3, to: Vector3, radius: number, name: string?)
	local up = if math.abs((to - from).Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	local part = Kit.Box(
		parent,
		CFrame.lookAt((from + to) / 2, to, up) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new((to - from).Magnitude + radius * 0.6, radius * 2, radius * 2),
		WHITE,
		{ Name = name or "Trunk", Collide = true, Transparency = 1 }
	)
	part.Shape = Enum.PartType.Cylinder
end
local solid = ElderTrees.Solid

function ElderTrees.Light(part: BasePart, range: number, brightness: number, color: Color3?)
	local light = Instance.new("PointLight")
	light.Color = color or GLOW
	light.Range = range
	light.Brightness = brightness
	light.Parent = part
end

-- A frame at `foot`, turned any way
local function turned(foot: Vector3, dice: Kit.Dice): CFrame
	return CFrame.new(foot) * CFrame.Angles(0, dice.Range(0, 2 * math.pi), 0)
end

local function giant(
	parent: Instance,
	set: string,
	name: string,
	foot: Vector3,
	size: Vector3,
	thick: number,
	dice: Kit.Dice
)
	Models.Place(parent, set, name, turned(foot, dice), size, { Shadow = true, Tint = dice.Pick(LEAVES) })
	solid(parent, foot - Vector3.new(0, 6, 0), foot + Vector3.new(0, 60 * size.Y, 0), thick * size.X)
end

local function wide(height: number, dice: Kit.Dice): Vector3
	local scale = height / TALL
	return Vector3.new(scale * dice.Range(0.95, 1.12), scale, scale * dice.Range(0.95, 1.12))
end

-- Broad pads of leaves, one above the other, with sky between them.
function ElderTrees.Layered(parent: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	giant(parent, SET, "ElderLayered", foot, wide(height, dice), 7.8, dice)
end

-- A cloud of leaves on heavy arms; every third is the giant that other woods have too.
function ElderTrees.Round(parent: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	if dice.Range(0, 1) < 0.3 then
		giant(parent, NATURE, "Giant", foot, wide(height * 1.15, dice), 8, dice)
	else
		giant(parent, SET, "ElderRound", foot, wide(height, dice), 8.4, dice)
	end
end

-- Straight as a mast, with skirts of needles.
function ElderTrees.Spire(parent: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	giant(parent, SET, "ElderSpire", foot, wide(height, dice), 6.8, dice)
end

-- One that carries a house: drawn out, so that the deck is under its crown.
function ElderTrees.House(parent: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	giant(parent, SET, "ElderRound", foot, Vector3.new(1.15, height / 104, 1.15), 8.4, dice)
end

-- Half grown: still taller than most golems.
function ElderTrees.Young(parent: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	Models.Place(
		parent,
		SET,
		"ElderYoung",
		turned(foot, dice),
		height / 70,
		{ Shadow = true, Tint = dice.Pick(LEAVES) }
	)
end

-- The Elder, the mother tree: about 240 studs, burning orange, and roots that small golems walk under. Every player always
-- has it, so it is one model and few solids.
function ElderTrees.Elder(model: Instance, foot: Vector3)
	local function point(angle: number, out: number, y: number): Vector3
		return foot + Vector3.new(math.cos(angle) * out, y, math.sin(angle) * out)
	end
	local tree = Models.Place(model, SET, "Elder", CFrame.new(foot), 1, { Shadow = true })
	ElderTrees.Light(tree, 60, 1.4)
	solid(model, point(0, 0, -14), point(0.4, 3, 70), 17)
	solid(model, point(0.4, 3, 66), point(2.4, 6, 132), 13)
	for index = 1, 6 do
		local angle = index * math.pi / 3
		solid(model, point(angle, 10, 63), point(angle, 51, 44), 6)
		solid(model, point(angle, 50, 45), point(angle + 0.12, 78, -8), 5.4)
	end
end

function ElderTrees.Fern(parent: Instance, at: Vector3, height: number, dice: Kit.Dice)
	Models.Place(parent, NATURE, "Fern", turned(at, dice), height / 2.6, { Tint = dice.Pick(LEAVES) })
end

-- One big mushroom, or below 6 studs a little family of them.
function ElderTrees.Mushroom(parent: Instance, at: Vector3, height: number, pick: number, dice: Kit.Dice)
	local small = height < 6
	Models.Place(
		parent,
		NATURE,
		if small then "Mushrooms" else "BigMushroom",
		turned(at, dice) * CFrame.Angles(dice.Range(-0.1, 0.1), 0, 0),
		height / (if small then 2.4 else 12.5),
		{ Tint = CAPS[pick % #CAPS + 1], Shadow = not small }
	)
end

-- Too big for most golems to step over, so it counts as solid.
function ElderTrees.Boulder(parent: Instance, at: Vector3, size: number, dice: Kit.Dice)
	local frame = turned(at, dice)
	Models.Place(parent, NATURE, "BigRock", frame, size / 7.4, { Shadow = true })
	if size > 8 then
		Kit.Box(
			parent,
			frame * CFrame.new(0, size * 0.35, 0),
			Vector3.new(size * 1.3, size * 0.9, size * 0.9),
			WHITE,
			{ Name = "Rock", Collide = true, Transparency = 1 }
		)
	end
end

-- A trunk that fell long ago. Golems can walk along it.
function ElderTrees.Fallen(parent: Instance, from: Vector3, to: Vector3, radius: number, dice: Kit.Dice)
	local lift = Vector3.new(0, radius * 0.62, 0)
	local thick = radius / 8.5
	Models.Place(
		parent,
		SET,
		"Fallen",
		CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new((to - from).Magnitude / 100, thick, thick),
		{ Shadow = true, Tint = dice.Pick(LEAVES) }
	)
	solid(parent, from + lift, to + lift * 0.8, radius)
end

return table.freeze(ElderTrees)
