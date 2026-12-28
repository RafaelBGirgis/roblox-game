--!nonstrict
-- The caravan war (CARAVANS.md): convoys, being stopped and broken, sacks, the golem beside its wagons, the end, and whole wars
-- between the computer's captain and a pretend player. The fighting here is a simple stand-in for WarSim's.
return function(h)
	local test, check, expect = h.test, h.check, h.expect
	local Config = h.load("Config/Modes/Caravans")
	local Caravans = h.load("Sim/War/Caravans")

	local STEP = 0.2
	local function war()
		local state = Caravans.New()
		Caravans.Join(state, 1, "Ann", 0, 0, Config.Markets)
		Caravans.Join(state, 2, "Bob", -300, 40, Config.Markets)
		return state
	end
	local function run(state, seconds, units)
		local all = {}
		for _ = 1, math.ceil(seconds / STEP) do
			local events = Caravans.Step(state, units or {}, STEP)
			table.move(events, 1, #events, #all + 1, all)
		end
		return all
	end
	local function count(events, kind)
		local number = 0
		for _, event in events do
			number += if event.Kind == kind then 1 else 0
		end
		return number
	end
	local function unit(side, x, z, golem)
		return { Id = side, Side = side, X = x, Z = z, Golem = golem }
	end
	local function send(state, side, realm)
		local convoy, why = Caravans.Send(state, side, realm or "Harrowmead")
		check(convoy ~= nil, why)
		return convoy
	end

	test("a convoy that nobody stops brings its gold home when it said it would", function()
		for _, realm in Config.Markets do
			local state = war()
			local side = Caravans.Side(state, 1)
			send(state, 1, realm)
			local seconds = Caravans.Seconds(side, realm)
			run(state, seconds - 2)
			expect(side.Gold).toBe(0)
			local events = run(state, 4)
			expect(count(events, "Home")).toBe(1)
			expect(side.Gold).toBe(Caravans.Worth(side, realm) * Config.Wagons)
			expect(#state.Convoys).toBe(0)
		end
	end)

	test("a convoy waits behind a stopped one of its own side", function()
		local state = war()
		local first = send(state, 1)
		run(state, Config.LoadSeconds + 0.5)
		local second = send(state, 1)
		local x, z = Caravans.PlaceOf(state, first, 1)
		run(state, 20, { unit(2, x, z) })
		local length = Config.Wagons * Config.Gap
		check(second.Studs - first.Studs >= length - 0.01, `{second.Studs - first.Studs} studs between them`)
		check(second.Studs - first.Studs <= length + Config.Pace, "it stopped long before")
		run(state, 6)
		check(second.Studs - first.Studs >= length - 0.01, "it ran into the first one on the way")
	end)

	test("the long way pays more a second, but not much more", function()
		local side = Caravans.Side(war(), 1)
		local last = 0
		for _, realm in Config.Markets do
			local rate = Caravans.Worth(side, realm) * Config.Wagons / Caravans.Seconds(side, realm)
			check(rate > last and rate < 2, `{realm}: {rate} gold a second`)
			last = rate
		end
	end)

	test("only so many convoys, one after the other, and only to known markets", function()
		local state = war()
		send(state, 1)
		check(Caravans.Send(state, 1, "Harrowmead") == nil, "no time to load")
		run(state, Config.LoadSeconds + 1)
		send(state, 1)
		run(state, Config.LoadSeconds + 1)
		check(Caravans.Send(state, 1, "Harrowmead") == nil, "too many")
		check(Caravans.Send(state, 2, "Rustgate") == nil, "no market of this war")
		check(Caravans.Send(state, 9, "Harrowmead") == nil, "a stranger")
	end)

	test("a foe beside the wagons stops them until it is gone; a friend does not", function()
		local state = war()
		local convoy = send(state, 1)
		run(state, 5)
		local x, z = Caravans.PlaceOf(state, convoy, 1)
		local studs = convoy.Studs
		local events = run(state, 4, { unit(2, x, z) })
		expect(count(events, "Held")).toBe(1)
		expect(convoy.Studs).toBe(studs)
		run(state, 4)
		check(convoy.Studs < studs, "it stands there for ever")
		x, z = Caravans.PlaceOf(state, convoy, 1)
		studs = convoy.Studs
		events = run(state, 1, { unit(1, x, z) })
		expect(count(events, "Held")).toBe(0)
		check(convoy.Studs < studs, "stopped by a friend")
	end)

	test("a broken wagon leaves a sack for who stands there alone", function()
		local state = war()
		local convoy = send(state, 1)
		run(state, 6)
		local x, z = Caravans.PlaceOf(state, convoy, 1)
		local x2, z2 = Caravans.PlaceOf(state, convoy, 2)
		local events = Caravans.Break(state, convoy.Wagons[1].Id, 2)
		expect(count(events, "Broken")).toBe(1)
		expect(#Caravans.Break(state, 999, 2)).toBe(0)
		expect(#convoy.Wagons).toBe(Config.Wagons - 1)
		expect(#state.Sacks).toBe(1)
		local nx, nz = Caravans.PlaceOf(state, convoy, 1)
		check(math.abs(nx - x2) + math.abs(nz - z2) < 0.01, "the next wagon jumped")
		local gold = state.Sacks[1].Gold
		run(state, 3, { unit(1, x, z), unit(2, x, z) })
		expect(#state.Sacks).toBe(1)
		run(state, 3, { unit(2, x, z) })
		expect(#state.Sacks).toBe(0)
		expect(Caravans.Side(state, 2).Gold).toBe(gold)
		expect(Caravans.Side(state, 2).Raided).toBe(gold)
		expect(Caravans.Side(state, 1).Lost).toBe(1)
	end)

	test("the last wagon that breaks ends the convoy, wherever on its way it is", function()
		for _, seconds in { 0.4, 6, 24, 34, 50 } do
			local state = war()
			local convoy = send(state, 1)
			run(state, seconds)
			for _ = 1, Config.Wagons do
				check(#convoy.Wagons > 0, `it is home after {seconds} s already`)
				Caravans.Break(state, convoy.Wagons[1].Id, 2)
				run(state, 0.4)
			end
			expect(#state.Convoys).toBe(0)
			for _, sack in state.Sacks do
				check(sack.X == sack.X and math.abs(sack.X) < 2000, "a sack nowhere")
			end
		end
	end)

	test("one's own sack can be saved, and an old one is gone", function()
		local state = war()
		local convoy = send(state, 1)
		run(state, 6)
		local x, z = Caravans.PlaceOf(state, convoy, 1)
		Caravans.Break(state, convoy.Wagons[1].Id, 2)
		local gold = state.Sacks[1].Gold
		run(state, 3, { unit(1, x, z) })
		expect(Caravans.Side(state, 1).Gold).toBe(gold)
		expect(Caravans.Side(state, 1).Raided).toBe(0)
		Caravans.Break(state, convoy.Wagons[1].Id, 2)
		run(state, Config.Sack.Stay + 1)
		expect(#state.Sacks).toBe(0)
	end)

	test("wagons are worth more on the way home", function()
		local state = war()
		local convoy = send(state, 1)
		local out = Caravans.Load(convoy, convoy.Wagons[1])
		run(state, Caravans.Seconds(Caravans.Side(state, 1), "Harrowmead") / 2 + Config.MarketSeconds)
		expect(convoy.Leg).toBe("Home")
		check(Caravans.Load(convoy, convoy.Wagons[1]) > out * 2, "nothing gained")
	end)

	test("beside their golem wagons are quicker", function()
		local function after(golem)
			local state = war()
			local convoy = send(state, 1)
			for _ = 1, 40 do
				local x, z = Caravans.PlaceOf(state, convoy, 1)
				Caravans.Step(state, if golem then { unit(1, x, z, true) } else {}, STEP)
			end
			return convoy.Studs
		end
		check(after(true) < after(false), "no quicker")
	end)

	test("a war ends at its goal, or with its time, and then nothing happens any more", function()
		local state = war()
		Caravans.Side(state, 1).Gold = Config.Goal
		local events = run(state, 1)
		expect(count(events, "Over")).toBe(1)
		expect(state.Winner).toBe(1)
		check(Caravans.Send(state, 1, "Harrowmead") == nil, "sent after the end")
		state = war()
		events = run(state, Config.Length + 1)
		expect(count(events, "Over")).toBe(1)
		expect(state.Winner).toBeNil()
	end)

	test("who leaves takes the wagons along", function()
		local state = war()
		send(state, 1)
		send(state, 2)
		Caravans.Leave(state, 1)
		expect(#state.Convoys).toBe(1)
		run(state, 10)
		expect(#state.Sides).toBe(1)
	end)

	test("squads can cut a convoy off", function()
		local state = war()
		local convoy = send(state, 1, "Hoarhold")
		local x, z, seconds = Caravans.CutOff(state, convoy, 200, 0, 14)
		check(seconds < Config.LookAhead, "never")
		run(state, seconds)
		local wx, wz = Caravans.PlaceOf(state, convoy, 1)
		check(math.sqrt((wx - x) ^ 2 + (wz - z) ^ 2) < Config.Pace * 1.5, "it is somewhere else by then")
	end)

	-- Three squads a side that walk 14 studs a second and strike for 18 a second, as long as they live. `plays`: the player's are
	-- led as well as the computer's; otherwise the player only sends wagons.
	local function wholeWar(plays)
		local state = Caravans.New()
		local me = Caravans.Join(state, 1, "Ann", 0, 0, Config.Markets)
		local foe = Caravans.JoinComputer(state, -20)
		local squads, wagons = {}, {}
		for index = 1, 6 do
			local home = if index <= 3 then me else foe
			squads[index] =
				{ Id = index, Side = home.Id, X = home.X, Z = home.Z, Health = 200, Back = 0, Goal = home, Home = home }
		end
		local think = 0
		local function near(a, b)
			return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
		end
		while not state.Over do
			if state.Clock >= think then
				think = state.Clock + Config.Think
				for _, side in { me, foe } do
					local list = {}
					for _, squad in squads do
						if squad.Side == side.Id and squad.Health > 0 then
							table.insert(list, squad)
						end
					end
					if side == foe or plays then
						for _, wish in Caravans.Think(state, side.Id, list, 14) do
							squads[wish.Squad].Goal = wish
						end
					else
						Caravans.Send(state, side.Id, "Harrowmead")
					end
				end
			end
			local living, places = {}, {}
			for _, convoy in state.Convoys do
				for index, wagon in convoy.Wagons do
					local x, z = Caravans.PlaceOf(state, convoy, index)
					wagons[wagon.Id] = wagons[wagon.Id] or Config.Wagon.Health
					if convoy.Leg ~= "Market" then
						table.insert(places, { Id = wagon.Id, Side = convoy.Side, X = x, Z = z })
					end
				end
			end
			for _, squad in squads do
				if squad.Health <= 0 then
					squad.Back -= STEP
					if squad.Back <= 0 then
						squad.X, squad.Z, squad.Health, squad.Goal = squad.Home.X, squad.Home.Z, 200, squad.Home
					end
					continue
				end
				local far = near(squad, squad.Goal)
				if far > 1 then
					local step = math.min(far, 14 * STEP)
					squad.X, squad.Z =
						squad.X + (squad.Goal.X - squad.X) / far * step, squad.Z + (squad.Goal.Z - squad.Z) / far * step
				end
				local struck = false
				for _, other in squads do
					if not struck and other.Side ~= squad.Side and other.Health > 0 and near(other, squad) < 16 then
						other.Health -= 18 * STEP
						struck = true
					end
				end
				for _, wagon in places do
					if wagon.Side ~= squad.Side and near(wagon, squad) < Config.Wagon.Reach then
						squad.Health -= Config.Wagon.Damage / Config.Wagon.Every * STEP
						if not struck then
							struck = true
							wagons[wagon.Id] -= 18 * STEP
							if wagons[wagon.Id] <= 0 then
								Caravans.Break(state, wagon.Id, squad.Side)
							end
						end
					end
				end
				if squad.Health <= 0 then
					squad.Back = 20
				end
				table.insert(living, squad)
			end
			Caravans.Step(state, living, STEP)
		end
		return state, me, foe
	end
	local function told(state, me, foe)
		return `{math.floor(state.Clock)} s, {me.Gold} gold ({me.Raided} raided) to {foe.Gold} ({foe.Raided} raided), wagons lost {me.Lost} and {foe.Lost}`
	end

	test("whole wars: somebody wins, and both are raided", function()
		local state, me, foe = wholeWar(true)
		print("    both led: " .. told(state, me, foe))
		check(state.Winner ~= nil, "nobody won")
		check(state.Clock > 180, `over after {state.Clock} s`)
		check(me.Lost > 0 and foe.Lost > 0, "nobody was raided")
	end)

	test("who only sends wagons is raided and loses", function()
		local state, me, foe = wholeWar(false)
		print("    player only sends: " .. told(state, me, foe))
		check(foe.Raided > 0, "the computer never raids")
		check(state.Winner == foe.Id, "no need to play")
	end)
end
