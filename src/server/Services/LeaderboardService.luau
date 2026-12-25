--!strict
-- LeaderboardService: global boards in the world, each backed by an OrderedDataStore.
-- * "Top Growers" on the hub (lifetime coins earned, highest first).
-- * "Fastest Racers" by the Sky Race post (best race time, lowest first; stored as centiseconds).
-- Without DataStore access each board ranks the players in this server instead.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Format = require(Shared.Util.Format)
local Types = require(Shared.Types)

type Entry = { Name: string, Value: number }

type Board = {
	Title: string,
	StoreName: string,
	Ascending: boolean, -- true = lowest value ranks first
	-- Stored value for a player, or nil to leave them off the board.
	Value: (data: Types.ProfileData) -> number?,
	Show: (value: number) -> string,
	Empty: string, -- shown when nobody is on the board yet
	Surface: SurfaceGui?,
	Store: OrderedDataStore?,
	Rows: { TextLabel },
	Written: { [number]: number }, -- last value saved per UserId, to skip unchanged writes
}

local LeaderboardService = {}

local DataService: any
local WorldService: any
local RaceService: any
local nameCache: { [number]: string } = {}
local boards: { Board } = {}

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

local function buildBoard(board: Board)
	local surface = board.Surface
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
	title.Text = board.Title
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
		board.Rows[i] = row
	end
end

local function render(board: Board, entries: { Entry })
	for i, row in board.Rows do
		local entry = entries[i]
		row.Text = if entry
			then `{i}. {entry.Name}  -  {board.Show(entry.Value)}`
			elseif i == 1 and #entries == 0 then board.Empty
			else ""
	end
end

local function localEntries(board: Board): { Entry }
	local entries: { Entry } = {}
	for player, data in DataService:LoadedPlayers() do
		local value = board.Value(data)
		if value then
			table.insert(entries, { Name = player.DisplayName, Value = value })
		end
	end
	table.sort(entries, function(a, b)
		return if board.Ascending then a.Value < b.Value else a.Value > b.Value
	end)
	return entries
end

local function refresh(board: Board)
	local store = board.Store
	if store == nil then
		render(board, localEntries(board))
		return
	end
	for player, data in DataService:LoadedPlayers() do
		local value = board.Value(data)
		if value and typeof(player) == "Instance" and board.Written[player.UserId] ~= value then
			local saved = pcall(function()
				store:SetAsync(tostring(player.UserId), value)
			end)
			if saved then
				board.Written[player.UserId] = value
			end
		end
	end
	local ok, pages = pcall(function()
		return store:GetSortedAsync(board.Ascending, GameConfig.LeaderboardSize)
	end)
	if not ok then
		warn(`[LeaderboardService] {board.Title}: GetSortedAsync failed: {pages}`)
		render(board, localEntries(board))
		return
	end
	local entries: { Entry } = {}
	for _, item in (pages :: DataStorePages):GetCurrentPage() do
		local userId = tonumber(item.key)
		if userId then
			table.insert(entries, { Name = nameFor(userId), Value = item.value })
		end
	end
	render(board, entries)
end

function LeaderboardService.Init(_self: any, services: any)
	DataService = services.DataService
	WorldService = services.WorldService
	RaceService = services.RaceService
end

function LeaderboardService.Start(_self: any)
	boards = {
		{
			Title = "Top Growers",
			StoreName = GameConfig.LeaderboardStoreName,
			Ascending = false,
			Value = function(data: Types.ProfileData): number?
				local earned = math.floor(data.TotalEarned)
				return if earned > 0 then earned else nil
			end,
			Show = function(value: number): string
				return Format.Number(value)
			end,
			Empty = "No growers yet - plant something!",
			Surface = WorldService.LeaderboardSurface,
			Store = nil,
			Rows = {},
			Written = {},
		},
		{
			Title = "Fastest Racers",
			StoreName = GameConfig.RaceLeaderboardStoreName,
			Ascending = true,
			Value = function(data: Types.ProfileData): number?
				-- Whole centiseconds (OrderedDataStores hold integers); players who never finished are left off.
				return if data.RaceBest > 0 then math.floor(data.RaceBest * 100 + 0.5) else nil
			end,
			Show = function(value: number): string
				return string.format("%.2fs", value / 100)
			end,
			Empty = "No times yet - be the first to finish!",
			Surface = if RaceService then RaceService.BoardSurface else nil,
			Store = nil,
			Rows = {},
			Written = {},
		},
	}
	for _, board in boards do
		buildBoard(board)
		if DataService.Persistent then
			local ok, result = pcall(function()
				return DataStoreService:GetOrderedDataStore(DataService:StoreName(board.StoreName))
			end)
			if ok then
				board.Store = result
			end
		end
	end
	Players.PlayerRemoving:Connect(function(player: Player)
		for _, board in boards do
			board.Written[player.UserId] = nil
		end
	end)
	local persistent = DataService.Persistent
	while true do
		for _, board in boards do
			if board.Surface then
				refresh(board)
			end
		end
		task.wait(if persistent then GameConfig.LeaderboardRefreshSeconds else 5)
	end
end

return LeaderboardService
