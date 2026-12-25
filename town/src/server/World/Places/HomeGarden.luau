--!strict
-- The gardens of the Waking Meadow: flower carpets in big soft drifts, daisies as tall as a golem, round hedges that
-- frame the views, the orchard on the eastern rise and the pond that a giant's foot left behind.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Palette = require(World.Palette)
local HomeThings = require(World.Places.HomeThings)
local Land = require(ReplicatedStorage.Shared.World.Land)

export type Open = (x: number, z: number, radius: number) -> boolean

local FUZZ: Kit.Props = { Material = Enum.Material.Grass }
local WOOD: Kit.Props = { Material = Enum.Material.Wood }
local GLOW: Kit.Props = { Material = Enum.Material.Neon }
local WATER: Kit.Props = { Material = Enum.Material.Glass }
local HEDGE = Color3.fromRGB(58, 132, 78)
local APPLE = Color3.fromRGB(232, 72, 62)
local EARTH = Color3.fromRGB(196, 164, 112)

local HomeGarden = {}

local function slope(x: number, z: number, reach: number): number
	local dx = math.abs(Land.HeightAt(x + reach, z) - Land.HeightAt(x - reach, z))
	local dz = math.abs(Land.HeightAt(x, z + reach) - Land.HeightAt(x, z - reach))
	return math.max(dx, dz) / (reach * 2)
end

-- One flat cushion of blossoms that lies on the ground
local function patch(folder: Instance, x: number, z: number, radius: number, color: Color3, open: Open): boolean
	if slope(x, z, radius) > 0.22 or not open(x, z, radius * 0.6) then
		return false
	end
	Kit.Disc(folder, Field.Frame(x, z, 0) * CFrame.new(0, -0.5, 0), radius, 1.1, color, FUZZ)
	return true
end

-- A carpet of one colour with a lighter heart, and a few big blossoms standing out of it.
function HomeGarden.Carpet(
	folder: Instance,
	x: number,
	z: number,
	radius: number,
	color: Color3,
	open: Open,
	dice: Kit.Dice
)
	if not patch(folder, x, z, radius, color, open) then
		return
	end
	local turn = dice.Range(0, math.pi * 2)
	for index = 1, 2 do
		local angle = turn + index * 2.3
		local far = radius * dice.Range(0.85, 1.1)
		local small = radius * dice.Range(0.5, 0.7)
		patch(
			folder,
			x + math.cos(angle) * far,
			z + math.sin(angle) * far,
			small,
			Kit.Shade(color, if index == 1 then 0.22 else -0.08),
			open
		)
	end
	local heart = if color == Palette.Flowers[3] then Palette.Flowers[2] else Kit.Shade(color, 0.4)
	local middle = Field.Frame(x + math.cos(turn) * radius * 0.3, z + math.sin(turn) * radius * 0.3, 0)
	Kit.Disc(folder, middle * CFrame.new(0, -0.3, 0), radius * 0.36, 1.1, heart, FUZZ)
	for index = 1, 2 do
		local angle = turn + 1 + index * 2.6
		local at = Field.At(x + math.cos(angle) * radius * 0.7, z + math.sin(angle) * radius * 0.7)
		local size = dice.Range(1.5, 2.3)
		Kit.Ball(folder, at + Vector3.new(0, size * 0.8, 0), size, Kit.Shade(color, 0.3))
	end
end

-- A daisy for giants: it looks to the south, where the sun stands.
function HomeGarden.Daisy(folder: Instance, foot: Vector3, height: number, color: Color3, dice: Kit.Dice)
	local turn = dice.Range(-0.7, 0.7)
	local out = Vector3.new(math.sin(turn), 0, math.cos(turn))
	local top = foot + Vector3.new(0, height, 0) + out * height * 0.16
	Kit.Beam(folder, foot - Vector3.new(0, 1, 0), top, height * 0.055, Palette.Leaves[1])
	local face = CFrame.lookAt(top, top + out + Vector3.new(0, 0.5, 0)) * CFrame.Angles(-math.pi / 2, 0, 0)
	Kit.Disc(folder, face, height * 0.3, height * 0.035, color, { Shadow = true })
	Kit.Ball(folder, (face * CFrame.new(0, height * 0.03, 0)).Position, height * 0.12, Palette.HatBand, GLOW)
	local leaf = CFrame.lookAt(foot:Lerp(top, 0.3), foot:Lerp(top, 0.3) - out + Vector3.new(0, 0.6, 0))
	Kit.Disc(
		folder,
		leaf * CFrame.Angles(-1, 0, 0) * CFrame.new(0, 0, -height * 0.1),
		height * 0.11,
		0.6,
		Palette.Leaves[2]
	)
