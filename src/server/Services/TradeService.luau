--!strict
-- TradeService: Sprout-for-Sprout trades between two players.
--
-- Flow: hold the "Trade" prompt on another player's character → they get an invite → accept → both see
-- the Trade panel. Each side offers up to TradeMaxSlots Sprouts from their bag. Any offer change clears
-- both accept flags. When both accept, a TradeCountdownSeconds countdown runs; if nothing changes, the
-- server re-validates every item and swaps them in one step (no yields between removing and adding),
-- then saves both profiles. Walking too far apart, leaving, carrying a stolen Sprout or rebirthing cancels.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local Validate = require(Shared.Util.Validate)

type Side = { Player: Player, Offer: { string }, Accepted: boolean }
type Session = { A: Side, B: Side, CountdownEndsAt: number?, Version: number, Closed: boolean }

local TradeService = {}

local DataService: any
local StealService: any
local PlotService: any
local IndexService: any
local AchievementService: any

local sessions: { [Player]: Session } = {}
local lastInvite: { [Player]: number } = {}
local invites: { [Player]: { [Player]: number } } = {} -- target → (from → expiresAt)

local function sides(session: Session, player: Player): (Side, Side)
	if session.A.Player == player then
		return session.A, session.B
	end
	return session.B, session.A
end

local function findRecord(data: Types.ProfileData, id: string): (number?, Types.SproutRecord?)
	for i, record in data.Inventory do
		if record.Id == id then
			return i, record
		end
	end
	return nil, nil
end

local function offerRecords(player: Player, offer: { string }): { Types.SproutRecord }
	local data: Types.ProfileData? = DataService:GetData(player)
	local records = {}
	if data then
		for _, id in offer do
			local _, record = findRecord(data, id)
			if record then
				table.insert(records, record)
			end
		end
	end
	return records
end

local function push(session: Session)
	for _, side in { session.A, session.B } do
		local mine, theirs = sides(session, side.Player)
		Remotes.FireClient("TradeUpdate", side.Player, {
			PartnerName = theirs.Player.DisplayName,
			MyOffer = offerRecords(mine.Player, mine.Offer),
			TheirOffer = offerRecords(theirs.Player, theirs.Offer),
			MyAccepted = mine.Accepted,
			TheirAccepted = theirs.Accepted,
			CountdownEndsAt = session.CountdownEndsAt,
		})
	end
end

local function close(session: Session, reason: string?)
	if session.Closed then
		return
	end
	session.Closed = true
	for _, side in { session.A, session.B } do
		if sessions[side.Player] == session then
			sessions[side.Player] = nil
		end
		if side.Player.Parent then
			Remotes.FireClient("TradeUpdate", side.Player, nil)
			if reason then
				Remotes.FireClient("Notify", side.Player, reason, "Info")
			end
		end
	end
end

local function resetAccepts(session: Session)
	session.A.Accepted = false
	session.B.Accepted = false
	session.CountdownEndsAt = nil
	session.Version += 1
end

-- Moves both offers atomically. Returns false (and changes nothing) if anything is no longer valid.
local function execute(session: Session): boolean
	local dataA: Types.ProfileData? = DataService:GetData(session.A.Player)
	local dataB: Types.ProfileData? = DataService:GetData(session.B.Player)
	if dataA == nil or dataB == nil then
		return false
	end
	local fromA, fromB = {}, {}
	for _, id in session.A.Offer do
		local index = findRecord(dataA, id)
		if index == nil then
			return false
		end
		table.insert(fromA, id)
	end
	for _, id in session.B.Offer do
		local index = findRecord(dataB, id)
		if index == nil then
			return false
		end
		table.insert(fromB, id)
	end
	if #fromA == 0 and #fromB == 0 then
		return false
	end
	if
		#dataA.Inventory - #fromA + #fromB > GameConfig.MaxInventory
		or #dataB.Inventory - #fromB + #fromA > GameConfig.MaxInventory
	then
		return false
	end
	-- No yields from here until both inventories are updated.
	local movedToB, movedToA = {}, {}
	for _, id in fromA do
		local index = findRecord(dataA, id) :: number
		table.insert(movedToB, table.remove(dataA.Inventory, index))
	end
	for _, id in fromB do
		local index = findRecord(dataB, id) :: number
		table.insert(movedToA, table.remove(dataB.Inventory, index))
	end
	for _, record in movedToB do
		table.insert(dataB.Inventory, record)
	end
	for _, record in movedToA do
		table.insert(dataA.Inventory, record)
	end
	DataService:MarkDirty(session.A.Player)
	DataService:MarkDirty(session.B.Player)
	if IndexService then
		for _, record in movedToA do
			IndexService:Discover(session.A.Player, record.SeedId, record.Mutation)
		end
		for _, record in movedToB do
			IndexService:Discover(session.B.Player, record.SeedId, record.Mutation)
		end
	end
	DataService:SaveTogether({ session.A.Player, session.B.Player })
	if AchievementService then
		AchievementService:Track(session.A.Player, "Trades", 1)
		AchievementService:Track(session.B.Player, "Trades", 1)
	end
	return true
