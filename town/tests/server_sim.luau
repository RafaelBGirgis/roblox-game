--!nonstrict
-- Runs the real ProfileService, StateService, TownService and NpcService outside Roblox, on simulated servers that share one set of data stores.
-- Time is virtual: Sim.advance(60) plays a minute in an instant. Only what those use is imitated, and it is an
-- imitation: passing here shows the logic is right, not that Roblox behaves the same. Adapted from kit/tests/sim.luau.
local Sim = {}

local START_TIME = 1_800_000_000 -- any fixed date
local FRAME = 1 / 60

local sources = {}
local now = 0
local sequence = 0
local queue = {}
local outageEnds = 0
local cloud = {} -- store name -> key -> value; outlives the servers

function Sim.configure(sourceTable)
	sources = sourceTable
end

function Sim.reset()
	now, sequence, queue, cloud = 0, 0, {}, {}
	Sim.outage = false -- every data store request fails
	Sim.loseReplies = false -- writes are stored but reported as failed
	Sim.latency = 0.1
	outageEnds = 0
end

-- An outage that ends by itself, for when the test is waiting on a shutdown.
function Sim.outageSeconds(seconds)
	outageEnds = now + seconds
end

-- A stand-in for Vector2 that the server's typeof knows
local Flat = {}
function Sim.Vector2(x, y)
	return setmetatable({ X = x, Y = y }, Flat)
end

function Sim.copy(value)
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in value do
		result[key] = Sim.copy(item)
	end
	return result
end

