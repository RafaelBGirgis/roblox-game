--!strict
-- Owns every player's town: steps the simulation, carries out what the player asks for, and tells all clients.
-- Towns live as long as their player is here; nothing is saved in this version.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildingConfig = require(ReplicatedStorage.Shared.Config.BuildingConfig)
local DistrictConfig = require(ReplicatedStorage.Shared.Config.DistrictConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local TownSim = require(ReplicatedStorage.Shared.Sim.TownSim)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)

local MAX_ID = 1e9
local LONGEST_STEP = 2 -- after a server hiccup, never move a town further than this at once

local TownService = { Priority = 50 }

local services: { [string]: any } = {}
local towns: { [Player]: Types.TownState } = {}

local function addPlayer(player: Player)
	if towns[player] or player.Parent ~= Players then
		return
	end
	local state = TownSim.new(player.UserId, player.DisplayName)
	towns[player] = state
	services.BodyService:SetTier(player, state.Tier)
	Remotes.FireAllClients("TownState", state)
end

local function removePlayer(player: Player)
	local state = towns[player]
	if state then
		towns[player] = nil
		Remotes.FireAllClients("TownRemoved", state.TownId)
	end
end

local function stepTown(player: Player, state: Types.TownState, dt: number)
	local sensors: Types.Sensors = services.BodyService:Sample(player)
	sensors.Friend = services.BridgeService:IsOpen(state.TownId)
	local tier = state.Tier
	local events = TownSim.Step(state, sensors, dt)
	if state.Tier ~= tier then
		services.BodyService:SetTier(player, state.Tier)
	end
	if #events > 0 then
		-- State first, so that a client can look up the building an event is about.
		Remotes.FireAllClients("TownState", state)
		Remotes.FireAllClients("TownEvents", state.TownId, events)
	end
end

local function sendAll()
	for _, state in towns do
		Remotes.FireAllClients("TownState", state)
	end
	Remotes.FireAllClients("TownState", services.NpcService:GetState())
end

-- Tells everyone about a change the player made, or the player why it could not be.
local function answer(player: Player, state: Types.TownState, done: boolean, reason: string?)
	if done then
		Remotes.FireAllClients("TownState", state)
	else
		Remotes.FireClient("Notify", player, reason or "That didn't work.", "Bad")
	end
end

local function onReady(player: Player)
	for _, state in towns do
		Remotes.FireClient("TownState", player, state)
	end
	Remotes.FireClient("TownState", player, services.NpcService:GetState())
end

local function onBuild(player: Player, kind: unknown, district: unknown, plot: unknown)
	local state = towns[player]
	if
		state == nil
		or not Validate.Key(kind, BuildingConfig)
		or not Validate.Key(district, DistrictConfig :: any)
		or not Validate.Integer(plot, 1, #DistrictConfig[district :: Types.DistrictId].Plots)
	then
		return
	end
	answer(player, state, TownSim.Build(state, kind :: string, district :: Types.DistrictId, plot :: number))
end

local function onRepair(player: Player, buildingId: unknown)
	local state = towns[player]
	if state and Validate.Integer(buildingId, 1, MAX_ID) then
		answer(player, state, TownSim.Repair(state, buildingId :: number))
	end
end

local function onRemove(player: Player, buildingId: unknown)
	local state = towns[player]
	if state and Validate.Integer(buildingId, 1, MAX_ID) then
		answer(player, state, TownSim.Remove(state, buildingId :: number))
	end
end

function TownService:Init(loaded: { [string]: any })
	services = loaded
end

function TownService:Start()
	Remotes.OnServerEvent("Ready", onReady)
	Remotes.OnServerEvent("Build", onBuild)
	Remotes.OnServerEvent("Repair", onRepair)
	Remotes.OnServerEvent("Remove", onRemove)

	Players.PlayerAdded:Connect(addPlayer)
	Players.PlayerRemoving:Connect(removePlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(addPlayer, player)
	end

	local sinceSend = 0
	while true do
		local dt = math.min(task.wait(TownConfig.StepSeconds), LONGEST_STEP)
		for player, state in table.clone(towns) do
			-- One town's trouble must not stop time for the others.
			local ok, problem = pcall(stepTown, player, state, dt)
			if not ok then
				warn(`[TownService] {player.Name}'s town: {problem}`)
			end
		end
		sinceSend += dt
		if sinceSend >= TownConfig.SendSeconds then
			sinceSend = 0
			sendAll()
		end
	end
end

-- The town of a player (UserId) or giant, if there is one.
function TownService:GetState(townId: number): Types.TownState?
	for _, state in towns do
		if state.TownId == townId then
			return state
		end
	end
	return nil
end

return TownService
