--!strict
-- What the tiny people left all over the Waking Meadow, and what grows there: models of art/world/home.py and nature.py.
-- Everything stands on the ground by itself and stops nobody.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local SET, NATURE = "WorldHome", "WorldNature"
local WHITE = Color3.new(1, 1, 1)
local BLOSSOM = { Color3.fromRGB(255, 236, 240), WHITE, Color3.fromRGB(255, 250, 226) }
local CROPS = { Color3.fromRGB(244, 206, 96), Color3.fromRGB(150, 196, 84), Color3.fromRGB(230, 184, 78) }
local COTTAGES = { "Cottage", "CottageLong", "CottageTall", "CottageRound", "Cottage" }
local WALLS = { WHITE, Color3.fromRGB(255, 244, 226), Color3.fromRGB(236, 240, 255), Color3.fromRGB(255, 236, 214) }
local BLOOMS = { "Flowers", "Daisy", "Flowers", "Daisy" }
local ACCENTS = { "Poppy", "Lavender" }

local HomeThings = {}

-- A frame on the ground at (x, z) whose front looks along `way`.
function HomeThings.Facing(x: number, z: number, way: Vector3, sink: number?): CFrame
	local at = Field.At(x, z) - Vector3.new(0, sink or 0, 0)
	return CFrame.lookAt(at, at + Vector3.new(way.X, 0, way.Z))
end

local function turned(x: number, z: number, dice: Kit.Dice): CFrame
	return Field.Frame(x, z, dice.Range(0, math.pi * 2), 0.6)
end

