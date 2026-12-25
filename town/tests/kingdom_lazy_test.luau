--!nonstrict
-- CAVERNS: both
-- How a kingdom grows when the player looks in only now and then, or never comes. See kingdom_bot_test.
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

	test("a lazy player gets there too", function()
		local log = play({ minutes = 180, lazy = true, jumpEvery = 200, jump = 0.4 })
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
