--!nonstrict
-- How a town grows over the first hour for a sensible, a careless and an absent giant.
return function(h)
	local TownConfig = h.load("Config/TownConfig")
	local expect, test = h.expect, h.test
	local play = require("./bot")(h)

	test("a sensible player", function()
		local log = play({ minutes = 45, show = true, jumpEvery = 45, jump = 0.5, curious = 150 })
		h.check(log.Requests[1] < 30, `first request took {log.Requests[1]} s`)
		local right, back, head = log.Unlocks.RightShoulder, log.Unlocks.Back, log.Unlocks.Head
		h.check(log.FirstRoom and log.FirstRoom <= 1.5, `first home inside at {log.FirstRoom}`)
		h.check(log.Dug >= 40 and log.Secrets >= 5, `dug {log.Dug} cells, {log.Secrets} secrets`)
		h.check(right and right >= 3 and right <= 6, `Right Shoulder at {right}`)
		h.check(back and back > right and back < head, `Back at {back}`)
		h.check(head and head >= 15 and head <= 22, `Head at {head}`)
		-- Something new all the time; a little further apart once every district is open.
		local last, longest = 0, 0
		for _, news in log.News do
			local gap = news[1] - last
			h.check(gap <= (if last < head * 60 then 200 else 300), `nothing new for {gap} s before {news[2]}`)
			longest = math.max(longest, gap)
			last = news[1]
		end
		print(string.format("  longest time without anything new: %d s, last news at %.1f min", longest, last / 60))
		h.check(last > 40 * 60, `nothing new after {last / 60} min`)
		h.check(#log.Requests >= 15, `only {#log.Requests} requests`)
	end)

	test("other habits: always something new within about five minutes", function()
		for _, habit in { { 60, 100 }, { 40, 300 }, { 100, 170 } } do
			local log = play({ minutes = 45, jumpEvery = habit[1], jump = 0.5, curious = habit[2] })
			local last = 0
			for _, news in log.News do
				h.check(news[1] - last <= 300, `{habit[1]}/{habit[2]}: nothing new for {news[1] - last} s`)
				last = news[1]
			end
			h.check(last > 40 * 60, `{habit[1]}/{habit[2]}: nothing new after {last / 60} min`)
			h.check(log.FirstRoom < 2, `first home inside at {log.FirstRoom}`)
		end
	end)

	test("outside and inside need each other", function()
		-- Each kind of town grows for 30 minutes; the next 15 are measured. Several habits, because one alone is luck.
		local HABITS = { { 45, 150 }, { 60, 100 }, { 40, 300 }, { 100, 170 } }
		local results = {}
		for _, only in { "Outside", "Inside", "Both" } do
			local sum = { People = 0, Effort = 0 }
			for _, habit in HABITS do
				local options = { jumpEvery = habit[1], jump = 0.5, curious = habit[2] }
				options.only = if only == "Both" then nil else only
				options.minutes = 30
				options.state = play(options).State
				options.minutes = 45
				local log = play(options)
				local people = math.floor(log.State.Population)
				sum.People += people / #HABITS
				sum.Effort += log.Fetching / people / #HABITS
				h.check(log.Short < 60, `{only}: {log.Short} seconds without food or water`)
			end
			results[only] = sum
			print(
				string.format(
					"  %-8s %3d people after 45 min; %.1f s of fetching food and water for each in the last 15",
					only,
					sum.People,
					sum.Effort
				)
			)
		end
		local both = results.Both
		-- Outside alone the giant runs more for food and water; inside alone there is no work, but little of anything
		h.check(both.People >= results.Outside.People * 1.2, "the outside is enough for many people")
		h.check(both.Effort <= results.Outside.Effort * 0.8, "the outside is enough to feed them")
		h.check(both.People >= results.Inside.People * 2, "the inside is enough for many people")
	end)

	test("a player who follows requests but never repairs or jumps", function()
		local log = play({ minutes = 30, lazy = true })
		expect(log.Unlocks.Head ~= nil).toBe(true)
	end)

	test("a careless player suffers, then recovers after calming down", function()
		local log = play({ minutes = 15, show = true, jumpEvery = 4, jump = 0.7 })
		h.check(log.Broken > 10, `only {log.Broken} broken`)
		h.check(#log.Requests >= 4, `only {#log.Requests} requests`)
		h.check(not log.Unlocks.Head, "jumping all day should not reach the Head so soon")
		local before = log.State.Population
		local calm = play({ minutes = 25, state = log.State })
		h.check(calm.State.Population > before + 10, `{before} then {calm.State.Population}`)
	end)

	test("a player who never does anything keeps the first people", function()
		local log = play({ minutes = 30, absent = true })
		expect(log.State.Population).toBe(TownConfig.MinPopulation)
	end)

	test("a grown town survives half an hour of standing still", function()
		local log = play({ minutes = 15 })
		local people, buildings = log.State.Population, #log.State.Buildings
		local after = play({ minutes = 45, state = log.State, absent = true })
		h.check(after.State.Population >= people / 2, `{people} then {after.State.Population}`)
		expect(#after.State.Buildings).toBe(buildings)
		for _, building in after.State.Buildings do
			expect(building.Health).toBe(1)
		end
	end)
end
