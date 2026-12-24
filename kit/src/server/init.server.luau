--!strict
-- Server bootstrap: requires every ModuleScript in Services, calls :Init() on all of them in Priority order (lower
-- first, default 100), then :Start() on each in its own thread. Same pattern as Sky Orchard.
local Services = script:WaitForChild("Services")

type Service = {
	Priority: number?,
	Init: ((self: any, services: { [string]: any }) -> ())?,
	Start: ((self: any) -> ())?,
}
type Entry = { Name: string, Service: Service }

local loaded: { [string]: any } = {}
local ordered: { Entry } = {}
for _, module in Services:GetChildren() do
	if module:IsA("ModuleScript") then
		local service: any = (require :: any)(module)
		loaded[module.Name] = service
		table.insert(ordered, { Name = module.Name, Service = service })
	end
end
table.sort(ordered, function(a: Entry, b: Entry): boolean
	local pa: number, pb: number = a.Service.Priority or 100, b.Service.Priority or 100
	if pa ~= pb then
		return pa < pb
	end
	return a.Name < b.Name
end)
for _, entry in ordered do
	local init = entry.Service.Init
	if init then
		init(entry.Service, loaded)
	end
end
for _, entry in ordered do
	local start = entry.Service.Start
	if start then
		task.spawn(start, entry.Service)
	end
end
