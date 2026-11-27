--!strict
-- StealService: grabbing another player's unshielded Sprout and carrying it home.
-- * Hold the Steal prompt on an occupied pedestal of someone else's island (needs your own island,
--   a free bag slot, no shield on their island, not on cooldown).
-- * While carrying you walk slower and can't teleport. Any other player getting within TagDistance makes
--   you drop it; dying, falling into the void, leaving or the owner leaving also returns it.
-- * Reach your own island to keep it: it moves from the owner's data into your bag.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local SeedConfig = require(Shared.Config.SeedConfig)
local Remotes = require(Shared.Remotes)
local SproutModel = require(Shared.SproutModel)
local Types = require(Shared.Types)
local Signal = require(Shared.Util.Signal)

type Plot = any

type Carry = {
	Plot: Plot,
	Owner: Player,
	Index: number,
	Record: Types.SproutRecord,
	Visual: Model?,
	CheckPosition: Vector3?, -- anti-exploit: where the carrier was at CheckTime
	CheckTime: number,
}

local StealService = {
	Delivered = Signal.new(), -- (thief, owner, record) a stolen Sprout reached the thief's island
}

local DataService: any
local PlotService: any
local PedestalService: any
local ShieldService: any
local FunnelService: any
local IndexService: any
local AchievementService: any
local SnareService: any
local BotService: any
local CombatService: any

local carrying: { [Player]: Carry } = {}
local cooldownUntil: { [Player]: number } = {}

local function sproutName(record: Types.SproutRecord): string
	local seed = SeedConfig.ById[record.SeedId]
	return if seed then seed.DisplayName else "Sprout"
end

