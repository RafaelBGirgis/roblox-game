--!strict
-- 2-player steal regression test (not part of the Rojo build).
-- Install as ServerScriptService.__StealTest (Script) + StarterPlayerScripts.__StealTestClient (LocalScript),
-- set GameConfig.JoinShieldSeconds = 0 in the Studio copy, then from the command bar / a plugin:
--   game:GetService("StudioTestService"):ExecuteMultiplayerTestAsync(2, "StealTest")
-- It returns (and prints) one PASS/FAIL line per check.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StudioTestService = game:GetService("StudioTestService")

local okArgs, args = pcall(function()
	return StudioTestService:GetTestArgs()
end)
if not okArgs or args ~= "StealTest" then
	return
end

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")
local DataService = require(Services.DataService) :: any
local PlotService = require(Services.PlotService) :: any
local PedestalService = require(Services.PedestalService) :: any
local ShieldService = require(Services.ShieldService) :: any
local CombatService = require(Services.CombatService) :: any
local BountyService = require(Services.BountyService) :: any
local WorldService = require(Services.WorldService) :: any
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig) :: any

local results: { string } = {}
local diagRemote = Instance.new("RemoteEvent")
diagRemote.Name = "__StealTestDiag"
diagRemote.Parent = ReplicatedStorage
diagRemote.OnServerEvent:Connect(function(_player: Player, text: unknown)
	table.insert(results, "  client: " .. tostring(text))
end)
local function check(name: string, condition: boolean)
	local line = (if condition then "PASS " else "FAIL ") .. name
	table.insert(results, line)
	print("[StealTest]", line)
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

local function root(player: Player): BasePart
	return (player.Character :: Model):WaitForChild("HumanoidRootPart") :: BasePart
end

local function inventoryHas(player: Player, seedId: string): boolean
	for _, record in DataService:GetData(player).Inventory do
		if record.SeedId == seedId then
			return true
		end
	end
	return false
end

-- Wait for two loaded players with islands and characters.
waitFor(function()
	local ready = 0
	for _, player in Players:GetPlayers() do
		if DataService:GetData(player) and PlotService:GetPlot(player) and player.Character then
			ready += 1
		end
	end
	return ready >= 2
end, 60)
task.wait(3)

local players = Players:GetPlayers()
if #players < 2 then
	StudioTestService:EndTest(`FAIL setup: only {#players} player(s) joined`)
	return
end
table.sort(players, function(a, b)
	return (a:GetAttribute("PlotIndex") :: number) < (b:GetAttribute("PlotIndex") :: number)
end)
local victim, thief = players[1], players[2]
local victimPlot, thiefPlot = PlotService:GetPlot(victim), PlotService:GetPlot(thief)
local hubSpawn = (WorldService.HubSpawn :: SpawnLocation).CFrame * CFrame.new(0, 3, 0)

local victimData = DataService:GetData(victim)
victimData.Pedestals["1"] = { Id = "test-1", SeedId = "Cloudberry" }
victimData.Pedestals["2"] = { Id = "test-2", SeedId = "Puffbud", Mutation = "Gilded" }
victimData.Pedestals["3"] = { Id = "test-3", SeedId = "Mossling" }
PedestalService:RefreshPlayer(victim)
DataService:MarkDirty(victim)
victim.Character:PivotTo(hubSpawn) -- keep the owner away so they don't tag by accident
task.wait(1)
check("victim earns from placed Sprouts", PedestalService:IncomePerSecond(victim) > 0)

local function attemptSteal(pedestalIndex: number): boolean
	local column: BasePart = victimPlot.Pedestals[pedestalIndex]
	thief.Character:PivotTo(
		CFrame.lookAt(column.Position + victimPlot.Center.LookVector * 4 + Vector3.new(0, 2, 0), column.Position)
	)
	task.wait(0.6)
	ReplicatedStorage:SetAttribute("StealTestCmd", `{thief.UserId}|{victimPlot.Index}|{pedestalIndex}|{os.clock()}`)
	return waitFor(function()
		return thief:GetAttribute("Carrying") == true
	end, 6)
end

