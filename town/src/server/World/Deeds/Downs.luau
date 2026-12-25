--!strict
-- What stands at the deeds of the Windy Downs, for everybody: the state before anybody helped. client/Deeds/Downs moves
-- and shows the named things for the one who does the deed. Nothing here is solid; about 130 parts.
local World = script.Parent.Parent
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Field = require(World.Field)
local Kit = require(World.Kit)
local Types = require(ReplicatedStorage.Shared.Config.Deeds.Types)
local WeatherConfig = require(ReplicatedStorage.Shared.Config.WeatherConfig)

local rgb = Color3.fromRGB
-- Its own paints, near those of Places/DownsThings, so that this file stands alone
local COLORS = {
	Hay = rgb(236, 196, 96),
	HayEnd = rgb(212, 164, 74),
	Wood = rgb(142, 98, 66),
	Cloth = rgb(255, 250, 236),
	Plaster = rgb(250, 240, 218),
	Face = rgb(74, 62, 66),
	Wool = rgb(255, 252, 244),
	Stone = { rgb(178, 170, 156), rgb(194, 186, 168) },
	Roofs = { rgb(206, 94, 74), rgb(86, 132, 158), rgb(196, 132, 62) },
	Kites = { rgb(236, 88, 82), rgb(72, 158, 214), rgb(255, 196, 64), rgb(122, 192, 96) },
}
local WIND = WeatherConfig.WindWay.Unit
local HAY: Kit.Props = { Material = Enum.Material.Grass }
local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local CLOTH: Kit.Props = { Material = Enum.Material.Fabric }
local SMALL = 0.4 -- a haystack that the wind has been at, of a whole one

-- About 4 studs long at size 1, looking along the frame's -Z.
local function sheep(parent: Instance, frame: CFrame, size: number)
	Kit.Box(parent, frame * CFrame.new(0, 0.55 * size, 0), Vector3.new(1.3, 1.3, 2.4) * size, COLORS.Face)
	Kit.Ball(parent, (frame * CFrame.new(0, 1.95 * size, 0.75 * size)).Position, 1.35 * size, COLORS.Wool, HAY)
	Kit.Ball(parent, (frame * CFrame.new(0, 2.05 * size, -0.6 * size)).Position, 1.25 * size, COLORS.Wool, HAY)
	Kit.Box(
		parent,
		frame * CFrame.new(0, 2.7 * size, -2.05 * size) * CFrame.Angles(-0.25, 0, 0),
		Vector3.new(0.95, 1.05, 1.5) * size,
		COLORS.Face
	)
end

-- A diamond with a tail that streams downwind; `frame` is its middle.
local function kite(parent: Instance, frame: CFrame, size: number)
	local flat = frame * CFrame.Angles(0, 0, math.pi / 4)
	Kit.Box(parent, flat, Vector3.new(size, size, 0.4), COLORS.Kites[1], CLOTH)
	Kit.Box(
		parent,
		flat * CFrame.new(size / 4, size / 4, 0),
		Vector3.new(size / 2, size / 2, 0.6),
		COLORS.Kites[3],
		CLOTH
	)
	Kit.Box(
		parent,
		flat * CFrame.new(-size / 4, -size / 4, 0),
		Vector3.new(size / 2, size / 2, 0.6),
		COLORS.Kites[3],
		CLOTH
	)
	local from = (frame * CFrame.new(0, -size * 0.7, 0)).Position
	for bow = 1, 2 do
		local to = from + (WIND + Vector3.new(0, if bow == 1 then -0.2 else -0.8, 0)).Unit * size * 0.7
		Kit.Beam(parent, from, to, size * 0.1, COLORS.Kites[if bow == 1 then 2 else 4], CLOTH)
		from = to
	end
end

local function hidden(name: string, material: Enum.Material?): Kit.Props
	return { Name = name, Material = material or Enum.Material.SmoothPlastic, Transparency = 1 }
end

