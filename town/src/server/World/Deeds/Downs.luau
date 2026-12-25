--!strict
-- What stands at the deeds of the Windy Downs, for everybody: how it is before anybody helped. client/Deeds/Downs moves
-- and shows the named things for the one who does the deed. Nothing here is solid; the models are art/world/downs.py
-- and downsfolk.py. "Mark" is a small old stone beside each start: its sign wakes when the deed is done.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local DownsThings = require(World.Places.DownsThings)
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local Types = require(ReplicatedStorage.Shared.Config.Deeds.Types)

type Builder = (folder: Folder, deed: Types.Deed, dice: Kit.Dice) -> ()

local SET, FOLK, HOME = DownsThings.Set, DownsThings.Folk, "WorldHome"
local DULL_RUNE = Color3.fromRGB(221, 112, 88) -- over the blue of the sign: a groove a little darker than its stone
local BREATH = DownsThings.Breath
local SIDE = Vector3.new(-BREATH.Z, 0, BREATH.X)
local FLAT = math.rad(-78) -- how far a stook lies over
local FENCE_LONG = 13.4 -- of the model Fence

-- An old stone with a sign that is dark yet; it looks at (toX, toZ)
local function mark(
	folder: Folder,
	name: string,
	x: number,
	z: number,
	toX: number,
	toZ: number,
	size: number
): BasePart
	local stone = Models.Place(
		folder,
		SET,
		"WindStone",
		DownsThings.Toward(x, z, toX, toZ, 0.3),
		size,
		{ Name = name, Shadow = true }
	)
	local glow = stone:FindFirstChild("Glow")
	if glow and glow:IsA("BasePart") then
		glow.Color, glow.Material = DULL_RUNE, Enum.Material.Plaster
	end
	return stone
end

-- A strip of stubble in the lee of where the golem shall stand: stooks that lie on the ground, and who set them up
local function strip(parent: Folder, name: string, step: Types.Step)
	local folder = Kit.Folder(parent, name)
	local middle = Vector3.new(step.X, 0, step.Z) + BREATH * 22
	for index = 1, 6 do
		local at = middle + SIDE * ((index - 1) % 3 - 1) * 9 + BREATH * (if index > 3 then 5 else -4)
		local foot = DownsThings.Facing(at.X, at.Z, BREATH, 0.1)
		local stook = Models.Place(
			folder,
			SET,
			"Stook",
			foot * CFrame.new(0, 0.9, 0) * CFrame.Angles(FLAT, 0, 0),
			1.25,
			{ Name = "Stook", Shadow = true }
		)
		stook:SetAttribute("Order", index)
		stook:SetAttribute("Foot", foot)
	end
	local reaper = middle + SIDE * 17
	DownsThings.Stand(folder, "Reaper", reaper.X, reaper.Z, 1.9)
end

local Builders: { [string]: Builder } = {}

