--!strict
-- Server bootstrap: requires every ModuleScript in Services, then calls :Init() on all of them in
-- Priority order (lower first, default 100) and finally :Start() on each in its own thread.
-- Services whose Init depends on another service's Init (e.g. BodyService needs the world WorldService
-- builds) must declare a higher Priority; dictionary iteration order is NOT guaranteed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Create every remote up front so clients can find them even before any service uses one.
require(ReplicatedStorage.Shared.Remotes)

local Services = script:WaitForChild("Services")

local loaded = {}
local ordered: { { Name: string, Service: any } } = {}
for _, module in Services:GetChildren() do
	if module:IsA("ModuleScript") then
		local service = require(module) :: any
		loaded[module.Name] = service
		table.insert(ordered, { Name = module.Name, Service = service })
	end
end
table.sort(ordered, function(a: any, b: any)
	local pa, pb = a.Service.Priority or 100, b.Service.Priority or 100
	if pa ~= pb then
		return pa < pb
	end
	return a.Name < b.Name
end)
for _, entry in ordered :: { any } do
	if entry.Service.Init then
		entry.Service:Init(loaded)
	end
end
for _, entry in ordered :: { any } do
	if entry.Service.Start then
		task.spawn(function()
			(entry.Service :: any):Start()
		end)
	end
end
print("[YouAreTheTown] server started")
