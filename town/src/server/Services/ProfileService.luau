--!strict
-- One saved profile per player, open on one server at a time.
--
-- Stored under "Player_<UserId>": { Data, Lock = { Token, Time }?, ReleasedBy? }.
-- * Every load takes the lock with its own token, and a save only writes while that token still holds it. So a save
--   that arrives late can never replace a newer one, not even when a player rejoins the same server.
-- * Each profile has one writer at a time. Save() returns true only when a write that started after the call is stored.
-- * The final save retries for as long as the server lives.
-- * When a save can't be loaded the player plays on without one: ProfileLoaded fires with nil and nothing is written.
--   Loading goes on behind it, and ProfileLoaded fires again if it succeeds.
-- * A record that is not understood is never locked, changed or replaced.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local SaveConfig = require(ReplicatedStorage.Shared.Config.SaveConfig)
local Signal = require(ReplicatedStorage.Shared.Util.Signal)

export type ProfileData = {
	Town: any, -- what TownSim.Export made; nil = never had a town
	SavedAt: number, -- os.time() when Town was exported
}

type Profile = {
	Player: Player,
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
	Priority = 5,
	ProfileLoaded = Signal.new(), -- (player: Player, data: ProfileData?); connect in Init
	-- Called with a player whose profile is about to be written, to put the newest things into it. Must not yield.
	BeforeSave = nil :: ((player: Player, data: ProfileData) -> ())?,
	-- Called once before the last save of a player, ahead of BeforeSave. Must not yield or fail.
	BeforeClose = nil :: ((player: Player) -> ())?,
}

local profiles: { [Player]: Profile } = {}
local closing: { [number]: Profile } = {} -- by UserId: players who left and whose final save isn't stored yet
local loading: { [Player]: boolean } = {}
local gone: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local store: DataStore? = nil
local shuttingDown = false

local function keyFor(userId: number): string
	return `Player_{userId}`
end

local function isHere(player: Player): boolean
	return player.Parent ~= nil and not gone[player]
end

-- Writing --------------------------------------------------------------------------------------------------