-- Moves the thief in a straight line at `speed` studs/s (root anchored so the client can't fight it).
local function flyThief(target: Vector3, speed: number)
	local thiefRoot = root(thief)
	thiefRoot.Anchored = true
	local start = thiefRoot.Position
	local distance = (target - start).Magnitude
	local steps = math.max(1, math.ceil(distance / speed / 0.1))
	for i = 1, steps do
		if thief:GetAttribute("Carrying") ~= true then
			break
		end
		thiefRoot.CFrame = CFrame.new(start:Lerp(target, i / steps))
		task.wait(0.1)
	end
	task.wait(0.4)
	thiefRoot.Anchored = false
end

-- 1. Steal + carry + deliver home
local incomeBefore = PedestalService:IncomePerSecond(victim)
local carrying = attemptSteal(1)
check("thief picks up an unshielded Sprout", carrying)
check(
	"carrier is marked for the victim's tracker",
	(thief.Character :: Model):GetAttribute("CarryingFrom") == victim.UserId
)
check("stolen pedestal stops earning", PedestalService:IncomePerSecond(victim) < incomeBefore)
local walkSpeed = (thief.Character :: Model):FindFirstChildOfClass("Humanoid").WalkSpeed
check("carrier is slowed", walkSpeed == GameConfig.CarryWalkSpeed)
if carrying then
	flyThief(thiefPlot.Spawn.Position, 30)
	waitFor(function()
		return thief:GetAttribute("Carrying") ~= true
	end, 3)
end
check("delivery moves the Sprout to the thief's bag", inventoryHas(thief, "Cloudberry"))
check("delivery removes it from the victim", victimData.Pedestals["1"] == nil)
check("a delivered steal makes the thief wanted", BountyService:Get(thief) >= GameConfig.BountyMin)
check("the wanted tag is on the thief", thief:GetAttribute("Bounty") == BountyService:Get(thief))
check(
	"thief speed restored",
	(thief.Character :: Model):FindFirstChildOfClass("Humanoid").WalkSpeed == GameConfig.NormalWalkSpeed
)

-- 2. Tagged by another player → Sprout flies home
task.wait(GameConfig.StealCooldownSeconds + 0.5)
carrying = attemptSteal(2)
check("second steal starts", carrying)
if carrying then
	victim.Character:PivotTo(root(thief).CFrame * CFrame.new(2, 0, 0))
	waitFor(function()
		return thief:GetAttribute("Carrying") ~= true
	end, 3)
end
check("tag makes the thief drop", thief:GetAttribute("Carrying") ~= true)
check("tagged Sprout stays with the victim", victimData.Pedestals["2"] ~= nil and not inventoryHas(thief, "Puffbud"))
victim.Character:PivotTo(hubSpawn)

-- 3. Teleport exploit → dropped, not delivered
task.wait(GameConfig.StealCooldownSeconds + 0.5)
carrying = attemptSteal(3)
check("third steal starts", carrying)
if carrying then
	thief.Character:PivotTo(thiefPlot.Spawn)
	task.wait(1)
end
check(
	"teleporting home drops instead of delivering",
	victimData.Pedestals["3"] ~= nil and not inventoryHas(thief, "Mossling")
)

-- 3b. A Gust from the owner blows the Sprout out of the thief's hands and it flies home
task.wait(GameConfig.StealCooldownSeconds + 0.5)
carrying = attemptSteal(2)
check("steal before the Gust starts", carrying)
if carrying then
	-- Outside tag range (6), inside Gust range (12), facing the thief.
	local thiefPosition = root(thief).Position
	local from = thiefPosition + victimPlot.Center.RightVector * 9
	victim.Character:PivotTo(CFrame.lookAt(from, Vector3.new(thiefPosition.X, from.Y, thiefPosition.Z)))
	task.wait(0.4)
	check("touch-tag hasn't fired from Gust range", thief:GetAttribute("Carrying") == true)
	local thiefCoinsBefore = DataService:GetData(thief).Coins
	local victimCoinsBefore = victimData.Coins
	local hits = CombatService:Gust(victim)
	task.wait(0.4)
	check("Gust hits the thief", hits == 1)
	check("Gust makes the thief drop", thief:GetAttribute("Carrying") ~= true)
	check(
		"gusted Sprout is back with the owner",
		victimData.Pedestals["2"] ~= nil and not inventoryHas(thief, "Puffbud")
	)
	check("thief is winded", CombatService:IsWinded(thief) == true)
	check("the Gust collected the bounty", BountyService:Get(thief) == 0)
	-- The hunter also earns pedestal income in this half second, so allow a few coins of drift.
	local thiefLost = thiefCoinsBefore - DataService:GetData(thief).Coins
	local hunterGained = victimData.Coins - victimCoinsBefore
	check(
		`bounty moved coins from thief to hunter, none created (lost {thiefLost}, gained {hunterGained})`,
		thiefLost > 0 and hunterGained >= thiefLost - 0.01 and hunterGained - thiefLost <= 25
	)
	check("a second Gust inside the cooldown is refused", CombatService:Gust(victim) == nil)
end
victim.Character:PivotTo(hubSpawn)

-- 4. Thornvine Snare foils the next steal and roots the thief
task.wait(GameConfig.StealCooldownSeconds + 0.5)
victimData.Snares["3"] = true
do
	local column: BasePart = victimPlot.Pedestals[3]
	thief.Character:PivotTo(
		CFrame.lookAt(column.Position + victimPlot.Center.LookVector * 4 + Vector3.new(0, 2, 0), column.Position)
	)
	task.wait(0.6)
	ReplicatedStorage:SetAttribute("StealTestCmd", `{thief.UserId}|{victimPlot.Index}|3|{os.clock()}`)
	task.wait(1.8)
end
local thiefHumanoid = (thief.Character :: Model):FindFirstChildOfClass("Humanoid") :: Humanoid
check("snared pedestal foils the steal", thief:GetAttribute("Carrying") ~= true)
check("snare roots the thief", thiefHumanoid.WalkSpeed == 0)
check("snare is used up", victimData.Snares["3"] == nil)
task.wait(GameConfig.SnareRootSeconds + 0.5)
check("thief is freed after the root", thiefHumanoid.WalkSpeed == GameConfig.NormalWalkSpeed)

-- 5. Shield blocks stealing
task.wait(GameConfig.StealCooldownSeconds + 0.5)
ShieldService:Activate(victim, true)
carrying = attemptSteal(3)
check("shielded island can't be stolen from", not carrying)

local summary = table.concat(results, "\n")
print("[StealTest] done\n" .. summary)
task.wait(1)
StudioTestService:EndTest(summary)