end

-- Three daisies of different height, the tallest behind.
function HomeGarden.Daisies(folder: Instance, x: number, z: number, height: number, open: Open, dice: Kit.Dice)
	local petals = { Palette.Flowers[3], Palette.Flowers[3], Color3.fromRGB(255, 232, 240) }
	for index = 0, 2 do
		local angle = index * 2.2 + dice.Range(0, 0.6)
		local far = index * height * 0.26
		local px, pz = x + math.cos(angle) * far, z + math.sin(angle) * far
		if open(px, pz, 3) then
			HomeGarden.Daisy(folder, Field.At(px, pz), height * (1 - index * 0.24), petals[index + 1], dice)
		end
	end
end

-- A hedge of round green lumps from one place to another, highest at its far end where a clipped ball stands on it.
function HomeGarden.Hedge(folder: Instance, from: Vector3, to: Vector3, size: number, open: Open, dice: Kit.Dice)
	local count = math.max(2, math.floor((to - from).Magnitude / (size * 1.25)))
	local side = Vector3.new(-(to - from).Z, 0, (to - from).X).Unit
	for index = 0, count do
		local share = index / count
		local at = from:Lerp(to, share) + side * math.sin(share * math.pi) * size * 0.8
		local radius = size * (0.72 + share * 0.4) + dice.Range(-0.6, 0.6)
		if not open(at.X, at.Z, radius * 0.8) then
			continue
		end
		local foot = Field.At(at.X, at.Z)
		local color = Kit.Shade(HEDGE, dice.Range(-0.05, 0.14))
		Kit.Ball(folder, foot + Vector3.new(0, radius * 0.3, 0), radius, color, FUZZ)
		if index == count then
			Kit.Ball(folder, foot + Vector3.new(0, radius * 1.75, 0), radius * 0.55, Kit.Shade(HEDGE, 0.2), FUZZ)
			Kit.Ball(folder, foot + Vector3.new(0, radius * 2.45, 0), radius * 0.3, Palette.Flowers[1 + count % 5])
		end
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
				local sole = Field.Frame(at.X, at.Z, turn + 0.4)
				Kit.Disc(folder, sole * CFrame.new(0, -0.6, 0), 9, 1, EARTH)
				Kit.Disc(folder, sole * CFrame.new(0, -0.6, 11), 6.5, 1, EARTH)
				Kit.Disc(folder, sole * CFrame.new(1, -0.2, 2), 6.4, 1, Color3.fromRGB(255, 196, 212), FUZZ)
				Kit.Beam(folder, foot + side * 4, foot + side * 13 + Vector3.new(0, 0.6, 0), 1.6, Palette.Trunk, WOOD)
				for apple = 1, 4 do
					local roll = at + way * (6 + apple * 7) + side * dice.Range(-5, 5)
					Kit.Ball(folder, Field.At(roll.X, roll.Z) + Vector3.new(0, 1.2, 0), 1.3, APPLE)
				end
				continue
			end
			local height = dice.Range(18, 23)
			HomeThings.BlossomTree(folder, foot - Vector3.new(0, 0.4, 0), height, dice)
			local hang = Vector3.new(dice.Range(-1, 1), 0, dice.Range(-1, 1)).Unit * height * 0.3
			Kit.Ball(folder, foot + hang + Vector3.new(0, height * 0.42, 0), 1.5, APPLE)
			if (row + column) % 2 == 0 then
				-- A basket of the tiny people, as full as they could get it
				local basket = foot + side * 5 + way * 3
				basket = Field.At(basket.X, basket.Z)
				Kit.Drum(folder, basket, 1.5, 1.4, Palette.Lace, WOOD)
				Kit.Ball(folder, basket + Vector3.new(0, 1.5, 0), 1.2, APPLE)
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
	local function pool(dx: number, dz: number, radius: number, rim: boolean)
		local frame = base * CFrame.new(dx, 0, dz)
		local ground = Land.HeightAt(frame.Position.X, frame.Position.Z)
		frame = frame + Vector3.new(0, ground - frame.Position.Y, 0)
		if rim then
			Kit.Disc(folder, frame * CFrame.new(0, -0.7, 0), radius + 3, 1.1, Palette.Sand)
		end
		Kit.Disc(folder, frame * CFrame.new(0, -0.6, 0), radius, 1.3, Palette.Puddle, WATER)
	end
	pool(0, 0, 21, true)
	pool(0, 24, 14, true)
	for toe = 1, 5 do
		local out = (toe - 3) * 9.4
		pool(out, -25 - (if toe == 1 then 3 else 0) + math.abs(toe - 2) * 1.6, if toe == 1 then 6.4 else 4.6, false)
	end
	-- Lilies that glow a little at night
	for lily = 1, 5 do
		local angle = lily * 1.9
		local at = (base * CFrame.new(math.cos(angle) * 11, 0.75, math.sin(angle) * 11 + (lily % 2) * 14)).Position
		Kit.Disc(folder, CFrame.new(at), dice.Range(2, 3.2), 0.3, Palette.Leaves[4])
		if lily % 2 == 1 then
			Kit.Ball(folder, at + Vector3.new(0, 0.8, 0), 0.9, Palette.Flowers[(lily % 3) + 1], GLOW)
		end
	end
	-- Mother duck and her row
	for duck = 0, 3 do
		local angle = 3.6 - duck * 0.34
		local size = if duck == 0 then 1.9 else 1.1
		local at = (base * CFrame.new(math.cos(angle) * 14, 0.7 + size * 0.6, math.sin(angle) * 14)).Position
		local color = if duck == 0 then Palette.Snow else Palette.HatBand
		Kit.Ball(folder, at, size, color)
		local ahead = Vector3.new(math.sin(angle), 0, -math.cos(angle))
		Kit.Ball(
			folder,
			at + base:VectorToWorldSpace(ahead) * size * 0.9 + Vector3.new(0, size * 0.8, 0),
			size * 0.6,
			color
		)
	end
	-- Reeds at the heel, and the landing stage of the tiny people with their boat
	for reed = 1, 3 do
		local foot = (base * CFrame.new(-10 + reed * 9, 0, 39 - (reed % 2) * 4)).Position
		HomeGarden.Reeds(folder, Field.At(foot.X, foot.Z), dice)
	end
	local stage = base * CFrame.new(22, 0.9, 6)
	Kit.Box(folder, stage, Vector3.new(7, 0.5, 2.2), Palette.Fence, WOOD)
	Kit.Box(
		folder,
		stage * CFrame.new(-6, -0.1, 2.4) * CFrame.Angles(0, 0.5, 0),
		Vector3.new(3.4, 0.9, 1.6),
		Palette.Roof
	)
end

-- A clump of reeds with one cattail.
function HomeGarden.Reeds(folder: Instance, foot: Vector3, dice: Kit.Dice)
	for blade = 1, 3 do
		local lean = Vector3.new(dice.Range(-2.6, 2.6), dice.Range(8, 13), dice.Range(-2.6, 2.6))
		local from = foot + Vector3.new(blade * 1.3 - 2.6, -0.5, dice.Range(-1, 1))
		Kit.Beam(folder, from, from + lean, 0.7, Palette.Leaves[blade])
		if blade == 2 then
			Kit.Beam(folder, from + lean * 0.86, from + lean * 1.08, 1.5, Palette.LeatherDark)
		end
	end
end

return table.freeze(HomeGarden)
