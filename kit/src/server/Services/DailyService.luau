--!strict
-- DailyService: counts the days a player comes back, by UTC date. NewDay fires once per player per day: when
-- they join, or with the first run they finish after midnight. The game decides what a new day or a streak is worth.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Period = require(Shared.Period)
local ProfileTemplate = require(Shared.ProfileTemplate)
local Signal = require(Shared.Util.Signal)

local DailyService = {
	NewDay = Signal.new(), -- (player: Player, streak: number, totalDays: number)
	Priority = 10,
}

local function countDay(player: Player, data: ProfileTemplate.ProfileData)
	local today = Period.Day(os.time())
	local daily = data.Daily
	if today <= daily.LastDay then
		return
	end
	daily.Streak = if today == daily.LastDay + 1 then daily.Streak + 1 else 1
	daily.LastDay = today
	daily.Days += 1
	DailyService.NewDay:Fire(player, daily.Streak, daily.Days)
end

function DailyService.Init(_self: any, services: any)
	services.ProfileService.ProfileLoaded:Connect(countDay)
	services.RoundService.Finished:Connect(function(player: Player)
		local data = services.ProfileService:GetData(player)
		if data then
			countDay(player, data)
		end
	end)
end

return DailyService
