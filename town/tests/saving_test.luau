--!nonstrict
-- ProfileService and TownService together on simulated servers, with the failures live servers have.
local Sim = require("./server_sim")

return function(h)
	local STORE = "YouAreTheTown_v1"
	local expect, check = h.expect, h.check

	local sources = {}
	for path, source in require("./sources") do
		sources[if string.sub(path, 1, 7) == "Server/" then path else `Shared/{path}`] = source
	end
	Sim.configure(sources)

	local function test(name, fn)
		h.test(name, function()
			Sim.reset()
			fn()
		end)
	end

	local function town(server, player)
		return server.Services.TownService:GetState(player.UserId)
	end
	local function record()
		return Sim.stored(STORE, "Player_1")
	end
	local function storedWood()
		local saved = record()
		return saved and saved.Data.Town and saved.Data.Town.State.Resources.Wood
	end
	-- A new player who has built one hut, so that their town can be told from an empty one.
	local function settle(server)
		local ann = server:join(1)
		Sim.advance(2)
		server:send("Build", ann, "Hut", "LeftShoulder", 3)
		expect(#town(server, ann).Buildings).toBe(1)
		return ann
	end
	-- Leaves a town with a hut in the store.
	local function seedTown()
		local server = Sim.server()
		server:leave(settle(server))
		Sim.advance(2)
		server:crash()
		expect(#record().Data.Town.State.Buildings).toBe(1)
		return record()
	end

	for _, townFirst in { false, true } do
		test(`a town survives leaving and coming back (TownService first: {townFirst})`, function()
			local first = Sim.server({ TownFirst = townFirst })
			local ann = settle(first)
			Sim.advance(20)
			local before = town(first, ann)
			first:leave(ann)
			expect(town(first, ann)).toBeNil()
			Sim.advance(2)
			expect(record().Lock).toBeNil()
			local second = Sim.server()
			local again = second:join(1)
			Sim.advance(1)
			local after = town(second, again)
			expect(after.Buildings[1].Kind).toBe("Hut")
			expect(after.NextBuildingId).toBe(before.NextBuildingId)
			check(after.Clock >= before.Clock)
			expect(again.Tier).toBe(after.Tier)
			expect(#second.Notes).toBe(0)
			expect(#first.Warnings + #second.Warnings).toBe(0)
		end)
	end

	test("autosave writes the town as it is now", function()
		local server = Sim.server()
		settle(server)
		Sim.advance(61)
		expect(#record().Data.Town.State.Buildings).toBe(1)
		server:crash()
	end)

	test("time away mends the town and is reported once; a short absence is not", function()
		local seeded = seedTown()
		seeded.Data.Town.State.Buildings[1].Progress = 1
		seeded.Data.Town.State.Buildings[1].Health = 0.1
		seeded.Data.SavedAt = Sim.unixTime() - 3600
		Sim.seed(STORE, "Player_1", seeded)
		local server = Sim.server()
		local ann = server:join(1)
		Sim.advance(0.3)
		expect(town(server, ann).Buildings[1].Health).toBe(1)
		server:leave(ann)
		Sim.advance(1)

		seeded.Data.SavedAt = Sim.unixTime() - 100
		Sim.seed(STORE, "Player_1", seeded)
		ann = server:join(1)
		Sim.advance(0.3)
		expect(town(server, ann).Buildings[1].Health).toBeNear(0.1, 0.05)
	end)

	test("rejoining the same server while the last save is failing waits for it", function()
		local server = Sim.server()
		local ann = settle(server)
		Sim.outage = true
		server:leave(ann)
		Sim.advance(10)
		local again = server:join(1)
		Sim.advance(8)
		expect(town(server, again)).toBeNil()
		expect(#server.Notes).toBe(1) -- told why they wait
		Sim.outage = false
		Sim.advance(40)
		expect(#town(server, again).Buildings).toBe(1)
	end)

	test("the final save keeps trying through a two-minute outage", function()
		local server = Sim.server()
		local ann = settle(server)
		Sim.outage = true
		server:leave(ann)
		Sim.advance(120)
		Sim.outage = false
		Sim.advance(31)
		expect(#record().Data.Town.State.Buildings).toBe(1)
		expect(record().Lock).toBeNil()
	end)

	test("two servers never write the same player's save at once", function()
		local first, second = Sim.server(), Sim.server()
		local ann = settle(first)
		local twin = second:join(1)
		for _ = 1, 300 do
			Sim.advance(1)
			local a = first.Services.ProfileService:GetData(ann)
			local b = second.Services.ProfileService:GetData(twin)
			check(a ~= nil and b == nil)
		end
		check(town(second, twin) ~= nil, "the other server still lets them play")
		second:leave(twin)
		Sim.advance(10)
		expect(#record().Data.Town.State.Buildings).toBe(1)
	end)

	test("after a crash another server takes the lock over once it has run out", function()
		local first = Sim.server()
		settle(first)
		Sim.advance(61)
		first:crash()
		local second = Sim.server()
		local ann = second:join(1)
		Sim.advance(100)
		expect(second.Services.ProfileService:GetData(ann)).toBeNil()
		expect(#town(second, ann).Buildings).toBe(0) -- a town for this visit, meanwhile
		Sim.advance(140)
		check(second.Services.ProfileService:GetData(ann) ~= nil, "not taken over")
		expect(#town(second, ann).Buildings).toBe(1)
		expect(second.Notes[#second.Notes]).toBe("We found your saved town!")
	end)

	test("a server that comes back after a takeover writes nothing and lets the player go", function()
		local first = Sim.server()
		settle(first)
		local seeded = record()
		seeded.Lock = { Token = "another server", Time = Sim.unixTime() }
		seeded.Data.Marker = "newer"
		Sim.seed(STORE, "Player_1", seeded)
		Sim.advance(125)
		expect(#first.Kicked).toBe(1)
		expect(record().Data.Marker).toBe("newer")
		expect(record().Lock.Token).toBe("another server")
	end)

	test("a late save never replaces what another server stored since", function()
		local first = Sim.server()
		local ann = settle(first)
		Sim.outage = true
		first:leave(ann)
		Sim.advance(200)
		Sim.seed(STORE, "Player_1", { Data = { SavedAt = 5, Marker = "newer" }, ReleasedBy = "another server" })
		Sim.outage = false
		Sim.advance(60)
		expect(record().Data.Marker).toBe("newer")
	end)

	test("moving to another server during a long outage keeps the progress", function()
		for recovery = 200, 230, 3 do
			Sim.reset()
			local first, second = Sim.server(), Sim.server()
			local ann = settle(first)
			Sim.outage = true
			Sim.advance(recovery - 20)
			first:leave(ann)
			local again = second:join(1)
			Sim.advance(20)
			Sim.outage = false
			Sim.advance(39)
			expect(#town(second, again).Buildings, `{recovery} s`).toBe(1)
		end
	end)

	test("a final save that was stored but reported as failed settles cleanly", function()
		local server = Sim.server()
		local ann = settle(server)
		Sim.loseReplies = true
		server:leave(ann)
		Sim.advance(1)
		Sim.loseReplies = false
		Sim.advance(10)
		local again = server:join(1)
		Sim.advance(4)
		expect(#town(server, again).Buildings).toBe(1)
	end)

	test("in a long outage the player still plays, and the real town is never written over", function()
		local before = seedTown()
		local server = Sim.server()
		Sim.outage = true
		local ann = server:join(1)
		Sim.advance(70)
		expect(#town(server, ann).Buildings).toBe(0)
		check(string.find(server.Notes[#server.Notes], "safe", 1, true) ~= nil)
		server:send("Build", ann, "Farm", "LeftShoulder", 1)
		Sim.advance(120)
		server:leave(ann)
		Sim.outage = false
		Sim.advance(60)
		expect(record()).toEqual(before)
	end)

	test("when the store comes back the saved town replaces the borrowed one", function()
		seedTown()
		local server = Sim.server()
		Sim.outage = true
		local ann = server:join(1)
		Sim.advance(70)
		server:send("Build", ann, "Farm", "LeftShoulder", 1)
		Sim.outage = false
		Sim.advance(5)
		expect(town(server, ann).Buildings[1].Kind).toBe("Hut")
		server:leave(ann)
		Sim.advance(2)
		expect(record().Data.Town.State.Buildings[1].Kind).toBe("Hut")
	end)

	test("a new player who began in an outage keeps that town once there is a store", function()
		local server = Sim.server()
		Sim.outage = true
		local ann = server:join(1)
		Sim.advance(70)
		server:send("Build", ann, "Farm", "LeftShoulder", 1)
		Sim.outage = false
		Sim.advance(5)
		expect(town(server, ann).Buildings[1].Kind).toBe("Farm")
		server:leave(ann)
		Sim.advance(2)
		expect(record().Data.Town.State.Buildings[1].Kind).toBe("Farm")
	end)

	test("a save that can't be read is left exactly as it is", function()
		local newer = seedTown()
		newer.Data.Town.Version = 99
		for name, broken in
			{
				newer = newer,
				noTown = { Data = { Town = "a town", SavedAt = 3 } },
				noData = { Coins = 4 },
				text = "hello",
				badLock = { Data = { SavedAt = 3 }, Lock = "?" },
			}
		do
			Sim.reset()
			Sim.seed(STORE, "Player_1", broken)
			local server = Sim.server()
			local ann = server:join(1)
			Sim.advance(70)
			check(town(server, ann) ~= nil, `{name}: no town to play with`)
			check(#server.Notes >= 1, `{name}: not told`)
			server:send("Build", ann, "Hut", "LeftShoulder", 1)
			Sim.advance(70)
			server:leave(ann)
			Sim.advance(10)
			local after = record()
			if type(broken) == "table" and type(broken.Data) == "table" then
				expect(after.Data, name).toEqual(broken.Data)
			else
				expect(after, name).toEqual(broken)
			end
		end
	end)

	test("leaving while the save loads changes nothing and frees the lock", function()
		local before = seedTown()
		local server = Sim.server()
		Sim.latency = 2
		local ann = server:join(1)
		Sim.advance(1)
		server:leave(ann)
		Sim.advance(10)
		expect(record().Data).toEqual(before.Data)
		expect(record().Lock).toBeNil()
		expect(town(server, ann)).toBeNil()
	end)

	test("shutting down saves everyone, even with a short outage", function()
		local server = Sim.server()
		settle(server)
		Sim.outageSeconds(10)
		server:shutdown()
		expect(#record().Data.Town.State.Buildings).toBe(1)
		expect(record().Lock).toBeNil()
	end)

	test("a save asked for during a failing one is answered, not left hanging", function()
		local server = Sim.server()
		local ann = settle(server)
		Sim.outage = true
		local answers = {}
		for index = 1, 2 do
			server:spawn(function()
				answers[index] = server.Services.ProfileService:Save(ann)
			end)
			Sim.advance(3)
		end
		Sim.advance(40)
		expect(answers).toEqual({ false, false })
	end)

	test("Studio uses its own store, and an unpublished place just plays", function()
		local studio = Sim.server({ Studio = true })
		studio:leave(settle(studio))
		Sim.advance(2)
		expect(record()).toBeNil()
		check(Sim.stored(STORE .. "_Studio", "Player_1") ~= nil)
		for _, options in { { Unpublished = true }, { NoStore = true } } do
			local server = Sim.server(options)
			settle(server)
			server:shutdown()
			expect(record()).toBeNil()
		end
	end)

	-- Fights ---------------------------------------------------------------------------------------------

	test("during a fight clients see the copy, and the real town waits", function()
		local server = Sim.server()
		local ann = settle(server)
		Sim.advance(6)
		local TownService = server.Services.TownService
		local real = town(server, ann)
		local before = Sim.copy(real)
		local copy = TownService:BeginBattle(ann)
		check(copy ~= real and copy.Buildings[1] ~= real.Buildings[1] and copy.Resources ~= real.Resources)
		expect(copy).toEqual(before)
		expect(TownService:BeginBattle(ann)).toBeNil()
		copy.Buildings[1].Health = 0
		copy.Resources.Wood = 0
		server:send("Build", ann, "Farm", "LeftShoulder", 1)
		server:send("Remove", ann, 1)
		Sim.advance(10)
		expect(#copy.Buildings).toBe(1)
		expect(server.Sent.TownState.TownId).toBe(-1)
		expect(TownService:GetState(1)).toBe(copy)
		expect(real).toEqual(before)

		local samples = server.Samples
		TownService:GiveSpoils(ann, { Wood = 5, Ore = 1e9, Gold = 5 })
		expect(TownService:GetState(1)).toBe(copy)
		TownService:EndBattle(ann)
		expect(server.Samples).toBe(samples + 1)
		expect(town(server, ann)).toBe(real)
		expect(server.Sent.TownState).toEqual(real)
		expect(real.Buildings[1].Health).toBe(1)
		expect(real.Resources.Wood).toBe(before.Resources.Wood + 5)
		expect(real.Resources.Ore).toBe(real.Capacity.Ore)
		TownService:GiveSpoils(ann, { Wood = 5 })
		TownService:EndBattle(ann)
		expect(real.Resources.Wood).toBe(before.Resources.Wood + 5)
	end)

	for name, stop in
		{
			leaving = function(server, ann)
				server:leave(ann)
				server.Services.TownService:EndBattle(ann) -- BattleService hears of it last
			end,
			["a closing server"] = function(server)
				server:shutdown()
			end,
			autosave = function()
				Sim.advance(61)
			end,
		}
	do
		for _, townFirst in { false, true } do
			test(`{name} mid-fight saves the real town with its spoils ({townFirst})`, function()
				local server = Sim.server({ TownFirst = townFirst })
				local ann = settle(server)
				Sim.advance(6)
				local wood = town(server, ann).Resources.Wood
				local copy = server.Services.TownService:BeginBattle(ann)
				copy.Buildings[1].Health = 0
				copy.Resources.Wood = 0
				server.Services.TownService:GiveSpoils(ann, { Wood = 5 })
				stop(server, ann)
				Sim.advance(3)
				expect(storedWood()).toBe(wood + 5)
				expect(record().Data.Town.State.Buildings[1].Health).toBe(1)
			end)
		end
	end

	test("a save that comes in during a fight waits behind it", function()
		seedTown()
		local server = Sim.server()
		Sim.outage = true
		local ann = server:join(1)
		Sim.advance(70)
		server:send("Build", ann, "Farm", "LeftShoulder", 1)
		local copy = server.Services.TownService:BeginBattle(ann)
		Sim.outage = false
		Sim.advance(5)
		expect(town(server, ann)).toBe(copy)
		server.Services.TownService:EndBattle(ann)
		expect(town(server, ann).Buildings[1].Kind).toBe("Hut")
	end)

	test("spoils won with a borrowed town go to the saved one", function()
		seedTown()
		local wood = storedWood()
		local server = Sim.server()
		Sim.outage = true
		local ann = server:join(1)
		Sim.advance(70)
		server:send("Build", ann, "Farm", "LeftShoulder", 1)
		server.Services.TownService:BeginBattle(ann)
		server.Services.TownService:GiveSpoils(ann, { Wood = 5 })
		Sim.outage = false
		Sim.advance(5)
		server.Services.TownService:EndBattle(ann)
		expect(town(server, ann).Resources.Wood).toBe(wood + 5)
	end)

	-- Caves ----------------------------------------------------------------------------------------------

	local ROOM = { 97, 98, 99, 109, 110, 111, 121, 122, 123 } -- left of the first cave

	test("digging is sent, saved and dug again", function()
		local server = Sim.server()
		local ann = settle(server)
		local dug = town(server, ann).Caves.Chest.Dug
		server:send("Dig", ann, "Chest", ROOM, false)
		local after = town(server, ann).Caves.Chest.Dug
		check(after ~= dug)
		expect(server.Direct.TownState).toBe(1)
		Sim.advance(1)
		server:send("Build", ann, "Hut", "Chest", 98)
		expect(#town(server, ann).Buildings).toBe(2)
		server:send("Dig", ann, "Chest", { 97 }, true)
		check(string.find(server.Notes[#server.Notes], "Hut", 1, true))
		server:leave(ann)
		Sim.advance(2)
		expect(record().Data.Town.State.Caves.Chest.Dug).toBe(after)
		local again = Sim.server()
		local back = again:join(1)
		Sim.advance(1)
		expect(town(again, back).Caves.Chest.Dug).toBe(after)
		expect(#town(again, back).Buildings).toBe(2)
	end)

	test("a Dig remote full of nonsense changes nothing and says nothing", function()
		local server = Sim.server()
		local ann = settle(server)
		local before = Sim.copy(town(server, ann).Caves)
		local many = {}
		for index = 1, 25 do
			many[index] = 98 + index
		end
		local bad = {
			{ "Back", { 1 }, false },
			{ "Elbow", { 1 }, false },
			{ 5, { 1 }, false },
			{ "Chest", 99, false },
			{ "Chest", nil, false },
			{ "Chest", {}, false },
			{ "Chest", many, false },
			{ "Chest", { 99 }, nil },
			{ "Chest", { 99 }, 1 },
			{ "Chest", { 99, 0 }, false },
			{ "Chest", { 99, 145 }, false },
			{ "Chest", { 99, 1.5 }, false },
			{ "Chest", { 99, 0 / 0 }, false },
			{ "Chest", { 99, "98" }, false },
			{ "Chest", { 99, { 98 } }, false },
			{ "Chest", { 99, x = 98 }, false },
		}
		for index, args in bad do
			server:send("Dig", ann, args[1], args[2], args[3])
			expect(town(server, ann).Caves, `case {index}`).toEqual(before)
		end
		expect(#server.Notes + #server.Warnings).toBe(0)
		expect(server.Direct.TownState).toBeNil()
	end)

	test("painting: few states to the one who paints, few complaints, everything in the end", function()
		local server = Sim.server()
		local ann = settle(server)
		-- Two seconds of painting as fast as the remote allows, half of it into solid rock
		for index = 1, 14 do
			server:send("Dig", ann, "Chest", { if index % 2 == 0 then ROOM[#ROOM - index // 2 + 1] else 1 }, false)
			Sim.advance(1 / 7)
		end
		check(#server.Notes == 1, `{#server.Notes} complaints`)
		check(server.Direct.TownState <= 14, `{server.Direct.TownState} states`)
		Sim.advance(5)
		server.Direct.TownState = 0
		for _, cell in ROOM do
			server:send("Dig", ann, "Chest", { cell }, true)
		end
		check(server.Direct.TownState < 9, `{server.Direct.TownState} states at once`)
	end)

	test("nobody digs in a fight", function()
		local server = Sim.server()
		local ann = settle(server)
		local real = town(server, ann)
		local before = Sim.copy(real.Caves)
		local copy = server.Services.TownService:BeginBattle(ann)
		server:send("Dig", ann, "Chest", ROOM, false)
		expect(copy.Caves).toEqual(before)
		expect(real.Caves).toEqual(before)
		check(string.find(server.Notes[1], "fight", 1, true))
		server.Services.TownService:EndBattle(ann)
		server:send("Dig", ann, "Chest", ROOM, false)
		check(real.Caves.Chest.Dug ~= before.Chest.Dug)
	end)

	-- Stones ---------------------------------------------------------------------------------------------

	test("a picked stone is checked, worn, saved and worn again", function()
		local server = Sim.server()
		local ann = settle(server)
		expect(ann.Golem).toBe("Fieldstone")
		for _, bad in { "Marzipan", 5, false, {} } do
			server:send("GolemPick", ann, bad)
		end
		expect(#server.Notes).toBe(0)
		server:send("GolemPick", ann, "Crystal")
		expect(#server.Notes).toBe(1)
		expect(ann.Golem).toBe("Fieldstone")
		server.Services.TownService:BeginBattle(ann)
		server:send("GolemPick", ann, "Clay")
		expect(ann.Golem).toBe("Fieldstone")
		server.Services.TownService:EndBattle(ann)
		server:send("GolemPick", ann, "Clay")
		expect(ann.Golem).toBe("Clay")
		expect(server.Sent.TownState.Golem).toBe("Clay")
		server:leave(ann)
		Sim.advance(2)
		local again = server:join(1)
		Sim.advance(1)
		expect(again.Golem).toBe("Clay")
		expect(town(server, again).Golem).toBe("Clay")
	end)

	test("trouble with the body does not keep a town from loading", function()
		seedTown()
		local server = Sim.server({ BrokenBody = true })
		local ann = server:join(1)
		Sim.advance(1)
		expect(#town(server, ann).Buildings).toBe(1)
		expect(#server.Warnings).toBe(1)
	end)
end
