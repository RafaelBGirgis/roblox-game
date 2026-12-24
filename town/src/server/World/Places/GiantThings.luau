--!strict
-- Discoveries that other giants left lying about: a boot, a tea table, a chair, a hat and a game of marbles.
-- Every builder gets a frame on the ground whose front (-Z) looks towards the meadow.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)

local WOOD: Kit.Props = { Material = Enum.Material.Wood, Collide = true, Shadow = true }
local TWIG: Kit.Props = { Material = Enum.Material.Wood }
local STONE: Kit.Props = { Material = Enum.Material.Slate, Collide = true, Shadow = true }
local SOLID: Kit.Props = { Collide = true, Shadow = true }
local FUZZ: Kit.Props = { Material = Enum.Material.Grass }
local LIT: Kit.Props = { Name = "Window", Material = Enum.Material.Neon }

local GiantThings = {}

local function flower(folder: Instance, frame: CFrame, height: number, color: Color3)
	Kit.Box(folder, frame * CFrame.new(0, height / 2, 0), Vector3.new(0.25, height, 0.25), Palette.Leaves[1])
	Kit.Ball(folder, (frame * CFrame.new(0, height, 0)).Position, 0.8, color)
end

-- A lost boot, toe to the front. People a thumb high have moved in.
function GiantThings.OldBoot(folder: Instance, base: CFrame)
	local frame = base * CFrame.Angles(0, 0.9, 0)
	local function point(x: number, y: number, z: number): Vector3
		return (frame * CFrame.new(x, y, z)).Position
	end
	-- Sole
	Kit.Box(folder, frame * CFrame.new(0, 1, -2.5), Vector3.new(11, 2, 18), Palette.Rubber, SOLID)
	Kit.Disc(folder, frame * CFrame.new(0, 0, -11.5), 5.5, 2, Palette.Rubber, SOLID)
	Kit.Disc(folder, frame * CFrame.new(0, 0, 6.5), 5.9, 2.6, Palette.Rubber, SOLID)
	Kit.Box(folder, frame * CFrame.new(0, 2.15, -2.5), Vector3.new(10.4, 0.4, 18), Palette.Lace)
	Kit.Disc(folder, frame * CFrame.new(0, 1.95, -11.5), 5.2, 0.4, Palette.Lace)
	-- Foot: a barrel lying on a box, with a round toe cap
	Kit.Box(folder, frame * CFrame.new(0, 4, -3), Vector3.new(9.6, 3.6, 17), Palette.Leather, SOLID)
	Kit.Box(
		folder,
		frame * CFrame.new(0, 5.8, -3) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new(17, 9.6, 9.6),
		Palette.Leather,
		{ Shape = Enum.PartType.Cylinder, Collide = true, Shadow = true }
	)
	Kit.Disc(folder, frame * CFrame.new(0, 2.2, -11.5), 4.95, 2.4, Palette.LeatherDark, SOLID)
	Kit.Ball(folder, point(0, 4.6, -11.5), 4.95, Palette.LeatherDark, { Shadow = true })
	-- Shaft, with a turned-over cuff and a dark inside
	Kit.Disc(folder, frame * CFrame.new(0, 2.2, 6), 5.4, 16, Palette.Leather, SOLID)
	Kit.Box(folder, frame * CFrame.new(0, 9, 11.2), Vector3.new(1.6, 13, 0.7), Palette.LeatherDark)
	Kit.Disc(
		folder,
		frame * CFrame.new(0, 17, 6) * CFrame.Angles(0.05, 0, 0),
		6.1,
		2.6,
		Palette.Lace,
		{ Shadow = true }
	)
	Kit.Disc(folder, frame * CFrame.new(0, 19.5, 6) * CFrame.Angles(0.05, 0, 0), 4.9, 0.25, Palette.Ink)
	-- Tongue and laces
	Kit.Box(
		folder,
		frame * CFrame.new(0, 17.6, 0.6) * CFrame.Angles(0.28, 0, 0),
		Vector3.new(5, 8, 0.9),
		Palette.LeatherDark
	)
	local rows = { { 10.2, -7.6 }, { 10.4, -4.6 }, { 10.9, -1.6 }, { 13.2, 0 }, { 15.6, 0 } }
	for index = 1, #rows - 1 do
		local low, high = rows[index], rows[index + 1]
		for _, side in { -1, 1 } do
			Kit.Beam(
				folder,
				point(side * 2.4, low[1], low[2]),
				point(-side * 2.4, high[1], high[2]),
				0.55,
				Palette.Lace
			)
		end
	end
	for _, side in { -1, 1 } do
		-- One loop of the bow each, and an end that hangs down to the ground like a rope
		Kit.Beam(folder, point(0, 16, -0.6), point(side * 3.6, 17.2, -1.6), 0.6, Palette.Lace)
		Kit.Beam(folder, point(side * 3.6, 17.2, -1.6), point(side * 3.2, 14.8, -1.6), 0.6, Palette.Lace)
		Kit.Beam(folder, point(side * 3.2, 14.8, -1.6), point(0, 16, -0.6), 0.6, Palette.Lace)
	end
	Kit.Beam(folder, point(2.6, 15.6, 0), point(6.6, 9, -1), 0.45, Palette.Lace)
	Kit.Beam(folder, point(6.6, 9, -1), point(7, 0.3, -2), 0.45, Palette.Lace)
	-- Somebody lives here
	for _, side in { -1, 1 } do
		Kit.Box(folder, frame * CFrame.new(side * 5.3, 9.5, 6), Vector3.new(0.5, 1.8, 1.4), Palette.Glow, LIT)
		Kit.Box(folder, frame * CFrame.new(side * 5.3, 13.6, 5), Vector3.new(0.5, 1.8, 1.4), Palette.Glow, LIT)
		Kit.Box(folder, frame * CFrame.new(side * 5.6, 10.7, 6), Vector3.new(0.9, 0.4, 2.2), Palette.Roof)
	end
	Kit.Box(folder, frame * CFrame.new(-4.95, 4.3, -1), Vector3.new(0.5, 3, 2), Palette.Roof, TWIG)
	Kit.Box(folder, frame * CFrame.new(-5.6, 6.1, -1), Vector3.new(1.8, 0.4, 3), Palette.Lace)
	for step = 0, 2 do
		Kit.Box(
			folder,
			frame * CFrame.new(-6 - step * 0.9, 1.9 - step * 0.7, -1),
			Vector3.new(0.9, 0.6, 2.2),
			Palette.Path,
			TWIG
		)
	end
	-- Moss, and a small garden in the top
	Kit.Box(
		folder,
		frame * CFrame.new(2.4, 9.6, -5) * CFrame.Angles(0, 0.4, -0.45),
		Vector3.new(4, 0.6, 5),
		Palette.Moss,
		FUZZ
	)
	for index = 1, 3 do
		local angle = index * 2.1
		Kit.Ball(
			folder,
			point(math.cos(angle) * 2.6, 19.8, 6 + math.sin(angle) * 2.6),
			2.3,
			Palette.Leaves[index],
			FUZZ
		)
		flower(
			folder,
			frame * CFrame.new(math.cos(angle + 1) * 3, 19.5, 6 + math.sin(angle + 1) * 3),
			4 + index * 0.5,
			Palette.Flowers[index]
		)
	end
