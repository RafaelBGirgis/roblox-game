--!strict
-- Remotes: the only way server and client talk to each other.
--
-- Every remote is declared in Config/RemoteConfig. On the server, requiring this module creates a
-- ReplicatedStorage.Remotes folder holding one RemoteEvent/RemoteFunction per declaration. On the client,
-- remotes are looked up (waiting if needed) from that folder.
--
-- Server:
--   Remotes.OnServerEvent(name, function(player, ...) end)   -- rate limited per player; excess calls dropped
--   Remotes.OnServerInvoke(name, function(player, ...) return ... end) -- rate limited; returns nil when limited or on error
--   Remotes.FireClient(name, player, ...) / Remotes.FireAllClients(name, ...)
-- Client:
--   Remotes.FireServer(name, ...) / Remotes.InvokeServer(name, ...)
--   Remotes.OnClientEvent(name, function(...) end)
--
-- Handlers still need to validate every argument themselves (see Util/Validate).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RemoteConfig = require(script.Parent.Config.RemoteConfig)
local RateLimiter = require(script.Parent.Util.RateLimiter)

type RemoteDefinition = RemoteConfig.RemoteDefinition

local FOLDER_NAME = "Remotes"
local IS_SERVER = RunService:IsServer()

local Remotes = {}

local folder: Folder
local limiters: { [string]: RateLimiter.RateLimiter } = {}
local serverFunctionBound: { [string]: boolean } = {}

local function getDefinition(name: string, kind: RemoteConfig.RemoteKind): RemoteDefinition
	local definition = RemoteConfig[name]
	if definition == nil then
		error(`Remotes: "{name}" is not declared in RemoteConfig`, 3)
	end
	if definition.Kind ~= kind then
		error(`Remotes: "{name}" is a {definition.Kind}, not a {kind}`, 3)
	end
	return definition
end

local function clientCanSend(definition: RemoteDefinition): boolean
	return definition.Direction == "ToServer" or definition.Direction == "Both"
end

local function serverCanSend(definition: RemoteDefinition): boolean
	return definition.Direction == "ToClient" or definition.Direction == "Both"
end

local function assertServer(fnName: string)
	if not IS_SERVER then
		error(`Remotes.{fnName} can only be called on the server`, 3)
	end
end

local function assertClient(fnName: string)
	if IS_SERVER then
		error(`Remotes.{fnName} can only be called on the client`, 3)
	end
end

if IS_SERVER then
	local existing = ReplicatedStorage:FindFirstChild(FOLDER_NAME)
	if existing then
		existing:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME

	for name, definition in RemoteConfig do
		local remote: Instance
		if definition.Kind == "Event" then
			remote = Instance.new("RemoteEvent")
		else
			remote = Instance.new("RemoteFunction")
		end
		remote.Name = name
		remote.Parent = folder

		if clientCanSend(definition) then
			local maxCalls = definition.MaxCalls
			local windowSeconds = definition.WindowSeconds
			if maxCalls == nil or windowSeconds == nil then
				error(`Remotes: "{name}" can be sent by clients, so RemoteConfig needs MaxCalls and WindowSeconds`)
			end
			limiters[name] = RateLimiter.new(maxCalls, windowSeconds)
		end
	end

	-- Parent last so clients never see a half-built folder.
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME) :: Folder
end

-- Returns the RemoteEvent called `name` (waits for it on the client).
function Remotes.GetEvent(name: string): RemoteEvent
	getDefinition(name, "Event")
	return folder:WaitForChild(name) :: RemoteEvent
end

-- Returns the RemoteFunction called `name` (waits for it on the client).
function Remotes.GetFunction(name: string): RemoteFunction
	getDefinition(name, "Function")
	return folder:WaitForChild(name) :: RemoteFunction
end

-- Server ----------------------------------------------------------------------------------------

function Remotes.OnServerEvent(name: string, handler: (player: Player, ...any) -> ()): RBXScriptConnection
	assertServer("OnServerEvent")
	local definition = getDefinition(name, "Event")
	if not clientCanSend(definition) then
		error(`Remotes: "{name}" is ToClient only; clients cannot send it`, 2)
	end
	local limiter = assert(limiters[name], "missing rate limiter")
	local remote = folder:WaitForChild(name) :: RemoteEvent
	return remote.OnServerEvent:Connect(function(player: Player, ...: any)
		if not limiter:Allow(player) then
			return
		end
		handler(player, ...)
	end)
end

function Remotes.OnServerInvoke(name: string, handler: (player: Player, ...any) -> ...any)
	assertServer("OnServerInvoke")
	local definition = getDefinition(name, "Function")
	if not clientCanSend(definition) then
		error(`Remotes: "{name}" is ToClient only; clients cannot invoke it`, 2)
	end
	if serverFunctionBound[name] then
		error(`Remotes: "{name}" already has a server handler`, 2)
	end
	serverFunctionBound[name] = true

	local limiter = assert(limiters[name], "missing rate limiter")
	local remote = folder:WaitForChild(name) :: RemoteFunction
	remote.OnServerInvoke = function(player: Player, ...: any): ...any
		if not limiter:Allow(player) then
			return nil
		end
		-- Errors inside OnServerInvoke are sent to the calling client; catch them so internals don't leak.
		local results = table.pack(pcall(handler, player, ...))
		if not results[1] then
			warn(`Remotes: "{name}" handler errored for {player.Name}: {results[2]}`)
			return nil
		end
		return table.unpack(results, 2, results.n)
	end
end

function Remotes.FireClient(name: string, player: Player, ...: any)
	assertServer("FireClient")
	local definition = getDefinition(name, "Event")
	if not serverCanSend(definition) then
		error(`Remotes: "{name}" is ToServer only`, 2)
	end
	-- Bots (server-side stand-ins, see BotService) have no client to send to.
	if typeof(player) ~= "Instance" then
		return
	end
	local remote = folder:WaitForChild(name) :: RemoteEvent
	remote:FireClient(player, ...)
end

function Remotes.FireAllClients(name: string, ...: any)
	assertServer("FireAllClients")
	local definition = getDefinition(name, "Event")
	if not serverCanSend(definition) then
		error(`Remotes: "{name}" is ToServer only`, 2)
	end
	local remote = folder:WaitForChild(name) :: RemoteEvent
	remote:FireAllClients(...)
end

-- Client ----------------------------------------------------------------------------------------

function Remotes.FireServer(name: string, ...: any)
	assertClient("FireServer")
	local definition = getDefinition(name, "Event")
	if not clientCanSend(definition) then
		error(`Remotes: "{name}" is ToClient only`, 2)
	end
	Remotes.GetEvent(name):FireServer(...)
end

function Remotes.InvokeServer(name: string, ...: any): ...any
	assertClient("InvokeServer")
	local definition = getDefinition(name, "Function")
	if not clientCanSend(definition) then
		error(`Remotes: "{name}" is ToClient only`, 2)
	end
	return Remotes.GetFunction(name):InvokeServer(...)
end

function Remotes.OnClientEvent(name: string, handler: (...any) -> ()): RBXScriptConnection
	assertClient("OnClientEvent")
	local definition = getDefinition(name, "Event")
	if not serverCanSend(definition) then
		error(`Remotes: "{name}" is ToServer only; the server never fires it`, 2)
	end
	return Remotes.GetEvent(name).OnClientEvent:Connect(handler)
end

return table.freeze(Remotes)
