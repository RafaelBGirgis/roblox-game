--!strict
-- Owns every player's town: steps the simulation, carries out what the player asks for, and tells all clients.
-- A town starts when ProfileService has its save. If there is no getting at the save, the player has a town for this
-- visit only, and the saved one is never written to.
--
-- During a fight the town itself waits, unstepped, and clients see the copy that BeginBattle made. What is saved is
-- always the town itself. Spoils go to the town itself the moment they are won, so whoever hears first that a player
-- leaves or the server closes saves them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BattleConfig = require(ReplicatedStorage.Shared.Config.BattleConfig)
local BuildingConfig = require(ReplicatedStorage.Shared.Config.BuildingConfig)
local DistrictConfig = require(ReplicatedStorage.Shared.Config.DistrictConfig)
local SaveConfig = require(ReplicatedStorage.Shared.Config.SaveConfig)
local GolemConfig = require(ReplicatedStorage.Shared.Config.GolemConfig)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TownConfig = require(ReplicatedStorage.Shared.Config.TownConfig)
local TownSim = require(ReplicatedStorage.Shared.Sim.TownSim)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Util.Validate)

local MAX_ID = 1e9
local LONGEST_STEP = 2 -- after a server hiccup, never move a town further than this at once

local TownService = { Priority = 50 }

type SaveData = { Town: any, SavedAt: number } -- ProfileService's ProfileData
type Fight = {
	Town: Types.TownState,
	Copy: Types.TownState,
	Spoils: { [string]: number }, -- already given to Town
}

local services: { [string]: any } = {}
local towns: { [Player]: Types.TownState } = {}
local fights: { [Player]: Fight } = {}
local digs: { [Player]: { SentAt: number, ToldAt: number } } = {} -- when a painting player last heard from us
local kept: { [Player]: boolean } = {} -- the town belongs to the player's save and may be written to it

-- What clients see: the copy during a fight.
local function shownTown(player: Player): Types.TownState?
	local fight = fights[player]
	return if fight then fight.Copy else towns[player]
end

-- Dresses the body in the town's stone. The body's trouble must never keep a town from loading.
local function dress(player: Player, state: Types.TownState)
	local bodies = services.BodyService
	if bodies.SetGolem then
		local ok, problem = pcall(bodies.SetGolem, bodies, player, state.Golem)
		if not ok then
			warn(`[TownService] {player.Name}'s golem: {problem}`)
		end
	end
end

local function giveAll(state: Types.TownState, goods: { [string]: number })
	for resource, amount in goods do
		TownSim.Give(state, resource :: Types.ResourceId, amount)
	end
end

-- ProfileService calls this before every save.
local function putInSave(player: Player, data: SaveData)
	local state = towns[player]
	if state and kept[player] then
		data.Town = TownSim.Export(state)
		data.SavedAt = os.time()
	end
end

-- The town in a save, brought up to today. nil when it can't be read.
local function savedTown(player: Player, data: SaveData): Types.TownState?
	local ok, result = pcall(function(): Types.TownState?
		local state = TownSim.Import(data.Town, player.UserId, player.DisplayName)
		if state and data.SavedAt > 0 then
			TownSim.Away(state, os.time() - data.SavedAt)
		end
		return state
	end)
	if not ok or result == nil then
		warn(`[TownService] {player.Name}'s saved town can't be read and is left alone: {result}`)
		return nil
	end
	return result
end

