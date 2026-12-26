-- How a golem with shelves on its arms settles on the island's own land (Shared/Seat).
-- Run from the town folder: lune run tests/seat_run.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Loader = require("./roblox_loader")
local Land = Loader.Require("src/shared/World/Land.luau")
local Seat = Loader.Require("src/shared/Seat.luau")
local BodyConfig = Loader.Require("src/shared/Config/BodyConfig.luau")

local Vector3 = roblox.Vector3
local SCALE = 14
local failed, passed = 0, 0
local function check(ok: any, what: string)
	if ok then
		passed += 1
	else
		failed += 1
		print(`FAIL  {what}`)
	end
end

local function way(degrees: number)
	return Vector3.new(math.sin(math.rad(degrees)), 0, -math.cos(math.rad(degrees)))
end

local function sit(ground, x: number, z: number, degrees: number, low: number?)
	local at = Vector3.new(x, ground(x, z) + BodyConfig.SitUnits * SCALE, z)
	local look, raise = Seat.Settle(ground, at, way(degrees), SCALE, low, low)
	return look, raise / SCALE, at
end

-- How far the ground reaches over the lowest shelves, in units, once seated
local function sunk(ground, at, look, raise: number, low: number): number
	local most = -math.huge
	local right = Vector3.new(-look.Z, 0, look.X)
	for _, side in { -1, 1 } do
		for _, spot in BodyConfig.SitSpots do
			local place = at + (right * side * spot.Out - look * spot.Back) * SCALE
			most = math.max(most, (ground(place.X, place.Z) - at.Y) / SCALE - raise - low)
		end
	end
	return most
end

local low = Seat.Low(8)
check(Seat.Low(1) == nil and Seat.Low(2) == BodyConfig.SitShelves[1].Low, "no shelf before its rock")

local function flat()
	return 20
end
local function slope(x: number)
	return 20 + x * 0.18
end

for degrees = 0, 330, 30 do
	local look, raise = sit(flat, 0, 0, degrees, low)
	check(look == way(degrees) and raise == 0, `flat, {degrees}: sits as it stands`)
	look, raise = sit(slope, 0, 0, degrees, nil)
	check(look == way(degrees) and raise == 0, `slope without shelves, {degrees}: sits as it stands`)

	local at
	look, raise, at = sit(slope, 0, 0, degrees, low)
	check(raise < 0.15, `slope, {degrees}: raised {raise}`)
	check(sunk(slope, at, look, raise, low) < 1e-3, `slope, {degrees}: shelves in the ground`)
	local again, more = Seat.Settle(slope, at, look, SCALE, low, low)
	check(again == look and math.abs(more / SCALE - raise) < 1e-6, `slope, {degrees}: turns again once seated`)

	-- Where the test in Studio found the shelves under the grass, and later the golem in the air
	look, raise, at = sit(Land.HeightAt, 160, 150, degrees, low)
	check(raise < 0.15, `(160, 150), {degrees}: raised {raise}`)
	check(sunk(Land.HeightAt, at, look, raise, low) < 1e-3, `(160, 150), {degrees}: shelves in the ground`)
end

-- Rock packed on while it sits turns it once at most, and it looks down the slope: uphill the houses on its legs go under
for degrees = 0, 330, 30 do
	for name, ground in
		{
			slope = slope,
			island = Land.HeightAt,
			steep = function(x: number)
				return 20 + x * 0.5
			end,
		}
	do
		local x, z = if name == "island" then 160 else 0, if name == "island" then 150 else 0
		local at = Vector3.new(x, ground(x, z) + BodyConfig.SitUnits * SCALE, z)
		local look, turns, most = way(degrees), 0, 0
		for _, levels in { { 2, 0 }, { 2, 2 }, { 5, 2 }, { 5, 5 }, { 8, 5 }, { 8, 8 } } do
			local new, raise = Seat.Settle(ground, at, look, SCALE, Seat.Low(levels[1]), Seat.Low(levels[2]))
			if new ~= look then
				turns += 1
			end
			look, most = new, math.max(most, raise / SCALE)
		end
		local ahead = at + look * 1.6 * SCALE
		local drop = (ground(x, z) - ground(ahead.X, ahead.Z)) / SCALE
		check(turns <= 1, `{name}, {degrees}: turns {turns} times`)
		check(drop > -0.3, `{name}, {degrees}: feet {-drop} in the hill`)
		check(most < 0.3, `{name}, {degrees}: raised {most}`)
	end
end

print(`seat_run: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
