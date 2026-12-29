--!nonstrict
-- The caravan war (CARAVANS.md): convoys and golems on the war map, being caught, the raid on its field, and whole wars between the
-- computer's captain and a pretend player. How a raid ends is a simple stand-in here for WarSim's fighting.
return function(h)
	local test, check, expect = h.test, h.check, h.expect
	local Config = h.load("Config/Modes/Caravans")
	local Caravans = h.load("Sim/War/Caravans")
	local Raid = h.load("Sim/War/CaravansRaid")
	local ANN, TOLL = 7, -5

	local STEP = 0.2
	local function war(isFoePlayer)
		local state = Caravans.New()
		Caravans.Join(state, ANN, "Ann", 1, true)
		Caravans.Join(state, TOLL, "Toll", 2, isFoePlayer == true)
		return state
	end
	local function run(state, seconds)
		local all = {}
		for _ = 1, math.ceil(seconds / STEP) do
			for _, event in Caravans.Step(state, STEP) do
				table.insert(all, event)
				if event.Kind == "Caught" then
					return all, event
				end
			end
		end
		return all, nil
	end
	local function has(events, kind)
		for _, event in events do
			if event.Kind == kind then
				return event
			end
		end
		return nil
	end
	local function send(state, team, realm)
		local convoy, why = Caravans.Send(state, team, realm)
		check(convoy ~= nil, why)
		return convoy
	end

	test("a convoy that nobody stops brings its gold home when it said it would", function()
		for id = 1, 2 do
			for _, realm in Config.Depots[id].Markets do
				local state = war()
				local team = state.Teams[id]
				send(state, id, realm)
				-- Away from the road, so that nobody hurries it
				for _, band in state.Bands do
					band.X, band.Z = 5000, 5000
					band.Goal.X, band.Goal.Z = 5000, 5000
					band.LookAt = math.huge
				end
				local seconds = Caravans.Seconds(team, realm)
				run(state, seconds - 1.5)
				expect(team.Gold).toBe(0)
				check(has(run(state, 3), "Home"), `{realm}: not home`)
				expect(team.Gold).toBe(Caravans.Worth(team, realm) * Config.Wagons)
			end
		end
	end)

	test("two convoys at once, only to one's own markets, with a pause between", function()
		local state = war()
		send(state, 1, "Harrowmead")
		expect((Caravans.Send(state, 1, "Harrowmead"))).toBe(nil)
		run(state, Config.LoadSeconds + 0.4)
		expect((Caravans.Send(state, 1, "Nowhere"))).toBe(nil)
		send(state, 1, "Thornhallow")
		run(state, Config.LoadSeconds + 0.4)
		expect((Caravans.Send(state, 1, "Harrowmead"))).toBe(nil)
	end)

	test("a golem goes where it is told, along the roads", function()
		local state = war()
		local band = Caravans.Band(state, ANN)
		Caravans.Order(state, ANN, nil, -300, 140)
		run(state, 12)
		check(math.abs(band.X + 300) < 5 and math.abs(band.Z - 140) < 5, `{band.X}, {band.Z}`)
	end)

	test("a player who goes after a convoy catches it, and the map waits", function()
		local state = war()
		local convoy = send(state, 2, "Harrowmead")
		Caravans.Order(state, ANN, convoy.Id, 0, 0)
		local _, caught = run(state, 40)
		check(caught, "never caught")
		expect(caught.Convoy).toBe(convoy.Id)
		check(table.find(caught.Attackers, ANN), "without the raider")
		local studs = convoy.Studs
		Caravans.Settle(state, convoy.Id, 1, {
			Broken = { convoy.Wagons[1].Id },
			Taken = 40,
			Saved = 0,
			Troops = { [ANN] = { Spears = 1 } },
		})
		expect(#convoy.Wagons).toBe(2)
		expect(state.Teams[1].Raided).toBe(40)
		expect(Caravans.CountTroops(Caravans.Band(state, ANN).Troops)).toBe(1)
		local _, again = run(state, 3)
		expect(again).toBe(nil)
		check(convoy.Studs ~= studs, "the wagons don't roll on")
		run(state, Config.Muster * 2 + 1)
		expect(Caravans.CountTroops(Caravans.Band(state, ANN).Troops)).toBe(3)
	end)

	test("a raid far from every player gives time to come; who comes fights, who doesn't loses one wagon", function()
		for _, comes in { false, true } do
			local state = war()
			local convoy = send(state, 1, "Thornhallow")
			run(state, 20)
			local x, z = Caravans.PlaceOf(state, convoy)
			local toll, ann = Caravans.Band(state, TOLL), Caravans.Band(state, ANN)
			toll.X, toll.Z = x, z
			Caravans.Order(state, TOLL, convoy.Id, x, z)
			ann.X, ann.Z = x + 350, z
			ann.Goal = { Do = "Go", X = x + 350, Z = z }
			check(has(run(state, 1), "Raided"), "nobody was told")
			if comes then
				Caravans.Order(state, ANN, convoy.Id, x, z)
			end
			local events, caught = run(state, Config.RaidSeconds + 1)
			if comes then
				check(caught and table.find(caught.Defenders, ANN), "came too late")
			else
				check(has(events, "Robbed"), "nothing happened")
				expect(#convoy.Wagons).toBe(Config.Wagons - 1)
				check(state.Teams[2].Raided > 0, "for nothing")
			end
		end
	end)

	test("who leaves is off the map, and the wagons stay", function()
		local state = war()
		send(state, 1, "Harrowmead")
		Caravans.Leave(state, ANN)
		expect(Caravans.CountPlayers(state, 1)).toBe(0)
		check(has(run(state, 60), "Home"), "no wagons")
	end)

	-- The raid
	local function raid()
		return Raid.New(2, 1, { { Id = 1, Gold = 30 }, { Id = 2, Gold = 30 }, { Id = 3, Gold = 30 } })
	end
	local function fight(state, seconds, units, isBeaten)
		local all = {}
		for _ = 1, math.ceil(seconds / STEP) do
			for _, event in Raid.Step(state, units or {}, isBeaten == true, STEP) do
				table.insert(all, event)
			end
		end
		return all
	end
	local FAR = { { Team = 1, X = 150, Z = 0 } }

	test("wagons that nobody stops get through, all of them, before the time is over", function()
		local state = raid()
		fight(state, Config.Raid.Seconds - 1, FAR)
		check(state.Over and #state.Broken == 0 and #state.Wagons == 0, `{#state.Wagons} are left`)
	end)

	test("a foe beside the first wagon stops the row, and they don't roll into each other", function()
		local state = raid()
		local events = fight(state, 30, { { Team = 1, X = 10, Z = Config.Raid.First } })
		check(has(events, "Held"), "not stopped")
		check(state.Wagons[1].Z < Config.Raid.First + 1, "the first rolls on")
		for index = 2, 3 do
			check(state.Wagons[index - 1].Z - state.Wagons[index].Z >= Config.Raid.Apart - 0.01, "too near")
		end
		local own = raid()
		fight(own, 5, { { Team = 2, X = 10, Z = Config.Raid.First } })
		check(own.Wagons[1].Z > Config.Raid.First + 15, "stopped by its own guards")
	end)

	test("a broken wagon leaves a sack for who stands there alone", function()
		for team, name in { "Taken", "Saved" } do
			local state = raid()
			local z = state.Wagons[1].Z
			Raid.Break(state, 1)
			fight(state, 5, { { Team = 1, X = 0, Z = z }, { Team = 2, X = 5, Z = z } })
			expect(state.Taken + state.Saved).toBe(0)
			fight(state, 2, { { Team = team, X = 0, Z = z } })
			expect(state[name]).toBe(30)
		end
	end)

	test("beaten raiders get nothing more, and the raid is over", function()
		local state = raid()
		Raid.Break(state, 1)
		fight(state, 0.2, {}, true)
		check(state.Over, "goes on")
		expect(state.Saved).toBe(30)
		expect(state.Taken).toBe(0)
	end)

	-- Whole wars. `skill`: share of the wagons a player breaks when raiding, and saves when defending
	local function wholeWar(leads, skill)
		local state = war()
		local raids, defended, seconds = 0, 0, 0
		local think = 0
		while not state.Over do
			if state.Clock >= think then
				think = state.Clock + Config.Computer.Think
				Caravans.Think(state, TOLL)
				if leads then
					Caravans.Think(state, ANN)
				else
					Caravans.Send(state, 1, "Hoarhold")
				end
			end
			for _, event in Caravans.Step(state, STEP) do
				if event.Kind == "Caught" then
					local convoy = Caravans.Convoy(state, event.Convoy)
					local isMine = convoy.Team == 1
					raids += if isMine then 0 else 1
					defended += if isMine then 1 else 0
					seconds += 100
					local share = if isMine then 1 - skill else skill
					local broken, taken = {}, 0
					for index = 1, math.floor(#convoy.Wagons * share + 0.5) do
						table.insert(broken, convoy.Wagons[index].Id)
						taken += Caravans.Load(convoy, convoy.Wagons[index])
					end
					local troops = {}
					for _, id in { ANN, TOLL } do
						local band = Caravans.Band(state, id)
						troops[id] = { Spears = math.max(0, (band.Troops.Spears or 0) - 1), Archers = 1, Climbers = 1 }
					end
					Caravans.Settle(state, convoy.Id, if isMine then 2 else 1, {
						Broken = broken,
						Taken = taken,
						Saved = 0,
						Troops = troops,
					})
				end
			end
		end
		local one, two = state.Teams[1], state.Teams[2]
		print(
			`    leads {leads}, skill {skill}: {math.floor(state.Clock)} s on the map and {raids} raids, {defended} defences; {one.Gold} gold ({one.Raided} raided) to {two.Gold} ({two.Raided} raided), wagons lost {one.Lost} and {two.Lost}`
		)
		return state, raids, defended
	end

	test("whole wars: who leads the golem well wins, who only sends wagons loses", function()
		local good, raids = wholeWar(true, 0.7)
		expect(good.Winner).toBe(1)
		check(raids >= 2 and raids <= 9, `{raids} raids`)
		wholeWar(true, 0.4)
		local idle = wholeWar(false, 0.4)
		expect(idle.Winner).toBe(2)
	end)
end
