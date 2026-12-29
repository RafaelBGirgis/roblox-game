--!strict
-- Deeds: things to do with the body at places in the overworld, for goods. The server sees everything by itself (where
-- the body is, how it moves, the weather); clients send nothing and are only told how their deed goes.
-- The rules are in Shared/DeedRules, the deeds in Shared/Config/Deeds/<Region>, what stands there in World/Deeds/<Region>.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local DeedConfig = require(Shared.Config.DeedConfig)
local DeedRules = require(Shared.DeedRules)
local DiscoveryConfig = require(Shared.Config.DiscoveryConfig)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local HamletRules = require(Shared.HamletRules)
local IslandConfig = require(Shared.Config.IslandConfig)
local MomentRules = require(Shared.MomentRules)
local Remotes = require(Shared.Remotes)
local RuneConfig = require(Shared.Config.RuneConfig)

local World = script.Parent.Parent.World
local Kit = require(World.Kit)

type Going = {
	Deed: DeedConfig.Deed,
	Progress: DeedRules.Progress,
	SentAt: number,
	SentShare: number,
	Waiting: boolean, -- something changed that is not sent yet
}

-- After TownService (50) and TravelService (70): Init needs the island of WorldService, the ticks need bodies and towns.
local DeedService = { Priority = 75 }

local RUNES_EVERY = 1 -- seconds between two looks at a player's runes

local services: { [string]: any } = {}
local going: { [Player]: Going } = {}
-- When each deed can be done again, by user and not by Player: whoever leaves and comes back to this server still waits.
local readyAt: { [number]: { [string]: number } } = {}
local owed: { [Player]: string } = {} -- a rune's discovery that the simulation has not written down yet
local runesSeen: { [Player]: string } = {}

local function send(player: Player, run: Going, now: number)
	local progress = run.Progress
	run.SentAt, run.SentShare, run.Waiting = now, progress.Share, false
	Remotes.FireClient(
		"Deed",
		player,
		run.Deed.Id,
		math.min(progress.Step, #run.Deed.Steps),
		progress.Share,
		if progress.State == "Dropped" and not progress.Tried then "Passed" else progress.State,
		math.ceil(DeedRules.SecondsLeft(progress, run.Deed))
	)
end

local function wait(player: Player, deed: DeedConfig.Deed, seconds: number, now: number)
	local mine = readyAt[player.UserId] or {}
	readyAt[player.UserId] = mine
	mine[deed.Id] = now + seconds
end

local function isReady(player: Player, deed: DeedConfig.Deed, now: number): boolean
	local mine = readyAt[player.UserId]
	return mine == nil or (mine[deed.Id] or 0) <= now
end

local function listed(goods: { [string]: number }): string
	local names: { string } = {}
	for good in goods do
		table.insert(names, good)
	end
	table.sort(names)
	local parts: { string } = {}
	for _, good in names do
		local config = (GoodsConfig :: any)[good]
		local amount = math.floor(goods[good] + 0.5)
		if amount > 0 then
			table.insert(parts, `{amount} {if config and config.Name then config.Name else good}`)
		end
	end
	return table.concat(parts, ", ")
end

-- Goods into the stores, as far as they fit; coins into the purse. During the moment of the deed's region (Shared/MomentRules,
-- from the same WeatherClock that the clients read) it pays MomentConfig.Reward times, and the text says so.
local function pay(player: Player, deed: DeedConfig.Deed): string
	local clock = workspace:GetAttribute("WeatherClock")
	local region = DeedConfig.RegionOf[deed.Id]
	local moment = MomentRules.Doubling(clock, region)
	local times = MomentRules.Pays(clock, region)
	local goods: { [string]: number } = {}
	local coins = 0
	for good, amount in deed.Reward do
		if good == "Coins" then
			coins = amount * times
		else
			goods[good] = amount * times
		end
	end
	local fitted: { [string]: number } = if next(goods) then services.TownService:Deposit(player, goods) or {} else {}
	local state = services.TownService:GetState(player.UserId)
	if coins > 0 and state and type(state.Coins) == "number" then
		state.Coins += coins
		fitted.Coins = coins
		services.StateService:Touch(state.TownId)
	end
	local text = listed(fitted)
	local full = false
	for good, amount in goods do
		full = full or (fitted[good] or 0) < amount - 0.5
	end
	if text == "" then
		return "Our stores are full, we could not take anything."
	end
	local more = if moment and times > 1 then ` That is {MomentRules.Times(times)}, for {moment.Name}!` else ""
	return `We got {text}.{more}{if full then " The rest did not fit." else ""}`