end

local function cup(folder: Instance, foot: CFrame, color: Color3)
	Kit.Disc(folder, foot, 3.3, 0.45, color)
	Kit.Disc(folder, foot * CFrame.new(0, 0.45, 0), 1.6, 0.6, color)
	Kit.Disc(folder, foot * CFrame.new(0, 1, 0), 2.3, 2.6, color, { Shadow = true })
	Kit.Disc(folder, foot * CFrame.new(0, 3.55, 0), 1.95, 0.12, Palette.Tea)
	for _, bar in { { 2.9, 2.9, 1.3, 0.5 }, { 3.4, 2.3, 0.5, 1.7 }, { 2.9, 1.7, 1.3, 0.5 } } do
		Kit.Box(folder, foot * CFrame.new(bar[1], bar[2], 0), Vector3.new(bar[3], bar[4], 0.6), color)
	end
end

function GiantThings.TeaTable(folder: Instance, base: CFrame)
	local top = 7
	Kit.Disc(folder, base * CFrame.new(0, -1.7, 0), 25, 2, Palette.HillTop, FUZZ)
	for index = 1, 3 do
		local turn = base * CFrame.Angles(0, index * 2.1, 0)
		Kit.Box(
			folder,
			turn * CFrame.new(0, 2.4, -7) * CFrame.Angles(0, 0.3, 0.06),
			Vector3.new(4.5, 5.8, 3.6),
			Palette.RuinDark,
			STONE
		)
	end
	Kit.Disc(folder, base * CFrame.new(0, top - 1.9, 0), 11.6, 1.9, Palette.Ruin, STONE)
	Kit.Disc(folder, base * CFrame.new(1.5, top - 1.6, 1), 11.4, 1.2, Palette.RuinDark, STONE)
	-- A runner across the table
	Kit.Box(folder, base * CFrame.new(0, top + 0.05, 0), Vector3.new(6, 0.15, 21), Palette.China[3])
	for _, side in { -1, 1 } do
		Kit.Box(folder, base * CFrame.new(0, top + 0.06, side * 8.6), Vector3.new(6, 0.18, 1), Palette.China[1])
	end

	-- Round stones to sit on, one for each guest, a cup in front of every one
	for index = 0, 3 do
		local seat = base * CFrame.Angles(0, math.pi / 4 + index * math.pi / 2, 0) * CFrame.new(0, 0, -18.5)
		Kit.Disc(folder, seat * CFrame.new(0, -0.5, 0), 5, 3, Palette.Rock, STONE)
		Kit.Disc(folder, seat * CFrame.new(0, 2.5, 0), 4.5, 0.7, Palette.China[index % 4 + 1], { Collide = true })
		if index < 3 then
			cup(
				folder,
				base
					* CFrame.Angles(0, math.pi / 4 + index * math.pi / 2, 0)
					* CFrame.new(0, top, -7.4)
					* CFrame.Angles(0, index, 0),
				Palette.China[index + 2]
			)
		end
	end
	-- The fourth cup fell over; the tea dried long ago
	local spilt = base * CFrame.Angles(0, math.pi / 4 + 3 * math.pi / 2, 0) * CFrame.new(0, top, -7.4)
	Kit.Disc(folder, spilt * CFrame.new(0, 2.25, 0) * CFrame.Angles(math.pi / 2, 0, 0.4), 2.25, 2.8, Palette.China[1])
	Kit.Disc(folder, spilt * CFrame.new(0, 0.05, 2), 2.6, 0.1, Palette.Tea)

	-- Teapot
	local pot = base * CFrame.new(0, top, 0) * CFrame.Angles(0, 0.7, 0)
	local china = Palette.China[1]
	local function spot(x: number, y: number): Vector3
		return (pot * CFrame.new(x, y, 0)).Position
	end
	Kit.Disc(folder, pot, 2.6, 0.7, Palette.China[2])
	Kit.Ball(folder, spot(0, 3.8), 3.7, china, { Shadow = true })
	Kit.Disc(folder, pot * CFrame.new(0, 3.3, 0), 3.78, 0.9, Palette.China[2])
	Kit.Disc(folder, pot * CFrame.new(0, 7, 0), 2, 0.6, Palette.China[2])
	Kit.Ball(folder, spot(0, 8.2), 0.8, china)
	Kit.Beam(folder, spot(3, 3), spot(5.4, 5), 1.3, china)
	Kit.Beam(folder, spot(5.2, 4.7), spot(6.3, 7), 0.95, china)
	Kit.Beam(folder, spot(-3, 5.4), spot(-5.4, 5.6), 0.7, china)
	Kit.Beam(folder, spot(-5.4, 5.8), spot(-5.4, 2.8), 0.7, china)
	Kit.Beam(folder, spot(-5.4, 2.9), spot(-3, 2.2), 0.7, china)
	-- Sugar, a biscuit with a bite out of it, and a spoon
	for index = 0, 2 do
		Kit.Box(
			folder,
			base * CFrame.new(-6 + index * 1.3, top + 0.6, 0.6 + (index % 2) * 1.1) * CFrame.Angles(0, index, 0),
			Vector3.one * 1.1,
			Palette.Snow
		)
	end
	Kit.Disc(folder, base * CFrame.new(7.2, top, -0.4), 2, 0.7, Palette.Path)
	for chip = 1, 3 do
		Kit.Ball(
			folder,
			(base * CFrame.new(7.2 + math.cos(chip * 2) * 1.1, top + 0.7, -0.4 + math.sin(chip * 2) * 1.1)).Position,
			0.35,
			Palette.Tea
		)
	end
	Kit.Box(
		folder,
		base * CFrame.new(-4.6, top + 0.15, 5.2) * CFrame.Angles(0, 0.5, 0),
		Vector3.new(0.5, 0.2, 4),
		Palette.Bronze
	)