function Builders.DownsWindbreak(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	strip(folder, "Yard1", deed.Steps[1])
	strip(folder, "Yard2", deed.Steps[2])
	local step = deed.Steps[1]
	mark(folder, "Mark", step.X + 30, step.Z - 20, step.X, step.Z, 0.6)
end

-- The round floor with sheaves on it; the heap and the sacks come with the threshing
function Builders.DownsThresh(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local step = deed.Steps[1]
	local frame = CFrame.new(Field.At(step.X, step.Z))
	Models.Place(folder, SET, "ThreshFloor", frame, 1)
	for index = 1, 8 do
		local angle, out = index * 2.4, 4 + (index % 3) * 4
		local foot = frame * CFrame.new(math.cos(angle) * out, 0.4, math.sin(angle) * out) * CFrame.Angles(0, index, 0)
		local sheaf = Models.Place(folder, SET, "Stook", foot, dice.Range(0.9, 1.1), { Name = "Sheaf", Shadow = true })
		sheaf:SetAttribute("Order", index)
	end
	Models.Place(folder, SET, "Heap", frame * CFrame.new(13, 0.5, -9), 0.6, { Name = "Heap" })
	for index = 1, 3 do
		local foot = frame * CFrame.new(20 + (index % 2) * 2.8, 0, 0 + index * 3.4) * CFrame.Angles(0, index * 2, 0)
		Models.Place(folder, SET, "WoolSack", foot, 0.5, { Name = "Sack", Transparency = 1 })
	end
	Models.Place(folder, SET, "Cart", frame * CFrame.new(-25, 0, 6) * CFrame.Angles(0, 0.3, 0), 1, { Shadow = true })
	DownsThings.Stand(folder, "Miller", step.X + 21, step.Z - 6, 1.3)
	DownsThings.Stand(folder, "Weaver", step.X + 17, step.Z - 14, 2)
	mark(folder, "Mark", step.X + 8, step.Z - 27, step.X, step.Z, 0.6)
end

-- A small fold of dry stone, open to the north, and six sheep that are anywhere but in it
function Builders.DownsRoundUp(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local gate = deed.Steps[#deed.Steps]
	local px, pz = gate.X, gate.Z + 34
	local radius, pieces = 16, 9
	local line: { { number } } = {}
	for index = 0, pieces - 1 do
		local angle = -math.pi / 2 + (index + 0.5) / pieces * math.pi * 2
		table.insert(line, { px + math.cos(angle) * radius, pz + math.sin(angle) * radius })
	end
	DownsThings.Wall(folder, line)
	local from, to = Field.At(line[pieces][1], line[pieces][2]), Field.At(line[1][1], line[1][2])
	Models.Place(
		folder,
		HOME,
		"Fence",
		CFrame.lookAt(from, to),
		Vector3.new(1, 1, (to - from).Magnitude / FENCE_LONG),
		{ Name = "Gate", Transparency = 1 }
	)
	for index = 1, 6 do
		local angle = 0.5 + index * 0.9 -- round the west, the south and the east
		local out = dice.Range(30, 38)
		local home = CFrame.new(Field.At(px + math.cos(angle) * out, pz + 8 + math.sin(angle) * out))
			* CFrame.Angles(0, dice.Range(0, 6), 0)
		local one = Models.Place(folder, FOLK, if index % 2 == 0 then "Sheep" else "SheepGrazing", home, 1.1, {
			Name = "Sheep",
		})
		local inside = index * 2.4
		local pen = Field.At(px + math.cos(inside) * 8, pz + math.sin(inside) * 8)
		one:SetAttribute("Order", index)
		one:SetAttribute("Way", pen - home.Position)
	end
	DownsThings.Stand(folder, "Shepherd", px + 14, pz - 22, 0.6)
	DownsThings.Stand(folder, "SheepDog", px + 9, pz - 23, 0.4)
	local first = deed.Steps[1]
	mark(folder, "Mark", first.X - 6, first.Z - 26, first.X, first.Z, 0.6)
end

-- The sailcloth on its trestle at the weavers' house, and at his feet the mill that has only bare arms
function Builders.DownsKite(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	local house, hill = deed.Steps[1], deed.Steps[2]
	local rest = DownsThings.Toward(house.X + 15, house.Z + 10, house.X, house.Z)
	for _, side in { -3, 3 } do
		local post = rest * CFrame.new(side, 0, 0)
		Models.Place(folder, HOME, "FencePost", post, Vector3.new(1.2, 0.9, 1.2))
	end
	Models.Place(folder, SET, "SailCloth", rest * CFrame.new(0, 3.9, 0), 1, { Name = "Cloth", Shadow = true })
	DownsThings.Stand(folder, "Weaver", house.X + 21, house.Z + 8, 1.2)
	mark(folder, "Mark", house.X - 4, house.Z + 27, house.X, house.Z, 0.6)

	local foot = Field.At(hill.X - 30, hill.Z - 12)
	local way = Vector3.new(0.86, 0, 0.5)
	local sails = DownsThings.Mill(folder, foot, way)
	sails.Transparency = 1
	local arms = Models.Place(
		folder,
		SET,
		"MillArms",
		CFrame.lookAt(foot, foot + way) * CFrame.new(0, 17.4, -6.3),
		1,
		{ Name = "Arms", Shadow = true }
	)
	arms:SetAttribute("Still", true)
	DownsThings.Stand(folder, "Miller", foot.X + 9, foot.Z + 9, 3.6)
end

-- Three old stones before his face
function Builders.DownsShade(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	local step = deed.Steps[1]
	for index = 1, 3 do
		local angle = 0.35 + index * 0.62 -- to the south, his face is in the north
		local x, z = step.X + math.cos(angle) * 30, step.Z + math.sin(angle) * 30
		mark(folder, "Mark", x, z, step.X, step.Z, 0.55 + index % 2 * 0.12):SetAttribute("Order", index)
	end
	DownsThings.Stand(folder, "Shepherd", step.X - 20, step.Z + 14, -0.6)
end

return Builders
