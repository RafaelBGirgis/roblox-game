--!strict
-- What stands at the deeds of the Waking Meadow, for everybody. Parts that the player's side changes have names:
-- "After" is unseen until the deed is done (its attribute Order says when, 0..1 of the way), the others are said below.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local Types = require(ReplicatedStorage.Shared.Config.Deeds.Types)

type Builder = (folder: Folder, deed: Types.Deed, dice: Kit.Dice) -> ()

local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local FUZZ: Kit.Props = { Material = Enum.Material.Grass }
local CLOTHS = { Palette.Flowers[1], Palette.Flowers[2], Palette.China[2], Palette.Flowers[4], Palette.China[1] }
local BLADES = { Palette.Rim[1], Palette.Flowers[2], Palette.China[2], Palette.Flowers[4], Palette.Flowers[5] }

-- A part that is seen only when the deed is done, or from `order` (0..1) of its last step on.
local function after(part: Part, order: number): Part
	part.Name = "After"
	part.Transparency = 1
	part:SetAttribute("Order", order)
	return part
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

-- A drum sunk into the meadow, its skin a step high. Flowers shoot up round it with each thump.
builders.HomeDrum = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice): ()
	local step = deed.Steps[1]
	local at = Field.At(step.X, step.Z)
	Kit.Drum(folder, at - Vector3.new(0, 3, 0), 24, 3.6, Palette.Rim[1], { Collide = true })
	Kit.Drum(folder, at - Vector3.new(0, 3, 0), 21, 4, Palette.Lace, { Name = "Skin", Collide = true })
	for _, off in ring(8, 22.5) do
		Kit.Ball(folder, at + off + Vector3.new(0, 0.6, 0), 1.8, Palette.HatBand)
	end
	for index, off in ring(6, 31, 0.4) do
		local foot = Field.At(step.X + off.X, step.Z + off.Z)
		local height = dice.Range(9, 14)
		Kit.Ball(folder, foot, 2.2, Palette.Leaves[2], FUZZ)
		local top = foot + Vector3.new(0, height, 0)
		local order = (index - 0.5) / 6
		after(Kit.Beam(folder, foot, top, 1.1, Palette.Leaves[1]), order)
		after(Kit.Disc(folder, CFrame.new(top), 4.2, 0.9, dice.Pick(Palette.Flowers)), order)
		after(Kit.Ball(folder, top + Vector3.new(0, 0.9, 0), 1.7, Palette.HatBand), order)
	end
end

-- A moss cushion to sit on, and poles for the washing behind it. The lines fill with washing while the golem sits.
builders.HomeWash = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice): ()
	local step = deed.Steps[1]
	local at = Field.At(step.X, step.Z)
	Kit.Drum(
		folder,
		at - Vector3.new(0, 2.4, 0),
		19,
		3.2,
		Palette.Moss,
		{ Material = Enum.Material.Grass, Collide = true }
	)
	Kit.Drum(folder, at - Vector3.new(0, 2.4, 0), 21, 2.7, Palette.Fence)
	local poles = {}
	for index = 1, 5 do
		local angle = -0.9 + (index - 1) * 0.45
		local foot = Field.At(step.X + math.cos(angle) * 34, step.Z + math.sin(angle) * 34)
		local top = foot + Vector3.new(0, 11, 0)
		Kit.Beam(folder, foot, top, 1.2, Palette.Fence, WOOD)
		Kit.Ball(folder, top, 1.3, Palette.Roof)
		table.insert(poles, top - Vector3.new(0, 1.2, 0))
	end
	for index = 1, #poles - 1 do
		local from, to = poles[index], poles[index + 1]
		Kit.Beam(folder, from, to, 0.3, Palette.Lace)
		for hang = 1, 3 do
			local share = hang / 4
			local point = from:Lerp(to, share)
			local size = Vector3.new(0.3, dice.Range(3, 5.5), dice.Range(2.4, 3.4))
			local frame = CFrame.lookAt(point, to) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.new(0, -size.Y / 2, 0)
			local cloth = Kit.Box(folder, frame * CFrame.Angles(0, math.pi / 2, 0), size, dice.Pick(CLOTHS))
			after(cloth, ((index - 1) * 3 + hang) / 12.5)
		end
	end
end

