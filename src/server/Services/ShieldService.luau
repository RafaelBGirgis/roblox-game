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

local endsAt: { [number]: number } = {} -- by UserId, so rejoining keeps your shield/cooldown
local readyAt: { [number]: number } = {}
local shownUp: { [Player]: boolean } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function refresh(player: Player)
	local plot = PlotService:GetPlot(player)
	local up = (endsAt[player.UserId] or 0) > now()
	shownUp[player] = up
	if plot then
		plot.Dome.Transparency = if up then 0 else 1
		PedestalService:RefreshPlot(plot)
	end
	DataService:MarkDirty(player)
end

function ShieldService.IsPlotShielded(_self: any, plot: Plot): boolean
	local owner = plot.Owner
	return owner ~= nil and (endsAt[owner.UserId] or 0) > now()
end

-- Raises the shield. ignoreCooldown is used by the Instant Shield product.
function ShieldService.Activate(_self: any, player: Player, ignoreCooldown: boolean): boolean
	if PlotService:GetPlot(player) == nil then
		return false
	end
	local t = now()
	if not ignoreCooldown then
		if (endsAt[player.UserId] or 0) > t then
			Remotes.FireClient("Notify", player, "Your shield is already up.", "Info")
			return false
		end
		if (readyAt[player.UserId] or 0) > t then
			Remotes.FireClient(
				"Notify",
				player,
				`Shield recharging - ready in {Format.Time(readyAt[player.UserId] - t)}.`,
				"Bad"
			)
			return false
		end
	end
	endsAt[player.UserId] = math.max(endsAt[player.UserId] or 0, t) + GameConfig.ShieldDurationSeconds
	readyAt[player.UserId] = endsAt[player.UserId] + GameConfig.ShieldCooldownSeconds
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
		-- The free join shield is only for the first join to this server; rejoining keeps whatever
		-- shield time / cooldown you had, so leaving can't be used to skip the cooldown.
		if endsAt[player.UserId] == nil then
			endsAt[player.UserId] = now() + GameConfig.JoinShieldSeconds
			readyAt[player.UserId] = now()
		end
		refresh(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		shownUp[player] = nil
	end)
	services.StateService:AddProvider(function(player: Player, state: { [string]: any })
		state.ShieldEndsAt = endsAt[player.UserId] or 0
		state.ShieldReadyAt = readyAt[player.UserId] or 0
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
			if up and (endsAt[player.UserId] or 0) <= t then
				refresh(player)
				Remotes.FireClient("Notify", player, "Your shield is down - guard your Sprouts!", "Bad")
			end
		end
	end
end

return ShieldService
