--!strict
-- The gardens of the Waking Meadow: flower beds in big soft layered drifts, daisies as tall as a golem, clipped hedges
-- that frame the views, the orchard on the eastern rise and the pond that a giant's foot left behind.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local HomeThings = require(World.Places.HomeThings)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)

export type Open = (x: number, z: number, radius: number) -> boolean

local SET, NATURE = "WorldHome", "WorldNature"
local WHITE = Color3.new(1, 1, 1)
local DUCKLING = Color3.fromRGB(255, 226, 120)
local BLOOMS = { "Flowers", "Daisy", "Flowers" }

local HomeGarden = {}

local function slope(x: number, z: number, reach: number): number
	local dx = math.abs(Land.HeightAt(x + reach, z) - Land.HeightAt(x - reach, z))
	local dz = math.abs(Land.HeightAt(x, z + reach) - Land.HeightAt(x, z - reach))
	return math.max(dx, dz) / (reach * 2)
end

-- One bed of blossoms that lies on the ground, `radius` wide
local function bed(
	folder: Instance,
	x: number,
	z: number,
	radius: number,
	color: Color3,
	open: Open,
	lift: number?
): boolean
	if slope(x, z, radius) > 0.22 or not open(x, z, radius * 0.6) then
		return false
	end
	local frame = Field.Frame(x, z, x + z) * CFrame.new(0, lift or 0, 0)
	local wide = radius / 5.8
	Models.Place(folder, NATURE, "Carpet", frame, Vector3.new(wide, math.min(wide, 2.2), wide), { Tint = color })
	return true
end

