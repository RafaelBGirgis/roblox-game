--!nonstrict
-- Expeditions: who may go, what they bring against the Deep, time away, unpacking, and that nobody and nothing is lost.
return function(h)
	local Expeditions = h.load("Sim/Expeditions")
	local ExpeditionConfig = h.load("Config/ExpeditionConfig")
	local GoodsConfig = h.load("Config/GoodsConfig")
	local assertStorable = require("./server_sim").assertStorable
	local expect, test, check = h.expect, h.test, h.check
	local HOUR = 3600

	local function town(changes)
		local state = {
			TownId = 7,
			MostPeople = 200,
			NextId = 1,
			Buildings = { { Id = 900, Kind = "WayfarersHall", Progress = 1, Health = 1, Work = 1 } },
			People = { Settlers = 20, Crafters = 10, Guildfolk = 0, Courtiers = 0 },
			Workers = {
				Settlers = { Free = 10, Needed = 10 },
				Crafters = { Free = 4, Needed = 6 },
				Guildfolk = { Free = 0, Needed = 0 },
				Courtiers = { Free = 0, Needed = 0 },
			},
			Goods = {},
			Limits = {},
			Expeditions = {},
			Totals = {},
		}
		for key, value in changes or {} do
			state[key] = value
		end
		return state
	end

	local function roomy(state)
		for good in GoodsConfig do
			state.Limits[good] = 1e6
		end
		return state
	end

	local function worth(goods)
		local sum = 0
		for good, amount in goods do
			sum += amount * ExpeditionConfig.Worth[good]
		end
		return sum
	end

	local function refused(state, place, people, seconds, word)
		local ok, reason = Expeditions.Send(state, place, people, seconds)
		check(not ok, "should have been refused")
		check(type(reason) == "string", "no reason given")
		if word then
			check(string.find(reason, word, 1, true) ~= nil, `"{reason}" does not mention "{word}"`)
		end
		expect(#state.Expeditions).toBe(0)
	end

	test("every place names real goods and adds up to one whole", function()
		for id, place in ExpeditionConfig.Places do
			local sum = 0
			for good, share in place.Mix do
				check(GoodsConfig[good] ~= nil, `{id} brings unknown {good}`)
				check(ExpeditionConfig.Worth[good] ~= nil, `{good} has no worth`)
				sum += share
			end
			check(math.abs(sum - 1) < 1e-9, `{id} adds up to {sum}`)
		end
	end)

	test("farm goods, ore and gems can all be gathered", function()
		local found = {}
		for _, place in ExpeditionConfig.Places do
			for good in place.Mix do
				found[good] = true
			end
		end
		for _, good in { "Grain", "Ore", "Gems", "Stone", "Coal", "Wood" } do
			check(found[good], `nobody brings {good}`)
		end
	end)

	test("everybody out together brings a fifth of the Deep, to any place and however they are split", function()
		for id in ExpeditionConfig.Places do
			for _, parties in { { 12 }, { 6, 6 }, { 4, 4, 4 }, { 2, 3, 7 } } do
				local sum = 0
				for _, people in parties do
					sum += worth(Expeditions.Expected(id, people, HOUR))
				end
				check(math.abs(sum / ExpeditionConfig.DeepWorthPerHour - 0.2) < 1e-9, `{id} brings {sum}`)
			end
		end
	end)

	test("whole goods come out right on average, so short trips are as good as long ones", function()
		for id in ExpeditionConfig.Places do
			local state = roomy(town())
			for _ = 1, 3000 do
				check(Expeditions.Send(state, id, 2, 900))
				Expeditions.Step(state, 900)
				check(Expeditions.Unpack(state, state.Expeditions[1].Id))
				state.Workers.Settlers.Free = 10
			end
			for good, amount in Expeditions.Expected(id, 2, 900) do
				local share = state.Goods[good] / (amount * 3000)
				check(math.abs(share - 1) < 0.15, `{id} {good}: {share} of what it should be`)
			end
		end
	end)

	test("sending takes the free people and comes back with the goods", function()
		local state = roomy(town())
		check(Expeditions.Send(state, "Hills", 12, HOUR))
		expect(state.Workers.Settlers.Free).toBe(0)
		expect(state.Workers.Crafters.Free).toBe(2)
		expect(Expeditions.Out(state)).toBe(12)
		expect(state.People.Settlers).toBe(20)
		expect(#Expeditions.Step(state, HOUR - 1)).toBe(0)
		local events = Expeditions.Step(state, 1)
		expect(#events).toBe(1)
		expect(events[1].Kind).toBe("ExpeditionBack")
		expect(events[1].Id).toBe("Hills")
		expect(Expeditions.Out(state)).toBe(0)
		expect(state.Totals.Expeditions).toBe(1)
		expect(#Expeditions.Step(state, 100)).toBe(0)
		check(Expeditions.Unpack(state, state.Expeditions[1].Id))
		check(state.Goods.Ore > 0 and state.Goods.Coal > 0, "nothing arrived")
		expect(#state.Expeditions).toBe(0)
	end)

	test("time away counts in full, in one go", function()
		local state = town()
		check(Expeditions.Send(state, "Wood", 4, 8 * HOUR))
		check(Expeditions.Send(state, "Gems", 4, HOUR))
		local events = Expeditions.Away(state, 7 * HOUR)
		expect(#events).toBe(1)
		expect(state.Expeditions[1].Left).toBe(HOUR)
		expect(state.Expeditions[2].Left).toBe(0)
		expect(#Expeditions.Away(state, 400 * 24 * HOUR)).toBe(1)
		expect(state.Totals.Expeditions).toBe(2)
	end)

	test("broken clocks change nothing", function()
		local state = town()
		check(Expeditions.Send(state, "Wood", 4, HOUR))
		for _, seconds in { 0, -50, 0 / 0, -math.huge } do
			expect(#Expeditions.Away(state, seconds)).toBe(0)
			expect(state.Expeditions[1].Left).toBe(HOUR)
		end
	end)

	test("many small steps end like one big one", function()
		local state = town()
		check(Expeditions.Send(state, "Wood", 4, 900))
		local events = 0
		for _ = 1, 9000 do
			events += #Expeditions.Step(state, 0.1)
		end
		expect(events).toBe(1)
		expect(state.Expeditions[1].Left).toBe(0)
	end)

	test("nonsense from a client is refused", function()
		local state = town()
		for _, place in { "Moon", "", 5, false, {} } do
			refused(state, place, 4, HOUR)
		end
		refused(state, nil, 4, HOUR)
		for _, people in { 0, -4, 1, 2.5, 0 / 0, math.huge, 1e12, "4", {} } do
			refused(state, "Wood", people, HOUR)
		end
		for _, seconds in { 0, -900, 901, 9e9, 0 / 0, math.huge, "900" } do
			refused(state, "Wood", 4, seconds)
		end
		expect(state.NextId).toBe(1)
		expect(state.Workers.Settlers.Free).toBe(10)
		check(not Expeditions.Unpack(state, 0 / 0))
		check(not Expeditions.Unpack(state, "1"))
	end)

	test("each rule says what is missing", function()
		local hall = { Id = 900, Kind = "WayfarersHall", Progress = 1, Health = 1, Work = 1 }
		local function with(key, value)
			local other = table.clone(hall)
			other[key] = value
			return town({ Buildings = { other } })
		end
		refused(town({ Buildings = {} }), "Wood", 4, HOUR, "Build")
		refused(with("Progress", 0.5), "Wood", 4, HOUR, "finished")
		refused(with("Health", 0.1), "Wood", 4, HOUR, "Repair")
		refused(with("Lacks", "Road"), "Wood", 4, HOUR, "road")
		refused(town({ MostPeople = 25 }), "Gems", 4, HOUR, "50")
		refused(town(), "Wood", 13, HOUR, "12")
		local busy = town()
		busy.Workers.Settlers.Free, busy.Workers.Crafters.Free = 1.9, 0
		refused(busy, "Wood", 2, HOUR, "work")
	end)

	test("a second hall helps when the first is broken", function()
		local state = town({
			Buildings = {
				{ Id = 1, Kind = "WayfarersHall", Progress = 1, Health = 0, Work = 0 },
				{ Id = 2, Kind = "WayfarersHall", Progress = 1, Health = 1, Work = 1 },
			},
		})
		check(Expeditions.Send(state, "Wood", 2, HOUR))
	end)

	test("three parties and twelve people are the most, and nobody goes twice", function()
		local state = town()
		check(Expeditions.Send(state, "Wood", 4, 900))
		check(Expeditions.Send(state, "Wood", 4, HOUR))
		expect(Expeditions.MostPeople(state)).toBe(4)
		check(not Expeditions.Send(state, "Wood", 5, HOUR))
		check(Expeditions.Send(state, "Wood", 4, HOUR))
		state.Workers.Settlers.Free = 50
		check(not Expeditions.Send(state, "Wood", 2, HOUR))
		-- One is back, but its goods still lie in the hall
		Expeditions.Step(state, 900)
		local ok, reason = Expeditions.Send(state, "Wood", 2, HOUR)
		check(not ok and string.find(reason, "Unpack") ~= nil, tostring(reason))
		check(Expeditions.Unpack(state, state.Expeditions[1].Id))
		check(Expeditions.Send(state, "Wood", 4, HOUR))
		expect(#state.Expeditions).toBe(3)
	end)

	test("what has no room waits and is never lost", function()
		local state = town({ Limits = { Stone = 50, Gems = 1000 } })
		check(Expeditions.Send(state, "Gems", 12, 8 * HOUR))
		local party = state.Expeditions[1]
		local stone, gems = party.Brings.Stone, party.Brings.Gems
		check(not Expeditions.Unpack(state, party.Id))
		Expeditions.Away(state, 8 * HOUR)
		local ok, text = Expeditions.Unpack(state, party.Id)
		check(ok and text ~= nil)
		expect(state.Goods.Stone).toBe(50)
		expect(state.Goods.Gems).toBe(gems)
		expect(party.Brings.Stone).toBe(stone - 50)
		expect(party.Brings.Gems).toBe(nil)
		check(not Expeditions.Unpack(state, party.Id))
		expect(state.Goods.Stone).toBe(50)
		state.Goods.Stone, state.Limits.Stone = 0, 1e6
		check(Expeditions.Unpack(state, party.Id))
		expect(state.Goods.Stone).toBe(stone - 50)
		expect(#state.Expeditions).toBe(0)
	end)

	test("a store that is over its limit loses nothing", function()
		local state = town({ Limits = { Stone = 50, Gems = 50 }, Goods = { Stone = 80, Gems = 60 } })
		check(Expeditions.Send(state, "Gems", 4, HOUR))
		Expeditions.Step(state, HOUR)
		check(not Expeditions.Unpack(state, state.Expeditions[1].Id))
		expect(state.Goods.Stone).toBe(80)
	end)

	test("those out are taken from the idle first, and never more than live there", function()
		local state = town()
		state.Workers.Settlers.Needed = 18
		check(Expeditions.Send(state, "Wood", 5, HOUR))
		local out = Expeditions.OutByRank(state)
		expect(out.Settlers).toBe(2)
		expect(out.Crafters).toBe(3)
		state.People = { Settlers = 2.6, Crafters = 1, Guildfolk = 0, Courtiers = 0 }
		out = Expeditions.OutByRank(state)
		expect(out.Settlers).toBe(2)
		expect(out.Crafters).toBe(1)
	end)

	test("a place or good that was taken out of the game does not break a save", function()
		local state = town()
		state.Expeditions =
			{ { Id = 5, Place = "Gone", People = 3, Seconds = 900, Left = 10, Brings = { Dust = 4, Wood = 2 } } }
		expect(#Expeditions.Away(state, 60)).toBe(1)
		check(Expeditions.Unpack(state, 5))
		expect(state.Goods.Wood).toBe(2)
		expect(state.Goods.Dust).toBe(nil)
	end)

	test("it can be saved", function()
		local state = town()
		check(Expeditions.Send(state, "Meadow", 5, HOUR))
		assertStorable(state.Expeditions)
	end)
end
