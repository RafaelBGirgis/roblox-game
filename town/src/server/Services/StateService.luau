--!strict
-- Tells clients about every kingdom: whole when it appears, when a client is ready and every SendConfig.WholeSeconds;
-- in between only what changed (Shared/KingdomPatch). The services that own a kingdom call Show, Touch, Report and Hide.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KingdomPatch = require(ReplicatedStorage.Shared.KingdomPatch)
local KingdomTypes = require(ReplicatedStorage.Shared.KingdomTypes)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SendConfig = require(ReplicatedStorage.Shared.Config.SendConfig)

type KingdomState = KingdomTypes.KingdomState
type KingdomEvent = KingdomTypes.KingdomEvent

type Shown = {
	State: KingdomState,
	Owner: Player?, -- nil for a giant without a player
	Mine: KingdomPatch.Base,
	Theirs: KingdomPatch.Base,
	Events: { KingdomEvent }, -- that the others have not heard yet
	MineAt: number, -- when each was last sent
	TheirsAt: number,
	WholeAt: number,
}

local TICK = 0.25

local StateService = { Priority = 10 }

local shown: { [number]: Shown } = {}
local ready: { [Player]: boolean } = {} -- who listens; nobody else is sent anything

local function sendOthers(owner: Player?, name: string, ...: any)
	for player in ready do
		if player ~= owner then
			Remotes.FireClient(name, player, ...)
		end
	end
end

local function sendWhole(entry: Shown, now: number)
	entry.Mine = KingdomPatch.Base(entry.State, "Mine", now)
	entry.Theirs = KingdomPatch.Base(entry.State, "Theirs", now)
	entry.MineAt, entry.TheirsAt, entry.WholeAt = now, now, now
	-- Plans are nobody else's business
	local owner = entry.Owner
	if owner and ready[owner] then
		Remotes.FireClient("TownState", owner, KingdomPatch.Whole(entry.State))
	end
	sendOthers(owner, "TownState", KingdomPatch.Whole(KingdomPatch.Outside(entry.State)))
end

local function sendMine(entry: Shown, now: number, hurry: boolean)
	entry.MineAt = now
	local owner = entry.Owner
	if owner == nil or not ready[owner] then
		return
	end
	local patch = KingdomPatch.Diff(entry.Mine, entry.State, now, hurry)
	if patch then
		Remotes.FireClient("TownChange", owner, entry.State.TownId, patch)
	end
end

local function sendTheirs(entry: Shown, now: number)
	entry.TheirsAt = now
	local patch = KingdomPatch.Diff(entry.Theirs, entry.State, now)
	if patch then
		sendOthers(entry.Owner, "TownChange", entry.State.TownId, patch)
	end
	-- After the state, so that a client can look up the building an event is about
	if #entry.Events > 0 then
		sendOthers(entry.Owner, "TownEvents", entry.State.TownId, entry.Events)
		entry.Events = {}
	end
end

-- Shows a kingdom to everyone, or another state of one that is shown already.
function StateService:Show(state: KingdomState, owner: Player?)
	local now = os.clock()
	local before = shown[state.TownId]
	-- Whole states are big: spread them out over time
	local count = 0
	for _ in shown do
		count += 1
	end
	local entry: Shown = {
		State = state,
		Owner = owner,
		Mine = nil :: any,
		Theirs = nil :: any,
		Events = if before then before.Events else {},
		MineAt = now,
		TheirsAt = now,
		WholeAt = now,
	}
	shown[state.TownId] = entry
	sendWhole(entry, now)
	entry.WholeAt = now - (count * 7 % SendConfig.WholeSeconds)
end

-- Sends the kingdom's own player what changed, now. The others hear of it soon.
function StateService:Touch(townId: number)
	local entry = shown[townId]
	if entry then
		sendMine(entry, os.clock(), true)
	end
end

-- Sends events of the simulation, each after the change it is about.
function StateService:Report(townId: number, events: { KingdomEvent })
	local entry = shown[townId]
	if entry == nil or #events == 0 then
		return
	end
	table.move(events, 1, #events, #entry.Events + 1, entry.Events)
	local owner = entry.Owner
	if owner and ready[owner] then
		sendMine(entry, os.clock(), true)
		Remotes.FireClient("TownEvents", owner, townId, events)
	end
end

function StateService:Hide(townId: number)
	if shown[townId] then
		shown[townId] = nil
		sendOthers(nil, "TownRemoved", townId)
	end
end

function StateService:Start()
	Remotes.OnServerEvent("Ready", function(player: Player)
		if player.Parent ~= Players then
			return
		end
		ready[player] = true
		for _, entry in shown do
			local whole = if entry.Owner == player then entry.State else KingdomPatch.Outside(entry.State)
			Remotes.FireClient("TownState", player, KingdomPatch.Whole(whole))
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		ready[player] = nil
	end)

	while true do
		task.wait(TICK)
		local now = os.clock()
		for townId, entry in table.clone(shown) do
			-- One kingdom's trouble must not keep the others from being seen
			local ok, problem = pcall(function()
				if now - entry.WholeAt >= SendConfig.WholeSeconds then
					sendWhole(entry, now)
				end
				if now - entry.MineAt >= SendConfig.MineSeconds then
					sendMine(entry, now, false)
				end
				if now - entry.TheirsAt >= SendConfig.TheirsSeconds then
					sendTheirs(entry, now)
				end
			end)
			if not ok then
				warn(`[StateService] kingdom {townId}: {problem}`)
			end
		end
	end
end

return StateService