-- The save is in (`data`), or is out of reach for now (nil). It may still come in later, during play.
local function onProfile(player: Player, data: SaveData?)
	if player.Parent ~= Players then
		return
	end
	local before = towns[player]
	local state: Types.TownState? = nil
	local notice: string? = nil
	if data == nil then
		notice = "We can't reach your saved town. It is safe, but today's town won't be kept."
	elseif data.Town == nil then
		kept[player] = true
	else
		state = savedTown(player, data)
		if state == nil then
			notice = "We can't read your saved town. We left it alone; today's town won't be kept."
		else
			kept[player] = true
			if before then
				Remotes.FireClient("Notify", player, "We found your saved town!", "Good")
			end
		end
	end
	local town = state or before or TownSim.new(player.UserId, player.DisplayName)
	towns[player] = town
	if notice then
		Remotes.FireClient("Notify", player, notice, "Bad")
	end
	if town ~= before then
		local fight = fights[player]
		if fight then
			giveAll(town, fight.Spoils) -- the town that won them is gone
		end
		services.BodyService:SetTier(player, town.Tier)
		dress(player, town)
		Remotes.FireAllClients("TownState", shownTown(player))
	end
end

local function explainWait(player: Player)
	task.wait(SaveConfig.LoadNoticeSeconds)
	if towns[player] == nil and player.Parent == Players then
		Remotes.FireClient("Notify", player, "Your people are still packing. One moment...", "Info")
	end
end

local function removePlayer(player: Player)
	local state = towns[player]
	if state == nil then
		return
	end
	-- ProfileService hears of this too, before or after; whoever is first puts the town in the save.
	local data: SaveData? = services.ProfileService:GetData(player)
	if data then
		putInSave(player, data)
	end
	towns[player] = nil
	fights[player] = nil
	digs[player] = nil
	kept[player] = nil
	Remotes.FireAllClients("TownRemoved", state.TownId)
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
	for player in towns do
		Remotes.FireAllClients("TownState", shownTown(player))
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
	for owner in towns do
		Remotes.FireClient("TownState", player, shownTown(owner))
	end
	Remotes.FireClient("TownState", player, services.NpcService:GetState())
end

-- The player's town, if it may be changed now.
local function openTown(player: Player): Types.TownState?
	if fights[player] then
		Remotes.FireClient("Notify", player, "Not in the middle of a fight!", "Bad")
		return nil
	end
	return towns[player]
end