-- A stack yard downwind of where the golem shall stand: four low stacks, straw on its way out, a hurdle.
local function yard(parent: Instance, name: string, step: Types.Step, dice: Kit.Dice)
	local folder = Kit.Folder(parent, name)
	local cx, cz = step.X + WIND.X * 20, step.Z + WIND.Z * 20
	for index = 1, 4 do
		local angle = index * math.pi / 2 + 0.6
		local foot = Field.At(cx + math.cos(angle) * 8, cz + math.sin(angle) * 8)
		local stack = Kit.Folder(folder, "Stack")
		stack:SetAttribute("Foot", foot)
		Kit.Drum(stack, foot, 3.4, 4.4, COLORS.Hay, HAY)
		Kit.Ball(stack, foot + Vector3.new(0, 4.6, 0), 3.5, Kit.Shade(COLORS.Hay, 0.1), HAY)
		Kit.Box(
			stack,
			CFrame.new(foot + Vector3.new(0, 10.6, 0)) * CFrame.Angles(0, 0.8, 0),
			Vector3.new(0.5, 2.2, 3.4),
			COLORS.Kites[(index % 4) + 1],
			hidden("Flag", Enum.Material.Fabric)
		)
		Kit.Grow(stack, foot, SMALL)
		-- What the wind is carrying off
		local out = dice.Range(9, 20)
		local from = foot + WIND * out + Vector3.new(0, dice.Range(2, 6), 0)
		Kit.Beam(folder, from, from + WIND * 3.4 + Vector3.new(0, 0.8, 0), 0.7, COLORS.HayEnd, { Name = "Straw" })
	end
	local side = Vector3.new(-WIND.Z, 0, WIND.X)
	for _, way in { -1, 1 } do
		local a = Field.At(cx + side.X * 15 * way, cz + side.Z * 15 * way)
		local b = Field.At(cx + side.X * 5 * way - WIND.X * 10, cz + side.Z * 5 * way - WIND.Z * 10)
		Kit.Beam(folder, a + Vector3.yAxis * 1.4, b + Vector3.yAxis * 1.4, 1.1, COLORS.Wood, WOOD)
	end
end

local Builders: { [string]: (folder: Folder, deed: Types.Deed, dice: Kit.Dice) -> () } = {}

