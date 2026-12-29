-- Pictures of the Deep: writes scenes for deep.mjs, and counts the parts of every level and quality.
--   lune run tests/preview/deep.luau /tmp/deep-preview
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Rig = require("./golem_rig")

local CFrame, Vector3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance
local Loader, Golem = Rig.Loader, Rig.Golem
local out = process.args[1] or "/tmp/deep-preview"

-- Engine -------------------------------------------------------------------------------------------------------------

local now = 100
local place = Instance.new("Folder")
roblox.implementProperty("Folder", "CurrentCamera", function()
	return nil
end)
roblox.implementMethod("Folder", "BulkMoveTo", function(_, parts, frames)
	for index, part in parts do
		local at = frames[index]
		assert(at.X == at.X and at.Y == at.Y and at.Z == at.Z, `{part.Name} went nowhere`)
		part.CFrame = at
	end
end)
local env = Loader.Environment
env.workspace = place
env.os = {
	clock = function()
		return now
	end,
}
env.task = {
	spawn = function(fn, ...)
		fn(...)
	end,
	wait = function() end,
	delay = function() end,
}
local rolls = 5
local function roll()
	rolls = (rolls * 48271) % 2147483647
	return rolls / 2147483647
end
env.Random = {
	new = function()
		return {
			NextNumber = function(_, from, to)
				return (from or 0) + ((to or 1) - (from or 0)) * roll()
			end,
			NextUnitVector = function()
				return Vector3.new(roll() - 0.5, roll() - 0.5, roll() - 0.499).Unit
			end,
		}
	end,
}

-- Of the people's and heroes' meshes only the names matter here: deep.mjs gets their shapes from the sculptures
local cityMeshes = {}
Loader.Replace("src/shared/Meshes.luau", {
	Want = function() end,
	When = function() end,
	Find = function(set)
		return if set == "CityPeople" then {} else nil
	end,
	Get = function(set, name)
		if set ~= "CityPeople" then
			return nil
		end
		cityMeshes[name] = set
		local part = Instance.new("Part")
		part:SetAttribute("City", name)
		return part
	end,
})

local DeepConfig = Loader.Require("src/shared/Config/DeepConfig.luau")
local DeepMap = Loader.Require("src/shared/Sim/DeepMap.luau")
local DeepPlace = Loader.Require("src/shared/DeepPlace.luau")
local DeepWorld = Loader.Require("src/client/Deep/DeepWorld.luau")
local DeepModels = Loader.Require("src/client/Deep/DeepModels.luau")
local DeepMobs = Loader.Require("src/client/Deep/DeepMobs.luau")
local DeepParty = Loader.Require("src/client/Deep/DeepParty.luau")
local DeepSim = Loader.Require("src/shared/Sim/DeepSim.luau")
local Heroes = Loader.Require("src/shared/Config/CityMeshes/Hero.luau")
local People = Loader.Require("src/shared/Config/CityMeshes/People.luau")
local PartyConfig = Loader.Require("src/shared/Config/PartyConfig.luau")
local DeepDoor = Loader.Require("src/server/World/DeepDoor.luau")
local CELL = DeepConfig.Rules.Cell

-- Scenes ---------------------------------------------------------------------------------------------------------------

local scenes = {}

local function color(c)
	return { c.R, c.G, c.B }
end

local MeshKit = Loader.Require("src/shared/MeshKit.luau")
local Sculpture = Loader.Require("src/server/Sculpture/init.luau")
local sculpted = {}
MeshKit.Pretend = true

local function shapeOf(part)
	local city = part:GetAttribute("City")
	if city then
		return "Mesh:" .. city
	end
	local mesh = part:GetAttribute("Mesh")
	if mesh then
		sculpted[mesh] = true
		return "Mesh:" .. mesh
	end
	return if part:IsA("WedgePart")
		then "Wedge"
		elseif part:FindFirstChildOfClass("SpecialMesh") then "Ellipsoid"
		else part.Shape.Name
end

local function write(list, part, at)
	if part.Transparency < 1 then
		table.insert(list, {
			shape = shapeOf(part),
			size = { part.Size.X, part.Size.Y, part.Size.Z },
			cf = { at:GetComponents() },
			color = color(part.Color),
			material = part.Material.Name,
			transparency = part.Transparency,
		})
	end
