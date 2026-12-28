--!nonstrict
-- CAVERNS: on
-- Two players at once with the real services: in the mine together, one leaving while the other goes on, and both saved.
local Sim = require("./server_sim")

return function(h)
	local expect, check = h.expect, h.check
	local STORE = "YouAreTheTown_v1"
	local DeepConfig = h.load("Config/DeepConfig")
	local DeepMap = h.load("Sim/DeepMap")
	local sources = {}
	for path, source in require("./sources") do
		sources[if string.sub(path, 1, 7) == "Server/" then path else `Shared/{path}`] = source
	end
	Sim.configure(sources)

	local function start()
		Sim.reset()
		local server = Sim.server({ Deep = true })
		local ann, bob = server:join(1), server:join(2)
		Sim.advance(1)
		for _, player in { ann, bob } do
			local state = server.Services.TownService:GetState(player.UserId)
			state.Totals.Deepest = 1 -- the mine has opened
			state.MostPeople = 500
			state.People.Settlers = 40
			state.Army = { Spears = 4 }
		end
		return server, ann, bob
	end

	local function down(server, player, level, hero, crew)
		server:send("PartyGo", player, level, hero, crew, 0)
		Sim.advance(0.5)
		check(
			server.Services.DeepService:IsDeep(player),
			`{player.Name}: {server.Notes[#server.Notes]} {server.Warnings[1]}`
		)
	end

	local function count(goods)
		local sum = 0
		for _, amount in goods or {} do
			sum += amount
		end
		return sum
	end

	local function heard(server, player, kind, id)
		local found = 0
		for _, event in server.Clients[player].Mine do
			if event.Kind == kind and (id == nil or event.Id == id) then
				found += 1
			end
		end
		return found
	end

	-- Both stand at the vein nearest to the lift and strike it in turn, until it breaks
	local function breakTogether(server, players)
		local DeepPlace = server.Load("DeepPlace")
		local map = DeepMap.Make(1, math.floor(Sim.unixTime() / DeepConfig.Rules.DaySeconds))
		local best, nearest = nil, math.huge
		for _, vein in map.Veins do
			local far = (vein.X - map.Entry.X) ^ 2 + (vein.Z - map.Entry.Z) ^ 2
			if far < nearest and (DeepConfig.Veins[vein.Kind].Pick or 0) == 0 then
				best, nearest = vein, far
			end
		end
		local field = DeepMap.Field(map, DeepMap.CellAt(map.Size, best.X, best.Z), math.huge)
		for _, player in players do
			for _ = 1, 1000 do
				local x, z = DeepPlace.ToLocal(1, player.At)
				if math.sqrt((x - best.X) ^ 2 + (z - best.Z) ^ 2) <= 12 then
					break
				end
				local goalX, goalZ = best.X, best.Z
				if not DeepMap.Clear(map, x, z, goalX, goalZ) then
					local cell = DeepMap.CellAt(map.Size, x, z)
					local least = field[cell]
					for _, next in { cell - map.Size, cell + map.Size, cell - 1, cell + 1 } do
						if field[next] and least and field[next] < least then
							least = field[next]
							goalX, goalZ = DeepMap.Middle(map.Size, next)
						end
					end
				end
				local far = math.sqrt((goalX - x) ^ 2 + (goalZ - z) ^ 2)
				local step = math.min(1, 10 / math.max(far, 1e-3))
				player.At += Sim.Vector3.new((goalX - x) * step, 0, (goalZ - z) * step)
				Sim.advance(0.05)
			end
		end
		for _ = 1, 20 do
			for _, player in players do
				local x, z = DeepPlace.ToLocal(1, player.At)
				server:send("DeepHit", player, Sim.Vector3.new(best.X - x, 0, best.Z - z).Unit)
			end
			Sim.advance(0.5)
		end
	end

	h.test("two parties share a level: both see each other's blows, and both get what they dug together", function()
		local server, ann, bob = start()
		down(server, ann, 1, "Fieldstone", { Settlers = 2, Spears = 1 })
		down(server, bob, 1, "Clay", { Spears = 2 })
		local first, second = server.Clients[ann], server.Clients[bob]
		expect(first.Deep.Friends).toEqual({ ["1"] = 1, ["2"] = 1 })
		expect(second.Deep.Friends).toEqual({ ["1"] = 1, ["2"] = 1 })
		local parties = {}
		for _, mate in server.Load("DeepPlace").UnpackCrew(first.Crew) do
			parties[mate.Owner] = (parties[mate.Owner] or 0) + 1
		end
		check((parties[1] or 0) + (parties[2] or 0) == 5 and parties[1] ~= 5 and parties[2] ~= 5, "not both parties")
		breakTogether(server, { ann, bob })
		for _, client in { ann, bob } do
			for _, id in { 1, 2 } do
				check(heard(server, client, "Swing", id) > 0, `{client.Name} saw no blow of {id}`)
				check(heard(server, client, "Loot", id) > 0, `{client.Name} saw no loot of {id}`)
			end
		end
		check(count(first.Deep.Bag) > 0 and count(second.Deep.Bag) > 0, "somebody went away empty")
		expect(#server.Warnings).toBe(0)
	end)

	h.test("one leaves the game in the mine; the other plays on, and both are saved", function()
		local server, ann, bob = start()
		down(server, ann, 1, "Fieldstone", { Settlers = 2 })
		down(server, bob, 1, "Fieldstone", { Settlers = 2 })
		breakTogether(server, { ann, bob })
		server:leave(ann)
		Sim.advance(2)
		check(server.Services.DeepService:IsDeep(bob), "the other was thrown out")
		expect(server.Clients[bob].Deep.Friends).toEqual({ ["2"] = 1 })
		expect(server.Clients[bob].Towns[1]).toBeNil()
		local saved = Sim.stored(STORE, "Player_1")
		check(saved.Lock == nil and #saved.Data.Town.State.Expeditions == 0, "a party is still out in the save")
		check(saved.Data.Town.State.Totals.Mined > 0, "nothing was counted")
		breakTogether(server, { bob })
		ann = server:join(1)
		Sim.advance(1)
		expect(server.Services.DeepService:IsDeep(ann)).toBe(false)
		down(server, ann, 1, "Fieldstone", { Settlers = 2 })
		expect(server.Clients[bob].Deep.Friends["1"]).toBe(1)
		server:send("DeepLeave", bob)
		Sim.advance(1)
		check(server.Services.DeepService:IsDeep(ann) and not server.Services.DeepService:IsDeep(bob), "the wrong one")
		server:shutdown()
		for id = 1, 2 do
			local own = Sim.stored(STORE, `Player_{id}`)
			check(own.Lock == nil and #own.Data.Town.State.Expeditions == 0, `Player_{id}`)
		end
		expect(#server.Warnings).toBe(0)
	end)

	h.test("a floor of the endless depths is one floor for both, with one goal", function()
		local server, ann, bob = start()
		local service = server.Services.TownService
		for id = 1, 2 do
			local totals = service:GetState(id).Totals
			totals.Deepest, totals.Depth = 5, 11
		end
		down(server, ann, 11, "Fieldstone", { Settlers = 2 })
		down(server, bob, 11, "Clay", { Settlers = 2 })
		local first, second = server.Clients[ann].Deep, server.Clients[bob].Deep
		expect(first.Goal.Kind).toBe(second.Goal.Kind)
		expect(second.Friends).toEqual({ ["1"] = 11, ["2"] = 11 })
		expect(#server.Warnings).toBe(0)
	end)

	h.test("two heroes at one lift stand apart, on open ground in its light", function()
		local DeepSim = h.load("Sim/DeepSim")
		for number = 1, 5 do
			for day = 1, 12 do
				local map = DeepMap.Make(number, day)
				local level = { Map = map, Miners = {} }
				local first = DeepSim.EntrySpot(level)
				expect(first).toEqual(map.Entry)
				level.Miners[1] = { X = first.X, Z = first.Z }
				local second = DeepSim.EntrySpot(level)
				local apart = math.sqrt((second.X - first.X) ^ 2 + (second.Z - first.Z) ^ 2)
				check(apart >= DeepConfig.Rules.Arrive.Apart, `level {number}, day {day}: only {apart} studs`)
				check(DeepMap.IsOpen(map, second.X, second.Z), `level {number}, day {day}: in the rock`)
				check(DeepSim.LiftAt(map, second.X, second.Z), `level {number}, day {day}: outside the light`)
			end
		end
	end)

	h.test("the bag of the mine never holds a part of a piece", function()
		local KingdomSim = h.load("Sim/KingdomSim")
		local state = KingdomSim.new(1, "Full")
		state.Goods.Stone = state.Limits.Stone - 2.4
		expect(KingdomSim.Deposit(state, { Stone = 9 }, true).Stone).toBe(2)
		expect(KingdomSim.Deposit(state, { Stone = 7 }, true).Stone).toBe(0)
		expect(KingdomSim.Deposit(state, { Stone = 7 }).Stone).toBeNear(0.4, 1e-6)
	end)

	h.test("the winner hears what the stores had room for", function()
		local text = h.load("Sim/BattleSim").SpoilsText
		local won = { Wood = 55, Ore = 25 }
		expect(text(won, { Wood = 55, Ore = 25 })).toBe("55 wood and 25 ore to take home!")
		expect(text({ Wood = 15, Ore = 0 }, { Wood = 15 })).toBe("15 wood to take home!")
		check(string.find(text(won, { Wood = 3.6 }), "^3 wood to take home! Your stores"))
		check(string.find(text(won, {}), "full", 1, true))
	end)

	h.test("a golem gets up where no other stands", function()
		local WakingSpots = h.load("WakingSpots")
		local others = {}
		for index = 1, 8 do
			-- Size 4: the save has not come yet, and then the golem grows where it stands
			local x, z = WakingSpots.Pick(9, 0, 4, others)
			for _, other in others do
				local apart = math.sqrt((other.X - x) ^ 2 + (other.Z - z) ^ 2)
				check(apart >= WakingSpots.Apart(14, 14), `golem {index}: only {apart} studs`)
			end
			table.insert(others, { X = x, Z = z, Scale = 4 })
		end
		for _, other in others do
			other.Scale = 14
		end
		expect((WakingSpots.Pick(9, 0, 14, others))).toBe(9)
	end)
end
