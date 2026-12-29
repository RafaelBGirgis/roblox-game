--!nonstrict
-- CAVERNS: on
-- The remote for free digging (CARVING.md) on the whole server: good and bad input, what clients are sent, saves.
local Sim = require("./server_sim")

return function(h)
	local expect, check = h.expect, h.check
	local Carve = h.load("Carve")
	local CarveConfig = h.load("Config/CarveConfig")
	local GridConfig = h.load("Config/GridConfig")
	local RemoteConfig = h.load("Config/RemoteConfig")
	local heart = GridConfig.Heart
	local X, Y = (heart.Left + heart.Right) / 2, heart.Bottom - 1
	local v = Sim.Vector2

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
	local function start()
		local server = Sim.server()
		local ann, bob = server:join(1), server:join(2)
		Sim.advance(2)
		return server, ann, bob, server.Services.TownService:GetState(1)
	end
	local function rock(state)
		return Carve.Rock("Chest", state.Land.Chest)
	end

	test("a stroke marks, is dug, and reaches both clients", function()
		local server, ann, bob, state = start()
		local before = rock(state)
		server:send("Carve", ann, "Chest", "Dig", { v(X, Y), v(X, Y - 8) }, 1)
		check(#state.Carving.Chest > 20, "marked")
		Sim.advance(2)
		local mine = server.Clients[ann].Towns[1]
		expect(#(mine.Carving and mine.Carving.Chest or {})).toBe(#(state.Carving and state.Carving.Chest or {}))
		Sim.advance(120)
		check(rock(state) ~= before, "dug")
		for _, player in { ann, bob } do
			expect(rock(server.Clients[player].Towns[1])).toBe(rock(state))
			expect(server.Clients[player].Towns[1].Land.Chest.Cells).toBe(state.Land.Chest.Cells)
		end
		check(server.Clients[bob].Towns[1].Carving == nil, "nobody else hears of marks")
		server:send("Carve", ann, "Chest", "Raise", { v(X, Y) }, 1)
		check(#state.Raising.Chest > 0, "to be raised")
		server:send("Carve", ann, "Chest", "Undo", {}, 1)
		check(state.Raising == nil, "taken back")
		expect(#server.Notes + #server.Warnings).toBe(0)
	end)

	test("bad input does nothing at all", function()
		local server, ann, _, state = start()
		local before = Sim.copy(state)
		local good = { v(X, Y), v(X, Y - 8) }
		local long = table.create(CarveConfig.MostPoints + 1, v(X, Y))
		local holed = { v(X, Y), nil, v(X, Y) }
		local tries = {
			{},
			{ "Chest" },
			{ "Nowhere", "Dig", good, 1 },
			{ "LeftShoulder", "Dig", good, 1 },
			{ 5, "Dig", good, 1 },
			{ "Chest", "Explode", good, 1 },
			{ "Chest", nil, good, 1 },
			{ "Chest", {}, good, 1 },
			{ "Chest", "Dig", nil, 1 },
			{ "Chest", "Dig", "points", 1 },
			{ "Chest", "Dig", {}, 1 },
			{ "Chest", "Dig", long, 1 },
			{ "Chest", "Dig", holed, 1 },
			{ "Chest", "Dig", { 1, 2 }, 1 },
			{ "Chest", "Dig", { { X = X, Y = Y } }, 1 },
			{ "Chest", "Dig", { v(0 / 0, 1) }, 1 },
			{ "Chest", "Dig", { v(1, 1 / 0) }, 1 },
			{ "Chest", "Dig", { v(-1e9, 5) }, 1 },
			{ "Chest", "Dig", { v(5, 1e9) }, 1 },
			{ "Chest", "Dig", { v(X, Y), Extra = v(X, Y) }, 1 },
			{ "Chest", "Dig", good, 0 },
			{ "Chest", "Dig", good, #CarveConfig.Radius + 1 },
			{ "Chest", "Dig", good, 1.5 },
			{ "Chest", "Dig", good, "1" },
			{ "Chest", "Dig", good },
			{ "Chest", "Undo", long, 1 },
		}
		for index, try in tries do
			server:send("Carve", ann, table.unpack(try, 1, 4))
			check(state.Carving == nil and state.Raising == nil and rock(state) == rock(before), `try {index}`)
		end
		expect(#server.Notes + #server.Warnings).toBe(0)
		local rule = RemoteConfig.Carve
		expect(rule.Direction).toBe("ToServer")
		check(rule.MaxCalls and rule.WindowSeconds, "and it has a limit")
	end)

	test("a refusal is told now and then, with the ground as it is", function()
		local server, ann = start()
		for _ = 1, 14 do
			server:send("Carve", ann, "LeftArm", "Dig", { v(5, 5) }, 1)
			Sim.advance(1 / 7)
		end
		expect(#server.Notes).toBe(1)
		check(server.Direct.TownChange >= 5)
	end)

	test("not in a fight; and a player who comes back finds the ceilings", function()
		local server, ann, _, state = start()
		server.Services.TownService:BeginBattle(ann)
		server:send("Carve", ann, "Chest", "Dig", { v(X, Y - 3) }, 1)
		expect(state.Carving).toBeNil()
		check(string.find(server.Notes[1], "fight", 1, true))
		server.Services.TownService:EndBattle(ann)
		server:send("Carve", ann, "Chest", "Raise", { v(X, Y) }, 1)
		Sim.advance(60)
		local whole = rock(state)
		check(string.find(whole, "3"), "raised")
		server:leave(ann)
		Sim.advance(5)
		local again = server:join(1)
		Sim.advance(3)
		expect(rock(server.Services.TownService:GetState(1))).toBe(whole)
		expect(rock(server.Clients[again].Towns[1])).toBe(whole)
	end)
end