end

-- Everything that stands in `place` now, seen from `center`, and what lights it.
local function capture(name, center, look, more)
	local list, lights = {}, {}
	local move = CFrame.new(-center)
	for _, item in place:GetDescendants() do
		if item:IsA("BasePart") and item.CFrame.Position.Y < 8000 then
			write(list, item, move * item.CFrame)
			local light = item:FindFirstChildOfClass("PointLight")
			if light then
				local at = item.CFrame.Position - center
				table.insert(lights, {
					at = { at.X, at.Y, at.Z },
					color = color(light.Color),
					range = light.Range,
					power = light.Brightness,
				})
			end
		end
	end
	for _, item in more.Extra or {} do
		write(list, item.Part, item.At)
	end
	local floor = more.Floor or look.Floor
	table.insert(list, {
		shape = "Block",
		size = { 720, 2, 720 },
		cf = { CFrame.new(0, -1, 0):GetComponents() },
		color = color(floor),
		material = "SmoothPlastic",
		transparency = 0,
	})
	if more.Lantern then
		table.insert(lights, { at = more.Lantern, color = { 1, 0.88, 0.69 }, range = 70, power = 0.6 })
	end
	scenes[name] = {
		parts = list,
		lights = lights,
		ambient = color(look.Ambient),
		fog = color(look.Fog),
		sight = look.Sight,
		eye = more.Eye,
		look = more.Look,
		fov = more.Fov or 60,
		day = more.Day,
	}
end

-- A golem who stands at `at` (from the middle of the floor) and looks along (dx, dz).
local function golem(at, dx, dz, pose)
	local frame = CFrame.new(at + Vector3.new(0, 12, 0)) * CFrame.Angles(0, -math.atan2(dz, dx) - math.pi / 2, 0)
	local model = Rig.Body(4, pose or Rig.Poses.Walk, frame)
	Golem.Dress(model, 4, "Fieldstone", 7)
	return Rig.Solve(model, 40)
end

local function count()
	local parts = 0
	for _, item in place:GetDescendants() do
		parts += if item:IsA("BasePart") then 1 else 0
	end
	return parts
end

local function behind(at, dx, dz, far, high)
	return {
		Eye = { at.X - dx * far, high, at.Z - dz * far },
		Look = { at.X + dx * 30, 11, at.Z + dz * 30 },
		Lantern = { at.X + dx * 8, 21, at.Z + dz * 8 },
	}
end

-- The way from `from` on which one can see furthest
local function longest(map, x, z)
	local bestX, bestZ, most = 1, 0, 0
	for index = 1, 24 do
		local dx, dz = math.cos(index / 24 * math.pi * 2), math.sin(index / 24 * math.pi * 2)
		local far = 0
		while DeepMap.IsOpen(map, x + dx * far, z + dz * far) do
			far += 6
		end
		if far > most then
			bestX, bestZ, most = dx, dz, far
		end
	end
	return bestX, bestZ, most
end

local FLOOR = {
	Floor = roblox.Color3.fromRGB(96, 92, 88),
	Ambient = roblox.Color3.fromRGB(120, 116, 112),
	Fog = roblox.Color3.fromRGB(26, 28, 34),
	Sight = 600,
}

