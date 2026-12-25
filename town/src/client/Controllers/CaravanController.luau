--!strict
-- Caravans on the roads (TRADE.md): wagons drawn by oxen, walking between a golem and a little kingdom. Every machine draws them
-- by itself from what KingdomState says; the nearest first, and no more than TradeConfig.Look allows. They set out where the
-- golem stood, and find it on the way home wherever it went.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local KingdomTypes = require(Shared.KingdomTypes)
local Land = require(Shared.World.Land)
local Meshes = require(Shared.Meshes)
local Models = require(Shared.Models)
local TradeConfig = require(Shared.Config.TradeConfig)
local TradeRoute = require(Shared.World.TradeRoute)

local Settings = require(script.Parent.Parent:WaitForChild("Ui").Settings)

type Caravan = KingdomTypes.Caravan

local LOOK = TradeConfig.Look
local SET = "WorldTrade"
local PICK_EVERY = 0.5 -- seconds between two looks at who is near
local MOVE_EVERY = 1 / 30
local SCALE = LOOK.Scale
local WHEEL = 0.85 * SCALE -- radius
local HALF = 3 * SCALE -- from a wagon's middle to where its height is measured, ahead and behind

local CaravanController = { Priority = 94 }

-- What a wagon is made of: model, its foot from the wagon's (right, up, ahead), whether it rolls, or bobs as it walks
type Piece = {
	Name: string,
	At: Vector3,
	Rolls: boolean?,
	Walks: number?,
	Dyed: boolean?,
	Extra: boolean?,
	Floats: boolean?,
}
local PIECES: { Piece } = {
	{ Name = "Wagon", At = Vector3.zero },
	{ Name = "Cover", At = Vector3.zero },
	{ Name = "Wheels", At = Vector3.new(0, 0.85, -1.6), Rolls = true },
	{ Name = "Wheels", At = Vector3.new(0, 0.85, 1.6), Rolls = true },
	{ Name = "Ox", At = Vector3.new(-0.95, 0, -4.6), Walks = 0 },
	{ Name = "Ox", At = Vector3.new(0.95, 0, -4.6), Walks = 2 },
	{ Name = "Pole", At = Vector3.new(0, 1.4, 2.6) },
	{ Name = "Pennant", At = Vector3.new(0, 5.6, 2.6), Dyed = true },
	{ Name = "Drover", At = Vector3.new(2.2, 0, -6.4), Walks = 1 },
	{ Name = "Raft", At = Vector3.zero, Floats = true }, -- only where there is no bridge
	{ Name = "Guard", At = Vector3.new(1.6, 0, 3.9), Walks = 3, Extra = true },
}

type Part = { Part: BasePart, Offset: CFrame, Middle: CFrame, Piece: Piece }
type Wagon = { Folder: Folder, Parts: { Part } }
type Walk = {
	Town: number,
	Caravan: Caravan,
	Left: number, -- seconds until it is home, counted on from what the server said last
	Said: number,
	Way: TradeRoute.Route?,
	Home: boolean, -- on the way back
	Studs: number, -- from the kingdom's gate
	Goal: Vector3?, -- where the golem was when the way home was looked up
	Wagons: { Wagon },
	Far: number,
}

local controllers: { [string]: any } = {}
local folder = Instance.new("Folder")
local walks: { [string]: Walk } = {}

local function golemAt(town: number): Vector3?
	local body: Model? = controllers.TownStore.BodyOf(town)
	local at = if body then body:GetPivot().Position else nil
	return if at and Land.IsInside(at.X, at.Z) and at.Y > -200 then at else nil
end

