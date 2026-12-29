--!strict
-- Red Steps, the land of the Ember (THEME.md): banded red rock in great steps, dust, thorns, and dark cypresses where people
-- live. One road comes down past his shoulder to his feet, goes on through the village to the shore with smelter and kilns,
-- over the gorge and up to the waystone; the giants' gate and hearth lie at its ends. The deeds are in World/Deeds/RedSteps, the
-- village in client/Hamlets/RedSteps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local RedEmber = require(World.Places.RedEmber)
local HamletRules = require(ReplicatedStorage.Shared.HamletRules)
local Land = require(ReplicatedStorage.Shared.World.Land)
local Models = require(ReplicatedStorage.Shared.Models)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local SET, FOLK, NATURE, MARKS = "WorldRedSteps", "WorldRedStepsFolk", "WorldNature", "WorldMarks"
local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local RED = rgb(255, 178, 142) -- the grey rocks of WorldNature in this land's colour
local GREEN = rgb(176, 214, 128) -- dry grass where there is water
local FIRE = rgb(255, 140, 60)

-- Cliffs that close round the Ember like the back of a chair: x, z, foot, turned from his own way (degrees), wide, tall
local CHAIR: { { number } } = {
	{ -1118, 2349, 32, -34, 1.35, 1.75 },
	{ -984, 2296, 58, 26, 0.9, 1 },
	{ -1098, 2312, 60, -14, 1.5, 2.1 },
	{ -1010, 2278, 72, 12, 1.2, 1.35 },
	{ -1050, 2292, 66, 0, 1.8, 2.3 },
}
local CLIFF_TALL = 34 -- of the models, which are 40 wide
local MOST_CLIFFS = 58

-- Between the terraces of the village: middle, foot, height
local RISERS = { { -901.5, 2515.5, 7, 17.5 }, { -914, 2494, 23, 18 } }
local DOWNHILL, ASIDE = Vector3.new(0.5, 0, 0.866), Vector3.new(-0.866, 0, 0.5)

-- Planted by hand, along the road, in the shelter of cliffs and at the water: model, x, z, size
local TREES: { { any } } = {
	-- behind the village and at its ends
	{ "Cypress", -944, 2462, 1.15 },
	{ "Cypress", -937, 2452, 0.9 },
	{ "Cypress", -874, 2466, 1.1 },
	{ "Cypress", -866, 2474, 0.8 },
	{ "Cypress", -957, 2512, 0.95 },
	{ "Cypress", -951, 2521, 0.7 },
	{ "Olive", -872, 2444, 1.15 },
	{ "Olive", -884, 2408, 1 },
	-- by the lane and the smelter
	{ "Olive", -1003, 2497, 1.1 },
	{ "Cypress", -1008, 2482, 0.9 },
	{ "Olive", -1026, 2582, 1 },
	-- along the way down past the Ember
	{ "Cypress", -884, 2352, 1.15 },
	{ "Cypress", -880, 2340, 0.95 },
	{ "Cypress", -886, 2330, 0.75 },
	{ "Olive", -868, 2296, 1.1 },
	{ "Olive", -874, 2262, 1.2 },
	{ "Olive", -856, 2276, 0.9 },
	{ "Olive", -960, 2178, 1.1 },
	{ "Olive", -948, 2164, 0.9 },
	{ "Cypress", -1010, 2060, 1 },
	-- beside the way to the hearth
	{ "Olive", -1060, 2476, 1.1 },
	{ "Olive", -1078, 2482, 0.85 },
	{ "Olive", -1160, 2342, 1 },
	{ "Cypress", -1148, 2350, 0.9 },
	-- over the gorge: at the waystone, on the way to the gate, at the brickyard
	{ "Cypress", -712, 2662, 1.1 },
	{ "Cypress", -704, 2654, 0.85 },
	{ "Olive", -722, 2676, 1.05 },
	{ "Olive", -800, 2660, 0.95 },
	{ "Olive", -862, 2656, 1 },
	{ "Olive", -806, 2742, 1.1 },
	{ "Olive", -812, 2756, 0.9 },
	{ "Cypress", -596, 2560, 1.1 },
	{ "Cypress", -588, 2550, 0.8 },
	{ "Olive", -606, 2462, 1.1 },
	{ "Olive", -640, 2372, 1 },
}

