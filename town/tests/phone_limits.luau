-- What phones have to hold: the triangles of every set of meshes, against the limits in DESIGN.md ("Phones"), and that the light
-- golems fit the full ones. Reads only the first bytes of each shape. Run from the town folder: lune run tests/phone_limits.luau
local fs = require("@lune/fs")
local process = require("@lune/process")
local Loader = require("./roblox_loader")

local ROOT = "src/server/Sculpture"
local GOLEM, LIGHT = 80_000, 34_000 -- a whole golem, full and light
local ROCK, ROCK_LIGHT = 40_000, 12_500 -- and all the rock that can be packed onto it
local ALWAYS = 460_000 -- all sets that every client gets at the start
local MESHES = 1_300 -- different meshes among them

local Sets = Loader.Require("src/shared/Config/MeshConfig.luau").Sets
local Sculpture = Loader.Require("src/server/Sculpture/init.luau")
local Sculpted = Loader.Require("src/shared/Config/GolemConfig.luau").Sculpted

local failed = 0
local function check(ok, what)
	failed += if ok then 0 else 1
	print(`{if ok then "PASS" else "FAIL"}  {what}`)
end

local function weigh(set)
	local names, count, triangles = {}, 0, 0
	for _, file in fs.readDir(`{ROOT}/{set}`) do
		local name = string.match(file, "^(.+)_1%.luau$")
		if name then
			local text = string.match(fs.readFile(`{ROOT}/{set}/{file}`), 'return "([^"]*)"')
			local head = Sculpture.Decode(string.sub(text, 1, 16))
			names[name] = true
			count += 1
			triangles += buffer.readu32(head, 4)
		end
	end
	return names, count, triangles
end

local meshes, always = 0, 0
for set, config in Sets do
	if not config.Lazy and fs.isDir(`{ROOT}/{set}`) then
		local _, count, triangles = weigh(set)
		meshes += count
		always += triangles
	end
end
check(always <= ALWAYS, `{always} triangles in the sets everybody gets, at most {ALWAYS}`)
check(meshes <= MESHES, `{meshes} different meshes in them, at most {MESHES}`)

local function compare(kind, set, most, least, how)
	local full, _, triangles = weigh(set)
	local light, _, less = weigh(set .. "Light")
	check(triangles <= most, `{kind}: {triangles} triangles, at most {most}`)
	check(less <= least, `{kind} light: {less} triangles, at most {least}`)
	check(Sets[set .. "Light"] ~= nil, `{kind} light is in MeshConfig`)
	local same = true
	for name in full do
		same = same and light[name] == true
	end
	for name in light do
		same = same and full[name] == true
	end
	check(same, `{kind}: the light set has the same meshes ({how})`)
end
for kind, set in Sculpted do
	compare(kind, set, GOLEM, LIGHT, `python3 art/golem/light.py {kind}`)
	compare(`rock on {kind}`, "Mass" .. kind, ROCK, ROCK_LIGHT, "art/golem/mass.py thin")
end
print(if failed == 0 then "phone limits: all checks passed" else `phone limits: {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
