--!strict
-- What the tiny people left all over the Waking Meadow, and what grows there. Everything stands on the ground by itself.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local Ruins = require(World.Ruins)
local Land = require(ReplicatedStorage.Shared.World.Land)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local FUZZ: Kit.Props = { Material = Enum.Material.Grass }
local GLOW: Kit.Props = { Name = "Window", Material = Enum.Material.Neon }
local BLOSSOM = { Color3.fromRGB(255, 176, 196), Color3.fromRGB(255, 206, 216), Color3.fromRGB(255, 244, 240) }
local CROPS = { Color3.fromRGB(244, 206, 96), Color3.fromRGB(150, 196, 84), Color3.fromRGB(230, 184, 78) }

local HomeThings = {}

-- A drift of flowers, longer than it is wide: a few cushions of leaves and blossoms of one or two colours among them.
function HomeThings.Drift(folder: Instance, x: number, z: number, count: number, colors: { Color3 }, dice: Kit.Dice)
	local first, second = dice.Pick(colors), dice.Pick(colors)
	local turn = dice.Range(0, math.pi)
	local way = Vector3.new(math.cos(turn), 0, math.sin(turn))
	local side = Vector3.new(-way.Z, 0, way.X)
	local long = 2.5 + count * 0.9
	for index = 1, count do
		local out = (index - (count + 1) / 2) / count * 2
		local off = way * (out * long + dice.Range(-1.4, 1.4))
			+ side * dice.Range(-1, 1) * long * 0.5 * (1.1 - math.abs(out))
		if not Field.IsFree(x + off.X, z + off.Z, 0) then
			continue
		end
		local size = dice.Range(0.7, 1.25)
		local frame = Field.Frame(x + off.X, z + off.Z, index * 1.7)
		if index % 4 == 1 then
			-- Only the top of the cushion looks out of the ground
			local wide = size * 2.6
			local green = Kit.Shade(Palette.Leaves[2], dice.Range(-0.1, 0.2))
			Kit.Ball(folder, (frame * CFrame.new(0, -wide * 0.55, 0)).Position, wide, green, FUZZ)
		end
		local color = if index % 3 == 0 then second else first
		if index % 3 == 2 then
			-- A daisy: petals and a heart
			local bloom = frame * CFrame.new(0, 1.6, 0) * CFrame.Angles(dice.Range(-0.4, 0.4), 0, dice.Range(-0.4, 0.4))
			Kit.Disc(folder, bloom, size * 1.25, 0.35, color)
			Kit.Ball(folder, (bloom * CFrame.new(0, 0.3, 0)).Position, size * 0.45, Palette.HatBand)
		else
			Kit.Ball(folder, (frame * CFrame.new(0, size + 0.5, 0)).Position, size, color)
		end
	end
end

