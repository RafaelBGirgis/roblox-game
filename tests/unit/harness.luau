--!nonstrict
-- Unit-test harness: runs the real modules from src/shared outside Roblox with the `luau` CLI.
--
-- The CLI cannot read files and gives required modules a read-only global table, so `run.py` first
-- writes every src/shared/**/*.luau file into a generated table of source strings. This harness compiles
-- those strings with `loadstring` and runs each one in an environment that has:
--   * `script`  - a fake Instance whose Parent/child chain mirrors the Rojo tree (ReplicatedStorage.Shared...)
--   * `require` - resolves a fake Instance to the real module it stands for (cached, like Roblox)
--   * `Color3`, `DateTime` - the minimal Roblox globals the tested modules touch
-- Everything else (math, string, table, typeof, ...) is the CLI's own.
local Harness = {}

-- ---------------------------------------------------------------------------------------------------
-- Roblox stand-ins
-- ---------------------------------------------------------------------------------------------------
local Color3 = {}
Color3.__index = Color3

function Color3.new(r: number?, g: number?, b: number?)
	return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, Color3)
end

function Color3.fromRGB(r: number?, g: number?, b: number?)
	return Color3.new((r or 0) / 255, (g or 0) / 255, (b or 0) / 255)
end

function Color3:Lerp(goal, alpha: number)
	return Color3.new(
		self.R + (goal.R - self.R) * alpha,
		self.G + (goal.G - self.G) * alpha,
		self.B + (goal.B - self.B) * alpha
	)
end

function Color3.__eq(a, b)
	return a.R == b.R and a.G == b.G and a.B == b.B
end