-- A drift of flowers, longer than it is wide: grass that the blossoms stand in, mostly of one colour, with a few of a
-- second one and now and then poppies or lavender.
function HomeThings.Drift(folder: Instance, x: number, z: number, count: number, colors: { Color3 }, dice: Kit.Dice)
	local first, second = dice.Pick(colors), dice.Pick(colors)
	local turn = dice.Range(0, math.pi)
	local way = Vector3.new(math.cos(turn), 0, math.sin(turn))
	local side = Vector3.new(-way.Z, 0, way.X)
	local long = 3 + count * 1.3
	for index = 1, count do
		local out = (index - (count + 1) / 2) / count * 2
		local off = way * (out * long + dice.Range(-1.4, 1.4))
			+ side * dice.Range(-1, 1) * long * 0.45 * (1.1 - math.abs(out))
		local px, pz = x + off.X, z + off.Z
		if not Field.IsFree(px, pz, 0) then
			continue
		end
		local size = dice.Range(1.5, 2.5) * (1.15 - math.abs(out) * 0.4)
		if index % 3 == 1 then
			Models.Place(folder, NATURE, "Grass", turned(px, pz, dice), size * 1.25)
		end
		if index % 5 == 4 then
			Models.Place(folder, NATURE, dice.Pick(ACCENTS), turned(px, pz, dice), size)
		else
			local tint = if index % 3 == 0 then second else first
			Models.Place(folder, NATURE, BLOOMS[1 + index % #BLOOMS], turned(px, pz, dice), size, { Tint = tint })
		end
	end
end

-- A fruit tree in blossom, low and wide.
function HomeThings.BlossomTree(folder: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local frame = CFrame.new(foot) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0)
	Models.Place(folder, NATURE, "Blossom", frame, height / 16.5, { Shadow = true, Tint = dice.Pick(BLOSSOM) })
end

-- Cottages in a loose half ring around a green with a well; they look at the well. Behind them lie strips of field, and
-- every house has something growing at its wall.
function HomeThings.Village(folder: Instance, x: number, z: number, houses: number, turn: number, dice: Kit.Dice)
	for index = 1, houses do
		local angle = turn + (index - (houses + 1) / 2) * 0.85
		local far = 15 + (index % 2) * 8 + dice.Range(-1.5, 1.5)
		local hx, hz = x + math.cos(angle) * far, z + math.sin(angle) * far
		local toGreen = Vector3.new(x - hx, 0, z - hz).Unit
		local frame = HomeThings.Facing(hx, hz, toGreen, 0.3) * CFrame.Angles(0, dice.Range(-0.5, 0.5), 0)
		local kind = COTTAGES[1 + (index + houses) % #COTTAGES]
		local size = dice.Range(1.25, 1.7)
		Models.Place(folder, SET, kind, frame, size, { Name = "House", Shadow = true, Tint = dice.Pick(WALLS) })
		local garden = frame * CFrame.new(dice.Range(-1, 1) * 5 * size, 0, -4.6 * size)
		local gx, gz = garden.Position.X, garden.Position.Z
		if index % 2 == 0 then
			Models.Place(folder, NATURE, "Bush", turned(gx, gz, dice), dice.Range(0.8, 1.2))
		else
			Models.Place(folder, NATURE, dice.Pick(ACCENTS), turned(gx, gz, dice), dice.Range(1.2, 1.8))
		end
	end
	Models.Place(folder, SET, "Well", Field.Frame(x, z, turn, 0), 1.3, { Shadow = true })
	for strip = -1, 1 do
		local far = 42 + math.abs(strip) * 2
		local angle = turn + strip * 0.3
		local plot = Field.Frame(x + math.cos(angle) * far, z + math.sin(angle) * far, turn)
		local size = Vector3.new(1.2, 1.1, dice.Range(1, 1.4))
		Models.Place(folder, SET, "Crops", plot * CFrame.new(0, -0.2, 0), size, { Tint = CROPS[strip + 2] })
	end
end

-- A windmill up to a grown giant's knee.
function HomeThings.Windmill(folder: Instance, x: number, z: number, angle: number)
	local base = Field.Frame(x, z, angle, 0)
	Models.Place(folder, SET, "Mill", base, 1.15, { Name = "Windmill", Shadow = true })
	for index, off in { Vector3.new(11, 0, -6), Vector3.new(-12, 0, -3), Vector3.new(-9, 0, 9) } do
		local at = base * off
		local name = if index == 2 then "Bush" else "Flowers"
		Models.Place(folder, NATURE, name, Field.Frame(at.X, at.Z, index * 2, 0.6), 1.6)
	end
end

-- A post with a board for each way, at (x, z). The boards end in points.
function HomeThings.Signpost(folder: Instance, x: number, z: number, ways: { Vector3 })
	local foot = Field.At(x, z)
	Models.Place(folder, SET, "Signpost", CFrame.new(foot) * CFrame.Angles(0, x, 0), 1, { Shadow = true })
	for index, way in ways do
		local at = foot + Vector3.new(0.2, 9.6 - index * 1.9, 0)
		Models.Place(folder, SET, "SignBoard", CFrame.lookAt(at, at + way), 1)
	end
end

-- Between two points beside a road: a post and two rails that hang through.
function HomeThings.Fence(folder: Instance, from: Vector3, to: Vector3, last: boolean, dice: Kit.Dice)
	local long = (to - from).Magnitude
	local frame = CFrame.lookAt(from, to) * CFrame.Angles(0, 0, dice.Range(-0.08, 0.08))
	Models.Place(folder, SET, "Fence", frame, Vector3.new(1, 1, long / 13))
	if last then
		Models.Place(folder, SET, "FencePost", CFrame.new(to) * CFrame.Angles(0, dice.Range(0, 6), 0), 1)
	end
end

-- Where a road meets a river: the last dry points on both sides. nil when it stays dry.
function HomeThings.Crossing(road: { { number } }): (Vector3?, Vector3?)
	local before: Vector3? = nil
	for index = 1, #road - 1 do
		local a, b = road[index], road[index + 1]
		local steps = math.ceil(math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2) / 2)
		for step = 0, steps - 1 do
			local share = step / steps
			local at = Field.At(a[1] + (b[1] - a[1]) * share, a[2] + (b[2] - a[2]) * share)
			if at.Y > WorldConfig.WaterLevel + 4 then
				if before and (at - before).Magnitude > 12 then
					return before, at
				end
				before = at
			end
		end
	end
	return nil, nil
end

-- Planks in a low bow over the water, on piles, with a rail and a lamp at each corner: one model, stretched to fit.
function HomeThings.Bridge(folder: Instance, from: Vector3, to: Vector3, _dice: Kit.Dice)
	local way = ((to - from) * Vector3.new(1, 0, 1)).Unit
	from -= way * 4
	to += way * 4
	local long = ((to - from) * Vector3.new(1, 0, 1)).Magnitude
	local high = math.max(from.Y, to.Y, Land.HeightAt(from.X, from.Z))
	local start = Vector3.new(from.X, high, from.Z)
	local rise = math.clamp(long / 40, 0.8, 1.6)
	local bridge = Models.Place(
		folder,
		SET,
		"Bridge",
		CFrame.lookAt(start, start + way),
		Vector3.new(1.05, rise, long / 40),
		{ Shadow = true }
	)
	local lamp = Instance.new("PointLight")
	lamp.Color = Color3.fromRGB(255, 217, 138)
	lamp.Range = 26
	lamp.Brightness = 0.6
	lamp.Parent = bridge
end

return table.freeze(HomeThings)
