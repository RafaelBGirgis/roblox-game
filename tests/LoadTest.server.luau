--!strict
-- Full-server load test (not part of the Rojo build).
-- Install as ServerScriptService.__LoadTest, then:
--   game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(8, "LoadTest")
-- Fills every island like a late-game player (max soil/pedestals, mixed Sprouts, all tiles growing),
-- forces weather so mutations re-render, then samples server frame time, network and memory for 30 s.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Stats = game:GetService("Stats")
local StudioTestService = game:GetService("StudioTestService")

local okArgs, args = pcall(function()
	return StudioTestService:GetTestArgs()
end)
if not okArgs or args ~= "LoadTest" then
	return
end

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local DataService = require(Services.DataService) :: any
local PlotService = require(Services.PlotService) :: any
local FarmService = require(Services.FarmService) :: any
local PedestalService = require(Services.PedestalService) :: any
local WeatherService = require(Services.WeatherService) :: any

local wanted = 8
local deadline = os.clock() + 150
while os.clock() < deadline do
	local ready = 0
	for _, player in Players:GetPlayers() do
		if DataService:GetData(player) and PlotService:GetPlot(player) then
			ready += 1
		end
	end
	if ready >= wanted then
		break
	end
	task.wait(1)
end
task.wait(5)

local players = Players:GetPlayers()
local seeds =
	{ "Puffbud", "Cloudberry", "Thunderleaf", "Sunpetal", "AuroraBloom", "CometCore", "Frostfern", "Moonmelon" }
local mutations = { nil, "Rainy", "Frostbitten", "Gilded", "Starlit" } :: { string? }
local now = os.time()
for p, player in players do
	local data = DataService:GetData(player)
	data.Upgrades = { Soil = 8, Pedestals = 8, Growth = 2, Sprite = 1 }
	for i = 1, 12 do
		data.Pedestals[tostring(i)] = {
			Id = `load-{p}-{i}`,
			SeedId = seeds[(i % #seeds) + 1],
			Mutation = mutations[(i % 5) + 1],
		}
		data.Soil[tostring(i)] = { SeedId = seeds[(i % #seeds) + 1], PlantedAt = now, ReadyAt = now + 60 + i * 5 }
	end
	for i = 1, 40 do
		table.insert(data.Inventory, { Id = `inv-{p}-{i}`, SeedId = seeds[(i % #seeds) + 1] })
	end
	-- Late-game cosmetics too: a theme, a glider skin and a companion per player.
	data.Index["Sunpetal|Normal"] = true
	data.Companion = "Sunpetal|Normal"
	data.ThemesOwned.Blossom = true
	data.Theme = "Blossom"
	FarmService:RefreshPlayer(player)
	PedestalService:RefreshPlayer(player)
	DataService:MarkDirty(player)
	player:LoadCharacter() -- respawn so the companion spawns
end
WeatherService:Force("Rain")
task.wait(3)

local frameTimes: { number } = {}
local connection = RunService.Heartbeat:Connect(function(dt: number)
	table.insert(frameTimes, dt)
end)
local sendSamples: { number } = {}
for _ = 1, 30 do
	task.wait(1)
	table.insert(sendSamples, Stats.DataSendKbps)
end
connection:Disconnect()

table.sort(frameTimes)
local sum = 0
for _, dt in frameTimes do
	sum += dt
end
local function percentile(list: { number }, p: number): number
	return list[math.max(1, math.ceil(#list * p))] or 0
end
local sendSum = 0
for _, kbps in sendSamples do
	sendSum += kbps
end
local parts = 0
for _, d in workspace:GetDescendants() do
	if d:IsA("BasePart") then
		parts += 1
	end
end

local summary = table.concat({
	`players={#players}`,
	string.format(
		"heartbeat avg=%.1fms p95=%.1fms max=%.1fms (fps~%.0f)",
		sum / #frameTimes * 1000,
		percentile(frameTimes, 0.95) * 1000,
		frameTimes[#frameTimes] * 1000,
		#frameTimes / 30
	),
	string.format(
		"server send avg=%.1f KB/s total (%.1f per player)",
		sendSum / #sendSamples,
		sendSum / #sendSamples / math.max(1, #players)
	),
	string.format("memory=%.0f MB parts=%d", Stats:GetTotalMemoryUsageMb(), parts),
}, "\n")
print("[LoadTest]\n" .. summary)
StudioTestService:EndTest(summary)
