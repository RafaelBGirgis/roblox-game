--!nonstrict
-- The whole server on the kingdom: what clients are sent and how much of it, every remote with good and bad input, the
-- contract with the Deep, and saves of the first version.
local Sim = require("./server_sim")

return function(h)
	local STORE = "YouAreTheTown_v1"
	local expect, check = h.expect, h.check
	local GridConfig = h.load("Config/GridConfig")
	local GoodsConfig = h.load("Config/GoodsConfig")
	local ExpeditionConfig = h.load("Config/ExpeditionConfig")
	local KingdomMaker = h.load("Sim/KingdomMaker")
	local TownSim = h.load("Sim/TownSim")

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
	local function cell(grid, column, row)
		return (row - 1) * GridConfig.Grids[grid].Columns + column
	end
	local function dice(seed)
		local state = seed * 7919 + 13
		return function()
			state = (state * 48271) % 2147483647
			return state / 2147483647
		end
	end
	local HOUSE = cell("LeftShoulder", 13, 11)
	local LAND = { "Land", "Buildings", "Open", "Castle", "Tier", "Golem", "Festival", "Residents" }

	local function start()
		local server = Sim.server()
		local ann, bob = server:join(1), server:join(2)
		Sim.advance(2)
		return server, ann, bob
	end
	-- Turns a player's town into a grown one.
	local function enrich(server, player, buildings, seed)
		local state = town(server, player)
		local made = KingdomMaker.Rival(player.UserId, state.Name, buildings, dice(seed or 1))
		for _, key in
			{ "Land", "Buildings", "Open", "People", "Goods", "Limits", "Homes", "MostPeople", "NextId", "Coins" }
		do
			state[key] = Sim.copy(made[key])
		end
		state.Coins = 1e5
	end

	test("everybody knows every kingdom, Old Moss too", function()
		local server, ann, bob = start()
		for _, player in { ann, bob } do
			local towns = server.Clients[player].Towns
			check(towns[1] and towns[2] and towns[-1], "a town is missing")
			check(#towns[-1].Buildings > 60, "Old Moss has no kingdom")
		end
		server:leave(bob)
		expect(server.Clients[ann].Towns[2]).toBeNil()
		expect(#server.Warnings).toBe(0)
	end)

	test("nothing is sent to somebody whose client is not ready", function()
		local server = Sim.server({ Deaf = true })
		server:join(1)
		Sim.advance(30)
		expect(server.Direct.TownState).toBeNil()
		expect(server.Direct.TownChange).toBeNil()
	end)

	test("painting and building reach the player at once and the others soon", function()
		local server, ann, bob = start()
		local before = town(server, ann).Land.LeftShoulder.Cells
		server:send("Paint", ann, "LeftShoulder", { cell("LeftShoulder", 12, 9), cell("LeftShoulder", 11, 9) }, "Road")
		check(town(server, ann).Land.LeftShoulder.Cells ~= before, "no road")
		expect(server.Clients[ann].Towns[1].Land).toEqual(town(server, ann).Land)
		server:send("Build", ann, "House", "LeftShoulder", HOUSE, 0)
		expect(#server.Clients[ann].Towns[1].Buildings).toBe(1)
		expect(#server.Clients[bob].Towns[1].Buildings).toBe(0)
		Sim.advance(3)
		expect(server.Clients[bob].Towns[1].Land).toEqual(town(server, ann).Land)
		expect(#server.Clients[bob].Towns[1].Buildings).toBe(1)
		local id = town(server, ann).Buildings[1].Id
		server:send("Remove", ann, id)
		expect(#server.Clients[ann].Towns[1].Buildings).toBe(0)
		Sim.advance(3)
		expect(#server.Clients[bob].Towns[1].Buildings).toBe(0)
		expect(#server.Notes + #server.Warnings).toBe(0)
	end)

	test("events come after the change they are about", function()
		local server, ann, bob = start()
		server:send("Build", ann, "House", "LeftShoulder", HOUSE, 0)
		Sim.advance(15)
		for _, player in { ann, bob } do
			local built = false
			for _, entry in server.Clients[player].Events do
				built = built or (entry.TownId == 1 and entry.Event.Kind == "Built")
			end
			check(built, "nobody told them")
			expect(server.Clients[player].Towns[1].Buildings[1].Progress).toBe(1)
		end
	end)

	test("what clients see follows a busy kingdom", function()
		local server, ann, bob = start()
		enrich(server, ann, 40)
		for step = 1, 40 do
			server.Sensors = {
				Speed = if step % 3 == 0 then 1 else 0,
				Sun = (step % 5) / 5,
				Rain = (step % 4) / 4,
				Impact = if step % 13 == 0 then 0.8 else 0,
			}
			Sim.advance(1)
		end
		server.Sensors = {}
		Sim.advance(25)
		local real = town(server, ann)
		local mine, theirs = server.Clients[ann].Towns[1], server.Clients[bob].Towns[1]
		for _, key in LAND do
			if key ~= "Buildings" then
				expect(mine[key], key).toEqual(real[key])
				expect(theirs[key], key).toEqual(real[key])
			end
		end
		expect(#mine.Buildings).toBe(#real.Buildings)
		for index, building in real.Buildings do
			for _, seen in { mine.Buildings[index], theirs.Buildings[index] } do
				expect(seen.Id).toBe(building.Id)
				check(
					math.abs(seen.Work - building.Work) < 0.36,
					`{building.Kind} works {building.Work}, not {seen.Work}`
				)
				check(math.abs(seen.Health - building.Health) < 0.06, building.Kind)
			end
		end
		for good, amount in real.Goods do
			check(math.abs(mine.Goods[good] - amount) < 6, `{good}: {mine.Goods[good]} for {amount}`)
		end
	end)

	test("eight full kingdoms fit through the line", function()
		local server = Sim.server()
		local players = {}
		for index = 1, 8 do
			players[index] = server:join(index)
		end
		Sim.advance(2)
		for index, player in players do
			enrich(server, player, 90, index)
			-- Up to 150 with small things, as players fill every corner
			local state = town(server, player)
			local count = 0
			for _, id in { "LeftShoulder", "RightShoulder", "Back" } do
				for plot = 1, GridConfig.Grids[id].Columns * GridConfig.Grids[id].Rows do
					if #state.Buildings < 150 and h.load("Grid").Fits(state, id, "Tree", plot, 0) then
						count += 1
						table.insert(state.Buildings, {
							Id = state.NextId,
							Kind = "Tree",
							Grid = id,
							Plot = plot,
							Turn = 0,
							Level = 1,
							Health = 1,
							Progress = 1,
							Work = 1,
						})
						state.NextId += 1
					end
				end
			end
			expect(#state.Buildings).toBe(150)
		end
		Sim.advance(21)
		local function measure(name, seconds, most)
			for _, player in players do
				server.Clients[player].Bytes = 0
			end
			for second = 1, seconds do
				server.Sensors = {
					Speed = if second % 20 < 10 then 1 else 0,
					Sun = 0.5 + 0.5 * math.sin(second / 10),
					Rain = math.max(0, math.sin(second / 15)),
				}
				if name == "painting" then
					for index, player in players do
						for part = 1, 7 do
							local at = cell("Back", 1 + (second * 7 + part) % 21, 9 + index % 2)
							server:send("Paint", player, "Back", { at }, if second % 6 < 3 then "Water" else "Clear")
						end
					end
				end
				Sim.advance(1)
			end
			local worst = 0
			for _, player in players do
				worst = math.max(worst, server.Clients[player].Bytes / seconds)
			end
			print(
				string.format(
					"    eight kingdoms of 150, %s: %.1f KB a second to each player (largest %.1f KB)",
					name,
					worst / 1000,
					server.Clients[players[1]].Largest / 1000
				)
			)
			check(worst < most, `{name}: {worst} bytes a second`)
		end
		measure("weather and running", 60, 30000)
		measure("painting", 60, 40000)
		expect(#server.Warnings).toBe(0)
	end)

	-- Bad input ------------------------------------------------------------------------------------------

	test("nonsense from clients changes nothing and says nothing", function()
		local server, ann = start()
		server:send("Build", ann, "House", "LeftShoulder", HOUSE, 0)
		Sim.advance(10)
		local real = town(server, ann)
		local nan, many = 0 / 0, {}
		for index = 1, 41 do
			many[index] = index
		end
		local place = next(ExpeditionConfig.Places)
		local bad = {
			Build = {
				{},
				{ "Castle", "LeftShoulder", 20, 0 },
				{ "House", "Elbow", 20, 0 },
				{ "House", "LeftShoulder", 0, 0 },
				{ "House", "LeftShoulder", 256, 0 },
				{ "House", "LeftShoulder", nan, 0 },
				{ "House", "LeftShoulder", 20.5, 0 },
				{ "House", "LeftShoulder", 20 },
				{ "House", "LeftShoulder", 20, 4 },
				{ "House", "LeftShoulder", 20, -1 },
				{ "House", "LeftShoulder", 20, nan },
				{ {}, {}, {}, {} },
				{ 1, 2, 3, 0 },
			},
			Paint = {
				{},
				{ "Elbow", { 1 }, "Road" },
				{ "Chest", { 1 }, "Paint" },
				{ "Chest", { 1 } },
				{ "Chest", 5, "Dig" },
				{ "Chest", {}, "Dig" },
				{ "Back", many, "Road" },
				{ "Chest", { 1, 401 }, "Dig" },
				{ "Chest", { 1, 0 }, "Dig" },
				{ "Chest", { 1, 1.5 }, "Dig" },
				{ "Chest", { 1, nan }, "Dig" },
				{ "Chest", { 1, "2" }, "Dig" },
				{ "Chest", { 1, { 2 } }, "Dig" },
				{ "Chest", { 1, x = 2 }, "Dig" },
				{ 7, { 1 }, "Dig" },
			},
			SendExpedition = {
				{},
				{ "Nowhere", 2, 900 },
				{ place, 0, 900 },
				{ place, -3, 900 },
				{ place, 1.5, 900 },
				{ place, nan, 900 },
				{ place, math.huge, 900 },
				{ place, 2, nan },
				{ place, 2, math.huge },
				{ place, 2, 0 },
				{ place, "2", 900 },
				{ place, {}, {} },
			},
			PickGolem = { {}, { "Marzipan" }, { 5 }, { {} } },
			BuyPower = { {}, { "Wings" }, { 5 }, { {} } },
		}
		for _, name in { "Rise", "Repair", "Remove", "Unpack" } do
			bad[name] = { {}, { 0 }, { -1 }, { 1.5 }, { nan }, { math.huge }, { "1" }, { {} } }
		end
		local function still()
			return {
				Buildings = real.Buildings,
				Land = real.Land,
				Goods = real.Goods,
				Coins = real.Coins,
				Power = real.Power,
				Golem = real.Golem,
				Expeditions = real.Expeditions,
			}
		end
		local before = Sim.copy(still())
		for name, cases in bad do
			for index, args in cases do
				server:send(name, ann, args[1], args[2], args[3], args[4])
				expect(still(), `{name} {index}`).toEqual(before)
			end
		end
		expect(#server.Notes + #server.Warnings).toBe(0)
	end)

	test("what is well formed but not allowed is answered with a reason", function()
		local server, ann = start()
		local before = Sim.copy(town(server, ann).Buildings)
		for index, case in
			{
				{ "Build", "Keep", "LeftShoulder", 130, 0 },
				{ "Build", "House", "Crown", 130, 0 },
				{ "Rise", 999 },
				{ "Repair", 999 },
				{ "Remove", 999 },
				{ "Unpack", 999 },
				{ "SendExpedition", (next(ExpeditionConfig.Places)), 2, 900 },
				{ "BuyPower", "Core" },
				{ "PickGolem", "Crystal" },
			}
		do
			server:send(case[1], ann, case[2], case[3], case[4], case[5])
			expect(#server.Notes, case[1]).toBe(index)
			check(#server.Notes[index] > 5, "no reason")
		end
		expect(town(server, ann).Buildings).toEqual(before)
		expect(#server.Warnings).toBe(0)
	end)

	test("a player who paints rock that can't be dug is told now and then, and sees the truth", function()
		local server, ann = start()
		for _ = 1, 14 do
			server:send("Paint", ann, "Chest", { 1 }, "Dig")
			Sim.advance(1 / 7)
		end
		expect(#server.Notes).toBe(1)
		check(server.Direct.TownChange >= 5)
	end)

	test("nobody changes a town in a fight", function()
		local server, ann = start()
		server:send("Build", ann, "House", "LeftShoulder", HOUSE, 0)
		local real = town(server, ann)
		local before = Sim.copy(real)
		local copy = server.Services.TownService:BeginBattle(ann)
		server:send("Paint", ann, "LeftShoulder", { 1 }, "Water")
		server:send("Build", ann, "House", "LeftShoulder", 20, 0)
		server:send("Remove", ann, before.Buildings[1].Id)
		server:send("PickGolem", ann, "Clay")
		expect(copy).toEqual(before)
		expect(real).toEqual(before)
		check(string.find(server.Notes[1], "fight", 1, true))
	end)

	-- The Deep -------------------------------------------------------------------------------------------

	test("the Deep banks goods, and power is bought, worn, saved and worn again", function()
		local server, ann = start()
		local service = server.Services.TownService
		local state = town(server, ann)
		local fitted = service:Deposit(ann, { Stone = 30, Ore = 1e6, Mud = 5, Coal = 0 / 0 })
		expect(fitted.Stone).toBeNear(30, 1e-6)
		expect(fitted.Ore).toBeNear(state.Limits.Ore, 1e-6)
		expect(fitted.Mud).toBeNil()
		expect(server.Clients[ann].Towns[1].Goods.Ore).toBe(state.Goods.Ore)
		expect(service:GetPower(ann)).toEqual({ Skin = 0, Fists = 0, Pick = 0, Bag = 0, Core = 0 })
		service.MayUseAnvil = function()
			return false, "The anvil is in the camp."
		end
		server:send("BuyPower", ann, "Skin")
		expect(server.Notes[1]).toBe("The anvil is in the camp.")
		service.MayUseAnvil = nil
		server:send("BuyPower", ann, "Skin")
		expect(service:GetPower(ann).Skin).toBe(1)
		expect(ann.Power.Skin).toBe(1)
		expect(server.Clients[ann].Towns[1].Power.Skin).toBe(1)
		check(not service:BuyPower(ann, "Fists"), "Fists for free")
		server:leave(ann)
		Sim.advance(2)
		local again = server:join(1)
		Sim.advance(1)
		expect(service:GetPower(again).Skin).toBe(1)
		expect(again.Power.Skin).toBe(1)
		local stranger = { UserId = 77 }
		expect(service:Deposit(stranger, { Stone = 5 })).toEqual({})
		check(not service:BuyPower(stranger, "Skin"))
	end)

	-- Saves ----------------------------------------------------------------------------------------------

	test("a save of the first version becomes a kingdom, and the old one is kept beside it", function()
		local old = TownSim.new(1, "User1")
		old.Population, old.MostPeople, old.Mood = 30, 34, 0.8
		old.Resources.Wood = 50
		old.Golem = "Clay"
		old.Culture.Rain = 120
		TownSim.Build(old, "Hut", "LeftShoulder", 1)
		local export = TownSim.Export(old)
		Sim.assertStorable(export)
		Sim.seed(STORE, "Player_1", { Data = { Town = export, SavedAt = Sim.unixTime() - 50 } })
		local server = Sim.server()
		local ann = server:join(1)
		Sim.advance(1)
		local state = town(server, ann)
		expect(state.Golem).toBe("Clay")
		expect(ann.Golem).toBe("Clay")
		check(state.Culture.Rain >= 120)
		check(state.MostPeople >= 30, state.MostPeople)
		check(state.Land.Chest ~= nil and state.Goods.Bread ~= nil)
		server:leave(ann)
		Sim.advance(2)
		local data = Sim.stored(STORE, "Player_1").Data
		expect(data.FirstTown).toEqual(export)
		check(data.Town.Version ~= export.Version)
		ann = server:join(1)
		Sim.advance(1)
		expect(town(server, ann).Golem).toBe("Clay")
		expect(#server.Warnings).toBe(0)
	end)

	test("a full kingdom takes little of what a save may hold, and comes back as it was", function()
		local server, ann = start()
		enrich(server, ann, 60)
		Sim.advance(3)
		local before = Sim.copy(town(server, ann))
		server:leave(ann)
		Sim.advance(2)
		local bytes = Sim.jsonLength(Sim.stored(STORE, "Player_1"))
		print(string.format("    a kingdom of %d buildings is saved in %.1f KB", #before.Buildings, bytes / 1000))
		check(bytes < 100000)
		ann = server:join(1)
		Sim.advance(0.2)
		local after = town(server, ann)
		expect(after.Land).toEqual(before.Land)
		expect(#after.Buildings).toBe(#before.Buildings)
		for good in GoodsConfig do
			check(math.abs(after.Goods[good] - before.Goods[good]) < 5, good)
		end
	end)

	test("an expedition comes back while its player is away", function()
		local server, ann = start()
		enrich(server, ann, 40)
		local state = town(server, ann)
		local place, seconds = nil, 900
		for id, config in ExpeditionConfig.Places do
			if place == nil or (config.Order or 0) < (ExpeditionConfig.Places[place].Order or 0) then
				place = id
			end
		end
		local hall = false
		for _, building in state.Buildings do
			hall = hall or building.Kind == "WayfarersHall"
		end
		if not hall then
			for _, building in state.Buildings do
				if building.Kind ~= "House" and building.Grid == "Chest" then
					building.Kind = "WayfarersHall"
					break
				end
			end
		end
		Sim.advance(2)
		server:send("SendExpedition", ann, place, 2, seconds)
		expect(#town(server, ann).Expeditions, server.Notes[#server.Notes]).toBe(1)
		server:leave(ann)
		Sim.advance(1000)
		ann = server:join(1)
		Sim.advance(1)
		local expedition = town(server, ann).Expeditions[1]
		check(expedition.Left <= 0, `{expedition.Left} seconds left`)
		server:send("Unpack", ann, expedition.Id)
		expect(#town(server, ann).Expeditions).toBe(0)
	end)
end
