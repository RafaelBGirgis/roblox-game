--!nonstrict
-- How a kingdom grows, from birth: an attentive player, a lazy one, and one who never comes. Minutes, not feelings.
return function(h)
	local play = require("./kingdom_bot")(h)
	local test, check = h.test, h.check

	local function report(name, log)
		local r = log.Ranks
		print(
			string.format(
				"  %s: Crafters %.1f, Guildfolk %.1f, Keep %.1f, Courtiers %.1f min; most people %d, buildings %d, lowest mood %.2f, broke %d min, step %.2f ms",
				name,
				r.Crafters or -1,
				r.Guildfolk or -1,
				log.Built.Keep or -1,
				r.Courtiers or -1,
				log.State.MostPeople,
				#log.State.Buildings,
				log.Low,
				log.Poor / 60,
				log.Seconds / log.Steps * 1000
			)
		)
	end

	local function gaps(log, until_)
		local last, longest, count = 0, 0, 0
		for _, news in log.News do
			if news[1] <= until_ * 60 then
				longest = math.max(longest, news[1] - last)
				last = news[1]
				count += 1
			end
		end
		return longest, count
	end

	test("an attentive player", function()
		local log = play({ minutes = 180, jumpEvery = 60, jump = 0.5, show = true, map = true })
		report("attentive", log)
		for _, news in log.News do
			print(string.format("  %5.1f %s", news[1] / 60, news[2]))
		end
		local early, later = gaps(log, 15), gaps(log, 90)
		print(
			string.format(
				"  longest time without news: %d s in the first 15 minutes, %d s in the first 90",
				early,
				later
			)
		)
		check(early <= 120, `nothing new for {early} s early on`)
		check(later <= 420, `nothing new for {later} s`)
		local r = log.Ranks
		check(r.Crafters and r.Crafters >= 8 and r.Crafters <= 15, `Crafters at {r.Crafters}`)
		check(r.Guildfolk and r.Guildfolk >= 35 and r.Guildfolk <= 60, `Guildfolk at {r.Guildfolk}`)
		check(log.Built.Keep and log.Built.Keep >= 70 and log.Built.Keep <= 105, `Keep at {log.Built.Keep}`)
		check(r.Courtiers and r.Courtiers >= 100 and r.Courtiers <= 180, `Courtiers at {r.Courtiers}`)
		check(log.Low > 0.4, `mood fell to {log.Low}`)
	end)

	test("a lazy player gets there too", function()
		local log = play({ minutes = 180, lazy = true, jumpEvery = 200, jump = 0.4, show = true, every = 600 })
		report("lazy", log)
		check(log.Ranks.Crafters and log.Ranks.Crafters <= 40, `Crafters at {log.Ranks.Crafters}`)
		check(log.Ranks.Guildfolk, "no Guildfolk")
		check(log.Low > 0.3, `mood fell to {log.Low}`)
	end)

	test("nobody at home: nothing breaks", function()
		local log = play({ minutes = 60, absent = true })
		report("absent", log)
		check(log.State.MostPeople == 2 and log.Low > 0.2)
	end)
end
