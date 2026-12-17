--!nonstrict
-- The real DataService on simulated live servers that share data stores, with the failures live servers have.
return function(Sim, t)
	local function boot(options)
		local server = Sim.server(options)
		local data = server:start({ "DataService" }).DataService
		Sim.advance(2)
		return server, data, server:require("GameConfig")
	end

	local function coins(data, player)
		local profile = data:GetData(player)
		return profile and profile.Coins
	end

	t.case("coins survive leaving and coming back", function()
		local server, data = boot()
		local ann = server:join(1, "Ann")
		Sim.advance(2)
		data:AddCoins(ann, 100)
		local expected = coins(data, ann)
		server:leave(ann)
		Sim.advance(5)
		local later, laterData = boot()
		local again = later:join(1, "Ann")
		Sim.advance(2)
		t.equal(coins(laterData, again), expected)
	end)

	t.case("hopping straight to another server keeps the newest coins", function()
		local first, firstData = boot()
		local second, secondData = boot()
		local ann = first:join(1, "Ann")
		Sim.advance(2)
		firstData:AddCoins(ann, 500)
		local expected = coins(firstData, ann)
		first:leave(ann)
		local hopped = second:join(1, "Ann")
		Sim.advance(30)
		t.equal(coins(secondData, hopped), expected)
	end)

	t.case("one player is never loaded on two servers at once", function()
		local first, firstData = boot()
		local second, secondData = boot()
		local ann = first:join(1, "Ann")
		Sim.advance(2)
		local twin = second:join(1, "Ann")
		for _ = 1, 60 do
			Sim.advance(1)
			t.check(not (coins(firstData, ann) and coins(secondData, twin)), "both servers hold the same player")
		end
	end)

	t.case("a crashed server only blocks its players until the lock expires", function()
		local first = boot()
		first:join(1, "Ann")
		Sim.advance(2)
		first:crash()
		local second, secondData, config = boot()
		Sim.advance(config.SessionLockSeconds)
		local ann = second:join(1, "Ann")
		Sim.advance(5)
		t.check(coins(secondData, ann) ~= nil, "still locked out")
	end)

	t.case("an autosave still running when a player leaves does not lock them out", function()
		local first, firstData, config = boot()
		local ann = first:join(1, "Ann")
		Sim.advance(2)
		firstData:AddCoins(ann, 10)
		local expected = coins(firstData, ann)
		Sim.advance(config.AutosaveSeconds - 4)
		for _ = 1, 40 do -- leave at some point during the autosave
			Sim.advance(0.05)
		end
		first:leave(ann)
		Sim.advance(3)
		local second, secondData = boot()
		local again = second:join(1, "Ann")
		Sim.advance(3)
		t.equal(coins(secondData, again), expected)
	end)

	t.case("an autosave that arrives late, after the player left, does not take the save hostage", function()
		local first, firstData, config = boot()
		local ann = first:join(1, "Ann")
		Sim.advance(2)
		firstData:AddCoins(ann, 640)
		local expected = coins(firstData, ann)
		local slow = true
		Sim.onStore = function(call)
			if call.Op == "UpdateAsync" and slow then
				slow = false
				return 6 -- stuck in a queue
			end
			return nil
		end
		Sim.advance(config.AutosaveSeconds - 1)
		first:leave(ann)
		Sim.advance(10)
		local second, secondData = boot()
		local again = second:join(1, "Ann")
		Sim.advance(3)
		t.equal(coins(secondData, again), expected)
	end)

	t.case("an outage while the server starts does not leave it running without saves", function()
		local first, firstData = boot()
		local ann = first:join(1, "Ann")
		Sim.advance(2)
		firstData:AddCoins(ann, 5000)
		local expected = coins(firstData, ann)
		first:leave(ann)
		Sim.advance(5)
		Sim.onStore = function()
			return "fail"
		end
		local second, secondData = boot()
		Sim.onStore = nil
		local back = second:join(1, "Ann")
		Sim.advance(5)
		t.equal(coins(secondData, back), expected)
		t.check(secondData.Persistent, "the server plays on without saving")
	end)

	t.case("a shutdown saves a full server even when every first try fails", function()
		local server, data = boot()
		local expected = {}
		for userId = 1, 8 do
			server:join(userId)
		end
		Sim.advance(3)
		for player in data:LoadedPlayers() do
			data:AddCoins(player, player.UserId * 1000)
			expected[player.UserId] = coins(data, player)
		end
		local failed = {}
		Sim.onStore = function(call)
			if call.Key and not failed[call.Key] then
				failed[call.Key] = true
				return "fail"
			end
			return nil
		end
		server:shutdown()
		Sim.onStore = nil
		local later, laterData = boot()
		for userId = 1, 8 do
			local player = later:join(userId)
			Sim.advance(2)
			t.equal(coins(laterData, player), expected[userId], `player {userId}`)
		end
	end)

	t.case("an outage while joining never replaces the save with a fresh one", function()
		local first, firstData = boot()
		local ann = first:join(1, "Ann")
		Sim.advance(2)
		firstData:AddCoins(ann, 5000)
		local expected = coins(firstData, ann)
		first:leave(ann)
		Sim.advance(5)
		local second = boot()
		Sim.onStore = function()
			return "fail"
		end
		local blocked = second:join(1, "Ann")
		Sim.advance(180)
		t.check(blocked.Parent == nil, "the player should be asked to rejoin, not given an empty save")
		Sim.onStore = nil
		local third, thirdData = boot()
		local back = third:join(1, "Ann")
		Sim.advance(3)
		t.equal(coins(thirdData, back), expected)
	end)

	t.case("a save that went through without confirmation is not lost or doubled", function()
		local server, data = boot()
		local ann = server:join(1, "Ann")
		Sim.advance(2)
		data:AddCoins(ann, 100)
		local expected = coins(data, ann)
		local once = true
		Sim.onStore = function(call)
			if call.Op == "UpdateAsync" and once then
				once = false
				return "unconfirmed"
			end
			return nil
		end
		server:leave(ann)
		Sim.advance(20)
		local later, laterData = boot()
		local again = later:join(1, "Ann")
		Sim.advance(3)
		t.equal(coins(laterData, again), expected)
	end)

	t.case("a play-test in Studio never touches live saves", function()
		local live, liveData, config = boot()
		local owner = live:join(1, "Owner")
		Sim.advance(2)
		liveData:AddCoins(owner, 777)
		live:leave(owner)
		Sim.advance(5)
		local before = Sim.saved(config.DataStoreName, "Player_1").Data.Coins
		local studio, studioData = boot({ Studio = true })
		local tester = studio:join(1, "Owner")
		Sim.advance(3)
		studioData:AddCoins(tester, 10 ^ 6)
		studio:leave(tester)
		Sim.advance(5)
		t.equal(Sim.saved(config.DataStoreName, "Player_1").Data.Coins, before, "live coins changed from Studio")
	end)
end
