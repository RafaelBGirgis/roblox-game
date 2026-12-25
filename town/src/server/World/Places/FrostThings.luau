--!strict
-- What stands on the Frostcrown: snowy pines, ice, ponds, huts, bunting, the rope lift and the beacon by the summit.
local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local RedCraft = require(script.Parent.RedCraft)

local rgb = Color3.fromRGB

local FrostThings = {}

local Colors = {
	Ice = rgb(150, 218, 244),
	IceDeep = rgb(86, 168, 222),
	IcePale = rgb(214, 242, 252),
	Stone = rgb(134, 142, 162),
	StoneWarm = rgb(158, 154, 156),
	StoneDark = rgb(98, 104, 126),
	Wood = rgb(132, 90, 62),
	WoodDark = rgb(94, 64, 50),
	Plaster = rgb(240, 226, 200),
	Warm = rgb(255, 196, 104),
	Orange = rgb(255, 138, 62),
	Smoke = rgb(238, 240, 246),
	Rope = rgb(88, 74, 70),
	Flags = { rgb(238, 84, 74), rgb(255, 200, 66), rgb(72, 158, 222), rgb(92, 188, 120), rgb(250, 248, 240) },
	Roofs = { rgb(196, 78, 64), rgb(74, 118, 158), rgb(214, 142, 62) },
	Needles = { rgb(44, 108, 84), rgb(56, 126, 90), rgb(38, 96, 88) },
}
FrostThings.Colors = table.freeze(Colors)

local SNOW: Kit.Props = { Name = "Snow", Material = Enum.Material.Snow }
local ROCK: Kit.Props = { Name = "Rock", Material = Enum.Material.Slate, Collide = true, Shadow = true }
local SMALL: Kit.Props = { Name = "Stone", Material = Enum.Material.Slate }
local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local ICE: Kit.Props = { Name = "Ice", Material = Enum.Material.Ice, Transparency = 0.15, Shadow = true }

-- `cold` 0 is green all over, 1 is a white cone with some green under it.
function FrostThings.Pine(folder: Instance, foot: Vector3, height: number, cold: number, dice: Kit.Dice)
	local color = dice.Pick(Colors.Needles)
	local turn = dice.Range(0, math.pi)
	local lean = CFrame.new(foot) * CFrame.Angles(dice.Range(-0.05, 0.05), turn, dice.Range(-0.05, 0.05))
	Kit.Disc(folder, lean * CFrame.new(0, -1.5, 0), height * 0.045, height * 0.32 + 1.5, Colors.WoodDark, WOOD)
	local wide = dice.Range(0.44, 0.56)
	for tier = 0, 2 do
		local width = height * (wide - tier * 0.14)
		local white = math.clamp(cold * 1.5 - (2 - tier) * 0.42, 0, 1)
		Kit.Box(
			folder,
			lean * CFrame.new(0, height * (0.32 + tier * 0.25), 0) * CFrame.Angles(0, tier * 0.6, 0),
			Vector3.new(width, height * 0.27, width),
			Kit.Shade(color, tier * 0.06):Lerp(Palette.Snow, white),
			{ Name = "Leaves", Material = Enum.Material.Grass, Shadow = tier == 0 }
		)
	end
end

function FrostThings.Boulder(folder: Instance, foot: Vector3, size: number, snowy: boolean, dice: Kit.Dice)
	local turn = CFrame.new(foot) * CFrame.Angles(dice.Range(-0.25, 0.25), dice.Range(0, 3), dice.Range(-0.25, 0.25))
	local high = size * dice.Range(0.6, 0.95)
	Kit.Box(
		folder,
		turn * CFrame.new(0, high * 0.25, 0),
		Vector3.new(size, high, size * dice.Range(0.7, 1)),
		Colors.StoneWarm:Lerp(Colors.Stone, dice.Range(0, 1)),
		{ Name = "Rock", Material = Enum.Material.Slate, Collide = size > 9, Shadow = true }
	)
	if snowy then
		Kit.Box(
			folder,
			turn * CFrame.new(0, high * 0.75, 0),
			Vector3.new(size * 0.94, high * 0.16 + 0.6, size * 0.8),
			Palette.Snow,
			SNOW
		)
	end
end

