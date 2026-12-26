--!nonstrict
-- The way through the game (UNLOCKS.md): the order, what is open when, where requests lead, and the line of the mist.
return function(h)
	local test, check, expect = h.test, h.check, h.expect
	local City = h.load("Config/CityConfig")
	local Deep = h.load("Config/DeepConfig")
	local Grids = h.load("Config/GridConfig")
	local KingdomSim = h.load("Sim/KingdomSim")
	local Land = h.load("World/Land")
	local MistLine = h.load("MistLine")
	local Regions = h.load("Config/RegionConfig").Regions
	local Requests = h.load("Config/KingdomRequestConfig")
	local Config = h.load("Config/UnlockConfig")
	local Unlocks = h.load("Unlocks")
	local World = h.load("Config/WorldConfig")

	local function town(people)
		local state = KingdomSim.new(1, "Test")
		state.MostPeople = people
		return state
	end

	test("a new golem can dig, build and walk its meadow, and nothing else", function()
		local open = {}
		for _, step in Unlocks.List do
			if Unlocks.IsOpen(town(2), step.Id) then
				table.insert(open, step.Id)
			end
		end
		table.sort(open)
		expect(table.concat(open, " ")).toBe("Chest Home LeftShoulder")
	end)

	test("one thing opens after the other, in order, and never two regions at once", function()
		local last, state = -1, town(2)
		local seen = 0
		while true do
			local step, share = Unlocks.Next(state)
			if step == nil then
				break
			end
			check(step.People >= last, `{step.Id} is out of order`)
			check(share >= 0 and share < 1, `{step.Id} at {share}`)
			check(
				step.People - math.max(last, 2) <= 40,
				`{step.People - last} people without anything new before {step.Id}`
			)
			last = step.People
			state.MostPeople = step.People
			check(Unlocks.IsOpen(state, step.Id), `{step.Id} did not open`)
			seen += 1
		end
		expect(seen).toBe(#Unlocks.List - 3)
		check(Unlocks.Refusal(state, "Shallows") == nil, "no refusal when all is open")
		expect(Unlocks.Refusal(town(17), "Deep")).toBe("The Deep opens when 18 people live on you.")
	end)

	test("every region has its step, and one can walk to it over land that is open by then", function()
		for id in Regions do
			check(Unlocks.OfRegion(id) ~= nil, `{id} has no step`)
		end
		for id in Regions do
			local state = town(Unlocks.OfRegion(id).People)
			-- Flood the open land from the meadow, 60 studs at a time
			local reached, queue, visited = false, { { 0, 0 } }, { ["0 0"] = true }
			local at = 1
			while queue[at] and not reached do
				local x, z = queue[at][1], queue[at][2]
				at += 1
				if Land.RegionAt(x, z) == id then
					reached = true
				end
				for _, way in { { 60, 0 }, { -60, 0 }, { 0, 60 }, { 0, -60 } } do
					local nx, nz = x + way[1], z + way[2]
					local region = Land.RegionAt(nx, nz)
					if not visited[`{nx} {nz}`] and region and Unlocks.IsRegionOpen(state, region) then
						visited[`{nx} {nz}`] = true
						table.insert(queue, { nx, nz })
					end
				end
			end
			check(reached, `no dry way to {id} when it opens`)
		end
	end)

	test("requests only lead to open land", function()
		local places = {
			RainValley = World.RainValley.Center,
			Lake = World.Lake.Center,
			Mountain = World.Mountain.Center,
			OldMoss = World.OldMoss.Position,
			DeepStair = Deep.Door.Position,
		}
		for name, at in places do
			local region = Land.RegionAt(at.X, at.Z)
			expect(Config.Places[name] or "Home").toBe(region)
		end
		for id, request in Requests do
			check(
				request.Place == nil
					or places[request.Place]
					or ({ Meadow = true, Grove = true, Outcrop = true })[request.Place],
				`{id} leads to {request.Place}, which is not looked at here`
			)
		end
		-- The nearest trees and rocks are in the meadow
		for _, good in { "Wood", "Ore" } do
			local near = false
			for _, gather in World.Gathers do
				near = near or (gather.Good == good and Land.RegionAt(gather.At.X, gather.At.Z) == "Home")
			end
			check(near, `no {good} at home`)
		end
	end)

	test("buildings that belong to a step open with it", function()
		expect(City.WayfarersHall.People).toBe(Config.Steps.Trips.People)
		expect(City.Barracks.People).toBe(Config.Steps.Soldiers.People)
		expect(City.Keep.People).toBe(Config.Steps.Castle.People)
		check(Grids.Grids.Chest.People == 0, "digging is there from the first minute")
	end)

	test("whoever has been in the mine keeps it", function()
		local state = town(5)
		check(not Unlocks.IsOpen(state, "Deep"), "shut at first")
		state.Totals.Deepest = 1
		check(Unlocks.IsOpen(state, "Deep"), "kept")
	end)

	test("the switch for trying things out opens places, not the body", function()
		Unlocks.SetAll(true)
		local shallows, skull = Unlocks.IsOpen(town(2), "Shallows"), Unlocks.IsOpen(town(2), "Skull")
		Unlocks.SetAll(false)
		check(shallows and not skull, "places only")
	end)

	test("the mist is a closed line on the border", function()
		local state = town(2)
		local function isShut(x, z)
			return not Unlocks.IsRegionOpen(state, Land.RegionAt(x, z))
		end
		local pieces = MistLine.Around(isShut, 0, 0, 48, 14)
		check(#pieces > 20, `{#pieces} pieces`)
		local ends = {}
		for _, piece in pieces do
			for _, at in { { piece.AX, piece.AZ }, { piece.BX, piece.BZ } } do
				-- Each end lies on the border: open on one side, shut on the other
				local open, shut = false, false
				for index = 0, 15 do
					local angle = index / 16 * math.pi * 2
					local here = isShut(at[1] + math.cos(angle) * 4, at[2] + math.sin(angle) * 4)
					open, shut = open or not here, shut or here
				end
				check(open and shut, `{at[1]}, {at[2]} is not on the border`)
				local key = `{math.round(at[1] * 10)} {math.round(at[2] * 10)}`
				ends[key] = (ends[key] or 0) + 1
			end
		end
		-- Inside the square that was looked at, every end meets another
		for key, count in ends do
			local x, z = string.match(key, "^(%-?%d+) (%-?%d+)$")
			if math.abs(tonumber(x)) < 6000 and math.abs(tonumber(z)) < 6000 then
				check(count == 2, `a gap at {key}: {count}`)
			end
		end
		-- Nobody gets out of the meadow without crossing it: far in is noticed, leaning in is not
		check(MistLine.IsFarIn(isShut, -1150, 350, 70), "the middle of the Fen")
		check(not MistLine.IsFarIn(isShut, 0, 0, 70), "home")
		check(not MistLine.IsFarIn(isShut, pieces[1].AX, pieces[1].AZ, 70), "on the line")
	end)

	-- The real UnlockService on stand-ins for bodies, time and the network
	local function server(state)
		local sources = require("./sources")
		local world = { Jumps = {}, Said = {}, Away = false, At = nil }
		local function at(x, z, y)
			world.At = { X = x, Y = (y or 0) + Land.HeightAt(x, z), Z = z }
		end
		world.Go = at
		at(0, 0)
		local player = { UserId = 1, Name = "Ann" }
		local beat, env
		local fakes = {
			Remotes = {
				FireClient = function(_, _, text)
					table.insert(world.Said, text)
				end,
			},
		}
		local names = {
			"Config/IslandConfig",
			"Config/UnlockConfig",
			"World/Land",
			"MistLine",
			"Unlocks",
		}
		for _, name in names do
			fakes[name] = h.load(name)
		end
		fakes.KingdomTypes = {} -- types only
		local signal = { Connect = function() end }
		local function node(path)
			return setmetatable({ Path = path }, {
				__index = function(_, key)
					return node(if path == "" then key else `{path}/{key}`)
				end,
			})
		end
		local places = {
			ReplicatedStorage = { Shared = node("") },
			Players = {
				PlayerRemoving = signal,
				GetPlayers = function()
					return { player }
				end,
			},
			RunService = {
				IsStudio = function()
					return false
				end,
				Heartbeat = {
					Connect = function(_, fn)
						beat = fn
					end,
				},
			},
		}
		local vector = {}
		vector.new = function(x, y, z)
			return setmetatable({ X = x, Y = y, Z = z, Magnitude = math.sqrt(x * x + y * y + z * z) }, {
				__sub = function(a, b)
					return vector.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z)
				end,
				__unm = function(a)
					return vector.new(-a.X, -a.Y, -a.Z)
				end,
			})
		end
		env = setmetatable({
			game = {
				GetService = function(_, name)
					return places[name]
				end,
			},
			require = function(target)
				return assert(fakes[target.Path], target.Path)
			end,
			workspace = { SetAttribute = function() end },
			Vector3 = vector,
			CFrame = {
				new = function(x, y, z)
					return vector.new(x, y, z)
				end,
				lookAt = function(from)
					return from
				end,
			},
			warn = function(text)
				error(text, 0)
			end,
		}, { __index = getfenv() })
		local chunk = assert(loadstring(sources["Server/UnlockService"], "=Server/UnlockService"))
		setfenv(chunk, env)
		local service = chunk()
		local host = {
			GetPivot = function()
				return { LookVector = vector.new(0, 0, -1) }
			end,
		}
		service:Init({
			TownService = {
				GetState = function()
					return state
				end,
			},
			BodyService = {
				GetHost = function()
					return host
				end,
				BodyPosition = function()
					return world.At
				end,
				Teleport = function(_, _, frame)
					table.insert(world.Jumps, frame)
				end,
			},
			DeepService = {
				IsDeep = function()
					return world.Away
				end,
			},
		})
		service:Start()
		world.Service, world.Player = service, player
		world.Look = function()
			beat(1)
		end
		return world
	end

	test("the server puts back who gets past the mist, and nobody else", function()
		local state = town(2)
		local world = server(state)
		world.Go(-100, 40)
		world.Look()
		expect(#world.Jumps).toBe(0)
		world.Go(-1150, 350)
		world.Away = true
		world.Look()
		expect(#world.Jumps).toBe(0) -- in the Deep, wherever that is
		world.Away = false
		world.Look()
		expect(#world.Jumps).toBe(1)
		expect(world.Jumps[1].X).toBe(-100) -- where they last stood on open land
		expect(world.Jumps[1].Z).toBe(40)
		expect(world.Said[1]).toBe("Weeping Fen opens when 12 people live on you.")
		state.MostPeople = 12
		world.Look()
		expect(#world.Jumps).toBe(1)
		check(world.Service:Refusal(world.Player, "Deep") ~= nil, "the Deep is shut at 12")
		state.MostPeople = 18
		check(world.Service:Refusal(world.Player, "Deep") == nil, "and open at 18")
	end)

	test("both kinds of a corner", function()
		-- Shut land that touches itself at a corner gives two pieces that do not cross
		for _, flip in { false, true } do
			local pieces = MistLine.Around(function(x, z)
				return ((x < 5) == (z < 5)) ~= flip
			end, 5, 5, 10, 0)
			expect(#pieces).toBe(2)
			for _, piece in pieces do
				for _, corner in { { 0, 0 }, { 10, 0 }, { 10, 10 }, { 0, 10 } } do
					local shut = ((corner[1] < 5) == (corner[2] < 5)) ~= flip
					local far = MistLine.Distance(piece, corner[1], corner[2])
					check(shut or far > 4, `the piece cuts off an open corner: {far}`)
				end
			end
		end
	end)
end
