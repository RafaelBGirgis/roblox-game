--!strict
-- The player's switches for this session.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Signal = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Util"):WaitForChild("Signal"))

local values: { [string]: boolean } = { Music = true, Shake = true }

local Settings = {
	Changed = Signal.new(), -- (name: string, value: boolean)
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

return Settings
