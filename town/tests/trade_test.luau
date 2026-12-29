--!nonstrict
-- Caravans to the little kingdoms (TRADE.md): the roads there, prices, one trip, friends, time away, saves and what it earns.
return function(h)
	local test, check, expect = h.test, h.check, h.expect
	local City = h.load("Config/CityConfig")
	local Goods = h.load("Config/GoodsConfig")
	local KingdomSim = h.load("Sim/KingdomSim")
	local Land = h.load("World/Land")
	local RealmConfig = h.load("Config/RealmConfig")
	local Save = h.load("Sim/Kingdom/Save")
	local Trade = h.load("Sim/Trade")
	local TradeConfig = h.load("Config/TradeConfig")
	local TradeRoute = h.load("World/TradeRoute")
	local assertStorable = require("./server_sim").assertStorable

	local function town(people)
		local state = KingdomSim.new(1, "Test")
		state.MostPeople = people or 60
		table.insert(state.Buildings, {
			Id = 900,
			Kind = "Market",
			Grid = "LeftShoulder",
			Plot = 1,
			Turn = 0,
			Level = 1,
			Health = 1,
			Progress = 1,
			Work = 1,
		})
		state.NextId = 1000
		for good in Goods do
			state.Limits[good] = 100
			state.Goods[good] = 60
		end
		return state
	end
	local function send(state, realm, good, back, again)
		return Trade.Send(state, realm, good, back or "Coins", again == true, 0, 0)
	end

	test("every kingdom has a market with real goods, and gives nothing it wants", function()
		local wanted = {}
		for id, realm in RealmConfig.Realms do
			local market = TradeConfig.Markets[id]
			check(market ~= nil, `{id} has no market`)
			for _, good in market.Wants do
				check(Goods[good] and TradeConfig.Worth[good], `{id} wants {good}`)
				check(not table.find(market.Offers, good), `{id} buys and sells {good}`)
				wanted[good] = true
			end
			for _, good in market.Offers do
				check(Goods[good] and TradeConfig.Worth[good], `{id} offers {good}`)
			end
			expect(Land.RegionAt(realm.X, realm.Z)).toBe(realm.Region)
			check(Land.WaterAt(realm.Gate[1], realm.Gate[2]) == nil, `{id}'s gate is under water`)
		end
		for id in TradeConfig.Markets do
			check(RealmConfig.Realms[id] ~= nil, `a market without a kingdom: {id}`)
		end
		check(City[TradeConfig.From] ~= nil, "no such building")
	end)

	test("roads lead from every gate to the golem in one piece, without long wading", function()
		for id, realm in RealmConfig.Realms do
			local route = TradeRoute.Find(id, 0, 0)
			local direct = math.sqrt(realm.Gate[1] ^ 2 + realm.Gate[2] ^ 2)
			check(route.Length >= direct - 1 and route.Length < direct * 2.2, `{id}: {route.Length} for {direct}`)
			expect(route.Points[1][1]).toBe(realm.Gate[1])
			expect(route.Points[#route.Points][1]).toBe(0)
			local wet, x0, z0 = 0, realm.Gate[1], realm.Gate[2]
			for studs = 0, route.Length, 4 do
				local x, z, dx, dz = TradeRoute.At(route, studs)
				check(math.sqrt((x - x0) ^ 2 + (z - z0) ^ 2) < 4.5, `{id} jumps at {studs}`)
				check(math.abs(dx * dx + dz * dz - 1) < 0.01, "no direction")
				local _, afloat = Land.TravelAt(x, z)
				if afloat then
					wet += 4
				end
				x0, z0 = x, z
			end
			print(`    {id}: {math.round(route.Length)} studs, {wet} of them wet, {TradeRoute.Seconds(route.Length)} s`)
			-- Some roads run into water without a bridge; there a raft carries the wagons
			check(wet < route.Length * 0.2, `{id}: {wet} studs in water`)
		end
	end)

	test("one trip: goods leave, coins come when the wagons are home, never before", function()
		local state = town()
		local coins = state.Coins
		local offer = Trade.Offer(state, "Harrowmead", "Wood", 0, 0)
		expect(offer.Amount).toBe(30)
		check(send(state, "Harrowmead", "Wood"))
		expect(state.Goods.Wood).toBe(30)
		expect(#Trade.Step(state, offer.Seconds - 1)).toBe(0)
		expect(state.Coins).toBe(coins)
		local events = Trade.Step(state, 2)
		expect(events[1].Kind).toBe("CaravanBack")
		expect(state.Coins).toBe(coins + offer.Pay)
		expect(#state.Trade.Caravans).toBe(0)
		expect(state.Totals.Caravans).toBe(1)
	end)

	test("goods come home instead of coins, and what has no room is paid for", function()
		local state = town()
		state.Goods.Grain = 98
		check(send(state, "Harrowmead", "Wood", "Grain"))
		local pay = state.Trade.Caravans[1].Pay
		local coins = state.Coins
		Trade.Step(state, 1000)
		expect(state.Goods.Grain).toBe(100)
		check(math.abs(state.Coins - coins - (pay - 2)) <= 1, "the rest was not paid")
	end)

	test("nobody sets out without a market, goods, a met kingdom, an open road or a free caravan", function()
		local function refused(state, word, ...)
			local before = state.Goods.Wood
			local ok, reason = Trade.Send(state, ...)
			check(ok == false and string.find(reason, word, 1, true) ~= nil, `"{reason}" without "{word}"`)
			expect(state.Goods.Wood).toBe(before)
		end
		refused(town(10), "opens when", "Harrowmead", "Wood", "Coins", false, 0, 0)
		local bare = town()
		bare.Buildings = {}
		refused(bare, "first", "Harrowmead", "Wood", "Coins", false, 0, 0)
		refused(town(), "don't buy", "Harrowmead", "Ale", "Coins", false, 0, 0)
		refused(town(), "don't sell", "Harrowmead", "Wood", "Gems", false, 0, 0)
		refused(town(), "don't know you", "Sallowmere", "Wood", "Coins", false, 0, 0)
		refused(town(), "opens when", "Saltmere", "Tools", "Coins", false, 0, 0)
		refused(town(), "Nobody knows", "Atlantis", "Wood", "Coins", false, 0, 0)
		local poor = town()
		poor.Goods.Wood = 3
		refused(poor, "Too little", "Harrowmead", "Wood", "Coins", false, 0, 0)
		local busy = town()
		check(send(busy, "Harrowmead", "Wood"))
		refused(busy, "on the road", "Harrowmead", "Stone", "Coins", false, 0, 0)
		local met = town()
		expect(Trade.Meet(met, "Sallowmere")[1].Kind).toBe("RealmMet")
		expect(#Trade.Meet(met, "Sallowmere")).toBe(0)
		check(send(met, "Sallowmere", "Wood"))
	end)

	test("full markets pay less, far ones more, friends more", function()
		local state = town(400)
		local near, far = 300, 3000
		check(Trade.Price(state, "Harrowmead", "Stone", far) > Trade.Price(state, "Harrowmead", "Stone", near) * 1.5)
		local price = Trade.Price(state, "Harrowmead", "Stone", near)
		check(send(state, "Harrowmead", "Stone"))
		check(Trade.Price(state, "Harrowmead", "Stone", near) < price, "a full market pays the same")
		Trade.Step(state, TradeConfig.Full.Seconds * 1.01)
		expect(state.Trade.Realms.Harrowmead.Fill).toBe(0)
		state.Trade.Realms.Harrowmead.Trips = 2
		local before = Trade.Price(state, "Harrowmead", "Stone", near)
		state.Goods.Stone = 60
		check(send(state, "Harrowmead", "Stone"))
		local events = Trade.Step(state, 1000)
		expect(events[2].Kind).toBe("RealmFriend")
		state.Trade.Realms.Harrowmead.Fill = 0
		check(Trade.Price(state, "Harrowmead", "Stone", near) > before, "friends pay the same")
	end)

	test("a caravan goes again only while enough stays at home, and can be told to stop", function()
		local state = town()
		state.Goods.Wood = 60
		check(send(state, "Harrowmead", "Wood", "Coins", true))
		Trade.Step(state, 1000)
		expect(state.Trade.Caravans[1].Waits).toBe(true)
		expect(state.Goods.Wood).toBe(30)
		state.Goods.Wood = 56
		Trade.Step(state, 1)
		expect(state.Goods.Wood).toBe(26)
		check(state.Trade.Caravans[1].Left > 0, "did not go again")
		local id = state.Trade.Caravans[1].Id
		check(Trade.SetAgain(state, id, false))
		Trade.Step(state, 1000)
		expect(#state.Trade.Caravans).toBe(0)
		check(not Trade.SetAgain(state, id, false))
	end)

	test("a save keeps caravans and friends, and bad ones do no harm", function()
		local state = town()
		Trade.Meet(state, "Sallowmere")
		check(send(state, "Sallowmere", "Wood", "Clay", true))
		Trade.Step(state, 100)
		local data = Save.Export(state)
		assertStorable(data)
		local back = KingdomSim.Import(data, 1, "Test")
		local old, new = state.Trade.Caravans[1], back.Trade.Caravans[1]
		for _, key in { "Realm", "Good", "Amount", "Back", "Pay", "Left", "Way", "Again" } do
			expect(new[key]).toBe(old[key])
		end
		check(Trade.IsMet(back, "Sallowmere"), "forgot who knows us")
		data.State.Trade.Caravans[1].Realm = "Gone"
		local coins = data.State.Coins
		local paid = KingdomSim.Import(data, 1, "Test")
		expect(#paid.Trade.Caravans).toBe(0)
		check(paid.Coins >= coins + old.Pay, "the load is lost")
		data.State.Trade = { Caravans = { { Realm = "Harrowmead", Good = "Wood", Back = 5 }, 7 }, Realms = "x" }
		check(KingdomSim.Import(data, 1, "Test") ~= nil)
		data.State.Trade = nil
		expect(#KingdomSim.Import(data, 1, "Test").Trade.Caravans).toBe(0)
	end)

	test("while the player is away caravans earn about what the homes' coins do, not more", function()
		local state = town(400)
		for _, good in { "Wood", "Stone", "Planks" } do
			check(send(state, "Harrowmead", good, "Coins", true))
		end
		local before = state.Coins
		local events = Trade.Away(state, 8 * 3600, { Wood = true, Stone = true })
		local last = events[#events]
		expect(last.Kind).toBe("CaravansAway")
		check(last.Amount > 50 and last.Amount < 1500, `{last.Amount} coins`)
		print(`    three caravans of a town of 400, a night away: {state.Coins - before} coins`)
	end)

	test("an hour of trade with the nearest kingdom earns a side income", function()
		for _, people in { 60, 130, 260, 500 } do
			local state = town(people)
			local before = state.Coins
			for _ = 1, 3600 do
				state.Clock += 1
				for _, good in { "Wood", "Stone", "Planks" } do
					state.Goods[good] = 60
					send(state, "Harrowmead", good)
				end
				Trade.Step(state, 1)
			end
			print(`    {people} people: {math.round((state.Coins - before) / 60 * 10) / 10} coins a minute at most`)
			check(state.Coins - before < people * 60, "too much")
		end
	end)
end