-- Roblox stores plain data only: a table is a list without holes or has nothing but text keys.
function Sim.assertStorable(value)
	local kind = type(value)
	if kind == "table" then
		local keys = 0
		for key, item in value do
			keys += 1
			if #value > 0 then
				assert(type(key) == "number" and key >= 1 and key <= #value, "data store: mixed or broken list")
			else
				assert(type(key) == "string" and utf8.len(key), "data store: bad key")
			end
			Sim.assertStorable(item)
		end
		assert(#value == 0 or keys == #value, "data store: list with holes")
	else
		assert(kind == "string" or kind == "number" or kind == "boolean", `data store: can't store a {kind}`)
		if kind == "number" then
			assert(value == value and math.abs(value) < math.huge, "data store: can't store NaN or infinity")
		elseif kind == "string" then
			assert(utf8.len(value), "data store: bad text")
		end
	end
end

function Sim.jsonLength(value)
	local kind = type(value)
	if kind == "table" then
		local sum = 2
		for key, item in value do
			sum += Sim.jsonLength(item) + 1 + (if #value > 0 then 0 else #tostring(key) + 3)
		end
		return sum
	end
	return #tostring(value) + (if kind == "string" then 2 else 0)
end

function Sim.stored(storeName, key)
	return Sim.copy(cloud[storeName] and cloud[storeName][key])
end

function Sim.seed(storeName, key, value)
	cloud[storeName] = cloud[storeName] or {}
	cloud[storeName][key] = Sim.copy(value)
end

function Sim.unixTime()
	return START_TIME + math.floor(now)
end

-- Scheduler -------------------------------------------------------------------------------------

local function schedule(server, delaySeconds, thread, ...)
	sequence += 1
	table.insert(queue, {
		At = now + math.max(delaySeconds, FRAME),
		Order = sequence,
		Server = server,
		Thread = thread,
		Args = table.pack(...),
	})
end

local function resume(thread, ...)
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		error(`script error: {err}\n{debug.traceback(thread)}`, 0)
	end
end

function Sim.advance(seconds)
	local target = now + seconds
	while true do
		local first
		for index, item in queue do
			local best = queue[first]
			if best == nil or item.At < best.At or (item.At == best.At and item.Order < best.Order) then
				first = index
			end
		end
		if first == nil or queue[first].At > target then
			break
		end
		local item = table.remove(queue, first)
		now = item.At
		if not item.Server.Dead and coroutine.status(item.Thread) ~= "dead" then
			resume(item.Thread, table.unpack(item.Args, 1, item.Args.n))
		end
	end
	now = target
end

-- Just enough of the engine for DeepService, see the option Deep --------------------------------

local Vector = {}
local function vector(x, y, z)
	return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, Vector)
end
Vector.__index = function(self, name)
	if name == "Magnitude" then
		return math.sqrt(self.X ^ 2 + self.Y ^ 2 + self.Z ^ 2)
	elseif name == "Unit" then
		return self * (1 / self.Magnitude)
	end
	return nil
end
Vector.__add = function(a, b)
	return vector(a.X + b.X, a.Y + b.Y, a.Z + b.Z)
end
Vector.__sub = function(a, b)
	return vector(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
end
Vector.__mul = function(a, b)
	if type(a) == "number" then
		a, b = b, a
	end
	return vector(a.X * b, a.Y * b, a.Z * b)
end
Vector.__unm = function(a)
	return a * -1
end
Sim.Vector3 = { new = vector, zero = vector(), one = vector(1, 1, 1), yAxis = vector(0, 1, 0) }

-- A golem of one part. It stands where it was put and goes where the test says: player.At
local function newHost(player)
	player.At = vector(0, 12, 0)
	local torso = {
		IsA = function(_, class)
			return class == "BasePart"
		end,
	}
	setmetatable(torso, {
		__index = function(_, name)
			return if name == "Position" then player.At else nil
		end,
	})
	return {
		FindFirstChildOfClass = function(_, class)
			return if class == "Humanoid" then { Health = 100 } else nil
		end,
		FindFirstChild = function(_, name)
			return if name == "UpperTorso" then torso else nil
		end,
		GetAttribute = function(_, name)
			return if name == "Sitting" then player.Sitting else nil
		end,
		SetAttribute = function() end,
	}
end

-- One simulated server --------------------------------------------------------------------------

local function newEvent(taskLibrary)
	local handlers = {}
	return {
		Connect = function(_, handler)
			table.insert(handlers, handler)
		end,
		Fire = function(self, ...)
			local order = table.clone(handlers)
			if self.Backwards then
				order = {}
				for _, handler in handlers do
					table.insert(order, 1, handler)
				end
			end
			for _, handler in order do
				taskLibrary.spawn(handler, ...)
			end
		end,
	}
end

-- About how many bytes Roblox needs for a value in a remote event: one for the type, text with its length, eight for a
-- number, a count for every table and its keys as text.
function Sim.bytes(value)
	local kind = type(value)
	if kind == "string" then
		return 2 + #value + (if #value > 127 then 1 else 0)
	elseif kind == "number" then
		return 9
	elseif kind == "table" then
		local sum = 3
		local list = #value > 0
		for key, item in value do
			sum += Sim.bytes(item) + (if list then 0 else 1 + #tostring(key))
		end
		return sum
	end
	return 2
end

-- options: Studio, NoStore (GetDataStore fails), Unpublished, TownFirst (it hears PlayerRemoving first), Deep (with the
-- real DeepService), BrokenBody, Deaf
function Sim.server(options)
	options = options or {}
	local server = { Dead = false, Services = {}, Kicked = {}, Notes = {}, Warnings = {}, Direct = {}, Samples = 0 }
	server.Clients = {} -- player -> what that client has: Towns, Events, Mine, Bytes; kept with KingdomPatch as a client does
	local closers = {}
	local players = {}

	local task = {}
	function task.wait(seconds)
		local before = now
		schedule(server, seconds or 0, coroutine.running())
		coroutine.yield()
		return now - before
	end
	function task.spawn(fn, ...)
		local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
		resume(thread, ...)
		return thread
	end

	local function request(storeName, action)
		task.wait(Sim.latency)
		if Sim.outage or now < outageEnds then
			error("502: simulated outage")
		end
		cloud[storeName] = cloud[storeName] or {}
		local result = action(cloud[storeName])
		if Sim.loseReplies then
			error("504: simulated lost reply")
		end
		return result
	end

	local function openStore(_, name)
		local store = {}
		function store:GetAsync(key)
			return request(name, function(values)
				return Sim.copy(values[key])
			end)
		end
		function store:UpdateAsync(key, transform)
			return request(name, function(values)
				local new = transform(Sim.copy(values[key]))
				if new == nil then
					return nil
				end
				Sim.assertStorable(new)
				values[key] = Sim.copy(new)
				return Sim.copy(new)
			end)
		end
		return store
	end

	local guid = 0
	local gameServices = {
		Players = {
			PlayerAdded = newEvent(task),
			PlayerRemoving = newEvent(task),
			GetPlayers = function()
				return table.clone(players)
			end,
		},
		DataStoreService = {
			GetDataStore = function(self, name)
				assert(not options.NoStore, "simulated: no data stores")
				return openStore(self, name)
			end,
		},
		HttpService = {
			GenerateGUID = function()
				guid += 1
				return `{tostring(server)}-{guid}`
			end,
			JSONEncode = function(_, value)
				return string.rep(" ", Sim.jsonLength(value))
			end,
		},
		CollectionService = { AddTag = function() end },
		RunService = {
			Heartbeat = newEvent(task),
			IsStudio = function()
				return options.Studio == true
			end,
		},
	}

	-- Script tree: only names that exist on disk resolve, as in Roblox.
	local paths = {}
	local cache = {}
	local env
	local handlers = {}
	local fakes = {
		-- Remotes with the network cut off: what is sent is noted, and server:send calls the handlers.
		["Shared/Remotes"] = {
			FireClient = function(name, player, value, more)
				server.Direct[name] = (server.Direct[name] or 0) + 1
				if name == "Notify" then
					table.insert(server.Notes, value)
				end
				local client = server.Clients[player]
				if client then
					client.Bytes += 9 + Sim.bytes(value) + (if more == nil then 0 else Sim.bytes(more))
					client.Largest = math.max(client.Largest, Sim.bytes(value))
					if name == "TownState" then
						client.Towns[value.TownId] = Sim.copy(value)
						server.Patch.Fill(client.Towns[value.TownId]) -- as TownStore does
					elseif name == "TownChange" and client.Towns[value] then
						for key in more do
							client.Changes[key] = (client.Changes[key] or 0) + 1
						end
						server.Patch.Apply(client.Towns[value], Sim.copy(more))
					elseif name == "DeepState" then
						client.Deep = Sim.copy(value)
					elseif name == "DeepEvents" then
						for _, event in value do
							table.insert(client.Mine, Sim.copy(event))
						end
					elseif name == "DeepCrew" then
						client.Crew = value
					elseif name == "TownRemoved" then
						client.Towns[value] = nil
					elseif name == "TownEvents" then
						for _, event in more do
							table.insert(client.Events, { TownId = value, Event = event })
						end
					end
				end
			end,
			OnServerEvent = function(name, handler)
				handlers[name] = handler
			end,
		},
	}
	fakes["Root/World/Moss"] = {
		Tier = 4,
		Build = function()
			return { Name = "Old Moss" }
		end,
	}
	fakes["Root/World/DeepDoor"] = { Build = function() end }
	local function node(path, parent)
		local children = {}
		local self
		self = setmetatable({}, {
			__index = function(_, key)
				if key == "Parent" then
					return parent
				elseif key == "WaitForChild" then
					return function(_, name)
						return self[name]
					end
				end
				if children[key] == nil then
					local childPath = `{path}/{key}`
					local exists = sources[childPath] ~= nil or fakes[childPath] ~= nil
					for sourcePath in fakes do
						exists = exists or string.sub(sourcePath, 1, #childPath + 1) == childPath .. "/"
					end
					for sourcePath in sources do
						exists = exists or string.sub(sourcePath, 1, #childPath + 1) == childPath .. "/"
					end
					if not exists then
						error(`{key} is not a member of {path}`, 2)
					end
					children[key] = node(childPath, self)
				end
				return children[key]
			end,
		})
		paths[self] = path
		return self
	end
	local shared = node("Shared", nil)
	gameServices.ReplicatedStorage = {
		Shared = shared,
		WaitForChild = function(self, name)
			return self[name]
		end,
	}

	local function requireNode(target)
		local path = paths[target]
		if fakes[path] then
			return fakes[path]
		elseif cache[path] == nil then
			local chunk = assert(loadstring(sources[path], `={path}`))
			setfenv(chunk, setmetatable({ script = target }, { __index = env }))
			cache[path] = { chunk() }
		end
		return cache[path][1]
	end

	env = setmetatable({
		game = {
			PlaceId = if options.Unpublished then 0 else 1,
			GetService = function(_, name)
				return assert(gameServices[name], `no simulated {name}`)
			end,
			BindToClose = function(_, fn)
				table.insert(closers, fn)
			end,
		},
		task = task,
		os = {
			time = Sim.unixTime,
			clock = function()
				return now
			end,
		},
		warn = function(message)
			table.insert(server.Warnings, message)
		end,
		Vector3 = Sim.Vector3,
		CFrame = {
			new = function(position)
				return { Position = position }
			end,
			lookAt = function(position)
				return { Position = position }
			end,
		},
		Instance = {
			new = function()
				return {}
			end,
		},
		typeof = function(value)
			local meta = getmetatable(value)
			return if meta == Vector then "Vector3" elseif meta == Flat then "Vector2" else typeof(value)
		end,
		workspace = {
			GetAttribute = function(_, name)
				return if options and options.Attributes then options.Attributes[name] else nil
			end,
		},
		Vector2 = {
			new = Sim.Vector2,
		},
		Color3 = {
			new = function(r, g, b)
				return { R = r, G = g, B = b }
			end,
			fromRGB = function(r, g, b)
				return { R = r / 255, G = g / 255, B = b / 255 }
			end,
		},
		Enum = setmetatable({}, {
			__index = function(_, enum)
				return setmetatable({}, {
					__index = function(_, item)
						return `{enum}.{item}`
					end,
				})
			end,
		}),
		require = requireNode,
	}, { __index = getfenv() })

	function server:join(userId)
		local player =
			{ UserId = userId, Name = `User{userId}`, DisplayName = `User{userId}`, Parent = gameServices.Players }
		function player.Kick(kicked, message)
			table.insert(server.Kicked, message)
			server:leave(kicked)
		end
		table.insert(players, player)
		if not options.Deaf then
			server.Clients[player] = { Towns = {}, Events = {}, Mine = {}, Changes = {}, Bytes = 0, Largest = 0 }
			server:send("Ready", player)
		end
		gameServices.Players.PlayerAdded:Fire(player)
		return player
	end

	function server:leave(player)
		local index = table.find(players, player)
		if index then
			table.remove(players, index)
			server.Clients[player] = nil
			gameServices.Players.PlayerRemoving:Fire(player)
			player.Parent = nil
		end
	end

	-- Roblox closing the server: 30 seconds to finish, then everything stops.
	function server:shutdown()
		for _, closer in closers do
			task.spawn(closer)
		end
		for _, player in table.clone(players) do
			server:leave(player)
		end
		Sim.advance(30)
		server.Dead = true
	end

	function server:crash()
		server.Dead = true
	end

	-- What a client sends.
	function server:send(name, player, ...)
		handlers[name](player, ...)
	end

	function server:spawn(fn)
		task.spawn(fn)
	end

	server.Config = requireNode(shared.Config.SaveConfig)
	server.Sensors = {} -- what every body feels now, on top of standing in the shade
	server.Services = {
		BodyService = {
			SetTier = function(_, player, tier)
				player.Tier = tier
			end,
			SetGolem = function(_, player, kind)
				player.Golem = kind
				assert(not options.BrokenBody, "simulated: no body")
			end,
			SetPower = function(_, player, power)
				player.Power = Sim.copy(power)
			end,
			SetMass = function(_, player, levels, settled)
				player.Mass = Sim.copy(levels)
				player.Cliffs = Sim.copy(settled)
			end,
			HoldScale = function(_, player, scale)
				player.Held = scale
			end,
			GetHost = function(_, player)
				if player.Host == nil then
					player.Host = newHost(player)
				end
				return player.Host, 0
			end,
			Teleport = function(_, player, spot)
				player.At = spot.Position + vector(0, 12, 0)
			end,
			IsHero = function(_, player)
				return player.Seat ~= nil
			end,
			BecomeHero = function(_, player, spot, errand)
				player.Seat, player.At = player.At, spot.Position + vector(0, 12, 0)
				player.Character = player.Host
				player.Held = errand and errand.Size
				return true
			end,
			BecomeGolem = function(_, player)
				if player.Seat then
					player.At, player.Seat, player.Held = player.Seat, nil, nil
				end
				return true
			end,
			SetSitting = function() end,
			SetFighting = function(_, player, on)
				player.Fighting = on
			end,
			SetSpeedShare = function() end,
			Push = function() end,
			Sample = function()
				server.Samples += 1
				local sensors = {
					Speed = 0,
					Impact = 0,
					Rain = 0,
					Sun = 0,
					Cold = 0,
					Submerged = 0,
					StillSeconds = 0,
					Night = false,
					Friend = false,
				}
				for key, value in server.Sensors do
					sensors[key] = value
				end
				return sensors
			end,
		},
		BridgeService = {
			IsOpen = function()
				return false
			end,
		},
		WorldService = {
			SunAt = function()
				return 1
			end,
			IsNight = function()
				return false
			end,
		},
	}
	server.Patch = requireNode(shared.KingdomPatch)
	-- A shared module as this server has it, for example "Sim/KingdomSim"
	function server.Load(path)
		local target = shared
		for name in string.gmatch(path, "[^/]+") do
			target = target[name]
		end
		return requireNode(target)
	end
	local servicesNode = node("Server", node("Root", nil))
	local ordered = {}
	local names = { "ProfileService", "StateService", "NpcService", "TownService" }
	if options.Deep then
		table.insert(names, "DeepService")
	end
	for _, name in names do
		local service = requireNode(servicesNode[name])
		server.Services[name] = service
		table.insert(ordered, { Name = name, Service = service })
	end
	if options.TownFirst then
		gameServices.Players.PlayerRemoving.Backwards = true
	end
	-- In a thread, because Init may wait for a data store.
	task.spawn(function()
		for _, entry in ordered do
			if entry.Service.Init then
				entry.Service:Init(server.Services)
			end
		end
		for _, entry in ordered do
			if entry.Service.Start then
				task.spawn(entry.Service.Start, entry.Service)
			end
		end
	end)
	if options.Deep then
		task.spawn(coroutine.create(function()
			while true do
				gameServices.RunService.Heartbeat:Fire(task.wait(1 / 20))
			end
		end))
	end
	Sim.advance(1)
	return server
end

return Sim
