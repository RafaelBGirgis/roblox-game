--!strict
-- Elderwood, the forest of the Rooted One (THEME.md, Places/ElderSleeper). The road comes over the ridge in the west and
-- one sees him over the lake: Rootfold between his feet (client/Hamlets/Elderwood), the saw pit and the woodcutters'
-- grove to the south of it. Trees as thick as towers stand close round him and in a few old stands further out, with
-- open ground between them. What there is to do builds World/Deeds/Elderwood.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local ElderSleeper = require(World.Places.ElderSleeper)
local ElderTrees = require(World.Places.ElderTrees)
local Field = require(World.Field)
local Kit = require(World.Kit)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local OddPlaces = require(World.Places.OddPlaces)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local SET, FOLK, MARKS, NATURE = "WorldElderwood", "WorldElderwoodFolk", "WorldMarks", "WorldNature"
local WHITE = Color3.new(1, 1, 1)
local RUNE = Color3.fromRGB(127, 230, 242)
local PALE = Color3.fromRGB(238, 240, 232)

-- What was put somewhere by hand, and what one should see: x, z, radius. No trunk stands there
local TAKEN: { { number } } = {
	{ 1545, 1692, 78 }, -- he himself, and before him
	{ 1480, 1692, 72 },
	{ 1474, 1794, 44 }, -- his open hand
	{ 1420, 1772, 36 }, -- saw pit
	{ 1376, 1744, 20 },
	{ 1374, 1790, 20 },
	{ 1300, 1664, 34 }, -- the view from the road over the bridge to his face
	{ 1340, 1680, 40 },
	{ 1262, 1640, 34 },
	{ 1230, 1590, 30 },
	{ 1290, 1584, 28 },
	{ 1340, 1606, 30 },
	{ 1400, 1590, 64 }, -- the lake before him
	{ 1440, 1540, 70 },
	{ 1272, 1754, 16 },
}

-- The stands: x, z, trees, how tall the oldest is
local STANDS: { { number } } = {
	-- close round him
	{ 1648, 1634, 6, 196 },
	{ 1656, 1716, 6, 200 },
	{ 1618, 1562, 6, 188 },
	{ 1604, 1812, 6, 188 },
	{ 1536, 1846, 5, 176 },
	{ 1536, 1548, 3, 164 },
	{ 1720, 1670, 5, 190 },
	-- behind the grove, and down the valley of the brook
	{ 1480, 1910, 4, 172 },
	{ 1408, 1956, 3, 160 },
	{ 1440, 2070, 4, 168 },
	{ 1330, 2100, 3, 160 },
	-- the ridge in the west, on both sides of the road
	{ 1176, 1636, 5, 170 },
	{ 1130, 1560, 3, 160 },
	{ 1190, 1712, 4, 168 },
	{ 1246, 1476, 4, 170 },
	{ 1184, 1410, 3, 160 },
	{ 1120, 1880, 3, 160 },
	{ 1240, 2090, 3, 164 },
	-- north of the lake and round the First Tree
	{ 1350, 1430, 4, 168 },
	{ 1452, 1396, 2, 150 },
	{ 1580, 1420, 4, 172 },
	{ 1520, 1326, 4, 166 },
	{ 1570, 1240, 3, 160 },
	-- further out, a few and big
	{ 1790, 1600, 3, 180 },
	{ 1770, 1470, 3, 174 },
	{ 1760, 1830, 3, 176 },
	{ 1620, 1980, 3, 170 },
	{ 1010, 1560, 4, 160 },
	{ 1050, 1390, 3, 156 },
	{ 1040, 1760, 3, 160 },
	{ 950, 1330, 2, 150 },
	{ 780, 1500, 3, 150 },
}

-- Single trees that frame a view: x, z, tall, crown
local LONE: { { any } } = {
	{ 1284, 1530, 172, "Wide" }, -- beside the road where it comes down from the ridge
	{ 1318, 1756, 166, "Wide" }, -- the other side of that view
	{ 1364, 1772, 150, "Tall" },
	{ 1500, 1600, 150, "Tall" }, -- at the lake, before his right foot
	{ 1398, 1912, 158, "Wide" },
}

-- Where the sun comes through: x, z, how wide, studs over the ground
local SHAFTS: { { number } } = {
	{ 1484, 1782, 24, 26 }, -- on his open hand
	{ 1430, 1692, 18, 0 }, -- on the village
	{ 1400, 1782, 14, 0 },
	{ 1510, 1398, 24, 6 }, -- on the First Tree
	{ 1212, 1792, 16, 0 },
}
local TO_SUN = Vector3.new(-0.34, 0.65, 0.68).Unit
local SUNLIGHT = Color3.fromRGB(255, 236, 188)

local Elderwood = {}

local function clear(x: number, z: number, radius: number): boolean
	for _, spot in TAKEN do
		local room = spot[3] + radius
		if (x - spot[1]) ^ 2 + (z - spot[2]) ^ 2 < room * room then
			return false
		end
	end
	return ElderTrees.IsOpen(x, z, radius)
end

