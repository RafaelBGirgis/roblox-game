--!strict
-- Discoveries that other giants left lying about: a boot, a tea table, a chair, a hat and a game of marbles.
-- Every builder gets a frame on the ground whose front (-Z) looks towards the meadow.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local Models = require(game:GetService("ReplicatedStorage").Shared.Models)

local WOOD: Kit.Props = { Material = Enum.Material.Wood, Collide = true, Shadow = true }
local TWIG: Kit.Props = { Material = Enum.Material.Wood }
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

-- One model: the slab on its three stones, the runner, the pot, four cups (one fell over) and the seats around it.
function GiantThings.TeaTable(folder: Instance, base: CFrame)
	local top = 7
	Kit.Disc(folder, base * CFrame.new(0, -1.7, 0), 25, 2, Palette.HillTop, FUZZ)
	Models.Place(folder, "WorldMarks", "TeaTable", base, 1, { Shadow = true, Name = "TeaTable" })
	local solid: Kit.Props = { Collide = true, Transparency = 1 }
	Kit.Disc(folder, base * CFrame.new(0, top - 1.9, 0), 11.6, 1.9, Palette.Ruin, solid)
	for index = 0, 3 do
		local seat = base * CFrame.Angles(0, math.pi / 4 + index * math.pi / 2, 0) * CFrame.new(0, 0, -18.5)
		Kit.Disc(folder, seat * CFrame.new(0, -0.5, 0), 4.6, 3.6, Palette.Rock, solid)
	end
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

-- One model: the stump with its pleased face, the hat tipped over one eye, and the toadstools around it.
function GiantThings.HatStump(folder: Instance, base: CFrame)
	local high = 8.5
	Kit.Disc(folder, base * CFrame.new(0, -1.7, 0), 19, 2, Palette.Litter, FUZZ)
	Models.Place(folder, "WorldMarks", "HatStump", base, 1, { Shadow = true, Name = "HatStump" })
	local solid: Kit.Props = { Collide = true, Transparency = 1 }
	Kit.Disc(folder, base * CFrame.new(0, -1, 0), 9, high + 1, Palette.Trunk, solid)
	local hat = base * CFrame.new(1.2, high + 0.9, 0.8) * CFrame.Angles(0.1, 0, -0.16)
	Kit.Disc(folder, hat, 11.5, 0.9, Palette.Hat, solid)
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
