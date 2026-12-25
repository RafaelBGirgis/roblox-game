--!strict
-- Small scenes of the Weeping Fen: a giant's umbrella with a market under it, the trail of the giant who lost his boot,
-- pools that glow, and what the tiny people do with rain, herbs and clay. Models of art/world/fen.py.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local FenPlants = require(script.Parent.FenPlants)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local rgb = Color3.fromRGB

local SET = "WorldFen"
local WATER, POOL = rgb(64, 204, 214), rgb(96, 236, 220)
local CLOTHS = { rgb(255, 104, 88), rgb(84, 190, 255), rgb(255, 206, 72), rgb(186, 132, 255), rgb(72, 214, 176) }

local FenScenes = {}

local function around(angle: number, out: number, up: number): Vector3
	return Vector3.new(math.cos(angle) * out, up, math.sin(angle) * out)
end

-- A bright umbrella of the tiny people, 11 across and 10 tall at scale 1; `index` picks its colour
function FenScenes.Parasol(parent: Instance, frame: CFrame, scale: number, index: number)
	Models.Place(parent, SET, "Parasol", frame, scale, { Shadow = true, Tint = CLOTHS[1 + index % #CLOTHS] })
end

-- Somebody's umbrella, stuck in the mud a long time ago and still open: about 70 studs tall and 80 across.
-- The tiny people hold their market under it, because it is the one dry place in the fen.
function FenScenes.Umbrella(parent: Instance, foot: Vector3, turn: number)
	local frame = CFrame.new(foot) * CFrame.Angles(0, turn, 0) * CFrame.Angles(0, 0, -0.24)
	Models.Place(parent, SET, "Umbrella", frame, 1, { Shadow = true, Name = "Canopy" })
	FenPlants.Solid(parent, frame * Vector3.new(0, -6, 0), frame * Vector3.new(0, 62, 0), 2.6)
	for index = 1, 3 do
		local stall = CFrame.new(foot + around(turn + 1.2 + index * 1.5, 15, 0)) * CFrame.Angles(0, -index * 1.5, 0)
		Models.Place(parent, "WorldHomeFolk", "Stall", stall, 1.2, { Tint = Kit.Shade(CLOTHS[index], 0.65) })
		FenScenes.Parasol(parent, stall * CFrame.new(6.5, 0, 2) * CFrame.Angles(0.08, 0, -0.1), 0.8, index)
	end
end

-- One step of the giant who lost his boot: toes to the front, full of rain
function FenScenes.Footprint(parent: Instance, base: CFrame, left: boolean)
	local frame = base * CFrame.Angles(0, if left then 0.14 else -0.14, 0)
	Models.Place(parent, "WorldHome", "Footprint", frame, 1.45)
	Kit.Disc(parent, frame * CFrame.new(0, -0.55, 6), 6, 1, WATER, {
		Name = "Puddle",
		Material = Enum.Material.Glass,
		Transparency = 0.2,
	})
end

-- A toy boat for a footprint that somebody sails on
function FenScenes.Boat(parent: Instance, frame: CFrame, scale: number?)
	Models.Place(parent, "WorldMarks", "Boat", frame, scale or 0.8)
end

-- A pool that shines, with bulb flowers at its edge. Only on level ground.
function FenScenes.GlowPool(parent: Instance, at: Vector3, size: number, dice: Kit.Dice)
	local frame = CFrame.new(at) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0)
	Models.Place(parent, SET, "PoolRim", frame, size / 10)
	local pool = Models.Place(parent, SET, "GlowBulbs", frame, size / 10)
	local glow = Instance.new("PointLight")
	glow.Color = POOL
	glow.Range = 34
	glow.Brightness = 1.2
	glow.Parent = pool
end

-- Where clay becomes pots: a kiln like a beehive, a fire before its mouth, and the week's work drying in rows
function FenScenes.ClayYard(parent: Instance, base: CFrame)
	Models.Place(parent, SET, "Kiln", base, 0.7, { Shadow = true })
	Models.Place(parent, "WorldHomeFolk", "Fire", base * CFrame.new(0, 0, -9), 0.8)
	Models.Place(parent, SET, "Pots", base * CFrame.new(12, 0, 0), 1.1)
	FenScenes.Parasol(parent, base * CFrame.new(16, 0, -5) * CFrame.Angles(0, 0, -0.1), 1, 1)
end

-- Herbs hung up to dry on a line (under a little roof, it is the fen), and a basket
function FenScenes.HerbRack(parent: Instance, base: CFrame)
	Models.Place(parent, SET, "HerbRack", base, 1, { Shadow = true })
end

-- A big leaf on three legs that pours the rain into a barrel
function FenScenes.RainCatcher(parent: Instance, foot: Vector3, size: number, turn: number)
	Models.Place(parent, SET, "RainCatcher", CFrame.new(foot) * CFrame.Angles(0, turn, 0), size, { Shadow = true })
end

return table.freeze(FenScenes)