end

local function finish(player: Player, run: Going, now: number)
	local deed = run.Deed
	wait(player, deed, math.max(deed.Again, DeedConfig.CooldownFloor), now)
	local ok, text = pcall(pay, player, deed)
	if not ok then
		warn(`[DeedService] paying {player.Name} for {deed.Id}: {text}`)
		text = ""
	end
	Remotes.FireClient("Notify", player, `{deed.Done} {text}`, "Good")
	local rune = if deed.Rune then RuneConfig[deed.Rune] else nil
	local state = services.TownService:GetState(player.UserId)
	if state then
		HamletRules.Add(state.Helped, DeedConfig.RegionOf[deed.Id]) -- the region's hamlet grows by it (HamletController)
	end
	if rune and state and DiscoveryConfig[rune.Discovery] and not state.Discoveries[rune.Discovery] then
		owed[player] = rune.Discovery
		services.BodyService:Found(player, rune.Discovery)
		Remotes.FireClient("Notify", player, `{rune.Name}: {rune.Text}`, "Good")
	end
end

local function drop(player: Player, now: number)
	local run = going[player]
	if run == nil then
		return
	end
	going[player] = nil
	run.Progress.State = "Dropped"
	if run.Progress.Tried then
		wait(player, run.Deed, DeedConfig.RetrySeconds, now)
	end
	if player.Parent == Players then
		send(player, run, now)
	end
end

-- The runes the town has: their marks on the body, and the Runner's speed. A rune that the simulation has not written
-- down yet (its one sample fell into a fight, say) is offered again.
local function lookAtRunes(player: Player)
	local state = services.TownService:GetState(player.UserId)
	if state == nil then
		return
	end
	local debt = owed[player]
	if debt then
		if state.Discoveries[debt] then
			owed[player] = nil
		else
			services.BodyService:Found(player, debt)
		end
	end
	local ids: { string } = {}
	local speed = 0
	for id, rune in RuneConfig do
		if state.Discoveries[rune.Discovery] then
			table.insert(ids, id)
			-- The others work in Sim/Kingdom, from the saved discoveries
			if id == "Runner" and rune.Ready then
				speed += rune.Share
			end
		end
	end
	table.sort(ids)
	local marks = table.concat(ids, ",")
	if runesSeen[player] ~= marks then
		runesSeen[player] = marks
		services.BodyService:SetRunes(player, marks, speed)
	end
end

local function isBusy(player: Player): boolean
	local deep: any, battle: any = services.DeepService, services.BattleService
	return (deep ~= nil and deep:IsDeep(player)) or (battle ~= nil and battle:IsFighting(player.UserId))
end

