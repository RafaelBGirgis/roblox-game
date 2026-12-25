--!strict
-- UTC days and Monday-based weeks as whole numbers, for daily streaks and boards that start over.
local SECONDS_PER_DAY = 86400

local Period = {}

function Period.Day(unixTime: number): number
	return unixTime // SECONDS_PER_DAY
end

-- 1 January 1970 was a Thursday, so shifting by three days makes weeks start on Monday.
function Period.Week(unixTime: number): number
	return (Period.Day(unixTime) + 3) // 7
end

-- The data store name for a board at a moment in time: each new day or week gets a fresh store.
function Period.StoreName(baseName: string, period: string, unixTime: number): string
	if period == "Daily" then
		return `{baseName}_D{Period.Day(unixTime)}`
	elseif period == "Weekly" then
		return `{baseName}_W{Period.Week(unixTime)}`
	end
	return baseName
end

return table.freeze(Period)