-- A fruit tree in blossom, low and wide.
function HomeThings.BlossomTree(folder: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local color = dice.Pick(BLOSSOM)
	local turn = dice.Range(0, math.pi * 2)
	local lean = Vector3.new(math.cos(turn), 0, math.sin(turn))
	local top = foot + Vector3.new(0, height * 0.55, 0) + lean * height * 0.08
	Kit.Beam(folder, foot - Vector3.new(0, 0.5, 0), top, height * 0.09, Palette.Trunk, WOOD)
	for index = 0, 2 do
		local angle = turn + index * 2.1
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * height * 0.24
		Kit.Ball(
			folder,
			top + out + Vector3.new(0, height * (0.06 + index * 0.08), 0),
			height * (0.29 - index * 0.03),
			Kit.Shade(color, dice.Range(-0.06, 0.12)),
			{ Name = "Leaves", Material = Enum.Material.Grass }
		)
	end
end

local function house(folder: Instance, x: number, z: number, size: number, dice: Kit.Dice)
	local home = Kit.Folder(folder, "House")
	-- Ruins puts the first house of a hamlet 4.7 studs off its middle
	local at = Field.At(x, z) - Vector3.new(0, 0.4, 0)
	Ruins.Hamlet(home, at - Vector3.new(math.cos(2.4), 0, math.sin(2.4)) * 4.7, 1, dice)
	Kit.Grow(home, at, size)
end

-- Houses in a loose half ring around a green with a well, and strips of field behind them.
function HomeThings.Village(folder: Instance, x: number, z: number, houses: number, turn: number, dice: Kit.Dice)
	for index = 1, houses do
		local angle = turn + (index - (houses + 1) / 2) * 0.85
		local far = 13 + (index % 2) * 7 + dice.Range(-1.5, 1.5)
		house(folder, x + math.cos(angle) * far, z + math.sin(angle) * far, dice.Range(1.6, 2.4), dice)
	end
	local well = Field.Frame(x, z, turn, 0)
	Kit.Disc(folder, well * CFrame.new(0, -0.5, 0), 1.9, 2.4, Palette.Ruin, { Material = Enum.Material.Slate })
	Kit.Disc(folder, well * CFrame.new(0, 1.6, 0), 1.4, 0.4, Palette.Puddle)
	Kit.Box(folder, well * CFrame.new(0, 4.6, 0) * CFrame.Angles(0, 0, 0.1), Vector3.new(4, 0.5, 3.4), Palette.Roof)
	for _, side in { -1, 1 } do
		Kit.Box(folder, well * CFrame.new(side * 1.6, 2.8, 0), Vector3.new(0.4, 3.4, 0.4), Palette.Trunk, WOOD)
	end
	for strip = -1, 1 do
		local far = 36 + math.abs(strip) * 2
		local angle = turn + strip * 0.27
		local plot = Field.Frame(x + math.cos(angle) * far, z + math.sin(angle) * far, turn)
		Kit.Box(folder, plot * CFrame.new(0, 0.2, 0), Vector3.new(8, 1.6, dice.Range(13, 18)), CROPS[strip + 2], FUZZ)
	end
end

-- A windmill up to a grown giant's knee.
function HomeThings.Windmill(folder: Instance, x: number, z: number, angle: number)
	local base = Field.Frame(x, z, angle, 0)
	Kit.Disc(folder, base * CFrame.new(0, -2, 0), 8, 3.4, Palette.RuinDark, { Material = Enum.Material.Slate })
	for tier = 0, 3 do
		Kit.Disc(
			folder,
			base * CFrame.new(0, 1.4 + tier * 4.4, 0),
			5.4 - tier * 0.7,
			4.5,
			Kit.Shade(Palette.Fence, tier * 0.12),
			{ Shadow = true }
		)
	end
	Kit.Disc(folder, base * CFrame.new(0, 19, 0), 4.2, 1.6, Palette.Roof)
	Kit.Disc(folder, base * CFrame.new(0, 20.6, 0), 2.9, 1.6, Palette.Roof)
	Kit.Disc(folder, base * CFrame.new(0, 22.2, 0), 1.5, 1.5, Kit.Shade(Palette.Roof, 0.1))
	Kit.Box(folder, base * CFrame.new(0, 3.2, -5.2), Vector3.new(2.2, 3.8, 0.8), Palette.Trunk, WOOD)
	Kit.Box(folder, base * CFrame.new(0, 10.6, -4), Vector3.new(1.4, 1.8, 0.8), Palette.Glow, GLOW)
	local hub = base * CFrame.new(0, 16.6, -4.8)
	Kit.Ball(folder, hub.Position, 1, Palette.Trunk)
	for sail = 0, 3 do
		local arm = hub * CFrame.Angles(0, 0, sail * math.pi / 2 + 0.4) * CFrame.new(0, 0, -0.6)
		Kit.Box(folder, arm * CFrame.new(0, 5.6, 0), Vector3.new(0.5, 11, 0.4), Palette.Trunk, WOOD)
		Kit.Box(folder, arm * CFrame.new(1.4, 7, 0.1), Vector3.new(2.6, 8, 0.2), Palette.Snow)
	end
end

-- A post with a board for each way, at (x, z). The boards end in points.
function HomeThings.Signpost(folder: Instance, x: number, z: number, ways: { Vector3 })
	local foot = Field.At(x, z)
	Kit.Beam(folder, foot - Vector3.new(0, 1, 0), foot + Vector3.new(0.3, 9, 0.2), 0.8, Palette.Trunk, WOOD)
	for index, way in ways do
		local at = foot + Vector3.new(0, 9.4 - index * 1.9, 0) + way * 1.8
		local frame = CFrame.lookAt(at, at + way)
		Kit.Box(folder, frame, Vector3.new(0.5, 1.5, 6), Palette.Fence, WOOD)
		Kit.Box(
			folder,
			frame * CFrame.new(0, 0, -3) * CFrame.Angles(math.pi / 4, 0, 0),
			Vector3.new(0.49, 1.06, 1.06),
			Palette.Fence,
			WOOD
		)
	end
end

-- Between two points beside a road: a post and a rail.
function HomeThings.Fence(folder: Instance, from: Vector3, to: Vector3, last: boolean, dice: Kit.Dice)
	local tilt = Vector3.new(dice.Range(-0.3, 0.3), 0, dice.Range(-0.3, 0.3))
	Kit.Beam(folder, from - Vector3.new(0, 0.6, 0), from + tilt + Vector3.new(0, 3.4, 0), 0.6, Palette.Fence, WOOD)
	Kit.Beam(folder, from + Vector3.new(0, 2.3, 0), to + Vector3.new(0, 2.3, 0), 0.7, Palette.Fence, WOOD)
	if last then
		Kit.Beam(folder, to - Vector3.new(0, 0.6, 0), to + Vector3.new(0, 3.4, 0), 0.6, Palette.Fence, WOOD)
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

-- Planks in a low bow over the water, on piles, with a rail and a lamp at each end.
function HomeThings.Bridge(folder: Instance, from: Vector3, to: Vector3, dice: Kit.Dice)
	local way = ((to - from) * Vector3.new(1, 0, 1)).Unit
	local side = Vector3.new(-way.Z, 0, way.X)
	from -= way * 4
	to += way * 4
	local long = (to - from).Magnitude
	local function deck(share: number): Vector3
		return from:Lerp(to, share) + Vector3.new(0, 0.6 + math.sin(share * math.pi) * long * 0.1, 0)
	end
	local planks = math.floor(long / 4)
	for plank = 1, planks do
		local a, b = deck((plank - 1) / planks), deck(plank / planks)
		Kit.Box(
			folder,
			CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, dice.Range(-0.04, 0.04), 0),
			Vector3.new(dice.Range(9.6, 10.8), 0.7, (b - a).Magnitude * 0.88),
			Kit.Shade(Palette.Path, dice.Range(-0.12, 0.08)),
			{ Material = Enum.Material.Wood, Shadow = true }
		)
	end
	local posts = 5
	for _, sign in { -1, 1 } do
		local last: Vector3? = nil
		for post = 0, posts do
			local at = deck(post / posts) + side * sign * 5
			local bed = if post == 0 or post == posts then at.Y - 2 else Land.HeightAt(at.X, at.Z) - 1
			local top = at + Vector3.new(0, 3.2, 0)
			Kit.Beam(folder, Vector3.new(at.X, bed, at.Z), top, 0.9, Palette.Trunk, WOOD)
			if last then
				Kit.Beam(folder, last, top, 0.5, Palette.Fence, WOOD)
			end
			last = top
			if post == 0 or post == posts then
				Kit.Ball(folder, top + Vector3.new(0, 0.9, 0), 0.9, Palette.Glow, GLOW)
			end
		end
	end
end

return table.freeze(HomeThings)
