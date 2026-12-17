--!strict
-- DataService: one session-locked DataStore profile per player.
--
-- Record stored under "Player_<UserId>": { Data = ProfileData, Lock = { Session, Time }? }.
-- * Load: UpdateAsync claims the lock unless another live session holds it (lock younger than
--   SessionLockSeconds). Retries LoadRetries times, then kicks the player rather than risk a dupe/rollback.
-- * Save: UpdateAsync only writes while we still own the lock. Autosaves every AutosaveSeconds, saves +
--   releases on leave, and on BindToClose.
-- * Unpublished places / Studio without API access fall back to in-memory profiles (nothing is saved).
-- * Play-tests in Studio on the published place use separate "_Studio" stores, so testing cannot change real saves.
--
-- Other services: DataService.ProfileLoaded (player, data); DataService:OnRelease(fn) runs fn(player, data)
-- synchronously right before the final save so services can write runtime state back into the data.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Signal = require(Shared.Util.Signal)
local Types = require(Shared.Types)

type ProfileData = Types.ProfileData

type Profile = {
	Key: string,
	Data: ProfileData,
	Released: boolean,
	Bot: boolean?, -- a BotService stand-in: lives in memory only
}

local SESSION_ID = HttpService:GenerateGUID(false)
local SAVE_ATTEMPTS = 4

local DataService = {
	ProfileLoaded = Signal.new(), -- (player: Player, data: ProfileData)
	CoinsChanged = Signal.new(), -- (player: Player, data: ProfileData)
	Earned = Signal.new(), -- (player: Player, amount: number) positive coin gains only
	Dirty = Signal.new(), -- (player: Player) any other change the client should see
	Persistent = false, -- true when real DataStores are in use
	Priority = 0, -- Init first: other services connect to its signals
}

local profiles: { [Player]: Profile } = {}
local loading: { [Player]: boolean } = {}
local releaseCallbacks: { (Player, ProfileData) -> () } = {}
local store: DataStore? = nil

local function defaultData(): ProfileData
	return {
		Version = 1,
		Coins = GameConfig.StartingCoins,
		TotalEarned = 0,
		Rebirths = 0,
		Seeds = table.clone(GameConfig.StartingSeeds),
		Inventory = {},
		Soil = {},
		Pedestals = {},
		Upgrades = { Soil = 0, Pedestals = 0, Growth = 0, Sprite = 0, Courier = 0, Porter = 0, Cart = 0, Land = 0 },
		LastOnline = 0,
		Funnel = {},
		PurchaseIds = {},
		Settings = {
			Music = true,
			Sfx = true,
			MusicVolume = 1,
			SfxVolume = 1,
			Scenery = "High",
			ShowTitles = true,
			ReduceMotion = false,
		},
		TutorialDone = false,
		Daily = { LastClaimDay = 0, Streak = 0 },
		Index = {},
		Quests = { Day = 0, Ids = {}, Progress = {}, Claimed = {}, Rerolls = 0 },
		TipsSeen = {},
		Stats = {},
		Achievements = {},
		EquippedTitle = "",
		Theme = "Meadow",
		ThemesOwned = { Meadow = true },
		GliderSkin = "Classic",
		GlidersOwned = { Classic = true },
		Companion = "",
		RedeemedCodes = {},
		StarTokens = 0,
		Likes = 0,
		Snares = {},
		Decor = {},
		RaceBest = 0,
		LastRebirthAt = 0,
		RaceRewardDay = 0,
		LikesGiven = {},
		LikeRewardDay = 0,
		LikeRewardsToday = 0,
		Perks = {},
	}
end

-- Fills in keys added since the profile was first saved. Only top level + fixed-shape sub-tables, so
-- player-owned maps (Seeds, Soil...) are never refilled with defaults.
local function reconcile(data: any): ProfileData
	local template = defaultData() :: any
	for key, value in template do
		if data[key] == nil then
			data[key] = value
		end
	end
	for _, key in { "Upgrades", "Settings", "Daily", "Quests" } do
		for subKey, value in template[key] do
			if data[key][subKey] == nil then
				data[key][subKey] = value
			end
		end
	end
	return data
end

local function isLockedByOther(record: any, now: number): boolean
	local lock = record and record.Lock
	return lock ~= nil and lock.Session ~= SESSION_ID and now - (lock.Time or 0) < GameConfig.SessionLockSeconds
end

