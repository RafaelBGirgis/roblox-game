--!nonstrict
-- The war over the seven kingdoms on the war map (WAR.md): marching, taking kingdoms, sieges that nobody watches, meeting an enemy,
-- being beaten, and how it ends. The battles themselves are in war_modes.
return function(h)
	local test, check, expect = h.test, h.check, h.expect
	local Campaign = h.load("Sim/War/Campaign")
	local Config = h.load("Config/CampaignConfig")
	local Kingdoms = h.load("Config/Modes/Kingdoms")
	local Lone = h.load("Config/Modes/Warlord")
	local ANN, LORD = 7, -2
	local STEP = 0.2

	local function war(rules)
		local state = Campaign.New(rules or Kingdoms.Rules)
		return state, Campaign.Join(state, ANN, "Ann", 1, true), Campaign.Join(state, LORD, "Lord", 2, false)
	end
	local function run(state, seconds, isThinking)
		local all = {}
		for _ = 1, math.ceil(seconds / STEP) do
			if isThinking then
				Campaign.Think(state, LORD)
			end
			for _, event in Campaign.Step(state, STEP) do
				table.insert(all, event)
				if event.Kind == "Meet" then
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
	local function to(state, id, realm)
		check(Campaign.Order(state, id, { Do = "Realm", X = 0, Z = 0, Realm = realm }), "no such order")
	end

	test("a player at a free kingdom fights at its gate, and takes it", function()
		local state, ann = war()
		check(not ann.Ordered, "sent before anybody said so")
		to(state, ANN, "Hoarhold")
		local _, fight = run(state, 30)
		check(fight and fight.Realm == "Hoarhold" and fight.Team == 1 and fight.From == 0, "no battle")
		check(ann.Ordered, "never sent")
		expect(fight.Attackers[1], ANN)
		expect(#fight.Defenders, 0)
		local events = Campaign.Settle(state, fight, { Winner = 1, Troops = { [ANN] = { Spears = 2 } } })
		check(has(events, "Fell") and has(events, "Joined"), "nothing happened")
		expect(state.Realms.Hoarhold.Team, 1)
		expect(ann.Troops.Shieldwall, Config.Joins)
		expect(Campaign.Held(state, 1), 2)
	end)

	test("beaten at the gate: home, with a few soldiers, and the kingdom has fewer guards", function()
		local state, ann = war()
		to(state, ANN, "Hoarhold")
		local _, fight = run(state, 30)
		Campaign.Settle(state, fight, { Winner = 0, Troops = { [ANN] = {} }, Guards = { Shieldwall = 1 } })
		expect(state.Realms.Hoarhold.Team, 0)
		expect(Campaign.Count(state.Realms.Hoarhold.Troops), 1)
		expect(ann.X, state.Realms.Harrowmead.X)
		expect(Campaign.Count(ann.Troops), Config.Left)
		to(state, ANN, "Hoarhold")
		run(state, 5)
		expect(ann.X, state.Realms.Harrowmead.X)
	end)

	test("without a kingdom to flee to, the war is lost", function()
		local state = war()
		state.Realms.Harrowmead.Team = 0
		to(state, ANN, "Hoarhold")
		local _, fight = run(state, 30)
		local events = Campaign.Settle(state, fight, { Winner = 0, Troops = {} })
		local over = has(events, "Over")
		check(over and over.Team == 2 and over.Why == "Beaten" and state.Over, "it goes on")
	end)

	test("the warlord's siege is counted out, unless somebody comes to help", function()
		local state, ann, lord = war()
		state.Realms.Larkmoor.Team = 1
		lord.Troops, lord.Muster = { Spears = 8 }, -100
		to(state, LORD, "Larkmoor")
		local events, fight = run(state, 25)
		check(fight == nil and has(events, "Besieged"), "no siege")
		local fallen = run(state, Config.SiegeSeconds + 1)
		check(has(fallen, "Fell") and state.Realms.Larkmoor.Team == 2, "it holds for ever")
		check(Campaign.Count(lord.Troops) < 8 + Config.Joins, "a siege costs nothing")

		state, ann, lord = war()
		state.Realms.Larkmoor.Team = 1
		to(state, LORD, "Larkmoor")
		run(state, 12)
		ann.X, ann.Z = state.Realms.Larkmoor.X + 200, state.Realms.Larkmoor.Z
		_, fight = run(state, 20)
		check(fight and fight.Team == 2 and fight.From == 1 and fight.Defenders[1] == ANN, "nobody defends it")
	end)

	test("too few before a wall are thrown back", function()
		local state, _, lord = war()
		lord.Troops, lord.Muster = { Spears = 1 }, -100
		state.Realms.Saltmere.Troops = { Harpooners = 9 }
		to(state, LORD, "Saltmere")
		local events = run(state, 90)
		check(has(events, "Repelled") and has(events, "Beaten"), "one squad takes a castle")
		expect(state.Realms.Saltmere.Team, 0)
	end)

	test("two armies meet in the open, but not at once again", function()
		local state, ann, lord = war()
		lord.X, lord.Z = ann.X + 500, ann.Z + 200
		check(Campaign.Order(state, ANN, { Do = "Army", X = 0, Z = 0, Army = LORD }), "can't go after him")
		check(not Campaign.Order(state, ANN, { Do = "Army", X = 0, Z = 0, Army = ANN }), "after itself")
		local _, fight = run(state, 60)
		check(fight and fight.Realm == nil and fight.Team == 1, "they don't meet")
		local events = Campaign.Settle(state, fight, { Winner = 1, Troops = { [LORD] = {}, [ANN] = { Spears = 3 } } })
		check(has(events, "Beaten").Army == LORD, "who is beaten")
		expect(lord.X, state.Realms.Rustgate.X)
		local _, again = run(state, Config.Rest - 1)
		check(again == nil, "again at once")
	end)

	test("the odds: soldiers against walls, whoever stands behind them, and friends who are near", function()
		local state, ann, lord = war()
		local hoarhold = state.Realms.Hoarhold
		local function odds(squads, realm, foe)
			ann.Troops = { Spears = squads }
			return Campaign.Odds(state, ann, realm, foe)
		end
		expect(odds(8, hoarhold), "Good")
		expect(odds(2, hoarhold), "Risky")
		expect(odds(1, hoarhold), "Slim")
		expect(odds(8, state.Realms.Harrowmead), nil)
		-- The warlord behind the walls of his kingdom
		lord.Troops = { Spears = 6 }
		check(Campaign.IsHome(state, lord), "he is at home")
		expect(odds(6, state.Realms.Rustgate), "Slim")
		expect(odds(13, state.Realms.Rustgate), "Good")
		-- In the open he is weaker, and he counts for a kingdom he is near to
		lord.X, lord.Z = hoarhold.X + 100, hoarhold.Z
		expect(odds(5, nil, lord), "Good")
		expect(odds(3, nil, lord), "Risky")
		expect(odds(4, hoarhold), "Good")
		hoarhold.Team = 2
		expect(odds(4, hoarhold), "Slim")
		-- Somebody comes along
		local ben = Campaign.Join(state, 8, "Ben", 1, true)
		ben.X, ben.Z, ben.Troops = hoarhold.X, hoarhold.Z + 100, { Spears = 8 }
		expect(odds(4, hoarhold), "Good")
	end)

	test("soldiers come faster at home and with more kingdoms, up to a limit", function()
		local state, ann = war()
		local home = Campaign.MusterSpeed(state, ann)
		ann.X += 900
		local away = Campaign.MusterSpeed(state, ann)
		check(math.abs(home / away - Config.MusterHome) < 1e-6, "home is no better")
		state.Realms.Hoarhold.Team = 1
		check(Campaign.MusterSpeed(state, ann) > away, "a kingdom brings nobody")
		run(state, 600)
		expect(Campaign.Count(ann.Troops), Campaign.Most(state, ann))
		check((ann.Troops.Shieldwall or 0) > 0, "nobody of Hoarhold")
	end)

	test("holding enough for long enough wins; time decides otherwise", function()
		local state = war()
		for _, id in { "Hoarhold", "Sallowmere", "Thornhallow" } do
			state.Realms[id].Team = 1
		end
		local events = run(state, Kingdoms.Rules.WinHold + 1)
		check(has(events, "Over") and state.Winner == 1, "four kingdoms don't win")
		state = war()
		events = run(state, Kingdoms.Rules.Seconds + 1)
		check(has(events, "Over").Why == "Time" and state.Winner == nil, "a draw")
	end)

	test("the warlord alone takes what is free, and wins when nobody stops him", function()
		local state = war(Lone.Rules)
		local first
		for _ = 1, 40 * 60 / STEP do
			Campaign.Think(state, LORD)
			for _, event in Campaign.Step(state, STEP) do
				if event.Kind == "Fell" and not first then
					first = state.Clock
				elseif event.Kind == "Meet" then
					-- Ann stands in her castle and is beaten
					Campaign.Settle(state, event, { Winner = event.Team, Troops = {} })
				end
			end
		end
		check(first and first > 30 and first < 240, `his first kingdom after {first} s`)
		check(state.Over and state.Winner == 2, "he never wins")
		check(state.Clock > 180, `already after {state.Clock} s`)
	end)
end