-- A bed of one colour with a lighter heart, two smaller beds leaning on it, grass around its edge and tall blossoms
-- standing out of it: thickest in the middle.
function HomeGarden.Carpet(
	folder: Instance,
	x: number,
	z: number,
	radius: number,
	color: Color3,
	open: Open,
	dice: Kit.Dice
)
	if not bed(folder, x, z, radius, color, open) then
		return
	end
	local turn = dice.Range(0, math.pi * 2)
	for index = 1, 2 do
		local angle = turn + index * 2.3
		local far = radius * dice.Range(0.85, 1.1)
		local small = radius * dice.Range(0.5, 0.7)
		local shade = Kit.Shade(color, if index == 1 then 0.22 else -0.08)
		bed(folder, x + math.cos(angle) * far, z + math.sin(angle) * far, small, shade, open)
	end
	local heart = if color == Palette.Flowers[3] then Palette.Flowers[2] else Kit.Shade(color, 0.4)
	bed(folder, x + math.cos(turn) * radius * 0.3, z + math.sin(turn) * radius * 0.3, radius * 0.4, heart, open, 0.5)
	for index = 1, 6 do
		local angle = turn + 1 + index * 1.05
		local far = radius * (if index % 2 == 0 then 0.45 else 1.02)
		local px, pz = x + math.cos(angle) * far, z + math.sin(angle) * far
		if not open(px, pz, 2) then
			continue
		end
		local frame = Field.Frame(px, pz, angle * 3, 0.6)
		if index % 2 == 1 then
			Models.Place(folder, NATURE, "Grass", frame, dice.Range(1.6, 2.4))
		elseif index == 4 then
			Models.Place(
				folder,
				NATURE,
				if dice.Range(0, 1) < 0.5 then "Poppy" else "Lavender",
				frame,
				dice.Range(2, 2.8)
			)
		else
			local tint = Kit.Shade(color, 0.3)
			Models.Place(
				folder,
				NATURE,
				BLOOMS[index // 2],
				frame * CFrame.new(0, 0.4, 0),
				dice.Range(2.2, 3.2),
				{ Tint = tint }
			)
		end
	end
end

-- A daisy for giants: it looks to the south, where the sun stands.
function HomeGarden.Daisy(folder: Instance, foot: Vector3, height: number, color: Color3, dice: Kit.Dice)
	local turn = dice.Range(-0.7, 0.7)
	local out = Vector3.new(math.sin(turn), 0, math.cos(turn))
	Models.Place(
		folder,
		SET,
		"GiantDaisy",
		CFrame.lookAt(foot, foot + out),
		height / 30,
		{ Shadow = true, Tint = color }
	)
end

-- Three daisies of different height, the tallest behind, with grass at their feet.
function HomeGarden.Daisies(folder: Instance, x: number, z: number, height: number, open: Open, dice: Kit.Dice)
	local petals = { WHITE, WHITE, Color3.fromRGB(255, 232, 240) }
	for index = 0, 2 do
		local angle = index * 2.2 + dice.Range(0, 0.6)
		local far = index * height * 0.26
		local px, pz = x + math.cos(angle) * far, z + math.sin(angle) * far
		if open(px, pz, 3) then
			HomeGarden.Daisy(folder, Field.At(px, pz), height * (1 - index * 0.24), petals[index + 1], dice)
			Models.Place(folder, NATURE, "Grass", Field.Frame(px + 1, pz - 1, angle, 0.6), height / 12)
		end
	end
end

-- A clipped hedge in a soft bow from one place to another, higher towards its far end, where a clipped ball with a
-- bloom stands on it.
function HomeGarden.Hedge(folder: Instance, from: Vector3, to: Vector3, size: number, open: Open, dice: Kit.Dice)
	local count = math.max(2, math.floor((to - from).Magnitude / (size * 1.5)))
	local side = Vector3.new(-(to - from).Z, 0, (to - from).X).Unit
	local function point(share: number): Vector3
		local at = from:Lerp(to, share) + side * math.sin(share * math.pi) * size * 0.8
		return Field.At(at.X, at.Z)
	end
	for index = 0, count - 1 do
		local share = (index + 0.5) / count
		local a, b = point(index / count), point((index + 1) / count)
		local middle = (a + b) / 2
		if not open(middle.X, middle.Z, size * 0.6) then
			continue
		end
		local grown = (0.72 + share * 0.4) * size + dice.Range(-0.5, 0.5)
		local frame = CFrame.lookAt(middle, middle + (b - a)) * CFrame.Angles(0, math.pi / 2, 0)
		local scale = Vector3.new((b - a).Magnitude * 1.12 / 6, grown * 1.15 / 2.3, grown * 1.3 / 2.27)
		Models.Place(folder, NATURE, "Hedge", frame, scale, {
			Shadow = true,
			Tint = Kit.Shade(WHITE, -dice.Range(0, 0.12)),
		})
	end
	local last = point(1)
	if open(last.X, last.Z, size * 0.6) then
		local turn = CFrame.new(last) * CFrame.Angles(0, dice.Range(0, 6), 0)
		Models.Place(folder, SET, "Topiary", turn, size * 1.25 / 4.4, { Shadow = true })
	end
end

-- Rows of fruit trees. A giant walked through once: one tree lies flat in a footprint, the apples rolled away.
function HomeGarden.Orchard(folder: Instance, x: number, z: number, turn: number, open: Open, dice: Kit.Dice)
	local way = Vector3.new(math.cos(turn), 0, math.sin(turn))
	local side = Vector3.new(-way.Z, 0, way.X)
	local APART = 30
	for row = -1, 1 do
		for column = -2, 1 do
			local at = Vector3.new(x, 0, z) + way * (column + 0.5) * APART + side * row * APART
			if not open(at.X, at.Z, 6) or slope(at.X, at.Z, 8) > 0.3 then
				continue
			end
			local foot = Field.At(at.X, at.Z)
			if row == 0 and column == 0 then
				-- The footprint, and what is left of the tree
				Models.Place(folder, SET, "Footprint", Field.Frame(at.X, at.Z, turn + 0.4), 1.25)
				local trunk = foot + side * 9
				Models.Place(folder, NATURE, "Log", CFrame.lookAt(trunk, trunk + way), 1.4, { Shadow = true })
				for apple = 1, 2 do
					local roll = at + way * (4 + apple * 12) + side * dice.Range(-5, 5)
					local frame = Field.Frame(roll.X, roll.Z, apple * 2.2, 0)
					Models.Place(folder, SET, "Apples", frame, 1.1, { Shadow = true })
				end
				continue
			end
			local height = dice.Range(18, 23)
			local frame = CFrame.new(foot - Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0)
			if (row + column) % 3 == 0 then
				HomeThings.BlossomTree(folder, foot - Vector3.new(0, 0.4, 0), height, dice)
			else
				Models.Place(folder, NATURE, "Apple", frame, height / 16, { Shadow = true })
			end
			if (row + column) % 2 == 0 then
				-- A basket of the tiny people, as full as they could get it
				local basket = foot + side * 6 + way * 4
				Models.Place(folder, SET, "Basket", Field.Frame(basket.X, basket.Z, row + column, 0), 1.2)
			else
				local grass = foot - side * 5 + way * 3
				Models.Place(folder, NATURE, "Grass", Field.Frame(grass.X, grass.Z, column, 0.6), 1.5)
			end
		end
	end
	-- A low hedge on the weather side
	local back = Vector3.new(x, 0, z) - side * APART * 1.8
	HomeGarden.Hedge(folder, back - way * APART * 2, back + way * APART * 1.6, 7, open, dice)
end

-- The pond: a footprint as long as a house row that filled with water. Ducks swim round between the toes.
function HomeGarden.Pond(folder: Instance, x: number, z: number, turn: number, dice: Kit.Dice)
	local base = CFrame.new(Field.At(x, z)) * CFrame.Angles(0, turn, 0)
	Models.Place(folder, SET, "Pond", base, 1, { Name = "Water" })
	local WATER = 0.5
	-- Lilies
	for lily = 1, 5 do
		local angle = lily * 1.9
		local frame = base * CFrame.new(math.cos(angle) * 11, WATER, math.sin(angle) * 11 + (lily % 2) * 14)
		Models.Place(folder, NATURE, "Lily", frame * CFrame.Angles(0, angle, 0), dice.Range(0.8, 1.3))
	end
	-- Mother duck and her row, swimming round
	for duck = 0, 3 do
		local angle = 3.6 - duck * 0.3
		local at = base * CFrame.new(math.cos(angle) * 14, WATER, math.sin(angle) * 14)
		local frame = at * CFrame.Angles(0, -angle + dice.Range(-0.2, 0.2), 0)
		if duck == 0 then
			Models.Place(folder, SET, "Duck", frame, 1.5, { Name = "Duck" })
		else
			Models.Place(folder, SET, "Duck", frame, 0.8, { Name = "Duckling", Tint = DUCKLING })
		end
	end
	-- Reeds at the heel, and the landing stage of the tiny people with their boat
	for reed = 1, 3 do
		local foot = (base * CFrame.new(-10 + reed * 9, 0, 41 - (reed % 2) * 4)).Position
		HomeGarden.Reeds(folder, Field.At(foot.X, foot.Z), dice)
	end
	local stage = base * CFrame.new(27, WATER + 0.7, 6) * CFrame.Angles(0, math.pi / 2, 0)
	Models.Place(folder, SET, "Jetty", stage, 0.6, { Shadow = true })
	Models.Place(
		folder,
		SET,
		"Boat",
		base * CFrame.new(13, WATER, 11) * CFrame.Angles(0, 0.5, 0),
		0.9,
		{ Shadow = true }
	)
end

-- A clump of reeds with cattails.
function HomeGarden.Reeds(folder: Instance, foot: Vector3, dice: Kit.Dice)
	local frame = CFrame.new(foot - Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0)
	Models.Place(folder, NATURE, "Reeds", frame, dice.Range(1.7, 2.3))
end

return table.freeze(HomeGarden)
