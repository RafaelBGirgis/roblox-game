--!strict
-- Discoveries that other giants left lying about: a boot, a table, a chair, a hand and a game of marbles.
-- Every builder gets a frame on the ground whose front (-Z) looks towards the meadow.
local World = script.Parent.Parent
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local Models = require(game:GetService("ReplicatedStorage").Shared.Models)

local GiantThings = {}

-- A lost boot, toe to the front. People a thumb high have moved in.
function GiantThings.OldBoot(folder: Instance, base: CFrame)
	local frame = base * CFrame.Angles(0, 0.9, 0)
	Models.Place(folder, "WorldFen", "Boot", frame, 1, { Shadow = true, Name = "Boot" })
	local solid: Kit.Props = { Collide = true, Transparency = 1 }
	Kit.Box(folder, frame * CFrame.new(0, 4.8, -4), Vector3.new(10.4, 9.6, 23), Palette.Leather, solid)
	Kit.Disc(folder, frame * CFrame.new(0, 0, 6), 5.6, 18.4, Palette.Leather, solid)
end

-- The Giants' Table: a slab on two boulders, four worn seats, and what the village brings. Regions/Home makes it half as big again.
function GiantThings.TeaTable(folder: Instance, base: CFrame)
	Models.Place(folder, "WorldMarks", "GiantsTable", base, 1, { Shadow = true, Name = "GiantsTable" })
	local solid: Kit.Props = { Collide = true, Transparency = 1 }
	Kit.Box(folder, base * CFrame.new(0, 7.3, 0), Vector3.new(25, 3.4, 15.4), Palette.Rock, solid)
	for _, side in { -1, 1 } do
		Kit.Box(folder, base * CFrame.new(side * 7.6, 2.6, -side * 0.4), Vector3.new(7.6, 7, 11), Palette.Rock, solid)
	end
	for _, at in { Vector2.new(-7.4, -14.6), Vector2.new(7.2, -15.2), Vector2.new(7.8, 14.8), Vector2.new(-7, 15.4) } do
		Kit.Disc(folder, base * CFrame.new(at.X, -0.8, at.Y), 3.9, 3.7, Palette.Rock, solid)
	end
end

-- Stands a little off the middle of the summit, away from where the two paths come up. `base` is that middle.
function GiantThings.SummitChair(folder: Instance, base: CFrame)
	local angle = math.rad(70)
	local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local at = base.Position + out * 13.5
	local frame = CFrame.lookAt(at, at + out)
	Models.Place(folder, "WorldFrostcrown", "Chair", frame, 1, { Shadow = true, Name = "Chair" })
	local solid: Kit.Props = { Collide = true, Transparency = 1 }
	Kit.Box(folder, frame * CFrame.new(0, 4.8, 0), Vector3.new(11, 9.6, 9), Palette.Fence, solid)
	Kit.Box(folder, frame * CFrame.new(0, 9.4, 4.2), Vector3.new(11.5, 19, 1.5), Palette.Trunk, solid)
end

-- The Stone Hand: it reaches out of the hill, palm to the front, with a nest on it. Regions/Home makes it half as big again.
function GiantThings.HatStump(folder: Instance, base: CFrame)
	Models.Place(folder, "WorldMarks", "StoneHand", base, 1, { Shadow = true, Name = "StoneHand" })
	local solid: Kit.Props = { Collide = true, Transparency = 1 }
	Kit.Disc(folder, base * CFrame.new(0, -1, 0.8), 5.6, 9, Palette.Rock, solid)
	-- Palm and fingers lean back
	local palm = base * CFrame.new(0, 14, 7) * CFrame.Angles(math.rad(34), 0, 0)
	Kit.Box(folder, palm, Vector3.new(14, 22, 5), Palette.Rock, solid)
	-- Ferns and white flowers at its wrist
	for index, at in { Vector2.new(-7, -4), Vector2.new(6.5, -5), Vector2.new(9, 3) } do
		local frame = base * CFrame.new(at.X, 0, at.Y) * CFrame.Angles(0, index * 2, 0)
		Models.Place(folder, "WorldNature", if index == 2 then "Flowers" else "Fern", frame, 1.2)
	end
end

type Marble = { X: number, Z: number, Radius: number, Glass: Color3 }

function GiantThings.MarbleRing(folder: Instance, base: CFrame)
	local rgb = Color3.fromRGB
	local marbles: { Marble } = {
		{ X = 2, Z = -1, Radius = 5.6, Glass = rgb(108, 190, 240) },
		{ X = -8.5, Z = 5, Radius = 3.8, Glass = rgb(122, 212, 150) },
		{ X = -6, Z = -9, Radius = 3.4, Glass = rgb(244, 130, 116) },
		{ X = 10, Z = 7.5, Radius = 3.2, Glass = rgb(178, 142, 240) },
		{ X = 3, Z = 12, Radius = 2.7, Glass = rgb(250, 206, 96) },
		{ X = 12.5, Z = -7, Radius = 2.5, Glass = rgb(130, 224, 224) },
		{ X = -14.5, Z = -2, Radius = 2.6, Glass = rgb(250, 160, 190) },
	}
	-- The trodden floor and the line they drew with a stick
	Models.Place(folder, "WorldDowns", "MarbleRing", base, 1, { Name = "Ring" })
	local function marble(entry: Marble)
		local foot = base * CFrame.new(entry.X, 0.25, entry.Z)
		Models.Place(
			folder,
			"WorldDowns",
			"Marble",
			foot * CFrame.Angles(0, entry.X, 0),
			entry.Radius,
			{ Name = "Glass", Shadow = true, Tint = entry.Glass }
		)
		local middle = (foot * CFrame.new(0, entry.Radius, 0)).Position
		Kit.Ball(folder, middle, entry.Radius, entry.Glass, { Name = "Marble", Collide = true, Transparency = 1 })
	end
	for _, entry in marbles do
		marble(entry)
	end
	-- The shooter came from outside the ring; its track is still there
	marble({ X = 14, Z = -21, Radius = 4.2, Glass = rgb(255, 184, 92) })
	for index = 1, 3 do
		local track = base * CFrame.new(14 + index * 1.6, 0, -21 - index * 3)
		Models.Place(folder, "WorldNature", "Pebbles", track * CFrame.Angles(0, index, 0), 1)
	end
end

return table.freeze(GiantThings)
