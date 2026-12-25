--!strict
-- What stands at the deeds of the Waking Meadow, for everybody. Parts that the player's side changes have names:
-- "After" is unseen until the deed is done (its attribute Order says when, 0..1 of the way), the others are said below.
-- All that is seen are models of art/world/home.py (set WorldHome); what is solid are plain parts nobody sees.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local Models = require(ReplicatedStorage.Shared.Models)
local Types = require(ReplicatedStorage.Shared.Config.Deeds.Types)

type Builder = (folder: Folder, deed: Types.Deed, dice: Kit.Dice) -> ()

local SET, NATURE = "WorldHome", "WorldNature"
local SOLID: Kit.Props = { Transparency = 1, Collide = true }
local WHITE = Color3.new(1, 1, 1)
local CLOTHS = { WHITE, Palette.Flowers[1], Palette.Flowers[2], Palette.China[2], Palette.Flowers[4], Palette.China[1] }
local WASHING = { "Shirt", "Sock", "Towel", "Sock", "Shirt" }
local SAILS = {
	Color3.fromRGB(255, 112, 92),
	Color3.fromRGB(255, 206, 74),
	Color3.fromRGB(96, 196, 240),
	Color3.fromRGB(255, 150, 200),
	Color3.fromRGB(150, 214, 96),
	Color3.fromRGB(176, 150, 246),
}

-- A model that is seen only when the deed is done, or from `order` (0..1) of its last step on.
local function after(
	folder: Folder,
	set: string,
	name: string,
	frame: CFrame,
	scale: number | Vector3,
	order: number,
	tint: Color3?
)
	local part = Models.Place(folder, set, name, frame, scale, { Name = "After", Transparency = 1, Tint = tint })
	part:SetAttribute("Order", order)
end

local function ring(count: number, radius: number, turn: number?): { Vector3 }
	local list = {}
	for index = 1, count do
		local angle = (index - 1) / count * math.pi * 2 + (turn or 0)
		table.insert(list, Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius))
	end
	return list
end

local builders: { [string]: Builder } = {}

-- A drum sunk into the meadow, its skin a step high. Daisies shoot up round it with each thump.
builders.HomeDrum = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice): ()
	local step = deed.Steps[1]
	local at = Field.At(step.X, step.Z)
	Kit.Drum(folder, at - Vector3.new(0, 3, 0), 24, 3.6, Palette.Rim[1], SOLID)
	Kit.Drum(folder, at - Vector3.new(0, 3, 0), 21, 4, Palette.Lace, SOLID)
	Models.Place(folder, SET, "Drum", CFrame.new(at), 1, { Name = "Drum" })
	Models.Place(folder, SET, "DrumSkin", CFrame.new(at), 1, { Name = "Skin", Tint = Palette.Lace })
	for index, off in ring(6, 31, 0.4) do
		local foot = Field.At(step.X + off.X, step.Z + off.Z)
		Models.Place(folder, NATURE, "Tuft", CFrame.new(foot) * CFrame.Angles(0, index, 0), 1.6)
		-- They nod to the drummer
		local frame = CFrame.lookAt(foot, foot - off) * CFrame.Angles(0, dice.Range(-0.5, 0.5), 0)
		local tint = Kit.Shade(dice.Pick(Palette.Flowers), 0.5)
		after(folder, SET, "GiantDaisy", frame, dice.Range(9, 14) / 27, (index - 0.5) / 6, tint)
	end
end

