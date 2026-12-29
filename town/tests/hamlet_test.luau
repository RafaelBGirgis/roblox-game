--!nonstrict
-- The hamlets in the simulation: stages by the deeds done in a region (Shared/HamletRules), the counts saved with the
-- kingdom (state.Helped, which old saves lack), and gathering by hand that a grown hamlet makes richer.
return function(h)
	local check, expect = h.check, h.expect
	local HamletConfig = h.load("Config/HamletConfig")
	local HamletRules = h.load("HamletRules")
	local KingdomSim = h.load("Sim/KingdomSim")
	local RegionConfig = h.load("Config/RegionConfig")
	local Runes = h.load("Config/RuneConfig")
	local TownConfig = h.load("Config/TownConfig")
	local DT = TownConfig.StepSeconds
	local NEEDS = HamletConfig.Needs
	local PER = HamletConfig.GatherPerStage

	local function feel(changes)
		local sensors = {
			Speed = 0,
			Impact = 0,
			Rain = 0,
			Sun = 0.9,
			Cold = 0,
			Submerged = 0,
			StillSeconds = 0,
			Night = false,
			Friend = false,
		}
		for key, value in changes or {} do
			sensors[key] = value
		end
		return sensors
	end
	local function run(state, seconds, changes)
		local sensors = feel(changes)
		for _ = 1, math.ceil(seconds / DT) do
			KingdomSim.Step(state, sensors, DT)
		end
	end
	local function near(value, wanted, slack, what)
		check(math.abs(value - wanted) <= slack, `{what}: {value} is not {wanted}`)
	end
	local function stone(state, share)
		state.Goods.Stone = 0
		run(state, 20, { Gathering = "Ore", GatherShare = share })
		return state.Goods.Stone
	end

	h.test("every region has a hamlet, and the needs rise", function()
		for id in RegionConfig.Regions do
			local hamlet = HamletConfig.Hamlets[id]
			check(hamlet ~= nil, `{id} has no hamlet`)
			check(type(hamlet.Name) == "string" and #hamlet.Name > 0, `{id}: no name`)
			check(HamletRules.IsRegion(id), `{id} is not known to the rules`)
		end
		expect(#NEEDS).toBe(3)
		local last = 0
		for _, need in NEEDS do
			check(need > last and need % 1 == 0, `needs do not rise: {need} after {last}`)
			last = need
		end
		expect(HamletRules.TopStage).toBe(#NEEDS)
		expect(HamletRules.Most).toBe(NEEDS[#NEEDS])
		check(PER > 0 and PER * #NEEDS <= 0.25, `{PER} a stage is too much`)
	end)

	h.test("Stage: a camp from the start, then by the deeds done", function()
		expect(HamletRules.Stage(0)).toBe(0)
		for stage, need in NEEDS do
			expect(HamletRules.Stage(need - 1)).toBe(stage - 1)
			expect(HamletRules.Stage(need)).toBe(stage)
		end
		expect(HamletRules.Stage(1000)).toBe(#NEEDS)
		local before = 0
		for deeds = 0, NEEDS[#NEEDS] + 3 do
			local stage = HamletRules.Stage(deeds)
			check(stage >= before and stage - before <= 1, `stage jumps at {deeds}`)
			before = stage
		end
	end)

	h.test("Progress: how far it is to the next stage", function()
		local have, need, share = HamletRules.Progress(0)
		expect(have).toBe(0)
		expect(need).toBe(NEEDS[1])
		expect(share).toBe(0)
		have, need, share = HamletRules.Progress(NEEDS[1])
		expect(have).toBe(0)
		expect(need).toBe(NEEDS[2] - NEEDS[1])
		expect(share).toBe(0)
		have, need, share = HamletRules.Progress(NEEDS[2] - 1)
		expect(have).toBe(NEEDS[2] - NEEDS[1] - 1)
		check(share > 0 and share < 1, `share {share}`)
		expect(HamletRules.Left(NEEDS[2] - 1)).toBe(1)
		have, need, share = HamletRules.Progress(NEEDS[#NEEDS])
		expect(have).toBe(0)
		expect(need).toBe(0)
		expect(share).toBe(1)
		expect(HamletRules.Left(NEEDS[#NEEDS] + 5)).toBe(0)
		for deeds = 0, NEEDS[#NEEDS] do
			local _, _, part = HamletRules.Progress(deeds)
			check(part >= 0 and part <= 1, `share {part} at {deeds}`)
		end
	end)

	h.test("Add: one deed more, only in known regions, never past Most", function()
		local helped = {}
		local grew, stage = HamletRules.Add(helped, "Fen")
		expect(helped.Fen).toBe(1)
		expect(grew).toBe(NEEDS[1] == 1)
		expect(stage).toBe(HamletRules.Stage(1))
		local grown = if grew then 1 else 0
		for _ = 1, 40 do
			local more = HamletRules.Add(helped, "Fen")
			grown += if more then 1 else 0
		end
		expect(helped.Fen).toBe(HamletRules.Most)
		expect(grown).toBe(#NEEDS)
		expect(HamletRules.StageOf(helped, "Fen")).toBe(#NEEDS)
		expect(HamletRules.StageOf(helped, "Downs")).toBe(0)
		for _, region in { "Nowhere", "", 5, false } do
			local did = HamletRules.Add(helped, region)
			expect(did).toBe(false)
		end
		expect(HamletRules.Add(helped, nil)).toBe(false)
		local count = 0
		for _ in helped do
			count += 1
		end
		expect(count).toBe(1)
		-- A count that somebody spoilt is repaired by the next deed
		helped.Home = -3
		HamletRules.Add(helped, "Home")
		expect(helped.Home).toBe(1)
		helped.Rest = 2.7
		HamletRules.Add(helped, "Rest")
		expect(helped.Rest).toBe(3)
	end)

	h.test("Clean: only known regions, whole counts within the limits", function()
		local clean = HamletRules.Clean({
			Fen = 4,
			Downs = 4.9,
			Home = -2,
			Rest = 1e9,
			Elderwood = "many",
			Shallows = 0 / 0,
			RedSteps = 0,
			Moon = 3,
			[1] = 5,
		})
		expect(clean.Fen).toBe(4)
		expect(clean.Downs).toBe(4)
		expect(clean.Home).toBeNil()
		expect(clean.Rest).toBe(HamletRules.Most)
		expect(clean.Elderwood).toBeNil()
		expect(clean.Shallows).toBeNil()
		expect(clean.RedSteps).toBeNil()
		expect(clean.Moon).toBeNil()
		expect(clean[1]).toBeNil()
		for _, junk in { 5, "x", true } do
			expect(next(HamletRules.Clean(junk))).toBeNil()
		end
		expect(next(HamletRules.Clean(nil))).toBeNil()
	end)

	h.test("a new kingdom has helped nowhere; the counts are saved and loaded", function()
		local state = KingdomSim.new(-5, "Test")
		check(type(state.Helped) == "table" and next(state.Helped) == nil, "a new kingdom has helped somewhere")
		for _ = 1, NEEDS[2] do
			HamletRules.Add(state.Helped, "Downs")
		end
		HamletRules.Add(state.Helped, "Fen")
		local data = KingdomSim.Export(state)
		check(data ~= nil, "nothing exported")
		local back = KingdomSim.Import(data, -5, "Test")
		check(back ~= nil, "the save did not load")
		expect(back.Helped.Downs).toBe(NEEDS[2])
		expect(back.Helped.Fen).toBe(1)
		expect(back.Helped.Home).toBeNil()
		expect(HamletRules.StageOf(back.Helped, "Downs")).toBe(2)
		check(back.Helped ~= state.Helped, "the loaded kingdom shares its counts with the old one")
		-- Saving does not change the kingdom that goes on
		HamletRules.Add(state.Helped, "Downs")
		local again = KingdomSim.Import(data, -5, "Test")
		expect(again.Helped.Downs).toBe(NEEDS[2])
	end)

	h.test("an old save without counts loads as a land of camps; junk in a save is dropped", function()
		local state = KingdomSim.new(-5, "Test")
		HamletRules.Add(state.Helped, "Fen")
		local data = KingdomSim.Export(state)
		local where = if type(data.State) == "table" and data.State.Helped ~= nil then data.State else data
		check(where.Helped ~= nil, "the counts are not where the test looks for them")
		where.Helped = nil
		local old = KingdomSim.Import(data, -5, "Test")
		check(old ~= nil, "an old save did not load")
		check(type(old.Helped) == "table" and next(old.Helped) == nil, "an old save has helped somewhere")
		expect(HamletRules.StageOf(old.Helped, "Fen")).toBe(0)
		near(HamletRules.GatherShare(old.Helped, "Fen"), 1, 1e-9, "the share of an old save")

		where.Helped = { Fen = 1e12, Moon = 4, Downs = -1, Rest = "nine", Home = 2.5 }
		local odd = KingdomSim.Import(data, -5, "Test")
		check(odd ~= nil, "a save with odd counts did not load")
		expect(odd.Helped.Fen).toBe(HamletRules.Most)
		expect(odd.Helped.Moon).toBeNil()
		expect(odd.Helped.Downs).toBeNil()
		expect(odd.Helped.Rest).toBeNil()
		expect(odd.Helped.Home).toBe(2)
		where.Helped = "all of them"
		local worse = KingdomSim.Import(data, -5, "Test")
		check(worse ~= nil and next(worse.Helped) == nil, "counts that are no table were kept")
	end)

	h.test("GatherShare: 5% more for each stage, in that region only", function()
		local helped = {}
		near(HamletRules.GatherShare(helped, "Fen"), 1, 1e-9, "a camp")
		near(HamletRules.GatherShare(nil, "Fen"), 1, 1e-9, "no counts")
		near(HamletRules.GatherShare(helped, nil), 1, 1e-9, "no region")
		for stage, need in NEEDS do
			helped.Fen = need
			near(HamletRules.GatherShare(helped, "Fen"), 1 + stage * PER, 1e-9, `stage {stage}`)
			near(HamletRules.GatherShare(helped, "Downs"), 1, 1e-9, "the region next door")
			near(HamletRules.GatherShare(helped, "Nowhere"), 1, 1e-9, "the sea")
		end
		expect(PER).toBe(0.05)
	end)

	h.test("gathering by hand brings the share of the sensors, and no more than the rules can give", function()
		local plain = stone(KingdomSim.new(-5, "Test"), nil)
		check(plain > 1, `only {plain} stone gathered`)
		near(stone(KingdomSim.new(-5, "Test"), 1) / plain, 1, 0.005, "a share of 1")
		for stage = 1, #NEEDS do
			local share = 1 + stage * PER
			near(stone(KingdomSim.new(-5, "Test"), share) / plain, share, 0.02, `stone at stage {stage}`)
		end
		local most = 1 + #NEEDS * PER
		near(stone(KingdomSim.new(-5, "Test"), 50) / plain, most, 0.02, "a share that is far too big")
		near(stone(KingdomSim.new(-5, "Test"), 0) / plain, 1, 0.005, "a share of nothing")
		near(stone(KingdomSim.new(-5, "Test"), -3) / plain, 1, 0.005, "a share below nothing")
		near(stone(KingdomSim.new(-5, "Test"), 0 / 0) / plain, 1, 0.005, "a share that is no number")
		-- Nothing comes of a share where nothing is gathered
		local idle = KingdomSim.new(-5, "Test")
		local still = KingdomSim.new(-5, "Test")
		idle.Goods.Stone, still.Goods.Stone = 0, 0
		run(idle, 20, { GatherShare = most })
		run(still, 20, nil)
		near(idle.Goods.Stone, still.Goods.Stone, 0.001, "stone without a gather place")
	end)

	h.test("the hamlet and the Rune of the Gatherer count together", function()
		local plain = stone(KingdomSim.new(-5, "Test"), nil)
		local state = KingdomSim.new(-5, "Test")
		state.Discoveries[Runes.Gatherer.Discovery] = true
		local share = 1 + 2 * PER
		near(stone(state, share) / plain, (1 + Runes.Gatherer.Share) * share, 0.03, "stone with rune and village")
	end)

	h.test("the counts alone change nothing in the simulation: the share comes from where the body stands", function()
		local helped, plain = KingdomSim.new(-5, "Test"), KingdomSim.new(-5, "Test")
		for region in HamletConfig.Hamlets do
			helped.Helped[region] = HamletRules.Most
		end
		near(stone(helped, nil) / stone(plain, nil), 1, 0.005, "stone with towns everywhere but no share")
	end)
end
