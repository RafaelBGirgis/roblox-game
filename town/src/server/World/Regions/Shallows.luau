--!strict
-- Coral Shallows. Build makes what stands all over the region, Discoveries what stands at its places in DiscoveryConfig.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local OddPlaces = require(World.Places.OddPlaces)
local ShallowsFolk = require(World.Places.ShallowsFolk)
local ShallowsReef = require(World.Places.ShallowsReef)
local ShallowsShore = require(World.Places.ShallowsShore)
local ShallowsWreck = require(World.Places.ShallowsWreck)
local Land = require(ReplicatedStorage.Shared.World.Land)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local SURFACE = WorldConfig.WaterLevel

-- Huts, how many, where the pier starts, and which way it goes
local VILLAGES = {
	{ X = 588, Z = 2425, Count = 6, PierX = 642, PierZ = 2432, OutX = 1, OutZ = 0.1 },
	{ X = 738, Z = 2892, Count = 5, PierX = 694, PierZ = 2890, OutX = -1, OutZ = 0.15 },
	{ X = 82, Z = 2706, Count = 4, PierX = 120, PierZ = 2716, OutX = 1, OutZ = -0.1 },
}
local CASTLES = {
	{ X = 708, Z = 2744, Size = 30, Turn = 0.6, Toys = true },
	{ X = 742, Z = 2806, Size = 17, Turn = 2.1, Toys = false },
	{ X = 640, Z = 3055, Size = 22, Turn = 3.6, Toys = false },
}
local ARCHES = {
	{ X = 330, Z = 2690, Wide = 44, Height = 52, Turn = 0.5 },
	{ X = 880, Z = 2490, Wide = 38, Height = 44, Turn = 1.2 },
	{ X = 560, Z = 2930, Wide = 36, Height = 38, Turn = -0.4 },
}
local GATE = Vector3.new(455, 0, 2800)
-- The fleet went down around here, and here an old giant sat fishing
local FLEET = { X = 560, Z = 2640, Ships = 6 }
local ROD = { X = 500, Z = 2880 }
-- Where the lagoon and the islands were bare: each thing settles on the nearest fitting ground
local SHORE = {
	Corals = {
		{ 390, 2700 },
		{ 510, 2750 },
		{ 545, 2930 },
		{ 620, 2880 },
		{ 300, 2620 },
		{ 860, 2600 },
		{ 700, 2380 },
		{ 340, 2930 },
	},
	Sandbars = { { 330, 2770 }, { 600, 2700 }, { 480, 2600 }, { 880, 2650 }, { 650, 2990 }, { 250, 2250 } },
	Lilies = { { 560, 2760 }, { 350, 2840 }, { 610, 2815 }, { 680, 2300 }, { 930, 2940 } },
	Moorings = { { 230, 2840 }, { 200, 2480 }, { 420, 2890 } },
	Beds = { { 440, 2700 }, { 560, 2830 }, { 480, 2950 }, { 290, 2700 }, { 900, 2560 } },
	Green = {
		{ 520, 2320 },
		{ 580, 2350 },
		{ 520, 2420 },
		{ 950, 2700 },
		{ 1000, 2780 },
		{ 930, 2810 },
		{ 760, 2920 },
		{ 840, 2920 },
		{ 780, 3020 },
		{ 200, 2210 },
	},
}

local Shallows = {}

