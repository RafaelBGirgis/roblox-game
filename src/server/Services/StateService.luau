--!strict
-- StateService: everything the client sees about its own player.
-- * leaderstats (Coins, Rebirths) for the player list.
-- * Player attributes Coins / IncomePerSecond (cheap, updated every income tick).
-- * A full PlayerState snapshot sent with the PlayerState remote whenever DataService.Dirty fires
--   (batched, at most ~6 per second per player). Other services add fields with AddProvider.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Util.Signal)
local Types = require(Shared.Types)
local Validate = require(Shared.Util.Validate)

type Provider = (player: Player, state: { [string]: any }) -> ()

local StateService = {
	ClientReady = Signal.new(), -- (player) the client's UI loaded and asked for a full refresh
}

local DataService: any
local providers: { Provider } = {}
local dirty: { [Player]: boolean } = {}

local function setLeaderstat(player: Player, name: string, value: number)
	local leaderstats = player:FindFirstChild("leaderstats")
	local stat = leaderstats and leaderstats:FindFirstChild(name)
	if stat and stat:IsA("IntValue") then
		stat.Value = math.floor(value)
	end
end

local function createLeaderstats(player: Player, data: Types.ProfileData)
	local existing = player:FindFirstChild("leaderstats")
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = math.floor(data.Coins)
	coins.Parent = folder
	local rebirths = Instance.new("IntValue")
	rebirths.Name = "Rebirths"
	rebirths.Value = data.Rebirths
	rebirths.Parent = folder
	folder.Parent = player
end

function StateService.AddProvider(_self: any, provider: Provider)
	table.insert(providers, provider)
end

function StateService.Build(_self: any, player: Player): { [string]: any }?
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil then
		return nil
	end
	local state: { [string]: any } = {
		Coins = data.Coins,
		Rebirths = data.Rebirths,
		Seeds = data.Seeds,
		Inventory = data.Inventory,
		Soil = data.Soil,
		Pedestals = data.Pedestals,
		Upgrades = data.Upgrades,
		Settings = data.Settings,
		TutorialDone = data.TutorialDone,
		Index = data.Index,
		TipsSeen = data.TipsSeen,
	}
	for _, provider in providers do
		local ok, err = pcall(provider, player, state)
		if not ok then
			warn(`[StateService] provider errored: {err}`)
		end
	end
	return state
end

function StateService.Push(self: any, player: Player)
	dirty[player] = nil
	local state = StateService.Build(self, player)
	if state then
		Remotes.FireClient("PlayerState", player, state)
	end
end

function StateService.Init(_self: any, services: any)
	DataService = services.DataService

	-- Everything here feeds a client; bots (stand-in players, see BotService) have none.
	DataService.ProfileLoaded:Connect(function(player: Player, data: Types.ProfileData)
		if typeof(player) ~= "Instance" then
			return
		end
		createLeaderstats(player, data)
		player:SetAttribute("Coins", data.Coins)
		dirty[player] = true
	end)
	DataService.CoinsChanged:Connect(function(player: Player, data: Types.ProfileData)
		if typeof(player) ~= "Instance" then
			return
		end
		player:SetAttribute("Coins", data.Coins)
		setLeaderstat(player, "Coins", data.Coins)
	end)
	DataService.Dirty:Connect(function(player: Player)
		if typeof(player) ~= "Instance" then
			return
		end
		local data = DataService:GetData(player)
		if data then
			setLeaderstat(player, "Rebirths", data.Rebirths)
		end
		dirty[player] = true
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		dirty[player] = nil
	end)
end

function StateService.Start(self: any)
	Remotes.OnServerEvent("RequestState", function(player: Player)
		if DataService:GetData(player) then
			dirty[player] = true
			StateService.ClientReady:Fire(player)
		end
	end)
	Remotes.OnServerEvent("SaveSettings", function(player: Player, changes: unknown)
		local data: Types.ProfileData? = DataService:GetData(player)
		if data == nil or typeof(changes) ~= "table" then
			return
		end
		local input = changes :: { [any]: any }
		local settings = data.Settings :: any
		for _, key in { "Music", "Sfx", "ShowTitles", "ReduceMotion" } do
			if Validate.Boolean(input[key]) then
				settings[key] = input[key]
			end
		end
		for _, key in { "MusicVolume", "SfxVolume" } do
			if Validate.Number(input[key], 0, 1) then
				settings[key] = input[key]
			end
		end
		if input.Scenery == "High" or input.Scenery == "Low" then
			settings.Scenery = input.Scenery
		end
		dirty[player] = true
	end)
	Remotes.OnServerEvent("TipSeen", function(player: Player, tipId: unknown)
		local data: Types.ProfileData? = DataService:GetData(player)
		-- Short alphanumeric ids only; cap how many we store.
		if data and Validate.String(tipId, 24) and string.match(tipId :: string, "^%w+$") then
			local count = 0
			for _ in data.TipsSeen do
				count += 1
			end
			if count < 50 then
				data.TipsSeen[tipId :: string] = true
			end
		end
	end)
	Remotes.OnServerEvent("TutorialDone", function(player: Player)
		local data: Types.ProfileData? = DataService:GetData(player)
		if data and not data.TutorialDone then
			data.TutorialDone = true
			dirty[player] = true
		end
	end)
	while true do
		task.wait(0.15)
		for player in dirty do
			if player.Parent then
				StateService.Push(self, player)
			else
				dirty[player] = nil
			end
		end
	end
end

return StateService
