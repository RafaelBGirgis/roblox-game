--!strict
-- Elderwood. Build makes what stands all over the region, Discoveries what stands at its places in DiscoveryConfig.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local RegionConfig = require(ReplicatedStorage.Shared.Config.RegionConfig)
local World = script.Parent.Parent
local ElderPlaces = require(World.Places.ElderPlaces)
local ElderScenes = require(World.Places.ElderScenes)
local ElderFloor = require(World.Places.ElderFloor)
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
local DECK = 17

local TREES = 39 -- and the four with houses
local YOUNG = 10
local FILL = 460 -- small things on the floor between them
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

-- What grows round a trunk, `out` studs from its middle: beds and mounds in thick groups, every sixth a mushroom family.
local function undergrowth(folder: Instance, index: number, x: number, z: number, out: number, dice: Kit.Dice)
	local angle = dice.Range(0, 7)
	local function at(turn: number, distance: number, room: number): Vector3?
		local px, pz = x + math.cos(angle + turn) * distance, z + math.sin(angle + turn) * distance
		return if Field.IsFree(px, pz, room) and Field.At(px, pz).Y > -4 then Field.At(px, pz) else nil
	end
	local kind = index % 6
	if kind == 4 then
		local foot = at(0, out + 22, 16)
		if foot then
			ElderFloor.Family(folder, foot, index, dice)
		end
	elseif kind % 2 == 0 then
		local foot = at(0, out + 10, 12)
		if foot then
			ElderFloor.FernBed(folder, foot, dice.Range(30, 40), dice)
		end
		return
	elseif kind == 1 then
		local foot = at(0, out + 4, 6)
		if foot then
			ElderTrees.Boulder(folder, foot, dice.Range(8, 15), dice)
		end
	end
	local soft = at(2.2, out + dice.Range(6, 22), 14)
	if soft then
		ElderFloor.Mounds(folder, soft, dice.Range(44, 70), if kind == 3 then 2 else 1, kind == 5, dice)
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
		local at: Vector3? = open[math.floor((index - 0.5) * #open / #SCENES) + 1]
		if at == nil then
			break
		end
		if kind == "Stump" and not stump then
			-- The stump is solid and wants the most room: the open place with that much room nearest to the middle
			stump = true
			local best: Vector3? = nil
			local least = math.huge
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

-- The third pass: giants leaning on rocks, lanterns on the fallen, the brook's own plants, the dark heart.
local function more(floor: Folder, spots: { Spot }, dice: Kit.Dice)
	-- Where 130 studs in a row are free, nearest to the middle of the wood first
	local lying: { { At: Vector3, Way: Vector3, Far: number } } = {}
	Field.Scatter("Elderwood", dice, { Apart = 150, Radius = 30, Slope = 0.3, From = 2 }, function(at)
		if (at.X - ELDER.X) ^ 2 + (at.Z - ELDER.Z) ^ 2 < 200 ^ 2 then
			return
		end
		for turn = 0, 5 do
			local angle = turn * 1.05 + dice.Range(0, 1)
			local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
			-- Never uphill: small golems walk under its high end
			local fits = Field.At(at.X + way.X * 104, at.Z + way.Z * 104).Y < at.Y + 4
			for along = 0, 130, 13 do
				local x, z = at.X + way.X * along, at.Z + way.Z * along
				if not (Field.IsFree(x, z, 24) and clear(spots, x, z, 24) and Field.At(x, z).Y > 0) then
					fits = false
					break
				end
			end
			if fits then
				local far = math.sqrt((at.X - 1420) ^ 2 + (at.Z - 1620) ^ 2)
				table.insert(lying, { At = at, Way = way, Far = far })
				return
			end
		end
	end)
	table.sort(lying, function(one: any, other: any): boolean
		return one.Far < other.Far
	end)
	local leaning: { Vector3 } = {}
	for _, place in lying do
		local at, way = place.At, place.Way
		local apart = true
		for _, other in leaning do
			apart = apart and (other - at).Magnitude > 420
		end
		if apart and #leaning < 2 then
			local to = at + way * 130
			ElderFloor.Leaning(floor, at, Field.At(to.X, to.Z), 10, dice)
			table.insert(leaning, at)
			for along = 0, 130, 26 do
				table.insert(spots, { X = at.X + way.X * along, Z = at.Z + way.Z * along, Room = 20 })
			end
		end
	end
	for index, log in FALLEN do
		if index ~= 1 then
			local from, to = Field.At(log[1], log[2]), Field.At(log[3], log[4])
			local top = Vector3.new(0, log[5] * 1.6, 0)
			ElderFloor.Lanterns(floor, from:Lerp(to, 0.4) + top, from:Lerp(to, 0.72) + top * 0.94, 4)
		end
	end
	-- The clearings are not lawns either: moss in a few big groups, with quiet grass between
	Field.Scatter("Elderwood", dice, { Apart = 190, Radius = 30, Slope = 0.4, From = 1, Most = 7 }, function(at)
		if clear(spots, at.X, at.Z, 20) then
			ElderFloor.Mounds(floor, at, dice.Range(56, 84), 2, false, dice)
		end
	end)
	local wet = 0
	Field.Scatter(
		"Elderwood",
		dice,
		{ Apart = 74, Radius = 7, Slope = 1.2, From = -4.4, To = 1.5, Most = 15 },
		function(at)
			wet += 1
			ElderFloor.BrookLeaves(floor, at, wet % 2 == 0, dice)
		end
	)
	ElderFloor.Heart(floor, ELDER.X, ELDER.Z, dice, function(at: Vector3, radius: number)
		ElderPlaces.LightSpot(floor, Field.Frame(at.X, at.Z, 0), radius)
	end)
end

-- Where the brook is narrow enough, roots of the old trees step over it.
local function brookRoots(floor: Folder, dice: Kit.Dice)
	for _, river in RegionConfig.Rivers do
		if river.Name ~= "Elder Brook" then
			continue
		end
		for index = 1, #river.Points - 1 do
			local from = Vector3.new(river.Points[index][1], 0, river.Points[index][2])
			local to = Vector3.new(river.Points[index + 1][1], 0, river.Points[index + 1][2])
			local way = (to - from).Unit
			local across = Vector3.new(-way.Z, 0, way.X)
			for along = 50, (to - from).Magnitude - 20, 95 do
				local on = from + way * along
				-- From the deepest place out to both banks
				local middle, deepest = 0, math.huge
				for off = -45, 45, 3 do
					local high = Field.At(on.X + across.X * off, on.Z + across.Z * off).Y
					if high < deepest then
						middle, deepest = off, high
					end
				end
				local banks = {}
				for _, sign in { -1, 1 } do
					local off = 0
					while
						off < 60
						and Field.At(
								on.X + across.X * (middle + sign * off),
								on.Z + across.Z * (middle + sign * off)
							).Y
							< 1.5
					do
						off += 2
					end
					table.insert(banks, middle + sign * off)
				end
				local long = banks[2] - banks[1]
				local at = on + across * (banks[1] + banks[2]) / 2
				if
					deepest < -2
					and long < 74
					and Land.RegionAt(at.X, at.Z) == "Elderwood"
					and Field.IsFree(at.X, at.Z, 20)
				then
					ElderFloor.BrookRoot(floor, Vector3.new(at.X, 0.5, at.Z), across, long + 6, dice)
				end
			end
		end
	end
end

local Elderwood = {}

function Elderwood.Build(folder: Folder, dice: Kit.Dice)
	ElderTrees.Elder(Field.Landmark(folder, "Elder"), Field.At(ELDER.X, ELDER.Z))
	local spots: { Spot } = { { X = ELDER.X, Z = ELDER.Z, Room = 62 } }

	local village = Kit.Folder(folder, "TreeHouses")
	local big = Kit.Folder(folder, "Trees")
	local decks: { Vector3 } = {}
	for index, house in HOUSES do
		ElderTrees.House(big, Field.At(house.X, house.Z), house.Height, dice)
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
		ElderPlaces.RopeBridge(village, a + way, b - way)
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
	local grown = Kit.Dice(6211)
	for index, at in trees do
		undergrowth(floor, index, at.X, at.Z, grown.Range(19, 25), grown)
	end

	-- The edges of the clearings: half grown trees and places where the sun comes through
	local young, shafts = 0, 0
	Field.Scatter("Elderwood", dice, { Apart = 150, Radius = 10, Slope = 0.6, From = 0 }, function(at)
		if young < YOUNG and clear(spots, at.X, at.Z, 12) and math.noise(at.X / 240, 5.3, at.Z / 240) > -0.3 then
			young += 1
			ElderTrees.Young(floor, at, dice.Range(44, 96), dice)
			table.insert(spots, { X = at.X, Z = at.Z, Room = 8 })
		end
	end)
	for index, at in trees do
		local x, z = at.X + 42, at.Z - 14
		if shafts < 8 and index % 4 == 1 and Field.IsFree(x, z, 10) and Field.At(x, z).Y > -2 then
			shafts += 1
			ElderPlaces.LightSpot(floor, Field.Frame(x, z, 0), dice.Range(8, 12))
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
	more(floor, spots, grown)
	brookRoots(floor, grown)
	-- And everything between, so that the floor of the wood is full
	local filled = 0
	Field.Scatter("Elderwood", grown, { Apart = 40, Radius = 9, Slope = 0.7, From = 0.5, Most = FILL }, function(at)
		if clear(spots, at.X, at.Z, -12) then
			filled += 1
			ElderFloor.Filler(floor, at, filled, grown)
		end
	end)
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