local function loadData(player: Player): ProfileData?
	local activeStore = store
	if activeStore == nil then
		return defaultData()
	end
	local key = `Player_{player.UserId}`
	for attempt = 1, GameConfig.LoadRetries do
		local lockedByOther = false
		local ok, result = pcall(function()
			return activeStore:UpdateAsync(key, function(old: any)
				lockedByOther = false
				local now = os.time()
				if isLockedByOther(old, now) then
					lockedByOther = true
					return nil -- cancel: another server still has this player
				end
				local record = old or { Data = defaultData() }
				record.Lock = { Session = SESSION_ID, Time = now }
				return record
			end)
		end)
		if ok and not lockedByOther and result ~= nil then
			return reconcile((result :: any).Data)
		end
		if not ok then
			warn(`[DataService] load attempt {attempt} for {player.Name} failed: {result}`)
		end
		if player.Parent == nil then
			return nil
		end
		task.wait(GameConfig.LoadRetryDelay * attempt)
	end
	return nil
end

local function saveProfile(player: Player, profile: Profile, release: boolean): boolean
	profile.Data.LastOnline = os.time()
	local activeStore = store
	if activeStore == nil or profile.Bot then
		return true
	end
	for attempt = 1, SAVE_ATTEMPTS do
		if profile.Released and not release then
			return true -- the player left mid-retry; the release save owns the final write
		end
		local lostLock = false
		local ok, err = pcall(function()
			activeStore:UpdateAsync(profile.Key, function(old: any): any
				lostLock = false
				-- An autosave that is still in flight when the player leaves must not re-take the lock after
				-- the release save has written it (that would block their next join for SessionLockSeconds).
				if profile.Released and not release then
					return nil
				end
				if isLockedByOther(old, os.time()) then
					lostLock = true
					return nil
				end
				return {
					Data = profile.Data,
					Lock = if release then nil else { Session = SESSION_ID, Time = os.time() },
				}
			end)
		end)
		if ok then
			if lostLock then
				warn(`[DataService] {player.Name}'s profile is locked by another server; not saving`)
				return false
			end
			return true
		end
		warn(`[DataService] save attempt {attempt} for {player.Name} failed: {err}`)
		if attempt < SAVE_ATTEMPTS then
			task.wait(2 ^ attempt)
		end
	end
	return false
end

local function releaseProfile(player: Player)
	local profile = profiles[player]
	if profile == nil or profile.Released then
		return
	end
	profile.Released = true
	for _, callback in releaseCallbacks do
		local ok, err = pcall(callback, player, profile.Data)
		if not ok then
			warn(`[DataService] release callback errored: {err}`)
		end
	end
	saveProfile(player, profile, true)
	profiles[player] = nil
end

local function onPlayerAdded(player: Player)
	if profiles[player] or loading[player] then
		return
	end
	loading[player] = true
	local data = loadData(player)
	loading[player] = nil
	if data == nil then
		if player.Parent then
			player:Kick(
				"Sky Orchard couldn't load your save (it may still be open on another server). Please rejoin in a minute."
			)
		end
		return
	end
	local profile: Profile = { Key = `Player_{player.UserId}`, Data = data, Released = false }
	profiles[player] = profile
	if player.Parent == nil then
		-- Left while loading: give the lock straight back.
		profile.Released = true
		saveProfile(player, profile, true)
		profiles[player] = nil
		return
	end
	player:SetAttribute("DataLoaded", true)
	DataService.ProfileLoaded:Fire(player, data)
end

-- Public API ------------------------------------------------------------------------------------

function DataService.GetData(_self: any, player: Player): ProfileData?
	local profile = profiles[player]
	if profile and not profile.Released then
		return profile.Data
	end
	return nil
end

-- Yields until the player's profile is ready (nil if they leave or loading fails).
function DataService.WaitForData(self: any, player: Player): ProfileData?
	while player.Parent do
		local data = DataService.GetData(self, player)
		if data then
			return data
		end
		if not loading[player] and profiles[player] == nil and player:GetAttribute("DataLoaded") then
			return nil
		end
		task.wait(0.1)
	end
	return nil
end

function DataService.LoadedPlayers(_self: any): { [Player]: ProfileData }
	local result = {}
	for player, profile in profiles do
		if not profile.Released then
			result[player] = profile.Data
		end
	end
	return result
end

function DataService.OnRelease(_self: any, callback: (Player, ProfileData) -> ())
	table.insert(releaseCallbacks, callback)
