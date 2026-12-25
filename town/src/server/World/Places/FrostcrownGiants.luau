--!strict
-- Frostcrown: what giants left by the way in. A loaded sledge and a snowman, each with a warm lamp.
local World = script.Parent.Parent
local Field = require(World.Field)
local FrostThings = require(World.Places.FrostThings)
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local RedCraft = require(World.Places.RedCraft)

local C = FrostThings.Colors
local COAL = Color3.fromRGB(48, 46, 58)

local SNOW: Kit.Props = { Name = "Snow", Material = Enum.Material.Snow }
local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local GLOW: Kit.Props = { Name = "Light", Material = Enum.Material.Neon }

local Giants = {}

-- A giant's sledge with firewood on it and a lamp at its nose. 14 parts.
function Giants.Sledge(folder: Instance, at: Vector3, angle: number)
	local base = Field.Frame(at.X, at.Z, angle) * CFrame.new(0, 1, 0)
	for side = -1, 1, 2 do
		Kit.Box(folder, base * CFrame.new(side * 8, 0, 0), Vector3.new(2.4, 6, 44), C.Flags[1], { Shadow = true })
		Kit.Box(
			folder,
			base * CFrame.new(side * 8, 3.2, -24.5) * CFrame.Angles(0.9, 0, 0),
			Vector3.new(2.4, 2.4, 10),
			C.Flags[1]
		)
		Kit.Box(folder, base * CFrame.new(side * 8, 5, 6), Vector3.new(1.8, 7, 26), C.WoodDark, WOOD)
	end
	Kit.Box(
		folder,
		base * CFrame.new(0, 9, 4),
		Vector3.new(21, 1.8, 36),
		C.Wood,
		{ Material = Enum.Material.Wood, Shadow = true }
	)
	for index = 0, 2 do
		local log = base * CFrame.new((index - 1) * 5.6, 12.6 + (if index == 1 then 4.6 else 0), 6)
		Kit.Box(
			folder,
			log * CFrame.Angles(0, math.pi / 2, 0),
			Vector3.new(24, 5.4, 5.4),
			if index == 1 then C.Wood else C.WoodDark,
			{ Material = Enum.Material.Wood, Shape = Enum.PartType.Cylinder }
		)
	end
	Kit.Box(folder, base * CFrame.new(0, 16.4, 6), Vector3.new(15, 1.6, 20), Palette.Snow, SNOW)
	Kit.Beam(
		folder,
		(base * CFrame.new(0, 9, -13)).Position,
		(base * CFrame.new(0, 20, -19)).Position,
		1,
		C.WoodDark,
		WOOD
	)
	local lamp = Kit.Ball(folder, (base * CFrame.new(0, 18.4, -19)).Position, 2, C.Warm, GLOW)
	RedCraft.Light(lamp, C.Warm, 50, 2.4)
	Kit.Beam(folder, (base * CFrame.new(-8, 4, -27)).Position, (base * CFrame.new(-14, -1, -46)).Position, 0.7, C.Rope)
end

-- A snowman as tall as a golem, with a scarf, a lamp in one hand, and the ladder the tiny people built it with.
function Giants.Snowman(folder: Instance, at: Vector3, angle: number)
	local base = CFrame.new(at) * CFrame.Angles(0, angle, 0)
	local function point(x: number, y: number, z: number): Vector3
		return (base * CFrame.new(x, y, z)).Position
	end
	Kit.Ball(folder, point(0, 8, 0), 13, Palette.Snow, { Name = "Snow", Material = Enum.Material.Snow, Shadow = true })
	Kit.Ball(folder, point(0, 25, 0), 9.5, Palette.Snow, SNOW)
	Kit.Ball(folder, point(0, 38, 0), 6.6, Palette.Snow, SNOW)
	Kit.Drum(folder, point(0, 30.6, 0), 7.2, 2.6, C.Flags[1])
	Kit.Box(folder, base * CFrame.new(4.6, 26, -6.4) * CFrame.Angles(0, 0, 0.2), Vector3.new(3, 9, 1.4), C.Flags[1])
	Kit.Beam(folder, point(0, 38, -6), point(0, 37.4, -12.5), 1.5, C.Orange)
	Kit.Ball(folder, point(-2.4, 40.2, -5.6), 0.9, COAL)
	Kit.Ball(folder, point(2.4, 40.2, -5.6), 0.9, COAL)
	Kit.Drum(folder, point(0, 43.6, 0), 4.6, 5.4, C.StoneDark)
	Kit.Beam(folder, point(-8, 27, 0), point(-19, 33, -3), 0.9, C.WoodDark, WOOD)
	Kit.Beam(folder, point(8, 27, 0), point(18, 24, -6), 0.9, C.WoodDark, WOOD)
	local lamp = Kit.Ball(folder, point(18, 21.6, -6), 1.8, C.Warm, GLOW)
	RedCraft.Light(lamp, C.Warm, 54, 2.4)
	Kit.Box(
		folder,
		base * CFrame.new(-7, 5.5, -11.5) * CFrame.Angles(-0.42, 0.3, 0),
		Vector3.new(1.6, 13, 0.4),
		C.Wood,
		WOOD
	)
end

return table.freeze(Giants)
