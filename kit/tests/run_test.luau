--!nonstrict
-- Runs, scores, boards, daily streaks and analytics together.
return function(Sim)
	local DAY = 86400
	local RULES = { MinScore = 1, MaxScore = 1000, MaxPointsPerSecond = 10, StartAllowance = 20, MinSeconds = 5 }

	local function open(options)
		local server = Sim.server(options)
		local ann = server:join(1)
		Sim.advance(2)
		return server, ann, server.Services
	end
	local function play(services, player, points)
		assert(services.RoundService:Begin(player))
		services.RoundService:AddPoints(player, points)
		Sim.advance(10)
		return services.RoundService:Finish(player)
	end
	local function steps(server)
		local names = {}
		for _, step in server.Funnel do
			table.insert(names, `{step.Number} {step.Name}`)
		end
		return table.concat(names, ", ")
	end

	return {
		{
			"only a better score replaces the best",
			function()
				local _, ann, services = open()
				local first, worse, better = play(services, ann, 30), play(services, ann, 20), play(services, ann, 40)
				assert(first.IsNewBest and first.PreviousBest == nil)
				assert(not worse.IsNewBest and worse.Best == 30)
				assert(better.IsNewBest and better.PreviousBest == 30 and better.RunNumber == 3)
			end,
		},
		{
			"lower can be better",
			function()
				local server, ann, services = open({ Config = { LowerIsBetter = true } })
				play(services, ann, 30)
				assert(play(services, ann, 20).IsNewBest and not play(services, ann, 25).IsNewBest)
				local bob = server:join(2)
				Sim.advance(2)
				play(services, bob, 10)
				Sim.advance(70)
				local top = services.BoardService:Top("Best")
				assert(top[1].Score == 10 and top[2].Score == 20)
			end,
		},
		{
			"a client's score is refused until limits are set, then checked against them",
			function()
				local server, ann, services = open()
				services.RoundService:Begin(ann)
				Sim.advance(10)
				assert(services.RoundService:FinishClaimed(ann, 50) == nil, "accepted without limits")
				server:leave(ann)
				Sim.advance(5)

				local _, bob, checked = open({ Config = { RunRules = RULES } })
				local function claim(score, seconds)
					checked.RoundService:Begin(bob)
					Sim.advance(seconds)
					return checked.RoundService:FinishClaimed(bob, score)
				end
				assert(claim(100, 10).Score == 100)
				for _, bad in { -1, 1.5, 0 / 0, math.huge, "100", 1001, {} } do
					assert(claim(bad, 200) == nil, tostring(bad))
				end
				assert(claim(nil, 200) == nil, "no score at all")
				assert(claim(0, 200) == nil, "below the minimum")
				assert(claim(10, 2) == nil, "too quick")
				assert(claim(200, 10) == nil, "too fast")
			end,
		},
		{
			"a run can't be finished twice, without starting, or after the time limit",
			function()
				local server, ann, services = open()
				assert(services.RoundService:Finish(ann) == nil)
				play(services, ann, 5)
				assert(services.RoundService:Finish(ann) == nil)
				services.RoundService:Begin(ann)
				Sim.advance(server.Config.MaxRunSeconds + 1)
				assert(services.RoundService:Finish(ann) == nil)
			end,
		},
		{
			"boards keep the best score, and the daily one starts over",
			function()
				local server, ann, services = open()
				play(services, ann, 30)
				Sim.advance(70)
				play(services, ann, 20)
				Sim.advance(70)
				assert(services.BoardService:Top("Best")[1].Score == 30)
				assert(services.BoardService:Top("Today")[1].Score == 30)
				server:leave(ann)
				Sim.advance(5)
				server:crash() -- so the simulation doesn't refresh boards for a whole day
				Sim.advance(DAY)
				local _, again, tomorrow = open()
				assert(#tomorrow.BoardService:Top("Today") == 0)
				play(tomorrow, again, 7)
				Sim.advance(70)
				assert(tomorrow.BoardService:Top("Today")[1].Score == 7)
				assert(tomorrow.BoardService:Top("Best")[1].Score == 30)
			end,
		},
		{
			"scores made during an outage or just before shutdown still reach the board",
			function()
				local server, ann, services = open()
				Sim.outage = true
				play(services, ann, 30)
				Sim.advance(130)
				Sim.outage = false
				server:shutdown()
				assert(Sim.stored("ScoreGame_Best_v1", "1") == 30)
			end,
		},
		{
			"a best score lost on its way to the board is put back on the next visit",
			function()
				local server, ann, services = open()
				play(services, ann, 30)
				server:leave(ann)
				Sim.advance(1)
				server:crash()
				assert(Sim.stored("ScoreGame_Best_v1", "1") == nil)
				open()
				Sim.advance(70)
				assert(Sim.stored("ScoreGame_Best_v1", "1") == 30)
			end,
		},
		{
			"scores of a full server are stored while it shuts down, after a short outage",
			function()
				local server = Sim.server()
				local players = {}
				for userId = 1, 20 do
					players[userId] = server:join(userId)
				end
				Sim.advance(2)
				for userId, player in players do
					play(server.Services, player, userId)
				end
				Sim.latency = 0.5
				Sim.outageSeconds(3)
				server:shutdown()
				for userId = 1, 20 do
					assert(Sim.stored("ScoreGame_Best_v1", tostring(userId)) == userId)
				end
			end,
		},
		{
			"points must be whole numbers and a total never drops below zero",
			function()
				local _, ann, services = open()
				services.RoundService:Begin(ann)
				for _, bad in { 0.5, 0 / 0, math.huge } do
					assert(not pcall(services.RoundService.AddPoints, services.RoundService, ann, bad))
				end
				assert(services.RoundService:AddPoints(ann, -5) == 0)
			end,
		},
		{
			"without saving, boards rank this server's scores",
			function()
				local server, ann, services = open({ Unpublished = true })
				local bob = server:join(2)
				Sim.advance(1)
				play(services, ann, 30)
				play(services, bob, 40)
				Sim.advance(70)
				local top = services.BoardService:Top("Best")
				assert(top[1].UserId == 2 and top[2].UserId == 1)
			end,
		},
		{
			"streaks count days in a row and restart after a gap",
			function()
				local function visit()
					local server, ann, services = open()
					local daily = table.clone(services.ProfileService:GetData(ann).Daily)
					server:leave(ann)
					Sim.advance(5)
					server:crash()
					return daily
				end
				assert(visit().Streak == 1 and visit().Days == 1)
				Sim.advance(DAY)
				assert(visit().Streak == 2)
				Sim.advance(3 * DAY)
				local after = visit()
				assert(after.Streak == 1 and after.Days == 3)
			end,
		},
		{
			"playing past midnight counts the new day",
			function()
				local _, ann, services = open()
				local data = services.ProfileService:GetData(ann)
				play(services, ann, 1)
				assert(data.Daily.Days == 1)
				Sim.advance(DAY)
				play(services, ann, 1)
				assert(data.Daily.Days == 2 and data.Daily.Streak == 2)
			end,
		},
		{
			"the funnel logs each step once, in order, across visits",
			function()
				local server, ann, services = open()
				play(services, ann, 1)
				play(services, ann, 1)
				assert(
					steps(server) == "1 Joined, 2 First Run Started, 3 First Run Finished, 4 Second Run Started",
					steps(server)
				)
				assert(#server.Events == 4 and server.Events[1].Fields.CustomField01 == "Run 1")
				server:leave(ann)
				Sim.advance(5)
				server:crash()
				Sim.advance(DAY)
				local later = open()
				assert(steps(later) == "" and later.Events[1].Name == "SecondDay")
			end,
		},
		{
			"weeks start on Monday, in UTC",
			function()
				local Period = Sim.shared("Period")
				local monday = 1767571200 -- Monday 5 January 2026, 00:00 UTC
				assert(Period.Week(monday - 1) + 1 == Period.Week(monday))
				assert(Period.Week(monday) == Period.Week(monday + 7 * DAY - 1))
			end,
		},
	}
end
