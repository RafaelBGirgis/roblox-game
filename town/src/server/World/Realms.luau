--!strict
-- The seven little kingdoms (Config/RealmConfig): each a ring wall round a yard, an open gate at a road, and houses of its own
-- kind. Models of art/world/realm.py (set WorldRealm); what is solid are plain boxes. A plan counts from the yard's middle: +X to
-- the right of somebody who looks out of the gate, -Z to the gate, which stands 44 out. The square in the middle (24 wide) and
-- the way to the gate (14 wide) stay free for wagons.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local RealmConfig = require(ReplicatedStorage.Shared.Config.RealmConfig)

local SET, NATURE, HOME = "WorldRealm", "WorldNature", "WorldHome"

local WALL_LONG, SHORT_LONG = 46, 18 -- of the models
local GATE_HALF = 16 -- where the gate's towers end and the wall goes on
local WAY_HALF = 8.3 -- what stays open in the gate
-- A golem of scale s is 5.2 s tall and 2 s wide, and steps over what is lower than his hips, 2 s. Walls this high hold everyone
-- up to 36 studs tall, who is 14 wide and fits through the gate (16.6); whoever is bigger steps over them, so nobody is shut in.
local WALL_TOP = 14
local SOLID_HOUSE = 8
local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- ships with Roblox

type Roof = "Tile" | "Thatch" | "Snow"
-- x, z and what it looks at (the middle when not said)
type Spot = { X: number, Z: number, To: { number }?, Size: number? }
type Plan = {
	Corners: { { number } }, -- from the right side of the gate round to its left side
	Towers: { number }, -- which corners have one
	Capped: { number }, -- which of these have a roof
	TowerSize: Vector3?,
	Timber: { number }?, -- which sides are of trunks; the rest is stone
	TimberGate: boolean?,
	GateRoofs: boolean?,
	Moat: boolean?,
	Stone: Color3?, -- multiplied into the stone's colours
	Wood: Color3?,
	Roof: Roof,
	RoofColor: Color3?,
	Banners: { { number } }, -- x, height of the foot, z, size
	Houses: { Spot },
	LongHouses: { Spot },
	ClayHouses: { Spot },
	Hall: Spot?,
	Keep: { X: number, Z: number, High: number }?,
	Well: { number },
	Stalls: { Spot },
	Cloth: Color3, -- of the stalls
	Extra: ((folder: Folder, base: CFrame) -> ())?,
}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function at(base: CFrame, spot: Spot): CFrame
	local to = spot.To or { 0, 0 }
	local from = Vector3.new(spot.X, 0, spot.Z)
	return base * CFrame.lookAt(from, Vector3.new(to[1], 0, to[2]))
end