local function newWagon(walk: Walk): Wagon
	local made = Instance.new("Folder")
	made.Name = walk.Caravan.Realm
	local parts: { Part } = {}
	local low = Settings.Level() == "Low"
	for _, piece in PIECES do
		if piece.Extra and low then
			continue
		end
		local data = Models.Data(SET, piece.Name)
		local part = Models.Place(made, SET, piece.Name, CFrame.new(0, -500, 0), SCALE, {
			Shadow = not low and (piece.Name == "Cover" or piece.Name == "Ox"),
			Tint = if piece.Dyed then TradeConfig.Markets[walk.Caravan.Realm].Color else nil,
		})
		table.insert(parts, {
			Part = part,
			Offset = CFrame.new(piece.At * SCALE),
			Middle = CFrame.new(data.At * SCALE),
			Piece = piece,
		})
	end
	made.Parent = folder
	return { Folder = made, Parts = parts }
end

local function clearWagons(walk: Walk)
	for _, wagon in walk.Wagons do
		wagon.Folder:Destroy()
	end
	table.clear(walk.Wagons)
end

-- Where the caravan is, by the clock alone. False while it unloads behind the walls, waits at home, or nobody knows its golem.
local function follow(walk: Walk, dt: number): boolean
	local caravan = walk.Caravan
	if caravan.Left <= 0 or caravan.Way <= 0 then
		return false
	end
	local gone = caravan.Way * 2 + TradeConfig.MarketSeconds - walk.Left
	if gone < caravan.Way then
		local way = walk.Way
		if way == nil or walk.Home then
			way = TradeRoute.Find(caravan.Realm, caravan.X, caravan.Z)
			walk.Way, walk.Home, walk.Goal = way, false, nil
		end
		walk.Studs = (way :: TradeRoute.Route).Length * (1 - gone / caravan.Way)
		return true
	elseif walk.Left > caravan.Way then
		walk.Way = nil
		return false
	end
	local golem = golemAt(walk.Town) or walk.Goal or Vector3.new(caravan.X, 0, caravan.Z)
	local goal, way = walk.Goal, walk.Way
	if way == nil or goal == nil or not walk.Home or (golem - goal).Magnitude > LOOK.Away then
		local first = way == nil or not walk.Home
		local new = TradeRoute.Find(caravan.Realm, golem.X, golem.Z)
		way = if first or way == nil then new else TradeRoute.Turn(way, walk.Studs, new)
		walk.Way, walk.Home, walk.Goal = way, true, golem
		if first then
			walk.Studs = (way :: TradeRoute.Route).Length * (1 - walk.Left / caravan.Way)
		end
	end
	local length = (way :: TradeRoute.Route).Length
	local pace = math.min((length - walk.Studs) / math.max(walk.Left, 0.5), TradeConfig.Speed * LOOK.Hurry)
	walk.Studs = math.clamp(walk.Studs + math.max(0, pace) * dt, 0, length)
	return true
end

local function groundAt(x: number, z: number): number
	return Land.WaterAt(x, z) or Land.StandAt(x, z)
end

local parts: { BasePart } = {}
local frames: { CFrame } = {}
local HIDDEN = CFrame.new(0, -500, 0)

local function place(walk: Walk, wagon: Wagon, index: number, clock: number)
	local way = walk.Way :: TradeRoute.Route
	local sign = if walk.Home then 1 else -1 -- the way it goes: away from the gate, or towards it
	local studs = walk.Studs - sign * (index - 1) * LOOK.Gap
	if studs < 0 or studs > way.Length then
		for _, one in wagon.Parts do
			table.insert(parts, one.Part)
			table.insert(frames, HIDDEN)
		end
		return
	end
	local x1, z1 = TradeRoute.At(way, studs + sign * HALF)
	local x0, z0 = TradeRoute.At(way, studs - sign * HALF)
	local front = Vector3.new(x1, groundAt(x1, z1), z1)
	local back = Vector3.new(x0, groundAt(x0, z0), z0)
	if (front - back).Magnitude < 0.5 then
		local _, _, dx, dz = TradeRoute.At(way, studs)
		front = back + Vector3.new(dx, 0, dz) * sign
	end
	local middle = (front + back) / 2
	local afloat = Land.WaterAt(middle.X, middle.Z) ~= nil
	local frame = CFrame.lookAt(middle, middle + (front - back))
	local roll = CFrame.Angles(-(walk.Studs * sign) / WHEEL, 0, 0)
	for _, one in wagon.Parts do
		if one.Piece.Floats and not afloat then
			table.insert(parts, one.Part)
			table.insert(frames, HIDDEN)
			continue
		end
		local at = frame * one.Offset
		local walkOn = one.Piece.Walks
		if one.Piece.Rolls then
			at *= roll
		elseif walkOn then
			local beat = clock * 5 + walkOn + index
			at *= CFrame.new(0, math.abs(math.sin(beat)) * 0.16, 0) * CFrame.Angles(0, 0, math.sin(beat) * 0.03)
		end
		table.insert(parts, one.Part)
		table.insert(frames, at * one.Middle)
	end
