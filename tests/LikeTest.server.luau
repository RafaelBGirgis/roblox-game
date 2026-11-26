--!strict
-- 2-player island like regression test (not part of the Rojo build).
-- Install as ServerScriptService.__LikeTest + StarterPlayerScripts.__TestClient (tests/TestClient.client.luau),
-- then: game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, "LikeTest")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StudioTestService = game:GetService("StudioTestService")

local okArgs, args = pcall(function()
	return StudioTestService:GetTestArgs()
end)
if not okArgs or args ~= "LikeTest" then
	return
end

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local DataService = require(Services.DataService) :: any
local PlotService = require(Services.PlotService) :: any
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig) :: any

local results: { string } = {}
local function check(name: string, condition: boolean)
	local line = (if condition then "PASS " else "FAIL ") .. name
	table.insert(results, line)
	print("[LikeTest]", line)
end

local function waitFor(predicate: () -> boolean, timeout: number): boolean
	local deadline = os.clock() + timeout
	while os.clock() < deadline do
		if predicate() then
			return true
		end
		task.wait(0.1)
	end
	return predicate()
end

local function command(tbl: { [string]: any })
	tbl.Nonce = os.clock()
	ReplicatedStorage:SetAttribute("TestCmd", HttpService:JSONEncode(tbl))
	task.wait(0.4)
end

waitFor(function()
	local ready = 0
	for _, player in Players:GetPlayers() do
		if DataService:GetData(player) and PlotService:GetPlot(player) and player.Character then
			ready += 1
		end
	end
	return ready >= 2
end, 90)
task.wait(3)
local players = Players:GetPlayers()
if #players < 2 then
	StudioTestService:EndTest(`FAIL setup: only {#players} player(s) joined`)
	return
end
local a, b = players[1], players[2]
local dataA = DataService:GetData(a)
local plotA, plotB = PlotService:GetPlot(a), PlotService:GetPlot(b)

local function holdLike(player: Player, plot: any)
	player.Character:PivotTo(plot.LikePost.CFrame * CFrame.new(0, -2, -4))
	task.wait(0.6)
	command({
		UserId = player.UserId,
		Action = "HoldPrompt",
		Path = { "World", "Islands", plot.Model.Name, "LikePost", "LikePrompt" },
	})
	task.wait(plot.LikePost.LikePrompt.HoldDuration + 0.8)
end

local coins0 = dataA.Coins
holdLike(b, plotA)
check("visitor can like an island", dataA.Likes == 1)
check("owner earns the like reward", dataA.Coins - coins0 == GameConfig.LikeRewardCoins)
check("sign shows the like count", string.find(plotA.SignLabel.Text, "♥ 1", 1, true) ~= nil)

holdLike(b, plotA)
check("second like the same day is refused", dataA.Likes == 1)

holdLike(a, plotA)
check("owner can't like their own island", dataA.Likes == 1)

-- Prompt bypass from far away (server must check distance)
b.Character:PivotTo(plotB.Spawn)
task.wait(0.5)
dataA.Likes = 0
DataService:GetData(b).LikesGiven = {}
command({
	UserId = b.UserId,
	Action = "HoldPrompt",
	Path = { "World", "Islands", plotA.Model.Name, "LikePost", "LikePrompt" },
})
task.wait(1.5)
check("liking from another island is refused", dataA.Likes == 0)

local summary = table.concat(results, "\n")
print("[LikeTest] done\n" .. summary)
task.wait(1)
StudioTestService:EndTest(summary)
