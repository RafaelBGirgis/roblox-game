--!strict
-- The player's switches and graphics level for this session.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Util"):WaitForChild("Signal"))

export type Quality = "Auto" | "High" | "Medium" | "Low"
export type Level = "High" | "Medium" | "Low"

local LEVELS: { Quality } = { "Auto", "High", "Medium", "Low" }
local quality: Quality = "Auto"
local measured: Level = "Medium" -- what "Auto" comes to now
local values: { [string]: boolean } = { Music = true, Shake = true }

local Settings = {
	Levels = LEVELS,
	Changed = Signal.new(), -- (name: string, value: boolean), ("Quality", level), and ("Level", level) when what is drawn changes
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
		local before = Settings.Level()
		quality = level
		Settings.Changed:Fire("Quality", level)
		if Settings.Level() ~= before then
			Settings.Changed:Fire("Level", Settings.Level())
		end
	end
end

-- How much is drawn now: the player's choice, or for "Auto" what this device manages. Everybody who draws goes by this.
function Settings.Level(): Level
	return if quality == "Auto" then measured else quality
end

-- StageController measures the frame rate and says here what "Auto" comes to.
function Settings.SetMeasured(level: Level)
	local before = Settings.Level()
	measured = level
	if Settings.Level() ~= before then
		Settings.Changed:Fire("Level", level)
	end
end

return Settings
