--!strict
-- FunnelService: AnalyticsService events.
-- Onboarding funnel (each step logged once per player, remembered in ProfileData.Funnel):
--   1 Joined → 2 First Plant → 3 First Harvest → 4 First Steal
-- Economy events for coin sources/sinks.
local AnalyticsService = game:GetService("AnalyticsService")

local FunnelService = {}

local DataService: any

local STEPS: { [string]: { Number: number, Name: string } } = {
	Joined = { Number = 1, Name = "Joined" },
	FirstPlant = { Number = 2, Name = "First Plant" },
	FirstHarvest = { Number = 3, Name = "First Harvest" },
	FirstSteal = { Number = 4, Name = "First Steal" },
}

function FunnelService.Step(_self: any, player: Player, stepKey: string)
	if typeof(player) ~= "Instance" then
		return -- bots don't count in analytics
	end
	local step = STEPS[stepKey]
	local data = DataService:GetData(player)
	if step == nil or data == nil or data.Funnel[stepKey] then
		return
	end
	data.Funnel[stepKey] = true
	local ok, err = pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step.Number, step.Name)
	end)
	if not ok then
		warn(`[FunnelService] funnel event failed: {err}`)
	end
end

-- flow: "Source" | "Sink"; transactionType: an Enum.AnalyticsEconomyTransactionType name.
function FunnelService.Economy(
	_self: any,
	player: Player,
	flow: string,
	amount: number,
	transactionType: string,
	sku: string
)
	local data = DataService:GetData(player)
	if data == nil or typeof(player) ~= "Instance" then
		return
	end
	local flowType = if flow == "Source"
		then Enum.AnalyticsEconomyFlowType.Source
		else Enum.AnalyticsEconomyFlowType.Sink
	pcall(function()
		AnalyticsService:LogEconomyEvent(
			player,
			flowType,
			"Coins",
			amount,
			math.floor(data.Coins),
			transactionType,
			sku
		)
	end)
end

function FunnelService.Init(self: any, services: any)
	DataService = services.DataService
	DataService.ProfileLoaded:Connect(function(player: Player)
		FunnelService.Step(self, player, "Joined")
	end)
end

return FunnelService