local PLANS: { [string]: Plan } = {
	-- Farm lords: a broad ring, red roofs, wheat under the wall
	Harrowmead = {
		Corners = { { 27, -44 }, { 50, 2 }, { 29, 43 }, { -29, 43 }, { -50, 2 }, { -27, -44 } },
		Towers = { 1, 2, 3, 4, 5, 6 },
		Capped = { 3, 4 },
		GateRoofs = true,
		Roof = "Tile",
		RoofColor = rgb(200, 98, 74),
		Banners = { { 9.4, 7, -49.2, 1 }, { -9.4, 7, -49.2, 1 }, { -9, 24, 26, 1.25 } },
		Houses = { { X = 33, Z = -13 }, { X = 35, Z = 10 }, { X = -36, Z = 8 } },
		LongHouses = { { X = -29, Z = -19 }, { X = 22, Z = 29, To = { 6, 8 } } },
		ClayHouses = {},
		Keep = { X = -4, Z = 30, High = 1 },
		Well = { 14, 9 },
		Stalls = { { X = 15.5, Z = -12 }, { X = -16.5, Z = 1 } },
		Cloth = rgb(222, 110, 84),
		Extra = function(folder: Folder, base: CFrame)
			Models.Place(folder, HOME, "WheatField", base * CFrame.new(-31, 0.1, 29), Vector3.new(0.72, 0.85, 1.1))
			Models.Place(folder, HOME, "Cart", base * CFrame.new(-17, 0.2, 13) * CFrame.Angles(0, 0.7, 0), 0.8)
		end,
	},
	-- Fen people: a round palisade in a ring of still water, reed roofs
	Sallowmere = {
		Corners = {
			{ 26, -43 },
			{ 45, -12 },
			{ 42, 20 },
			{ 17, 43 },
			{ -17, 43 },
			{ -42, 20 },
			{ -45, -12 },
			{ -26, -43 },
		},
		Towers = { 3, 6 },
		Capped = { 3, 6 },
		Timber = { 1, 2, 3, 4, 5, 6, 7 },
		TimberGate = true,
		GateRoofs = true,
		Moat = true,
		Wood = rgb(222, 224, 204),
		Roof = "Thatch",
		RoofColor = rgb(186, 170, 112),
		Banners = { { 12.4, 8.5, -49, 1 }, { -12.4, 8.5, -49, 1 } },
		Houses = { { X = 28, Z = -10 }, { X = 30, Z = 10 }, { X = -30, Z = 4 }, { X = -26, Z = -17 } },
		LongHouses = {},
		ClayHouses = {},
		Hall = { X = 0, Z = 28, Size = 0.9 },
		Well = { -15, 10 },
		Stalls = { { X = 15, Z = -9 } },
		Cloth = rgb(92, 158, 150),
	},
	-- The high hold: narrow in front, broad behind, all of it for the great keep
	Hoarhold = {
		Corners = { { 25, -44 }, { 37, -4 }, { 37, 38 }, { 0, 48 }, { -37, 38 }, { -37, -4 }, { -25, -44 } },
		Towers = { 1, 2, 3, 4, 5, 6, 7 },
		Capped = { 2, 3, 5, 6 },
		GateRoofs = true,
		Stone = rgb(198, 212, 236),
		Roof = "Snow",
		Banners = { { 9.4, 7, -49.2, 1 }, { -9.4, 7, -49.2, 1 } },
		Houses = { { X = 24, Z = 6 }, { X = -24, Z = 8 }, { X = -23, Z = -17 } },
		LongHouses = { { X = 23, Z = 26, To = { 8, 10 } } },
		ClayHouses = {},
		Keep = { X = -2, Z = 27, High = 1.06 },
		Well = { 13, 11 },
		Stalls = { { X = 17, Z = -14 } },
		Cloth = rgb(108, 138, 192),
	},
	-- Shepherds: a low long wall, the longest hall of the land, and a watchtower that looks over the hill to the roads
	Larkmoor = {
		Corners = {
			{ 28, -43 },
			{ 49, -16 },
			{ 49, 16 },
			{ 26, 42 },
			{ -26, 42 },
			{ -49, 16 },
			{ -49, -16 },
			{ -28, -43 },
		},
		Towers = { 3, 6 },
		Capped = { 3, 6 },
		TowerSize = Vector3.new(1, 0.82, 1),
		Stone = rgb(255, 250, 232),
		Roof = "Thatch",
		RoofColor = rgb(236, 204, 124),
		GateRoofs = true,
		Banners = { { 9.4, 7, -49.2, 1 }, { -9.4, 7, -49.2, 1 }, { 10, 0, 13.5, 1.3 } },
		Houses = { { X = 34, Z = -6 }, { X = -33, Z = -17 } },
		LongHouses = { { X = -36, Z = 6 } },
		ClayHouses = {},
		Hall = { X = 3, Z = 29, To = { 40, 29 }, Size = 1.25 },
		Well = { -14, 10 },
		Stalls = { { X = 16, Z = -11 }, { X = -16.5, Z = -5 } },
		Cloth = rgb(240, 226, 176),
		Extra = function(folder: Folder, base: CFrame)
			local tall = Vector3.new(1.2, 1.8, 1.2)
			local foot = base * CFrame.new(-31, 0, 28)
			Models.Place(
				folder,
				SET,
				"Tower",
				foot,
				tall,
				{ Name = "WatchTower", Tint = rgb(255, 250, 232), Shadow = true }
			)
			Models.Place(
				folder,
				SET,
				"BannerLarkmoor",
				foot * CFrame.new(0, 20.4 * tall.Y, 0),
				1.6,
				{ Name = "Banner", Shadow = true }
			)
			Kit.Box(
				folder,
				foot * CFrame.new(0, 17, 0),
				Vector3.new(10.5, 36, 10.5),
				rgb(255, 255, 255),
				{ Name = "Solid", Transparency = 1, Collide = true }
			)
			-- The shearing pen
			local pen = base * CFrame.new(33, 0, 14)
			for side = 0, 3 do
				local frame = pen * CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.new(-6.5, 0, 6.5)
				Models.Place(folder, HOME, "Fence", frame, Vector3.one, { Name = "Pen" })
			end
		end,
	},
	-- Forest people: trunks for a wall, and the great trees they left standing are its corner towers
	Thornhallow = {
		Corners = { { 28, -43 }, { 47, -4 }, { 30, 38 }, { -8, 47 }, { -43, 24 }, { -46, -14 }, { -28, -43 } },
		Towers = {},
		Capped = {},
		Timber = { 1, 2, 3, 4, 5, 6 },
		TimberGate = true,
		GateRoofs = true,
		Wood = rgb(232, 214, 196),
		Roof = "Tile",
		RoofColor = rgb(124, 100, 84),
		Banners = { { 12.4, 8.5, -49, 1 }, { -12.4, 8.5, -49, 1 } },
		Houses = { { X = 31, Z = 13 }, { X = -31, Z = -8 }, { X = -27, Z = 13 } },
		LongHouses = { { X = 30, Z = -13 } },
		ClayHouses = {},
		Hall = { X = 2, Z = 29, Size = 0.95 },
		Well = { -14, 13 },
		Stalls = { { X = 15, Z = 10 }, { X = -16.5, Z = -12 } },
		Cloth = rgb(212, 156, 82),
		Extra = function(folder: Folder, base: CFrame)
			for index, tree in
				{
					{ 51, 2, 0.4 },
					{ 32, 42, 0.5 },
					{ -9, 52, 0.42 },
					{ -48, 24, 0.48 },
				}
			do
				local frame = base * CFrame.new(tree[1], -1, tree[2]) * CFrame.Angles(0, index * 1.7, 0)
				Models.Place(folder, NATURE, "Giant", frame, tree[3], { Name = "GreatTree", Shadow = true })
			end
		end,
	},
	-- Potters: four square walls of the red land's sandstone, flat roofs in steps, one dome over all
	Rustgate = {
		Corners = { { 32, -42 }, { 37, 37 }, { -37, 37 }, { -32, -42 } },
		Towers = { 1, 2, 3, 4 },
		Capped = {},
		TowerSize = Vector3.new(1.2, 1, 1.2),
		Stone = rgb(255, 184, 158),
		Roof = "Tile",
		Banners = { { 9.4, 7, -49.2, 1 }, { -9.4, 7, -49.2, 1 } },
		Houses = {},
		LongHouses = {},
		ClayHouses = {
			{ X = 27, Z = -21 },
			{ X = 27, Z = -3, Size = 1.15 },
			{ X = 27, Z = 16 },
			{ X = -27, Z = -22, Size = 1.1 },
			{ X = -28, Z = -3 },
			{ X = -27, Z = 16, Size = 1.2 },
			{ X = -22, Z = 31, To = { -22, 0 } },
			{ X = 21, Z = 31, To = { 21, 0 }, Size = 0.95 },
		},
		Keep = { X = 0, Z = 27, High = 0.9 },
		Well = { 13, 11 },
		Stalls = { { X = 15.5, Z = -12 }, { X = -15.5, Z = -9 }, { X = -15.5, Z = 6 } },
		Cloth = rgb(214, 112, 70),
		Extra = function(folder: Folder, base: CFrame)
			local dome: Models.Options = { Tint = rgb(196, 88, 54), Name = "Dome", Shadow = true }
			Models.Place(folder, SET, "Dome", base * CFrame.new(0, 24.4 * 0.9, 27), Vector3.new(0.98, 1.1, 0.98), dome)
			for _, x in { -13, 13 } do
				Models.Place(folder, SET, "Dome", base * CFrame.new(x, 21.4, -44), 0.5, dome)
			end
		end,
	},
	-- A harbour town: grey driftwood on the side of the sea, boats drawn up in the yard, a fire on the tower at night
	Saltmere = {
		Corners = { { 28, -43 }, { 49, -8 }, { 36, 36 }, { 0, 46 }, { -36, 36 }, { -49, -8 }, { -28, -43 } },
		Towers = { 1, 2, 6, 7 },
		Capped = { 2, 6 },
		Timber = { 2, 3, 4, 5 },
		Stone = rgb(255, 248, 236),
		Wood = rgb(196, 214, 240),
		Roof = "Tile",
		RoofColor = rgb(98, 146, 152),
		Banners = { { 9.4, 7, -49.2, 1 }, { -9.4, 7, -49.2, 1 } },
		Houses = { { X = 32, Z = -9 }, { X = 32, Z = 10 }, { X = -33, Z = -10 } },
		LongHouses = { { X = -30, Z = 10 } },
		ClayHouses = {},
		Well = { -14, 11 },
		Stalls = { { X = 15.5, Z = -13 }, { X = -16.5, Z = -3 } },
		Cloth = rgb(104, 178, 186),
		Extra = function(folder: Folder, base: CFrame)
			local tall = Vector3.new(1.45, 1.42, 1.45)
			local foot = base * CFrame.new(4, 0, 29)
			Models.Place(folder, SET, "Tower", foot, tall, { Name = "BeaconTower", Shadow = true })
			Models.Place(folder, SET, "Beacon", foot * CFrame.new(0, 20.4 * tall.Y, 0), 1.35, { Shadow = true })
			Kit.Box(
				folder,
				foot * CFrame.new(0, 14, 0),
				Vector3.new(12, 28, 12),
				rgb(255, 255, 255),
				{ Name = "Solid", Transparency = 1, Collide = true }
			)
			for index, boat in { { 20, 24 }, { -12, 27 }, { -21, 25 } } do
				local frame = base
					* CFrame.new(boat[1], 1.4, boat[2])
					* CFrame.Angles(0, index * 0.5 - 0.8, 0)
					* CFrame.Angles(0, 0, if index == 2 then -0.16 else 0.14)
				Models.Place(folder, HOME, "Boat", frame, 1.35, { Shadow = true })
			end
		end,
	},
}

