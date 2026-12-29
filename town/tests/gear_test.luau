--!nonstrict
-- The heroes' gear (DEEP.md, "Gear"): what there is to find, how often, who wears it, what it does, and what is saved.
return function(h)
	local DeepConfig = h.load("Config/DeepConfig")
	local DeepSim = h.load("Sim/DeepSim")
	local Gear = h.load("Sim/Gear")
	local GearConfig = h.load("Config/GearConfig")
	local KingdomSim = h.load("Sim/KingdomSim")
	local Parties = h.load("Sim/Parties")
	local PartyConfig = h.load("Config/PartyConfig")
	local expect, test, check = h.expect, h.test, h.check

	local function town()
		local state = KingdomSim.new(7, "Geartown")
		state.People.Settlers = 30
		state.MostPeople = 5000
		return state
	end

	test("every level has a piece for each hand, and words for all it does", function()
		for level in DeepConfig.Levels do
			for _, slot in GearConfig.Slots do
				local count = 0
				for _, piece in GearConfig.Pieces do
					count += if piece.Level == level and piece.Slot == slot then 1 else 0
				end
				check(count == 1, `level {level} has {count} of {slot}`)
			end
		end
		for id, piece in GearConfig.Pieces do
			for key in piece.Gift do
				check(GearConfig.Words[key] and table.find(GearConfig.WordOrder, key), `{id}: no words for {key}`)
			end
			check(Gear.Words(id, 1) ~= Gear.Words(id, 5), `{id} never gets better`)
		end
	end)

	test("once a day for sure, the guardian again by luck, the secret room not", function()
		local state = town()
		check(Gear.Find(state, 1, "Guardian", 10, "Clay", 0.99, 0) ~= nil, "nothing the first time")
		check(Gear.Find(state, 1, "Guardian", 10, "Clay", 0.99, 0) == nil, "again without luck")
		check(Gear.Find(state, 1, "Guardian", 10, "Clay", 0, 0) ~= nil, "luck does not help")
		expect(Gear.Count(state, "BarkShield")).toBe(1) -- the one that was missing came second
		expect(Gear.Count(state, "RootTusk")).toBe(1)
		expect(Gear.Find(state, 1, "Nook", 10, "Clay", 0, 0)).toBe("MossRune")
		check(Gear.Find(state, 1, "Nook", 10, "Clay", 0, 0) == nil, "the secret room twice")
		check(Gear.Find(state, 2, "Nook", 10, "Clay", 0.99, 0) ~= nil, "another level has its own")
		expect(Gear.Find(state, 1, "Nook", 11, "Clay", 0.99, 0.99)).toBe("MossRune")
		expect(Gear.Grade(state, "MossRune")).toBe(2)
	end)

	test("an empty hand takes it; one of each, for one hero", function()
		local state = town()
		Gear.Find(state, 1, "Nook", 10, "Clay", 0, 0)
		expect(Gear.WornBy(state, "MossRune")).toBe("Clay")
		Gear.Find(state, 2, "Nook", 10, "Clay", 0, 0)
		check(Gear.WornBy(state, "AmberRune") == nil, "took the other one off")
		expect((Gear.Wear(state, "Slate", "MossRune"))).toBe(true)
		expect(Gear.WornBy(state, "MossRune")).toBe("Slate")
		expect((Gear.Wear(state, "Slate", "AmberRune"))).toBe(true)
		check(Gear.WornBy(state, "MossRune") == nil, "two stones on one hero")
		expect((Gear.Wear(state, "Slate", "AmberRune"))).toBe(true)
		check(state.Worn == nil, "did not come off")
		expect((Gear.Wear(state, "Slate", "DuskRune"))).toBe(false)
		expect((Gear.Wear(state, "Nobody", "MossRune"))).toBe(false)
		Gear.Wear(state, "Clay", "MossRune")
		check(Parties.Lead(state, 1, "Clay", { Settlers = 2 }) ~= nil, "could not go")
		expect((Gear.Wear(state, "Clay", "AmberRune"))).toBe(false)
		expect((Gear.Wear(state, "Slate", "MossRune"))).toBe(false) -- it is below with Clay
	end)

	local CREW = { Settlers = 3 }
	test("it helps: led, sent alone, and never too much", function()
		local state = town()
		local before = Gear.GiftOf(state, "Fieldstone")
		local ready = Parties.Ready(state, 1, "Fieldstone", CREW)
		state.Gear = {}
		for id in GearConfig.Pieces do
			state.Gear[id] = 11
		end
		for _, id in { "EmberBlade", "LidlessHelm", "DuskRune" } do
			Gear.Wear(state, "Fieldstone", id)
		end
		local gift = Gear.GiftOf(state, "Fieldstone")
		check(gift.Fist > (before.Fist or 0) and gift.Guard > before.Guard, "wears it for nothing")
		check(gift.Guard <= GearConfig.Most.Guard and gift.Quick <= GearConfig.Most.Quick, "too much")
		check(PartyConfig.Heroes.Fieldstone.Gift.Guard == before.Guard, "the hero's own gift was changed")
		check(Parties.Ready(state, 1, "Fieldstone", CREW) > ready, "no readier")
		local function miner(with)
			return DeepSim.NewMiner(1, {}, nil, { Hero = "Fieldstone", Level = 1, Crew = CREW, Gift = with })
		end
		local plain, strong = miner(nil), miner(gift)
		check(strong.Stats.Fist > plain.Stats.Fist * 1.3, "strikes no harder")
		check(DeepSim.CrewForce(strong) <= DeepSim.CrewForce(plain) * 1.01, "the crew counts the hero's blade twice")
		check(DeepSim.SkillWait(strong.Party) < DeepSim.SkillWait(plain.Party), "the rune comes no sooner")
		Gear.Wear(state, "Fieldstone", "HollowMail")
		check(miner(Gear.GiftOf(state, "Fieldstone")).Stats.Health > plain.Stats.Health * 1.2, "no more health")
	end)

	test("the guardian and the secret room call for it", function()
		local level = DeepSim.NewLevel(1, 4, 4)
		local miner = DeepSim.NewMiner(1, { Fists = 20 }, nil, { Hero = "Ember", Level = 20, Crew = CREW })
		DeepSim.Enter(level, miner, level.Map.Entry)
		miner.Stats.Pick, miner.Stats.Fist = 50, 5000
		local called = {}
		local function step()
			for _, event in DeepSim.Step(level, 1 / 15) do
				if event.Kind == "Spoils" then
					called[event.Name] = (called[event.Name] or 0) + 1
				end
			end
			miner.Health = miner.Stats.Health
		end
		local nook = level.Nook
		miner.X, miner.Z = nook.X, nook.Z + 1
		for _ = 1, 200 do
			local dx, dz = nook.X - miner.X, nook.Z - miner.Z
			local far = math.max(0.01, math.sqrt(dx * dx + dz * dz))
			DeepSim.Hit(level, 1, dx / far, dz / far)
			step()
		end
		expect(called.Nook).toBe(1)
		for _, mob in level.Mobs do
			if DeepConfig.Mobs[mob.Kind].Boss then
				mob.Health, mob.State = mob.MaxHealth / 2, "Hunt"
				miner.X, miner.Z = mob.X + 8, mob.Z
			end
		end
		for _ = 1, 60 do
			DeepSim.Skill(level, 1)
			step()
		end
		expect(called.Guardian).toBe(1)
	end)

	test("saved, and a strange save does no harm", function()
		local state = town()
		Gear.Find(state, 1, "Nook", 10, "Clay", 0, 0)
		Gear.Find(state, 1, "Guardian", 10, "Clay", 0, 0)
		Parties.Send(state, 1, "Clay", { Settlers = 2 }, 3600)
		local save = KingdomSim.Export(state)
		local back = KingdomSim.Import(save, 7, "Geartown")
		expect(back.Gear).toEqual(state.Gear)
		expect(back.Worn).toEqual(state.Worn)
		expect(back.Spoils).toEqual(state.Spoils)
		save.State.Gear = { MossRune = -4, Nonsense = 3, RootTusk = 1 }
		save.State.Worn =
			{ Clay = { Weapon = "MossRune", Rune = "RootTusk" }, Slate = 7, Ember = { Weapon = "RootTusk" } }
		save.State.Spoils = "today"
		back = KingdomSim.Import(save, 7, "Geartown")
		expect(back.Gear).toEqual({ RootTusk = 1 })
		expect(back.Worn).toEqual({ Ember = { Weapon = "RootTusk" } })
	end)

	test("a hero becomes a legend at level 20 with something in every slot", function()
		local state = { Gear = {}, Worn = {}, Expeditions = {} }
		expect(Gear.Rank(state, "Clay", 9)).toBe(0)
		expect(Gear.Rank(state, "Clay", 10)).toBe(1)
		expect(Gear.Rank(state, "Clay", 20)).toBe(2)
		state.Worn.Clay = { Weapon = "a", Armour = "b", Rune = "c" }
		expect(Gear.Rank(state, "Clay", 19)).toBe(1)
		expect(Gear.Rank(state, "Clay", 35)).toBe(3)
	end)
end
