-- Where golems arrive after a journey, on the whole real overworld: at every place and size the camera stands outside
-- trees, rocks and hills and sees the golem, on wide screens and upright phones, also when others stand there already.
--     cd town && lune run tests/arrival_run.luau
local roblox = require("@lune/roblox")
local Loader = require("./roblox_loader")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local checks = 0
local function check(value: any, text: string)
	checks += 1
	if not value then
		error(text, 2)
	end
end

Loader.Replace("src/shared/Remotes.luau", { OnServerEvent = function() end })
local world = require("./world_stage").Build()
local ArrivalView = Loader.Require("src/shared/ArrivalView.luau")
local Destinations = Loader.Require("src/shared/Destinations.luau")
local Land = Loader.Require("src/shared/World/Land.luau")
local TravelConfig = Loader.Require("src/shared/Config/TravelConfig.luau")
local TravelService = Loader.Require("src/server/Services/TravelService.luau")

-- A box, turned: through it, past it, up to it, along a side
local box = { Frame = CFrame.new(10, 0, 0) * CFrame.Angles(0, math.rad(45), 0), Half = Vector3.new(2, 2, 2) }
local zero = Vector3.new(0, 0, 0)
check(ArrivalView.Hits(box, zero, Vector3.new(20, 0, 0), 0), "goes through the box")
check(not ArrivalView.Hits(box, zero, Vector3.new(7, 0, 0), 0), "ends before its edge")
check(ArrivalView.Hits(box, zero, Vector3.new(7.5, 0, 0), 0), "ends behind its edge")
check(not ArrivalView.Hits(box, zero, Vector3.new(20, 8, 0), 0), "goes over it")
check(ArrivalView.Hits(box, zero, Vector3.new(20, 8, 0), 2), "goes over it, but too near")
check(ArrivalView.Hits(box, Vector3.new(10, 0, 0), Vector3.new(10, 1, 0), 0), "is inside")

-- Arms: a wall beside the golem is in the way, a bush at his feet is not, a hillside is
local function flat(): number
	return 0
end
local ahead = Vector3.new(0, 0, -1)
local wall = { Frame = CFrame.new(30, 20, 0), Half = Vector3.new(5, 20, 20) }
local bush = { Frame = CFrame.new(20, 3, 0), Half = Vector3.new(4, 3, 4) }
check(not ArrivalView.HasRoom({ wall }, flat, zero, ahead, 10), "the wall is in his arm")
check(ArrivalView.HasRoom({ wall }, flat, zero, ahead, 7), "a smaller golem has room beside it")
check(ArrivalView.HasRoom({ bush }, flat, zero, ahead, 10), "a bush may stand at his feet")
check(not ArrivalView.HasRoom({}, function(x: number): number
	return math.max(0, x)
end, zero, ahead, 10), "a hillside is in his arm")

-- A camera in a tree and one in a hill are found: without the scenery, some spots are bad
local moved, count = 0, 0
for id, place in Destinations.Places do
	for _, scale in { 4, 5.5, 7.5, 10, 14 } do
		local scenery = ArrivalView.List(world.Root, place.Position, TravelConfig.SceneryReach * scale)
		local function sees(spot): boolean
			return ArrivalView.IsClear(scenery, Land.HeightAt, spot.Position, spot.LookVector, place.Position, scale)
		end
		local others = {}
		for index = 1, 3 do
			local spot = TravelService.Spot(id, scale, others, nil, scenery)
			check(spot, `{id}: no room for golem {index} at size {scale}`)
			check(
				ArrivalView.HasRoom(scenery, Land.HeightAt, spot.Position, spot.LookVector, scale),
				`{id}: golem {index} of size {scale} has an arm in something`
			)
			check(
				index > 1 or math.abs(spot.Position.Y - place.Position.Y) <= TravelConfig.LevelMost + 2,
				`{id}: the first golem of size {scale} is far above or below the place`
			)
			check(sees(spot), `{id}: the camera of golem {index} is blocked at size {scale}`)
			table.insert(others, { X = spot.X, Z = spot.Z, Scale = scale })
			count += 1
		end
		moved += if sees(TravelService.Spot(id, scale, {})) then 0 else 1
	end
end
-- Where golems get up in the Waking Meadow when the ring is taken
local WorldConfig = Loader.Require("src/shared/Config/WorldConfig.luau")
local moss = WorldConfig.OldMoss.Position
local meadow = ArrivalView.List(world.Root, zero, TravelConfig.SceneryReach * 14)
for index, place in WorldConfig.WakingSpots do
	local at = Vector3.new(place[1], Land.HeightAt(place[1], place[2]) + TravelConfig.Lift, place[2])
	local look = Vector3.new(moss.X - at.X, 0, moss.Z - at.Z).Unit
	check(ArrivalView.HasRoom(meadow, Land.HeightAt, at, look, 14), `waking spot {index}: an arm in something`)
	check(ArrivalView.IsClear(meadow, Land.HeightAt, at, look, moss, 14), `waking spot {index}: the camera is blocked`)
	check(at.Y > WorldConfig.WaterLevel + TravelConfig.DryAbove, `waking spot {index} is wet`)
	-- HasRoom looks at stretched arms only: legs, and arms that hang down. Low things may touch his feet
	local side = Vector3.new(-look.Z, 0, look.X)
	for _, limb in { { Out = 0.7, Top = 1.9, Room = 0.75 }, { Out = 2.2, Top = 3.6, Room = 0.7 } } do
		for _, hand in { -1, 1 } do
			local foot = at + side * hand * limb.Out * 14
			local from, to = foot + Vector3.new(0, 0.95 * 14, 0), foot + Vector3.new(0, limb.Top * 14, 0)
			for _, box in meadow do
				check(
					not ArrivalView.Hits(box, from, to, limb.Room * 14),
					`waking spot {index}: something is in his limbs`
				)
			end
		end
	end
	for _, deed in Loader.Require("src/shared/Config/Deeds/Home.luau") do
		local step = deed.Steps[1]
		local far = math.sqrt((step.X - at.X) ^ 2 + (step.Z - at.Z) ^ 2)
		check(far > step.Radius + 15, `waking spot {index} lies on {deed.Name}`)
	end
	for id, site in Destinations.Places do
		local far = math.sqrt((site.Position.X - at.X) ^ 2 + (site.Position.Z - at.Z) ^ 2)
		check(far > site.Radius + 15, `waking spot {index} lies on {id}`)
	end
end
check(moved > 20, `only {moved} spots are bad without a look at the scenery: is it all there?`)
print(`Arrival: {checks} checks passed, 0 failed; {count} golems, {moved} spots changed for the view`)