-- A moss cushion to sit on, and poles for the washing behind it. The lines fill with washing while the golem sits.
builders.HomeWash = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice): ()
	local step = deed.Steps[1]
	local at = Field.At(step.X, step.Z)
	Kit.Drum(folder, at - Vector3.new(0, 2.4, 0), 19, 3.2, Palette.Moss, SOLID)
	Models.Place(folder, SET, "MossCushion", CFrame.new(at), 1)
	local poles = {}
	for index = 1, 5 do
		local angle = -0.9 + (index - 1) * 0.45
		local foot = Field.At(step.X + math.cos(angle) * 34, step.Z + math.sin(angle) * 34)
		local lean = CFrame.Angles(0, -angle, math.sin(index * 2.3) * 0.05)
		Models.Place(folder, SET, "WashPole", CFrame.new(foot) * lean, 1, { Shadow = true })
		table.insert(poles, foot + Vector3.new(0, 9.8, 0))
	end
	for index = 1, #poles - 1 do
		local from, to = poles[index], poles[index + 1]
		local line = CFrame.lookAt(from, to)
		local long = (to - from).Magnitude
		Models.Place(folder, SET, "WashLine", line, Vector3.new(1, 1, long / 10))
		for hang = 1, 3 do
			local share = hang / 4
			local frame = line
				* CFrame.new(0, -0.9 * math.sin(share * math.pi), -share * long)
				* CFrame.Angles(0, math.pi / 2, dice.Range(-0.08, 0.08))
			local kind = WASHING[1 + (index * 3 + hang) % #WASHING]
			local size = dice.Range(0.85, 1.1)
			after(folder, SET, kind, frame, size, ((index - 1) * 3 + hang) / 12.5, dice.Pick(CLOTHS))
		end
	end
end

-- Six pinwheels in a ring, wide apart, that look at the runner. Their sails ("Blade", attribute Hub) turn while the golem
-- runs; a pennant goes up at the end.
builders.HomeWhirl = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice): ()
	local step = deed.Steps[1]
	for index, off in ring(6, step.Radius + 3, 0.5) do
		local foot = Field.At(step.X + off.X, step.Z + off.Z)
		local high = dice.Range(22, 28)
		local pole = CFrame.lookAt(foot, foot - off)
		local color = SAILS[index]
		Models.Place(folder, SET, "PinPole", pole, Vector3.new(1, high / 25, 1), { Shadow = true })
		local hub = pole * CFrame.new(0, high, -1)
		local turn = dice.Range(0, math.pi / 2)
		local sails = Models.Place(
			folder,
			SET,
			"Pinwheel",
			hub * CFrame.Angles(0, 0, turn),
			1,
			{ Name = "Blade", Shadow = true, Tint = color }
		)
		sails:SetAttribute("Hub", hub)
		sails:SetAttribute("Turn", turn)
		after(folder, SET, "Pennant", pole * CFrame.new(0, high, 0), 1.25, 1, color)
	end
end

-- A pile of logs in the south, and two posts near the mine with nothing between them. The beam, the bell and its
-- light come when the log is brought.
builders.HomeBell = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice): ()
	local first, last = deed.Steps[1], deed.Steps[2]
	local pile = CFrame.new(Field.At(first.X, first.Z)) * CFrame.Angles(0, 0.5, 0)
	for index, off in { Vector3.new(-3.2, -0.9, 0), Vector3.new(3.2, -0.9, 0), Vector3.new(0, 3.6, 0) } do
		-- The stumps of their branches point away from each other
		local turn = (if index == 1 then 1 else -1) * math.pi / 2 + dice.Range(-0.05, 0.05)
		local frame = pile * CFrame.new(off) * CFrame.Angles(0, turn, 0)
		Models.Place(folder, NATURE, "Log", frame, 2.4, { Name = `Log{index}`, Shadow = true })
	end
	local at = Field.At(last.X, last.Z)
	local way = Vector3.new(0.6, 0, 0.8)
	for side = -1, 1, 2 do
		local foot = Field.At(last.X + way.X * side * 19, last.Z + way.Z * side * 19)
		local frame = CFrame.fromMatrix(foot, way * side, Vector3.yAxis)
		local high = (at.Y + 40 - foot.Y) / 40
		Models.Place(folder, SET, "BellPost", frame, Vector3.new(1, high, 1), { Shadow = true })
	end
	local beam = CFrame.fromMatrix(at + Vector3.new(0, 38.4, 0), way, Vector3.yAxis)
	after(folder, SET, "ShiftBell", beam, 1, 0)
end

-- Twelve hour stones on a pale dial. They light one after the other ("Hour", attribute Order) while the golem stands.
builders.HomeSundial = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice): ()
	local step = deed.Steps[1]
	local dial = Field.Frame(step.X, step.Z, 0)
	Models.Place(folder, SET, "Sundial", dial * CFrame.new(0, -0.35, 0), 1)
	for index, off in ring(12, 27) do
		local foot = Field.At(step.X + off.X, step.Z + off.Z)
		local size = if index % 3 == 1 then 2 else dice.Range(1.25, 1.5)
		local frame = CFrame.lookAt(foot, foot - off)
		local stone = Models.Place(folder, SET, "HourStone", frame, size, { Name = "Hour", Shadow = true })
		stone:SetAttribute("Order", index / 12)
	end
	after(folder, SET, "Pennant", dial, 1, 1, Color3.fromRGB(255, 206, 74))
end

return builders
