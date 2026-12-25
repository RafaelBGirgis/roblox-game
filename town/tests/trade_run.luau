-- The caravans and the little kingdoms as they stand and walk (TRADE.md): the real client controllers against a pretend town.
-- Every wagon stays on the ground, moves smoothly at a walking pace, looks where it goes, and is gone when it is home.
--   lune run tests/trade_run.luau
local roblox = require("@lune/roblox")
local Loader = require("./roblox_loader")

local environment = Loader.Environment
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local clock = 1000
local beat = nil
local moved = 0
local function check(value, text)
	if not value then
		error(text, 2)
	end
end
local function nothing() end

local camera = roblox.Instance.new("Camera")
camera.CFrame = CFrame.new(0, 80, 0)
local world = roblox.Instance.new("Workspace")
world.CurrentCamera = camera
roblox.implementMethod("Workspace", "BulkMoveTo", function(_, parts, frames)
	check(#parts == #frames, "parts without frames")
	moved = #parts
	for index, part in parts do
		local at = frames[index]
		check(at.X == at.X and at.Y == at.Y and at.Z == at.Z, "a frame of nothing")
		part.CFrame = at
	end
end)
environment.workspace = world
environment.os = {
	clock = function()
		return clock
	end,
}
environment.task = {
	wait = function()
		coroutine.yield()
	end,
	delay = nothing,
	spawn = nothing,
}

environment.Random = {
	new = function(seed)
		local dice = seed
		local function roll()
			dice = (dice * 16807 + 11) % 2147483647
			return dice / 2147483647
		end
		return {
			NextNumber = function(_, low, high)
				return low + roll() * (high - low)
			end,
			NextInteger = function(_, low, high)
				return low + math.floor(roll() * (high - low + 1))
			end,
		}
	end,
}
local level = "High"
Loader.Replace("src/client/Ui/Settings.luau", {
	Level = function()
		return level
	end,
	Changed = { Connect = nothing },
})
local service = environment.game.GetService
environment.game = setmetatable({
	GetService = function(self, name)
		if name == "RunService" then
			return {
				IsClient = function()
					return true
				end,
				Heartbeat = {
					Connect = function(_, fn)
						beat = fn
					end,
				},
			}
		end
		return service(self, name)
	end,
}, { __index = environment.game })
Loader.Replace("src/shared/Meshes.luau", { Get = nothing, When = nothing, Want = nothing })

local Land = Loader.Require("src/shared/World/Land.luau")
local Realms = Loader.Require("src/shared/Config/RealmConfig.luau").Realms
local Trade = Loader.Require("src/shared/Sim/Trade.luau")
local Config = Loader.Require("src/shared/Config/TradeConfig.luau")
local Goods = Loader.Require("src/shared/Config/GoodsConfig.luau")
local Caravans = Loader.Require("src/client/Controllers/CaravanController.luau")
local Kingdoms = Loader.Require("src/client/Controllers/RealmController.luau")

-- Read now: Lune cannot read a file inside a coroutine that is resumed by hand
Loader.Require("src/shared/Config/ModelData/WorldRealm.luau")

local golem = Vector3.new(0, 10, 0)
local towns = {}
local store = {
	All = function()
		return towns
	end,
	BodyOf = function()
		return {
			GetPivot = function()
				return CFrame.new(golem)
			end,
		}
	end,
}
local function town()
	local state = {
		TownId = 1,
		MostPeople = 600,
		NextId = 1,
		Clock = 0,
		Coins = 0,
		Buildings = { { Id = 1, Kind = "Market", Progress = 1, Health = 1 } },
		Goods = {},
		Limits = {},
		Trade = Trade.new(),
		Totals = {},
	}
	for good in Goods do
		state.Goods[good], state.Limits[good] = 100, 100
	end
	for id in Realms do
		Trade.Meet(state, id)
	end
	return state
end

local root = nil
Caravans:Init({ TownStore = store })
Caravans:Start()
for _, item in environment.workspace:GetChildren() do
	if item.Name == "Caravans" then
		root = item
	end
end
check(root and beat, "nothing started")

local STEP = 1 / 30
local function wagons()
	local list = {}
	for _, folder in root:GetChildren() do
		local cover = folder:FindFirstChild("Cover")
		if cover and cover.CFrame.Position.Y > -400 then
			table.insert(list, cover)
		end
	end
	return list
end

-- One whole trip to a kingdom, with the camera flying over the first wagon
local function follow(id: string, walkAway: boolean?)
	golem = Vector3.new(0, 10, 0)
	local state = town()
	towns = { state }
	check(Trade.Send(state, id, Config.Markets[id].Wants[1], "Coins", false, 0, 0))
	local caravan = state.Trade.Caravans[1]
	local length = caravan.Way * 2 + Config.MarketSeconds
	local last, seen, fastest, most = {}, 0, 0, 0
	local home = nil
	-- What is far from its ends is stepped over quickly
	for step = 1, math.ceil(length / STEP) do
		clock += STEP
		beat(STEP)
		local list = wagons()
		most = math.max(most, #list)
		if walkAway and step == math.ceil((caravan.Way + 40) / STEP) then
			golem = Vector3.new(150, 10, -120)
		end
		if list[1] then
			seen += 1
			camera.CFrame = CFrame.new(list[1].CFrame.Position + Vector3.new(0, 60, 0))
			home = list[1].CFrame.Position
		end
		if step % 10 == 0 then
			local now = {}
			for index, cover in list do
				local at = cover.CFrame.Position
				now[index] = at
				local ground = Land.WaterAt(at.X, at.Z) or Land.StandAt(at.X, at.Z)
				local up = at.Y - ground - 2.842 * Config.Look.Scale
				check(math.abs(up) < 2.5, `{id}: a wagon {up} studs off the ground at {at}`)
				local before = if #list == #last then last[index] else nil
				if before then
					local way = (at - before) * Vector3.new(1, 0, 1)
					fastest = math.max(fastest, way.Magnitude / (STEP * 10))
					if way.Magnitude > 1 then
						local front = cover.CFrame.LookVector
						check(front:Dot(way.Unit) > 0.6, `{id}: a wagon goes sideways or backwards at {at}`)
					end
				end
			end
			last = now
		end
	end
	check(seen > length / STEP * 0.6, `{id}: seen in {seen} of {length / STEP} frames`)
	check(most == 4, `{id}: {most} wagons of a town of 600`)
	check(fastest < Config.Speed * Config.Look.Hurry + 4, `{id}: {fastest} studs a second`)
	check((home - golem).Magnitude < 40, `{id}: ended {(home - golem).Magnitude} studs from the golem`)
	print(`  {id}: {length} s, at most {math.round(fastest * 10) / 10} studs a second`)
	towns = { town() }
	for _ = 1, 40 do
		clock += STEP
		beat(STEP)
	end
	check(#root:GetChildren() == 0, `{id}: wagons left behind`)
end
follow("Harrowmead")
follow("Harrowmead", true)
follow("Hoarhold")

-- No more wagons than the machine can draw
for name, most in Config.Look.Most do
	level = name
	towns = {}
	for index = 1, 6 do
		local state = town()
		check(Trade.Send(state, "Harrowmead", "Wood", "Coins", false, 0, 0))
		state.TownId = index
		towns[index] = state
	end
	camera.CFrame = CFrame.new(0, 60, 0)
	for _ = 1, 60 do
		clock += STEP
		beat(STEP)
	end
	check(#root:GetChildren() == most, `{name}: {#root:GetChildren()} wagons, not {most}`)
	print(`  {name}: {most} wagons, {moved} parts`)
	towns = {}
	for _ = 1, 40 do
		beat(STEP)
	end
end

-- The kingdoms: built when near, on the ground, taken away when far
level = "High"
Kingdoms:Init()
local thread = coroutine.create(Kingdoms.Start)
check(coroutine.resume(thread, Kingdoms))
local kingdoms = nil
for _, item in environment.workspace:GetChildren() do
	if item.Name == "Realms" then
		kingdoms = item
	end
end
for id, realm in Realms do
	camera.CFrame = CFrame.new(realm.X, 100, realm.Z)
	for _ = 1, 4 do
		local ok, problem = coroutine.resume(thread)
		check(ok, problem)
	end
	local made = kingdoms:FindFirstChild(id)
	check(made, `{id} is not there`)
	local count, low, high = 0, math.huge, -math.huge
	for _, part in made:GetDescendants() do
		if part:IsA("BasePart") then
			count += 1
			check(part.Anchored and not part.CanCollide, `{id}: {part.Name} can be bumped into`)
			if part.Name == "Wall" then
				low, high = math.min(low, part.CFrame.Position.Y), math.max(high, part.CFrame.Position.Y)
			end
		end
	end
	check(count > 60 and count < 160, `{id}: {count} parts`)
	print(`  {id}: {count} parts, its walls climb {math.round(high - low)} studs`)
end
camera.CFrame = CFrame.new(0, 100, 9000)
coroutine.resume(thread)
coroutine.resume(thread)
check(#kingdoms:GetChildren() == 0, "kingdoms nobody sees are still there")
print("trade run: all checks passed")
