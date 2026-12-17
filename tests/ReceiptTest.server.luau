--!strict
-- ReceiptTest: feeds simulated receipts to MonetizationService (no real purchase, no Robux).
-- Run it with enginetest.py (see tests/engine.json), or put this Script in ServerScriptService, call
-- StudioTestService:ExecutePlayModeAsync("ReceiptTest") from the command bar and read the returned summary.
-- The pass checks at the end expect the tester to own both game passes (the creator always does).
local StudioTestService = game:GetService("StudioTestService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local okArgs, args = pcall(function()
	return StudioTestService:GetTestArgs()
end)
if not okArgs or args ~= "ReceiptTest" then
	return
end

local Services = (ServerScriptService :: any).Server.Services
local Monetization = require(Services.MonetizationService) :: any
local DataService = require(Services.DataService) :: any
local ShieldService = require(Services.ShieldService) :: any
local PlotService = require(Services.PlotService) :: any
local MonetizationConfig = require((ReplicatedStorage :: any).Shared.Config.MonetizationConfig) :: any

local SHIELD = MonetizationConfig.Products.InstantShield.Id
local RESTOCK = MonetizationConfig.Products.SeedRestock.Id
local Granted = Enum.ProductPurchaseDecision.PurchaseGranted
local NotYet = Enum.ProductPurchaseDecision.NotProcessedYet

local out: { string } = {}
local function check(name: string, ok: boolean)
	table.insert(out, (if ok then "PASS " else "FAIL ") .. name)
end

local player = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
local started = os.clock()
while not (DataService:GetData(player) and PlotService:GetPlot(player)) and os.clock() - started < 40 do
	task.wait(0.2)
end
task.wait(3)
local data = DataService:GetData(player)
local plot = PlotService:GetPlot(player)
local id = "TEST-" .. tostring(os.time())
local before = #data.PurchaseIds

local first = Monetization:ProcessReceipt({ PlayerId = player.UserId, ProductId = SHIELD, PurchaseId = id })
check("Instant Shield receipt is granted", first == Granted)
check("the island shield is up", ShieldService:IsPlotShielded(plot) == true)
check("the purchase id is recorded once", #data.PurchaseIds == before + 1 and table.find(data.PurchaseIds, id) ~= nil)
local again = Monetization:ProcessReceipt({ PlayerId = player.UserId, ProductId = SHIELD, PurchaseId = id })
check(
	"the same receipt again is acknowledged but not granted twice",
	again == Granted and #data.PurchaseIds == before + 1
)
local unknown = Monetization:ProcessReceipt({ PlayerId = player.UserId, ProductId = 999, PurchaseId = id .. "-x" })
check("an unknown product is not granted", unknown == NotYet and table.find(data.PurchaseIds, id .. "-x") == nil)
local absent = Monetization:ProcessReceipt({ PlayerId = 1, ProductId = SHIELD, PurchaseId = id .. "-y" })
check("a receipt for a player who is not here waits", absent == NotYet)
local restock = Monetization:ProcessReceipt({ PlayerId = player.UserId, ProductId = RESTOCK, PurchaseId = id .. "-r" })
check("Personal Restock receipt is granted", restock == Granted and table.find(data.PurchaseIds, id .. "-r") ~= nil)
check("Double Income pass is recognised", Monetization:HasPass(player, "IncomeBoost") == true)
check("Extra Pedestal Row pass is recognised", Monetization:HasPass(player, "ExtraPedestals") == true)

local summary = table.concat(out, "\n")
print("[ReceiptTest]\n" .. summary)
StudioTestService:EndTest(summary)