local function onBuild(player: Player, kind: unknown, district: unknown, plot: unknown)
	if
		not Validate.Key(kind, BuildingConfig)
		or not Validate.Key(district, DistrictConfig :: any)
		or not Validate.Integer(plot, 1, #DistrictConfig[district :: Types.DistrictId].Plots)
	then
		return
	end
	local state = openTown(player)
	if state then
		answer(player, state, TownSim.Build(state, kind :: string, district :: Types.DistrictId, plot :: number))
	end
end

-- Painting sends many of these. The one who digs sees the result at once, though not every time; everyone gets it with
-- the events of the next step, which comes before long.
local function onDig(player: Player, district: unknown, cells: unknown, fill: unknown)
	if
		not Validate.Key(district, DistrictConfig :: any)
		or DistrictConfig[district :: Types.DistrictId].Cave == nil
		or not Validate.Boolean(fill)
		or typeof(cells) ~= "table"
	then
		return
	end
	local list = cells :: { unknown }
	local plots = #DistrictConfig[district :: Types.DistrictId].Plots
	if #list < 1 or #list > TownConfig.DigMostCells then
		return
	end
	local wanted: { number } = {}
	for key, cell in list do
		if not Validate.Integer(key, 1, #list) or not Validate.Integer(cell, 1, plots) then
			return
		end
		table.insert(wanted, cell :: number)
	end

	local state = towns[player]
	if state == nil then
		return
	end
	local now = os.clock()
	local last = digs[player] or { SentAt = -math.huge, ToldAt = -math.huge }
	digs[player] = last
	local count, reason = 0, nil :: string?
	if fights[player] then
		reason = "Not in the middle of a fight!"
	else
		count, reason = TownSim.Dig(state, district :: Types.DistrictId, wanted, fill :: boolean)
	end
	if reason and now - last.ToldAt >= TownConfig.DigNoticeSeconds then
		last.ToldAt = now
		Remotes.FireClient("Notify", player, reason, "Bad")
	end
	-- Also when nothing changed: the client may have shown its hole already
	local shown = shownTown(player)
	if shown and (count == 0 or now - last.SentAt >= TownConfig.DigSendSeconds) then
		last.SentAt = now
		Remotes.FireClient("TownState", player, shown)
	end
end

local function onRepair(player: Player, buildingId: unknown)
	if not Validate.Integer(buildingId, 1, MAX_ID) then
		return
	end
	local state = openTown(player)
	if state then
		answer(player, state, TownSim.Repair(state, buildingId :: number))
	end
end

local function onRemove(player: Player, buildingId: unknown)
	if not Validate.Integer(buildingId, 1, MAX_ID) then
		return
	end
	local state = openTown(player)
	if state then
		answer(player, state, TownSim.Remove(state, buildingId :: number))
	end
end

local function onGolemPick(player: Player, kind: unknown)
	if not Validate.Key(kind, GolemConfig.Kinds) then
		return
	end
	local state = openTown(player)
	if state == nil or state.Golem == kind then
		return
	end
	local done, reason = TownSim.PickGolem(state, kind :: string)
	if done then
		dress(player, state)
	end
	answer(player, state, done, reason)
end

function TownService:Init(loaded: { [string]: any })
	services = loaded
	-- Here, because ProfileService starts first and may have a save in at once
	loaded.ProfileService.BeforeSave = putInSave
	loaded.ProfileService.ProfileLoaded:Connect(onProfile)
end

function TownService:Start()
	Remotes.OnServerEvent("Ready", onReady)
	Remotes.OnServerEvent("Build", onBuild)
	Remotes.OnServerEvent("Dig", onDig)
	Remotes.OnServerEvent("Repair", onRepair)
	Remotes.OnServerEvent("Remove", onRemove)
	Remotes.OnServerEvent("GolemPick", onGolemPick)

	Players.PlayerAdded:Connect(explainWait)
	Players.PlayerRemoving:Connect(removePlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(explainWait, player)
	end

	local sinceSend = 0
	while true do
		local dt = math.min(task.wait(TownConfig.StepSeconds), LONGEST_STEP)
		for player, state in table.clone(towns) do
			if fights[player] or towns[player] ~= state then
				continue
			end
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

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

-- Puts the player's town aside and returns a copy to fight with, which clients see from now on. The caller changes the
-- copy; nothing here steps it. nil when the player has no town yet or is fighting already.
function TownService:BeginBattle(player: Player): Types.TownState?
	local state = towns[player]
	if state == nil or fights[player] then
		return nil
	end
	local copy = deepCopy(state) :: Types.TownState
	fights[player] = { Town = state, Copy = copy, Spoils = {} }
	Remotes.FireAllClients("TownState", copy)
	return copy
end

-- Puts what a fighter has won (resource -> amount) into the stores of the town itself, right away. Clients see it when
-- the fight ends. Does nothing for a player who is not fighting.
function TownService:GiveSpoils(player: Player, spoils: { [string]: number })
	local fight, state = fights[player], towns[player]
	if fight == nil or state == nil then
		return
	end
	for resource, amount in spoils do
		fight.Spoils[resource] = (fight.Spoils[resource] or 0) + amount
	end
	giveAll(state, spoils)
end

-- Brings the town itself back, with KeepDamageShare of the fight's damage. Does nothing for a player who is not fighting.
function TownService:EndBattle(player: Player)
	local fight = fights[player]
	local state = towns[player]
	if fight == nil or state == nil then
		return
	end
	fights[player] = nil
	-- A save that came in during the fight brought another town, which did not fight.
	if fight.Town == state then
		TownSim.KeepDamage(state, fight.Copy, BattleConfig.Rules.KeepDamageShare)
	end
	services.BodyService:Sample(player) -- forgets a landing on Battle Isle, which is no quake
	Remotes.FireAllClients("TownState", state)
end

-- The town of a player (UserId) as clients see it now, if there is one.
function TownService:GetState(townId: number): Types.TownState?
	for player, state in towns do
		if state.TownId == townId then
			return shownTown(player)
		end
	end
	return nil
end

return TownService