local FOLK = {
	{ X = 9.5, Z = -17, To = { 14, -14 } },
	{ X = -13, Z = 1.5, To = { -17, -1 } },
	{ X = 13.5, Z = 1, To = { 0, 4 } },
} :: { Spot }

local Realms = {}

local function solid(folder: Folder, frame: CFrame, size: Vector3)
	Kit.Box(
		folder,
		frame * CFrame.new(0, size.Y / 2 - 1, 0),
		size,
		Color3.new(1, 1, 1),
		{ Name = "Solid", Transparency = 1, Collide = true }
	)
end

local function smoke(part: BasePart, foot: CFrame, place: Vector3)
	local mouth = Instance.new("Attachment")
	mouth.Name = "Smoke"
	mouth.CFrame = part.CFrame:ToObjectSpace(CFrame.new(foot * place))
	mouth.Parent = part
	local puffs = Instance.new("ParticleEmitter")
	puffs.Texture = SMOKE
	puffs.Rate = 1.6
	puffs.Lifetime = NumberRange.new(5, 7)
	puffs.Speed = NumberRange.new(1.6, 2.4)
	puffs.SpreadAngle = Vector2.new(9, 9)
	puffs.Size = NumberSequence.new(1.2, 5)
	puffs.Transparency = NumberSequence.new(0.55, 1)
	puffs.Color = ColorSequence.new(rgb(232, 228, 220), rgb(232, 228, 220))
	puffs.LightInfluence = 1
	puffs.Parent = mouth
