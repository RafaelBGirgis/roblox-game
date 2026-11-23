--!strict
-- LeaderboardService: global "Top Growers" board (lifetime coins earned) on the hub, backed by an
-- OrderedDataStore. Without DataStore access it ranks the players in this server instead.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Format = require(Shared.Util.Format)

type Entry = { Name: string, Value: number }

local LeaderboardService = {}

local DataService: any
local WorldService: any
local orderedStore: OrderedDataStore? = nil
local nameCache: { [number]: string } = {}
local rows: { TextLabel } = {}

local function nameFor(userId: number): string
	local cached = nameCache[userId]
	if cached then
		return cached
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		nameCache[userId] = player.DisplayName
		return player.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local result = if ok and name then name else "Grower"
	nameCache[userId] = result
	return result
end

local function buildBoard()
	local surface: SurfaceGui? = WorldService.LeaderboardSurface
	if surface == nil then
		return
	end
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(30, 42, 60)
	frame.BorderSizePixel = 0
	frame.Parent = surface
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.03, 0)
	padding.PaddingLeft = UDim.new(0.05, 0)
	padding.PaddingRight = UDim.new(0.05, 0)
	padding.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0.01, 0)
	layout.Parent = frame

	local title = Instance.new("TextLabel")
	title.LayoutOrder = 0
	title.Size = UDim2.fromScale(1, 0.13)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 220, 120)
	title.Text = "Top Growers"
	title.Parent = frame

	for i = 1, GameConfig.LeaderboardSize do
		local row = Instance.new("TextLabel")
		row.LayoutOrder = i
		row.Size = UDim2.fromScale(1, 0.075)
		row.BackgroundTransparency = 1
		row.Font = Enum.Font.GothamBold
		row.TextScaled = true
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextColor3 = if i == 1
			then Color3.fromRGB(255, 215, 90)
			elseif i == 2 then Color3.fromRGB(220, 225, 235)
			elseif i == 3 then Color3.fromRGB(235, 160, 100)
			else Color3.new(1, 1, 1)
		row.Text = ""
		row.Parent = frame
		rows[i] = row
	end
end

local function render(entries: { Entry })
	for i, row in rows do
		local entry = entries[i]
		row.Text = if entry then `{i}. {entry.Name}  -  {Format.Number(entry.Value)}` else ""
	end
end

local function localEntries(): { Entry }
	local entries: { Entry } = {}
	for player, data in DataService:LoadedPlayers() do
		table.insert(entries, { Name = player.DisplayName, Value = math.floor(data.TotalEarned) })
	end
	table.sort(entries, function(a, b)
		return a.Value > b.Value
	end)
	return entries
end

local function refresh()
	local activeStore = orderedStore
	if activeStore == nil then
		render(localEntries())
		return
	end
	for player, data in DataService:LoadedPlayers() do
		pcall(function()
			activeStore:SetAsync(tostring(player.UserId), math.floor(data.TotalEarned))
		end)
	end
	local ok, pages = pcall(function()
		return activeStore:GetSortedAsync(false, GameConfig.LeaderboardSize)
	end)
	if not ok then
		warn(`[LeaderboardService] GetSortedAsync failed: {pages}`)
		render(localEntries())
		return
	end
	local entries: { Entry } = {}
	for _, item in (pages :: DataStorePages):GetCurrentPage() do
		local userId = tonumber(item.key)
		if userId then
			table.insert(entries, { Name = nameFor(userId), Value = item.value })
		end
	end
	render(entries)
end

function LeaderboardService.Init(_self: any, services: any)
	DataService = services.DataService
	WorldService = services.WorldService
end

function LeaderboardService.Start(_self: any)
	buildBoard()
	if DataService.Persistent then
		local ok, result = pcall(function()
			return DataStoreService:GetOrderedDataStore(GameConfig.LeaderboardStoreName)
		end)
		if ok then
			orderedStore = result
		end
	end
	while true do
		refresh()
		task.wait(if orderedStore then GameConfig.LeaderboardRefreshSeconds else 5)
	end
end

return LeaderboardService