-- Houses that are always there: model, x, z, what the door looks at (x, z), size
local HOUSES: { { any } } = {
	{ "ClayLow", -1037, 2525, -1016, 2556, 1.1 }, -- the coal burners
	{ "ClayTwo", -905, 2627, -880, 2618, 1.1 }, -- who keeps the bridge
	{ "ClayDome", -884, 2744, -856, 2734, 1.1 }, -- the brickmakers
}

local RedSteps = {}

local function plant(
	folder: Instance,
	set: string,
	name: string,
	x: number,
	z: number,
	size: number,
	tint: Color3?,
	dice: Kit.Dice
)
	local frame = CFrame.new(Field.At(x, z) - Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, dice.Range(0, math.pi * 2), 0)
	Models.Place(
		folder,
		set,
		name,
		frame,
		size,
		{ Shadow = size > 0.9 and name ~= "DryGrass" and name ~= "ThornBush", Tint = tint }
	)
end

local function way(degrees: number): Vector3
	return Vector3.new(math.cos(math.rad(degrees)), 0, math.sin(math.rad(degrees)))
end

-- A piece of cliff whose front looks along `front`
local function cliff(
	folder: Instance,
	index: number,
	x: number,
	foot: number,
	z: number,
	front: Vector3,
	scale: Vector3
)
	local at = Vector3.new(x, foot, z)
	Models.Place(folder, SET, if index % 2 == 0 then "CliffA" else "CliffB", CFrame.lookAt(at, at + front), scale, {
		Name = "Cliff",
		Shadow = true,
	})
end

