--!strict
-- More of the Frostcrown: the crown of ice horns round the beacon, frozen waterfalls, the crystal ribs of an old giant,
-- the camps of a lost expedition and drifts of blown snow.
local World = script.Parent.Parent
local Field = require(World.Field)
local FrostThings = require(script.Parent.FrostThings)
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local RedCraft = require(script.Parent.RedCraft)

local C = FrostThings.Colors
local Gem = Palette.Crystals[2]

local FrostMore = {}

local SNOW: Kit.Props = { Name = "Snow", Material = Enum.Material.Snow }
local ICE: Kit.Props = { Name = "Ice", Material = Enum.Material.Ice, Transparency = 0.12, Shadow = true }
local ICE_SOLID: Kit.Props =
	{ Name = "Ice", Material = Enum.Material.Ice, Transparency = 0.12, Shadow = true, Collide = true }
local GLOW: Kit.Props = { Name = "Gem", Material = Enum.Material.Neon }

-- Seven horns of ice that lean out round the beacon and bend up again: the crown the mountain is named for.
-- 21 parts, always loaded with the beacon.
function FrostMore.Crown(model: Instance, foot: Vector3)
	for index = 0, 6 do
		local size = if index % 2 == 0 then 1.35 else 1.02
		local low = CFrame.new(foot)
			* CFrame.Angles(0, index * math.pi * 2 / 7 + 0.3, 0)
			* CFrame.new(0, -6, -17)
			* CFrame.Angles(-0.5, 0, 0)
		Kit.Box(model, low * CFrame.new(0, 17 * size, 0), Vector3.new(13, 34 * size, 11), C.IceDeep, ICE_SOLID)
		local mid = low * CFrame.new(0, 32 * size, 0) * CFrame.Angles(0.3, 0, 0)
		Kit.Box(model, mid * CFrame.new(0, 12 * size, 0), Vector3.new(10, 26 * size, 8.5), C.Ice, ICE)
		local tip = mid * CFrame.new(0, 23 * size, 0) * CFrame.Angles(0.28, 0, 0)
		Kit.Box(model, tip * CFrame.new(0, 9 * size, 0), Vector3.new(6.5, 20 * size, 5.5), C.IcePale, ICE)
	end
end

-- A waterfall that froze on its way down a wall, with a round lip above and a frozen pool below. 8 parts.
function FrostMore.Fall(folder: Instance, top: Vector3, bottom: Vector3, wide: number, dice: Kit.Dice)
	local long = (bottom - top).Magnitude
	local way = CFrame.lookAt((top + bottom) / 2, bottom)
	local ice: Kit.Props = { Name = "Ice", Material = Enum.Material.Ice, Shadow = true }
	Kit.Box(folder, way * CFrame.new(0, 2, 0), Vector3.new(wide, 6, long + 8), C.IcePale, ice)
	for _, side in { -1, 1 } do
		Kit.Box(
			folder,
			way * CFrame.new(side * wide * dice.Range(0.18, 0.28), 4, dice.Range(-3, 3)),
			Vector3.new(wide * dice.Range(0.22, 0.34), 6, long * dice.Range(0.7, 0.9)),
			if side == 1 then C.Ice else C.IceDeep,
			ice
		)
	end
	local lip =
		Kit.Box(folder, way.Rotation + (top + Vector3.new(0, 1, 0)), Vector3.new(wide + 6, 11, 11), Palette.Snow, SNOW)
	lip.Shape = Enum.PartType.Cylinder
	Kit.Drum(
		folder,
		bottom - Vector3.new(0, 3, 0),
		wide * 0.85,
		4,
		C.Ice,
		{ Name = "Ice", Material = Enum.Material.Ice }
	)
	for index = -1, 1 do
		local across = way.RightVector * index * wide * 0.36
		Kit.Ball(folder, bottom + across + Vector3.new(0, 1, 0), wide * dice.Range(0.2, 0.3), C.IcePale, ice)
	end
end

