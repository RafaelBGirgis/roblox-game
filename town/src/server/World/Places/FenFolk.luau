--!strict
-- What the tiny people built in the Weeping Fen: houses on stilts with rope walkways, lanterns, and the Drowned Mill.
-- Models of art/world/fen.py.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local FenPlants = require(script.Parent.FenPlants)
local FenScenes = require(script.Parent.FenScenes)
local Kit = require(World.Kit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local rgb = Color3.fromRGB

local SET = "WorldFen"
local ROOFS = { rgb(255, 255, 255), rgb(255, 232, 214), rgb(232, 255, 236), rgb(255, 246, 210) }
local WATER, GLOW = rgb(64, 204, 214), rgb(255, 214, 120)
local UNSEEN: Kit.Props = { Collide = true, Transparency = 1 }
local SURFACE = WorldConfig.WaterLevel

local FenFolk = {}

local function light(part: BasePart, range: number)
	local glow = Instance.new("PointLight")
	glow.Color = GLOW
	glow.Range = range
	glow.Brightness = 1.4
	glow.Parent = part
end

-- A crooked post with a glowing lantern
function FenFolk.Lantern(parent: Instance, foot: Vector3, height: number, dice: Kit.Dice, shines: boolean?)
	local frame = CFrame.new(foot) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0)
	local lamp = Models.Place(parent, SET, "Lantern", frame, height / 12)
	if shines then
		light(lamp, 40)
	end
end

-- Returns the height of its platform. Every second house has an umbrella on its deck.
local function house(parent: Instance, spot: { number }, index: number, dice: Kit.Dice): number
	local x, z, size = spot[1], spot[2], spot[3]
	local floor = math.max(Land.HeightAt(x, z), SURFACE) + dice.Range(2.6, 5) * size ^ 0.5
	local frame = CFrame.new(x, floor, z) * CFrame.Angles(0, dice.Range(0, math.pi * 2), dice.Range(-0.05, 0.05))
	Models.Place(parent, SET, "StiltHouse", frame, size, { Shadow = true, Tint = dice.Pick(ROOFS) })
	if index % 2 == 0 then
		local corner = frame * CFrame.new(2.9 * size, 0, 2.4 * size) * CFrame.Angles(0.1, 0, -0.14)
		FenScenes.Parasol(parent, corner, 0.55 * size, index + math.floor(x))
	end
	return floor
end

-- Planks that sag, with a post and a rope
local function walkway(parent: Instance, from: Vector3, to: Vector3)
	local long = (to - from).Magnitude
	Models.Place(parent, SET, "Walkway", CFrame.lookAt((from + to) / 2, to), Vector3.new(1.2, 1, long / 12))
end

-- Houses in a crooked line from one to the next. Each spot is { X, Z, size }.
function FenFolk.StiltVillage(parent: Instance, spots: { { number } }, dice: Kit.Dice)
	local last: Vector3? = nil
	for index, spot in spots do
		local size = spot[3]
		local floor = Vector3.new(spot[1], house(parent, spot, index, dice), spot[2])
		if last then
			local way = (Vector3.new(floor.X - last.X, 0, floor.Z - last.Z)).Unit
			walkway(parent, last + way * 3.4, floor - way * 3 * size)
		end
		last = floor
		if index % 2 == 1 then
			FenFolk.Lantern(parent, floor + Vector3.new(2.6 * size, 0, 2.2 * size), 6 * size, dice, index == 3)
		end
	end
end

-- It sank to one side, together with the ground it stood on. 45 studs from the pool to the chimney. When its wheel stopped
-- the tiny people made that their fair: baskets to ride in, lanterns, flags and a raft where one pays.
function FenFolk.DrownedMill(folder: Instance, base: CFrame, dice: Kit.Dice)
	local at = base.Position
	local glass: Kit.Props = { Name = "Puddle", Material = Enum.Material.Glass, Transparency = 0.2 }
	for index, pool in { { 0, 0, 31 }, { 19, 12, 20 }, { -21, 9, 19 }, { 8, -20, 19 } } do
		local spot = base * CFrame.new(pool[1], 0, pool[2])
		Kit.Drum(folder, spot.Position + Vector3.new(0, -1 + index * 0.02, 0), pool[3], 1.6, WATER, glass)
	end
	local mill = base * CFrame.new(5, -5, 3) * CFrame.Angles(0, 0.45, 0) * CFrame.Angles(-0.06, 0, -0.19)
	light(Models.Place(folder, SET, "Mill", mill, 1, { Shadow = true }), 50)
	Kit.Box(folder, mill * CFrame.new(0, 8, 0), Vector3.new(21, 18, 18), WATER, UNSEEN)
	Kit.Box(folder, mill * CFrame.new(0, 23.7, 0), Vector3.new(21.6, 14, 18.6), WATER, UNSEEN)
	Kit.Box(folder, mill * CFrame.new(5, 41, 5), Vector3.new(4, 12, 4), WATER, UNSEEN)
	Models.Place(folder, SET, "FairWheel", mill * CFrame.new(-14.5, 14.5, 0), 1, { Shadow = true })
	Models.Place(folder, SET, "Raft", base * CFrame.new(-21, 0.4, -19) * CFrame.Angles(0, 0.5, 0), 1)
	FenScenes.Parasol(folder, base * CFrame.new(-26, 1.4, -21) * CFrame.Angles(0, 0, 0.1), 0.8, 3)
	FenScenes.Boat(folder, base * CFrame.new(20, 0.5, -16) * CFrame.Angles(0, 1.2, 0), 1.2)
	FenPlants.Log(folder, base * CFrame.new(-8, 0.4, -27) * CFrame.Angles(0, 0.5, 0), 11, dice)
	for _, spot in { { -30, -8 }, { 30, 14 }, { 2, -34 } } do
		FenPlants.Reeds(folder, (base * CFrame.new(spot[1], 0, spot[2])).Position, at.Y + 0.5, dice, 14)
	end
	FenPlants.Lilies(folder, (base * CFrame.new(-18, 0, -8)).Position, at.Y + 0.6, 3, dice)
	FenPlants.Lilies(folder, (base * CFrame.new(12, 0, -28)).Position, at.Y + 0.6, 3, dice)
	-- Willows and moss have closed in around it
	for _, spot in { { 31, 29, 46 }, { 46, 6, 34 }, { -36, -32, 40 } } do
		local foot = base * Vector3.new(spot[1], 0, spot[2])
		FenPlants.Willow(folder, Vector3.new(foot.X, Land.HeightAt(foot.X, foot.Z) - 0.5, foot.Z), spot[3], dice)
	end
	for _, spot in { { -40, 20, 11 }, { 14, 40, 8 }, { 40, -22, 10 } } do
		local foot = base * Vector3.new(spot[1], 0, spot[2])
		FenPlants.Humps(folder, function(x: number, z: number): Vector3
			return Vector3.new(x, Land.HeightAt(x, z), z)
		end, foot.X, foot.Z, spot[3], dice)
	end
end

return table.freeze(FenFolk)
