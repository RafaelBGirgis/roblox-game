--!strict
-- AnalyticsEventService: the numbers that decide whether a small score game works, on the Creator Dashboard.
-- * Onboarding funnel, each step once per player: how many start, finish, and go again.
-- * SecondDay, once per player. It is no funnel step: Roblox counts a logged step as completing all earlier ones, so
--   someone who came back without ever playing would count as having finished five runs.
-- * Custom events per finished run: RunSeconds and RunScore, split by how experienced the player is.
-- Roblox only records these from published games, not from Studio.
local AnalyticsService = game:GetService("AnalyticsService")

local AnalyticsEventService = {}

local ProfileService: any

local STEPS = { "Joined", "First Run Started", "First Run Finished", "Second Run Started", "Fifth Run Finished" }

local function step(player: Player, name: string)
	local data = ProfileService:GetData(player)
	if data == nil or data.Funnel[name] then
		return
	end
	data.Funnel[name] = true
	local ok, err = pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, table.find(STEPS, name) :: number, name)
	end)
	if not ok then
		warn(`[AnalyticsEventService] funnel step "{name}" failed: {err}`)
	end
end

local function experience(runNumber: number): string
	if runNumber == 1 then
		return "Run 1"
	elseif runNumber <= 5 then
		return "Runs 2-5"
	elseif runNumber <= 20 then
		return "Runs 6-20"
	end
	return "Runs 21+"
end

function AnalyticsEventService.Init(_self: any, services: any)
	ProfileService = services.ProfileService
	ProfileService.ProfileLoaded:Connect(function(player: Player)
		step(player, "Joined")
	end)
	services.DailyService.NewDay:Connect(function(player: Player, _streak: number, totalDays: number)
		if totalDays == 2 then
			local ok, err = pcall(function()
				AnalyticsService:LogCustomEvent(player, "SecondDay", 1)
			end)
			if not ok then
				warn(`[AnalyticsEventService] SecondDay event failed: {err}`)
			end
		end
	end)
	services.RoundService.Started:Connect(function(player: Player, runNumber: number)
		step(player, "First Run Started")
		if runNumber >= 2 then
			step(player, "Second Run Started")
		end
	end)
	services.RoundService.Finished:Connect(function(player: Player, result: any)
		step(player, "First Run Finished")
		if result.RunNumber >= 5 then
			step(player, "Fifth Run Finished")
		end
		local fields = { [Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = experience(result.RunNumber) }
		local ok, err = pcall(function()
			AnalyticsService:LogCustomEvent(player, "RunSeconds", result.Seconds, fields)
			AnalyticsService:LogCustomEvent(player, "RunScore", result.Score, fields)
		end)
		if not ok then
			warn(`[AnalyticsEventService] run events failed: {err}`)
		end
	end)
end

return AnalyticsEventService
