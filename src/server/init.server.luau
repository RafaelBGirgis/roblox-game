--!strict
-- Server bootstrap: requires every ModuleScript in Services and calls :Init() then :Start().
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Create every remote up front so clients can find them even before any service uses one.
require(ReplicatedStorage.Shared.Remotes)

local Services = script:WaitForChild("Services")

local loaded = {}
for _, module in Services:GetChildren() do
	if module:IsA("ModuleScript") then
		loaded[module.Name] = require(module) :: any
	end
end
for _, service in loaded do
	if service.Init then
		service:Init(loaded)
	end
end
for _, service in loaded do
	if service.Start then
		task.spawn(function()
			service:Start()
		end)
	end
end
print("[SkyOrchard] server started")
