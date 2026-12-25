--!strict
-- Small scenes of Elderwood that tell of tiny people, of squirrels and of the giants who were here before.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local ElderTrees = require(World.Places.ElderTrees)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)

local rgb = Color3.fromRGB
local SET = "WorldElderwood"
local GLOW = { rgb(96, 236, 214), rgb(160, 246, 140), rgb(180, 206, 255) }

local ElderScenes = {}

local function turned(at: Vector3, dice: Kit.Dice): CFrame
	return CFrame.new(at) * CFrame.Angles(0, dice.Range(0, 7), 0)
end

-- The one tree a giant ever cut here. The axe is still in it; tiny people live inside and dance on the rings.
function ElderScenes.DanceStump(parent: Instance, at: Vector3, dice: Kit.Dice)
	local stump = Models.Place(parent, SET, "DanceStump", turned(at, dice), 1, { Shadow = true })
	ElderTrees.Light(stump, 50, 1)
	Kit.Drum(
		parent,
		at - Vector3.new(0, 6, 0),
		27,
		15,
		Color3.new(1, 1, 1),
		{ Name = "Stump", Collide = true, Transparency = 1 }
	)
end

-- What a squirrel family put aside for the winter: acorns as big as barrels, in a heap.
function ElderScenes.Hoard(parent: Instance, at: Vector3, dice: Kit.Dice)
	Models.Place(parent, SET, "Hoard", turned(at, dice), 1.1, { Shadow = true })
end

-- A ring of mushrooms that glow, wide enough for a golem to stand in.
function ElderScenes.GlowRing(parent: Instance, ground: (x: number, z: number) -> Vector3, at: Vector3, dice: Kit.Dice)
	local folder = Kit.Folder(parent, "GlowRing")
	local color = dice.Pick(GLOW)
	local turn = dice.Range(0, 7)
	local count = 7
	for index = 1, count do
		local angle = turn + index * math.pi * 2 / count
		local out = 27 + (index % 2) * 3
		local foot = ground(at.X + math.cos(angle) * out, at.Z + math.sin(angle) * out)
		if foot.Y < -3 then
			continue
		end
		local height = dice.Range(8, 12) + (index % 3) * 3.5
		local cap = Models.Place(folder, SET, "LitCap", turned(foot, dice), height / 40)
		local shine = cap:FindFirstChild("Glow") :: BasePart
		shine.Color = color
		if index % 3 == 0 then
			ElderTrees.Light(cap, 34, 0.7, color)
		end
	end
end

-- Where the tiny woodcutters work: they fell twigs, which is plenty.
function ElderScenes.TwigCamp(parent: Instance, base: CFrame)
	local camp = Models.Place(parent, SET, "TwigCamp", base, 1.15, { Shadow = true })
	ElderTrees.Light(camp, 26, 0.8, rgb(255, 190, 110))
end

return table.freeze(ElderScenes)