-- On the ground at (x, z), looking at (toX, toZ)
local function facing(x: number, z: number, toX: number, toZ: number, sink: number?): CFrame
	local at = Field.At(x, z) - Vector3.new(0, sink or 0.3, 0)
	return CFrame.lookAt(at, Vector3.new(toX, at.Y, toZ))
end

-- Smoke that climbs slowly out of `part`'s top
local function smoke(part: BasePart, at: Vector3, size: number)
	local top = Instance.new("Attachment")
	top.Position = at
	local plume = Instance.new("ParticleEmitter")
	plume.Texture = "rbxasset://textures/particles/smoke_main.dds" -- ships with Roblox
	plume.Color = ColorSequence.new(Color3.fromRGB(206, 210, 198), Color3.fromRGB(222, 224, 214))
	plume.Rate = 2.5
	plume.Lifetime = NumberRange.new(6, 9)
	plume.Speed = NumberRange.new(3, 4.5)
	plume.EmissionDirection = Enum.NormalId.Top
	plume.SpreadAngle = Vector2.new(6, 6)
	plume.Size = NumberSequence.new(size, size * 5)
	plume.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.7),
		NumberSequenceKeypoint.new(0.3, 0.75),
		NumberSequenceKeypoint.new(1, 1),
	})
	plume.Parent = top
	top.Parent = part
end

local function work(folder: Folder)
	Models.Place(folder, SET, "LogPile", facing(1412, 1752, 1396, 1752), 1.1, { Shadow = true })
	Models.Place(folder, SET, "LogPile", facing(1376, 1768, 1396, 1764), 1, { Shadow = true })
	local kiln = Models.Place(folder, SET, "Kiln", facing(1379, 1750, 1398, 1746), 1.15, { Shadow = true })
	smoke(kiln, Vector3.new(0, 4, 0), 1.6)
	-- The sawyers' house, and that of the mushroom pickers on the other side of the brook
	Models.Place(folder, FOLK, "Longhouse", facing(1374, 1792, 1402, 1790), 1.1, { Name = "House", Shadow = true })
	Models.Place(folder, FOLK, "Cabin", facing(1274, 1752, 1254, 1752), 1.1, { Name = "House", Shadow = true })
end

function Elderwood.Build(folder: Folder, dice: Kit.Dice)
	ElderSleeper.Build(folder)
	local ways = Kit.Folder(folder, "Ways")
	-- The giants' gate, where the road comes over the ridge
	for _, side in { -1, 1 } do
		Models.Place(
			ways,
			MARKS,
			"GateStone",
			facing(1222 + side * 14, 1554 - side * 11, 1222 + side * 14 - side * 16, 1554 - side * 11 - side * 19, 0.8),
			1.1,
			{ Shadow = true }
		)
	end
	-- Between his shins, where the road ends: the stones at which the village thanks him
	for index = 1, 3 do
		local angle = (index - 2) * 0.8
		local x, z = 1500 + math.cos(angle) * 14, 1690 + math.sin(angle) * 14
		Models.Place(ways, MARKS, `ListenStone{index}`, facing(x, z, 1488, 1690, 0.5), 0.8, { Shadow = true })
	end
	work(Kit.Folder(folder, "Work"))

	local woods = Kit.Folder(folder, "Woods")
	for _, row in LONE do
		local x, z = row[1] :: number, row[2] :: number
		ElderTrees.Great(woods, CFrame.new(Field.At(x, z) - Vector3.new(0, 1, 0)), row[3], row[4], 1.15)
		for low = 1, 4 do
			local angle = low * 1.6 + x
			ElderTrees.Shade(woods, x + math.cos(angle) * 15, z + math.sin(angle) * 15, low * 2, dice)
		end
	end
	for _, row in STANDS do
		ElderTrees.Stand(woods, row[1], row[2], row[3], row[4], clear, dice)
	end
	-- Ferns and reeds at the water, in a few thick groups
	for _, row in { { 1312, 1626 }, { 1346, 1560 }, { 1500, 1622 }, { 1330, 1728 }, { 1372, 1722 }, { 1480, 1482 } } do
		for index = 1, 5 do
			local x, z = row[1] + math.cos(index * 2.4) * index * 1.9, row[2] + math.sin(index * 2.4) * index * 1.9
			local at = Field.At(x, z)
			if at.Y > WorldConfig.WaterLevel - 2 and (Land.RoadAt(x, z) or 9) > 2 then
				local name = if at.Y < WorldConfig.WaterLevel + 3 then "Reeds" else "Fern"
				Models.Place(
					woods,
					NATURE,
					name,
					CFrame.new(at) * CFrame.Angles(0, index * 1.9, 0),
					dice.Range(1.3, 2.1)
				)
			end
		end
	end

	local light = Kit.Folder(folder, "Light")
	for _, row in SHAFTS do
		local at = Field.At(row[1], row[2]) + Vector3.new(0, row[4] - 6, 0)
		Models.Place(
			light,
			SET,
			"Shaft",
			CFrame.lookAt(at, at + TO_SUN),
			Vector3.new(row[3], row[3], 190),
			{ Transparency = 0.93, Tint = SUNLIGHT }
		)
	end
end