end

-- Who is on the road, and which of them are near enough to be drawn
local function pick()
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local eye = camera.CFrame.Position
	local seen: { [string]: boolean } = {}
	local near: { Walk } = {}
	local towns: { [number]: any } = controllers.TownStore.All()
	for town, state in towns do
		local trade: KingdomTypes.Trade? = state.Trade
		if trade == nil then
			continue
		end
		for _, caravan in trade.Caravans do
			local key = `{town}/{caravan.Id}`
			seen[key] = true
			local walk: Walk = walks[key]
				or {
					Town = town,
					Caravan = caravan,
					Left = caravan.Left,
					Said = caravan.Left,
					Way = nil,
					Home = false,
					Studs = 0,
					Goal = nil,
					Wagons = {},
					Far = math.huge,
				}
			walks[key] = walk
			if walk.Said ~= caravan.Left then
				if caravan.Left > walk.Said then
					walk.Way = nil -- it set out anew, from where the golem is now
				end
				walk.Said, walk.Left = caravan.Left, caravan.Left
			end
			walk.Caravan = caravan
			walk.Far = math.huge
			local way = walk.Way
			if way then
				local x, z = TradeRoute.At(way, walk.Studs)
				walk.Far = (Vector3.new(x, Land.StandAt(x, z), z) - eye).Magnitude
			end
			if walk.Far < LOOK.Within then
				table.insert(near, walk)
			end
		end
	end
	for key, walk in walks do
		if not seen[key] then
			clearWagons(walk)
			walks[key] = nil
		elseif walk.Far >= LOOK.Within and #walk.Wagons > 0 then
			clearWagons(walk)
		end
	end
	table.sort(near, function(a: Walk, b: Walk): boolean
		return a.Far < b.Far
	end)
	local most: { [string]: number } = LOOK.Most :: any
	local room = most[Settings.Level()]
	for _, walk in near do
		local wanted = math.min(walk.Caravan.Wagons, room)
		room -= wanted
		while #walk.Wagons > wanted do
			(table.remove(walk.Wagons) :: Wagon).Folder:Destroy()
		end
		while #walk.Wagons < wanted do
			table.insert(walk.Wagons, newWagon(walk))
		end
	end
end

local function move(dt: number)
	local clock = os.clock()
	table.clear(parts)
	table.clear(frames)
	for _, walk in walks do
		walk.Left = math.max(0, walk.Left - dt)
		local out = follow(walk, dt)
		if not out then
			walk.Way = nil
			clearWagons(walk)
		end
		for index, wagon in walk.Wagons do
			place(walk, wagon, index, clock)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function clear()
	for _, walk in walks do
		clearWagons(walk)
	end
end

function CaravanController:Init(loaded: { [string]: any })
	controllers = loaded
	folder.Name = "Caravans"
	folder.Parent = workspace
end

function CaravanController:Start()
	Meshes.When(SET, clear)
	Settings.Changed:Connect(function(name: string)
		if name == "Level" then
			clear()
		end
	end)
	local sincePick, sinceMove = math.huge, 0
	RunService.Heartbeat:Connect(function(dt: number)
		sincePick += dt
		sinceMove += dt
		if sinceMove >= MOVE_EVERY then
			move(sinceMove)
			sinceMove = 0
		end
		if sincePick >= PICK_EVERY then
			sincePick = 0
			pick()
		end
	end)
end

return CaravanController
