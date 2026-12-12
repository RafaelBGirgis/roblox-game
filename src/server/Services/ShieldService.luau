--!strict
-- ShieldService: the Bloom Shield. Each player has a shield charge (0-100). It fills slowly over time
-- and faster when you harvest (FarmService calls AddCharge). With at least ShieldMinChargeToRaise you can
-- raise the dome; while it is up it drains (a full charge lasts ShieldFullDurationSeconds) and nobody can
-- steal from your island. Press again to lower it early and keep the rest of the charge.
-- New players also get a free JoinShieldSeconds dome on their first join to a server.
-- Charge and timers are kept per UserId, so leaving and rejoining can't be used to reset anything.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)
local PerkConfig = require(Shared.Config.PerkConfig)

type Plot = any

local ShieldService = {}

local DataService: any
local PlotService: any
local PedestalService: any

local charge: { [number]: number } = {} -- UserId -> 0..100
local active: { [number]: boolean } = {} -- UserId -> dome raised by the player
local joinShieldUntil: { [number]: number } = {} -- UserId -> server time
local shownUp: { [Player]: boolean } = {}
local lastPushedCharge: { [Player]: number } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function isUp(userId: number): boolean
	return active[userId] == true or (joinShieldUntil[userId] or 0) > now()
end

local function refresh(player: Player)
	local plot = PlotService:GetPlot(player)
	local up = isUp(player.UserId)
	local changed = shownUp[player] ~= up
	shownUp[player] = up
	if plot and changed then
		plot.Dome.Transparency = if up then 0 else 1
		PedestalService:RefreshPlot(plot)
	end
	lastPushedCharge[player] = math.floor(charge[player.UserId] or 0)
	DataService:MarkDirty(player)
end

-- True while the player's free join shield is still up (newcomers can't be gusted, and can't gust).
function ShieldService.IsJoinShielded(_self: any, player: Player): boolean
	return (joinShieldUntil[player.UserId] or 0) > now()
end

function ShieldService.IsPlotShielded(_self: any, plot: Plot): boolean
	local owner = plot.Owner
	return owner ~= nil and isUp(owner.UserId)
end

-- Adds shield charge (harvesting, products...).
function ShieldService.AddCharge(_self: any, player: Player, amount: number)
	local userId = player.UserId
	charge[userId] = math.clamp((charge[userId] or 0) + amount, 0, 100)
end

-- Raises the shield. `force` (Instant Shield product, tests) refills it to 100 first.
function ShieldService.Activate(_self: any, player: Player, force: boolean): boolean
	if PlotService:GetPlot(player) == nil then
		return false
	end
	local userId = player.UserId
	if force then
		charge[userId] = 100
	elseif (charge[userId] or 0) < GameConfig.ShieldMinChargeToRaise then
		Remotes.FireClient(
			"Notify",
			player,
			`Bloom Shield needs {GameConfig.ShieldMinChargeToRaise}% charge - harvest Sprouts to charge it faster!`,
			"Bad"
		)
		return false
	end
	active[userId] = true
	refresh(player)
	Remotes.FireClient("Notify", player, "Bloom Shield up! It drains while active.", "Good")
	Remotes.FireClient("Effect", player, "Shield")
	return true
end

function ShieldService.Lower(_self: any, player: Player)
	if active[player.UserId] then
		active[player.UserId] = nil
		refresh(player)
		Remotes.FireClient("Notify", player, "Bloom Shield lowered - the rest of the charge is saved.", "Info")
	end
end

function ShieldService.Init(self: any, services: any)
	DataService = services.DataService
	PlotService = services.PlotService
	PedestalService = services.PedestalService

	PlotService.PlotAssigned:Connect(function(player: Player)
		local userId = player.UserId
		if typeof(player) ~= "Instance" then
			charge[userId] = 0 -- bots never shield: their islands are always open to raids
		elseif charge[userId] == nil then
			-- First join to this server: a free dome and a half-charged shield.
			charge[userId] = GameConfig.ShieldStartingCharge
			joinShieldUntil[userId] = now() + GameConfig.JoinShieldSeconds
		end
		shownUp[player] = nil
		refresh(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		shownUp[player] = nil
		lastPushedCharge[player] = nil
	end)
	services.StateService:AddProvider(function(player: Player, state: { [string]: any })
		local userId = player.UserId
		state.ShieldCharge = math.floor(charge[userId] or 0)
		state.ShieldActive = active[userId] == true
		state.JoinShieldUntil = joinShieldUntil[userId] or 0
	end)
	local _ = self
end

function ShieldService.Start(self: any)
	Remotes.OnServerEvent("ActivateShield", function(player: Player)
		-- The button toggles the dome.
		if active[player.UserId] then
			ShieldService.Lower(self, player)
		else
			ShieldService.Activate(self, player, false)
		end
	end)

	local tick = 0.5
	local drainPerTick = 100 / GameConfig.ShieldFullDurationSeconds * tick
	local fillPerTick = GameConfig.ShieldPassiveChargePerSecond * tick
	while true do
		task.wait(tick)
		for _, player in Players:GetPlayers() do
			local userId = player.UserId
			if charge[userId] ~= nil then
				if active[userId] then
					charge[userId] = math.max(0, charge[userId] - drainPerTick)
					if charge[userId] <= 0 then
						active[userId] = nil
						Remotes.FireClient("Notify", player, "Your Bloom Shield ran out - guard your Sprouts!", "Bad")
					end
				else
					local data = DataService:GetData(player)
					local boost = 1 + PerkConfig.Value(data and data.Perks, "BloomBattery")
					charge[userId] = math.min(100, charge[userId] + fillPerTick * boost)
				end
				local up = isUp(userId)
				-- Push state when the dome changes or the charge moved by a whole 5%.
				if
					shownUp[player] ~= up
					or math.abs(math.floor(charge[userId]) - (lastPushedCharge[player] or -100)) >= 5
				then
					local joinEnded = (joinShieldUntil[userId] or 0) > 0 and now() - joinShieldUntil[userId] < tick * 2
					if shownUp[player] and not up and joinEnded then
						Remotes.FireClient(
							"Notify",
							player,
							"Your free shield ended - raise the Bloom Shield to protect your island!",
							"Info"
						)
					end
					refresh(player)
				end
			end
		end
	end
end

return ShieldService