-- A few leaning blades of rock that stand close together
function FrostThings.Needle(folder: Instance, foot: Vector3, height: number, dice: Kit.Dice)
	local start = dice.Range(0, 6)
	for index = 0, 2 do
		local tall = height * (1 - index * 0.27)
		local angle = start + index * 2.3
		local out = if index == 0 then 0 else height * 0.17
		local thick = tall * dice.Range(0.24, 0.32)
		local frame = CFrame.new(foot + Vector3.new(math.cos(angle) * out, -8, math.sin(angle) * out))
			* CFrame.Angles(dice.Range(-0.14, 0.14), dice.Range(0, 3), dice.Range(-0.14, 0.14))
		local color = Colors.StoneWarm:Lerp(Colors.StoneDark, dice.Range(0.1, 0.7))
		Kit.Box(
			folder,
			frame * CFrame.new(0, tall * 0.38, 0),
			Vector3.new(thick, tall * 0.76, thick * 0.8),
			color,
			ROCK
		)
		Kit.Box(
			folder,
			frame * CFrame.new(thick * 0.08, tall * 0.84, 0) * CFrame.Angles(0, 0.3, 0.1),
			Vector3.new(thick * 0.62, tall * 0.42, thick * 0.55),
			Kit.Shade(color, 0.08),
			ROCK
		)
		Kit.Box(
			folder,
			frame * CFrame.new(thick * 0.08 - tall * 0.02, tall * 1.06, 0) * CFrame.Angles(0, 0.3, 0.1),
			Vector3.new(thick * 0.66, tall * 0.07, thick * 0.6),
			Palette.Snow,
			SNOW
		)
	end
end

-- Ice that grew out of the ground, leaning away from the middle.
function FrostThings.Crystals(folder: Instance, foot: Vector3, height: number, count: number, dice: Kit.Dice)
	local start = dice.Range(0, 6)
	for index = 1, count do
		local share = if index == 1 then 1 else dice.Range(0.35, 0.75)
		local angle = start + index * 2.4
		local out = if index == 1 then 0 else height * dice.Range(0.12, 0.26)
		local tall = height * share
		local thick = tall * dice.Range(0.16, 0.24)
		local frame = CFrame.new(foot + Vector3.new(math.cos(angle) * out, -2, math.sin(angle) * out))
			* CFrame.Angles(0, -angle, 0)
			* CFrame.Angles(0, 0, if index == 1 then dice.Range(-0.1, 0.1) else -dice.Range(0.2, 0.5))
		Kit.Box(
			folder,
			frame * CFrame.new(0, tall * 0.42, 0) * CFrame.Angles(0, dice.Range(0, 1.5), 0),
			Vector3.new(thick, tall * 0.84, thick),
			dice.Pick({ Colors.Ice, Colors.IceDeep, Colors.Ice }),
			ICE
		)
		if index <= 3 then
			Kit.Box(
				folder,
				frame * CFrame.new(0, tall * 0.88, 0) * CFrame.Angles(0, dice.Range(0, 1.5), 0),
				Vector3.new(thick * 0.6, tall * 0.26, thick * 0.6),
				Colors.IcePale,
				ICE
			)
		end
	end
end

-- Hanging down from `at`: two pieces, the lower one thin.
function FrostThings.Icicle(folder: Instance, at: Vector3, long: number, dice: Kit.Dice)
	local thick = long * dice.Range(0.14, 0.2)
	local turn = CFrame.new(at) * CFrame.Angles(0, dice.Range(0, 1.5), 0)
	Kit.Box(folder, turn * CFrame.new(0, -long * 0.25, 0), Vector3.new(thick, long * 0.56, thick), Colors.Ice, ICE)
	Kit.Box(
		folder,
		turn * CFrame.new(0, -long * 0.72, 0),
		Vector3.new(thick * 0.5, long * 0.5, thick * 0.5),
		Colors.IcePale,
		ICE
	)
end

