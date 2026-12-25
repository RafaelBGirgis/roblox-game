--!strict
-- Elderwood. Build makes what stands all over the region, Discoveries what stands at its places in DiscoveryConfig.
local World = script.Parent.Parent
local ElderPlaces = require(World.Places.ElderPlaces)
local ElderScenes = require(World.Places.ElderScenes)
local ElderTrees = require(World.Places.ElderTrees)
local Field = require(World.Field)
local Kit = require(World.Kit)
local OddPlaces = require(World.Places.OddPlaces)

local ELDER = { X = 1646, Z = 1452 }
local APART = 74 -- between two big trunks; the widest golem is 40

-- The four trees with houses, how high they are and where the deck is, in studs above 0
local HOUSES = {
	{ X = 1205, Z = 1452, Height = 168, Deck = 110 },
	{ X = 1290, Z = 1528, Height = 170, Deck = 101 },
	{ X = 1152, Z = 1556, Height = 166, Deck = 96 },
	{ X = 1236, Z = 1640, Height = 164, Deck = 121 },
}
local BRIDGES = { { 1, 2 }, { 1, 3 }, { 3, 4 } }
local DECK = 14

local TREES = 39 -- and the four with houses
-- Seen from between trunks: the Hollow Tree, the Moon Mushrooms, the waystone, the road in the west, the brook
local SIGHTS = {
	{ 1876, 1628 },
	{ 1634, 1992 },
	{ 1410, 1776 },
	{ 1020, 1420 },
	{ 1500, 1330 },
	{ 1560, 1720 },
	{ 1210, 1540 },
	{ 1180, 2060 },
}

-- Fallen trunks: one is a bridge over the brook
local FALLEN = {
	{ 1238, 1932, 1362, 1948, 9 },
	{ 1790, 1700, 1836, 1804, 8 },
	{ 912, 1402, 1012, 1388, 8.5 },
	{ 1470, 1062, 1562, 1020, 7.5 },
}

type Place = { At: Vector3, Score: number }
type Spot = { X: number, Z: number, Room: number }

local function clear(spots: { Spot }, x: number, z: number, room: number): boolean
	for _, spot in spots do
		local reach = spot.Room + room
		if (x - spot.X) ^ 2 + (z - spot.Z) ^ 2 < reach * reach then
			return false
		end
	end
	return true
end

-- A few things that like to grow together, `out` studs from a trunk's middle.
local function undergrowth(folder: Instance, x: number, z: number, out: number, dice: Kit.Dice)
	local angle = dice.Range(0, 7)
	local kind = dice.Range(0, 1)
	local function at(turn: number, distance: number): Vector3?
		local px, pz = x + math.cos(angle + turn) * distance, z + math.sin(angle + turn) * distance
		return if Field.IsFree(px, pz, 3) and Field.At(px, pz).Y > -4 then Field.At(px, pz) else nil
	end
	local function fern(turn: number, distance: number, height: number)
		local foot = at(turn, distance)
		if foot then
			ElderTrees.Fern(folder, foot, height, dice)
		end
	end
	if kind < 0.42 then
		fern(0, out, dice.Range(9, 14))
		fern(0.5, out * 1.15, dice.Range(6, 9))
	elseif kind < 0.72 then
		local pick = math.floor(dice.Range(0, 4))
		for index = 1, 3 do
			local foot = at(index * 0.32, out * (0.9 + index % 2 * 0.25))
			if foot then
				ElderTrees.Mushroom(folder, foot, dice.Range(4, 8) + (index % 2) * 6, pick, dice)
			end
		end
	else
		local foot = at(0, out * 1.2)
		if foot then
			ElderTrees.Boulder(folder, foot, dice.Range(6, 15), dice)
		end
		fern(0.45, out * 1.1, dice.Range(7, 11))
	end
end

-- The small scenes, spread over the clearings. Their own dice, so that the trees stand where they always stood.
local SCENES = { "Stump", "Ring", "Hoard", "Ring", "Hoard", "Ring", "Hoard" }

