-- Runs SculptService against a stand-in for the engine: order, eight at a time, memory that runs out, a set that fails.
-- From the town folder: lune run tests/preview/sculpt_service_smoke.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")

local alive, most, made = 0, 0, 0
local LIMIT = 5 -- meshes that may be unfinished at the same time
local AssetService = {}
function AssetService:CreateEditableMesh()
	if alive >= LIMIT then
		return nil
	end
	alive += 1
	most = math.max(most, alive)
	local mesh = {}
	function mesh:BatchAdd(_, list)
		return list
	end
	function mesh:BatchSetFaceAttributes() end
	function mesh:Destroy()
		alive -= 1
	end
	return mesh
end
function AssetService:CreateDataModelContentAsync()
	task.wait(0.01)
	return "Success", "content"
end
function AssetService:CreateMeshPartAsync()
	task.wait(0.01)
	made += 1
	return roblox.Instance.new("Part")
end

local sets = { Late = { Order = 2 }, First = { Order = 1 }, Broken = { Order = 1 }, Rare = { Order = 1, Lazy = true } }
local ready = {}
local serve
local modules = {
	MeshConfig = {
		Sets = sets,
		First = { Upto = 1, UptoEager = 1, Workers = 8, Slice = 1 },
		Later = { Workers = 4, Slice = 1 },
		Tries = 20,
		TryAgainSeconds = 0.02,
	},
	Meshes = {
		Serve = function(make)
			serve = make
		end,
		Add = function(set, folder)
			table.insert(ready, `{set}:{#folder:GetChildren()}`)
		end,
	},
	Sculpture = {
		FindFirstChild = function(_, set) -- its folder of shapes
			return sets[set]
		end,
		Names = function(set)
			local names = {}
			for index = 1, 20 do
				names[index] = `{set}{index}`
			end
			return names
		end,
		Read = function(_, name)
			assert(name ~= "Broken7", "broken on purpose")
			return { Points = {}, Normals = {}, Colors = {}, Triangles = {} }
		end,
	},
}
local any = setmetatable({}, {
	__index = function(_, key)
		return key
	end,
})
local shared = { Config = modules, Meshes = modules.Meshes, Models = { HoldLand = function() end } }
local warned = 0
local service = luau.load(fs.readFile("src/server/Services/SculptService.luau"), {
	debugName = "SculptService",
	injectGlobals = true,
	environment = {
		game = {
			GetService = function(_, name)
				return if name == "AssetService"
					then AssetService
					elseif name == "RunService" then { Heartbeat = { Connect = function() end } }
					else { Shared = shared }
			end,
		},
		script = { Parent = { Parent = modules } },
		require = function(module)
			return module
		end,
		task = task,
		os = os,
		Instance = roblox.Instance,
		Color3 = roblox.Color3,
		Enum = setmetatable({}, {
			__index = function(_, key)
				return if key == "CreateContentResult" or key == "MeshAttribute" then any else roblox.Enum[key]
			end,
		}),
		Content = { fromObject = function() end },
		print = function() end,
		warn = function()
			warned += 1
		end,
	},
})()
service:Init()
service:Start()
serve("Rare")
serve("Rare")
serve("Nonsense")
task.wait(6)
local got = table.concat(ready, " ")
print(got, `most at once {most}, warned {warned}, alive {alive}`)
-- Rare was asked for last, but its order says it matters more than Late
local ok = got == "First:20 Rare:20 Late:20" and warned == 1 and alive == 0 and most == LIMIT
print(if ok then "SCULPT SERVICE: all fine" else "SCULPT SERVICE: FAIL")
process.exit(if ok then 0 else 1)
