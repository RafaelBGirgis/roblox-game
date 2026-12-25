--!nonstrict
-- Moments: the rules of Shared/MomentRules against Config/MomentConfig: one moment at a time, in order, round and
-- round, the same answer for the same seconds; and what OVERWORLD.md ("Moments") asks of the config.
return function(h)
	local check = h.check
	local Rules = h.load("MomentRules")
	local Config = h.load("Config/MomentConfig")
	local Regions = h.load("Config/RegionConfig").Regions
	local Deeds = h.load("Config/DeedConfig")

	local every, long, first, many = Config.Every, Config.Long, Config.First, #Config.Moments

	h.test("config: a moment for every region, each once", function()
		local seen = {}
		for index, moment in Config.Moments do
			check(Regions[moment.Region] ~= nil, `moment {index} is in an unknown region {moment.Region}`)
			check(not seen[moment.Region], `{moment.Region} has two moments`)
			seen[moment.Region] = true
			check(type(moment.Name) == "string" and #moment.Name > 0 and #moment.Name <= 24, `{index}: Name`)
			check(type(moment.Text) == "string" and #moment.Text > 0 and #moment.Text <= 70, `{index}: Text`)
		end
		for region in Regions do
			check(seen[region], `{region} has no moment`)
		end
		check(long > 0 and long < every, "Long is shorter than Every")
		check(first >= 0 and Config.Reward >= 1, "First and Reward")
	end)

	h.test("nothing is on before the first", function()
		for _, seconds in { 0, 1, first / 2, first - 0.01 } do
			local now = Rules.At(seconds)
			check(now.Moment == nil and now.Index == nil and now.Share == 0, `on at {seconds}`)
			check(now.NextIndex == 1 and now.Next == Config.Moments[1], "the first comes first")
			check(math.abs(now.NextIn - (first - seconds)) < 1e-6, `NextIn at {seconds}: {now.NextIn}`)
		end
	end)

	h.test("each in turn, round and round", function()
		for round = 0, many * 2 + 1 do
			local begun = first + round * every
			local index = round % many + 1
			local start = Rules.At(begun)
			check(start.Index == index and start.Moment == Config.Moments[index], `round {round} begins {start.Index}`)
			check(start.Share == 0, "share 0 at the beginning")
			check(math.abs(start.Left - long) < 1e-6, "all of it left")
			local half = Rules.At(begun + long / 2)
			check(half.Index == index and math.abs(half.Share - 0.5) < 1e-6, `half: {half.Share}`)
			local last = Rules.At(begun + long - 0.01)
			check(last.Index == index and last.Share > 0.99 and last.Share <= 1, `end: {last.Share}`)
			local over = Rules.At(begun + long)
			check(over.Moment == nil and over.Share == 0 and over.Left == 0, "over after Long seconds")
			local after = index % many + 1
			for _, now in { start, half, last, over, Rules.At(begun + every - 0.01) } do
				check(
					now.NextIndex == after and now.Next == Config.Moments[after],
					`next after {index}: {now.NextIndex}`
				)
			end
			check(math.abs(start.NextIn - every) < 1e-6, "the next one Every seconds after this began")
			check(math.abs(over.NextIn - (every - long)) < 1e-6, `NextIn when over: {over.NextIn}`)
		end
	end)

	h.test("share and the wait only go one way", function()
		local before = Rules.At(first)
		for step = 1, every * 4 do
			local now = Rules.At(first + step * 0.5)
			if now.Index ~= nil and now.Index == before.Index then
				check(now.Share > before.Share, `share went back at {step}`)
			end
			if now.NextIndex == before.NextIndex then
				check(now.NextIn < before.NextIn, `the wait grew at {step}`)
			end
			check(now.Share >= 0 and now.Share <= 1 and now.NextIn > 0 and now.NextIn <= every, `range at {step}`)
			before = now
		end
	end)

	h.test("bad seconds are the server's start", function()
		for _, seconds in { -5, 0 / 0, "soon", false } do
			local now = Rules.At(seconds)
			check(now.Moment == nil and now.NextIndex == 1 and now.NextIn == first, `At({tostring(seconds)})`)
		end
		check(Rules.At(nil).Moment == nil, "no clock yet")
		local late = Rules.At(math.huge)
		check(late.Share == late.Share and late.NextIn == late.NextIn, "no NaN far in the future")
	end)

	h.test("deeds pay more in the moment's region only, and only meanwhile", function()
		for index, moment in Config.Moments do
			local during = first + (index - 1) * every + long / 3
			check(Rules.RegionAt(during) == moment.Region, `region during {moment.Name}`)
			for region in Regions do
				local pays = Rules.Pays(during, region)
				check(pays == (if region == moment.Region then Config.Reward else 1), `{region} pays {pays}`)
				check((Rules.Doubling(during, region) ~= nil) == (region == moment.Region), `Doubling {region}`)
			end
			local between = first + (index - 1) * every + long + 1
			check(Rules.RegionAt(between) == nil, "no region between two")
			check(Rules.Pays(between, moment.Region) == 1, "single pay between two")
		end
		check(Rules.Pays(first + 1, nil) == 1 and Rules.Pays(nil, "Home") == 1, "nil is single pay")
		for _, deed in Deeds.List do
			local region = Deeds.RegionOf[deed.Id]
			local found = false
			for _, moment in Config.Moments do
				found = found or moment.Region == region
			end
			check(found, `{deed.Id}: its region {region} never has a moment`)
		end
	end)

	h.test("strength fades in and out", function()
		check(Rules.Strength(0) == 0 and Rules.Strength(1) == 0, "nothing at the ends")
		check(Rules.Strength(0.5) == 1 and Rules.Strength(Rules.Fade) == 1, "full in the middle")
		check(Rules.Strength(0 / 0) == 0 and Rules.Strength(-1) == 0 and Rules.Strength(2) == 0, "bad shares")
		local before = 0
		for step = 1, 50 do
			local now = Rules.Strength(step / 100)
			check(now >= before and now <= 1, `falls at {step}`)
			before = now
		end
	end)

	h.test("reach and the clock's words", function()
		check(Rules.InReach(0, 0, 0, Rules.Reach), "at the edge")
		check(not Rules.InReach(0, 0, 1, Rules.Reach + 1), "past it")
		check(Rules.InReach(100, 100, 0, 0, 150) and not Rules.InReach(100, 100, 0, 0, 140), "own reach")
		check(Rules.Reach == 900, "900 studs, as OVERWORLD.md says")
		check(Rules.Clock(125) == "2:05" and Rules.Clock(0) == "0:00" and Rules.Clock(59.2) == "1:00", "m:ss")
	end)

	h.test("the end is told once it is over, to those who were told of the beginning", function()
		for index, moment in Config.Moments do
			local begun = first + (index - 1) * every
			check(Rules.Farewell(index, Rules.At(begun + long / 2)) == nil, `{index}: told while it is on`)
			for _, seconds in { begun + long + 0.1, begun + every + 0.1 } do -- just after, or when the next is on already
				local line = Rules.Farewell(index, Rules.At(seconds))
				check(line ~= nil and line:find(moment.Name, 1, true) == 1, `{index}: no word at its end`)
				check(line == nil or #line <= 70, `{index}: too long`)
				check(Rules.Farewell(nil, Rules.At(seconds)) == nil, `{index}: told to somebody who knew of nothing`)
			end
		end
	end)
end
