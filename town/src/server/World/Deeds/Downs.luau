--!strict
-- What stands at the deeds of the Windy Downs, for everybody: the state before anybody helped. client/Deeds/Downs moves
-- and shows the named things for the one who does the deed. Nothing here is solid; the models are art/world/downs.py.
local World = script.Parent.Parent
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local Types = require(ReplicatedStorage.Shared.Config.Deeds.Types)
local WeatherConfig = require(ReplicatedStorage.Shared.Config.WeatherConfig)

local rgb = Color3.fromRGB
local SET = "WorldDowns"
local STRING = rgb(255, 250, 236)
-- Tints for white cloth
local CLOTHS = { rgb(255, 92, 84), rgb(84, 178, 240), rgb(255, 208, 72), rgb(136, 212, 100) }
local WIND = WeatherConfig.WindWay.Unit
local SMALL = 0.4 -- a haystack that the wind has been at, of a whole one
local FENCE_LONG = 13.4 -- of the model Fence

local function upright(at: Vector3, angle: number): CFrame
	return CFrame.new(at) * CFrame.Angles(0, angle, 0)
end

-- About 4 studs long at size 1, looking along the frame's -Z.
local function sheep(parent: Instance, frame: CFrame, size: number)
	Models.Place(parent, SET, "Sheep", frame, size)
end

-- `frame` is its middle, `size` about its height.
local function kite(parent: Instance, frame: CFrame, size: number): BasePart
	return Models.Place(parent, SET, "Kite", frame, size * 0.2, { Tint = CLOTHS[1] })
end