Elderwood.Discoveries = {
	-- The First Tree: a broken hollow stump as wide as a keep, and a young tree that grows out of its heart
	HollowTree = function(folder: Folder, base: CFrame, dice: Kit.Dice)
		local at = base.Position
		local frame = CFrame.lookAt(at, Vector3.new(1494, at.Y, 1446))
		Models.Place(folder, SET, "FirstTree", frame, 1, { Shadow = true })
		ElderTrees.Great(folder, frame * CFrame.new(0, -0.5, 3), 62, "Tall", 1, false)
		-- Solid all round but for the opening in front
		for index = 1, 8 do
			local angle = index * math.pi * 2 / 9
			local out = frame * CFrame.Angles(0, angle, 0)
			Kit.Box(
				folder,
				out * CFrame.new(0, 14, -19),
				Vector3.new(14, 32, 7),
				WHITE,
				{ Name = "Solid", Collide = true, Transparency = 1 }
			)
		end
		for index = 1, 6 do
			local angle = 0.5 + index * 0.9
			local foot = frame * Vector3.new(math.sin(angle) * 31, 0, -math.cos(angle) * 31)
			if index % 2 == 0 then
				ElderTrees.Caps(folder, foot, dice.Range(1.2, 1.8), dice)
			else
				Models.Place(folder, NATURE, "Fern", CFrame.new(foot) * CFrame.Angles(0, index, 0), 2.4)
			end
		end
		Models.Place(folder, SET, "Shelves", frame * CFrame.Angles(0, -0.7, 0) * CFrame.new(0, 10, -21), 1.8)
		Models.Place(folder, MARKS, "ListenStone1", frame * CFrame.new(17, -0.4, -30), 0.9, { Shadow = true })
	end,
	-- The Pale Ring: graves of the first foresters inside a ring of white mushrooms, which shine a little at night
	MoonMushrooms = function(folder: Folder, base: CFrame, dice: Kit.Dice, lights: OddPlaces.Lights)
		local frame = CFrame.lookAt(base.Position, Vector3.new(1206, base.Position.Y, 1950))
		local function glow(part: BasePart)
			part.Name = "Moonlight"
			part.Material = Enum.Material.Neon
			table.insert(lights.Fireflies, part)
		end
		for index = 1, 15 do
			local angle = index * math.pi * 2 / 16
			local out = 27 + math.sin(index * 2.1) * 1.6
			local foot = frame * Vector3.new(math.sin(angle) * out, 0, -math.cos(angle) * out)
			local size = dice.Range(1.5, 2.6)
			ElderTrees.Caps(folder, foot, size, dice, PALE)
			glow(Kit.Ball(folder, foot + Vector3.new(0.4, size * 1.9, 0), size * 0.32, RUNE))
		end
		-- Five graves: a stone at the head of each, and a low bed of moss
		for index = 1, 5 do
			local x = (index - 3) * 8.4
			local head = frame
				* CFrame.new(x, -0.4, 7 - math.abs(index - 3) * 2.4)
				* CFrame.Angles(0, (index - 3) * 0.16, 0)
			Models.Place(folder, MARKS, "Menhir", head, if index == 3 then 1.9 else 1.25, { Shadow = true })
			Models.Place(folder, MARKS, "MossSeat", head * CFrame.new(0, 0.1, -5.4), Vector3.new(0.9, 1, 2.1))
		end
		-- The sign of the forest, small, on the middle stone
		local face = frame * CFrame.new(0, 5.6, 5.1)
		glow(Kit.Box(folder, face, Vector3.new(0.3, 4, 0.3), RUNE))
		glow(
			Kit.Box(
				folder,
				face * CFrame.new(0.7, 0.7, 0) * CFrame.Angles(0, 0, -0.75),
				Vector3.new(0.3, 1.9, 0.3),
				RUNE
			)
		)
		glow(
			Kit.Box(folder, face * CFrame.new(-0.7, 0, 0) * CFrame.Angles(0, 0, 0.75), Vector3.new(0.3, 1.9, 0.3), RUNE)
		)
		for index = 1, 4 do
			local angle = 0.8 + index * 1.35
			local foot = frame * CFrame.new(math.sin(angle) * 37, 0, -math.cos(angle) * 37)
			Models.Place(folder, NATURE, "Fern", foot, 2.2)
		end
		local air = Kit.Box(folder, frame * CFrame.new(0, 8, 0), Vector3.new(50, 12, 50), RUNE, { Transparency = 1 })
		local spores = Instance.new("ParticleEmitter")
		spores.Name = "Swarm"
		spores.Texture = "rbxasset://textures/particles/sparkles_main.dds" -- ships with Roblox
		spores.Rate = 9
		spores.Lifetime = NumberRange.new(4, 7)
		spores.Speed = NumberRange.new(0.6, 1.6)
		spores.SpreadAngle = Vector2.new(180, 180)
		spores.Size = NumberSequence.new(0.7)
		spores.LightEmission = 1
		spores.LightInfluence = 0
		spores.Color = ColorSequence.new(RUNE, RUNE)
		spores.Enabled = false
		spores.Parent = air
		table.insert(lights.Swarm, spores)
	end,
}

return table.freeze(Elderwood)
