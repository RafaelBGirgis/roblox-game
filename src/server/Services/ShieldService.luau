--!strict
-- ShieldService: timed island shields. While a shield is up nobody can steal from that island.
-- After it ends the player waits ShieldCooldownSeconds before raising it again. New players get a free
-- JoinShieldSeconds shield. Times use workspace:GetServerTimeNow() so clients can show countdowns.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)

type Plot = any

local ShieldService = {}

local DataService: any
local PlotService: any
local PedestalService: any

local endsAt: { [Player]: number } = {}
local readyAt: { [Player]: number } = {}
local shownUp: { [Player]: boolean } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function refresh(player: Player)
	local plot = PlotService:GetPlot(player)
	local up = (endsAt[player] or 0) > now()
	shownUp[player] = up
	if plot then
		plot.Dome.Transparency = if up then 0 else 1
		PedestalService:RefreshPlot(plot)
	end
	DataService:MarkDirty(player)
end

function ShieldService.IsPlotShielded(_self: any, plot: Plot): boolean
	local owner = plot.Owner
	return owner ~= nil and (endsAt[owner] or 0) > now()
end

-- Raises the shield. ignoreCooldown is used by the Instant Shield product.
function ShieldService.Activate(_self: any, player: Player, ignoreCooldown: boolean): boolean
	if PlotService:GetPlot(player) == nil then
		return false
	end
	local t = now()
	if not ignoreCooldown then
		if (endsAt[player] or 0) > t then
			Remotes.FireClient("Notify", player, "Your shield is already up.", "Info")
			return false
		end
		if (readyAt[player] or 0) > t then
			Remotes.FireClient("Notify", player, `Shield recharging - ready in {Format.Time(readyAt[player] - t)}.`, "Bad")
			return false
		end
	end
	endsAt[player] = math.max(endsAt[player] or 0, t) + GameConfig.ShieldDurationSeconds
	readyAt[player] = endsAt[player] + GameConfig.ShieldCooldownSeconds
	refresh(player)
	Remotes.FireClient("Notify", player, `Shield up for {GameConfig.ShieldDurationSeconds} seconds!`, "Good")
	Remotes.FireClient("Effect", player, "Shield")
	return true
end

function ShieldService.Init(self: any, services: any)
	DataService = services.DataService
	PlotService = services.PlotService
	PedestalService = services.PedestalService

	PlotService.PlotAssigned:Connect(function(player: Player)
		endsAt[player] = now() + GameConfig.JoinShieldSeconds
		readyAt[player] = now()
		refresh(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		endsAt[player] = nil
		readyAt[player] = nil
		shownUp[player] = nil
	end)
	services.StateService:AddProvider(function(player: Player, state: { [string]: any })
		state.ShieldEndsAt = endsAt[player] or 0
		state.ShieldReadyAt = readyAt[player] or 0
	end)
	local _ = self
end

function ShieldService.Start(self: any)
	Remotes.OnServerEvent("ActivateShield", function(player: Player)
		ShieldService.Activate(self, player, false)
	end)
	while true do
		task.wait(0.5)
		local t = now()
		for player, up in shownUp do
			if up and (endsAt[player] or 0) <= t then
				refresh(player)
				Remotes.FireClient("Notify", player, "Your shield is down - guard your Sprouts!", "Bad")
			end
		end
	end
end

return ShieldService
