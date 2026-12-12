--!strict
-- 2-player trade regression test (not part of the Rojo build).
-- Install as ServerScriptService.__TradeTest + StarterPlayerScripts.__TestClient (tests/TestClient.client.luau),
-- then: game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, "TradeTest")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StudioTestService = game:GetService("StudioTestService")

local okArgs, args = pcall(function()
	return StudioTestService:GetTestArgs()
end)
if not okArgs or (args ~= "TradeTest" and args ~= "TradeTestUI") then
	return
end
-- "TradeTestUI" pauses with offers on the table so the panel can be inspected/screenshotted.
local pauseForUI = args == "TradeTestUI"

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local DataService = require(Services.DataService) :: any
local PlotService = require(Services.PlotService) :: any
local TradeService = require(Services.TradeService) :: any
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig) :: any

local results: { string } = {}
local function check(name: string, condition: boolean)
	local line = (if condition then "PASS " else "FAIL ") .. name
	table.insert(results, line)
	print("[TradeTest]", line)
end

local reports: { [Player]: any } = {}
local diag = Instance.new("RemoteEvent")
diag.Name = "__TestDiag"
diag.Parent = ReplicatedStorage
diag.OnServerEvent:Connect(function(player: Player, report: any)
	reports[player] = report
end)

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

local function fire(player: Player, remote: string, ...: any)
	command({ UserId = player.UserId, Action = "Fire", Remote = remote, Args = { ... } })
end

local function has(player: Player, id: string): boolean
	for _, record in DataService:GetData(player).Inventory do
		if record.Id == id then
			return true
		end
	end
	return false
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
local dataA, dataB = DataService:GetData(a), DataService:GetData(b)
table.insert(dataA.Inventory, { Id = "a1", SeedId = "Cloudberry" })
table.insert(dataA.Inventory, { Id = "a2", SeedId = "Frostfern" })
table.insert(dataB.Inventory, { Id = "b1", SeedId = "Puffbud", Mutation = "Gilded" })

local function standTogether()
	local rootA = PlotService:CharacterRoot(a)
	b.Character:PivotTo(rootA.CFrame * CFrame.new(4, 0, 0))
	task.wait(0.6)
end

local function startTrade(): boolean
	standTogether()
	command({ UserId = a.UserId, Action = "HoldTradePrompt", Target = b.UserId })
	task.wait(0.8)
	fire(b, "TradeRespond", a.UserId, true)
	return waitFor(function()
		return TradeService:IsTrading(a) and TradeService:IsTrading(b)
	end, 3)
end

-- 1. Normal trade
check("invite + accept opens a trade", startTrade())
fire(a, "TradeOffer", { "a1", "a2" })
fire(b, "TradeOffer", { "b1" })
if pauseForUI then
	task.wait(30)
end
-- Both clients should be showing the Trade panel with the offers.
command({ UserId = a.UserId, Action = "ReportUI" })
command({ UserId = b.UserId, Action = "ReportUI" })
waitFor(function()
	return reports[a] ~= nil and reports[b] ~= nil
end, 3)
for _, player in { a, b } do
	local report = reports[player] or {}
	check(`{player.Name} sees the Trade panel`, report.PanelVisible == true and report.Title == "Trade")
	check(`{player.Name} panel lists offers + bag (rows={report.Rows})`, (report.Rows or 0) >= 3)
	check(`{player.Name} has no client errors`, report.Errors ~= nil and #report.Errors == 0)
	if report.Errors and #report.Errors > 0 then
		table.insert(results, "  errors: " .. table.concat(report.Errors, " || "))
	end
end
fire(a, "TradeAccept", true)
fire(b, "TradeAccept", true)
waitFor(function()
	return not TradeService:IsTrading(a)
end, GameConfig.TradeCountdownSeconds + 3)
check("A received B's Sprout", has(a, "b1"))
check("B received A's Sprouts", has(b, "a1") and has(b, "a2"))
check("A no longer has what they gave", not has(a, "a1") and not has(a, "a2"))
check("B no longer has what they gave", not has(b, "b1"))

-- 2. Changing the offer during the countdown stops the swap
check("second trade opens", startTrade())
fire(a, "TradeOffer", { "b1" })
fire(b, "TradeOffer", { "a1" })
fire(a, "TradeAccept", true)
fire(b, "TradeAccept", true)
fire(a, "TradeOffer", {}) -- change during countdown
task.wait(GameConfig.TradeCountdownSeconds + 1)
check("offer change during countdown blocks the swap", has(a, "b1") and has(b, "a1") and TradeService:IsTrading(a))

-- 3. Offering someone else's Sprout is rejected (A tries to offer B's a1)
fire(a, "TradeOffer", { "a1" })
fire(b, "TradeOffer", {})
fire(a, "TradeAccept", true)
fire(b, "TradeAccept", true)
task.wait(GameConfig.TradeCountdownSeconds + 1)
check("can't offer Sprouts you don't own", has(b, "a1") and not has(a, "a1"))

-- 4. An offered Sprout disappearing mid-countdown → nothing moves
fire(a, "TradeOffer", { "b1" })
fire(b, "TradeOffer", { "a2" })
fire(a, "TradeAccept", true)
fire(b, "TradeAccept", true)
for i, record in dataA.Inventory do -- simulate selling it during the countdown
	if record.Id == "b1" then
		table.remove(dataA.Inventory, i)
		break
	end
end
task.wait(GameConfig.TradeCountdownSeconds + 1)
check("missing item = no partial transfer", has(b, "a2") and not has(a, "a2"))

-- 5. Walking apart cancels
local far = PlotService:GetPlot(b).Spawn
b.Character:PivotTo(far)
check(
	"walking apart cancels the trade",
	waitFor(function()
		return not TradeService:IsTrading(a) and not TradeService:IsTrading(b)
	end, 3)
)

-- 6. No trading right after a rebirth
dataA.LastRebirthAt = os.time()
task.wait(3.2) -- past the invite cooldown
check("a just-reborn gardener can't open a trade", not startTrade())
dataA.LastRebirthAt = os.time() - GameConfig.TradeLockoutAfterRebirthSeconds - 1
task.wait(3.2)
check("trading works again once the lockout has passed", startTrade())

local summary = table.concat(results, "\n")
print("[TradeTest] done\n" .. summary)
task.wait(1)
StudioTestService:EndTest(summary)
