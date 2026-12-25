-- Reads every packed mesh as the server does: whole, right side out, within Roblox's limits and the budget of DESIGN.md.
-- From the town folder: lune run tests/preview/sculpture_smoke.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Loader = require("../roblox_loader")
local Vector3 = roblox.Vector3
local Data = Loader.Require("src/shared/Config/GolemMeshData/init.luau")
local MeshConfig = Loader.Require("src/shared/Config/MeshConfig.luau")
local MOST = 120000 -- triangles in a set

local env = table.clone(Loader.Environment)
env.script = {}
local Sculpture =
	luau.load(fs.readFile("src/server/Sculpture/init.luau"), { environment = env, injectGlobals = true })()

local failed, total = 0, 0
local function check(ok, what)
	if not ok then
		failed += 1
		print(`FAIL  {what}`)
	end
end
local started = os.clock()
local FOLDER = "src/server/Sculpture"
for _, set in fs.readDir(FOLDER) do
	if not fs.isDir(`{FOLDER}/{set}`) then
		continue
	end
	check(MeshConfig.Sets[set] ~= nil, `{set} is in MeshConfig`)
	local inSet = 0
	for _, file in fs.readDir(`{FOLDER}/{set}`) do
		local name = string.match(file, "^(.+)_1%.luau$")
		if not name then
			continue
		end
		local text, index = "", 1
		while fs.isFile(`{FOLDER}/{set}/{name}_{index}.luau`) do
			text ..= string.match(fs.readFile(`{FOLDER}/{set}/{name}_{index}.luau`), 'return "(.-)"')
			index += 1
		end
		local data = Sculpture.Decode(text)
		local size = Vector3.new(buffer.readf32(data, 8), buffer.readf32(data, 12), buffer.readf32(data, 16))
		local mesh = Sculpture.Unpack(data)
		inSet += #mesh.Triangles
		total += #mesh.Triangles
		check(#mesh.Triangles <= 20000 and #mesh.Points <= 60000, `{name} is within Roblox's limits`)
		local low, high, volume, wrong = Vector3.one * 99, Vector3.one * -99, 0, 0
		for _, point in mesh.Points do
			low, high = low:Min(point), high:Max(point)
		end
		for _, triangle in mesh.Triangles do
			local a, b, c = mesh.Points[triangle[1]], mesh.Points[triangle[2]], mesh.Points[triangle[3]]
			if not (a and b and c) then
				wrong += 1
				continue
			end
			volume += a:Dot(b:Cross(c)) / 6
		end
		check(wrong == 0, `{name}: {wrong} triangles without corners`)
		if string.sub(set, 1, 5) == "Golem" then -- closed bodies; cloth, panes and roofs of other sets are open, and have no volume
			check(volume > 0, `{name} is seen from outside`)
		end
		check((high - low - size).Magnitude < 0.001 and (high + low).Magnitude < 0.001, `{name} fills its box`)
	end
	print(`{set}: {inSet} triangles`)
	check(inSet <= MOST, `{set} is light enough`)
end
for kind, meshes in Data do
	for name, data in meshes do
		check(fs.isFile(`{FOLDER}/Golem{kind}/{name}_1.luau`), `{kind} has {name}`)
		check(data.Size.Magnitude > 0, `{kind}: size of {name}`)
	end
end
print(`{total} triangles read in {math.floor((os.clock() - started) * 1000)} ms`)
print(if failed == 0 then "SCULPTURE: all fine" else `SCULPTURE: {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
