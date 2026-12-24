--!nonstrict
-- ProfileService on simulated servers, with the failures live servers have.
return function(Sim)
	local STORE = "ScoreGame_Profiles_v1"

	local function coins(server, player)
		local data = server.Services.ProfileService:GetData(player)
		return data and data.Coins
	end
	local function setCoins(server, player, amount)
		server.Services.ProfileService:GetData(player).Coins = amount
	end
	local function storedCoins()
		local record = Sim.stored(STORE, "Player_1")
		return record and record.Data.Coins
	end

	return {
		{
			"progress survives leaving and coming back on another server",
			function()
				local first = Sim.server()
				local ann = first:join(1)
				Sim.advance(2)
				setCoins(first, ann, 50)
				first:leave(ann)
				Sim.advance(2)
				local second = Sim.server()
				local again = second:join(1)
				Sim.advance(2)
				assert(coins(second, again) == 50)
			end,
		},
		{
			"rejoining the same server while the last save is failing waits for it",
			function()
				local server = Sim.server()
				local ann = server:join(1)
				Sim.advance(2)
				setCoins(server, ann, 50)
				Sim.outage = true
				server:leave(ann)
				Sim.advance(10)
				local again = server:join(1)
				Sim.advance(5)
				assert(coins(server, again) == nil, "loaded before the save was stored")
				Sim.outage = false
				Sim.advance(40)
				assert(coins(server, again) == 50)
			end,
		},
		{
			"the final save keeps trying through a two-minute outage",
			function()
				local server = Sim.server()
				local ann = server:join(1)
				Sim.advance(2)
				setCoins(server, ann, 50)
				Sim.outage = true
				server:leave(ann)
				Sim.advance(120)
				Sim.outage = false
				Sim.advance(31)
				assert(storedCoins() == 50)
				assert(Sim.stored(STORE, "Player_1").Lock == nil, "lock still held")
			end,
		},
		{
			"two servers never have the same player's save open",
			function()
				local first, second = Sim.server(), Sim.server()
				local ann = first:join(1)
				Sim.advance(2)
				local twin = second:join(1)
				for _ = 1, 300 do
					Sim.advance(1)
					assert(not (coins(first, ann) and coins(second, twin)))
				end
				assert(coins(first, ann) and #second.Kicked == 1)
			end,
		},
		{
			"after a crash the save opens elsewhere once the lock runs out",
			function()
				local first = Sim.server()
				first:join(1)
				Sim.advance(2)
				first:crash()
				local second = Sim.server()
				Sim.advance(second.Config.SessionLockSeconds)
				local ann = second:join(1)
				Sim.advance(2)
				assert(coins(second, ann) == nil, "taken before the old server had a chance to save")
				Sim.advance(40)
				assert(coins(second, ann) == 0)
			end,
		},
		{
			"a late save never replaces what another server stored since",
			function()
				local first = Sim.server()
				local ann = first:join(1)
				Sim.advance(2)
				setCoins(first, ann, 10)
				Sim.outage = true
				first:leave(ann)
				Sim.advance(200) -- the old lock runs out
				local record = Sim.stored(STORE, "Player_1")
				record.Data.Coins = 99
				record.Lock = nil
				record.ReleasedBy = "another server"
				Sim.seed(STORE, "Player_1", record)
				Sim.outage = false
				Sim.advance(60)
				assert(storedCoins() == 99)
			end,
		},
		{
			"moving to another server during a long outage keeps the progress",
			function()
				for recovery = 200, 230, 3 do
					Sim.reset()
					local first, second = Sim.server(), Sim.server()
					local ann = first:join(1)
					Sim.advance(2)
					setCoins(first, ann, 50)
					Sim.outage = true
					Sim.advance(recovery - 20)
					first:leave(ann)
					local again = second:join(1)
					Sim.advance(20)
					Sim.outage = false
					Sim.advance(39)
					assert(coins(second, again) == 50, `rolled back when stores recover after {recovery} s`)
				end
			end,
		},
		{
			"after another server took over, the player can still come back to this one",
			function()
				local server = Sim.server()
				local ann = server:join(1)
				Sim.advance(2)
				local record = Sim.stored(STORE, "Player_1")
				record.Lock = { Token = "another server", Time = Sim.unixTime() }
				Sim.seed(STORE, "Player_1", record)
				server:spawn(function()
					assert(server.Services.ProfileService:Save(ann) == false)
				end)
				Sim.advance(2)
				server:leave(ann)
				record.Lock = nil
				Sim.seed(STORE, "Player_1", record)
				local again = server:join(1)
				Sim.advance(5)
				assert(coins(server, again) == 0)
			end,
		},
		{
			"a final save that was stored but reported as failed settles cleanly",
			function()
				local server = Sim.server()
				local ann = server:join(1)
				Sim.advance(2)
				setCoins(server, ann, 50)
				Sim.loseReplies = true
				server:leave(ann)
				Sim.advance(1)
				Sim.loseReplies = false
				Sim.advance(10)
				local again = server:join(1)
				Sim.advance(4)
				assert(coins(server, again) == 50)
			end,
		},
		{
			"an outage at startup never hands out an empty save",
			function()
				Sim.seed(STORE, "Player_1", { Data = { Coins = 77 } })
				Sim.outage = true
				local server = Sim.server()
				local ann = server:join(1)
				Sim.advance(20)
				assert(coins(server, ann) == nil)
				Sim.outage = false
				Sim.advance(5)
				assert(coins(server, ann) == 77)
			end,
		},
		{
			"a long outage asks the player to rejoin and leaves the save alone",
			function()
				Sim.seed(STORE, "Player_1", { Data = { Coins = 77 } })
				local server = Sim.server()
				Sim.outage = true
				server:join(1)
				Sim.advance(70)
				assert(#server.Kicked == 1 and storedCoins() == 77)
			end,
		},
		{
			"leaving while the save loads changes nothing and frees the lock",
			function()
				Sim.seed(STORE, "Player_1", { Data = { Coins = 77 } })
				local server = Sim.server()
				Sim.latency = 2
				local ann = server:join(1)
				Sim.advance(1)
				server:leave(ann)
				Sim.advance(10)
				local record = Sim.stored(STORE, "Player_1")
				assert(record.Data.Coins == 77 and record.Lock == nil)
			end,
		},
		{
			"shutting down saves everyone, even with a short outage",
			function()
				local server = Sim.server()
				local ann = server:join(1)
				Sim.advance(2)
				setCoins(server, ann, 50)
				Sim.outageSeconds(10)
				server:shutdown()
				assert(storedCoins() == 50)
			end,
		},
		{
			"a save asked for during a failing one is answered, not left hanging",
			function()
				local server = Sim.server()
				local ann = server:join(1)
				Sim.advance(2)
				Sim.outage = true
				local answers = {}
				for index = 1, 2 do
					server:spawn(function()
						answers[index] = server.Services.ProfileService:Save(ann)
					end)
					Sim.advance(3)
				end
				Sim.advance(40)
				assert(answers[1] == false and answers[2] == false)
			end,
		},
		{
			"older saves gain new fields and keep the player's own tables",
			function()
				Sim.seed(STORE, "Player_1", { Data = { Coins = 5, Daily = { LastDay = 3 }, PurchaseIds = { "a" } } })
				local server = Sim.server()
				local ann = server:join(1)
				Sim.advance(2)
				local data = server.Services.ProfileService:GetData(ann)
				assert(data.Coins == 5 and data.Runs == 0 and data.Daily.Days == 1)
				assert(#data.PurchaseIds == 1)
			end,
		},
		{
			"Studio play-tests use their own store",
			function()
				local server = Sim.server({ Studio = true })
				local ann = server:join(1)
				Sim.advance(2)
				server:leave(ann)
				Sim.advance(2)
				assert(Sim.stored(STORE, "Player_1") == nil)
				assert(Sim.stored(STORE .. "_Studio", "Player_1") ~= nil)
			end,
		},
	}
end
