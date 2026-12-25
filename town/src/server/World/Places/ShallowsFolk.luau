--!strict
-- What was built on the beaches of the Coral Shallows: fishing villages, sandcastles by golems, and the Shell Throne.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Kit = require(World.Kit)
local Ruins = require(World.Ruins)
local Models = require(ReplicatedStorage.Shared.Models)
local Land = require(ReplicatedStorage.Shared.World.Land)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local rgb = Color3.fromRGB

local SET = "WorldShallows"
local TINT = rgb(255, 255, 255)
local TOWERS = { { 0, 0.12, 1 }, { -0.58, -0.4, 0.56 }, { 0.6, -0.36, 0.62 } } -- where, and how high
local WALLS = { { -0.02, -0.42, 1.0, 0.05 }, { -0.34, -0.08, 0.6, 1.05 }, { 0.36, -0.06, 0.6, -1.0 } }
local SOLID: Kit.Props = { Transparency = 1, Collide = true } -- what stops a golem; the model shows it

local ShallowsFolk = {}

-- Huts around `center`, a pier from the shore at `from`, and nets that dry between poles
function ShallowsFolk.Village(
	folder: Instance,
	center: Vector3,
	count: number,
	from: Vector3,
	out: Vector3,
	dice: Kit.Dice
)
	local huts = Kit.Folder(folder, "Huts")
	Ruins.Hamlet(huts, center, count, dice)
	Kit.Grow(huts, center, 1.5)
	-- Every hut down on its own bit of ground; a hut is two parts, the first one its walls
	local drop = Vector3.zero
	for index, item in huts:GetChildren() do
		local part = item :: BasePart
		if index % 2 == 1 then
			local at = part.CFrame.Position
			drop = Vector3.new(0, Land.HeightAt(at.X, at.Z) - center.Y - 0.4, 0)
		end
		part.CFrame += drop
	end
	Ruins.Harbour(folder, Vector3.new(from.X, WorldConfig.WaterLevel + 2.6, from.Z), out)
	local side = Vector3.new(-out.Z, 0, out.X)
	local at = from - out * 9 + side * 11
	local tops: { Vector3 } = {}
	for index = 0, 1 do
		local foot = at + side * index * 8
		foot = Vector3.new(foot.X, Land.HeightAt(foot.X, foot.Z), foot.Z)
		tops[index + 1] = foot + Vector3.new(0, 5, 0)
		Models.Place(folder, "WorldHome", "FencePost", CFrame.new(foot), Vector3.new(1.2, 1.5, 1.2))
	end
	local middle = (tops[1] + tops[2]) / 2
	local along = tops[2] - tops[1]
	local frame = CFrame.lookAt(middle, tops[2]) * CFrame.Angles(0, math.pi / 2, 0)
	Models.Place(folder, SET, "Net", frame, Vector3.new(along.Magnitude / 13, 0.42, 1))
end

-- As a golem builds them, with a bucket. About `size` high; one model and the six solids inside it, with the toys three more.
function ShallowsFolk.Sandcastle(folder: Instance, frame: CFrame, size: number, toys: boolean)
	Models.Place(folder, SET, "SandCastle", frame, size / 30, { Shadow = true })
	for _, tower in TOWERS do
		local high = tower[3] * size
		Kit.Disc(
			folder,
			frame * CFrame.new(tower[1] * size, 0.4, tower[2] * size),
			high * 0.27,
			high * 0.9,
			TINT,
			SOLID
		)
	end
	for _, wall in WALLS do
		Kit.Box(
			folder,
			frame * CFrame.new(wall[1] * size, size * 0.14, wall[2] * size) * CFrame.Angles(0, wall[4], 0),
			Vector3.new(wall[3] * size, size * 0.26, size * 0.14),
			TINT,
			SOLID
		)
	end
	if not toys then
		return
	end
	-- The bucket lies where somebody was called for dinner; the spade stands in the sand
	local bucket = frame
		* CFrame.new(size * 1.05, size * 0.24, -size * 0.85)
		* CFrame.Angles(0, 0.7, 0)
		* CFrame.Angles(math.pi / 2 + 0.1, 0, 0)
	Models.Place(folder, SET, "Pail", bucket, size * 0.047, { Shadow = true })
	Kit.Disc(folder, bucket, size * 0.26, size * 0.46, TINT, SOLID)
	local spade = frame * CFrame.new(-size * 0.85, 0, -size * 0.95) * CFrame.Angles(0.2, 0.5, 0.24)
	Models.Place(folder, SET, "Spade", spade, size * 0.033, { Shadow = true })
end

-- About 60 studs. The seat is big enough for a golem, but it is taken: the crab is part of the model.
function ShallowsFolk.ShellThrone(folder: Instance, base: CFrame)
	Models.Place(folder, SET, "ShellThrone", base, 1, { Shadow = true })
	Kit.Disc(folder, base * CFrame.new(0, 0, 3), 24, 3, TINT, SOLID)
	Kit.Disc(folder, base * CFrame.new(0, 3, 5), 18.5, 3, TINT, SOLID)
	Kit.Disc(folder, base * CFrame.new(0, 6, 4), 13, 8.4, TINT, SOLID)
	Kit.Box(folder, base * CFrame.new(0, 34, 17) * CFrame.Angles(0.1, 0, 0), Vector3.new(66, 48, 7), TINT, SOLID)
	for _, side in { -1, 1 } do
		Kit.Box(folder, base * CFrame.new(side * 16.5, 10, -2), Vector3.new(12, 15, 26), TINT, SOLID)
		Kit.Disc(folder, base * CFrame.new(side * 14, 0, -19), 3.6, 12, TINT, SOLID)
	end
end

return table.freeze(ShallowsFolk)