-- The rib cage of a giant who lay down here long ago; the cold turned the bones to crystal. `base` is on the ground,
-- the spine along its Z. Tall enough to look into, not solid: 26 parts.
function FrostMore.Ribs(folder: Instance, base: CFrame, dice: Kit.Dice)
	local function ground(x: number, z: number, up: number): Vector3
		local at = base * Vector3.new(x, 0, z)
		return Field.At(at.X, at.Z) + Vector3.new(0, up, 0)
	end
	Kit.Beam(folder, ground(0, -44, 0), ground(0, 44, 0), 7, C.IcePale, ICE)
	for index = -2, 2 do
		local z = index * 17
		local size = 1 - math.abs(index) * 0.13
		Kit.Ball(folder, ground(0, z, 2), 5.5 * size, Palette.Snow, SNOW)
		for _, side in { -1, 1 } do
			local lean = dice.Range(-3, 3)
			local foot = ground(side * 25 * size, z, -4)
			local knee = ground(side * 29 * size, z + lean, 24 * size)
			local tip = ground(side * 11 * size, z + lean * 2, 44 * size)
			Kit.Beam(folder, foot, knee, 7.5 * size, C.Ice, ICE)
			Kit.Beam(folder, knee, tip, 5.5 * size, if index == 0 then Gem else C.IcePale, ICE)
		end
	end
end

-- Four tiny tents round a fire that somehow still burns, a flag, a sled. Ankle high. 13 parts.
function FrostMore.Camp(folder: Instance, x: number, z: number, dice: Kit.Dice)
	local middle = Field.At(x, z)
	local start = dice.Range(0, 6)
	for index = 1, 4 do
		local angle = start + index * 1.45
		local frame = Field.Frame(x + math.cos(angle) * 8, z + math.sin(angle) * 8, angle, 0)
			* CFrame.Angles(0, dice.Range(-0.4, 0.4), 0)
		-- The fourth one fell in and is half under snow
		local sunk = if index == 4 then -1.8 else 0
		local color = C.Flags[(index % 4) + 1]
		for _, side in { -1, 1 } do
			Kit.Box(
				folder,
				frame * CFrame.new(side * 1.5, 2.1 + sunk, 0) * CFrame.Angles(0, 0, side * 0.62),
				Vector3.new(0.5, 5.4, 6),
				if side == 1 then color else Kit.Shade(color, -0.12),
				{ Name = "Tent", Material = Enum.Material.Fabric }
			)
		end
	end
	local fire = Kit.Ball(
		folder,
		middle + Vector3.new(0, 0.9, 0),
		1.1,
		C.Orange,
		{ Name = "Fire", Material = Enum.Material.Neon }
	)
	RedCraft.Light(fire, C.Warm, 22, 1.5)
	local pole = middle + Vector3.new(math.cos(start) * 3.5, 0, math.sin(start) * 3.5)
	Kit.Beam(folder, pole - Vector3.new(0, 1, 0), pole + Vector3.new(0, 11, 0), 0.5, C.WoodDark)
	Kit.Box(folder, CFrame.new(pole + Vector3.new(1.6, 9.6, 0)), Vector3.new(3.2, 2.2, 0.25), C.Flags[1])
	local sled = Field.Frame(x + math.cos(start + 3) * 13, z + math.sin(start + 3) * 13, start, 1)
	Kit.Box(folder, sled * CFrame.new(0, 0.5, 0), Vector3.new(5, 0.5, 2.2), C.Wood, { Material = Enum.Material.Wood })
	Kit.Box(folder, sled * CFrame.new(0.4, 1.5, 0), Vector3.new(2.6, 1.6, 1.8), Palette.Snow, SNOW)
end

-- Snow that the wind heaped up: a round back and a tail that points where the wind went. 2 parts.
function FrostMore.Drift(folder: Instance, at: Vector3, size: number, dice: Kit.Dice)
	Kit.Ball(folder, at - Vector3.new(0, size * 0.58, 0), size, Palette.Snow, SNOW)
	local out = size * dice.Range(0.8, 1.05)
	local tail = Field.At(at.X + out, at.Z + out * 0.35)
	Kit.Ball(folder, tail - Vector3.new(0, size * 0.42, 0), size * 0.62, Kit.Shade(Palette.Snow, -0.04), SNOW)
end

-- A gem the ice grew round: glows a little at the foot of a stand of crystals. 1 part.
function FrostMore.GemHeart(folder: Instance, at: Vector3, size: number, dice: Kit.Dice)
	Kit.Box(
		folder,
		CFrame.new(at + Vector3.new(0, size * 0.5, 0)) * CFrame.Angles(0.7, dice.Range(0, 3), 0.7),
		Vector3.one * size,
		Gem,
		GLOW
	)
end

return table.freeze(FrostMore)
