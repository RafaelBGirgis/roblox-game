--!nonstrict
-- PurchaseService: every purchase is granted once and only confirmed when it is stored.
return function(Sim)
	local STORE = "ScoreGame_Profiles_v1"
	local PRODUCT = 5

	local function shop()
		local server = Sim.server()
		server.Services.PurchaseService:Register(PRODUCT, function(_player, data)
			data.Coins += 100
		end)
		return server
	end
	local function storedCoins()
		return Sim.stored(STORE, "Player_1").Data.Coins
	end

	return {
		{
			"a purchase is granted, stored and confirmed",
			function()
				local server = shop()
				server:join(1)
				Sim.advance(2)
				local answer = server:receipt(1, PRODUCT, "p1")
				Sim.advance(1)
				assert(answer.Decision == "Granted" and storedCoins() == 100)
			end,
		},
		{
			"a receipt that arrives before the save has loaded waits for it",
			function()
				local server = shop()
				Sim.latency = 3
				server:join(1)
				local answer = server:receipt(1, PRODUCT, "p1")
				Sim.advance(15)
				assert(answer.Decision == "Granted" and storedCoins() == 100)
			end,
		},
		{
			"the same receipt twice grants once",
			function()
				local server = shop()
				server:join(1)
				Sim.advance(2)
				local first, second = server:receipt(1, PRODUCT, "p1"), server:receipt(1, PRODUCT, "p1")
				Sim.advance(2)
				assert(first.Decision == "Granted" and second.Decision == "Granted" and storedCoins() == 100)
			end,
		},
		{
			"nothing is confirmed during an outage, and it is granted once afterwards",
			function()
				local server = shop()
				server:join(1)
				Sim.advance(2)
				Sim.outage = true
				local answer = server:receipt(1, PRODUCT, "p1")
				Sim.advance(40)
				assert(answer.Decision == "NotYet")
				Sim.outage = false
				local retry = server:receipt(1, PRODUCT, "p1")
				Sim.advance(2)
				assert(retry.Decision == "Granted" and storedCoins() == 100)
			end,
		},
		{
			"leaving while the purchase is being saved only confirms what is stored",
			function()
				local server = shop()
				local ann = server:join(1)
				Sim.advance(2)
				Sim.outage = true
				local answer = server:receipt(1, PRODUCT, "p1")
				Sim.advance(1)
				server:leave(ann)
				Sim.advance(20)
				assert(answer.Decision == nil, "answered before anything was stored")
				Sim.outage = false
				Sim.advance(31)
				assert(answer.Decision == "Granted" and storedCoins() == 100)
			end,
		},
		{
			"a grant that fails or waits halfway leaves nothing behind",
			function()
				local server = shop()
				local purchases = server.Services.PurchaseService
				purchases:Register(6, function(_player, data)
					data.Coins += 100
					error("broken grant")
				end)
				purchases:Register(7, function(player, data)
					data.Coins += 100
					server.Services.ProfileService:Save(player)
				end)
				local ann = server:join(1)
				Sim.advance(2)
				for _, productId in { 6, 7, 6, 7 } do
					local answer = server:receipt(1, productId, `p{productId}`)
					Sim.advance(2)
					assert(answer.Decision == "NotYet")
				end
				assert(server.Services.ProfileService:GetData(ann).Coins == 0)
			end,
		},
		{
			"an unknown product and a failing grant are never confirmed",
			function()
				local server = shop()
				server.Services.PurchaseService:Register(6, function()
					error("broken grant")
				end)
				server:join(1)
				Sim.advance(2)
				local unknown, broken = server:receipt(1, 999, "p1"), server:receipt(1, 6, "p2")
				Sim.advance(2)
				assert(unknown.Decision == "NotYet" and broken.Decision == "NotYet")
			end,
		},
	}
end