local function scenes(folder: Folder, spots: { Spot })
	local dice = Kit.Dice(6107)
	local open: { Vector3 } = {}
	Field.Scatter("Elderwood", dice, { Apart = 130, Radius = 36, Slope = 0.22, From = 3 }, function(at)
		if clear(spots, at.X, at.Z, 44) then
			table.insert(open, at)
		end
	end)
	local ground = function(x: number, z: number): Vector3
		return Field.At(x, z)
	end
	local stump = false
	for index, kind in SCENES do
		local at = open[math.floor((index - 0.5) * #open / #SCENES) + 1]
		if at == nil then
			break
		end
		if kind == "Stump" and not stump then
			-- The stump is solid and wants the most room: the open place with that much room nearest to the middle
			stump = true
			local best: Vector3?, least = nil, math.huge
			for _, wide in open do
				local far = (wide.X - 1400) ^ 2 + (wide.Z - 1640) ^ 2
				if far < least and clear(spots, wide.X, wide.Z, 74) then
					best, least = wide, far
				end
			end
			if best then
				ElderScenes.DanceStump(folder, best, dice)
				table.insert(spots, { X = best.X, Z = best.Z, Room = 60 })
			end
		end
		if not clear(spots, at.X, at.Z, 40) then
			continue
		end
		table.insert(spots, { X = at.X, Z = at.Z, Room = 40 })
		if kind == "Hoard" then
			ElderScenes.Hoard(folder, at, dice)
		else
			ElderScenes.GlowRing(folder, ground, at, dice)
		end
	end
	local camps = 0
	Field.AlongRoads("Elderwood", 330, function(at, way)
		local x, z = at.X - way.Z * 26, at.Z + way.X * 26
		if camps < 2 and Field.IsFree(x, z, 16) and clear(spots, x, z, 22) and Field.At(x, z).Y > 2 then
			camps += 1
			ElderScenes.TwigCamp(folder, Field.Frame(x, z, math.atan2(way.Z, way.X), 0.6))
			table.insert(spots, { X = x, Z = z, Room = 18 })
		end
	end)
end

local Elderwood = {}

function Elderwood.Build(folder: Folder, dice: Kit.Dice)
	ElderTrees.Elder(Field.Landmark(folder, "Elder"), Field.At(ELDER.X, ELDER.Z), dice)
	local spots: { Spot } = { { X = ELDER.X, Z = ELDER.Z, Room = 62 } }

	local village = Kit.Folder(folder, "TreeHouses")
	local big = Kit.Folder(folder, "Trees")
	local decks: { Vector3 } = {}
	for index, house in HOUSES do
		ElderTrees.Round(big, Field.At(house.X, house.Z), house.Height, dice)
		decks[index] = Vector3.new(house.X, house.Deck, house.Z)
		table.insert(spots, { X = house.X, Z = house.Z, Room = APART / 2 })
	end
	for index, house in HOUSES do
		local other = decks[if index == 4 then 3 elseif index == 1 then 2 else 1]
		ElderPlaces.TreeHouse(
			village,
			decks[index],
			DECK,
			Vector3.new(other.X - house.X, 0, other.Z - house.Z).Unit,
			index
		)
	end
	for _, bridge in BRIDGES do
		local a, b = decks[bridge[1]], decks[bridge[2]]
		local way = Vector3.new(b.X - a.X, 0, b.Z - a.Z).Unit * (DECK - 1)
		ElderPlaces.RopeBridge(village, a + way, b - way, 7)
	end

	local floor = Kit.Folder(folder, "Floor")
	for _, log in FALLEN do
		ElderTrees.Fallen(floor, Field.At(log[1], log[2]), Field.At(log[3], log[4]), log[5], dice)
		for share = 0.1, 0.9, 0.2 do
			table.insert(
				spots,
				{ X = log[1] + (log[3] - log[1]) * share, Z = log[2] + (log[4] - log[2]) * share, Room = 14 }
			)
		end
	end

	-- Trees stand in groves with clearings between them, and closer together where people walk and look
	local places: { Place } = {}
	Field.Scatter("Elderwood", dice, { Apart = 62, Radius = 20, Slope = 0.7, From = 0 }, function(at)
		local score = math.noise(at.X / 240, 5.3, at.Z / 240) + dice.Range(-0.12, 0.12)
		for _, sight in SIGHTS do
			local distance = math.sqrt((at.X - sight[1]) ^ 2 + (at.Z - sight[2]) ^ 2)
			score += 0.6 * math.max(0, 1 - math.abs(distance - 115) / 90)
		end
		table.insert(places, { At = at, Score = score })
	end)
	table.sort(places, function(one: Place, other: Place): boolean
		return one.Score > other.Score
	end)
	local trees: { Vector3 } = {}
	for _, place in places do
		local at = place.At
		if #trees >= TREES then
			break
		elseif not clear(spots, at.X, at.Z, APART / 2) then
			continue
		end
		table.insert(spots, { X = at.X, Z = at.Z, Room = APART / 2 })
		table.insert(trees, at)
		local kind = dice.Range(0, 1)
		-- The best places have the tallest trees
		local height = math.clamp(166 - #trees * 1.3 + dice.Range(-26, 18), 90, 170)
		if kind < 0.45 then
			ElderTrees.Layered(big, at, height, dice)
		elseif kind < 0.75 then
			ElderTrees.Round(big, at, height, dice)
		else
			ElderTrees.Spire(big, at, height * 1.03, dice)
		end
	end
	for _, at in trees do
		undergrowth(floor, at.X, at.Z, dice.Range(19, 25), dice)
	end

	-- The edges of the clearings: half grown trees and places where the sun comes through
	local young, shafts = 0, 0
	Field.Scatter("Elderwood", dice, { Apart = 200, Radius = 10, Slope = 0.6, From = 0 }, function(at)
		if young < 12 and clear(spots, at.X, at.Z, 12) and math.noise(at.X / 240, 5.3, at.Z / 240) > -0.3 then
			young += 1
			ElderTrees.Young(floor, at, dice.Range(30, 62), dice)
			table.insert(spots, { X = at.X, Z = at.Z, Room = 8 })
		end
	end)
	for index, at in trees do
		local x, z = at.X + 42, at.Z - 14
		if shafts < 8 and index % 4 == 1 and Field.IsFree(x, z, 10) and Field.At(x, z).Y > -2 then
			shafts += 1
			ElderPlaces.LightSpot(floor, Field.At(x, z), Field.Frame(x, z, 0), dice.Range(8, 12))
		end
	end

	local side = 1
	Field.AlongRoads("Elderwood", 112, function(at, way)
		side = -side
		local right = Vector3.new(-way.Z, 0, way.X) * side
		local foot = Field.At(at.X + right.X * 9, at.Z + right.Z * 9)
		if foot.Y > -4 then
			ElderPlaces.Lantern(floor, foot, -right, dice.Range(12, 16))
		end
	end)

	scenes(Kit.Folder(folder, "Scenes"), spots)
end

Elderwood.Discoveries = {
	HollowTree = function(folder: Folder, base: CFrame, dice: Kit.Dice)
		ElderPlaces.HollowTree(folder, base, dice)
	end,
	MoonMushrooms = function(folder: Folder, base: CFrame, dice: Kit.Dice, lights: OddPlaces.Lights)
		ElderPlaces.MoonMushrooms(folder, base, dice, lights)
	end,
}

return table.freeze(Elderwood)