local function setCarryState(player: Player, carry: Carry?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.WalkSpeed = if carry then GameConfig.CarryWalkSpeed else GameConfig.NormalWalkSpeed
	end
	if character then
		character:SetAttribute("Carrying", carry ~= nil)
		-- Lets the victim's client point an arrow at whoever is carrying their Sprout.
		character:SetAttribute("CarryingFrom", if carry then carry.Owner.UserId else nil)
	end
	player:SetAttribute("Carrying", carry ~= nil)
end

local function attachVisual(player: Player, record: Types.SproutRecord): Model?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if character == nil or root == nil then
		return nil
	end
	local model = SproutModel.Build(record.SeedId, record.Mutation)
	model.Name = "CarriedSprout"
	model:ScaleTo(0.7)
	model:PivotTo(root.CFrame * CFrame.new(0, 3.2, 0))
	local body = model.PrimaryPart :: BasePart
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.Massless = true
			part.CanCollide = false
			if part ~= body then
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = body
				weld.Part1 = part
				weld.Parent = part
			end
		end
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = body
	weld.Parent = body
	model.Parent = character
	return model
end

local function finish(thief: Player, delivered: boolean, reason: string?)
	local carry = carrying[thief]
	if carry == nil then
		return
	end
	carrying[thief] = nil
	if carry.Visual then
		carry.Visual:Destroy()
	end
	setCarryState(thief, nil)
	cooldownUntil[thief] = os.clock() + GameConfig.StealCooldownSeconds

	if delivered then
		local thiefData: Types.ProfileData? = DataService:GetData(thief)
		if thiefData == nil or #thiefData.Inventory >= GameConfig.MaxInventory then
			delivered = false
		end
	end

	local record = PedestalService:EndSteal(carry.Plot, carry.Index, delivered)
	if delivered and record then
		local thiefData: Types.ProfileData = DataService:GetData(thief)
		table.insert(thiefData.Inventory, {
			Id = HttpService:GenerateGUID(false),
			SeedId = record.SeedId,
			Mutation = record.Mutation,
		})
		DataService:MarkDirty(thief)
		-- The Sprout just moved between two profiles; save both now rather than at separate autosaves.
		DataService:SaveTogether({ thief, carry.Owner })
		Remotes.FireClient("Notify", thief, `You stole a {sproutName(record)}! It's in your bag.`, "Good")
		if IndexService then
			IndexService:Discover(thief, record.SeedId, record.Mutation)
		end
		if AchievementService then
			AchievementService:Track(thief, "Steals", 1)
		end
		Remotes.FireClient("Effect", thief, "LevelUp")
		if carry.Owner.Parent then
			Remotes.FireClient("Notify", carry.Owner, `{thief.DisplayName} stole your {sproutName(record)}!`, "Bad")
		end
		if FunnelService then
			FunnelService:Step(thief, "FirstSteal")
		end
		StealService.Delivered:Fire(thief, carry.Owner, record)
	else
		if thief.Parent then
			Remotes.FireClient("Notify", thief, reason or "You dropped the Sprout - it flew back home.", "Bad")
		end
		if carry.Owner.Parent then
			Remotes.FireClient("Notify", carry.Owner, "Your Sprout is back on its pedestal!", "Good")
		end
	end
	DataService:MarkDirty(thief)
end

local function tryStart(thief: Player, plot: Plot, index: number)
	local owner: Player? = plot.Owner
	if owner == nil or owner == thief or carrying[thief] then
		return
	end
	if (cooldownUntil[thief] or 0) > os.clock() then
		Remotes.FireClient("Notify", thief, "Catch your breath before stealing again.", "Bad")
		return
	end
	if CombatService and CombatService:IsWinded(thief) then
		Remotes.FireClient("Notify", thief, "You're winded - wait a moment.", "Bad")
		return
	end
	if PlotService:GetPlot(thief) == nil then
		return
	end
	local column = plot.Pedestals[index]
	if column == nil or not PlotService:IsNear(thief, column) then
		return
	end
	if ShieldService:IsPlotShielded(plot) then
		Remotes.FireClient("Notify", thief, "That island is shielded!", "Bad")
		return
	end
	local thiefData: Types.ProfileData? = DataService:GetData(thief)
	if thiefData == nil or #thiefData.Inventory >= GameConfig.MaxInventory then
		Remotes.FireClient("Notify", thief, "Your bag is full!", "Bad")
		return
	end
	if SnareService and SnareService:TrySpring(plot, index, thief) then
		cooldownUntil[thief] = os.clock() + GameConfig.StealCooldownSeconds
		return
	end
	local record = PedestalService:BeginSteal(plot, index, thief)
	if record == nil then
		return
	end
	local thiefRoot = PlotService:CharacterRoot(thief)
	local carry: Carry = {
		Plot = plot,
		Owner = owner :: Player,
		Index = index,
		Record = record,
		Visual = nil,
		CheckPosition = if thiefRoot then thiefRoot.Position else nil,
		CheckTime = os.clock(),
	}
	carrying[thief] = carry
	carry.Visual = attachVisual(thief, record)
	setCarryState(thief, carry)
	DataService:MarkDirty(thief)
	Remotes.FireClient(
		"Notify",
		thief,
		`Got a {sproutName(record)}! Glide it back to your island - don't get tagged!`,
		"Good"
	)
	Remotes.FireClient("Effect", thief, "Pop")
	Remotes.FireClient(
		"Notify",
		owner :: Player,
		`{thief.DisplayName} is stealing your {sproutName(record)}! Tag them!`,
		"Bad"
	)
	Remotes.FireClient("Effect", owner :: Player, "Alarm")
end

-- Public API ------------------------------------------------------------------------------------

-- CombatService: a Gust from `hitter` blew the Sprout out of `thief`'s hands. The owner gets it
-- straight back; anyone else catches it and becomes the carrier (if they have an island, a free hand
-- and bag space). Returns "none" (thief wasn't carrying), "returned" or "snatched".
function StealService.Intercept(_self: any, thief: Player, hitter: Player): string
	local carry = carrying[thief]
	if carry == nil then
		return "none"
	end
	local hitterData: Types.ProfileData? = DataService:GetData(hitter)
	local canTake = hitter ~= carry.Owner
		and carrying[hitter] == nil
		and PlotService:GetPlot(hitter) ~= nil
		and hitterData ~= nil
		and #hitterData.Inventory < GameConfig.MaxInventory
	if not canTake then
		finish(thief, false, "A Gust blew the Sprout out of your hands!")
		return "returned"
	end
	carrying[thief] = nil
	if carry.Visual then
		carry.Visual:Destroy()
	end
	setCarryState(thief, nil)
	cooldownUntil[thief] = os.clock() + GameConfig.StealCooldownSeconds
	local hitterRoot = PlotService:CharacterRoot(hitter)
	local newCarry: Carry = {
		Plot = carry.Plot,
		Owner = carry.Owner,
		Index = carry.Index,
		Record = carry.Record,
		Visual = nil,
		CheckPosition = if hitterRoot then hitterRoot.Position else nil,
		CheckTime = os.clock(),
	}
	carrying[hitter] = newCarry
	newCarry.Visual = attachVisual(hitter, carry.Record)
	setCarryState(hitter, newCarry)
	PedestalService:TransferSteal(carry.Plot, carry.Index, hitter)
	local name = sproutName(carry.Record)
	Remotes.FireClient("Notify", thief, `{hitter.DisplayName} snatched the {name} from you!`, "Bad")
	Remotes.FireClient("Notify", hitter, `You snatched a {name}! Get it home - don't get tagged!`, "Good")
	Remotes.FireClient("Effect", hitter, "Pop")
	if carry.Owner.Parent then
		Remotes.FireClient(
			"Notify",
			carry.Owner,
			`{hitter.DisplayName} snatched your {name} from {thief.DisplayName}!`,
			"Bad"
		)
	end
	DataService:MarkDirty(thief)
	DataService:MarkDirty(hitter)
	return "snatched"
end

-- Bot action (BotService): the same checks as a player holding the Steal prompt.
function StealService.TryStart(_self: any, thief: Player, plot: Plot, index: number)
	tryStart(thief, plot, index)
end

function StealService.IsCarrying(_self: any, player: Player): boolean
	return carrying[player] ~= nil
end

-- Returns every Sprout currently being carried away from `owner`.
function StealService.CancelForOwner(_self: any, owner: Player, reason: string?)
	for thief, carry in carrying do
		if carry.Owner == owner then
			finish(thief, false, reason)
		end
	end
end

function StealService.Drop(_self: any, thief: Player, reason: string?)
	finish(thief, false, reason)
end

-- Lifecycle -------------------------------------------------------------------------------------

function StealService.Init(self: any, services: any)
	DataService = services.DataService
	PlotService = services.PlotService
	PedestalService = services.PedestalService
	ShieldService = services.ShieldService
	FunnelService = services.FunnelService
	IndexService = services.IndexService
	AchievementService = services.AchievementService
	SnareService = services.SnareService
	BotService = services.BotService
	CombatService = services.CombatService

	-- Return carried Sprouts before either side's final save.
	DataService:OnRelease(function(player: Player)
		finish(player, false, nil)
		StealService.CancelForOwner(self, player, "The owner left - the Sprout flew home.")
		cooldownUntil[player] = nil
	end)
	PlotService.PlayerRescued:Connect(function(player: Player)
		finish(player, false, "You fell and dropped the Sprout!")
	end)
	services.StateService:AddProvider(function(player: Player, state: { [string]: any })
		state.Carrying = carrying[player] ~= nil
	end)
end

function StealService.Start(_self: any)
	for _, plot in PlotService:GetPlots() do
		for index, column in plot.Pedestals do
			local prompt = column:FindFirstChild("StealPrompt") :: ProximityPrompt
			prompt.Triggered:Connect(function(player: Player)
				tryStart(player, plot, index)
			end)
		end
	end

	local function onCharacter(player: Player, character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
		if humanoid then
			humanoid.Died:Connect(function()
				finish(player, false, "You were knocked out and dropped the Sprout!")
			end)
		end
	end
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			finish(player, false, nil) -- respawned: whatever they carried is gone
			onCharacter(player, character)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end

	-- Tag + delivery checks
	while true do
		task.wait(0.1)
		for thief, carry in carrying do
			local root = PlotService:CharacterRoot(thief)
			if root == nil then
				finish(thief, false, nil)
				continue
			end
			local tagged = false
			-- Bots can tag too (they guard their islands), and can be tagged while they carry.
			local taggers: { any } = Players:GetPlayers()
			if BotService then
				for _, bot in BotService:GetBots() do
					table.insert(taggers, bot)
				end
			end
			for _, other in taggers do
				if other ~= thief and carrying[other] == nil then
					local otherRoot = PlotService:CharacterRoot(other)
					if otherRoot and (otherRoot.Position - root.Position).Magnitude <= GameConfig.TagDistance then
						tagged = true
						Remotes.FireClient("Notify", other, `You tagged {thief.DisplayName}!`, "Good")
						break
					end
				end
			end
			if tagged then
				finish(thief, false, "You got tagged and dropped the Sprout!")
				continue
			end
			-- Characters are client-owned, so check that carriers move at believable speeds
			-- (walking, gliding, updrafts). Checked every tick, before delivery, so a teleport straight
			-- onto the thief's island drops the Sprout instead of delivering it.
			local elapsed = os.clock() - carry.CheckTime
			local last = carry.CheckPosition
			if last then
				local delta = root.Position - last
				local allowed = GameConfig.MaxCarrySpeed * elapsed + GameConfig.CarrySpeedSlack
				if Vector2.new(delta.X, delta.Z).Magnitude > allowed then
					finish(thief, false, "You dropped the Sprout!")
					continue
				end
			end
			if elapsed >= 0.5 or last == nil then
				carry.CheckPosition = root.Position
				carry.CheckTime = os.clock()
			end
			local home = PlotService:GetPlot(thief)
			if home and PlotService:IsOnPlot(home, root.Position) then
				finish(thief, true, nil)
			end
		end
	end
end

return StealService
