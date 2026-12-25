--!strict
-- ProfileService: one saved profile per player, open on one server at a time.
--
-- Stored under "Player_<UserId>": { Data, Lock = { Token, Time }?, ReleasedBy }.
-- * Every load takes the lock with its own token, and a save only writes while that token still holds it. So a save
--   that arrives late can never replace a newer one, not even when a player rejoins the same server.
-- * Each profile has one writer at a time. Save() returns true only when a write that started after the call is stored,
--   which is what makes it safe to confirm a purchase on it.
-- * The final save retries for as long as the server lives.
-- * On a live server an outage never means an empty save: loading retries, then asks the player to rejoin.
--   Only Studio and unpublished places play on without saving.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local KitConfig = require(Shared.Config.KitConfig)
local ProfileTemplate = require(Shared.ProfileTemplate)
local Signal = require(Shared.Util.Signal)

type ProfileData = ProfileTemplate.ProfileData

type Profile = {
	UserId: number,
	Name: string,
	Token: string,
	Data: ProfileData,
	Closing: boolean, -- the player left; the next stored write also gives up the lock
	Closed: boolean,
	Lost: boolean, -- another server took over after our lock ran out
	Writing: boolean,
	-- Save requests are numbered. Stored / Failed hold the highest number settled each way.
	Requested: number,
	Stored: number,
	Failed: number,
}

type WriteResult = "Stored" | "Lost" | "Error"

local ProfileService = {
	ProfileLoaded = Signal.new(), -- (player: Player, data: ProfileData)
	Persistent = false, -- true when data stores are in use
	Priority = 0, -- Init first: the other services need Persistent and the signal
}

local profiles: { [Player]: Profile } = {}
local closing: { [number]: Profile } = {} -- by UserId: players who left and whose final save isn't stored yet
local loading: { [Player]: boolean } = {}
local store: DataStore? = nil
local shuttingDown = false

local function keyFor(userId: number): string
	return `Player_{userId}`
end

-- Writing ---------------------------------------------------------------------------------------

local function writeOnce(activeStore: DataStore, profile: Profile, release: boolean): WriteResult
	local outcome: WriteResult = "Error"
	local ok, err = pcall(function()
		activeStore:UpdateAsync(keyFor(profile.UserId), function(old: any): (any, any)
			local lock = old and old.Lock
			if lock and lock.Token == profile.Token then
				outcome = "Stored"
				return {
					Data = profile.Data,
					Lock = if release then nil else { Token = profile.Token, Time = os.time() },
					ReleasedBy = if release then profile.Token else nil,
				}, { profile.UserId }
			end
			-- An earlier try may have been stored even though it reported an error.
			outcome = if release and old and lock == nil and old.ReleasedBy == profile.Token then "Stored" else "Lost"
			return nil, nil
		end)
	end)
	if not ok then
		warn(`[ProfileService] saving {profile.Name} failed: {err}`)
		return "Error"
	end
	return outcome
end

-- Waits before the next try. Leaving cuts the wait short, and a closing server has no time for long ones.
local function backOff(profile: Profile, attempt: number)
	local wasClosing = profile.Closing
	local started = os.clock()
	while profile.Closing == wasClosing do
		local longest = if shuttingDown then 2 else KitConfig.SaveBackoffMaxSeconds
		if os.clock() - started >= math.min(2 ^ attempt, longest) then
			return
		end
		task.wait(0.25)
	end
end

-- Settles every open save request of one profile. Only one of these runs per profile.
local function runWriter(profile: Profile)
	local activeStore = store
	if profile.Writing or profile.Closed then
		return
	end
	if activeStore == nil then
		profile.Stored = profile.Requested
		profile.Closed = profile.Closing
		return
	end
	profile.Writing = true
	local attempt = 0
	while not profile.Closed do
		local request = profile.Requested
		local release = profile.Closing
		local result = writeOnce(activeStore, profile, release)
		if result == "Stored" then
			attempt = 0
			profile.Stored = request
			profile.Closed = release
			if not profile.Closing and profile.Requested == request then
				break
			end
		elseif result == "Lost" then
			warn(`[ProfileService] another server took over {profile.Name}'s save; this copy is not written`)
			profile.Lost = true
			profile.Closed = true
		else
			attempt += 1
			if not profile.Closing and attempt >= KitConfig.SaveAttempts then
				profile.Failed = profile.Requested -- includes requests made while this one was trying; the next autosave tries again
				break
			end
			backOff(profile, attempt)
		end
	end
	profile.Writing = false
	if profile.Closed and closing[profile.UserId] == profile then
		closing[profile.UserId] = nil
	end
end

local function requestSave(profile: Profile): number
	profile.Requested += 1
	task.spawn(runWriter, profile)
	return profile.Requested
end

local function closeProfile(player: Player, profile: Profile)
	if profile.Closing then
		return
	end
	profiles[player] = nil
	if profile.Closed then
		return -- another server took this save over; there is nothing left to write
	end
	profile.Closing = true
	closing[profile.UserId] = profile
	requestSave(profile)
end

-- Loading ---------------------------------------------------------------------------------------

type SeenLock = { Token: string, Time: number, Since: number }

