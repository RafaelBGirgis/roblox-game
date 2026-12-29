--!strict
-- Opens a bridge between two bodies that stand close and still. A player has one bridge at a time, to the nearest
-- town; Old Moss is patient and holds one with everybody who comes, so nobody has to queue for him.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BodyConfig = require(ReplicatedStorage.Shared.Config.BodyConfig)
local Body = require(ReplicatedStorage.Shared.Body)
local RateLimiter = require(ReplicatedStorage.Shared.Util.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

local BASE_SCALE = 4 -- WorldConfig.BridgeDistance is for bodies of this size

type Host = { TownId: number, Position: Vector3, Scale: number, Still: number }
type Pair = { A: Host, B: Host, Distance: number }
type Bridge = { A: number, B: number }

local BridgeService = { Priority = 40 }

local services: { [string]: any } = {}
local bridges: { Bridge } = {}
local readyLimiter = RateLimiter.new(3, 10)

local function findHosts(): { [number]: Host }
	local hosts: { [number]: Host } = {}
	local function add(townId: number, model: Model?, still: number)
		local position: Vector3? = if model then services.BodyService:BodyPosition(model) else nil
		if model and position then
			hosts[townId] = { TownId = townId, Position = position, Scale = Body.Scale(model), Still = still }
		end
	end
	for _, player in Players:GetPlayers() do
		local model, still = services.BodyService:GetHost(player)
		add(player.UserId, model, still)
	end
	add(WorldConfig.OldMoss.TownId, services.NpcService:GetHost(), math.huge)
	return hosts
end

local function apart(a: Host, b: Host): number
	return Vector3.new(a.Position.X - b.Position.X, 0, a.Position.Z - b.Position.Z).Magnitude
end

local function reach(a: Host, b: Host): number
	return WorldConfig.BridgeDistance * (a.Scale + b.Scale) / 2 / BASE_SCALE
end

-- Shoulders at very different heights (one giant on a cliff) cannot be joined.
local function level(a: Host, b: Host): boolean
	return math.abs(a.Position.Y - b.Position.Y) < reach(a, b) * 0.6
end

local function isTaken(townId: number): boolean
	return townId > 0 and BridgeService:IsOpen(townId) or false
end

local function close(index: number)
	local bridge = table.remove(bridges, index)
	if bridge then
		Remotes.FireAllClients("Bridge", bridge.A, bridge.B, false)
	end
end

local function update()
	local hosts = findHosts()
	for index = #bridges, 1, -1 do
		local a, b = hosts[bridges[index].A], hosts[bridges[index].B]
		if a == nil or b == nil or apart(a, b) > reach(a, b) * BodyConfig.BridgeCloseRatio or not level(a, b) then
			close(index)
		end
	end

	local pairsFound: { Pair } = {}
	for idA, a in hosts do
		for idB, b in hosts do
			if
				idA < idB
				and a.Still >= WorldConfig.BridgeStillSeconds
				and b.Still >= WorldConfig.BridgeStillSeconds
				and not isTaken(idA)
				and not isTaken(idB)
			then
				local distance = apart(a, b)
				if distance <= reach(a, b) and level(a, b) then
					table.insert(pairsFound, { A = a, B = b, Distance = distance })
				end
			end
		end
	end
	table.sort(pairsFound, function(left: Pair, right: Pair): boolean
		return left.Distance < right.Distance
	end)
	for _, pair in pairsFound do
		-- An earlier, shorter pair may have used one of them
		if not isTaken(pair.A.TownId) and not isTaken(pair.B.TownId) then
			table.insert(bridges, { A = pair.A.TownId, B = pair.B.TownId })
			Remotes.FireAllClients("Bridge", pair.A.TownId, pair.B.TownId, true)
		end
	end
end

function BridgeService:IsOpen(townId: number): boolean
	return BridgeService:Partner(townId) ~= nil
end

-- The town at the other end. Old Moss may have several; this is the first.
function BridgeService:Partner(townId: number): number?
	for _, bridge in bridges do
		if bridge.A == townId then
			return bridge.B
		elseif bridge.B == townId then
			return bridge.A
		end
	end
	return nil
end

function BridgeService:Init(loaded: { [string]: any })
	services = loaded
end

function BridgeService:Start()
	-- TownService answers Ready too. Listening through Remotes.OnServerEvent twice would spend the player's calls
	-- twice, so this has a limiter of its own.
	Remotes.GetEvent("Ready").OnServerEvent:Connect(function(player: Player)
		if readyLimiter:Allow(player) then
			for _, bridge in bridges do
				Remotes.FireClient("Bridge", player, bridge.A, bridge.B, true)
			end
		end
	end)
	while true do
		task.wait(BodyConfig.BridgeTick)
		update()
	end
end

return BridgeService