-- The sculptures, in a box from -0.5 to 0.5 as the plain shapes are, then everything into files
local function finish()
	local meshes = {}
	local infos = {}
	for name in sculpted do
		infos[name] = MeshKit.Info(name)
	end
	for _, list in { People, Heroes } do
		for _, asset in list do
			for _, piece in asset.Pieces do
				if cityMeshes[piece.Mesh] then
					infos[piece.Mesh] = { Set = cityMeshes[piece.Mesh], Size = piece.Size }
				end
			end
		end
	end
	for name, info in infos do
		local text, piece = "", 1
		while fs.isFile(`src/server/Sculpture/{info.Set}/{name}_{piece}.luau`) do
			text ..= string.match(fs.readFile(`src/server/Sculpture/{info.Set}/{name}_{piece}.luau`), 'return "(.-)"')
			piece += 1
		end
		local made = Sculpture.Unpack(Sculpture.Decode(text))
		local shape = { V = {}, N = {}, C = {}, T = {} }
		for index, point in made.Points do
			local color = made.Colors[index]
			table.move(
				{ point.X / info.Size.X, point.Y / info.Size.Y, point.Z / info.Size.Z },
				1,
				3,
				#shape.V + 1,
				shape.V
			)
			table.move({ color.R, color.G, color.B }, 1, 3, #shape.C + 1, shape.C)
		end
		for _, triangle in made.Triangles do
			table.move(triangle, 1, 3, #shape.T + 1, shape.T)
		end
		meshes[name] = shape
	end
	fs.writeFile(out .. "/meshes.json", serde.encode("json", meshes))
	fs.writeFile(out .. "/scenes.json", serde.encode("json", scenes))
end

-- FLOORS=6,7,10: only pictures of these floors of the endless depths, from the lift
local only = process.env.FLOORS
if only then
	for text in string.gmatch(only, "%d+") do
		local floor = tonumber(text) :: number
		local map = DeepMap.Make(floor, 1)
		DeepWorld.Enter(floor, map, nil, "High")
		local dx, dz = longest(map, map.Entry.X, map.Entry.Z)
		local at = DeepPlace.ToWorld(floor, map.Entry.X + dx * 40, map.Entry.Z + dz * 40) - DeepPlace.Center(floor)
		local view = behind(at, dx, dz, 42, 32)
		view.Extra = golem(at, dx, dz)
		capture(`floor{floor}`, DeepPlace.Center(floor), DeepConfig.Levels[floor], view)
		print(`floor {floor}: {DeepConfig.Levels[floor].Name}, {count()} parts`)
	end
	DeepWorld.Clear()
	finish()
	process.exit(0)
end

-- Counting, with the walls of every quality checked on the way
for _, quality in { "High", "Medium", "Low" } do
	local texts = {}
	for level = 0, 5 do
		local most = 0
		for day = 1, if level == 0 then 1 else 6 do
			DeepWorld.Enter(level, if level > 0 then DeepMap.Make(level, day) else nil, nil, quality)
			most = math.max(most, count())
		end
		table.insert(texts, `{level}: {most}`)
	end
	print(`{quality} parts, most of six days: {table.concat(texts, ", ")}`)
end

-- The walls are closed and never in the way: nothing solid near the middle of an open cell
for level = 1, 5 do
	for day = 1, 4 do
		local map = DeepMap.Make(level, day)
		DeepWorld.Enter(level, map, nil, "Low")
		for _, wall in place:GetDescendants() do
			if wall:IsA("BasePart") and wall.CanCollide then
				for cell = 1, map.Size * map.Size do
					if string.byte(map.Open, cell) == 49 then
						local x, z = DeepMap.Middle(map.Size, cell)
						local at = wall.CFrame:Inverse() * (DeepPlace.ToWorld(level, x, z) + Vector3.new(0, 10, 0))
						local gap = math.max(math.abs(at.X) - wall.Size.X / 2, math.abs(at.Z) - wall.Size.Z / 2)
						assert(gap > 0, `level {level}, day {day}: a wall {gap} from the middle of cell {cell}`)
					end
				end
			end
		end
	end
end
print("walls: clear of the middle of every open cell")

-- The camp
DeepWorld.Enter(0, nil, nil, "High")
local start = Vector3.new(0, 0, 20)
local campView = behind(start, 0, -1, 46, 34)
campView.Extra = golem(start, 0, -1)
capture("camp", DeepPlace.Center(0), DeepConfig.Camp, campView)
capture("campAnvil", DeepPlace.Center(0), DeepConfig.Camp, { Eye = { 14, 26, -14 }, Look = { 60, 10, 10 } })
capture("campChest", DeepPlace.Center(0), DeepConfig.Camp, { Eye = { -10, 26, -20 }, Look = { -60, 8, 10 } })
capture("campStair", DeepPlace.Center(0), DeepConfig.Camp, { Eye = { -14, 24, 14 }, Look = { 4, 16, 80 } })

-- Who lives on each level, and what is worth a picture of its own there
local COMPANY = {
	{ "Dripling", "Mossback", "Driplet", "Gnawling" },
	{ "Pilferling", "Drillsnout", "Pilferling", "Spitcap" },
	{ "Puffling", "Puffling", "Capmother", "Spitcap" },
	{ "Shardling", "Prismback", "Shardlet", "Grumblehide" },
	{ "Cinderling", "Cinderling", "Slaghulk", "Grumblehide" },
}

-- Levels, from behind a golem who has just left the lift
for level = 1, 5 do
	local map = DeepMap.Make(level, 1)
	local config = DeepConfig.Levels[level]
	DeepWorld.Enter(level, map, nil, "High")
	local center = DeepPlace.Center(level)
	-- In front of a vein that stands at the end of a long view
	local best, bestX, bestZ, bestFar = nil, 1, 0, 0
	for index, vein in map.Veins do
		local x, z = vein.X + vein.DX * 14, vein.Z + vein.DZ * 14
		local dx, dz, far = longest(map, x, z)
		if far > bestFar and index % 2 == 0 then
			best, bestX, bestZ, bestFar = Vector3.new(x, 0, z), dx, dz, far
		end
	end
	local at = DeepPlace.ToWorld(level, best.X + bestX * 40, best.Z + bestZ * 40) - center
	local view = behind(at, bestX, bestZ, 42, 32)
	view.Extra = golem(at, bestX, bestZ)
	-- Company
	local moves = {}
	for index, kind in COMPANY[level] do
		do
			local spot = best + Vector3.new(bestX, 0, bestZ) * (75 + index * 18)
			local side = if index % 2 == 0 then 12 else -12
			table.insert(moves, {
				Id = index,
				Kind = kind,
				X = spot.X - bestZ * side,
				Z = spot.Z + bestX * side,
				Angle = math.atan2(-bestZ, -bestX),
				Health = 1,
				State = "Hunt",
			})
		end
	end
	DeepMobs.Moves(level, moves, now)
	DeepMobs.Step(1 / 60)
	capture(`level{level}`, center, config, view)
	DeepMobs.Clear()
	local lift = DeepPlace.ToWorld(level, (map.Shaft or map.Entry).X, (map.Shaft or map.Entry).Z) - center
	local dx, dz = longest(map, (map.Shaft or map.Entry).X, (map.Shaft or map.Entry).Z)
	capture(`lift{level}`, center, config, {
		Eye = { lift.X + dx * 78, 34, lift.Z + dz * 78 },
		Look = { lift.X, 14, lift.Z },
	})
	if map.Arena then
		-- From the side on which one can step back furthest
		local bx, bz, far = longest(map, map.Arena.X, map.Arena.Z)
		DeepMobs.Moves(level, {
			{
				Id = 1,
				Kind = config.Boss,
				X = map.Arena.X,
				Z = map.Arena.Z,
				Angle = math.atan2(bz, bx),
				Health = 1,
				State = "Hunt",
			},
		}, now)
		DeepMobs.Step(1 / 60)
		local arena = DeepPlace.ToWorld(level, map.Arena.X, map.Arena.Z) - center
		local ax = arena + Vector3.new(bx, 0, bz) * math.min(62, far - 44)
		local arenaView = behind(ax, -bx, -bz, 36, 32)
		arenaView.Extra = golem(ax, -bx, -bz)
		capture(`arena{level}`, center, config, arenaView)
		DeepMobs.Clear()
	end
	-- One of every landmark, from close by
	local seen = {}
	for _, site in map.Sites do
		if not seen[site.Kind] then
			seen[site.Kind] = true
			local spot = DeepPlace.ToWorld(level, site.X, site.Z) - center
			local dx, dz = longest(map, site.X, site.Z)
			if site.Kind == "RoomShrine" then
				dx, dz = site.DX, site.DZ
			end
			capture(`site{level}_{site.Kind}`, center, config, {
				Eye = { spot.X + dx * 44, 26, spot.Z + dz * 44 },
				Look = { spot.X, 9, spot.Z },
				Lantern = { spot.X + dx * 24, 24, spot.Z + dz * 24 },
			})
		end
	end
	capture(`above{level}`, center, config, { Eye = { 0, 620, 60 }, Look = { 0, 0, 0 }, Day = true })
	for index = #scenes[`above{level}`].parts, 1, -1 do
		local part = scenes[`above{level}`].parts[index]
		if part.cf[2] > 50 and part.size[1] > 300 then
			table.remove(scenes[`above{level}`].parts, index) -- the roof
		end
	end
end
DeepWorld.Clear()

-- The coffers when they are open, and a rune stone whose runes are out
do
	local map = DeepMap.Make(1, 1)
	local left = {}
	for index in map.Sites do
		left[index] = 0
	end
	DeepWorld.Enter(1, map, nil, "High", left)
	local center = DeepPlace.Center(1)
	for _, site in map.Sites do
		if string.sub(site.Kind, 1, 4) == "Room" then
			local spot = DeepPlace.ToWorld(1, site.X, site.Z) - center
			capture(`open_{site.Kind}`, center, DeepConfig.Levels[1], {
				Eye = { spot.X + site.DX * 44, 26, spot.Z + site.DZ * 44 },
				Look = { spot.X, 9, spot.Z },
				Lantern = { spot.X + site.DX * 24, 24, spot.Z + site.DZ * 24 },
			})
		end
	end
	DeepWorld.Clear()
end

-- A party against the guardian of level 1: the real rules, a few seconds in
do
	local level = DeepSim.NewLevel(1, 1, 7)
	local map, config = level.Map, DeepConfig.Levels[1]
	local crew = { Spears = 3, Archers = 2, Settlers = 4 }
	local miner = DeepSim.NewMiner(1, {}, 0, { Hero = "Fieldstone", Level = 3, Crew = crew })
	local bx, bz, far = longest(map, map.Arena.X, map.Arena.Z)
	local reach = math.min(50, far - 44)
	DeepSim.Enter(level, miner, { X = map.Arena.X + bx * reach, Z = map.Arena.Z + bz * reach })
	DeepWorld.Enter(1, map, nil, "High")
	DeepParty.Enter(1)
	for frame = 1, 60 * 5 do
		now += 1 / 60
		if frame % 6 == 0 then
			for _, event in DeepSim.Step(level, 0.1) do
				DeepMobs.Event(1, event)
				DeepParty.Event(event)
			end
			DeepMobs.Moves(1, DeepPlace.UnpackMoves(DeepPlace.PackMoves(level.Mobs)), now)
			DeepParty.Moves(DeepPlace.UnpackCrew(DeepPlace.PackCrew({ miner.Mates })), now)
		end
		DeepMobs.Step(1 / 60)
		DeepParty.Step(1 / 60)
	end
	local center = DeepPlace.Center(1)
	local at = DeepPlace.ToWorld(1, miner.X, miner.Z) - center
	local view = behind(at, -bx, -bz, 46, 34)
	view.Extra = {}
	local cell = 5 * PartyConfig.Size * 1.22
	for _, piece in Heroes.HeroBram_1_1.Pieces do
		local part = Instance.new("Part")
		part.Size = piece.Size * cell
		part.Color = roblox.Color3.new(1, 1, 1)
		part:SetAttribute("City", piece.Mesh)
		cityMeshes[piece.Mesh] = "CityHero"
		local frame = DeepModels.Facing(at, -bx, -bz)
		table.insert(view.Extra, { Part = part, At = frame * CFrame.new(piece.At * cell) })
	end
	capture("party", center, config, view)
	print(`party: {#miner.Mates} of 9 stand after five seconds, {miner.Health} health`)
	DeepParty.Clear()
	DeepMobs.Clear()
	DeepWorld.Enter(0, nil, nil, "High")
	DeepParty.Enter(0)
	DeepParty.Rest(crew)
	DeepParty.Step(1 / 60)
	capture("partyCamp", DeepPlace.Center(0), DeepConfig.Camp, { Eye = { 26, 30, 34 }, Look = { -18, 6, -4 } })
	DeepParty.Clear()
	DeepWorld.Clear()
end

-- Mobs in a row, then what they look like in action
local row = { "Gnawling", "Spitcap", "Lurkstone", "Grumblehide", "Hollowheart" }
local spots = { -58, -36, -14, 14, 58 }
local HALF = CELL * DeepConfig.Rules.Size / 2
local function lineup(name, state, event, seconds)
	DeepMobs.Clear()
	now += 10
	local moves = {}
	for index, kind in row do
		table.insert(moves, {
			Id = index,
			Kind = kind,
			X = HALF + spots[index],
			Z = HALF,
			Angle = -math.pi / 2 - 0.35,
			Health = 1,
			State = state,
		})
	end
	table.insert(
		moves,
		{ Id = 9, Kind = "Lurkstone", X = HALF - 78, Z = HALF, Angle = -math.pi / 2, Health = 1, State = "Hide" }
	)
	DeepMobs.Moves(2, moves, now)
	DeepMobs.Step(1 / 60)
	if event then
		for index, kind in row do
			local attacks = DeepConfig.Mobs[kind].Attacks
			DeepMobs.Event(2, {
				Kind = event,
				Mob = index,
				Name = attacks[(seconds * 100 // 1) % #attacks + 1].Look,
				Seconds = 1,
				Left = 0.5,
			})
		end
	end
	for _ = 1, 60 * seconds do
		now += 1 / 60
		if event ~= "MobDown" then
			DeepMobs.Moves(2, moves, now)
		end
		DeepMobs.Step(1 / 60)
	end
	capture(name, DeepPlace.Center(2), FLOOR, {
		Eye = { -24, 30, -125 },
		Look = { -24, 14, 0 },
		Fov = 46,
		Extra = golem(Vector3.new(-100, 0, 0), 0.3, -1),
		Day = true,
	})
end
lineup("mobs", "Hunt", nil, 0.5)
lineup("mobsWindUp", "Warn", "Mark", 0.8)
lineup("mobsStrike", "Rest", "Mark", 1.05)
lineup("mobsDown", "Hunt", "MobDown", 0.3)
lineup("mobsRise", "Rise", nil, 0.6)
lineup("mobsSleep", "Sleep", nil, 0.5)
for index, kinds in
	{
		{ "Mossback", "Dripling", "Driplet", "Pilferling", "Drillsnout" },
		{ "Puffling", "Capmother", "Prismback", "Shardling", "Shardlet" },
		{ "Cinderling", "Slaghulk", "OldRootjaw" },
		{ "ForemanClank", "MotherMorel", "Unblinking" },
	}
do
	row = kinds
	spots = if #kinds == 5 then { -58, -30, -4, 22, 52 } else { -58, -8, 48 }
	lineup(`new{index}`, "Hunt", nil, 0.5)
	lineup(`new{index}Strike`, "Rest", "Mark", 1.05)
end
DeepMobs.Clear()

-- Veins: whole, cracked, about to burst, broken
local kinds = { "Stone", "Coal", "Ore", "RichOre", "Gems", "Geode" }
local map = table.clone(DeepMap.Make(1, 1))
map.Veins = {}
local left = {}
for index, kind in kinds do
	for stage, share in { 1, 0.5, 0.2, 0 } do
		table.insert(
			map.Veins,
			{ Kind = kind, X = HALF + (index - 3.5) * 24, Z = HALF + 30 - stage * 22, DX = 0, DZ = -1 }
		)
		table.insert(left, share)
	end
end
DeepWorld.Enter(1, map, left, "High")
for _, item in place:GetDescendants() do
	local size = if item:IsA("BasePart") then item.Size else nil
	local far = if size then (item.CFrame.Position - DeepPlace.Center(1)).Magnitude else 0
	if size and (far > 92 or size.Y > 40) then
		item.CFrame = CFrame.new(0, 9000, 0)
	end
end
capture("veins", DeepPlace.Center(1), FLOOR, { Eye = { -20, 74, -120 }, Look = { 0, 0, -6 }, Fov = 45, Day = true })
DeepWorld.Clear()

-- The way down, on the meadow
DeepDoor.Build(place)
local door = DeepConfig.Door.Position
local toward = -door.Unit
local meadow = {
	Floor = roblox.Color3.fromRGB(143, 202, 108),
	Ambient = roblox.Color3.fromRGB(150, 146, 138),
	Fog = roblox.Color3.fromRGB(168, 220, 244),
	Sight = 3000,
}
local near = toward * 52
capture("door", door, meadow, {
	Eye = { near.X * 1.9 + 18, 30, near.Z * 1.9 },
	Look = { 0, 20, 0 },
	Fov = 50,
	Day = true,
	Extra = golem(near * 0.8 + Vector3.new(-14, 0, -14), -toward.X, -toward.Z),
})
print(`door: {count()} parts`)
finish()
