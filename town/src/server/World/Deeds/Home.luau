--!strict
-- What stands at the deeds of the Waking Meadow, for everybody. Parts that the player's side changes have names:
-- "After" is unseen until the deed is done (its attribute Order says when, 0..1 of the way), the others are said below.
-- All that is seen are models of art/world/home.py and marks.py; what is solid are plain parts nobody sees.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local Models = require(ReplicatedStorage.Shared.Models)
local Types = require(ReplicatedStorage.Shared.Config.Deeds.Types)

type Builder = (folder: Folder, deed: Types.Deed, dice: Kit.Dice) -> ()

local SET, MARKS, NATURE = "WorldHome", "WorldMarks", "WorldNature"
local SOLID: Kit.Props = { Transparency = 1, Collide = true }
local WATER = Color3.fromRGB(236, 248, 252)
local DULL_WHEAT = Color3.fromRGB(196, 200, 112)
local DULL_RUNE = Color3.fromRGB(110, 101, 84)
local FACE_NORTH_EAST = math.rad(-60) -- Field.Frame's angle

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

local builders: { [string]: Builder } = {}

-- A giant's footprint with a dry bed, toes to the north-east, and the old spring stone at its heel. "Water" lies under the
-- bed and rises (attribute Foot: its frame when the footprint is full, Low: how much deeper it starts).
builders.HomeDrum = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice): ()
	local step = deed.Steps[1]
	local foot = Field.Frame(step.X, step.Z, FACE_NORTH_EAST) * CFrame.new(0, 0.15, 0)
	Models.Place(folder, SET, "DrySpring", foot, 1, { Name = "Footprint" })
	local full = foot * CFrame.new(0, 0.95, 0)
	local water = Models.Place(folder, SET, "SpringWater", full * CFrame.new(0, -1.6, 0), 1, {
		Name = "Water",
		Tint = WATER,
	})
	water:SetAttribute("Foot", full)
	water:SetAttribute("Low", 1.6)

	local heel = (foot * CFrame.new(0, 0, 34)).Position
	local stone = Field.Frame(heel.X, heel.Z, FACE_NORTH_EAST, 0)
	Models.Place(folder, MARKS, "SpringStone", stone, 1, { Name = "SpringStone", Shadow = true })
	Kit.Box(folder, stone * CFrame.new(0, 4.5, 0), Vector3.new(14, 11, 7.6), Palette.Rock, SOLID)
	after(folder, SET, "SpringRill", stone, 1, 0.3)

	-- What grows round it, from the heel to the toes; x and z on the footprint
	local reeds = { Vector3.new(-13, 0, 23), Vector3.new(13.5, 0, 14), Vector3.new(-15, 0, -6), Vector3.new(16, 0, -9) }
	for index, off in reeds do
		local at = (foot * CFrame.new(off)).Position
		local frame = Field.Frame(at.X, at.Z, index * 2.1, 0)
		after(folder, NATURE, "Reeds", frame, dice.Range(1.1, 1.5), 0.55 + index * 0.08)
	end
	local flowers = {
		Vector3.new(12.5, 0, 22),
		Vector3.new(-9, 0, 29),
		Vector3.new(-14.5, 0, 12),
		Vector3.new(15, 0, 3),
		Vector3.new(-16, 0, 1),
		Vector3.new(21, 0, -14),
		Vector3.new(-20, 0, -17),
		Vector3.new(9, 0, -34),
		Vector3.new(-6, 0, -33),
	}
	for index, off in flowers do
		local at = (foot * CFrame.new(off)).Position
		local name = if index % 3 == 0 then "Daisy" else "Flowers"
		local frame = Field.Frame(at.X, at.Z, index * 1.7, 0.5)
		after(folder, NATURE, name, frame, dice.Range(1.3, 1.8), 0.4 + index * 0.06)
	end
end

-- A low boulder to sit on. South of it, in its lee, grows a strip of young wheat: rows named "Wheat" (attributes Foot and
-- Order) that lie flat and stand up while the golem sits.
builders.HomeWash = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice): ()
	local step = deed.Steps[1]
	local seat = Field.Frame(step.X, step.Z, 0.6, 0.6)
	Models.Place(folder, MARKS, "SeatStone", seat, 1, { Name = "Seat", Shadow = true })
	Kit.Disc(folder, seat * CFrame.new(0, -4, 0), 12.4, 6.4, Palette.Moss, SOLID)
	for row = 1, 5 do
		for column = -1, 1 do
			local x = step.X + column * 11.6 + (row % 2) * 3 - 1.5
			local z = step.Z + 17 + row * 3.4
			local at = Field.At(x, z)
			-- Its front looks south, the way the wind blows it; the row follows the slope
			local rise = Field.At(x - 5, z).Y - Field.At(x + 5, z).Y
			local foot = CFrame.fromMatrix(at, Vector3.new(-10, rise, 0).Unit, Vector3.new(rise, 10, 0).Unit)
			local wheat = Models.Place(
				folder,
				SET,
				"YoungWheat",
				foot * CFrame.Angles(math.rad(-74), 0, 0),
				Vector3.new(1, 0.8, 1),
				{ Name = "Wheat", Tint = DULL_WHEAT }
			)
			wheat:SetAttribute("Foot", foot)
			wheat:SetAttribute("Order", (row - 1) / 5 * 0.4 + dice.Range(0, 0.12))
		end
	end
