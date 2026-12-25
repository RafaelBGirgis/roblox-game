--!strict
-- BoardService: the global boards in KitConfig.Boards (all time, this week, today) plus "Best" in the player list.
-- Scores wait in memory and are written with each refresh, so quick runs cost one write a minute, not one each.
-- A stored score is only ever replaced by a better one. Drawing a board is the game's job: read Top or listen to Changed.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local KitConfig = require(Shared.Config.KitConfig)
local Period = require(Shared.Period)
local RunCheck = require(Shared.RunCheck)
local Signal = require(Shared.Util.Signal)

export type Entry = { UserId: number, Name: string, Score: number }

local BoardService = {
	Changed = Signal.new(), -- (boardId: string, entries: { Entry })
}

local ProfileService: any
local RoundService: any
local tops: { [string]: { Entry } } = {}
local names: { [number]: string } = {}
-- Store name -> UserId -> score. The name includes the day or week, so a score counts for when it was made.
local pending: { [string]: { [number]: number } } = {}

local function better(a: number, b: number?): boolean
	return RunCheck.IsBetter(a, b, KitConfig.LowerIsBetter)
end

local function currentStoreName(definition: KitConfig.BoardDefinition): string
	return ProfileService:StoreName(Period.StoreName(definition.StoreName, definition.Period, os.time()))
end

local function nameFor(userId: number): string
	local known = names[userId]
	if known then
		return known
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if not ok then
		return "Player" -- not remembered, so the next refresh asks again
	end
	names[userId] = name
	return name
end

local function submit(userId: number, score: number, onlyAllTime: boolean?)
	for _, definition in KitConfig.Boards do
		if onlyAllTime and definition.Period ~= "AllTime" then
			continue
		end
		local storeName = currentStoreName(definition)
		local scores = pending[storeName] or {}
		pending[storeName] = scores
		if better(score, scores[userId]) then
			scores[userId] = score
		end
	end
end

local function writeStore(storeName: string, scores: { [number]: number })
	for userId, score in table.clone(scores) do
		local ok, err = pcall(function()
			local ordered = DataStoreService:GetOrderedDataStore(storeName)
			ordered:UpdateAsync(tostring(userId), function(old: any): any
				return if better(score, old) then score else nil
			end)
		end)
		if not ok then
			warn(`[BoardService] saving a score failed, will retry: {err}`)
		elseif scores[userId] == score then -- a better run may have finished meanwhile
			scores[userId] = nil
		end
	end
	if next(scores) == nil and pending[storeName] == scores then
		pending[storeName] = nil
	end
end

-- Writes the boards side by side and returns when all of them had their turn.
local function writePending()
	local running = 0
	for storeName, scores in table.clone(pending) do
		running += 1
		task.spawn(function()
			writeStore(storeName, scores)
			running -= 1
		end)
	end
	while running > 0 do
		task.wait()
	end
end

-- Without data stores (Studio, unpublished) the boards rank the scores made on this server.
local function localEntries(definition: KitConfig.BoardDefinition): { Entry }
	local entries: { Entry } = {}
	for userId, score in pending[currentStoreName(definition)] or {} do
		table.insert(entries, { UserId = userId, Name = nameFor(userId), Score = score })
	end
	table.sort(entries, function(a: Entry, b: Entry): boolean
		return better(a.Score, b.Score)
	end)
	return entries
end

local function readBoard(boardId: string, definition: KitConfig.BoardDefinition)
	local entries: { Entry } = {}
	if ProfileService.Persistent then
		local ok, page = pcall(function(): any
			local ordered = DataStoreService:GetOrderedDataStore(currentStoreName(definition))
			return ordered:GetSortedAsync(KitConfig.LowerIsBetter, KitConfig.BoardSize):GetCurrentPage()
		end)
		if not ok then
			warn(`[BoardService] reading {boardId} failed: {page}`)
			return -- keep showing the last good board
		end
		for _, item in page do
			local userId = tonumber(item.key)
			if userId then
				table.insert(entries, { UserId = userId, Name = nameFor(userId), Score = item.value })
			end
		end
	else
		entries = localEntries(definition)
	end
	tops[boardId] = entries
	BoardService.Changed:Fire(boardId, entries)
end

local function refresh()
	if ProfileService.Persistent then
		writePending()
	end
	for boardId, definition in KitConfig.Boards do
		readBoard(boardId, definition)
	end
end

-- Shown from the first finished run on, so nobody is listed with a best of 0 they never scored.
local function showInPlayerList(player: Player, best: number?)
	if best == nil then
		return
	end
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild("Best")
	if value and value:IsA("IntValue") then
		value.Value = best
	elseif stats == nil then
		local folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		local created = Instance.new("IntValue")
		created.Name = "Best"
		created.Value = best
		created.Parent = folder
		folder.Parent = player
	end
end

-- The latest entries of a board, best first. Empty until the first refresh.
function BoardService.Top(_self: any, boardId: string): { Entry }
	return tops[boardId] or {}
end

function BoardService.Init(_self: any, services: any)
	ProfileService = services.ProfileService
	RoundService = services.RoundService
	ProfileService.ProfileLoaded:Connect(function(player: Player, data: any)
		names[player.UserId] = player.Name
		showInPlayerList(player, data.Best)
		if data.Best then
			submit(player.UserId, data.Best, true) -- repairs the board if a crash lost the score on its way there
		end
	end)
	RoundService.Finished:Connect(function(player: Player, result: any)
		submit(player.UserId, result.Score)
		showInPlayerList(player, result.Best)
	end)
end

function BoardService.Start(_self: any)
	game:BindToClose(function()
		if ProfileService.Persistent then
			local deadline = os.clock() + KitConfig.BoardShutdownSeconds
			while next(pending) ~= nil and os.clock() < deadline do
				writePending()
				task.wait(1)
			end
		end
	end)
	while true do
		refresh()
		task.wait(KitConfig.BoardRefreshSeconds)
	end
end

return BoardService
