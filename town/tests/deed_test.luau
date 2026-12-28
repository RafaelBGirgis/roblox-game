--!nonstrict
-- Deeds: the rules of Shared/DeedRules on made-up bodies, and every deed of Config/Deeds held against what a deed must
-- keep to (OVERWORLD.md, "Deeds").
return function(h)
	local check, expect = h.check, h.expect
	local Rules = h.load("DeedRules")
	local Config = h.load("Config/DeedConfig")
	local Goods = h.load("Config/GoodsConfig")
	local Runes = h.load("Config/RuneConfig")
	local Discoveries = h.load("Config/DiscoveryConfig")
	local World = h.load("Config/WorldConfig")

	local function body(x, z, more)
		local sample =
			{ X = x, Z = z, Speed = 0, Impact = 0, Still = 5, Sitting = false, Rain = 0, Night = false, Run = 0 }
		for key, value in more or {} do
			sample[key] = value
		end
		return sample
	end
	local function deedOf(steps, more)
		local deed = {
			Id = "TestDeed",
			Name = "Test",
			Hint = "",
			Done = "",
			Steps = steps,
			Reward = { Wood = 5 },
			Again = 600,
			Order = 1,
		}
		for key, value in more or {} do
			deed[key] = value
		end
		return deed
	end
	local function at(kind, x, z, more)
		local step = { Kind = kind, Text = kind, X = x, Z = z, Radius = 30 }
		for key, value in more or {} do
			step[key] = value
		end
		return step
	end
	-- Steps the same body for some seconds; the last thing that was more than "Share".
	local function run(progress, deed, sample, seconds)
		local last = "Nothing"
		for _ = 1, math.floor(seconds / 0.2 + 0.5) do
			local change = Rules.step(progress, deed, sample, 0.2)
			if change ~= "Nothing" and change ~= "Share" then
				last = change
			end
			sample.Impact = 0
		end
		return last
	end

	h.test("a deed begins by coming to its first step", function()
		local deed = deedOf({ at("Reach", 100, 100), at("Reach", 300, 100) })
		check(not Rules.CanStart(deed, body(140, 100)), "began from afar")
		check(Rules.CanStart(deed, body(120, 100)), "did not begin inside")
		local night = deedOf({ at("Reach", 100, 100, { NightOnly = true }) })
		check(not Rules.CanStart(night, body(100, 100)), "began by day")
		check(Rules.CanStart(night, body(100, 100, { Night = true })), "did not begin by night")
	end)

	h.test("Reach: steps are done one after the other, the last one ends the deed", function()
		local deed = deedOf({ at("Reach", 100, 100), at("Reach", 300, 100) })
		local progress = Rules.new(deed)
		expect(Rules.step(progress, deed, body(100, 100), 0.2)).toBe("Step")
		expect(progress.Step).toBe(2)
		expect(Rules.step(progress, deed, body(200, 100), 0.2)).toBe("Share")
		check(progress.Share > 0.3 and progress.Share < 0.7, `share {progress.Share}`)
		expect(Rules.step(progress, deed, body(280, 100), 0.2)).toBe("Done")
		expect(progress.State).toBe("Done")
		expect(Rules.step(progress, deed, body(280, 100), 0.2)).toBe("Nothing")
	end)

	h.test("Stand, Sit, Run and Rain count only the seconds that are right", function()
		local cases = {
			{ "Stand", { Still = 3 }, { Still = 0, Speed = 0.5 } },
			{ "Sit", { Sitting = true }, { Sitting = false } },
			{ "Run", { Speed = 0.9, Still = 0, Run = 1 }, { Speed = 0.1, Still = 0 } },
			{ "Rain", { Rain = 0.8 }, { Rain = 0 } },
		}
		for _, case in cases do
			local kind = case[1]
			local deed = deedOf({ at(kind, 0, 0, { Seconds = 4 }) })
			local progress = Rules.new(deed)
			expect(run(progress, deed, body(0, 0, case[3]), 10), kind).toBe("Nothing")
			expect(progress.Held, kind).toBe(0)
			expect(run(progress, deed, body(0, 0, case[2]), 2), kind).toBe("Nothing")
			check(math.abs(progress.Share - 0.5) < 0.06, `{kind}: share {progress.Share}`)
			if kind ~= "Rain" then
				run(progress, deed, body(60, 0, case[2]), 2) -- outside the circle
				check(math.abs(progress.Share - 0.5) < 0.06, `{kind}: counted outside`)
			end
			expect(run(progress, deed, body(0, 0, case[2]), 2.2), kind).toBe("Done")
		end
	end)

	h.test("Rain counts anywhere, and is never too far", function()
		local deed = deedOf({ at("Reach", 0, 0), at("Rain", 0, 0, { Seconds = 2 }) })
		local progress = Rules.new(deed)
		Rules.step(progress, deed, body(0, 0), 0.2)
		expect(run(progress, deed, body(3000, 3000, { Rain = 1 }), 2.2)).toBe("Done")
	end)

	h.test("Stomp counts landings inside the circle", function()
		local deed = deedOf({ at("Stomp", 0, 0, { Count = 3 }) })
		local progress = Rules.new(deed)
		Rules.step(progress, deed, body(0, 0, { Impact = 0.01 }), 0.2)
		Rules.step(progress, deed, body(80, 0, { Impact = 1 }), 0.2)
		expect(progress.Count).toBe(0)
		Rules.step(progress, deed, body(0, 0, { Impact = 0.6 }), 0.2)
		Rules.step(progress, deed, body(0, 0, { Impact = 0 }), 0.2)
		expect(progress.Count).toBe(1)
		Rules.step(progress, deed, body(0, 0, { Impact = 0.6 }), 0.2)
		expect(Rules.step(progress, deed, body(0, 0, { Impact = 0.6 }), 0.2)).toBe("Done")
	end)

	h.test("a night step waits for the night", function()
		local deed = deedOf({ at("Stand", 0, 0, { Seconds = 1, NightOnly = true }) })
		local progress = Rules.new(deed)
		expect(run(progress, deed, body(0, 0), 5)).toBe("Nothing")
		expect(progress.Share).toBe(0)
		expect(run(progress, deed, body(0, 0, { Night = true }), 1.2)).toBe("Done")
	end)

	h.test("too late or too far away drops the deed", function()
		local deed = deedOf({ at("Reach", 0, 0), at("Reach", 200, 0, { Within = 10 }) })
		local progress = Rules.new(deed)
		Rules.step(progress, deed, body(0, 0), 0.2)
		expect(run(progress, deed, body(50, 0), 9)).toBe("Nothing")
		check(Rules.SecondsLeft(progress, deed) < 1.5, "the clock is wrong")
		expect(run(progress, deed, body(50, 0), 2)).toBe("Dropped")
		expect(progress.Why).toBe("Late")
		expect(Rules.step(progress, deed, body(200, 0), 0.2)).toBe("Nothing")

		progress = Rules.new(deed)
		Rules.step(progress, deed, body(0, 0), 0.2)
		local reach = Rules.Reach(deed, 2)
		expect(reach).toBe(30 + 200 + Config.Leash)
		check(Rules.step(progress, deed, body(200 - reach + 5, 0), 0.2) ~= "Dropped", "dropped inside the leash")
		expect(Rules.step(progress, deed, body(200 - reach - 5, 0), 0.2)).toBe("Dropped")
		expect(progress.Why).toBe("Far")
		-- A step that names no time has the usual one
		local plain = deedOf({ at("Stand", 0, 0, { Seconds = 5 }) })
		progress = Rules.new(plain)
		expect(run(progress, plain, body(0, 0, { Still = 0 }), Config.Within + 1)).toBe("Dropped")
	end)

	h.test("who only walks by has lost nothing, who began has", function()
		local carry = deedOf({ at("Reach", 0, 0), at("Reach", 200, 0) })
		local progress = Rules.new(carry)
		expect(Rules.step(progress, carry, body(0, 0), 0.2)).toBe("Step")
		expect(run(progress, carry, body(-400, 0), 0.4)).toBe("Dropped")
		expect(progress.Tried).toBe(false)
		progress = Rules.new(carry)
		Rules.step(progress, carry, body(0, 0), 0.2)
		Rules.step(progress, carry, body(120, 0), 0.2) -- on the way with it
		expect(run(progress, carry, body(-400, 0), 0.4)).toBe("Dropped")
		expect(progress.Tried).toBe(true)
		local stand = deedOf({ at("Stand", 0, 0, { Seconds = 5 }) })
		progress = Rules.new(stand)
		run(progress, stand, body(0, 0), 2)
		expect(progress.Tried).toBe(true)
	end)

	h.test(
		"runes: each is kept as a discovery that no one can walk to, and only finished ones promise something",
		function()
			for id, rune in Runes do
				local place = Discoveries[rune.Discovery]
				check(place ~= nil and place.Deed == true and place.Region == "Rest", `{id}: no such discovery`)
				check(rune.Share > 0 and rune.Share <= 0.25, `{id}: share`)
				if not rune.Ready then
					check(not string.find(rune.Text, "%d"), `{id} promises: {rune.Text}`)
					check(place ~= nil and not string.find(place.Story, "%d"), `{id}'s story promises`)
				end
			end
			check(Runes.Runner.Ready and Runes.Runner.Share == 0.06, "the Runner")
		end
	)

	h.test("every deed of every region keeps to the rules for deeds", function()
		local kinds = { Reach = true, Stand = true, Sit = true, Stomp = true, Run = true, Rain = true }
		local function flat(ax, az, bx, bz)
			return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
		end
		for index, deed in Config.List do
			local id = deed.Id
			local region = Config.RegionOf[id]
			check(string.match(id, "^%a+$") ~= nil and string.sub(id, 1, #region) == region, `{id}: id`)
			check(
				type(deed.Name) == "string" and type(deed.Hint) == "string" and type(deed.Done) == "string",
				`{id}: texts`
			)
			check(deed.Again >= Config.AgainLeast, `{id}: Again {deed.Again}`)
			check(#deed.Steps >= 1 and next(deed.Reward) ~= nil, `{id}: steps or reward`)
			for good, amount in deed.Reward do
				check(good == "Coins" or Goods[good] ~= nil, `{id}: reward {good}`)
				check(type(amount) == "number" and amount > 0, `{id}: amount of {good}`)
			end
			check(deed.Rune == nil or (Runes[deed.Rune] ~= nil and region == "Rest"), `{id}: rune {deed.Rune}`)
			for number, step in deed.Steps do
				check(kinds[step.Kind] == true, `{id} step {number}: kind {step.Kind}`)
				check(step.Radius >= Config.RadiusLeast, `{id} step {number}: radius {step.Radius}`)
				check(type(step.Text) == "string" and #step.Text <= 40, `{id} step {number}: text`)
				if step.Kind == "Stomp" then
					check((step.Count or 0) >= 1, `{id} step {number}: Count`)
				elseif step.Kind ~= "Reach" then
					check((step.Seconds or 0) > 0, `{id} step {number}: Seconds`)
					check(step.Seconds < Rules.Within(step), `{id} step {number}: takes longer than it may`)
				end
			end
			local first = deed.Steps[1]
			for other = index + 1, #Config.List do
				local start = Config.List[other].Steps[1]
				local gap = flat(first.X, first.Z, start.X, start.Z)
				check(gap >= Config.StartsApart, `{id} and {Config.List[other].Id} start {math.floor(gap)} apart`)
			end
			for _, gather in World.Gathers do
				local gap = flat(first.X, first.Z, gather.At.X, gather.At.Z)
				check(gap >= Config.StartFromPlaces, `{id} starts {math.floor(gap)} from a {gather.Good} place`)
			end
			for place, discovery in Discoveries do
				if discovery.Waystone then
					local gap = flat(first.X, first.Z, discovery.Position.X, discovery.Position.Z)
					check(gap >= Config.StartFromPlaces, `{id} starts {math.floor(gap)} from {place}`)
				end
			end
		end
	end)
end