-- Six pinwheels in a ring, wide apart. Their blades ("Blade") turn while the golem runs; a pennant goes up at the end.
builders.HomeWhirl = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice): ()
	local step = deed.Steps[1]
	for index, off in ring(6, step.Radius + 3, 0.5) do
		local foot = Field.At(step.X + off.X, step.Z + off.Z)
		local hub = foot + Vector3.new(0, dice.Range(22, 28), 0)
		local out = off.Unit
		Kit.Beam(folder, foot, hub, 1.6, Palette.Fence, WOOD)
		local face = CFrame.lookAt(hub + out * 1.4, hub + out * 5)
		local color = BLADES[(index - 1) % #BLADES + 1]
		for blade = 0, 1 do
			local part = Kit.Box(
				folder,
				face * CFrame.Angles(0, 0, blade * math.pi / 2),
				Vector3.new(21, 5.5, 0.8),
				if blade == 0 then color else Kit.Shade(color, 0.25),
				{ Name = "Blade" }
			)
			part:SetAttribute("Hub", face)
			part:SetAttribute("Turn", blade * math.pi / 2)
		end
		Kit.Disc(folder, face * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.new(0, -1, 0), 4.6, 0.7, Palette.Cloud)
		Kit.Ball(folder, hub + out * 2, 2.2, Palette.HatBand)
		local tip = hub + Vector3.new(0, 16, 0)
		after(Kit.Beam(folder, hub, tip, 0.5, Palette.Fence), 1)
		local side = Vector3.new(-out.Z, 0, out.X)
		after(
			Kit.Box(
				folder,
				CFrame.lookAt(tip - Vector3.yAxis * 2.3 + side * 4.5, tip + side * 12),
				Vector3.new(0.4, 4.6, 9),
				color
			),
			1
		)
	end
end

-- A pile of logs in the south, and two posts near the mine with nothing between them. The beam, the bell and its
-- light come when the log is brought.
builders.HomeBell = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice): ()
	local first, last = deed.Steps[1], deed.Steps[2]
	local pile = Field.At(first.X, first.Z)
	for index, off in { Vector3.new(-3.2, 2, 0), Vector3.new(3.2, 2, 0), Vector3.new(0, 5.6, 0) } do
		local turn = CFrame.new(pile + off) * CFrame.Angles(0, 0.5 + dice.Range(-0.06, 0.06), 0)
		local log = Kit.Disc(
			folder,
			turn * CFrame.Angles(math.pi / 2, 0, 0) * CFrame.new(0, -11, 0),
			3,
			22,
			Palette.Trunk,
			WOOD
		)
		log.Name = `Log{index}`
		for face = -1, 1, 2 do
			Kit.Disc(
				folder,
				turn * CFrame.new(0, 0, face * 11) * CFrame.Angles(math.pi / 2, 0, 0),
				2.5,
				0.3,
				Palette.Lace
			)
		end
	end
	local at = Field.At(last.X, last.Z)
	local way = Vector3.new(0.6, 0, 0.8)
	local tops = {}
	for side = -1, 1, 2 do
		local foot = Field.At(last.X + way.X * side * 19, last.Z + way.Z * side * 19)
		local top = Vector3.new(foot.X, at.Y + 40, foot.Z)
		Kit.Beam(folder, foot - Vector3.yAxis * 2, top, 4.5, Palette.Trunk, WOOD)
		Kit.Ball(folder, foot, 4.4, Palette.Rock)
		table.insert(tops, top)
	end
	local middle = (tops[1] + tops[2]) / 2 - Vector3.yAxis * 2
	after(
		Kit.Beam(
			folder,
			tops[1] - Vector3.yAxis * 2 - way * 4,
			tops[2] - Vector3.yAxis * 2 + way * 4,
			4,
			Palette.Trunk,
			WOOD
		),
		0
	)
	after(Kit.Beam(folder, middle, middle - Vector3.yAxis * 5, 0.9, Palette.Ink), 0)
	after(Kit.Ball(folder, middle - Vector3.yAxis * 9, 5.5, Palette.Bronze, { Material = Enum.Material.Metal }), 0)
	after(
		Kit.Drum(folder, middle - Vector3.yAxis * 14.6, 6.6, 1.6, Palette.Bronze, { Material = Enum.Material.Metal }),
		0
	)
	after(Kit.Ball(folder, middle - Vector3.yAxis * 16, 1.5, Palette.Glow, { Material = Enum.Material.Neon }), 0)
end

-- Twelve hour stones on a pale dial. They light one after the other ("Hour", attribute Order) while the golem stands.
builders.HomeSundial = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice): ()
	local step = deed.Steps[1]
	local dial = Field.Frame(step.X, step.Z, 0)
	Kit.Disc(folder, dial * CFrame.new(0, -1.6, 0), 23, 2, Palette.Marble)
	Kit.Disc(folder, dial * CFrame.new(0, -1.5, 0), 6, 2.1, Palette.Bronze)
	for index, off in ring(12, 27) do
		local foot = Field.At(step.X + off.X, step.Z + off.Z)
		local radius = if index % 3 == 1 then 4.2 else dice.Range(2.6, 3.2)
		local stone =
			Kit.Ball(folder, foot + Vector3.new(0, radius * 0.35, 0), radius, Palette.MarbleDark, { Name = "Hour" })
		stone:SetAttribute("Order", index / 12)
	end
	local top = dial.Position + Vector3.new(0, 14, 0)
	after(Kit.Beam(folder, dial.Position, top, 0.6, Palette.Fence), 1)
	after(Kit.Box(folder, CFrame.new(top + Vector3.new(2.4, -1.4, 0)), Vector3.new(4.8, 2.8, 0.3), Palette.HatBand), 1)
end

return builders