end

local function startCountdown(session: Session)
	session.CountdownEndsAt = workspace:GetServerTimeNow() + GameConfig.TradeCountdownSeconds
	local version = session.Version
	push(session)
	task.delay(GameConfig.TradeCountdownSeconds, function()
		if session.Closed or session.Version ~= version or not (session.A.Accepted and session.B.Accepted) then
			return
		end
		if execute(session) then
			close(session, nil)
			for _, side in { session.A, session.B } do
				Remotes.FireClient("Notify", side.Player, "Trade complete!", "Good")
				Remotes.FireClient("Effect", side.Player, "LevelUp")
			end
		else
			resetAccepts(session)
			push(session)
			for _, side in { session.A, session.B } do
				Remotes.FireClient(
					"Notify",
					side.Player,
					"Trade couldn't complete - check the offers and accept again.",
					"Bad"
				)
			end
		end
	end)
end

-- Seconds until `player` may trade again after their latest rebirth (0 = free to trade).
local function lockoutLeft(player: Player): number
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil then
		return 0
	end
	return math.max(0, (data.LastRebirthAt or 0) + GameConfig.TradeLockoutAfterRebirthSeconds - os.time())
end

-- Tells `teller` why the trade can't happen if either gardener is locked out. Returns true if blocked.
local function blockedByRebirth(teller: Player, one: Player, other: Player): boolean
	for _, player in { one, other } do
		local left = lockoutLeft(player)
		if left > 0 then
			local minutes = math.ceil(left / 60)
			Remotes.FireClient(
				"Notify",
				teller,
				if player == teller
					then `You were just reborn - you can trade again in {minutes} min.`
					else `{player.DisplayName} was just reborn and can't trade for {minutes} min.`,
				"Bad"
			)
			return true
		end
	end
	return false
end

local function invite(from: Player, target: Player)
	if from == target then
		return
	end
	local now = os.clock()
	if now - (lastInvite[from] or 0) < GameConfig.TradeInviteCooldownSeconds then
		return -- prompts aren't rate limited like remotes, so limit invite spam here
	end
	lastInvite[from] = now
	if sessions[from] or sessions[target] then
		Remotes.FireClient("Notify", from, "One of you is already trading.", "Bad")
		return
	end
	if DataService:GetData(from) == nil or DataService:GetData(target) == nil then
		return
	end
	if blockedByRebirth(from, from, target) then
		return
	end
	-- If they already invited us, accept instead of sending a second invite.
	local pending = invites[from]
	if pending and pending[target] and pending[target] > os.clock() then
		TradeService.Respond(nil, from, target, true)
		return
	end
	invites[target] = invites[target] or {}
	invites[target][from] = os.clock() + GameConfig.TradeInviteSeconds
	Remotes.FireClient("TradeInvite", target, from.UserId, from.DisplayName)
	Remotes.FireClient("Notify", from, `Trade request sent to {target.DisplayName}.`, "Info")
end

function TradeService.Respond(_self: any, player: Player, from: Player, accept: boolean)
	local pending = invites[player]
	if pending == nil or pending[from] == nil then
		return
	end
	local expiresAt = pending[from]
	pending[from] = nil
	if not accept then
		Remotes.FireClient("Notify", from, `{player.DisplayName} declined the trade.`, "Info")
		return
	end
	if expiresAt < os.clock() or from.Parent == nil then
		Remotes.FireClient("Notify", player, "That trade request expired.", "Bad")
		return
	end
	if sessions[player] or sessions[from] then
		Remotes.FireClient("Notify", player, "One of you is already trading.", "Bad")
		return
	end
	if blockedByRebirth(player, player, from) then
		return
	end
	local session: Session = {
		A = { Player = from, Offer = {}, Accepted = false },
		B = { Player = player, Offer = {}, Accepted = false },
		CountdownEndsAt = nil,
		Version = 0,
		Closed = false,
	}
	sessions[from] = session
	sessions[player] = session
	push(session)
