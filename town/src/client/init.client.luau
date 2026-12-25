--!strict
-- Client bootstrap: requires every ModuleScript in Controllers, then calls :Init() in Priority order
-- (lower first, default 100) and :Start() on each in its own thread.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Controllers = script:WaitForChild("Controllers")
local Meshes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Meshes"))

local Reveal = require(script:WaitForChild("Town"):WaitForChild("Reveal"))

Meshes.Listen(Reveal.Arrive)

local loaded = {}
local ordered: { { Name: string, Controller: any } } = {}
for _, module in Controllers:GetChildren() do
	if module:IsA("ModuleScript") then
		local controller = require(module) :: any
		loaded[module.Name] = controller
		table.insert(ordered, { Name = module.Name, Controller = controller })
	end
end
table.sort(ordered, function(a: any, b: any)
	local pa, pb = a.Controller.Priority or 100, b.Controller.Priority or 100
	if pa ~= pb then
		return pa < pb
	end
	return a.Name < b.Name
end)
for _, entry in ordered :: { any } do
	if entry.Controller.Init then
		entry.Controller:Init(loaded)
	end
end
for _, entry in ordered :: { any } do
	if entry.Controller.Start then
		task.spawn(function()
			(entry.Controller :: any):Start()
		end)
	end
end
