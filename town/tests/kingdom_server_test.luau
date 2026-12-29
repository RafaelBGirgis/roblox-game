--!nonstrict
-- CAVERNS: both
-- The whole server on the kingdom: what clients are sent and how much of it, every remote with good and bad input, the
-- contract with the Deep, and saves of the first version.
local Sim = require("./server_sim")

return function(h)
	local STORE = "YouAreTheTown_v1"
	local expect, check = h.expect, h.check
	local Carve = h.load("Carve")
	local GridConfig = h.load("Config/GridConfig")
	local GoodsConfig = h.load("Config/GoodsConfig")
	local SendConfig = h.load("Config/SendConfig")
	local TownConfig = h.load("Config/TownConfig")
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

	-- A cavern's rock may be packed on one side and not on the other (KingdomPatch): what it says has to be the same
	local function ground(lands)
		local plain = {}
		for id, land in lands do
			local rock = if Carve.Is(id) then Carve.Rock(id, land) else nil
			plain[id] = { Cells = land.Cells, Found = land.Found, Rock = rock }
		end
		return plain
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
	local LAND = { "Land", "Buildings", "Open", "Castle", "Tier", "Golem", "Residents" }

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
		expect(ground(server.Clients[ann].Towns[1].Land)).toEqual(ground(town(server, ann).Land))
		server:send("Build", ann, "House", "LeftShoulder", HOUSE, 0)
		expect(#server.Clients[ann].Towns[1].Buildings).toBe(1)
		expect(#server.Clients[bob].Towns[1].Buildings).toBe(0)
		Sim.advance(3)
		expect(ground(server.Clients[bob].Towns[1].Land)).toEqual(ground(town(server, ann).Land))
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
				local plain = if key == "Land"
					then ground
					else function(value)
						return value
					end
				expect(plain(mine[key]), key).toEqual(plain(real[key]))
				expect(plain(theirs[key]), key).toEqual(plain(real[key]))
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
		server:send("PlansWait", ann, true)
		server:send("Plan", ann, "House", "LeftShoulder", { cell("LeftShoulder", 20, 20) }, 0, false)
		Sim.advance(10)
		local real = town(server, ann)
		expect(#real.Plans).toBe(1)
		local house = real.Buildings[1].Id
		local nan, many, row, plans = 0 / 0, {}, {}, {}
		for index = 1, 41 do
			many[index] = index
		end
		for index = 1, TownConfig.Kingdom.Planning.MostRow + 1 do
			row[index] = cell("LeftShoulder", index * 2, 30)
		end
		for index = 1, TownConfig.Kingdom.Planning.MostPlans + 1 do
			plans[index] = index
		end
		local place = "Forest"
		local bad = {
			Build = {
				{},
				{ "Castle", "LeftShoulder", 20, 0 },
				{ "House", "Elbow", 20, 0 },
				{ "House", "LeftShoulder", 0, 0 },
				{ "House", "LeftShoulder", 1021, 0 },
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
				{ "Chest", { 1, 1601 }, "Dig" },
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
				{ "No where", 2, 900 },
				{ string.rep("a", 41), 2, 900 },
				{ "", 2, 900 },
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
			BuildLink = { {}, { "Nowhere" }, { 5 }, { {} }, { true } },
			PackMass = {
				{},
				{ "Belly" },
				{ "Tail", true },
				{ "Belly", 1 },
				{ 5, true },
				{ {}, true },
				{ true, "Belly" },
			},
			Plan = {
				{},
				{ "Castle", "LeftShoulder", { 700 }, 0, false },
				{ "House", "Elbow", { 700 }, 0, false },
				{ "House", "LeftShoulder", 700, 0, false },
				{ "House", "LeftShoulder", {}, 0, false },
				{ "House", "LeftShoulder", row, 0, false },
				{ "Tree", "LeftShoulder", row, 0, true },
				{ "House", "LeftShoulder", { 700, 0 }, 0, false },
				{ "House", "LeftShoulder", { 700, 1021 }, 0, false },
				{ "House", "LeftShoulder", { 700, 20.5 }, 0, false },
				{ "House", "LeftShoulder", { 700, nan }, 0, false },
				{ "House", "LeftShoulder", { 700, "701" }, 0, false },
				{ "House", "LeftShoulder", { 700, { 701 } }, 0, false },
				{ "House", "LeftShoulder", { 700, x = 701 }, 0, false },
				{ "House", "LeftShoulder", { 700 }, 4, false },
				{ "House", "LeftShoulder", { 700 }, -1, true },
				{ "House", "LeftShoulder", { 700 }, nan, false },
				{ "House", "LeftShoulder", { 700 }, 0.5, false },
				{ "House", "LeftShoulder", { 700 } },
				{ "House", "LeftShoulder", { 700 }, 0 },
				{ "House", "LeftShoulder", { 700 }, 0, 1 },
				{ "House", "LeftShoulder", { 700 }, 0, "true" },
				{ "House", "LeftShoulder", { 700 }, 0, {} },
				{ {}, {}, {}, {}, {} },
				{ 1, 2, 3, 0, true },
			},
			-- Without anything Unplan takes all plans away: that is no nonsense, and not in here
			Unplan = {
				{ 0 },
				{ "all" },
				{ true },
				{ {} },
				{ plans },
				{ { 0 } },
				{ { -1 } },
				{ { 1.5 } },
				{ { nan } },
				{ { math.huge } },
				{ { "1" } },
				{ { { 1 } } },
				{ { 1, x = 2 } },
			},
			PlansWait = { {}, { 1 }, { 0 }, { "false" }, { nan }, { {} } },
			Move = {
				{},
				{ 0, "LeftShoulder", 700, 0 },
				{ -1, "LeftShoulder", 700, 0 },
				{ 1.5, "LeftShoulder", 700, 0 },
				{ nan, "LeftShoulder", 700, 0 },
				{ math.huge, "LeftShoulder", 700, 0 },
				{ "1", "LeftShoulder", 700, 0 },
				{ {}, "LeftShoulder", 700, 0 },
				{ house, "Elbow", 700, 0 },
				{ house, 7, 700, 0 },
				{ house, "LeftShoulder", 0, 0 },
				{ house, "LeftShoulder", 1021, 0 },
				{ house, "LeftShoulder", nan, 0 },
				{ house, "LeftShoulder", 700.5, 0 },
				{ house, "LeftShoulder", "700", 0 },
				{ house, "LeftShoulder", { 700 }, 0 },
				{ house, "LeftShoulder", 700 },
				{ house, "LeftShoulder", 700, 4 },
				{ house, "LeftShoulder", 700, -1 },
				{ house, "LeftShoulder", 700, nan },
				{ house, "LeftShoulder", 700, 0.5 },
			},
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
				Mass = real.Mass,
				Golem = real.Golem,
				Expeditions = real.Expeditions,
				Plans = real.Plans,
				PlansWait = real.PlansWait,
				NextId = real.NextId,
			}
		end
		local before = Sim.copy(still())
		expect(#before.Plans).toBe(1)
		expect(before.PlansWait).toBe(true)
		for name, cases in bad do
			for index, args in cases do
				server:send(name, ann, args[1], args[2], args[3], args[4], args[5])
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
				{ "SendExpedition", "Nowhere", 2, 900 },
				{ "BuyPower", "Core" },
				{ "PackMass", "Belly", false },
				{ "SettleCliff", "Belly", false },
				{ "PickGolem", "Crystal" },
				{ "Plan", "Keep", "LeftShoulder", { 430 }, 0, false },
				{ "Plan", "House", "Crown", { 430 }, 0, true },
				{ "Plan", "House", "LeftShoulder", { 1 }, 0, false },
				{ "Move", 999, "LeftShoulder", 430, 0 },
			}
		do
			server:send(case[1], ann, case[2], case[3], case[4], case[5], case[6])
			expect(#server.Notes, case[1]).toBe(index)
			check(#server.Notes[index] > 5, "no reason")
		end
		expect(town(server, ann).Buildings).toEqual(before)
		expect(town(server, ann).Plans).toBeNil()
		-- A building that is there, to where it can't stand
		server:send("Build", ann, "House", "LeftShoulder", HOUSE, 0)
		local house = town(server, ann).Buildings[1]
		local notes = #server.Notes
		for index, case in
			{
				{ "LeftShoulder", HOUSE, 0 }, -- where it stands
				{ "LeftShoulder", 1, 0 }, -- over the edge
				{ "Crown", 430, 0 }, -- a closed district
				{ "Chest", 5, 0 }, -- rock
			}
		do
			server:send("Move", ann, house.Id, case[1], case[2], case[3])
			expect(#server.Notes, `Move {index}`).toBe(notes + index)
			check(#server.Notes[notes + index] > 5, "no reason")
		end
		expect(house.Grid).toBe("LeftShoulder")
		expect(house.Plot).toBe(HOUSE)
		-- Taking away plans that are not there, and waiting twice, is nothing to speak of
		server:send("Unplan", ann)
		server:send("Unplan", ann, { 5, 6 })
		server:send("PlansWait", ann, false)
		expect(#server.Notes).toBe(notes + 4)
		expect(#server.Warnings).toBe(0)
	end)

	test("plans are laid out, built by the people, kept in the save, and nobody else hears of them", function()
		local server, ann, bob = start()
		local state = town(server, ann)
		local function plot(column, row)
			return cell("LeftShoulder", column, row)
		end
		local function mine()
			return server.Clients[ann].Towns[1]
		end
		local function theirs()
			return server.Clients[bob].Towns[1]
		end
		local wood = state.Goods.Wood
		server:send("PlansWait", ann, true)
		expect(state.PlansWait).toBe(true)
		expect(mine().PlansWait).toBe(true)
		-- A row; a plot that is in it twice counts once
		server:send(
			"Plan",
			ann,
			"House",
			"LeftShoulder",
			{ plot(17, 20), plot(20, 20), plot(23, 20), plot(20, 20) },
			0,
			false
		)
		expect(#state.Plans).toBe(3)
		expect(#state.Buildings).toBe(0)
		expect(state.Goods.Wood).toBe(wood)
		expect(mine().Plans).toEqual(state.Plans)
		-- Long enough for every kind of message, the whole state too
		Sim.advance(SendConfig.WholeSeconds + 5)
		expect(#state.Buildings).toBe(0)
		expect(mine().Plans).toEqual(state.Plans)
		expect(mine().PlansWait).toBe(true)
		expect(theirs().Plans).toBeNil()
		expect(theirs().PlansWait).toBeNil()
		expect(ground(theirs().Land)).toEqual(ground(state.Land))
		-- One of them is taken back
		server:send("Unplan", ann, { state.Plans[2].Id })
		expect(#state.Plans).toBe(2)
		expect(mine().Plans).toEqual(state.Plans)
		-- A row to be built now: what can be paid stands at once
		server:send("Plan", ann, "House", "LeftShoulder", { plot(17, 16), plot(20, 16) }, 2, true)
		expect(#state.Buildings).toBe(2)
		expect(#mine().Buildings).toBe(2)
		expect(#state.Plans).toBe(2)
		expect(state.Buildings[1].Turn).toBe(2)
		-- Go: one a second
		server:send("PlansWait", ann, false)
		expect(mine().PlansWait).toBeNil()
		Sim.advance(4)
		expect(#state.Buildings).toBe(4)
		expect(state.Plans).toBeNil()
		expect(mine().Plans).toBeNil()
		expect(#mine().Buildings).toBe(4)
		expect(#theirs().Buildings).toBe(4)
		check(math.abs(state.Goods.Wood - (wood - 4 * 12)) < 1, `{state.Goods.Wood} wood`)
		-- A late joiner sees the town, not the plans; the player who comes back finds them
		server:send("PlansWait", ann, true)
		server:send("Plan", ann, "House", "LeftShoulder", { plot(23, 16), plot(5, 5) }, 2, false)
		expect(#state.Plans).toBe(2)
		local cat = server:join(3)
		Sim.advance(2)
		expect(#server.Clients[cat].Towns[1].Buildings).toBe(4)
		expect(server.Clients[cat].Towns[1].Plans).toBeNil()
		expect(server.Clients[cat].Towns[1].PlansWait).toBeNil()
		local kept = Sim.copy(state.Plans)
		server:leave(ann)
		Sim.advance(2)
		ann = server:join(1)
		Sim.advance(2)
		local after = town(server, ann)
		check(after ~= state, "the town was not loaded again")
		expect(after.Plans).toEqual(kept)
		expect(after.PlansWait).toBe(true)
		expect(server.Clients[ann].Towns[1].Plans).toEqual(kept)
		expect(#after.Buildings).toBe(4)
		expect(theirs().Plans).toBeNil()
		expect(#server.Notes + #server.Warnings).toBe(0)
	end)

	test("a building is moved for its player at once and for the others soon, and says so", function()
		local server, ann, bob = start()
		server:send("Build", ann, "House", "LeftShoulder", HOUSE, 0)
		Sim.advance(3)
		local state = town(server, ann)
		local house = state.Buildings[1]
		local progress, goods = house.Progress, Sim.copy(state.Goods)
		check(progress > 0 and progress < 1, "the house is no site")
		local to = cell("LeftShoulder", 20, 20)
		server:send("Move", ann, house.Id, "LeftShoulder", to, 3)
		expect(#state.Buildings).toBe(1)
		expect(house.Plot).toBe(to)
		expect(house.Turn).toBe(3)
		expect(house.Progress).toBe(progress)
		expect(state.Goods).toEqual(goods)
		local mine = server.Clients[ann].Towns[1].Buildings
		expect(#mine).toBe(1)
		expect(mine[1].Id).toBe(house.Id)
		expect(mine[1].Plot).toBe(to)
		expect(mine[1].Turn).toBe(3)
		Sim.advance(3)
		local theirs = server.Clients[bob].Towns[1].Buildings
		expect(#theirs).toBe(1)
		expect(theirs[1].Plot).toBe(to)
		expect(theirs[1].Turn).toBe(3)
		for _, player in { ann, bob } do
			local moved = 0
			for _, entry in server.Clients[player].Events do
				if entry.TownId == 1 and entry.Event.Kind == "Moved" then
					moved += 1
					expect(entry.Event.BuildingId).toBe(house.Id)
					expect(entry.Event.Grid).toBe("LeftShoulder")
				end
			end
			expect(moved).toBe(1)
		end
		-- It goes on being built where it stands now
		Sim.advance(10)
		expect(house.Progress).toBe(1)
		expect(#server.Notes + #server.Warnings).toBe(0)
	end)

	test("a stroke in a cave marks at once, and is dug bit by bit; unmark and floors come through too", function()
		if GridConfig.Caverns then
			return -- carve_sim_test has the caverns' strokes
		end
		local server, ann = start()
		local cells = {}
		for column = 18, 23 do
			for row = 24, 21, -1 do
				table.insert(cells, cell("Chest", column, row))
			end
		end
		local state = town(server, ann)
		local before = state.Land.Chest.Cells
		server:send("Paint", ann, "Chest", cells, "Dig")
		expect(state.Land.Chest.Cells).toBe(before)
		expect(#state.Marks.Chest).toBe(#cells)
		server:send("Paint", ann, "Chest", { cells[#cells] }, "Unmark")
		expect(#state.Marks.Chest).toBe(#cells - 1)
		expect(#server.Notes).toBe(0)
	end)

	test("a player who paints rock that can't be dug is told now and then, and sees the truth", function()
		local server, ann = start()
		for _ = 1, 14 do
			server:send("Paint", ann, "LeftArm", { 1 }, "Dig")
			Sim.advance(1 / 7)
		end
		expect(#server.Notes).toBe(1)
		check(server.Direct.TownChange >= 5)
	end)

	test("rock is packed on from its step on, and may always come off", function()
		local server, ann = start()
		local state = town(server, ann)
		local step = h.load("Config/UnlockConfig").Steps.Mass
		state.Limits.Stone, state.Goods.Stone, state.MostPeople = 1000, 500, step.People - 1
		server:send("PackMass", ann, "Belly", true)
		expect(state.Mass).toEqual({})
		check(string.find(server.Notes[#server.Notes], tostring(step.People)), "says when it opens")
		state.MostPeople = step.People
		server:send("PackMass", ann, "Belly", true)
		expect(state.Mass.Belly).toBe(1)
		expect(ann.Mass.Belly).toBe(1) -- the body heard of it
		state.MostPeople = step.People
		server:send("PackMass", ann, "Belly", true)
		state.Goods.Wood = 100
		for _, bad in { { "Belly", "Castle" }, { "Head", "Homes" }, { "Belly", 7 }, { "Belly" }, { {}, false } } do
			server:send("SettleCliff", ann, bad[1], bad[2])
		end
		expect(state.Cliffs).toEqual({})
		server:send("SettleCliff", ann, "Belly", "Homes")
		expect(state.Cliffs).toEqual({ Belly = { "Homes" } })
		expect(ann.Cliffs).toEqual({ Belly = { "Homes" } })
		server:send("PackMass", ann, "Belly", false)
		expect(state.Mass.Belly).toBe(2) -- somebody lives there
		state.MostPeople = 0
		server:send("SettleCliff", ann, "Belly", false)
		expect(state.Cliffs).toEqual({})
		server:send("PackMass", ann, "Belly", false)
		server:send("PackMass", ann, "Belly", false)
		expect(state.Mass.Belly or 0).toBe(0)
	end)

	test("a bridge is built for its price, and everybody hears of it", function()
		local server, ann = start()
		local state = town(server, ann)
		state.Limits.Wood, state.Goods.Wood, state.Limits.Stone, state.Goods.Stone = 100, 100, 100, 100
		state.Open.Crown = false
		server:send("BuildLink", ann, "LeftCrown")
		expect(state.Links).toEqual({})
		check(#server.Notes > 0, "says why not")
		state.Open.Crown = true
		server:send("BuildLink", ann, "LeftCrown")
		expect(state.Links.LeftCrown).toBe(1)
		check(state.Goods.Wood < 100, "it is paid for")
	end)

	test("nobody changes a town in a fight", function()
		local server, ann = start()
		server:send("Build", ann, "House", "LeftShoulder", HOUSE, 0)
		server:send("Plan", ann, "House", "LeftShoulder", { cell("LeftShoulder", 20, 20) }, 0, false)
		server:send("PlansWait", ann, true)
		local real = town(server, ann)
		expect(#real.Plans).toBe(1)
		local before = Sim.copy(real)
		local copy = server.Services.TownService:BeginBattle(ann)
		server:send("Paint", ann, "LeftShoulder", { 1 }, "Water")
		server:send("Build", ann, "House", "LeftShoulder", 20, 0)
		server:send("Remove", ann, before.Buildings[1].Id)
		server:send("PickGolem", ann, "Clay")
		expect(#server.Notes).toBe(4)
		server:send("PackMass", ann, "Belly", true)
		expect(real.Mass).toEqual({})
		server:send("Plan", ann, "House", "LeftShoulder", { cell("LeftShoulder", 23, 20) }, 0, true)
		server:send("Plan", ann, "House", "LeftShoulder", { cell("LeftShoulder", 23, 20) }, 0, false)
		server:send("Unplan", ann)
		server:send("Unplan", ann, { before.Plans[1].Id })
		server:send("PlansWait", ann, false)
		server:send("Move", ann, before.Buildings[1].Id, "LeftShoulder", cell("LeftShoulder", 23, 20), 0)
		expect(#server.Notes).toBe(11)
		for _, note in server.Notes do
			check(string.find(note, "fight", 1, true), note)
		end
		-- Nor does time: the plan is not built while the town waits
		real.PlansWait, before.PlansWait, copy.PlansWait = nil, nil, nil
		Sim.advance(5)
		expect(#real.Plans).toBe(1)
		expect(#real.Buildings).toBe(1)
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
		expect(ground(after.Land)).toEqual(ground(before.Land))
		expect(#after.Buildings).toBe(#before.Buildings)
		for good in GoodsConfig do
			check(math.abs(after.Goods[good] - before.Goods[good]) < 5, good)
		end
	end)

	-- A whole life ----------------------------------------------------------------------------------------

	local DeepConfig = h.load("Config/DeepConfig")
	local DeepMap = h.load("Sim/DeepMap")

	-- Walks to a place of a level, round the corners, faster than any mob.
	local function walk(server, player, level, x, z, reach)
		local DeepPlace = server.Load("DeepPlace")
		local map = DeepMap.Make(level, math.floor(Sim.unixTime() / DeepConfig.Rules.DaySeconds))
		local size = map.Size
		local field = DeepMap.Field(map, DeepMap.CellAt(size, x, z), math.huge)
		for _ = 1, 2000 do
			local hereX, hereZ = DeepPlace.ToLocal(level, player.At)
			if math.sqrt((hereX - x) ^ 2 + (hereZ - z) ^ 2) <= reach then
				return true
			end
			local goalX, goalZ = x, z
			if not DeepMap.Clear(map, hereX, hereZ, x, z) then
				local cell = DeepMap.CellAt(size, hereX, hereZ)
				local best = field[cell]
				for _, next in { cell - size, cell + size, cell - 1, cell + 1 } do
					if field[next] and best and field[next] < best then
						best = field[next]
						goalX, goalZ = DeepMap.Middle(size, next)
					end
				end
			end
			local far = math.sqrt((goalX - hereX) ^ 2 + (goalZ - hereZ) ^ 2)
			local step = math.min(1, 10 / math.max(far, 1e-3))
			player.At += Sim.Vector3.new((goalX - hereX) * step, 0, (goalZ - hereZ) * step)
			Sim.advance(0.05)
		end
		return false
	end

	-- Leads a party into the first level
	local function goDown(server, player, crew)
		server:send("PartyGo", player, 1, "Fieldstone", crew or {}, 0)
		Sim.advance(1)
	end

	-- Breaks veins until the bag, as the last DeepState told it, holds this many pieces.
	local function mine(server, player, goal)
		local DeepPlace = server.Load("DeepPlace")
		local map = DeepMap.Make(1, math.floor(Sim.unixTime() / DeepConfig.Rules.DaySeconds))
		local entry = map.Entry
		local veins = table.clone(map.Veins)
		table.sort(veins, function(a, b)
			return (a.X - entry.X) ^ 2 + (a.Z - entry.Z) ^ 2 < (b.X - entry.X) ^ 2 + (b.Z - entry.Z) ^ 2
		end)
		local function bagged()
			local count = 0
			for _, amount in server.Clients[player].Deep.Bag or {} do
				count += amount
			end
			return count
		end
		for _, vein in veins do
			if bagged() >= goal then
				break
			end
			-- Beside it, not in it
			walk(server, player, 1, vein.X, vein.Z, 12)
			for _ = 1, 14 do
				local x, z = DeepPlace.ToLocal(1, player.At)
				server:send("DeepHit", player, Sim.Vector3.new(vein.X - x, 0, vein.Z - z).Unit)
				Sim.advance(0.5)
			end
		end
		Sim.advance(0.6)
		return bagged(), map
	end

	test("one player builds, mines, gets stronger, sends people out, trains, leaves and finds it all again", function()
		local server = Sim.server({ Deep = true })
		local ann = server:join(1)
		Sim.advance(1)
		local service, deep = server.Services.TownService, server.Services.DeepService
		server:send("Build", ann, "House", "LeftShoulder", HOUSE, 0)
		expect(#town(server, ann).Buildings).toBe(1)
		enrich(server, ann, 90)
		local state = town(server, ann)
		local built = {}
		for _, building in state.Buildings do
			building.Progress, building.Health = 1, 1
			built[building.Kind] = (built[building.Kind] or 0) + 1
		end
		check(built.WayfarersHall and built.Barracks, "the grown kingdom has no hall or no barracks")
		for good in state.Goods do
			state.Goods[good] = math.min(state.Goods[good], 20)
		end
		Sim.advance(2)

		-- The Deep
		server:send("DeepEnter", ann, 0)
		server:send("DeepEnter", ann, 1)
		check(not deep:IsDeep(ann), "went down without a party")
		service:BuyPower(ann, "Skin")
		expect(state.Power.Skin).toBe(0)
		goDown(server, ann, { Settlers = 2 })
		check(deep:IsDeep(ann), "not in the Deep")
		check(ann.Held ~= nil, "still as big as a golem")
		expect(#state.Expeditions).toBe(1)
		expect(state.Totals.Deepest).toBe(1)
		local rain = state.Culture.Rain
		server.Sensors = { Rain = 1, Submerged = 1, Impact = 1, Gathering = "Wood", Friend = true }
		local pieces, map = mine(server, ann, 12)
		check(pieces >= 12, `mined {pieces}`)
		server.Sensors = {}
		expect(state.Culture.Rain).toBe(rain)
		expect(state.Totals.Quakes).toBe(0)
		local notes, buildings = #server.Notes, #state.Buildings
		server:send("Build", ann, "Tree", "LeftShoulder", 1, 0)
		server:send("Remove", ann, state.Buildings[1].Id)
		expect(#state.Buildings).toBe(buildings)
		expect(#server.Notes).toBe(notes + 2)
		local copy, why = service:BeginBattle(ann)
		check(copy == nil and why and string.find(why, "Deep"), "to Battle Isle out of the Deep")
		local before = { Stone = state.Goods.Stone, Coal = state.Goods.Coal, Ore = state.Goods.Ore }
		check(walk(server, ann, 1, map.Entry.X, map.Entry.Z, 8), "no way back to the lift")
		Sim.advance(2)
		check(next(server.Clients[ann].Deep.Bag) == nil, "the bag is still full")
		check(state.Goods.Stone > before.Stone or state.Goods.Coal > before.Coal, "nothing came home")
		check(state.Totals.Mined >= 12, `{state.Totals.Mined} counted`)

		-- The anvil, only in the camp
		service:Deposit(ann, { Ore = 50, Stone = 50 })
		server:send("BuyPower", ann, "Skin")
		expect(state.Power.Skin).toBe(0)
		server:send("DeepEnter", ann, 0)
		Sim.advance(1)
		server:send("BuyPower", ann, "Skin")
		expect(state.Power.Skin).toBe(1)
		server:send("DeepLeave", ann)
		Sim.advance(1)
		check(not deep:IsDeep(ann) and ann.Held == nil, "still below")
		expect(#state.Expeditions).toBe(0)

		-- An expedition: the walk home makes no traffic of its own
		server:send("SendExpedition", ann, "Wood", 2, 900)
		expect(#state.Expeditions).toBe(1)
		expect(#server.Clients[ann].Towns[1].Expeditions).toBe(1)
		Sim.advance(3)
		local changes = server.Clients[ann].Changes
		changes.Expeditions = 0
		Sim.advance(840)
		expect(changes.Expeditions).toBe(0)
		check(server.Clients[ann].Towns[1].Expeditions[1].Left < 100, "whole states don't carry the time left")
		Sim.advance(70)
		expect(changes.Expeditions).toBe(1)
		expect(server.Clients[ann].Towns[1].Expeditions[1].Left).toBe(0)
		local trip = state.Expeditions[1]
		check(trip.Brings.Wood > 3, "hardly any wood")
		state.Goods.Wood = state.Limits.Wood - 1
		notes = #server.Notes
		server:send("Unpack", ann, trip.Id)
		expect(#server.Notes).toBe(notes + 1)
		check(string.find(server.Notes[#server.Notes], "rest waits"), server.Notes[#server.Notes])
		expect(server.Clients[ann].Towns[1].Expeditions[1].Brings.Wood).toBe(state.Expeditions[1].Brings.Wood)
		state.Goods.Wood, state.Goods.Mushrooms = 0, 0
		server:send("Unpack", ann, trip.Id)
		expect(#state.Expeditions).toBe(0)
		check(state.Goods.Wood > 0)
		server:send("SendExpedition", ann, "Wood", 2, 1800)

		-- Soldiers
		for good, amount in { Weapons = 10, Bread = 20 } do
			state.Goods[good] = amount
		end
		server:send("Train", ann, "Spears")
		expect(state.Army).toEqual({ Spears = 1 })
		expect(server.Clients[ann].Towns[1].Army).toEqual({ Spears = 1 })
		expect(state.Goods.Bread).toBe(14)
		notes = #server.Notes
		for _, kind in { "Militia", "Climbers" } do
			state.Goods.Cloth = 0
			server:send("Train", ann, kind)
		end
		expect(#server.Notes).toBe(notes + 2)
		for _, kind in { "Dragons", 5, {} } do
			server:send("Train", ann, kind)
		end
		expect(#server.Notes).toBe(notes + 2)
		expect(state.Army).toEqual({ Spears = 1 })

		-- Gone and back
		local kept = Sim.copy(state)
		server:leave(ann)
		Sim.advance(2)
		ann = server:join(1)
		Sim.advance(1)
		local after = town(server, ann)
		expect(#after.Buildings).toBe(#kept.Buildings)
		expect(after.Power).toEqual(kept.Power)
		expect(ann.Power.Skin).toBe(1)
		expect(after.Army).toEqual(kept.Army)
		expect(after.Totals.Mined).toBe(kept.Totals.Mined)
		expect(after.Totals.Expeditions).toBe(2) -- the party in the mine was one
		expect(service:GetDeepest(ann)).toBe(1)
		expect(#after.Expeditions).toBe(1)
		expect(after.Expeditions[1].Brings).toEqual(kept.Expeditions[1].Brings)
		check(after.Expeditions[1].Left < 1800 and after.Expeditions[1].Left > 1700)
		expect(#server.Warnings).toBe(0)
	end)

	test("a player who leaves from the dark keeps half of the bag, whoever hears of it first", function()
		for _, townFirst in { false, true } do
			for _, closing in { false, true } do
				Sim.reset()
				local server = Sim.server({ Deep = true, TownFirst = townFirst })
				local ann = server:join(1)
				Sim.advance(1)
				local state = town(server, ann)
				for good in state.Goods do
					state.Goods[good] = 0
				end
				state.Totals.Deepest = 1 -- the mine has opened
				state.People.Settlers = 8
				goDown(server, ann, { Settlers = 2 })
				check(
					server.Services.DeepService:IsDeep(ann),
					"not in the Deep: " .. tostring(server.Notes[#server.Notes])
				)
				local pieces = mine(server, ann, 12)
				check(pieces >= 12, `mined {pieces}`)
				local function hoard(goods)
					return goods.Coal + goods.Ore
				end
				local bag, had = Sim.copy(server.Clients[ann].Deep.Bag), hoard(state.Goods)
				local rare = (bag.Coal or 0) + (bag.Ore or 0)
				check(rare >= 2, "only stone in the bag")
				if closing then
					server:shutdown()
				else
					server:leave(ann)
					Sim.advance(2)
				end
				local saved = Sim.stored(STORE, "Player_1").Data.Town.State
				local came = hoard(saved.Goods) - had
				check(came >= math.floor(rare / 2) - 1 and came <= rare / 2, `{came} of {rare} came home`)
				check(saved.Totals.Mined >= 12, "not counted")
				if not closing then
					ann = server:join(1)
					Sim.advance(1)
					expect(#town(server, ann).Expeditions).toBe(0)
				end
				expect(#server.Warnings).toBe(0)
			end
		end
	end)

	test("gear is worn by whoever is at home, seen by its player and saved", function()
		local server, ann = start()
		local state = town(server, ann)
		state.MostPeople, state.Gear = 5000, { MossRune = 1 }
		for _, bad in
			{ { "Clay", "DuskRune" }, { "Clay", "Nonsense" }, { 7, "MossRune" }, { "Nobody", "MossRune" }, {} }
		do
			server:send("WearGear", ann, bad[1], bad[2])
			check(state.Worn == nil, "wears what is not there")
		end
		Sim.advance(3)
		server:send("WearGear", ann, "Clay", "MossRune")
		expect(state.Worn).toEqual({ Clay = { Rune = "MossRune" } })
		Sim.advance(2)
		expect(server.Clients[ann].Towns[1].Worn).toEqual({ Clay = { Rune = "MossRune" } })
		server:leave(ann)
		Sim.advance(2)
		ann = server:join(1)
		Sim.advance(1)
		expect(town(server, ann).Worn).toEqual({ Clay = { Rune = "MossRune" } })
	end)

	test("the place of finished kingdoms shows one, and leaves the save alone", function()
		local mine = KingdomMaker.Rival(1, "Mine", 20, dice(3))
		local export = h.load("Sim/KingdomSim").Export(mine)
		Sim.seed(STORE, "Player_1", { Data = { Town = export, SavedAt = Sim.unixTime() } })
		local server = Sim.server({ Attributes = { FinishedKingdom = true } })
		local ann = server:join(1)
		Sim.advance(30)
		local state = town(server, ann)
		expect(state.Castle.Rank).toBe(5)
		check(#state.Buildings > 300, `{#state.Buildings} buildings`)
		check((state.Open.Chest2 == true) == GridConfig.Caverns, "no second floor")
		check((state.Open.Skull2 == true) == GridConfig.Caverns, "no floor in the head")
		expect(state.Request).toBe(nil)
		check(#state.Cliffs.Belly > 0 and state.Open.LeftCliff3 and state.Open.BackCliff3, "cliffs and shelves")
		check(server.Clients[ann].Towns[1] ~= nil, "nothing was sent")
		server:leave(ann)
		Sim.advance(30)
		expect(#Sim.stored(STORE, "Player_1").Data.Town.State.Buildings).toBe(#mine.Buildings)
	end)

	test("time away brings a party home", function()
		local server, ann = start()
		enrich(server, ann, 90)
		Sim.advance(2)
		server:send("SendExpedition", ann, "Meadow", 3, 900)
		expect(#town(server, ann).Expeditions).toBe(1)
		server:leave(ann)
		Sim.advance(1000)
		ann = server:join(1)
		Sim.advance(1)
		local state = town(server, ann)
		expect(state.Expeditions[1].Left).toBe(0)
		expect(state.Totals.Expeditions).toBe(1)
	end)
end