-- A house of the tiny people, about 9 studs tall. Its window looks along the frame's -Z.
function FrostThings.Hut(folder: Instance, x: number, z: number, angle: number, dice: Kit.Dice)
	local lowest = math.huge
	for corner = 0, 3 do
		local turn = corner * math.pi / 2
		lowest = math.min(lowest, Field.At(x + math.cos(turn) * 4, z + math.sin(turn) * 4).Y)
	end
	local ground = Field.At(x, z).Y
	local frame = CFrame.new(x, ground, z) * CFrame.Angles(0, angle, 0)
	local wide, deep, high = dice.Range(6, 8.5), dice.Range(5, 6.5), dice.Range(4, 5)
	local base = ground - lowest + 2
	Kit.Box(
		folder,
		frame * CFrame.new(0, 0.8 - base / 2, 0),
		Vector3.new(wide + 1, base + 0.8, deep + 1),
		Colors.Stone,
		SMALL
	)
	Kit.Box(
		folder,
		frame * CFrame.new(0, 1 + high / 2, 0),
		Vector3.new(wide, high, deep),
		dice.Pick({ Colors.Wood, Colors.Plaster, Colors.WoodDark }),
		{ Material = Enum.Material.WoodPlanks, Shadow = true }
	)
	for _, side in { -1, 1 } do
		Kit.Box(
			folder,
			frame * CFrame.new(0, high + 2.3, side * deep * 0.29) * CFrame.Angles(side * 0.72, 0, 0),
			Vector3.new(wide + 1.8, 1.2, deep * 0.86),
			Palette.Snow,
			SNOW
		)
	end
	for _, side in { -1, 1 } do
		Kit.Box(
			folder,
			frame * CFrame.new(side * wide * 0.24, 1 + high * 0.55, -deep / 2 - 0.05),
			Vector3.new(1.5, 1.8, 0.3),
			Colors.Warm,
			{ Name = "Window", Material = Enum.Material.Neon }
		)
	end
	Kit.Box(folder, frame * CFrame.new(0, 2.4, -deep / 2 - 0.1), Vector3.new(1.4, 2.8, 0.4), dice.Pick(Colors.Roofs))
	local chimney = frame * CFrame.new(wide * 0.28, high + 3.8, deep * 0.2)
	Kit.Box(folder, chimney, Vector3.new(1.5, 4, 1.5), Colors.StoneDark, SMALL)
	for puff = 1, 2 do
		Kit.Ball(
			folder,
			(chimney * CFrame.new(puff * 0.9 - 0.4, 1.4 + puff * 2.4, puff * 0.5)).Position,
			0.7 + puff * 0.55,
			Colors.Smoke,
			{ Name = "Smoke", Transparency = 0.2 + puff * 0.18 }
		)
	end
end

-- A frozen pond with a rim of snow and stones, and a hole somebody fishes in.
function FrostThings.Pond(folder: Instance, x: number, z: number, radius: number, dice: Kit.Dice)
	local top = -math.huge
	for index = 0, 7 do
		local angle = index * math.pi / 4
		top = math.max(top, Field.At(x + math.cos(angle) * radius * 0.8, z + math.sin(angle) * radius * 0.8).Y)
	end
	local at = Vector3.new(x, top, z)
	local solid: Kit.Props = { Name = "Snow", Material = Enum.Material.Snow, Collide = true }
	Kit.Drum(folder, at - Vector3.new(0, 6, 0), radius + 3, 6.3, Palette.Snow, solid)
	Kit.Drum(folder, at + Vector3.new(radius * 0.7, -6, radius * 0.4), radius * 0.62 + 3, 6.2, Palette.Snow, solid)
	local ice: Kit.Props = { Name = "Ice", Material = Enum.Material.Ice }
	Kit.Drum(folder, at, radius, 0.6, Colors.Ice, ice)
	Kit.Drum(folder, at + Vector3.new(radius * 0.7, 0, radius * 0.4), radius * 0.62, 0.5, Colors.Ice, ice)
	Kit.Drum(folder, at + Vector3.new(radius * 0.1, 0.2, 0), radius * 0.62, 0.55, Colors.IcePale, ice)
	for index = 1, 7 do
		local angle = index * 0.62 + dice.Range(-0.2, 0.2) + 1.6
		FrostThings.Boulder(
			folder,
			at + Vector3.new(math.cos(angle) * (radius + 2), 0, math.sin(angle) * (radius + 2)),
			dice.Range(2.5, 7),
			index % 3 == 0,
			dice
		)
	end
	local hole = at + Vector3.new(-radius * 0.3, 0.7, radius * 0.4)
	Kit.Drum(folder, hole, 1.7, 0.15, Colors.StoneDark)
	Kit.Box(folder, CFrame.new(hole + Vector3.new(-3.4, 0.9, 0)), Vector3.new(1.6, 1.8, 1.6), Colors.Flags[1])
	Kit.Beam(folder, hole + Vector3.new(-2.8, 1.8, 0), hole + Vector3.new(-0.2, 3.6, 0), 0.25, Colors.WoodDark)
