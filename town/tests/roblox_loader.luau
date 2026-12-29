-- Loads the game's modules in Lune (https://lune-org.github.io) with real Roblox data types and a small `game`.
-- Run from the town folder. local Loader = require("./roblox_loader"); local Layout = Loader.Require("src/server/World/Layout.luau")
--
-- Caverns (CAVERNS.md): with TOWN_CAVERNS=1 in the environment, or after Loader.Caverns(true) and before anything is
-- loaded, Config/GridConfig is read with its switch on, otherwise with it off, whatever its line `local CAVERNS = true` says.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Loader = {}
local MOUNTS =
	{ ["src/shared/Util"] = "../src/shared/Util", ["src/shared/Remotes.luau"] = "../src/shared/Remotes.luau" }

local cache = {}
local SWITCH =
	{ File = "src/shared/Config/GridConfig.luau", Off = "local CAVERNS = false\n", On = "local CAVERNS = true\n" }
local caverns = process.env.TOWN_CAVERNS ~= nil and process.env.TOWN_CAVERNS ~= "" and process.env.TOWN_CAVERNS ~= "0"

-- Listed up front: Lune cannot touch the disk inside a metamethod.
local files, folders = {}, {}
local function list(folder: string)
	folders[folder] = true
	for _, name in fs.readDir(folder) do
		local path = `{folder}/{name}`
		if fs.isDir(path) then
			list(path)
		else
			files[path] = true
		end
	end
end
list("src")
list("../src/shared/Util")
files["../src/shared/Remotes.luau"] = true

-- A folder with an init.luau is a module with children, as in Rojo.
local function node(file: string): any
	local path = file:gsub("/init%.luau$", "")
	return setmetatable({ __path = file }, {
		__index = function(self, key: string)
			if key == "Parent" then
				return node((path:match("^(.*)/[^/]+$")))
			elseif key == "WaitForChild" then
				return function(_: any, name: string)
					return self[name]
				end
			elseif key == "FindFirstChild" then
				return function(_, name: string)
					local child = `{path}/{name}`
					return if files[`{child}.luau`] or folders[child] then self[name] else nil
				end
			end
			local folder = `{path}/{key}`
			folder = MOUNTS[folder] or folder
			local module = MOUNTS[folder .. ".luau"] or folder .. ".luau"
			if files[module] then
				return node(module)
			elseif folders[folder] then
				return node(if files[`{folder}/init.luau`] then `{folder}/init.luau` else folder)
			end
			error(`no module {key} in {path}`)
		end,
	})
end

local shared = setmetatable({}, {
	__index = function(_, key)
		if key == "WaitForChild" then
			return function(_, name: string)
				assert(name == "Shared", name)
				return node("src/shared")
			end
		end
		assert(key == "Shared", key)
		return node("src/shared")
	end,
})

local environment = {
	game = {
		GetService = function(_, name: string)
			return if name == "ReplicatedStorage" then shared else {}
		end,
	},
}
for name, value in roblox do
	environment[name] = value
end
-- Nothing that is put off happens in a test: Lune would wait for it at the end.
local later = table.clone(require("@lune/task")) :: any
later.delay = function() end
environment.task = later

-- Lune 0.10's CFrame.lookAt returns the inverse rotation, so tests get a correct one.
local function lookAt(from: any, to: any, up: any?): any
	local back = (from - to).Unit
	local right = (up or roblox.Vector3.yAxis):Cross(back).Unit
	local top = back:Cross(right)
	return roblox.CFrame.new(
		from.X,
		from.Y,
		from.Z,
		right.X,
		top.X,
		back.X,
		right.Y,
		top.Y,
		back.Y,
		right.Z,
		top.Z,
		back.Z
	)
end
local function lookAlong(at, way, up)
	return lookAt(at, at + way, up)
end
environment.CFrame = setmetatable({ lookAt = lookAt, lookAlong = lookAlong }, { __index = roblox.CFrame })

Loader.Shared = node("src/shared")
Loader.Environment = environment -- add stand-ins here before loading a module that needs them

-- Gives every module that asks for this path `value` instead.
function Loader.Replace(path: string, value: any)
	cache[MOUNTS[path] or path] = { Value = value }
end

-- Switches the caverns on or off for everything loaded from now on. Call it first: what is loaded stays as it is.
function Loader.Caverns(on: boolean)
	assert(cache[SWITCH.File] == nil, "Loader.Caverns comes before the first Loader.Require")
	caverns = on
end

function Loader.Require(path: string): any
	if cache[path] == nil then
		local own = table.clone(environment)
		own.script = node(path)
		own.require = function(target)
			return Loader.Require(target.__path)
		end
		local source = fs.readFile(path)
		if path == SWITCH.File then
			local wanted, other = SWITCH.Off, SWITCH.On
			if caverns then
				wanted, other = other, wanted
			end
			local from, to = string.find(source, other, 1, true)
			if from and to then
				source = string.sub(source, 1, from - 1) .. wanted .. string.sub(source, to + 1)
			end
			assert(string.find(source, wanted, 1, true), `{path} has no line "local CAVERNS = true"`)
		end
		local run = luau.load(source, { debugName = path, environment = own, injectGlobals = true })
		cache[path] = { Value = run() }
	end
	return cache[path].Value
end

return Loader
