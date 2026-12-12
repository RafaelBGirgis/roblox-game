--!strict
-- BotService: computer-controlled gardeners for quiet servers (tuning in BotConfig).
-- * Population: bots top the server up to BotConfig.TargetPopulation while at least one real player is
--   online, keep some islands free for joiners, and leave as real players arrive.
-- * A bot is a BotPlayer stand-in with an in-memory profile (DataService:AddBot) and a real character.
--   It plays through the same service calls a player's actions reach: walk to a soil tile and plant,
--   harvest, place Sprouts on pedestals, buy upgrades, sell spares.
-- * Defence: a bot at home runs at a thief carrying its Sprout (StealService lets bots tag).
-- * Raids: now and then a bot glides to another island, takes a Sprout and glides home slowly; tagging
--   it sends the Sprout back, exactly as with a player.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BotConfig = require(Shared.Config.BotConfig)
local DecorConfig = require(Shared.Config.DecorConfig)
local GameConfig = require(Shared.Config.GameConfig)
local SeedConfig = require(Shared.Config.SeedConfig)
local UpgradeConfig = require(Shared.Config.UpgradeConfig)
local Economy = require(Shared.Economy)
local Types = require(Shared.Types)
local BotPlayer = require(script.Parent.Parent.Util.BotPlayer)

local BotService = {}

local DataService: any
local PlotService: any
local FarmService: any
local PedestalService: any
local StealService: any
local ShieldService: any
local WorldService: any
local CombatService: any
local DecorService: any

type BotState = {
	Bot: any,
	Color: Color3,
	Active: boolean,
	NextRaidAt: number,
	WalkPhase: number,
}

local bots: { BotState } = {}
local folder: Folder
local nextUserId = -900_001
local lastRaidedAt: { [any]: number } = {} -- victim (player or bot) -> os.clock()

-- Helpers ---------------------------------------------------------------------------------------

local function rootOf(bot: any): BasePart?
	local character: Model? = bot.Character
	return if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

local function humanoidOf(bot: any): Humanoid?
	local character: Model? = bot.Character
	return if character then character:FindFirstChildOfClass("Humanoid") else nil
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

local function spawnCharacter(state: BotState, cframe: CFrame)
	local bot = state.Bot
	if bot.Character then
		bot.Character:Destroy()
	end
	local character = BotPlayer.BuildCharacter(bot, state.Color, cframe, BotConfig.WalkSpeed)
	character.Parent = folder
	bot.Character = character
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart
	pcall(function()
		root:SetNetworkOwner(nil) -- the server moves bots
	end)
	bot.CharacterAdded:Fire(character)
end

-- Walks to within reach of `position`. Jumps when blocked (soil frames, pedestals) and, as a last
-- resort, steps there directly so a bot can never get stuck for good.
local function walkTo(state: BotState, position: Vector3, reach: number?): boolean
	local bot = state.Bot
	local humanoid, root = humanoidOf(bot), rootOf(bot)
	if humanoid == nil or root == nil then
		return false
	end
	local wanted = reach or 4
	local deadline = os.clock() + 7
	local last = root.Position
	while state.Active and os.clock() < deadline do
		if flatDistance(root.Position, position) <= wanted then
			return true
		end
		humanoid:MoveTo(position)
		task.wait(0.25)
		if humanoid.Health <= 0 or root.Parent == nil then
			return false
		end
		if (root.Position - last).Magnitude < 0.4 then
			humanoid.Jump = true
		end
		last = root.Position
	end
	if not state.Active then
		return false
	end
	local character = bot.Character :: Model
	character:PivotTo(CFrame.new(position.X, root.Position.Y + 1, position.Z))
	return true
end