end

-- The wall from one corner to the next, its outside away from the yard
local function side(folder: Folder, plan: Plan, base: CFrame, index: number)
	local a, b = plan.Corners[index], plan.Corners[index + 1]
	local from, to = Vector3.new(a[1], 0, a[2]), Vector3.new(b[1], 0, b[2])
	local middle, long = (from + to) / 2, (to - from).Magnitude
	local way = (to - from) / long
	local out = Vector3.new(way.Z, 0, -way.X)
	if out:Dot(middle) < 0 then
		out = -out
	end
	local frame = base * CFrame.lookAt(middle, middle + out)
	local timber = plan.Timber ~= nil and table.find(plan.Timber, index) ~= nil
	local high = if plan.TowerSize then plan.TowerSize.Y else 1
	-- A second one where it would be drawn out too far
	local pieces = if long > 66 then 2 else 1
	for piece = 1, pieces do
		local off = (piece - (pieces + 1) / 2) * long / pieces
		local scale = Vector3.new((long / pieces + (if timber then 1 else 2)) / WALL_LONG, high, 1)
		Models.Place(
			folder,
			SET,
			if timber then "Palisade" else "Wall",
			frame * CFrame.new(off, 0, 0),
			scale,
			{ Tint = if timber then plan.Wood else plan.Stone, Shadow = true }
		)
	end
	solid(folder, frame, Vector3.new(long + 2, WALL_TOP + 1, 3.6))
	if plan.Moat then
		Models.Place(folder, SET, "Moat", frame * CFrame.new(0, 0, -6.6), Vector3.new((long + 14) / WALL_LONG, 1, 1))
	end
