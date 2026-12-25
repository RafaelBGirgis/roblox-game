-- Writes the overworld as numbers for world_map.py, and says how steep and how costly it is.
--     cd town && lune run tests/preview/world_map.luau /tmp/world.txt 10
local fs = require("@lune/fs")
local process = require("@lune/process")
local Loader = require("../roblox_loader")
local Land = Loader.Require("src/shared/World/Land.luau")

local path, step = process.args[1] or "/tmp/world.txt", tonumber(process.args[2]) or 10
local X0, X1, Z0, Z1 = -2700, 2700, -1250, 3550
local started, count = os.clock(), 0
local codes = {
	Grass = "g",
	Lush = "l",
	Dry = "d",
	Forest = "f",
	Mud = "m",
	Sand = "s",
	Red = "r",
	RedRock = "k",
	Rock = "o",
	Snow = "w",
	Road = "p",
	Bed = "b",
	Chalk = "c",
}
local order = { "Home", "Fen", "Frostcrown", "Downs", "Rest", "Elderwood", "RedSteps", "Shallows" }
local lines = { `{X0} {Z0} {step} {(X1 - X0) // step} {(Z1 - Z0) // step}` }
local slopes, land, highest = {}, 0, -99
local perRegion = {}
for z = Z0, Z1 - step, step do
	local row = {}
	for x = X0, X1 - step, step do
		local height = Land.HeightAt(x, z)
		local slope = if height > -44 then Land.SlopeAt(x, z) else 0
		local region = Land.RegionAt(x, z)
		count += 1
		if height > -6 then
			land += 1
			table.insert(slopes, slope)
			highest = math.max(highest, height)
			if region then
				perRegion[region] = (perRegion[region] or 0) + 1
			end
		end
		table.insert(
			row,
			`{math.floor(height * 10)}{codes[Land.GroundAt(x, z, height, slope)]}{table.find(order, region or "") or 0}`
		)
	end
	table.insert(lines, table.concat(row, " "))
end
fs.writeFile(path, table.concat(lines, "\n"))
table.sort(slopes)
print(
	`{count} places in {math.floor((os.clock() - started) * 100) / 100} s, land {math.floor(land * step * step / 1e4) / 100} km2-studs (x1e6), old island 0.67`
)
for _, share in { 0.5, 0.9, 0.98, 0.995, 1 } do
	print(
		string.format("slope, %.1f%% of land below %.2f", share * 100, slopes[math.max(1, math.floor(#slopes * share))])
	)
end
print(`highest {highest}`)
for id, n in perRegion do
	print(id, math.floor(n * 100 / land) .. "%")
end