-- Rock along the edges of the great steps, where one sees them from the road: as high as the step is there
local function cliffs(folder: Instance, dice: Kit.Dice)
	for index, row in CHAIR do
		cliff(folder, index, row[1], row[3], row[2], way(63 + row[4]), Vector3.new(row[5], row[6], 1.5))
	end
	for index, row in RISERS do
		for piece = -1, 1 do
			local at = Vector3.new(row[1], 0, row[2]) + ASIDE * piece * 21
			cliff(folder, index + piece, at.X, row[3], at.Z, DOWNHILL, Vector3.new(0.56, row[4] / CLIFF_TALL, 0.42))
		end
	end
	local taken: { Vector3 } = {}
	local spots: { Vector3 } = {}
	for x = -1250, -600, 13 do
		for z = 2090, 2780, 13 do
			table.insert(spots, Vector3.new(x + dice.Range(-5, 5), 0, z + dice.Range(-5, 5)))
		end
	end
	for _ = 1, #spots do
		if #taken >= MOST_CLIFFS then
			break
		end
		local pick = math.min(#spots, 1 + math.floor(dice.Range(0, #spots)))
		local at = table.remove(spots, pick) :: Vector3
		local x, z = at.X, at.Z
		local road = Land.RoadAt(x, z)
		if (road and road < 13) or HamletRules.OnGround(x, z, 10) or not Field.IsFree(x, z, 8) then
			continue
		end
		local rise = Vector3.new(
			Land.HeightAt(x + 4, z) - Land.HeightAt(x - 4, z),
			0,
			Land.HeightAt(x, z + 4) - Land.HeightAt(x, z - 4)
		) / 8
		if rise.Magnitude < 0.95 or (at - Vector3.new(-1040, 0, 2340)).Magnitude < 92 then
			continue
		end
		local up = rise.Unit
		-- Neither its ends nor its front may lie on a road
		local blocked = false
		for _, spot in
			{ { 17, 0 }, { -17, 0 }, { 0, -12 }, { 17, -10 }, { -17, -10 }, { 0, 14 }, { 17, 12 }, { -17, 12 } }
		do
			local px, pz = x - up.Z * spot[1] + up.X * spot[2], z + up.X * spot[1] + up.Z * spot[2]
			local other = Land.RoadAt(px, pz)
			blocked = blocked or (other ~= nil and other < 13)
		end
		if blocked then
			continue
		end
		local top, foot = -math.huge, math.huge
		for out = 6, 24, 6 do
			top = math.max(top, Land.HeightAt(x + up.X * out, z + up.Z * out))
			foot = math.min(foot, Land.HeightAt(x - up.X * out, z - up.Z * out))
		end
		foot = math.max(foot, WorldConfig.WaterLevel - 3)
		if top - foot < 16 or math.abs(Land.HeightAt(x, z) - (top + foot) / 2) > 6 then
			continue
		end
		local near = false
		for _, other in taken do
			near = near or (other - at).Magnitude < 27
		end
		if near then
			continue
		end
		table.insert(taken, at)
		local tall = (top - foot) / CLIFF_TALL * dice.Range(0.98, 1.06)
		cliff(folder, #taken, x, foot - 0.5, z, -up, Vector3.new(dice.Range(0.85, 1.1), tall, 0.9))
	end
end

local function fire(part: BasePart, range: number)
	local light = Instance.new("PointLight")
	light.Color = FIRE
	light.Range = range
	light.Brightness = 1.2
	light.Parent = part:FindFirstChild("Glow") or part
end

local function toward(x: number, z: number, toX: number, toZ: number): CFrame
	local foot = Field.At(x, z)
	return CFrame.lookAt(foot, Vector3.new(toX, foot.Y, toZ))
end

-- Where coal becomes iron: the smelter with its lean-to, two kilns in which wood turns to charcoal, and their wood
local function works(folder: Folder)
	local frame = toward(-1012, 2532, -990, 2562)
	fire(Models.Place(folder, SET, "Smelter", frame, 1.35, { Shadow = true }), 34)
	Kit.Drum(
		folder,
		frame.Position - Vector3.new(0, 2, 0),
		8,
		28,
		WHITE,
		{ Name = "Solid", Collide = true, Transparency = 1 }
	)
	RedEmber.Smoke(folder, frame.Position + Vector3.new(0, 28, 0), 2.6, 7)
	for index, spot in { { -957, 2563, 1.2 }, { -971, 2580, 1.05 } } do
		local kiln = toward(spot[1], spot[2], -1000, 2540)
		fire(Models.Place(folder, SET, "CoalKiln", kiln, spot[3], { Shadow = true }), 20)
		RedEmber.Smoke(folder, kiln.Position + Vector3.new(0, 9 * spot[3], 0), 1.5 + index * 0.2, 6)
	end
	for _, pile in { { -942, 2571, 0.4 }, { -1027, 2560, 1.9 } } do
		local wood = CFrame.new(Field.At(pile[1], pile[2])) * CFrame.Angles(0, pile[3], 0)
		Models.Place(folder, "WorldHomeFolk", "LogPile", wood, 1.5, { Shadow = true })
	end
end

local function houses(folder: Folder)
	for _, row in HOUSES do
		local frame = toward(row[2], row[3], row[4], row[5])
		local house = Models.Place(folder, FOLK, row[1], frame, row[6], { Name = "House", Shadow = true })
		local height = Models.Data(FOLK, row[1]).Size.Y * row[6]
		RedEmber.Smoke(folder, (house.CFrame * CFrame.new(-2, height / 2 - 1, 2)).Position, 0.9, 5)
	end
end

-- A handful of things that grow and lie together in the dust: a rock or two, a thorn bush in their lee, tussocks round them
local function handful(folder: Instance, x: number, z: number, rocks: number, dice: Kit.Dice)
	local function free(px: number, pz: number, room: number): boolean
		return Field.IsFree(px, pz, room)
			and Land.HeightAt(px, pz) > WorldConfig.WaterLevel + 3
			and Land.SlopeAt(px, pz) < 0.6
	end
	local turn = dice.Range(0, 6)
	for index = 1, rocks do
		local px, pz =
			x + math.cos(turn + index * 2) * 5 * (index - 1), z + math.sin(turn + index * 2) * 5 * (index - 1)
		if free(px, pz, 5) then
			plant(folder, NATURE, "BigRock", px, pz, dice.Range(0.7, 1.3) / index ^ 0.5, RED, dice)
		end
	end
	for index = 1, 5 do
		local out = 5 + index * 1.7
		local px, pz = x + math.cos(turn + index * 2.4) * out, z + math.sin(turn + index * 2.4) * out
		if free(px, pz, 2) then
			local thorn = index <= 2
			plant(folder, SET, if thorn then "ThornBush" else "DryGrass", px, pz, dice.Range(0.9, 1.6), nil, dice)
		end
	end
end

local function scrub(folder: Folder, dice: Kit.Dice)
	-- Beside the road, now left, now right
	local hand = 1
	Field.AlongRoads("RedSteps", 46, function(at, along)
		hand = -hand
		local side = Vector3.new(-along.Z, 0, along.X) * hand * dice.Range(17, 24)
		handful(folder, at.X + side.X, at.Z + side.Z, if dice.Range(0, 1) < 0.4 then 1 else 0, dice)
	end)
	-- Out in the open steps few and far between, in larger groups
	Field.Scatter("RedSteps", dice, { Apart = 118, Radius = 12, Slope = 0.3, From = 4, Most = 46 }, function(at)
		handful(folder, at.X, at.Z, if dice.Range(0, 1) < 0.6 then 2 else 0, dice)
		if dice.Range(0, 1) < 0.35 then
			local x, z = at.X + 9, at.Z - 8
			if Field.IsFree(x, z, 5) and Land.SlopeAt(x, z) < 0.5 then
				plant(folder, SET, "Olive", x, z, dice.Range(0.8, 1.2), nil, dice)
			end
		end
	end)
	-- Green at the foot of the gorge
	for z = 2110, 2620, 17 do
		for _, x in { -858, -842, -826, -810, -796 } do
			local px, pz = x + dice.Range(-6, 6), z + dice.Range(-6, 6)
			local height = Land.HeightAt(px, pz)
			if height > WorldConfig.WaterLevel - 1 and height < 7 and Field.IsFree(px, pz, 3) then
				if height < 0 and dice.Range(0, 1) < 0.6 then
					plant(folder, NATURE, "Reeds", px, pz, dice.Range(1, 1.6), nil, dice)
				elseif dice.Range(0, 1) < 0.6 then
					plant(folder, SET, "DryGrass", px, pz, dice.Range(1.1, 1.8), GREEN, dice)
				end
			end
		end
	end
end

-- Two old stones where the road from the Windy Downs enters the land of the Ember
local function gateStones(folder: Folder)
	for _, road in Land.Roads do
		for index = 1, #road - 1 do
			local a, b = road[index], road[index + 1]
			if Land.RegionAt(a[1], a[2]) == "Downs" and Land.RegionAt(b[1], b[2]) == "RedSteps" then
				local along = Vector3.new(b[1] - a[1], 0, b[2] - a[2]).Unit
				for _, hand in { -1, 1 } do
					local foot = Vector3.new(b[1], 0, b[2]) + Vector3.new(-along.Z, 0, along.X) * hand * 19
					local at = Field.At(foot.X, foot.Z)
					Models.Place(folder, MARKS, "GateStone", CFrame.lookAt(at, at - along), 1.2, {
						Shadow = true,
						Tint = rgb(255, 232, 216),
					})
				end
				return
			end
		end
	end
end

function RedSteps.Build(folder: Folder, dice: Kit.Dice)
	RedEmber.Build(folder)
	cliffs(Kit.Folder(folder, "Cliffs"), dice)
	works(Kit.Folder(folder, "Works"))
	houses(Kit.Folder(folder, "Houses"))
	gateStones(Kit.Folder(folder, "Gates"))
	local trees = Kit.Folder(folder, "Trees")
	for _, tree in TREES do
		plant(trees, SET, tree[1], tree[2], tree[3], tree[4], nil, dice)
	end
	scrub(Kit.Folder(folder, "Scrub"), dice)
end

RedSteps.Discoveries = {
	SunOven = RedEmber.Hearth,
	EchoArch = RedEmber.Gate,
}

return table.freeze(RedSteps)