-- Tries once to take the save. Returns the data, or nil and the lock that is in the way (if that was the reason).
--
-- A lock that has run out usually means a crash, but after a long outage its server may be alive and about to store the
-- player's last progress. So an expired lock is only taken after it stood unchanged for longer than that server can
-- pause between two tries.
local function claim(activeStore: DataStore, player: Player, token: string, seen: SeenLock?): (ProfileData?, SeenLock?)
	local blocking: SeenLock? = nil
	local ok, result = pcall(function()
		return activeStore:UpdateAsync(keyFor(player.UserId), function(old: any): (any, any)
			local lock = old and old.Lock
			local now = os.time()
			blocking = nil
			if lock and lock.Token ~= token then
				local since = os.clock()
				if seen and seen.Token == lock.Token and seen.Time == lock.Time then
					since = seen.Since
				end
				local expired = now - lock.Time >= KitConfig.SessionLockSeconds
				local abandoned = os.clock() - since > KitConfig.SaveBackoffMaxSeconds + 5
				if not (expired and abandoned) then
					blocking = { Token = lock.Token, Time = lock.Time, Since = since }
					return nil, nil
				end
			end
			return {
				Data = if old then old.Data else ProfileTemplate.New(),
				Lock = { Token = token, Time = now },
			}, { player.UserId }
		end)
	end)
	if not ok then
		warn(`[ProfileService] loading {player.Name} failed: {result}`)
		return nil, seen
	end
	if blocking or result == nil then
		return nil, blocking
	end
	return ProfileTemplate.Reconcile((result :: any).Data), nil
end

local function load(player: Player, token: string): ProfileData?
	local activeStore = store
	if activeStore == nil then
		return ProfileTemplate.New()
	end
	local deadline = os.clock() + KitConfig.LoadTimeoutSeconds
	local seen: SeenLock? = nil
	while os.clock() < deadline and player.Parent ~= nil do
		-- After a quick rejoin the last visit may still be saving here; reading now would bring back older data.
		if closing[player.UserId] == nil then
			local data
			data, seen = claim(activeStore, player, token, seen)
			if data then
				return data
			end
		end
		task.wait(KitConfig.LoadRetrySeconds)
	end
	return nil
end

local function onPlayerAdded(player: Player)
	if profiles[player] or loading[player] then
		return
	end
	loading[player] = true
	local token = HttpService:GenerateGUID(false)
	local data = load(player, token)
	loading[player] = nil
	if data == nil then
		if player.Parent then
			player:Kick("Your save couldn't be loaded. Nothing is lost - please rejoin in a few minutes.")
		end
		return
	end
	local profile: Profile = {
		UserId = player.UserId,
		Name = player.Name,
		Token = token,
		Data = data,
		Closing = false,
		Closed = false,
		Lost = false,
		Writing = false,
		Requested = 0,
		Stored = 0,
		Failed = 0,
	}
	if player.Parent == nil or shuttingDown then
		closeProfile(player, profile) -- left while loading: hand the lock straight back
		return
	end
	profiles[player] = profile
	ProfileService.ProfileLoaded:Fire(player, data)
end

-- Public API ------------------------------------------------------------------------------------

-- The player's live data, or nil while it loads and after they leave. Change it directly; autosave picks it up.
function ProfileService.GetData(_self: any, player: Player): ProfileData?
	local profile = profiles[player]
	return if profile and not profile.Closed then profile.Data else nil
end

-- Yields until the data is there; nil when the player leaves or `timeout` seconds pass first.
function ProfileService.WaitForData(self: any, player: Player, timeout: number): ProfileData?
	local deadline = os.clock() + timeout
	while player.Parent and os.clock() < deadline do
		local data = ProfileService.GetData(self, player)
		if data then
			return data
		end
		task.wait(0.1)
	end
	return ProfileService.GetData(self, player)
end

-- Yields until everything changed before this call is stored. False means it is not (yet) safe.
function ProfileService.Save(_self: any, player: Player): boolean
	local profile = profiles[player]
	if profile == nil then
		return false
	end
	local request = requestSave(profile)
	while profile.Stored < request do
		if profile.Lost or profile.Failed >= request then
			return false
		end
		task.wait(0.1)
	end
	return true
end

-- The name to open a data store under: the real one on live servers, a separate copy in Studio.
function ProfileService.StoreName(_self: any, name: string): string
	return if RunService:IsStudio() then name .. KitConfig.StudioStoreSuffix else name
end

-- Lifecycle -------------------------------------------------------------------------------------

function ProfileService.Init(self: any)
	if game.PlaceId == 0 then
		warn("[ProfileService] this place is not published, so nothing is saved")
		return
	end
	local name = ProfileService.StoreName(self, KitConfig.DataStoreName)
	if RunService:IsStudio() then
		local ok, err = pcall(function()
			DataStoreService:GetDataStore(name):GetAsync("Probe")
		end)
		if not ok then
			warn(`[ProfileService] no data store access in Studio, so nothing is saved: {err}`)
			return
		end
	end
	store = DataStoreService:GetDataStore(name)
	ProfileService.Persistent = true
end

function ProfileService.Start(_self: any)
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		local profile = profiles[player]
		if profile then
			closeProfile(player, profile)
		end
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	game:BindToClose(function()
		shuttingDown = true
		for player, profile in table.clone(profiles) do
			closeProfile(player, profile)
		end
		local deadline = os.clock() + KitConfig.ShutdownWaitSeconds
		while (next(closing) ~= nil or next(loading) ~= nil) and os.clock() < deadline do
			task.wait(0.1)
		end
	end)

	while true do
		task.wait(KitConfig.AutosaveSeconds)
		for player, profile in table.clone(profiles) do
			if profile.Lost then
				-- Someone else owns this save now. Playing on would only lose what happens next.
				profiles[player] = nil
				player:Kick("Your save was opened on another server. Please rejoin.")
			else
				requestSave(profile)
			end
		end
	end
end

return ProfileService