end

-- Strings of small flags between poles; the poles stand on the ground at the points given.
function FrostThings.Bunting(folder: Instance, points: { Vector3 }, high: number, dice: Kit.Dice)
	for index, foot in points do
		local top = foot + Vector3.new(0, high, 0)
		Kit.Beam(folder, foot - Vector3.new(0, 2, 0), top, 1, Colors.Wood, WOOD)
		Kit.Ball(folder, top + Vector3.new(0, 0.4, 0), 1.1, Colors.Flags[2])
		local following = points[index + 1]
		if following then
			local other = following + Vector3.new(0, high, 0)
			local low = (top + other) / 2 - Vector3.new(0, high * 0.24, 0)
			Kit.Beam(folder, top, low, 0.3, Colors.Rope)
			Kit.Beam(folder, low, other, 0.3, Colors.Rope)
			local way = CFrame.lookAt(foot, Vector3.new(following.X, foot.Y, following.Z)).Rotation
			local count = 6
			for flag = 1, count do
				local share = (flag - 0.5) / count
				local at = if share < 0.5 then top:Lerp(low, share * 2) else low:Lerp(other, share * 2 - 1)
				Kit.Box(
					folder,
					(way + at) * CFrame.Angles(0, 0, dice.Range(-0.35, 0.35)) * CFrame.new(0, -1.6, 0),
					Vector3.new(0.3, 3, 2.4),
					Colors.Flags[(flag + index) % 5 + 1]
				)
			end
		end
	end
end

-- The rope lift: a house at each end, posts between, and cabins on the way. `points` are on the ground.
function FrostThings.Lift(folder: Instance, points: { Vector3 }, highs: { number })
	local ends = #points
	local flat = Vector3.new(points[ends].X - points[1].X, 0, points[ends].Z - points[1].Z).Unit
	local face = CFrame.lookAt(Vector3.zero, flat).Rotation
	local tops: { Vector3 } = {}
	for index, foot in points do
		local top = foot + Vector3.new(0, highs[index], 0)
		tops[index] = top
		if index == 1 or index == ends then
			local house = face + foot
			Kit.Box(folder, house * CFrame.new(0, 2, 0), Vector3.new(17, 10, 17), Colors.Stone, SMALL)
			Kit.Box(
				folder,
				house * CFrame.new(0, highs[index] / 2 + 3, 0),
				Vector3.new(13, highs[index] - 6, 13),
				Colors.Wood,
				{ Material = Enum.Material.WoodPlanks, Shadow = true }
			)
			for _, side in { -1, 1 } do
				Kit.Box(
					folder,
					house * CFrame.new(side * 4.4, highs[index] + 4.4, 0) * CFrame.Angles(0, 0, -side * 0.6),
					Vector3.new(11.5, 1.8, 18),
					Palette.Snow,
					SNOW
				)
				Kit.Box(
					folder,
					house * CFrame.new(side * 6.6, highs[index] * 0.6, 0),
					Vector3.new(0.4, 3.4, 7),
					Colors.Warm,
					{ Name = "Window", Material = Enum.Material.Neon }
				)
			end
			Kit.Box(folder, house * CFrame.new(0, highs[index] - 0.5, 0), Vector3.new(6, 4, 13.6), Colors.StoneDark)
		else
			for _, side in { -1, 1 } do
				local out = face * Vector3.new(side * 5, 0, 0)
				Kit.Beam(folder, foot + out - Vector3.new(0, 4, 0), top + out * 0.2, 1.6, Colors.Wood, WOOD)
			end
			Kit.Box(folder, face + top, Vector3.new(11, 1.4, 1.8), Colors.WoodDark, WOOD)
		end
	end
	for index = 1, ends - 1 do
		for _, side in { -1, 1 } do
			local out = face * Vector3.new(side * 4.2, 0.6, 0)
			Kit.Beam(folder, tops[index] + out, tops[index + 1] + out, 0.45, Colors.Rope)
		end
		local side = if index % 2 == 0 then -1 else 1
		local at = tops[index]:Lerp(tops[index + 1], if index == 2 then 0.5 else 0.55)
			+ face * Vector3.new(side * 4.2, 0.6, 0)
		local cabin = face + (at - Vector3.new(0, 7, 0))
		Kit.Box(folder, cabin * CFrame.new(0, 4.6, 0), Vector3.new(0.6, 5, 0.6), Colors.Rope)
		Kit.Box(folder, cabin, Vector3.new(5, 4.6, 6.6), Colors.Flags[index], { Shadow = true })
		Kit.Box(
			folder,
			cabin * CFrame.new(0, 0.7, 0),
			Vector3.new(5.2, 1.6, 5.4),
			Colors.Warm,
			{ Name = "Window", Material = Enum.Material.Neon }
		)
		Kit.Box(folder, cabin * CFrame.new(0, 2.7, 0), Vector3.new(5.8, 1, 7.4), Palette.Snow, SNOW)
	end
