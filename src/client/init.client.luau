--!strict
-- Client bootstrap: requires every ModuleScript in Controllers and calls :Init() then :Start().
local Controllers = script:WaitForChild("Controllers")

local loaded = {}
for _, module in Controllers:GetChildren() do
	if module:IsA("ModuleScript") then
		loaded[module.Name] = require(module) :: any
	end
end
for _, controller in loaded do
	if controller.Init then
		controller:Init(loaded)
	end
end
for _, controller in loaded do
	if controller.Start then
		task.spawn(function()
			controller:Start()
		end)
	end
end
