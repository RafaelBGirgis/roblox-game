--!nonstrict
return function(h)
	local play = require("./kingdom_bot")(h)
	h.test("show", function()
		local log = play({ minutes = 150, show = true, map = true, jumpEvery = 60, jump = 0.5 })
		for _, n in log.News do
			print(string.format("  %5.1f %s", n[1] / 60, n[2]))
		end
		print(log.Seconds / log.Steps * 1000, log.Worst * 1000)
	end)
end
