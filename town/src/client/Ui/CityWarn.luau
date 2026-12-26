--!strict
-- Which warning is on screen: one at a time, long enough to read, and not the same again and again. Pure.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityUiConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.CityUiConfig)
local CityWords = require(script.Parent.CityWords)

type Warning = CityWords.Warning

local CityWarn = {}

function CityWarn.new()
	local shown: Warning? = nil
	local since = 0
	local restUntil: { [string]: number } = {}
	local wrongKey: string? = nil
	local wrongSince = 0

	-- Give it what is wrong now, as often as you like; it says what to show.
	return function(wrong: Warning?, now: number): Warning?
		local key = if wrong then wrong.Key else nil
		if key ~= wrongKey then
			wrongKey, wrongSince = key, now
		end
		local old = shown
		if old then
			local age = now - since
			local same = wrong ~= nil and wrong.Key == old.Key
			-- A flood that breaks homes does not wait, and does not go away
			local urgent = wrong ~= nil and wrong.Key == "Flood" and not same
			if same and (age < CityUiConfig.WarnShow or old.Key == "Flood") then
				shown = wrong -- the words may have changed
				return shown
			elseif not same and not urgent and age < CityUiConfig.WarnHold then
				return old
			end
			restUntil[old.Key] = now + CityUiConfig.WarnEvery
			shown = nil
		end
		local lasts = now - wrongSince >= CityUiConfig.WarnWait
		if wrong and (wrong.Key == "Flood" or (lasts and now >= (restUntil[wrong.Key] or 0))) then
			shown, since = wrong, now
		end
		return shown
	end
end

return CityWarn
