-- How the land gets its shapes (Shared/Models, DESIGN.md "First look"): at once close to a golem, further away the nearest first
-- and only a few new shapes at a time, and in the end everything a golem can see. Real rules and numbers, blocks for meshes.
local luau = require("@lune/luau")
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Loader = require("./roblox_loader")

local DetailRules = Loader.Require("src/shared/DetailRules.luau")
local LoadingConfig = Loader.Require("src/shared/Config/LoadingConfig.luau")
local Vector3, CFrame, Instance = roblox.Vector3, roblox.CFrame, roblox.Instance

local passed, failed = 0, 0
local function check(ok: boolean, what: string)
	if ok then
		passed += 1
	else
		failed += 1
		print(`FAIL {what}`)
	end
end

-- 60 shapes of 30 studs, two of each, every 15 studs along a line, the furthest first; one more out of sight
local KINDS, STEP = 60, 15
local data = {}
for index = 1, KINDS do
	data[`Shape{index}`] = { Size = Vector3.one * 30, At = Vector3.zero, Tris = 10, Color = roblox.Color3.new() }
end
data.Lost = data.Shape1

local ready, whenReady, placedAt = false, {}, nil
local Meshes = {}
function Meshes.Find(set)
	return if ready and set == LoadingConfig.Sets[1] then {} else nil
end
function Meshes.Get(_, name)
	if not ready then
		return nil
	end
	local mesh = Instance.new("MeshPart")
	mesh.Name = name
	return mesh
end
function Meshes.When(set, callback)
	whenReady[set] = whenReady[set] or {}
	table.insert(whenReady[set], callback)
end

local world = Instance.new("Folder")
local function dressed(): (number, { [string]: number })
	local count, kinds = 0, {}
	for _, part in world:GetChildren() do
		if part:IsA("MeshPart") then
			count += 1
			kinds[part.Name] = (kinds[part.Name] or 0) + 1
		end
	end
	return count, kinds
end
local function kindsNow(): number
	local _, kinds = dressed()
	local count = 0
	for _ in kinds do
		count += 1
	end
	return count
end
function Meshes.SetPlaced()
	placedAt = kindsNow()
end

-- `task` that only counts: every wait is a step the test takes
local threads, delayed = {}, {}
local clock = {
	wait = function(seconds)
		return coroutine.yield(seconds or 0)
	end,
	spawn = function(what)
		local thread = if type(what) == "thread" then what else coroutine.create(what)
		local ok, waits = coroutine.resume(thread)
		assert(ok, waits)
		if coroutine.status(thread) ~= "dead" then
			table.insert(threads, { Thread = thread, Waits = waits })
		end
	end,
	delay = function(seconds, what)
		table.insert(delayed, { Seconds = seconds, What = what })
	end,
}
-- Goes on until everybody has waited for the next look
local function look()
	local short = true
	while short do
		short = false
		local now = threads
		threads = {}
		for _, one in now do
			clock.spawn(one.Thread)
		end
		for _, one in threads do
			short = short or one.Waits == 0
		end
	end
end

local config = setmetatable({ LoadingConfig = LoadingConfig, ModelData = {} }, {
	__index = function(_, key)
		error(`no config {key}`)
	end,
})
for _, set in LoadingConfig.Sets do
	config.ModelData[set] = data
end
local golems = { Vector3.zero }
local Models = luau.load(fs.readFile("src/shared/Models.luau"), {
	debugName = "Models",
	injectGlobals = true,
	environment = {
		game = {
			GetService = function()
				return {}
			end,
		},
		script = { Parent = { Config = config, DetailRules = DetailRules, Meshes = Meshes } },
		require = function(module)
			return module
		end,
		task = clock,
		Instance = Instance,
		CFrame = CFrame,
		Vector3 = Vector3,
		Color3 = roblox.Color3,
		Enum = roblox.Enum,
	},
})()

local set = LoadingConfig.Sets[1]
for index = KINDS, 1, -1 do
	for side = -1, 1, 2 do
		Models.Place(world, set, `Shape{index}`, CFrame.new(index * STEP * side, 0, 0))
	end
end
Models.Place(world, set, "Lost", CFrame.new(5000, 0, 0))
Models.HoldLand(function()
	return golems
end)
check(dressed() == 0, "nothing is dressed before the meshes are there")

ready = true
-- One set is there, the others never come: the patience of HoldMost ends
for _, one in delayed do
	if one.Seconds == LoadingConfig.HoldMost then
		clock.spawn(one.What)
	end
end
local near = LoadingConfig.DressAtOnce // STEP
check(kindsNow() == near, `everything near is there at once: {kindsNow()} of {near}`)
check(placedAt == near, "and only then the cover hears of it")

local before, quiet, most, looks = near, 0, 0, 0
local nearestFirst = true
while looks < 100 do
	looks += 1
	look()
	local count, kinds = dressed()
	local now = kindsNow()
	most = math.max(most, now - before)
	if now == near then
		quiet += 1
	end
	for index = 1, now do
		nearestFirst = nearestFirst and kinds[`Shape{index}`] == 2
	end
	before = now
	if count == 2 * KINDS then
		break
	end
end
check(most <= LoadingConfig.DressNew, `never more than {LoadingConfig.DressNew} new shapes in one look, was {most}`)
check(quiet >= near // LoadingConfig.DressNew, `the first ones have time to come in: {quiet} looks without a new one`)
check(nearestFirst, "the nearest come first, both of each")
check(looks <= KINDS // LoadingConfig.DressNew + 3, `all that can be seen is there after {looks} looks`)
check(kindsNow() == KINDS, "and what nobody can see is not")

-- More of a known shape don't wait: a golem walks to where only those stand
ready = false
for index = 1, 20 do
	Models.Place(world, set, `Shape{index}`, CFrame.new(-3000, 0, index))
end
ready = true
for _, callback in whenReady[set] do
	callback()
end
golems = { Vector3.new(-3000, 0, 250) }
local count = dressed()
look()
check(dressed() == count + 20, `shapes that are known come all at once: {dressed() - count} of 20`)

-- A teleport
golems = {}
clock.spawn(function()
	Models.Dress({ Vector3.new(5000, 0, 100) })
end)
local _, kinds = dressed()
check(kinds.Lost == 1, "a teleport finds its place dressed")

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