local function writeOnce(activeStore: DataStore, profile: Profile, release: boolean): WriteResult
	local outcome: WriteResult = "Error"
	local ok, problem = pcall(function()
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
		warn(`[ProfileService] saving {profile.Name} failed: {problem}`)
		return "Error"
	end
	return outcome
end

-- Waits before the next try. Leaving cuts the wait short, and a closing server has no time for long ones.
local function backOff(profile: Profile, attempt: number)
	local wasClosing = profile.Closing
	local started = os.clock()
	while profile.Closing == wasClosing do
		local longest = if shuttingDown then 2 else SaveConfig.SaveBackoffMaxSeconds
		if os.clock() - started >= math.min(2 ^ attempt, longest) then
			return
		end
		task.wait(0.25)
	end
end

local function finish(profile: Profile)
	profile.Closed = true
	if closing[profile.UserId] == profile then
		closing[profile.UserId] = nil
	end
end

-- Settles every open save request of one profile. Only one of these runs per profile.
local function runWriter(profile: Profile)
	local activeStore = store
	if activeStore == nil or profile.Writing or profile.Closed then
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
			if release then
				finish(profile)
			elseif not profile.Closing and profile.Requested == request then
				break
			end
		elseif result == "Lost" then
			warn(`[ProfileService] another server took over {profile.Name}'s save; this copy is not written`)
			profile.Lost = true
			finish(profile)
		else
			attempt += 1
			if not profile.Closing and attempt >= SaveConfig.SaveAttempts then
				-- Includes requests made while this one was trying; the next autosave tries again.
				profile.Failed = profile.Requested
				break
			end
			backOff(profile, attempt)
		end
	end
	profile.Writing = false
end

local function requestSave(profile: Profile): number
	local collect = ProfileService.BeforeSave
	if collect then
		local ok, problem = pcall(collect, profile.Player, profile.Data)
		if not ok then
			warn(`[ProfileService] {profile.Name}'s newest progress is missing from this save: {problem}`)
		end
	end
	profile.Requested += 1
	task.spawn(runWriter, profile)
	return profile.Requested
end

local function closeProfile(profile: Profile)
	if profile.Closing then
		return
	end
	if profiles[profile.Player] == profile then
		profiles[profile.Player] = nil
	end
	if profile.Closed then
		return -- another server took this save over; there is nothing left to write
	end
	local settle = ProfileService.BeforeClose
	if settle then
		settle(profile.Player)
	end
	profile.Closing = true
	closing[profile.UserId] = profile
	requestSave(profile)
end

-- Loading --------------------------------------------------------------------------------------------------

type SeenLock = { Token: string, Time: number, Since: number }

type Claim = {
	Data: ProfileData?,
	Unreadable: boolean, -- there is a record, but not one this game wrote
	Seen: SeenLock?, -- the lock that is in the way
}

-- Tries once to take the save.
--
-- A lock that has run out usually means a crash, but after a long outage its server may be alive and about to store the
-- player's last progress. So an expired lock is only taken after it stood unchanged for longer than that server can
-- pause between two tries.
local function claim(activeStore: DataStore, player: Player, token: string, seen: SeenLock?): Claim
	local blocking: SeenLock? = nil
	local unreadable = false
	local ok, result = pcall(function()
		return activeStore:UpdateAsync(keyFor(player.UserId), function(old: any): (any, any)
			local now = os.time()
			blocking = nil
			-- Read inside the transform, which may run again with a newer record.
			unreadable = old ~= nil and (type(old) ~= "table" or type(old.Data) ~= "table")
			if unreadable then
				return nil, nil
			end
			local lock = old and old.Lock
			if lock and lock.Token ~= token then
				local since = os.clock()
				if seen and seen.Token == lock.Token and seen.Time == lock.Time then
					since = seen.Since
				end
				local expired = now - lock.Time >= SaveConfig.SessionLockSeconds
				local abandoned = os.clock() - since > SaveConfig.SaveBackoffMaxSeconds + 5
				if not (expired and abandoned) then
					blocking = { Token = lock.Token, Time = lock.Time, Since = since }
					return nil, nil
				end
			end
			return {
				Data = if old then old.Data else { SavedAt = 0 },
				Lock = { Token = token, Time = now },
			}, { player.UserId }
		end)
	end)
	if not ok then
		warn(`[ProfileService] loading {player.Name} failed: {result}`)
		return { Data = nil, Unreadable = false, Seen = seen }
	end
	if unreadable or blocking or result == nil then
		return { Data = nil, Unreadable = unreadable, Seen = blocking }
	end
	local data = (result :: any).Data
	if type(data.SavedAt) ~= "number" then
		data.SavedAt = 0
	end
	return { Data = data, Unreadable = false, Seen = nil }
end

-- Yields until the save is open. nil when it can't be, or when nobody waits for it any more.
local function load(player: Player, token: string): ProfileData?
	local activeStore = store
	if activeStore == nil then
		ProfileService.ProfileLoaded:Fire(player, nil)
		return nil
	end
	local deadline = os.clock() + SaveConfig.LoadTimeoutSeconds
	local waiting = true
	local seen: SeenLock? = nil
	while isHere(player) and not shuttingDown do
		-- After a quick rejoin the last visit may still be saving here; reading now would bring back older data.
		if closing[player.UserId] == nil then
			local result = claim(activeStore, player, token, seen)
			if result.Data then
				return result.Data
			end
			seen = result.Seen
			if result.Unreadable then
				warn(`[ProfileService] {player.Name}'s record is not one of ours; it is left as it is`)
				if waiting and isHere(player) then
					ProfileService.ProfileLoaded:Fire(player, nil)
				end
				return nil
			end
		end
		if waiting and os.clock() >= deadline and isHere(player) then
			waiting = false
			ProfileService.ProfileLoaded:Fire(player, nil)
		end
		task.wait(SaveConfig.LoadRetrySeconds)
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
		return
	end
	local profile: Profile = {
		Player = player,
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
	if not isHere(player) or shuttingDown then
		closeProfile(profile) -- left while loading: hand the lock straight back
		return
	end
	profiles[player] = profile
	ProfileService.ProfileLoaded:Fire(player, data)
end

-- Opens the data store. nil where there is none to be had: an unpublished place, or Studio without access to it.
local function openStore(): DataStore?
	if game.PlaceId == 0 then
		warn("[ProfileService] this place is not published, so nothing is saved")
		return nil
	end
	local studio = RunService:IsStudio()
	local name = SaveConfig.DataStoreName .. (if studio then SaveConfig.StudioStoreSuffix else "")
	local ok, result = pcall(function()
		local opened = DataStoreService:GetDataStore(name)
		if studio then
			opened:GetAsync("Probe")
		end
		return opened
	end)
	if ok then
		return result
	end
	warn(`[ProfileService] no data store access, so nothing is saved: {result}`)
	return nil
end

-- Public ---------------------------------------------------------------------------------------------------

-- The player's live data, or nil while it can't be saved. Change it directly; autosave picks it up.
function ProfileService:GetData(player: Player): ProfileData?
	local profile = profiles[player]
	return if profile and not profile.Closed then profile.Data else nil
end

-- Yields until everything changed before this call is stored. False means it is not (yet) safe.
function ProfileService:Save(player: Player): boolean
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

-- Everything here instead of in Init, because asking for the store may yield and the other services must not wait.
function ProfileService:Start()
	Players.PlayerRemoving:Connect(function(player: Player)
		gone[player] = true
		local profile = profiles[player]
		if profile then
			closeProfile(profile)
		end
	end)
	game:BindToClose(function()
		shuttingDown = true
		for _, profile in table.clone(profiles) do
			closeProfile(profile)
		end
		local deadline = os.clock() + SaveConfig.ShutdownWaitSeconds
		while (next(closing) ~= nil or next(loading) ~= nil) and os.clock() < deadline do
			task.wait(0.1)
		end
	end)

	store = openStore()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	while true do
		task.wait(SaveConfig.AutosaveSeconds)
		for player, profile in table.clone(profiles) do
			if profile.Lost then
				-- Someone else owns this save now. Playing on would only lose what happens next.
				profiles[player] = nil
				player:Kick("Your town was opened on another server. Please rejoin.")
			elseif not profile.Closing then
				requestSave(profile)
			end
		end
	end
end

return ProfileService