local function tick(player: Player, dt: number, now: number)
	local host: Model? = services.BodyService:GetHost(player)
	local sample: DeedRules.Sample? = if host and not isBusy(player) then services.BodyService:Feel(player) else nil
	if sample == nil or services.TownService:GetState(player.UserId) == nil then
		drop(player, now)
		return
	end
	local run = going[player]
	if run == nil then
		for _, deed in DeedConfig.List do
			if isReady(player, deed, now) and DeedRules.CanStart(deed, sample) then
				local new: Going =
					{ Deed = deed, Progress = DeedRules.new(deed), SentAt = 0, SentShare = 0, Waiting = false }
				going[player] = new
				send(player, new, now)
				break
			end
		end
		return
	end
	local change = DeedRules.step(run.Progress, run.Deed, sample, dt)
	if change == "Done" then
		going[player] = nil
		send(player, run, now)
		finish(player, run, now)
	elseif change == "Dropped" then
		local late = run.Progress.Why == "Late"
		drop(player, now)
		if not run.Progress.Tried then
			return -- it only walked by: nothing was lost
		end
		Remotes.FireClient(
			"Notify",
			player,
			if late then `Too slow for "{run.Deed.Name}". Try again soon.` else `You left "{run.Deed.Name}" behind.`,
			"Bad"
		)
	else
		local moved = math.abs(run.Progress.Share - run.SentShare) >= DeedConfig.ShareStep
		if change == "Step" or (change == "Share" and moved) then
			run.Waiting = true
		end
		if run.Waiting and now - run.SentAt >= DeedConfig.SendEvery - 0.01 then
			send(player, run, now)
		end
	end
end

-- What stands at the deeds, for everybody: World/Deeds/<Region> if it is there. One that fails leaves its place empty.
local function build()
	local island = workspace:FindFirstChild("Island")
	if island == nil then
		island = Kit.Folder(workspace, "Island")
	end
	local folder = Kit.Folder(island :: Instance, "Deeds")
	local builders: { [string]: any } = {}
	local modules = World:FindFirstChild("Deeds")
	for _, region in DeedConfig.Regions do
		local module = if modules then modules:FindFirstChild(region) else nil
		if module and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			if ok and type(result) == "table" then
				for id, builder in result :: { [string]: any } do
					builders[id] = builder
				end
			else
				warn(`[DeedService] World/Deeds/{region}: {result}`)
			end
		end
	end
	for index, deed in DeedConfig.List do
		local own = Kit.Folder(folder, deed.Id)
		local builder = builders[deed.Id]
		if type(builder) == "function" then
			local ok, problem = pcall(builder, own, deed, Kit.Dice(IslandConfig.Seed + 500 + index))
			if not ok then
				warn(`[DeedService] building {deed.Id}: {problem}`)
			end
		end
	end
end

-- Seconds until this player can do the deed again; 0 when it can be done now.
function DeedService:SecondsUntil(player: Player, id: string): number
	local mine = readyAt[player.UserId]
	return if mine and mine[id] then math.max(0, mine[id] - os.clock()) else 0
end

function DeedService:Init(loaded: { [string]: any })
	services = loaded
	local ok, problem = pcall(build :: any)
	if not ok then
		warn(`[DeedService] building the deeds: {problem}`)
	end
end

-- The map starts empty: whoever comes back to this server is told which deeds still rest. (Events wait for the client.)
local function tellResting(player: Player)
	local now = os.clock()
	for id, at in readyAt[player.UserId] or {} do
		if at > now then
			Remotes.FireClient("Deed", player, id, 1, 0, "Resting", math.ceil(at - now))
		end
	end
end

function DeedService:Start()
	Players.PlayerAdded:Connect(tellResting)
	Players.PlayerRemoving:Connect(function(player: Player)
		going[player] = nil
		owed[player] = nil
		runesSeen[player] = nil
	end)
	local waited, sinceRunes = 0, 0
	RunService.Heartbeat:Connect(function(dt: number)
		waited += dt
		if waited < DeedConfig.Tick then
			return
		end
		local step = waited
		waited = 0
		sinceRunes += step
		local runes = sinceRunes >= RUNES_EVERY
		if runes then
			sinceRunes = 0
		end
		local now = os.clock()
		for _, player in Players:GetPlayers() do
			local ok, problem = pcall(tick, player, step, now)
			if not ok then
				going[player] = nil
				warn(`[DeedService] {player.Name}: {problem}`)
			end
			if runes then
				pcall(lookAtRunes, player)
			end
		end
	end)
end

return DeedService