-- Days since 1970-01-01 for a proleptic Gregorian date, and back (Howard Hinnant's algorithms).
local function daysFromCivil(year: number, month: number, day: number): number
	local y = if month <= 2 then year - 1 else year
	local era = y // 400
	local yoe = y - era * 400
	local doy = (153 * (month + (if month > 2 then -3 else 9)) + 2) // 5 + day - 1
	local doe = yoe * 365 + yoe // 4 - yoe // 100 + doy
	return era * 146097 + doe - 719468
end

local function civilFromDays(days: number): (number, number, number)
	local z = days + 719468
	local era = z // 146097
	local doe = z - era * 146097
	local yoe = (doe - doe // 1460 + doe // 36524 - doe // 146096) // 365
	local doy = doe - (365 * yoe + yoe // 4 - yoe // 100)
	local mp = (5 * doy + 2) // 153
	local day = doy - (153 * mp + 2) // 5 + 1
	local month = if mp < 10 then mp + 3 else mp - 9
	local year = yoe + era * 400 + (if month <= 2 then 1 else 0)
	return year, month, day
end

local DateTime = {}
DateTime.__index = DateTime

function DateTime.fromUnixTimestamp(unixTime: number)
	return setmetatable({ UnixTimestamp = math.floor(unixTime) }, DateTime)
end

function DateTime.fromUniversalTime(
	year: number?,
	month: number?,
	day: number?,
	hour: number?,
	minute: number?,
	second: number?
)
	local days = daysFromCivil(year or 1970, month or 1, day or 1)
	return DateTime.fromUnixTimestamp(days * 86400 + (hour or 0) * 3600 + (minute or 0) * 60 + (second or 0))
end

function DateTime:ToUniversalTime()
	local t = self.UnixTimestamp
	local days = t // 86400
	local rest = t - days * 86400
	local year, month, day = civilFromDays(days)
	return {
		Year = year,
		Month = month,
		Day = day,
		Hour = rest // 3600,
		Minute = (rest % 3600) // 60,
		Second = rest % 60,
		Millisecond = 0,
	}
end

Harness.Color3 = Color3
Harness.DateTime = DateTime

-- Unix seconds for a UTC date/time (test helper).
function Harness.utc(year: number, month: number, day: number, hour: number?, minute: number?, second: number?): number
	return DateTime.fromUniversalTime(year, month, day, hour, minute, second).UnixTimestamp
end

-- ---------------------------------------------------------------------------------------------------
-- Module loader
-- ---------------------------------------------------------------------------------------------------
local sources: { [string]: string } = {} -- "Economy", "Config/SeedConfig", ... -> file contents
local loaded: { [string]: { value: any } } = {}
local loading: { [string]: boolean } = {}
local instancePaths = setmetatable({}, { __mode = "k" }) -- fake Instance -> source path

local function isFolder(path: string): boolean
	local prefix = path .. "/"
	for key in sources do
		if string.sub(key, 1, #prefix) == prefix then
			return true
		end
	end
	return false
end

-- A fake Instance. Children are created on first access, and only for names that exist on disk.
local function newInstance(name: string, path: string, parent: any)
	local children = {}
	local instance
	instance = setmetatable({}, {
		__index = function(_, key)
			if key == "Name" then
				return name
			elseif key == "Parent" then
				return parent
			end
			local child = children[key]
			if child == nil then
				local childPath = if path == "" then key else `{path}/{key}`
				if sources[childPath] == nil and not isFolder(childPath) then
					error(`{key} is not a valid member of {name} (no src/shared/{childPath}.luau)`, 2)
				end
				child = newInstance(key, childPath, instance)
				children[key] = child
			end
			return child
		end,
		__newindex = function()
			error("fake Instances are read-only", 2)
		end,
		__tostring = function()
			return name
		end,
	})
	instancePaths[instance] = path
	return instance
end

local replicatedStorage: any = { Name = "ReplicatedStorage" }
local shared: any = nil

local baseEnv = getfenv()

local function requireFake(target: any): any
	local path = instancePaths[target]
	if path == nil then
		error("harness require: expected a fake Instance from the script tree, got " .. typeof(target), 2)
	end
	local cached = loaded[path]
	if cached then
		return cached.value
	end
	local source = sources[path]
	if source == nil then
		error(`harness require: src/shared/{path}.luau is a folder or does not exist`, 2)
	end
	if loading[path] then
		error(`harness require: cyclic require of {path}`, 2)
	end
	local chunk, compileError = loadstring(source, `=src/shared/{path}.luau`)
	if chunk == nil then
		error(`harness require: could not compile src/shared/{path}.luau: {compileError}`, 2)
	end
	local env = setmetatable({
		script = target,
		require = requireFake,
		Color3 = Color3,
		DateTime = DateTime,
	}, { __index = baseEnv })
	setfenv(chunk, env)
	loading[path] = true
	local value = chunk()
	loading[path] = nil
	loaded[path] = { value = value }
	return value
end

-- Called once by the generated entry file with the table of source strings.
function Harness.configure(sourceTable: { [string]: string })
	sources = sourceTable
	loaded = {}
	shared = newInstance("Shared", "", replicatedStorage)
	replicatedStorage.Shared = shared
end

-- Loads a real module by its path under src/shared, e.g. load("Economy") or load("Config/SeedConfig").
function Harness.load(path: string): any
	local instance = shared
	for part in string.gmatch(path, "[^/]+") do
		instance = instance[part]
	end
	return requireFake(instance)
end

-- ---------------------------------------------------------------------------------------------------
-- Assertions
-- ---------------------------------------------------------------------------------------------------
local passed, failed, known, total = 0, 0, 0, 0
local failures: { string } = {}
local knownFailures: { string } = {}
local currentSection = ""

local function show(value: any): string
	if type(value) == "string" then
		return string.format("%q", value)
	end
	return tostring(value)
end

local function deepEqual(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local function fail(message: string)
	error(message, 0)
end

function Harness.section(name: string)
	currentSection = name
	print(`\n== {name} ==`)
end

function Harness.check(condition: any, message: string?)
	if not condition then
		fail(message or "check failed")
	end
end

-- expect(value, label?).toBe(...) etc. `label` is added to the failure message (useful inside loops).
function Harness.expect(actual: any, label: string?)
	local prefix = if label then label .. ": " else ""
	local matchers = {}
	function matchers.toBe(expected: any)
		if actual ~= expected then
			fail(`{prefix}expected {show(expected)}, got {show(actual)}`)
		end
	end
	function matchers.toBeNear(expected: number, epsilon: number?)
		if type(actual) ~= "number" or math.abs(actual - expected) > (epsilon or 1e-9) then
			fail(`{prefix}expected about {show(expected)}, got {show(actual)}`)
		end
	end
	function matchers.toEqual(expected: any)
		if not deepEqual(actual, expected) then
			fail(`{prefix}tables differ (expected {show(expected)}, got {show(actual)})`)
		end
	end
	function matchers.toBeNil()
		if actual ~= nil then
			fail(`{prefix}expected nil, got {show(actual)}`)
		end
	end
	function matchers.toBeTruthy()
		if not actual then
			fail(`{prefix}expected a truthy value, got {show(actual)}`)
		end
	end
	return matchers
end

local function fullName(name: string): string
	return if currentSection ~= "" then `{currentSection} > {name}` else name
end

function Harness.test(name: string, fn: () -> ())
	total += 1
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print(`PASS  {fullName(name)}`)
	else
		failed += 1
		table.insert(failures, `{fullName(name)}: {err}`)
		print(`FAIL  {fullName(name)}\n      {err}`)
	end
end

-- A test that is expected to fail because of a real, reported problem in src/ (not in the tests).
-- It is printed as KNOWN-FAIL and does not fail the run. If it starts passing, the run fails so the
-- marker gets removed.
function Harness.knownFailure(name: string, reason: string, fn: () -> ())
	total += 1
	local ok, err = pcall(fn)
	if ok then
		failed += 1
		table.insert(failures, `{fullName(name)}: marked as a known failure but it passed - use test() now`)
		print(`FAIL  {fullName(name)}\n      marked as a known failure but it passed - change knownFailure() to test()`)
	else
		known += 1
		table.insert(knownFailures, `{fullName(name)}: {reason}`)
		print(`KNOWN-FAIL  {fullName(name)}\n      reason: {reason}\n      got: {err}`)
	end
end

-- Prints the totals. The last line is parsed by run.py to pick the exit code.
function Harness.finish(): number
	print("")
	if #knownFailures > 0 then
		print("Known failures (real problems in src/, see tests/unit/README.md):")
		for _, line in knownFailures do
			print("  - " .. line)
		end
	end
	if #failures > 0 then
		print("Failures:")
		for _, line in failures do
			print("  - " .. line)
		end
	end
	print(`UNIT RESULT: total={total} passed={passed} failed={failed} known_failures={known}`)
	return failed
end

return Harness