end

-- Stands a little off the middle of the summit, away from where the two paths come up. `base` is that middle.
function GiantThings.SummitChair(folder: Instance, base: CFrame)
	local angle = math.rad(70)
	local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local at = base.Position + out * 13.5
	local frame = CFrame.lookAt(at, at + out)
	local seat = 5.2
	for _, side in { -1, 1 } do
		Kit.Box(folder, frame * CFrame.new(side * 5, 4.2, -3.6), Vector3.new(1.5, 8.6, 1.5), Palette.Trunk, WOOD)
		Kit.Box(folder, frame * CFrame.new(side * 5, 9.4, 4), Vector3.new(1.5, 19, 1.5), Palette.Trunk, WOOD)
		Kit.Box(folder, frame * CFrame.new(side * 5, 8.8, 0), Vector3.new(2.2, 1, 9), Palette.Fence, WOOD)
		Kit.Ball(folder, (frame * CFrame.new(side * 5, 19.6, 4)).Position, 1.4, Palette.Bronze, SOLID)
	end
	Kit.Box(folder, frame * CFrame.new(0, seat - 1, 0), Vector3.new(9.6, 1.2, 8.6), Palette.Fence, WOOD)
	Kit.Box(folder, frame * CFrame.new(0, seat, -0.3), Vector3.new(8.4, 1, 7.6), Palette.China[3], SOLID)
	for slat = -1, 1 do
		Kit.Box(folder, frame * CFrame.new(slat * 2.8, 11.4, 4.2), Vector3.new(2, 12, 0.8), Palette.Fence, WOOD)
	end
	Kit.Box(folder, frame * CFrame.new(0, 17.4, 4.2), Vector3.new(10, 2.2, 1.1), Palette.Trunk, WOOD)
	-- A heart cut out of the top rail, and snow on everything that lies flat
	Kit.Box(
		folder,
		frame * CFrame.new(0, 17.4, 3.6) * CFrame.Angles(0, 0, math.pi / 4),
		Vector3.new(1.2, 1.2, 0.3),
		Palette.Roof
	)
	local snow: Kit.Props = { Material = Enum.Material.Snow }
	Kit.Box(folder, frame * CFrame.new(1, 18.9, 4.2), Vector3.new(7, 0.9, 1.6), Palette.Snow, snow)
	Kit.Box(folder, frame * CFrame.new(-5, 9.6, 1.6), Vector3.new(2.4, 0.7, 4.4), Palette.Snow, snow)
	-- A blanket over one arm, and a mug somebody means to come back for
	Kit.Box(folder, frame * CFrame.new(5, 9.45, -1), Vector3.new(2.6, 0.4, 5), Palette.Elders[1])
	Kit.Box(folder, frame * CFrame.new(6.2, 7.2, -1), Vector3.new(0.4, 4.8, 5), Palette.Elders[1])
	for stripe = -1, 1 do
		Kit.Box(folder, frame * CFrame.new(6.3, 7.2, -1 + stripe * 1.6), Vector3.new(0.4, 4.6, 0.5), Palette.Snow)
	end
	Kit.Disc(folder, frame * CFrame.new(-5, 9.3, -3), 0.9, 1.7, Palette.China[2])
	Kit.Disc(folder, frame * CFrame.new(-5, 10.95, -3), 0.7, 0.12, Palette.Tea)
	-- A footstool of packed snow
	Kit.Disc(folder, frame * CFrame.new(3, -0.5, -5.6), 1.6, 2, Palette.Snow, { Material = Enum.Material.Snow })