function Shallows.Build(folder: Folder, dice: Kit.Dice)
	local taken: { { number } } = {}
	local function keep(x: number, z: number, radius: number)
		table.insert(taken, { x, z, radius })
	end
	local function isOpen(x: number, z: number, radius: number): boolean
		if Land.RegionAt(x, z) ~= "Shallows" or not Field.IsFree(x, z, radius) then
			return false
		end
		for _, spot in taken do
			if (spot[1] - x) ^ 2 + (spot[2] - z) ^ 2 < (spot[3] + radius) ^ 2 then
				return false
			end
		end
		return true
	end

	local gate = Field.At(GATE.X, GATE.Z)
	ShallowsReef.CoralGate(Field.Landmark(folder, "The Coral Gate"), gate, -0.68)
	keep(GATE.X, GATE.Z, 60)
	for index, village in VILLAGES do
		ShallowsFolk.Village(
			Kit.Folder(folder, `Village{index}`),
			Field.At(village.X, village.Z),
			village.Count,
			Field.At(village.PierX, village.PierZ),
			Vector3.new(village.OutX, 0, village.OutZ).Unit,
			dice
		)
		keep(village.X, village.Z, 20)
		keep(village.PierX + village.OutX * 14, village.PierZ, 20)
	end
	for _, castle in CASTLES do
		ShallowsFolk.Sandcastle(folder, Field.Frame(castle.X, castle.Z, castle.Turn, 0), castle.Size, castle.Toys)
		keep(castle.X, castle.Z, castle.Size * 1.2)
	end
	for _, arch in ARCHES do
		ShallowsReef.StoneArch(folder, Field.At(arch.X, arch.Z), arch.Wide, arch.Height, arch.Turn)
		keep(arch.X, arch.Z, arch.Wide * 0.8)
	end

	-- The nearest free spot whose ground is between two heights, looked for in rings: always the same one
	local function seek(x: number, z: number, radius: number, from: number, to: number): Vector3?
		for ring = 0, 9 do
			for step = 0, math.max(0, ring * 6 - 1) do
				local angle = step / math.max(1, ring * 6) * math.pi * 2
				local at = Field.At(x + math.cos(angle) * ring * 14, z + math.sin(angle) * ring * 14)
				if at.Y >= from and at.Y <= to and isOpen(at.X, at.Z, radius) then
					return at
				end
			end
		end
		return nil
	end

	-- A tiny fleet on the reef: the flagship high on a coral, the others in the sand around it
	local reefAt = seek(FLEET.X, FLEET.Z, 34, SURFACE - 7, SURFACE - 2.5)
	if reefAt then
		local fleet = Kit.Folder(folder, "Fleet")
		keep(reefAt.X, reefAt.Z, 34)
		-- A round coral head, and the biggest ship sits on top of it
		local bed = Vector3.new(reefAt.X, reefAt.Y - 0.5, reefAt.Z)
		ShallowsReef.Reaching(fleet, "CoralDome", bed, SURFACE, 4.6, 1.9, 0.4, Color3.fromRGB(246, 124, 206))
		ShallowsReef.Reaching(
			fleet,
			"CoralAntler",
			bed + Vector3.new(14, 0, 8),
			SURFACE,
			12,
			1.8,
			2,
			Color3.fromRGB(255, 164, 84)
		)
		ShallowsWreck.Ship(
			fleet,
			CFrame.new(reefAt.X, SURFACE + 4.2, reefAt.Z) * CFrame.Angles(0, 0.9, 0) * CFrame.Angles(0.22, 0, 0.3),
			24,
			dice
		)
		for index = 1, FLEET.Ships - 1 do
			local angle = index * 1.3 + dice.Range(-0.2, 0.2)
			local out = dice.Range(17, 30)
			local at = Field.At(reefAt.X + math.cos(angle) * out, reefAt.Z + math.sin(angle) * out)
			local long = dice.Range(12, 16)
			-- Aground: the keel in the sand, the deck awash or dry
			local keel = math.max(at.Y, SURFACE - long * 0.2) - 0.4
			ShallowsWreck.Ship(
				fleet,
				CFrame.new(at.X, keel, at.Z)
					* CFrame.Angles(0, dice.Range(0, 6), 0)
					* CFrame.Angles(dice.Range(-0.2, 0.2), 0, dice.Range(-0.6, 0.6)),
				long,
				dice
			)
		end
	end

	-- The rod stands on the beach and its float lies out in the water
	local seat = seek(ROD.X, ROD.Z, 22, SURFACE + 2, SURFACE + 14)
	if seat then
		local lowest, out = math.huge, Vector3.xAxis
		for step = 0, 11 do
			local way = Vector3.new(math.cos(step * math.pi / 6), 0, math.sin(step * math.pi / 6))
			local height = Land.HeightAt(seat.X + way.X * 80, seat.Z + way.Z * 80)
			if height < lowest then
				lowest, out = height, way
			end
		end
		local float = seat + out * 80
		ShallowsWreck.GiantRod(folder, seat, out, Vector3.new(float.X, math.max(SURFACE, lowest), float.Z), dice)
		keep(seat.X, seat.Z, 24)
	end

	-- Palms in twos and threes, leaning out to the nearest water
	local palms = Kit.Folder(folder, "Palms")
	Field.Scatter("Shallows", dice, { Apart = 118, Radius = 8, Slope = 0.4, Most = 16 }, function(at: Vector3)
		for index = 1, if dice.Range(0, 1) < 0.45 then 2 else 1 do
			local angle = dice.Range(0, math.pi * 2)
			local out = if index == 1 then 0 else dice.Range(9, 16)
			local foot = Field.At(at.X + math.cos(angle) * out, at.Z + math.sin(angle) * out)
			if foot.Y < SURFACE + 1.5 or not isOpen(foot.X, foot.Z, 5) then
				continue
			end
			local lowest, lean = math.huge, Vector3.xAxis
			for step = 0, 7 do
				local way = Vector3.new(math.cos(step * math.pi / 4), 0, math.sin(step * math.pi / 4))
				local height = Land.HeightAt(foot.X + way.X * 40, foot.Z + way.Z * 40)
				if height < lowest then
					lowest, lean = height, way
				end
			end
			lean = (lean + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 0.45).Unit
			ShallowsReef.Palm(palms, foot, if index == 1 then dice.Range(28, 40) else dice.Range(18, 28), lean, dice)
		end
	end)

	-- Between the big things, first where the lagoon was empty, then here and there farther out
	local shore = Kit.Folder(folder, "Shore")
	local function settle(spots: { { number } }, radius: number, from: number, to: number, build: (at: Vector3) -> ())
		for _, spot in spots do
			local at = seek(spot[1], spot[2], radius, from, to)
			if at then
				build(at)
				keep(at.X, at.Z, radius + 4)
			end
		end
	end
	local function scatter(
		apart: number,
		radius: number,
		from: number,
		to: number,
		most: number,
		build: (at: Vector3) -> ()
	)
		local rules: any =
			{ Apart = apart, Radius = radius, Slope = 0.5, InWater = true, From = from, To = to, Most = most }
		Field.Scatter("Shallows", dice, rules, function(at: Vector3)
			if isOpen(at.X, at.Z, radius) then
				build(at)
				keep(at.X, at.Z, radius + 4)
			end
		end)
	end
	local family, moorings, grove = 0, 0, 0
	local function coral(at: Vector3)
		family += 1
		ShallowsShore.CoralFamily(shore, at, SURFACE, family, dice)
	end
	local function sandbar(at: Vector3)
		ShallowsShore.Sandbar(shore, at, SURFACE, dice)
	end
	local function lilies(at: Vector3)
		ShallowsShore.Lilies(shore, at, SURFACE, dice)
	end
	local function mooring(at: Vector3)
		moorings += 1
		ShallowsShore.Mooring(shore, at, SURFACE, 1 + moorings % 2, dice)
	end
	local function bed(at: Vector3)
		ShallowsShore.SeagrassBed(shore, at, SURFACE, dice)
	end
	local function green(at: Vector3)
		grove += 1
		ShallowsShore.Undergrowth(shore, at, dice)
		if grove % 2 == 1 then
			local angle = dice.Range(0, math.pi * 2)
			local lean = Vector3.new(math.cos(angle), 0, math.sin(angle))
			ShallowsReef.Palm(palms, Field.At(at.X + lean.X * 7, at.Z + lean.Z * 7), dice.Range(24, 34), lean, dice)
		end
	end
	settle(SHORE.Corals, 22, SURFACE - 12, SURFACE - 2, coral)
	settle(SHORE.Sandbars, 20, SURFACE - 4, SURFACE - 0.8, sandbar)
	settle(SHORE.Lilies, 12, SURFACE - 8, SURFACE - 1.2, lilies)
	settle(SHORE.Moorings, 16, SURFACE - 16, SURFACE - 5, mooring)
	settle(SHORE.Beds, 18, SURFACE - 14, SURFACE - 3.5, bed)
	settle(SHORE.Green, 13, SURFACE + 5, SURFACE + 60, green)
	scatter(150, 22, SURFACE - 11, SURFACE - 3, 5, coral)
	scatter(160, 12, SURFACE - 7, SURFACE - 1.5, 6, lilies)
	scatter(210, 16, SURFACE - 15, SURFACE - 6, 4, mooring)
	scatter(140, 18, SURFACE - 13, SURFACE - 4, 6, bed)
	Field.Scatter(
		"Shallows",
		dice,
		{ Apart = 105, Radius = 14, Slope = 0.4, From = SURFACE + 5, Most = 5 },
		function(at: Vector3)
			if isOpen(at.X, at.Z, 14) then
				green(at)
				keep(at.X, at.Z, 14)
			end
		end
	)

	-- Reefs: a tall coral, others at its feet, grass around them
	local reefs = Kit.Folder(folder, "Reefs")
	local reef = 0
	Field.Scatter(
		"Shallows",
		dice,
		{ Apart = 98, Radius = 10, Slope = 0.8, InWater = true, From = -21, To = -7, Most = 14 },
		function(at: Vector3)
			if not isOpen(at.X, at.Z, 8) then
				return
			end
			reef += 1
			local deep = SURFACE - at.Y
			local turn = dice.Range(0, math.pi * 2)
			for index = 0, 2 + reef % 2 do
				local angle, out = turn + index * 2.2, if index == 0 then 0 else dice.Range(7, 17)
				local foot = Field.At(at.X + math.cos(angle) * out, at.Z + math.sin(angle) * out)
				if foot.Y > SURFACE - 1 or not isOpen(foot.X, foot.Z, 3) then
					continue
				end
				-- The first one breaks the surface
				local size = if index == 0 then deep + dice.Range(4, 13) else dice.Range(6, 9) + deep * 0.35
				ShallowsReef.Coral(reefs, foot, size, (reef * 2 + index * 5) % 6 + 1, dice)
			end
			if reef % 3 == 0 then
				local foot = Field.At(at.X - math.cos(turn) * 13, at.Z - math.sin(turn) * 13)
				ShallowsReef.SeaGrass(reefs, foot, math.max(6, deep * 0.9), dice)
			end
		end
	)

	-- Coral gardens where the water is knee-deep: round heads just out of it
	local gardens = Kit.Folder(folder, "Gardens")
	Field.Scatter(
		"Shallows",
		dice,
		{ Apart = 84, Radius = 12, Slope = 0.5, InWater = true, From = -15, To = -8.5, Most = 10 },
		function(at: Vector3)
			if isOpen(at.X, at.Z, 12) then
				ShallowsWreck.Garden(gardens, at, SURFACE, dice)
				keep(at.X, at.Z, 12)
			end
		end
	)

	-- Pools the tide left on the sand
	local pools = Kit.Folder(folder, "TidePools")
	Field.Scatter("Shallows", dice, { Apart = 96, Radius = 9, Slope = 0.3, To = 5, Most = 7 }, function(at: Vector3)
		if isOpen(at.X, at.Z, 9) then
			ShallowsWreck.TidePool(pools, Field.Frame(at.X, at.Z, 0), dice.Range(6, 9), dice)
			keep(at.X, at.Z, 9)
		end
	end)

	-- What the last tide left
	local beach, shell = Kit.Folder(folder, "Beach"), 0
	Field.Scatter("Shallows", dice, { Apart = 74, Radius = 5, Slope = 0.3, To = 3, Most = 13 }, function(at: Vector3)
		if not isOpen(at.X, at.Z, 5) then
			return
		end
		shell += 1
		local frame = Field.Frame(at.X, at.Z, dice.Range(0, 6))
		if shell % 5 < 3 then
			ShallowsReef.Starfish(beach, frame, dice.Range(2.5, 5), dice)
		else
			ShallowsReef.Shell(beach, frame, dice.Range(8, 17), dice)
		end
	end)
end

Shallows.Discoveries = {
	Lighthouse = function(folder: Folder, base: CFrame, _dice: Kit.Dice, lights: OddPlaces.Lights)
		OddPlaces.Lighthouse(folder, base, lights)
		Kit.Grow(folder, base.Position, 1.5)
	end,
	ShellThrone = function(folder: Folder, base: CFrame, _dice: Kit.Dice)
		ShallowsFolk.ShellThrone(folder, base)
	end,
}

return table.freeze(Shallows)