end

-- Cancels any trade the player is in (used by rebirth, stealing, leaving).
function TradeService.Cancel(_self: any, player: Player, reason: string?)
	local session = sessions[player]
	if session then
		close(session, reason or "Trade cancelled.")
	end
end

function TradeService.IsTrading(_self: any, player: Player): boolean
	return sessions[player] ~= nil
end

local function attachPrompt(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10) :: BasePart?
	if root == nil then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TradePrompt"
	prompt.ActionText = "Trade"
	prompt.Style = Enum.ProximityPromptStyle.Custom -- drawn by the client's PromptUiController
	prompt.ObjectText = player.DisplayName
	prompt.HoldDuration = GameConfig.TradePromptHoldSeconds
	prompt.MaxActivationDistance = GameConfig.TradePromptDistance
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.T
	prompt:SetAttribute("CharacterOwner", player.UserId)
	prompt.Triggered:Connect(function(from: Player)
		if from ~= player then
			invite(from, player)
		end
	end)
	prompt.Parent = root
end

function TradeService.Init(self: any, services: any)
	DataService = services.DataService
	StealService = services.StealService
	PlotService = services.PlotService
	IndexService = services.IndexService
	AchievementService = services.AchievementService

	DataService:OnRelease(function(player: Player)
		TradeService.Cancel(self, player, "Your trade partner left.")
		invites[player] = nil
		lastInvite[player] = nil
		for _, pending in invites do
			pending[player] = nil
		end
	end)
end

function TradeService.Start(self: any)
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			attachPrompt(player, character)
		end)
		if player.Character then
			task.spawn(attachPrompt, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end

	Remotes.OnServerEvent("TradeRespond", function(player: Player, fromUserId: unknown, accept: unknown)
		if not Validate.Integer(fromUserId) or not Validate.Boolean(accept) then
			return
		end
		local from = Players:GetPlayerByUserId(fromUserId :: number)
		if from then
			TradeService.Respond(self, player, from, accept :: boolean)
		end
	end)

	Remotes.OnServerEvent("TradeOffer", function(player: Player, ids: unknown)
		local session = sessions[player]
		if session == nil or typeof(ids) ~= "table" then
			return
		end
		local list = ids :: { any }
		if #list > GameConfig.TradeMaxSlots then
			return
		end
		local data: Types.ProfileData? = DataService:GetData(player)
		if data == nil then
			return
		end
		local seen: { [string]: boolean } = {}
		local offer: { string } = {}
		for i = 1, #list do
			local id = list[i]
			if not Validate.String(id, 64) or seen[id] then
				return
			end
			seen[id] = true
			if findRecord(data, id) == nil then
				return
			end
			table.insert(offer, id)
		end
		local mine = sides(session, player)
		mine.Offer = offer
		resetAccepts(session)
		push(session)
	end)

	Remotes.OnServerEvent("TradeAccept", function(player: Player, accepted: unknown)
		local session = sessions[player]
		if session == nil or not Validate.Boolean(accepted) then
			return
		end
		local mine = sides(session, player)
		if accepted and #session.A.Offer == 0 and #session.B.Offer == 0 then
			Remotes.FireClient("Notify", player, "Add something to the trade first.", "Bad")
			return
		end
		if mine.Accepted == accepted then
			return -- re-sending the same answer must not restart the countdown
		end
		mine.Accepted = accepted :: boolean
		if not mine.Accepted then
			session.CountdownEndsAt = nil
			session.Version += 1
			push(session)
		elseif session.A.Accepted and session.B.Accepted then
			startCountdown(session)
		else
			push(session)
		end
	end)

	Remotes.OnServerEvent("TradeCancel", function(player: Player)
		TradeService.Cancel(self, player, nil)
	end)

	-- Distance / carrying checks
	while true do
		task.wait(0.5)
		local checked: { [Session]: boolean } = {}
		for _, session in sessions do
			if not checked[session] then
				checked[session] = true
				local rootA = PlotService:CharacterRoot(session.A.Player)
				local rootB = PlotService:CharacterRoot(session.B.Player)
				if rootA and rootB and (rootA.Position - rootB.Position).Magnitude > GameConfig.TradeMaxDistance then
					close(session, "Trade cancelled - you walked too far apart.")
				elseif StealService:IsCarrying(session.A.Player) or StealService:IsCarrying(session.B.Player) then
					close(session, "Trade cancelled.")
				end
			end
		end
	end
end

return TradeService