end

-- The fire on the roof of the world. 86 studs tall, seen from every region.
function FrostThings.Beacon(folder: Instance, foot: Vector3)
	local function up(y: number): Vector3
		return foot + Vector3.new(0, y, 0)
	end
	Kit.Drum(folder, up(-14), 13, 20, Colors.StoneDark, ROCK)
	Kit.Drum(folder, up(6), 12.4, 1.6, Palette.Snow, SNOW)
	local heights = { 6, 24, 41 }
	for index, y in heights do
		Kit.Drum(folder, up(y), 10.4 - index * 1.5, 18, Kit.Shade(Colors.Stone, index * 0.06), ROCK)
		Kit.Drum(folder, up(y + 16.6), 11.2 - index * 1.5, 1.6, Colors.StoneDark, SMALL)
	end
	local around = CFrame.new(foot)
	for index = 0, 5 do
		local turn = around * CFrame.Angles(0, index * 1.05, 0) * CFrame.new(0, 14 + index * 8, 0)
		Kit.Box(
			folder,
			turn * CFrame.new(0, 0, -8.7 + math.floor(index / 2) * 1.3),
			Vector3.new(2, 3.4, 1),
			Colors.Warm,
			{ Name = "Window", Material = Enum.Material.Neon }
		)
	end
	Kit.Drum(folder, up(59), 11, 2.4, Colors.WoodDark, WOOD)
	Kit.Drum(folder, up(61.4), 6.4, 4.6, Colors.StoneDark, SMALL)
	Kit.Drum(folder, up(66), 8, 1.6, Colors.Orange)
	local fire = Kit.Box(
		folder,
		CFrame.new(up(70)) * CFrame.Angles(0.2, 0.4, 0.1),
		Vector3.new(7.6, 9, 7.6),
		Colors.Orange,
		{ Name = "Fire", Material = Enum.Material.Neon }
	)
	RedCraft.Light(fire, Colors.Warm, 60, 3)
	Kit.Box(
		folder,
		CFrame.new(up(75)) * CFrame.Angles(-0.15, 1, 0.2),
		Vector3.new(4.6, 9, 4.6),
		Colors.Warm,
		{ Name = "Fire", Material = Enum.Material.Neon }
	)
	for index = 0, 3 do
		local turn = around * CFrame.Angles(0, index * math.pi / 2 + 0.4, 0)
		Kit.Beam(
			folder,
			(turn * CFrame.new(0, 60, -9.6)).Position,
			(turn * CFrame.new(0, 84, -8.4)).Position,
			1.5,
			Colors.Wood,
			WOOD
		)
	end
	for tier = 0, 3 do
		Kit.Drum(
			folder,
			up(83 + tier * 3),
			11.6 - tier * 3,
			3.2,
			if tier % 2 == 0 then Palette.Snow else Colors.Roofs[1],
			{ Material = Enum.Material.Snow, Shadow = true }
		)
	end
	for index = 0, 4 do
		local turn = around * CFrame.Angles(0, index * 1.257, 0)
		Kit.Box(folder, turn * CFrame.new(0, 2, -13.4), Vector3.new(9, 9, 5), Palette.Snow, SNOW)
	end
end

return table.freeze(FrostThings)