end

local function cap(folder: Folder, plan: Plan, frame: CFrame, size: number)
	Models.Place(
		folder,
		SET,
		`Cone{plan.Roof}`,
		frame,
		size,
		{ Tint = plan.RoofColor, Name = "TowerRoof", Shadow = true }
	)
end

local function gate(folder: Folder, plan: Plan, base: CFrame)
	local frame = base * CFrame.new(0, 0, -44)
	local timber = plan.TimberGate == true
	Models.Place(
		folder,
		SET,
		if timber then "TimberGate" else "Gatehouse",
		frame,
		1,
		{ Tint = if timber then plan.Wood else plan.Stone, Name = "Gatehouse", Shadow = true }
	)
	local last = plan.Corners[#plan.Corners]
	for hand, corner in { [1] = plan.Corners[1], [-1] = last } do
		local reach = math.abs(corner[1])
		local long = reach - GATE_HALF + 1.5
		Models.Place(
			folder,
			SET,
			if timber then "PalisadeShort" else "WallShort",
			base * CFrame.new(hand * (GATE_HALF + reach) / 2, 0, corner[2] / 2 - 22),
			Vector3.new(long / SHORT_LONG, if plan.TowerSize then plan.TowerSize.Y else 1, 1),
			{ Tint = if timber then plan.Wood else plan.Stone, Shadow = true }
		)
		-- One box from the way in to the corner
		solid(
			folder,
			frame * CFrame.new(hand * (WAY_HALF + reach) / 2, 0, 0),
			Vector3.new(reach - WAY_HALF, WALL_TOP + 1, 6)
		)
		if plan.GateRoofs then
			cap(
				folder,
				plan,
				frame * CFrame.new(hand * (if timber then 12.4 else 13), if timber then 19.2 else 23.4, 0),
				1
			)
		end
	end
end

local function roof(folder: Folder, plan: Plan, frame: CFrame, size: Vector3)
	Models.Place(
		folder,
		SET,
		`Roof{plan.Roof}`,
		frame,
		size,
		{ Tint = plan.RoofColor, Name = "HouseRoof", Shadow = true }
	)
end

local function build(folder: Folder, name: string, plan: Plan, base: CFrame)
	local smokes = 0
	local function fire(part: BasePart, foot: CFrame, place: Vector3)
		if smokes < 2 then
			smokes += 1
			smoke(part, foot, place)
		end
	end

	for index = 1, #plan.Corners - 1 do
		side(folder, plan, base, index)
	end
	local towerSize = plan.TowerSize or Vector3.one
	for _, index in plan.Towers do
		local corner = plan.Corners[index]
		-- It looks outward
		local frame = base
			* CFrame.lookAt(Vector3.new(corner[1], 0, corner[2]), Vector3.new(corner[1], 0, corner[2]) * 2)
		local timber = plan.TimberGate == true
		Models.Place(
			folder,
			SET,
			if timber then "TimberTower" else "Tower",
			frame,
			towerSize,
			{ Tint = if timber then plan.Wood else plan.Stone, Shadow = true }
		)
		if table.find(plan.Capped, index) then
			cap(folder, plan, frame * CFrame.new(0, (if timber then 19.2 else 22.3) * towerSize.Y, 0), 1)
		end
		solid(folder, frame, Vector3.new(9 * towerSize.X, WALL_TOP + 1, 9 * towerSize.Z))
	end
	gate(folder, plan, base)
	Models.Place(folder, SET, "Square", base, Vector3.new(1, 1, 1), { Name = "Square" })

	if plan.Keep then
		local keep = plan.Keep
		local frame = base * CFrame.new(keep.X, 0, keep.Z)
		local size = Vector3.new(1, keep.High, 1)
		local part = Models.Place(folder, SET, "Keep", frame, size, { Tint = plan.Stone, Shadow = true })
		solid(folder, frame, Vector3.new(17, 26 * keep.High, 17))
		if name ~= "Rustgate" then
			roof(folder, plan, frame * CFrame.new(0, 24.8 * keep.High, 0), Vector3.new(1.18, 1.25, 1.02))
			cap(folder, plan, frame * CFrame.new(6.6, 32 * keep.High, 6.6), 0.78)
		end
		part.Name = "Keep"
	end
	if plan.Hall then
		local size = plan.Hall.Size or 1
		local frame = at(base, plan.Hall)
		local part = Models.Place(folder, SET, "Hall", frame, size, { Shadow = true })
		roof(folder, plan, frame * CFrame.new(0, 8 * size, 0), Vector3.new(1.35, 1.4, 2.33) * size)
		solid(folder, frame, Vector3.new(13.6 * size, SOLID_HOUSE + 4, 28.6 * size))
		fire(part, frame, Vector3.new(2.6, 19, 8) * size)
	end
	for _, spot in plan.Houses do
		local frame = at(base, spot)
		local size = spot.Size or 1.2
		local part = Models.Place(folder, SET, "House", frame, size, { Shadow = true })
		roof(folder, plan, frame * CFrame.new(0, 5 * size, 0), Vector3.new(0.8, 0.8, 0.83) * size)
		solid(folder, frame, Vector3.new(8.6, SOLID_HOUSE, 10.6) * size)
		fire(part, frame, Vector3.new(1.9, 11.8, 2.6) * size)
	end
	for _, spot in plan.LongHouses do
		local size = spot.Size or 1.12
		-- Its door is in the long side
		local frame = at(base, spot) * CFrame.Angles(0, math.pi / 2, 0)
		local part = Models.Place(folder, SET, "HouseLong", frame, size, { Name = "House", Shadow = true })
		roof(folder, plan, frame * CFrame.new(0, 6 * size, 0), Vector3.new(0.9, 0.95, 1.3) * size)
		solid(folder, frame, Vector3.new(9.8, SOLID_HOUSE, 16.6) * size)
		fire(part, frame, Vector3.new(-1.6, 14.2, -4.6) * size)
	end
	for _, spot in plan.ClayHouses do
		local size = spot.Size or 1
		local frame = at(base, spot)
		local part = Models.Place(folder, SET, "ClayHouse", frame, size, { Name = "House", Shadow = true })
		solid(folder, frame, Vector3.new(11, SOLID_HOUSE, 11) * size)
		fire(part, frame, Vector3.new(-1.9, 12.4, 1.6) * size)
	end

	Models.Place(folder, SET, "Well", base * CFrame.new(plan.Well[1], 0, plan.Well[2]), 1.1, { Shadow = true })
	for _, spot in plan.Stalls do
		Models.Place(folder, SET, "Stall", at(base, spot), 1.1, { Tint = plan.Cloth, Shadow = true })
	end
	for _, row in plan.Banners do
		local frame = base * CFrame.new(row[1], row[2], row[3])
		Models.Place(folder, SET, `Banner{name}`, frame, row[4], { Name = "Banner", Shadow = true })
	end
	for index, spot in FOLK do
		Models.Place(
			folder,
			SET,
			if index % 2 == 1 then "TownsMan" else "TownsWoman",
			at(base, spot) + Vector3.yAxis * 0.4
		)
	end
	if plan.Extra then
		plan.Extra(folder, base)
	end
end

-- The frame of a kingdom's yard: on the ground in the middle, looking out of the gate
function Realms.Base(realm: RealmConfig.Realm): CFrame
	local middle = Vector3.new(realm.X, realm.Y, realm.Z)
	return CFrame.lookAt(middle, Vector3.new(realm.Gate[1], realm.Y, realm.Gate[2]))
end

function Realms.Build(folder: Folder)
	for id, realm in RealmConfig.Realms do
		build(Kit.Folder(folder, id), id, PLANS[id], Realms.Base(realm))
	end
end

return table.freeze(Realms)