end

-- Bots (see BotService): gives a stand-in player a fresh in-memory profile and announces it like a
-- loaded player, so it gets an island. Never written to a DataStore.
function DataService.AddBot(_self: any, bot: any): ProfileData
	local data = defaultData()
	profiles[bot] = { Key = `Bot_{bot.UserId}`, Data = data, Released = false, Bot = true }
	DataService.ProfileLoaded:Fire(bot, data)
	return data
end

function DataService.RemoveBot(_self: any, bot: any)
	releaseProfile(bot)
end

function DataService.MarkDirty(_self: any, player: Player)
	DataService.Dirty:Fire(player)
end

-- Adds coins (positive) and tracks lifetime earnings. Returns the new balance.
function DataService.AddCoins(_self: any, player: Player, amount: number): number
	local data = DataService.GetData(nil, player)
	if data == nil or amount ~= amount then
		return 0
	end
	data.Coins += amount
	if amount > 0 then
		data.TotalEarned += amount
		DataService.Earned:Fire(player, amount)
	end
	DataService.CoinsChanged:Fire(player, data)
	return data.Coins
end

-- Spends coins if the player can afford it. Returns true on success.
function DataService.SpendCoins(_self: any, player: Player, amount: number): boolean
	local data = DataService.GetData(nil, player)
	if data == nil or amount ~= amount or amount < 0 or data.Coins < amount then
		return false
	end
	data.Coins -= amount
	DataService.CoinsChanged:Fire(player, data)
	return true
end

-- Saves immediately (used after Robux purchases). Returns true when the data is safely stored.
function DataService.SaveNow(_self: any, player: Player): boolean
	local profile = profiles[player]
	if profile == nil or profile.Released then
		return false
	end
	return saveProfile(player, profile, false)
end

-- Saves several players at the same moment (used when an item moves between two profiles, e.g. a
-- trade or a delivered steal), so the two writes land milliseconds apart instead of up to an autosave
-- apart. Failed saves keep retrying in the background. Note: two DataStore keys can never be written
-- atomically; this narrows the window for a crash to duplicate/lose an item to the save latency.
function DataService.SaveTogether(self: any, players: { Player })
	for _, player in players do
		task.spawn(function()
			for attempt = 1, 3 do
				if DataService.SaveNow(self, player) or profiles[player] == nil then
					return
				end
				task.wait(5 * attempt)
			end
			warn(`[DataService] {player.Name} could not be saved after a transfer; autosave will retry`)
		end)
	end
end

-- The name to open a data store under: the real one on live servers, a test copy in Studio.
function DataService.StoreName(_self: any, name: string): string
	return if RunService:IsStudio() then name .. GameConfig.StudioStoreSuffix else name
end

-- Lifecycle -------------------------------------------------------------------------------------

function DataService.Init(self: any)
	if game.PlaceId == 0 then
		warn("[DataService] place is not published; using in-memory profiles (progress is not saved)")
		return
	end
	local name = DataService.StoreName(self, GameConfig.DataStoreName)
	local ok, result = pcall(function()
		local candidate = DataStoreService:GetDataStore(name)
		candidate:GetAsync("__probe")
		return candidate
	end)
	if ok then
		store = result
	elseif RunService:IsStudio() then
		warn(`[DataService] DataStores unavailable ({result}); using in-memory profiles (progress is not saved)`)
		return
	else
		-- On a live server a failed request is an outage. Playing on without a store would hand everyone an empty
		-- save and keep nothing, so use the store anyway: loading retries, then asks the player to rejoin.
		warn(`[DataService] the data store did not answer at startup ({result}); players' loads will retry`)
		store = DataStoreService:GetDataStore(name)
	end
	DataService.Persistent = true
end

function DataService.Start(_self: any)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(releaseProfile)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	task.spawn(function()
		while true do
			task.wait(GameConfig.AutosaveSeconds)
			for player, profile in profiles do
				if not profile.Released then
					task.spawn(saveProfile, player, profile, false)
				end
			end
		end
	end)

	game:BindToClose(function()
		for player in profiles do
			task.spawn(releaseProfile, player)
		end
		-- A profile leaves `profiles` only after its release save finishes, whether that save was started
		-- here or by PlayerRemoving (which also fires during shutdown), so wait for the table to empty.
		local deadline = os.clock() + 25
		while next(profiles) ~= nil and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return DataService