function Builders.DownsWindbreak(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	yard(folder, "Yard1", deed.Steps[1], dice)
	yard(folder, "Yard2", deed.Steps[2], dice)
end

-- A round floor of pale stone with sheaves standing on it; the heap and the sacks come with the stomping.
function Builders.DownsThresh(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local step = deed.Steps[1]
	local frame = Field.Frame(step.X, step.Z, 0, 0)
	Kit.Disc(folder, frame * CFrame.new(0, -0.6, 0), 22, 1, COLORS.Stone[2], { Material = Enum.Material.Cobblestone })
	Kit.Disc(folder, frame * CFrame.new(0, -0.5, 0), 15, 1, COLORS.Plaster, { Material = Enum.Material.Sand })
	for index = 1, 8 do
		local angle, out = index * 2.4, 4 + (index % 3) * 4.5
		local foot = (frame * CFrame.new(math.cos(angle) * out, 0.4, math.sin(angle) * out)).Position
		Kit.Drum(
			folder,
			foot,
			dice.Range(1.5, 2),
			dice.Range(5, 6.4),
			COLORS.Hay,
			{ Name = "Sheaf", Material = Enum.Material.Grass }
		):SetAttribute("Order", index)
	end
	local edge = (frame * CFrame.new(17, 0.4, -9)).Position
	Kit.Ball(
		folder,
		edge + Vector3.new(0, 0.6, 0),
		1.6,
		Color3.fromRGB(255, 222, 120),
		{ Name = "Heap", Material = Enum.Material.Sand }
	)
	for index = 1, 3 do
		local foot = (frame * CFrame.new(20 + (index % 2) * 3.4, 0.4, 2 + index * 4.2)).Position
		Kit.Drum(folder, foot, 1.7, 3.6, COLORS.Cloth, hidden("Sack", Enum.Material.Fabric))
		Kit.Ball(folder, foot + Vector3.new(0, 3.8, 0), 0.9, COLORS.Roofs[1], hidden("Sack", Enum.Material.Fabric))
	end
end

-- A pen of hurdles with its gate off, and six sheep who would rather be anywhere else.
function Builders.DownsRoundUp(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local gate = deed.Steps[#deed.Steps]
	local px, pz = gate.X, gate.Z + 34
	local radius, pieces = 16, 10
	for index = 1, pieces do
		local a = (index - 1) / pieces * math.pi * 2 - math.pi / 2 -- the first one looks north, at the gate
		local b = index / pieces * math.pi * 2 - math.pi / 2
		local from = Field.At(px + math.cos(a) * radius, pz + math.sin(a) * radius) + Vector3.yAxis * 1.6
		local to = Field.At(px + math.cos(b) * radius, pz + math.sin(b) * radius) + Vector3.yAxis * 1.6
		local last = index == pieces
		local rail =
			Kit.Beam(folder, from, to, 1, COLORS.Wood, if last then hidden("Gate", Enum.Material.Wood) else WOOD)
		rail.Size = Vector3.new(1.2, 4.4, rail.Size.Z + 0.8)
	end
	for index = 1, 6 do
		local angle = 0.5 + index * 0.9 -- round the west, the south and the east
		local out = dice.Range(32, 42)
		local home = Field.Frame(px + math.cos(angle) * out, pz + 8 + math.sin(angle) * out, dice.Range(0, 6), 0)
		local flockSheep = Kit.Folder(folder, "Sheep")
		sheep(flockSheep, home, 2.2)
		local inside = index * 2.4
		local pen = Field.At(px + math.cos(inside) * 8, pz + math.sin(inside) * 8)
		flockSheep:SetAttribute("Order", index)
		flockSheep:SetAttribute("Way", pen - home.Position)
	end
end

-- The kite on its stand on the hilltop, and the mast at the foot of the hill that it will fly from.
function Builders.DownsKite(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	local top, low = deed.Steps[1], deed.Steps[2]
	local at = Field.At(top.X + 14, top.Z + 6)
	for _, side in { -4, 4 } do
		Kit.Beam(folder, at + Vector3.new(side, 0, 0), at + Vector3.new(side * 0.6, 9, 0), 0.9, COLORS.Wood, WOOD)
	end
	local rest = Kit.Folder(folder, "RestKite")
	kite(rest, CFrame.new(at + Vector3.new(0, 9, 0.6)) * CFrame.Angles(-0.3, 0, 0), 9)

	local foot = Field.At(low.X - 30, low.Z - 30)
	Kit.Drum(folder, foot, 1.3, 26, COLORS.Wood, WOOD)
	Kit.Drum(folder, foot, 3.4, 2.4, COLORS.Stone[1], { Material = Enum.Material.Cobblestone })
	local sky = Kit.Folder(folder, "SkyKite")
	local high = foot + Vector3.new(0, 26, 0) + (WIND + Vector3.new(0, 1.5, 0)).Unit * 62
	kite(sky, CFrame.lookAt(high, high - WIND) * CFrame.Angles(-0.4, 0, 0), 15)
	Kit.Beam(sky, foot + Vector3.new(0, 26, 0), high, 0.45, COLORS.Cloth, CLOTH).Name = "String"
	for _, part in sky:GetChildren() do
		if part:IsA("BasePart") then
			part.Transparency = 1
		end
	end
end

-- Three warm shepherds round a bare hilltop, the blanket they will spread and the parasol they will leave behind.
function Builders.DownsShade(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local step = deed.Steps[1]
	local spot = Field.At(step.X + 24, step.Z - 20)
	local frame = Field.Frame(spot.X, spot.Z, 0.5, 0)
	Kit.Box(
		folder,
		frame * CFrame.new(0, 0.3, 0),
		Vector3.new(12, 0.5, 9),
		COLORS.Roofs[1],
		hidden("Blanket", Enum.Material.Fabric)
	)
	Kit.Box(
		folder,
		frame * CFrame.new(0, 0.4, 0),
		Vector3.new(4, 0.5, 9.2),
		COLORS.Cloth,
		hidden("Blanket", Enum.Material.Fabric)
	)
	local pole = spot + Vector3.new(5, 0, 5)
	Kit.Drum(folder, pole, 0.4, 9, COLORS.Wood, hidden("Parasol", Enum.Material.Wood))
	Kit.Drum(folder, pole + Vector3.new(0, 8, 0), 6.5, 0.9, COLORS.Kites[3], hidden("Parasol", Enum.Material.Fabric))
	Kit.Drum(folder, pole + Vector3.new(0, 8.7, 0), 3.4, 0.9, COLORS.Kites[1], hidden("Parasol", Enum.Material.Fabric))
	for index = 1, 3 do
		local angle = index * 2.1 + 0.4
		local home = Field.At(step.X + math.cos(angle) * 40, step.Z + math.sin(angle) * 40)
		local shepherd = Kit.Folder(folder, "Shepherd")
		Kit.Drum(shepherd, home, 1.5, 3.6, COLORS.Roofs[index], CLOTH)
		Kit.Ball(shepherd, home + Vector3.new(0, 4.5, 0), 1.3, Color3.fromRGB(240, 200, 160))
		Kit.Drum(shepherd, home + Vector3.new(0, 5.3, 0), 2.3, 0.5, COLORS.Hay, HAY)
		Kit.Beam(shepherd, home + Vector3.new(1.9, 0, 0), home + Vector3.new(1.9, 7, 0), 0.4, COLORS.Wood, WOOD)
		local lie = Field.At(spot.X + (index - 2) * 3.6, spot.Z + (index % 2) * 2)
		shepherd:SetAttribute("Way", lie - home)
		sheep(folder, Field.Frame(home.X + 7, home.Z + dice.Range(-5, 5), dice.Range(0, 6), 0), 1.2)
	end
end

-- Every start is seen over the hills: a tall mast beside it with a long pennant streaming down the wind. Three parts.
local MAST = 30
for id, build in table.clone(Builders) do
	Builders[id] = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
		build(folder, deed, dice)
		local first = deed.Steps[1]
		local out = (first.Radius or 28) + 8
		local foot = Field.At(first.X - WIND.Z * out, first.Z + WIND.X * out)
		local top = foot + Vector3.yAxis * MAST
		local color = COLORS.Kites[(deed.Order % #COLORS.Kites) + 1]
		Kit.Drum(folder, foot, 0.7, MAST, COLORS.Wood, { Name = "Mast" })
		Kit.Ball(folder, top, 1.3, color, { Name = "Mast" })
		Kit.Beam(folder, top - Vector3.yAxis * 2.5, top + WIND * 17 - Vector3.yAxis * 5, 3.6, color, { Name = "Mast" })
	end
end

return Builders