-- Glides in a shallow arc to `target` at `speed` studs/s (horizontal). Stops early if `keepGoing`
-- returns false.
local function glideTo(state: BotState, target: Vector3, speed: number, keepGoing: (() -> boolean)?)
	local bot = state.Bot
	local humanoid, root = humanoidOf(bot), rootOf(bot)
	if humanoid == nil or root == nil then
		return
	end
	local character = bot.Character :: Model
	local wing = Instance.new("Part")
	wing.Name = "BotGlider"
	wing.Size = Vector3.new(7, 0.25, 2.4)
	wing.Color = state.Color
	wing.Material = Enum.Material.Fabric
	wing.CanCollide = false
	wing.CanQuery = false
	wing.CanTouch = false
	wing.Massless = true
	wing.CFrame = root.CFrame * CFrame.new(0, 3.4, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = wing
	weld.Parent = wing
	wing.Parent = character

	root.Anchored = true
	local start = root.Position
	local flat = Vector3.new(target.X - start.X, 0, target.Z - start.Z)
	local duration = math.max(0.1, flat.Magnitude / speed)
	local facing = if flat.Magnitude > 0.1 then flat.Unit else root.CFrame.LookVector
	local elapsed = 0
	while state.Active and elapsed < duration and root.Parent do
		if keepGoing and not keepGoing() then
			break
		end
		elapsed += task.wait()
		local alpha = math.min(elapsed / duration, 1)
		local position = start:Lerp(target, alpha) + Vector3.new(0, math.sin(alpha * math.pi) * 16, 0)
		root.CFrame = CFrame.lookAt(position, position + facing)
	end
	if root.Parent then
		root.AssemblyLinearVelocity = Vector3.zero
		root.Anchored = false
	end
	wing:Destroy()
end

local function countKeys(t: { [any]: any }): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

-- Cheapest-first list of seeds a bot may buy (non-seasonal, within its tier).
local function affordableSeed(coins: number): string?
	local best: string? = nil
	local bestPrice = -1
	for _, seedId in SeedConfig.Order do
		local seed = SeedConfig.ById[seedId]
		if
			seed.Season == nil
			and seed.Price <= BotConfig.MaxSeedPrice
			and seed.Price <= coins * BotConfig.SeedBudgetFraction
			and seed.Price > bestPrice
		then
			best = seedId
			bestPrice = seed.Price
		end
	end
	return best
end

local function seedInBag(data: Types.ProfileData): string?
	local best: string? = nil
	local bestPrice = -1
	for seedId, count in data.Seeds do
		local seed = SeedConfig.ById[seedId]
		if count > 0 and seed and seed.Price > bestPrice then
			best = seedId
			bestPrice = seed.Price
		end
	end
	return best
end

-- Behaviour -------------------------------------------------------------------------------------

-- Runs at a thief carrying one of this bot's Sprouts. Returns true while chasing.
local function guard(state: BotState, plot: any): boolean
	local bot = state.Bot
	local humanoid = humanoidOf(bot)
	if humanoid == nil then
		return false
	end
	local targets: { any } = Players:GetPlayers()
	for _, other in bots do
		table.insert(targets, other.Bot)
	end
	for _, other in targets do
		local character: Model? = other.Character
		local otherRoot = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if
			other ~= bot
			and character
			and otherRoot
			and character:GetAttribute("CarryingFrom") == bot.UserId
			and flatDistance(otherRoot.Position, plot.Center.Position) <= BotConfig.GuardRange
		then
			humanoid:MoveTo(otherRoot.Position)
			-- In reach: turn to face the thief and Gust the Sprout out of their hands.
			local botRoot = rootOf(bot)
			if
				CombatService
				and botRoot
				and (otherRoot.Position - botRoot.Position).Magnitude <= GameConfig.GustRange * 0.8
			then
				local target = Vector3.new(otherRoot.Position.X, botRoot.Position.Y, otherRoot.Position.Z)
				if (target - botRoot.Position).Magnitude > 0.5 then
					botRoot.CFrame = CFrame.lookAt(botRoot.Position, target)
				end
				CombatService:Gust(bot)
			end
			return true
		end
	end
	return false
end

local function tend(state: BotState, plot: any, data: Types.ProfileData): boolean
	local bot = state.Bot
	local now = workspace:GetServerTimeNow()
	local unlocked = Economy.UnlockedSoil(data.Upgrades, data.Perks)

	-- 1. Harvest something ripe.
	for key, record in data.Soil do
		local index = tonumber(key)
		if index and index <= unlocked and now >= record.ReadyAt and #data.Inventory < GameConfig.MaxInventory then
			if walkTo(state, plot.SoilTiles[index].Position) then
				FarmService:Harvest(bot, index)
			end
			return true
		end
	end

	-- 2. Put a Sprout from the bag on a free pedestal; sell it if every pedestal is taken.
	local sprout = data.Inventory[1]
	if sprout then
		for index = 1, UpgradeConfig.TotalPedestals do
			if
				PedestalService:IsUnlocked(bot, index)
				and data.Pedestals[tostring(index)] == nil
				and not PedestalService:IsBeingStolen(plot, index)
			then
				if walkTo(state, plot.Pedestals[index].Position, 6) then
					PedestalService:Place(bot, index, sprout.Id)
				end
				return true
			end
		end
		table.remove(data.Inventory, 1)
		DataService:AddCoins(bot, Economy.SproutSellPrice(sprout, data.Perks))
		return true
	end

	-- 3. Plant on an empty tile, buying a seed first if the bag is empty.
	for index = 1, unlocked do
		if data.Soil[tostring(index)] == nil then
			local seedId = seedInBag(data)
			if seedId == nil then
				seedId = affordableSeed(data.Coins) or SeedConfig.Order[1]
				local price = SeedConfig.ById[seedId :: string].Price
				if not DataService:SpendCoins(bot, price) then
					return false -- broke: wait for pedestal income
				end
				data.Seeds[seedId :: string] = (data.Seeds[seedId :: string] or 0) + 1
			end
			if walkTo(state, plot.SoilTiles[index].Position) then
				FarmService:Plant(bot, index, seedId :: string)
			end
			return true
		end
	end

	-- 4. Upgrade when comfortably affordable (keeps enough coins back for seeds).
	for _, upgradeId in { "Soil", "Pedestals", "Growth" } do
		local level = (data.Upgrades :: any)[upgradeId] or 0
		local cost = Economy.UpgradeCost(upgradeId, level)
		if upgradeId == "Soil" and unlocked >= UpgradeConfig.TotalSoil then
			cost = nil
		end
		if cost and data.Coins >= cost * 1.5 and DataService:SpendCoins(bot, cost) then
			(data.Upgrades :: any)[upgradeId] = level + 1
			FarmService:RefreshPlayer(bot)
			PedestalService:RefreshPlayer(bot)
			return true
		end
	end
	return false
end

-- Picks an island worth raiding, or nil.
local function raidTarget(state: BotState): (any?, number?)
	local bot = state.Bot
	local clock = os.clock()
	local candidates: { { Plot: any, Index: number } } = {}
	for _, plot in PlotService:GetPlots() do
		local owner = plot.Owner
		if owner and owner ~= bot and not ShieldService:IsPlotShielded(plot) then
			local ownerData: Types.ProfileData? = DataService:GetData(owner)
			if
				ownerData
				and countKeys(ownerData.Pedestals) >= BotConfig.RaidMinVictimSprouts
				and clock - (lastRaidedAt[owner] or -math.huge) >= BotConfig.RaidVictimCooldown
			then
				for key in ownerData.Pedestals do
					local index = tonumber(key)
					if index and not PedestalService:IsBeingStolen(plot, index) then
						table.insert(candidates, { Plot = plot, Index = index })
						break
					end
				end
			end
		end
	end
	if #candidates == 0 then
		return nil, nil
	end
	local pick = candidates[math.random(1, #candidates)]
	return pick.Plot, pick.Index
end

local function raid(state: BotState, home: any)
	local bot = state.Bot
	local targetPlot, index = raidTarget(state)
	if targetPlot == nil or index == nil then
		return
	end
	lastRaidedAt[targetPlot.Owner] = os.clock()
	local column: BasePart = targetPlot.Pedestals[index]
	-- Land beside the pedestal, pause (the owner gets a visitor alert), then grab.
	glideTo(state, column.Position + Vector3.new(0, 4, 0) + targetPlot.Center.LookVector * 5, BotConfig.GlideSpeed)
	if not state.Active then
		return
	end
	walkTo(state, column.Position, 6)
	task.wait(BotConfig.RaidWindupSeconds)
	if state.Active and targetPlot.Owner ~= nil then
		StealService:TryStart(bot, targetPlot, index)
	end
	-- Home either way; slower while carrying, so the owner can catch up and tag.
	local carrying = StealService:IsCarrying(bot)
	local homePosition = home.Spawn.Position
	if carrying then
		glideTo(state, homePosition, BotConfig.CarryGlideSpeed, function()
			return StealService:IsCarrying(bot)
		end)
	end
	local root = rootOf(bot)
	if state.Active and root and not PlotService:IsOnPlot(home, root.Position) then
		glideTo(state, homePosition, BotConfig.GlideSpeed)
	end
end

local function wander(state: BotState, plot: any)
	local angle = math.random() * math.pi * 2
	local radius = math.random(6, GameConfig.IslandRadius - 12)
	local point = (plot.Center * CFrame.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)).Position
	walkTo(state, point, 5)
	task.wait(math.random(10, 30) / 10)
end

local function step(state: BotState)
	local bot = state.Bot
	local plot = PlotService:GetPlot(bot)
	local data: Types.ProfileData? = DataService:GetData(bot)
	if plot == nil or data == nil then
		return
	end
	-- Fell off, died or lost its character: back to the island.
	local humanoid, root = humanoidOf(bot), rootOf(bot)
	if
		humanoid == nil
		or root == nil
		or humanoid.Health <= 0
		or root.Position.Y < GameConfig.WorldHeight - GameConfig.VoidDepth + 10
	then
		StealService:Drop(bot, nil)
		spawnCharacter(state, plot.Spawn)
		return
	end
	if StealService:IsCarrying(bot) then
		return -- mid-raid bookkeeping is handled by raid()
	end
	if not PlotService:IsOnPlot(plot, root.Position) then
		glideTo(state, plot.Spawn.Position, BotConfig.GlideSpeed)
		return
	end
	if guard(state, plot) then
		return
	end
	if tend(state, plot, data) then
		return
	end
	if BotConfig.RaidEnabled and os.clock() >= state.NextRaidAt and #data.Inventory < GameConfig.MaxInventory then
		state.NextRaidAt = os.clock() + math.random(BotConfig.RaidIntervalMin, BotConfig.RaidIntervalMax)
		raid(state, plot)
		return
	end
	wander(state, plot)
end

-- Population ------------------------------------------------------------------------------------

local function seedIsland(bot: any, data: Types.ProfileData)
	data.Coins = math.random(BotConfig.StartCoinsMin, BotConfig.StartCoinsMax)
	data.Seeds = table.clone(BotConfig.StartSeeds)
	data.TutorialDone = true
	local count = math.random(BotConfig.StartSproutsMin, BotConfig.StartSproutsMax)
	for index = 1, math.min(count, UpgradeConfig.BasePedestals) do
		local pool = BotConfig.StartSproutPool
		data.Pedestals[tostring(index)] = {
			Id = HttpService:GenerateGUID(false),
			SeedId = pool[math.random(1, #pool)],
			Mutation = if math.random() < BotConfig.StartMutationChance then "Rainy" else nil,
		}
	end
	-- A few decorations so bot islands look lived in.
	local pieces = { "Rock", "Mushrooms", "FlowerBed", "Fence", "Lantern", "Topiary", "Bench", "Scarecrow", "Signpost" }
	local placed = 0
	for _ = 1, 40 do
		if placed >= BotConfig.DecorPieces then
			break
		end
		local angle = math.random() * math.pi * 2
		local radius = math.random(8, DecorConfig.MaxRadius)
		local x = math.round(math.cos(angle) * radius * 10) / 10
		local z = math.round(math.sin(angle) * radius * 10) / 10
		if DecorConfig.CanPlace(x, z) then
			placed += 1
			table.insert(data.Decor, {
				Id = HttpService:GenerateGUID(false),
				Piece = pieces[math.random(1, #pieces)],
				X = x,
				Z = z,
				Rot = math.random(0, 23) * 15,
				Scale = 1,
				Color = math.random(1, #DecorConfig.Palette),
			})
		end
	end
	if DecorService then
		DecorService:RefreshPlayer(bot)
	end
	FarmService:RefreshPlayer(bot)
	PedestalService:RefreshPlayer(bot)
end

local function addBot()
	local used: { [string]: boolean } = {}
	for _, state in bots do
		used[state.Bot.BotName] = true
	end
	local name: string? = nil
	for _, candidate in BotConfig.Names do
		if not used[candidate] then
			name = candidate
			break
		end
	end
	if name == nil then
		return
	end
	local bot = BotPlayer.new(nextUserId, name)
	nextUserId -= 1
	local state: BotState = {
		Bot = bot,
		Color = BotConfig.Colors[(#bots % #BotConfig.Colors) + 1],
		Active = true,
		NextRaidAt = os.clock() + math.random(BotConfig.RaidIntervalMin, BotConfig.RaidIntervalMax),
		WalkPhase = 0,
	}
	-- The character exists (anchored, out of the way) before the profile loads, so getting an island
	-- can move it to the spawn point like a player's.
	spawnCharacter(state, WorldService.HubCenter * CFrame.new(0, 60, 0))
	local startRoot = rootOf(bot)
	if startRoot then
		startRoot.Anchored = true
	end
	local data = DataService:AddBot(bot)
	task.wait() -- island assignment runs in its own thread
	local plot = PlotService:GetPlot(bot)
	if plot == nil then
		DataService:RemoveBot(bot)
		if bot.Character then
			bot.Character:Destroy()
		end
		return
	end
	table.insert(bots, state)
	spawnCharacter(state, plot.Spawn)
	seedIsland(bot, data)
	task.spawn(function()
		while state.Active do
			local ok, err = pcall(step, state)
			if not ok then
				warn(`[BotService] {bot.Name}: {err}`)
			end
			task.wait(BotConfig.ThinkSeconds)
		end
	end)
end

local function removeBot(state: BotState)
	state.Active = false
	local index = table.find(bots, state)
	if index then
		table.remove(bots, index)
	end
	local bot = state.Bot
	StealService:Drop(bot, nil)
	DataService:RemoveBot(bot) -- runs the same leave callbacks as a player (returns carried Sprouts)
	PlotService:Release(bot)
	bot.Parent = nil
	lastRaidedAt[bot] = nil
	if bot.Character then
		bot.Character:Destroy()
		bot.Character = nil
	end
end

local rebalancing = false

local function rebalance()
	if rebalancing then
		return -- adding a bot yields; never run two passes at once
	end
	rebalancing = true
	local real = #Players:GetPlayers()
	local wanted = 0
	if BotConfig.Enabled and real > 0 then
		wanted = math.clamp(BotConfig.TargetPopulation - real, 0, BotConfig.MaxBots)
	end
	while #bots > wanted do
		removeBot(bots[#bots])
	end
	while #bots < wanted and PlotService:FreePlotCount() > BotConfig.ReserveFreePlots do
		local before = #bots
		addBot()
		if #bots == before then
			break
		end
	end
	rebalancing = false
end

-- Rest pose of each limb joint (weak keys: entries vanish with the character).
local jointBase: { [Motor6D]: CFrame } = setmetatable({}, { __mode = "k" }) :: any

-- Leg and arm swing while a bot is walking (no animation assets).
local function animate(dt: number)
	for _, state in bots do
		local character: Model? = state.Bot.Character
		local humanoid = humanoidOf(state.Bot)
		local torso = character and character:FindFirstChild("Torso")
		if humanoid and torso then
			local moving = humanoid.MoveDirection.Magnitude > 0.1
			state.WalkPhase = if moving then state.WalkPhase + dt * 9 else 0
			local swing = math.sin(state.WalkPhase) * 0.7
			for name, sign in { ["Left Hip"] = 1, ["Right Hip"] = -1, ["Left Shoulder"] = -1, ["Right Shoulder"] = 1 } do
				local joint = torso:FindFirstChild(name)
				if joint and joint:IsA("Motor6D") then
					-- C0 replicates to clients (Motor6D.Transform does not).
					local base = jointBase[joint]
					if base == nil then
						base = joint.C0
						jointBase[joint] = base
					end
					joint.C0 = base * CFrame.Angles(swing * sign, 0, 0)
				end
			end
		end
	end
end

-- Public API ------------------------------------------------------------------------------------

-- The bots' stand-in player objects (StealService and VisitorService treat them like players).
function BotService.GetBots(_self: any): { any }
	local list = {}
	for _, state in bots do
		table.insert(list, state.Bot)
	end
	return list
end

function BotService.Init(_self: any, services: any)
	DataService = services.DataService
	PlotService = services.PlotService
	FarmService = services.FarmService
	PedestalService = services.PedestalService
	StealService = services.StealService
	ShieldService = services.ShieldService
	WorldService = services.WorldService
	CombatService = services.CombatService
	DecorService = services.DecorService
	folder = Instance.new("Folder")
	folder.Name = "Bots"
	folder.Parent = workspace
end

function BotService.Start(_self: any)
	Players.PlayerAdded:Connect(function()
		task.defer(rebalance)
	end)
	Players.PlayerRemoving:Connect(function()
		task.defer(rebalance)
	end)
	task.spawn(function()
		while true do
			local dt = task.wait(0.08)
			animate(dt)
		end
	end)
	while true do
		task.wait(5)
		rebalance()
	end
end

return BotService
