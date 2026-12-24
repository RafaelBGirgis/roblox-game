--!strict
-- The player's switches and graphics level for this session.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Util"):WaitForChild("Signal"))

export type Quality = "Auto" | "High" | "Medium" | "Low"

local LEVELS: { Quality } = { "Auto", "High", "Medium", "Low" }
local quality: Quality = "Auto"
local values: { [string]: boolean } = { Music = true, Shake = true }

local Settings = {
	Levels = LEVELS,
	Changed = Signal.new(), -- (name: string, value: boolean), and ("Quality", level)
}

function Settings.Get(name: string): boolean
	return values[name] == true
end

function Settings.Set(name: string, value: boolean)
	if values[name] ~= value then
		values[name] = value
		Settings.Changed:Fire(name, value)
	end
end

function Settings.GetQuality(): Quality
	return quality
end

function Settings.SetQuality(level: Quality)
	if quality ~= level and table.find(LEVELS, level) then
		quality = level
		Settings.Changed:Fire("Quality", level)
	end
end

return Settings