-- A fence on the ground from one place to another.
local function hurdle(parent: Instance, from: Vector3, to: Vector3, options: Models.Options)
	local frame = CFrame.lookAt((from + to) / 2, to)
	Models.Place(parent, "WorldHome", "Fence", frame, Vector3.new(1, 1, (to - from).Magnitude / FENCE_LONG), options)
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
		Models.Place(stack, SET, "HayStack", upright(foot, index * 1.7), 0.92, { Name = "Hay", Shadow = true })
		Models.Place(
			stack,
			SET,
			"Flag",
			CFrame.lookAt(foot, foot + WIND) * CFrame.new(0, 7.4, 0),
			0.36,
			{ Name = "Flag", Tint = CLOTHS[index], Transparency = 1 }
		)
		Kit.Grow(stack, foot, SMALL)
		-- What the wind is carrying off
		local out = dice.Range(9, 20)
		local from = foot + WIND * out + Vector3.new(0, dice.Range(2, 6), 0)
		Models.Place(
			folder,
			SET,
			"Sheaf",
			CFrame.lookAt(from, from + WIND) * CFrame.Angles(-1.3, 0, index),
			0.45,
			{ Name = "Straw" }
		)
	end
	local side = Vector3.new(-WIND.Z, 0, WIND.X)
	for _, way in { -1, 1 } do
		hurdle(
			folder,
			Field.At(cx + side.X * 15 * way, cz + side.Z * 15 * way),
			Field.At(cx + side.X * 5 * way - WIND.X * 10, cz + side.Z * 5 * way - WIND.Z * 10),
			{}
		)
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
	Models.Place(folder, SET, "ThreshFloor", frame, 1)
	for index = 1, 8 do
		local angle, out = index * 2.4, 4 + (index % 3) * 4.5
		local foot = frame * CFrame.new(math.cos(angle) * out, 0.3, math.sin(angle) * out)
		local sheaf = Models.Place(
			folder,
			SET,
			"Sheaf",
			foot * CFrame.Angles(0, index, 0),
			dice.Range(0.95, 1.2),
			{ Name = "Sheaf", Shadow = true }
		)
		sheaf:SetAttribute("Order", index)
	end
	Models.Place(folder, SET, "Heap", frame * CFrame.new(17, 0.4, -9), 0.8, { Name = "Heap" })
	for index = 1, 3 do
		local foot = frame * CFrame.new(20 + (index % 2) * 3.4, 0.3, 2 + index * 4.2)
		Models.Place(
			folder,
			SET,
			"WoolSack",
			foot * CFrame.Angles(0, index * 2, 0),
			Vector3.new(0.58, 0.7, 0.58),
			{ Name = "Sack", Transparency = 1 }
		)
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
		local from = Field.At(px + math.cos(a) * radius, pz + math.sin(a) * radius)
		local to = Field.At(px + math.cos(b) * radius, pz + math.sin(b) * radius)
		local last = index == pieces
		hurdle(folder, from, to, if last then { Name = "Gate", Transparency = 1 } else {})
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
		local post = CFrame.new(at + Vector3.new(side, 0, 0)) * CFrame.Angles(0, 0, side * 0.05)
		Models.Place(folder, "WorldHome", "FencePost", post, Vector3.new(1.3, 2.3, 1.3))
	end
	local rest = Kit.Folder(folder, "RestKite")
	kite(rest, CFrame.new(at + Vector3.new(0, 9, 0.6)) * CFrame.Angles(-0.3, 0, 0), 11)

	local foot = Field.At(low.X - 30, low.Z - 30)
	Models.Place(folder, "WorldHomeFolk", "Pole", CFrame.new(foot), Vector3.new(7, 3.15, 7), { Shadow = true })
	for index = 1, 3 do
		local out = CFrame.new(foot) * CFrame.Angles(0, index * 2.1, 0) * CFrame.new(0, -0.3, -2.4)
		Models.Place(folder, "WorldNature", "Rock", out, 1.1)
	end
	local sky = Kit.Folder(folder, "SkyKite")
	local high = foot + Vector3.new(0, 26, 0) + (WIND + Vector3.new(0, 1.5, 0)).Unit * 62
	kite(sky, CFrame.lookAt(high, high - WIND) * CFrame.Angles(-0.4, 0, 0), 19)
	Kit.Beam(sky, foot + Vector3.new(0, 26, 0), high, 0.45, STRING, { Name = "String" })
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
	Models.Place(folder, SET, "Blanket", frame, Vector3.new(1.7, 1.4, 1.3), { Name = "Blanket", Transparency = 1 })
	Models.Place(
		folder,
		SET,
		"Parasol",
		CFrame.new(spot + Vector3.new(5, 0, 5)),
		1,
		{ Name = "Parasol", Transparency = 1 }
	)
	for index = 1, 3 do
		local angle = index * 2.1 + 0.4
		local home = Field.At(step.X + math.cos(angle) * 40, step.Z + math.sin(angle) * 40)
		local shepherd = Kit.Folder(folder, "Shepherd")
		-- They look at the hot hilltop
		Models.Place(
			shepherd,
			SET,
			if index == 2 then "Shepherdess" else "Shepherd",
			CFrame.lookAt(home, Vector3.new(step.X, home.Y, step.Z)),
			dice.Range(0.95, 1.1),
			{ Name = "Folk" }
		)
		local lie = Field.At(spot.X + (index - 2) * 3.6, spot.Z + (index % 2) * 2)
		shepherd:SetAttribute("Way", lie - home)
		sheep(folder, Field.Frame(home.X + 7, home.Z + dice.Range(-5, 5), dice.Range(0, 6), 0), 1.2)
	end
end

-- Every start is seen over the hills: a tall mast beside it with a long pennant streaming down the wind.
local MAST = 30
for id, build in table.clone(Builders) do
	Builders[id] = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
		build(folder, deed, dice)
		local first = deed.Steps[1]
		local out = (first.Radius or 28) + 8
		local foot = Field.At(first.X - WIND.Z * out, first.Z + WIND.X * out)
		Models.Place(
			folder,
			SET,
			"Flag",
			CFrame.lookAt(foot, foot + WIND),
			MAST / 17,
			{ Name = "Mast", Tint = CLOTHS[(deed.Order % #CLOTHS) + 1] }
		)
	end
end

return Builders
