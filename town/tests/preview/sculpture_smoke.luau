-- Reads the packed shapes of the sculpted golem as the server does, and compares them with what the sculptor made.
-- From the town folder: lune run tests/preview/sculpture_smoke.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Loader = require("../roblox_loader")
local Vector3 = roblox.Vector3
local Data = Loader.Require("src/shared/Config/GolemMeshData.luau")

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
for name, data in Data do
	local text, index = "", 1
	while fs.isFile(`src/server/Sculpture/Fieldstone/{name}_{index}.luau`) do
		text ..= string.match(fs.readFile(`src/server/Sculpture/Fieldstone/{name}_{index}.luau`), 'return "(.-)"')
		index += 1
	end
	check(index > 1, `{name} is there`)
	local mesh = Sculpture.Unpack(Sculpture.Decode(text), data.Size)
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
	check(volume > 0, `{name} is seen from outside`)
	check((high - low - data.Size).Magnitude < 0.001 and (high + low).Magnitude < 0.001, `{name} fills its box`)
end
print(`{total} triangles read in {math.floor((os.clock() - started) * 1000)} ms`)
print(if failed == 0 then "SCULPTURE: all fine" else `SCULPTURE: {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
