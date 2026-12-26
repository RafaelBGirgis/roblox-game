-- Walking by itself, on the real land with everything solid that stands on it: from the meadow and from one end of the
-- world to the other, small golems and full-grown ones get to every place, over ground that they can walk.
--     cd town && lune run tests/walk_ways.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Loader = require("./roblox_loader")
local Stage = require("./world_stage")
local Vector3 = roblox.Vector3
local Destinations = Loader.Require("src/shared/Destinations.luau")
local Land = Loader.Require("src/shared/World/Land.luau")
local WalkConfig = Loader.Require("src/shared/Config/WalkConfig.luau")
local WalkRoute = Loader.Require("src/shared/World/WalkRoute.luau")
local WalkTargets = Loader.Require("src/shared/World/WalkTargets.luau")
local WorldConfig = Loader.Require("src/shared/Config/WorldConfig.luau")

local failures = 0
local function check(name: string, ok: boolean, detail: string)
	if not ok then
		failures += 1
		print(`FAIL  {name}  ({detail})`)
	end
end

-- Everything solid, in squares ----------------------------------------------------------------------------------------
local SQUARE = 32
local squares = {}
for _, part in Stage.Build().Root:GetDescendants() do
	if part.ClassName == "Part" and part.CanCollide and not part:HasTag("Stair") then
		local frame, half = part.CFrame, part.Size / 2
		local at = frame.Position
		local up = math.abs(frame.RightVector.Y) * half.X
			+ math.abs(frame.UpVector.Y) * half.Y
			+ math.abs(frame.LookVector.Y) * half.Z
		local solid = { Frame = frame, Half = half, Low = at.Y - up, High = at.Y + up, Name = part:GetFullName() }
		local reach = half.Magnitude + 14
		for column = (at.X - reach) // SQUARE, (at.X + reach) // SQUARE do
			for row = (at.Z - reach) // SQUARE, (at.Z + reach) // SQUARE do
				local key = column * 100000 + row
				squares[key] = squares[key] or {}
				table.insert(squares[key], solid)
			end
		end
	end
end