end

-- The mill of the meadow, in the middle of the run. Its sails ("Blade", attribute Hub) turn while the golem runs; flour
-- stands by the door at the end. A ring of trodden stones shows where to run.
builders.HomeWhirl = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice): ()
	local step = deed.Steps[1]
	local size = 1.25
	local at = Field.At(step.X, step.Z) - Vector3.new(0, 0.4, 0)
	-- Door and sails look down to where golems wake up
	local base = CFrame.lookAt(at, Vector3.new(0, at.Y, 0))
	Models.Place(folder, SET, "Mill", base, size, { Name = "Mill", Shadow = true })
	Kit.Disc(folder, base * CFrame.new(0, -1, 0), 8, 27, Palette.Ruin, SOLID)
	local hub = base * CFrame.new(Vector3.new(0.58, 16.6, -6.2) * size) * CFrame.Angles(math.rad(8), 0, 0)
	local sails =
		Models.Place(folder, SET, "MillSails", hub * CFrame.Angles(0, 0, 0.42), size, { Name = "Blade", Shadow = true })
	sails:SetAttribute("Hub", hub)
	sails:SetAttribute("Turn", 0.42)

	local count, radius = 26, 31
	for index = 1, count do
		local angle = index / count * math.pi * 2
		local far = radius + dice.Range(-1.4, 1.4)
		local x, z = step.X + math.cos(angle) * far, step.Z + math.sin(angle) * far
		local frame = Field.Frame(x, z, angle + dice.Range(-0.4, 0.4))
		Models.Place(folder, SET, "PathStone", frame, dice.Range(0.8, 1.15), { Name = "Path" })
	end
	for index, off in { Vector3.new(8.5, 0, -11), Vector3.new(-9.5, 0, -9.5) } do
		local spot = (base * CFrame.new(off)).Position
		local angle = math.atan2(base.LookVector.Z, base.LookVector.X) + index * 0.5 - 0.7
		after(folder, SET, "FlourSacks", Field.Frame(spot.X, spot.Z, angle), 1.1, 1)
	end
end

-- At the woodcutters squared beams on trestles; the top one is "Log3" and goes with the golem. At the mine a hoist that
-- wants its beam: what waits on the ground is "Waiting" and goes up when the beam has come.
builders.HomeBell = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice): ()
	local first, last = deed.Steps[1], deed.Steps[2]
	local pile = CFrame.new(Field.At(first.X, first.Z)) * CFrame.Angles(0, 0.5, 0)
	Models.Place(folder, SET, "Trestles", pile, 1, { Name = "Trestles", Shadow = true })
	local rows = {
		Vector3.new(0.3, 6.15, -2.5),
		Vector3.new(-0.4, 6.15, 0),
		Vector3.new(0.1, 6.15, 2.5),
		Vector3.new(0.5, 8.35, -1.3),
		Vector3.new(-0.2, 8.35, 1.3),
	}
	for _, off in rows do
		local frame = pile * CFrame.new(off) * CFrame.Angles(0, dice.Range(-0.02, 0.02), 0)
		Models.Place(folder, SET, "Beam", frame, 1, { Name = "Stack", Shadow = true })
	end
	Models.Place(folder, SET, "Beam", pile * CFrame.new(0, 10.55, 0), 1, { Name = "Log3", Shadow = true })

	local at = Field.At(last.X, last.Z)
	local hoist = CFrame.lookAt(at, Vector3.new(0, at.Y, 0))
	Models.Place(folder, SET, "Hoist", hoist, 1, { Name = "Hoist", Shadow = true })
	Models.Place(folder, SET, "HoistGear", hoist, 1, { Name = "Waiting" })
	after(folder, SET, "HoistTop", hoist, 1, 0)
end

-- Nine old stones in a ring that is open towards the meadow; a tenth has long gone. Their runes ("Rune", attribute Order)
-- light one after the other while the golem stands.
builders.HomeSundial = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice): ()
	local step = deed.Steps[1]
	local open = math.atan2(-step.Z, -step.X)
	for index = 1, 9 do
		local angle = open + index / 10 * math.pi * 2
		local foot = Field.At(step.X + math.cos(angle) * 32, step.Z + math.sin(angle) * 32)
		local kind = 1 + index % 3
		local size = if index == 5 then 1.07 else dice.Range(0.76, 1)
		local lean = CFrame.Angles(dice.Range(-0.06, 0.03), dice.Range(-0.12, 0.12), dice.Range(-0.05, 0.05))
		local frame = CFrame.lookAt(foot, Vector3.new(step.X, foot.Y, step.Z)) * lean
		Models.Place(folder, MARKS, `ListenStone{kind}`, frame, size, { Name = "Stone", Shadow = true })
		local rune = Models.Place(folder, MARKS, `ListenRune{kind}`, frame, size, { Name = "Rune", Tint = DULL_RUNE })
		rune:SetAttribute("Order", index / 9)
		Kit.Box(folder, frame * CFrame.new(0, 5 * size, 0), Vector3.new(5, 14 * size, 3.4), Palette.Rock, SOLID)
	end
end

return builders
