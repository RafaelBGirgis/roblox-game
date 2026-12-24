--!nonstrict
-- Runs the kit's real server scripts outside Roblox, on simulated servers that share one set of data stores.
-- Time is virtual: Sim.advance(60) plays a minute in an instant. Only what the kit uses is imitated, and it is an
-- imitation: passing here shows the logic is right, not that Roblox behaves the same.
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

-- Roblox refuses to store anything but plain data.
local function assertStorable(value)
	local kind = type(value)
	if kind == "table" then
		for key, item in value do
			assert(type(key) == "string" or type(key) == "number", "data store: bad key type")
			assertStorable(item)
		end
	else
		assert(kind == "string" or kind == "number" or kind == "boolean", `data store: can't store a {kind}`)
		assert(value == value, "data store: can't store NaN")
	end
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

-- One simulated server --------------------------------------------------------------------------

local function newEvent(taskLibrary)
	local handlers = {}
	return {
		Connect = function(_, handler)
			table.insert(handlers, handler)
		end,
		Fire = function(_, ...)
			for _, handler in table.clone(handlers) do
				taskLibrary.spawn(handler, ...)
			end
		end,
	}
end

local function newInstance(className)
	local instance = { ClassName = className, Name = className }
	function instance:FindFirstChild(name)
		for _, child in self.Children or {} do
			if child.Name == name then
				return child
			end
		end
		return nil
	end
	function instance:IsA(name)
		return self.ClassName == name
	end
	return setmetatable({}, {
		__index = instance,
		__newindex = function(self, key, value)
			if key == "Parent" and type(value) == "table" then
				value.Children = value.Children or {}
				table.insert(value.Children, self)
			end
			instance[key] = value
		end,
	})
end

-- options: Studio, Unpublished, Config (overrides for KitConfig)
function Sim.server(options)
	options = options or {}
	local server = { Dead = false, Services = {}, Funnel = {}, Events = {}, Kicked = {} }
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
	function task.delay(seconds, fn, ...)
		schedule(server, seconds, coroutine.create(fn), ...)
	end

	function task.cancel(thread)
		coroutine.close(thread)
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
				assertStorable(new)
				values[key] = Sim.copy(new)
				return Sim.copy(new)
			end)
		end
		function store:GetSortedAsync(ascending, pageSize)
			return request(name, function(values)
				local rows = {}
				for key, value in values do
					table.insert(rows, { key = key, value = value })
				end
				table.sort(rows, function(a, b)
					return if ascending then a.value < b.value else a.value > b.value
				end)
				local page = table.move(rows, 1, math.min(pageSize, #rows), 1, {})
				return {
					GetCurrentPage = function()
						return page
					end,
				}
			end)
		end
		return store
	end

	local marketplace = {}
	local guid = 0
	local gameServices = {
		Players = {
			PlayerAdded = newEvent(task),
			PlayerRemoving = newEvent(task),
			GetPlayers = function()
				return table.clone(players)
			end,
			GetPlayerByUserId = function(_, userId)
				for _, player in players do
					if player.UserId == userId then
						return player
					end
				end
				return nil
			end,
			GetNameFromUserIdAsync = function(_, userId)
				return `User{userId}`
			end,
		},
		DataStoreService = { GetDataStore = openStore, GetOrderedDataStore = openStore },
		HttpService = {
			GenerateGUID = function()
				guid += 1
				return `{tostring(server)}-{guid}`
			end,
		},
		RunService = {
			IsStudio = function()
				return options.Studio == true
			end,
		},
		MarketplaceService = marketplace,
		AnalyticsService = {
			LogOnboardingFunnelStepEvent = function(_, player, number, name)
				table.insert(server.Funnel, { UserId = player.UserId, Number = number, Name = name })
			end,
			LogCustomEvent = function(_, player, name, value, fields)
				table.insert(server.Events, { UserId = player.UserId, Name = name, Value = value, Fields = fields })
			end,
		},
	}

	-- Script tree: only names that exist on disk resolve, as in Roblox.
	local paths = {}
	local cache = {}
	local env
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
					local exists = sources[childPath] ~= nil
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
		WaitForChild = function(_, name)
			assert(name == "Shared")
			return shared
		end,
	}

	local function requireNode(target)
		local path = paths[target]
		if cache[path] == nil then
			local chunk = assert(loadstring(sources[path], `={path}`))
			setfenv(chunk, setmetatable({ script = target }, { __index = env }))
			cache[path] = { chunk() }
		end
		return cache[path][1]
	end

	local enumName = setmetatable({}, {
		__index = function(_, name)
			return { Name = name }
		end,
	})
	local decisions = { PurchaseGranted = "Granted", NotProcessedYet = "NotYet" }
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
			server.LastWarning = message
		end,
		Instance = { new = newInstance },
		Enum = { ProductPurchaseDecision = decisions, AnalyticsCustomFieldKeys = enumName },
		require = requireNode,
	}, { __index = getfenv() })

	function server:join(userId)
		local player = { UserId = userId, Name = `User{userId}`, Parent = gameServices.Players }
		function player:FindFirstChild(name)
			for _, child in self.Children or {} do
				if child.Name == name then
					return child
				end
			end
			return nil
		end
		function player.Kick(kicked, message)
			table.insert(server.Kicked, message)
			server:leave(kicked)
		end
		table.insert(players, player)
		gameServices.Players.PlayerAdded:Fire(player)
		return player
	end

	function server:leave(player)
		local index = table.find(players, player)
		if index then
			table.remove(players, index)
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

	-- What Roblox does with an unfinished purchase. Returns a table whose Decision is set once the game answers.
	function server:receipt(userId, productId, purchaseId)
		local answer = {}
		task.spawn(function()
			answer.Decision =
				marketplace.ProcessReceipt({ PlayerId = userId, ProductId = productId, PurchaseId = purchaseId })
		end)
		return answer
	end

	function server:spawn(fn)
		task.spawn(fn)
	end

	local config = requireNode(shared.Config.KitConfig)
	for key, value in options.Config or {} do
		config[key] = value
	end

	local servicesNode = node("Services", nil)
	local ordered = {}
	for path in sources do
		local name = string.match(path, "^Services/(.+)$")
		if name then
			local service = requireNode(servicesNode[name])
			server.Services[name] = service
			table.insert(ordered, { Name = name, Service = service })
		end
	end
	table.sort(ordered, function(a, b)
		local pa, pb = a.Service.Priority or 100, b.Service.Priority or 100
		if pa ~= pb then
			return pa < pb
		end
		return a.Name < b.Name
	end)
	server.Config = config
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
	Sim.advance(1)
	return server
end

-- Loads a shared module on its own, e.g. Sim.shared("Period").
function Sim.shared(name)
	return assert(loadstring(sources[`Shared/{name}`], `={name}`))()
end

return Sim
