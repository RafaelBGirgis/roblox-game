--!strict
-- VisitorService: tells island owners when someone lands on their island, so they can raise the Bloom
-- Shield or come home to tag a thief. One alert per visitor per owner every VisitorAlertCooldownSeconds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Remotes = require(Shared.Remotes)

local VisitorService = {}

local PlotService: any
local BotService: any

-- lastAlert[owner][visitor] = os.clock() of the last alert
local lastAlert: { [Player]: { [Player]: number } } = {}
-- Which plot each visitor was on last check (so we only alert on arrival).
local onPlot: { [Player]: any } = {}

local function check()
	local now = os.clock()
	local visitors: { any } = Players:GetPlayers()
	if BotService then
		for _, bot in BotService:GetBots() do
			table.insert(visitors, bot)
		end
	end
	for _, visitor in visitors do
		local root = PlotService:CharacterRoot(visitor)
		local current = nil
		if root then
			for _, plot in PlotService:GetPlots() do
				if plot.Owner and plot.Owner ~= visitor and PlotService:IsOnPlot(plot, root.Position) then
					current = plot
					break
				end
			end
		end
		local previous = onPlot[visitor]
		onPlot[visitor] = current
		if current and current ~= previous then
			local owner: Player = current.Owner
			local alerts = lastAlert[owner]
			if alerts == nil then
				alerts = {}
				lastAlert[owner] = alerts
			end
			if now - (alerts[visitor] or -math.huge) >= GameConfig.VisitorAlertCooldownSeconds then
				-- Owners at home can see them; the alert matters when you're away. Only an alert that is
				-- actually sent starts the cooldown.
				local ownerRoot = PlotService:CharacterRoot(owner)
				local ownerHome = ownerRoot ~= nil and PlotService:IsOnPlot(current, ownerRoot.Position)
				if not ownerHome then
					alerts[visitor] = now
					Remotes.FireClient("Notify", owner, `{visitor.DisplayName} landed on your island!`, "Info")
					Remotes.FireClient("Effect", owner, "Pop")
				end
			end
		end
	end
end

function VisitorService.Init(_self: any, services: any)
	PlotService = services.PlotService
	BotService = services.BotService
end

function VisitorService.Start(_self: any)
	Players.PlayerRemoving:Connect(function(player: Player)
		onPlot[player] = nil
		lastAlert[player] = nil
		for _, alerts in lastAlert do
			alerts[player] = nil
		end
	end)
	while true do
		task.wait(1)
		check()
	end
end

return VisitorService