end

function GiantThings.HatStump(folder: Instance, base: CFrame)
	local high = 8.5
	Kit.Disc(folder, base * CFrame.new(0, -1.7, 0), 19, 2, Palette.Litter, FUZZ)
	Kit.Disc(folder, base * CFrame.new(0, -1, 0), 9, high + 1, Palette.Trunk, WOOD)
	Kit.Disc(folder, base * CFrame.new(0, high, 0), 8.5, 0.3, Palette.Path, TWIG)
	for ring = 1, 3 do
		Kit.Disc(
			folder,
			base * CFrame.new(-0.6, high + 0.25 + ring * 0.05, -0.4),
			8.2 - ring * 2,
			0.1,
			if ring % 2 == 1 then Palette.Fence else Palette.Path
		)
	end
	for index = 1, 7 do
		local turn = base * CFrame.Angles(0, index * 0.9 + 0.35, 0)
		Kit.Beam(
			folder,
			(turn * CFrame.new(0, 5.2, -8.2)).Position,
			(turn * CFrame.new(0, -0.2, -13.4)).Position,
			2.6,
			Palette.Trunk,
			TWIG
		)
	end
	-- The knots make a face, and it looks pleased with the hat
	for _, side in { -1, 1 } do
		local eye = base * CFrame.Angles(0, side * 0.3, 0) * CFrame.new(0, 5.4, -8.7) * CFrame.Angles(math.pi / 2, 0, 0)
		Kit.Disc(folder, eye, 1.1, 0.7, Palette.LeatherDark)
		Kit.Disc(folder, eye * CFrame.new(0.1, -0.15, 0), 0.55, 0.7, Palette.Ink)
		Kit.Box(
			folder,
			base * CFrame.Angles(0, side * 0.12, 0) * CFrame.new(0, 2.6, -9) * CFrame.Angles(0, 0, side * -0.35),
			Vector3.new(2.4, 0.5, 0.7),
			Palette.LeatherDark
		)
	end
	-- The hat, tipped over one eye: brim, crown, band and a feather
	local hat = base * CFrame.new(1.2, high + 0.9, 0.8) * CFrame.Angles(0.1, 0, -0.16)
	Kit.Disc(folder, hat, 11.5, 0.9, Palette.Hat, { Shadow = true, Collide = true })
	Kit.Disc(folder, hat * CFrame.new(0, 0.9, 0), 6.7, 2, Palette.HatBand, { Shadow = true })
	Kit.Disc(folder, hat * CFrame.new(0, 2.9, 0), 6.4, 3.4, Palette.Hat, { Shadow = true })
	Kit.Disc(folder, hat * CFrame.new(0, 6.3, 0), 5.9, 2.4, Kit.Shade(Palette.Hat, 0.06), { Shadow = true })
	Kit.Disc(folder, hat * CFrame.new(0, 8.7, 0), 5, 1, Kit.Shade(Palette.Hat, 0.12))
	Kit.Box(folder, hat * CFrame.new(-2, 1.9, -6.5), Vector3.new(2.6, 2.6, 0.7), Palette.Bronze)
	Kit.Box(folder, hat * CFrame.new(-2, 1.9, -6.7), Vector3.new(1.4, 1.4, 0.6), Palette.Hat)
	local quill = hat * CFrame.new(6.4, 2, 0) * CFrame.Angles(0.35, 0, -0.35)
	Kit.Box(folder, quill * CFrame.new(0, 5, 0), Vector3.new(0.4, 11, 0.4), Palette.Snow)
	for barb = 0, 3 do
		Kit.Box(
			folder,
			quill * CFrame.new(0, 3.8 + barb * 2, 0) * CFrame.Angles(0.5, 0, 0),
			Vector3.new(0.3, 2, 3.4 - math.abs(barb - 1) * 0.7),
			if barb % 2 == 0 then Palette.Roof else Palette.Elders[2]
		)
	end
	for index = 1, 4 do
		local angle = index * 1.7
		local foot = base * CFrame.new(math.cos(angle) * 15, 0.2, math.sin(angle) * 15)
		Kit.Disc(folder, foot, 0.5, 1.5 + index * 0.4, Palette.Fence)
		Kit.Disc(folder, foot * CFrame.new(0, 1.4 + index * 0.4, 0), 1.5, 0.8, Palette.Elders[index % 3 + 1])
	end