-- What a round post of this half width bumps into between two heights
local function bump(x: number, z: number, low: number, high: number, wide: number): string?
	for _, solid in squares[x // SQUARE * 100000 + z // SQUARE] or {} do
		if solid.High > low and solid.Low < high then
			local from, to = math.max(low, solid.Low), math.min(high, solid.High)
			for step = 0, 4 do
				local at = solid.Frame:PointToObjectSpace(Vector3.new(x, from + (to - from) * step / 4, z))
				local dx = math.max(0, math.abs(at.X) - solid.Half.X)
				local dy = math.max(0, math.abs(at.Y) - solid.Half.Y)
				local dz = math.max(0, math.abs(at.Z) - solid.Half.Z)
				if dx * dx + dy * dy + dz * dz < wide * wide then
					return solid.Name
				end
			end
		end
	end
	return nil
end

local slowest, seconds, count, longest = 0, 0, 0, 0
local function find(from, to, scale: number, isShut)
	local wide = math.max(WalkConfig.LeastHalf, WalkConfig.HalfUnits * scale)
	local begun = os.clock()
	local way = WalkRoute.Find({
		From = from,
		To = to,
		Scale = scale,
		IsShut = isShut,
		Blocked = function(x, y, z)
			return bump(x, z, y + WalkConfig.StepUnits * scale, y + WalkConfig.HeightUnits * scale, wide) ~= nil
		end,
	})
	local took = os.clock() - begun
	if took > 1.5 then
		print(`{took // 0.01 / 100} s from {from[1]}, {from[2]} to {to[1]}, {to[2]}`)
	end
	slowest, seconds, count = math.max(slowest, took), seconds + took, count + 1
	return way
end

-- Walks it stud by stud: nothing in the way, nothing too steep, dry over the bridges
local function walk(name: string, way, scale: number)
	local track = WalkRoute.Track(way.Points)
	longest = math.max(longest, track.Length)
	local last: number? = nil
	local swum = 0
	for along = 0, track.Length, 3 do
		local x, z = WalkRoute.At(track, along)
		local ground = Land.FootAt(x, z)
		local y = math.max(ground, WorldConfig.WaterLevel - WalkConfig.WadeUnits * scale)
		if ground < y then
			swum += 3
		end
		if along > 40 then -- it begins where it stands, whatever is there
			check(
				name,
				last == nil or math.abs(y - last) <= math.max(3 * 1.7, scale * 2),
				`{x // 1}, {z // 1}: a step of {y - (last or y)}`
			)
			-- A cliff that hides between two looks holds a full-grown golem
			local aheadX, aheadZ = WalkRoute.At(track, along + 14)
			local rise = Land.FootAt(aheadX, aheadZ) - ground
			check(name, rise < 14 * 1.35, `{x // 1}, {z // 1}: rises {rise} in 14 studs`)
			-- A little slimmer than it was planned for, as this looks between the planner's looks
			local hit = bump(x, z, y + 2 * scale + 1, y + WalkConfig.HeightUnits * scale, scale * 0.8)
			check(name, hit == nil, `{x // 1}, {z // 1}: into {hit}`)
		end
		last = y
	end
	return track, swum
end

local ids = {}
for id in Destinations.Places do
	table.insert(ids, id)
end
table.sort(ids)

local starts = { Meadow = { 0, 0 }, Shallows = { 600, 2620 }, Downs = { -1290, 1480 } }
for _, scale in if process.args[1] == "big" then { 14 } elseif process.args[1] == "small" then { 4 } else { 4, 14 } do
	for start, from in starts do
		for _, id in ids do
			local place = Destinations.Places[id]
			local name = `{start} to {id} at scale {scale}`
			local goal = WalkTargets.Of(id)
			local way = find(from, goal, scale)
			if way == nil or not way.Reached then
				local apart = math.sqrt((from[1] - goal[1]) ^ 2 + (from[2] - goal[2]) ^ 2)
				check(
					name,
					apart < 60,
					`no way, {if way
						then `ends at {way.Points[#way.Points][1] // 1}, {way.Points[#way.Points][2] // 1}`
						else "none"} for {goal[1] // 1}, {goal[2] // 1}`
				)
				continue
			end
			local track, swum = walk(name, way, scale)
			local last = way.Points[#way.Points]
			local off = math.sqrt((last[1] - place.Position.X) ^ 2 + (last[2] - place.Position.Z) ^ 2)
			-- As near as counts for finding it (WorldService.DiscoveryAt, Destinations.SiteAt)
			local site = Destinations.Sites[id]
			local near = if site then site.Near else place.Radius
			check(name, off < near - 2, `ends {off // 1} from it, {near} is near`)
			local straight = math.sqrt((from[1] - last[1]) ^ 2 + (from[2] - last[2]) ^ 2)
			check(name, track.Length < straight * 2 + 400, `{track.Length // 1} studs for {straight // 1}`)
			check(name, swum < 260, `swims {swum} studs`)
			if process.args[2] == "-v" then
				print(name, #way.Points, track.Length // 1, straight // 1, `swims {swum}`)
			end
		end
	end
end

-- Goods, the giant, deep water and the open sea: as near as one gets
for index, gather in WorldConfig.Gathers do
	local way = find({ 0, 0 }, { gather.At.X, gather.At.Z }, 14)
	local last = if way and way.Reached then way.Points[#way.Points] else { 1e6, 0 }
	local off = math.sqrt((last[1] - gather.At.X) ^ 2 + (last[2] - gather.At.Z) ^ 2)
	check(`{gather.Good} {index}`, off < WorldConfig.GatherRadius, `ends {off // 1} from it`)
end
check("outside the world", find({ 0, 0 }, { 9000, 0 }, 4) == nil, "a way out of the world")

-- Shut land is gone round, or not gone into
local function onlyHome(region: string?): boolean
	return region ~= nil and region ~= "Home"
end
local shutWay = find({ 0, 0 }, WalkTargets.Of("WayElderwood"), 4, onlyHome)
if shutWay then
	for along = 0, WalkRoute.Track(shutWay.Points).Length, 5 do
		local x, z = WalkRoute.At(WalkRoute.Track(shutWay.Points), along)
		check("the mist", not onlyHome(Land.RegionAt(x, z)), `{x // 1}, {z // 1} is shut`)
	end
end

-- Following: a body that strays a little is still found on its way
do
	local track = WalkRoute.Track({ { 0, 0 }, { 100, 0 }, { 100, 100 } })
	local along, off = WalkRoute.Along(track, 40, 6, 30, 100)
	check("along", math.abs(along - 40) < 0.01 and math.abs(off - 6) < 0.01, `{along} {off}`)
	local x, z = WalkRoute.At(track, 150)
	check("at", x == 100 and z == 50, `{x} {z}`)
	local again = WalkRoute.Unpack(WalkRoute.Pack(track.Points))
	check("packed", #again == 3 and again[3][2] == 100, "")
end

print(
	string.format(
		"%d ways, %.0f ms on average, %.0f ms at most, the longest %d studs; %d failures",
		count,
		seconds / count * 1000,
		slowest * 1000,
		longest,
		failures
	)
)
process.exit(if failures > 0 then 1 else 0)