end

type Marble = { X: number, Z: number, Radius: number, Glass: Color3, Core: Color3 }

function GiantThings.MarbleRing(folder: Instance, base: CFrame)
	local rgb = Color3.fromRGB
	local marbles: { Marble } = {
		{ X = 2, Z = -1, Radius = 5.6, Glass = rgb(108, 190, 240), Core = Palette.HatBand },
		{ X = -8.5, Z = 5, Radius = 3.8, Glass = rgb(122, 212, 150), Core = Palette.Snow },
		{ X = -6, Z = -9, Radius = 3.4, Glass = rgb(244, 130, 116), Core = Palette.Elders[1] },
		{ X = 10, Z = 7.5, Radius = 3.2, Glass = rgb(178, 142, 240), Core = Palette.Elders[2] },
		{ X = 3, Z = 12, Radius = 2.7, Glass = rgb(250, 206, 96), Core = Palette.Roof },
		{ X = 12.5, Z = -7, Radius = 2.5, Glass = rgb(130, 224, 224), Core = Palette.China[2] },
		{ X = -14.5, Z = -2, Radius = 2.6, Glass = rgb(250, 160, 190), Core = Palette.Snow },
	}
	Kit.Disc(folder, base * CFrame.new(0, -1.7, 0), 20.5, 2, Palette.Path, { Material = Enum.Material.Sand })
	-- The line they drew with a stick
	local count = 22
	for index = 1, count do
		local turn = base * CFrame.Angles(0, index * 2 * math.pi / count, 0)
		Kit.Box(folder, turn * CFrame.new(0, 0.4, -20.8), Vector3.new(6.1, 1, 1.4), Palette.Sand, {
			Material = Enum.Material.Sand,
		})
	end
	local function marble(entry: Marble)
		local center = (base * CFrame.new(entry.X, entry.Radius + 0.25, entry.Z)).Position
		-- Glass with a cat's eye inside: two crossed discs
		for blade, color in { entry.Core, Palette.Snow } do
			local thin = entry.Radius * (if blade == 1 then 0.3 else 0.16)
			Kit.Disc(
				folder,
				CFrame.new(center)
					* CFrame.Angles(entry.X * 0.3, entry.Z, blade * math.pi / 2)
					* CFrame.new(0, -thin / 2, 0),
				entry.Radius * 0.8,
				thin,
				color
			)
		end
		Kit.Ball(folder, center, entry.Radius, entry.Glass, {
			Name = "Marble",
			Material = Enum.Material.Glass,
			Transparency = 0.4,
			Collide = true,
			Shadow = true,
		})
	end
	for _, entry in marbles do
		marble(entry)
	end
	-- The shooter came from outside the ring; its track is still there
	marble({ X = 14, Z = -21, Radius = 4.2, Glass = rgb(255, 184, 92), Core = Palette.Hat })
	for index = 1, 3 do
		Kit.Box(
			folder,
			base * CFrame.new(14 + index * 1.1, 0.1, -21 - index * 1.5) * CFrame.Angles(0, -0.63, 0),
			Vector3.new(1.2, 0.35, 1),
			Palette.Path
		)
	end
end

return table.freeze(GiantThings)
