--!nonstrict
-- The mode Hordes: the rules of a night, and how towns of different sizes hold.
-- CAVERNS: on
return function(h)
	local BoardingSim = h.load("Sim/BoardingSim")
	local CityConfig = h.load("Config/CityConfig")
	local Hordes = h.load("Config/Modes/Hordes")
	local HordesNight = h.load("Sim/War/HordesNight")
	local HordesTown = h.load("Sim/War/HordesTown")
	local KingdomMaker = h.load("Sim/KingdomMaker")
	local WarConfig = h.load("Config/WarConfig")
	local WarSim = h.load("Sim/WarSim")
	local check, expect, test = h.check, h.expect, h.test
	local DT = 0.2
	local ME = 7

	local function dice(seed)
		return function()
			seed = (seed * 48271) % 2147483647
			return seed / 2147483647
		end
	end

	-- A night with one golem. army: soldiers in its barracks
	local function begin(state, level, seed, army)
		local war = WarSim.New(dice(seed), Hordes.Kinds)
		local night = HordesNight.new(war, level, 1, dice(seed + 1))
		WarSim.AddSide(war, ME, { Name = "Me", Team = 1, Color = "Blue", Supplies = 0 })
		WarSim.SetTroops(war, ME, Hordes.Troops)
		local stand, golem = Hordes.Stand, WarConfig.Golem
		local body = WarSim.AddBody(war, {
			Side = ME,
			Kind = "Golem",
			Name = "Me",
			X = stand.X,
			Z = stand.Z,
			Radius = golem.Radius,
			Health = golem.Health,
		})
		HordesNight.Join(night, ME, body.Id, state, army or {}, 12)
		return night, war, body
	end

	-- Plays it as a player of little skill would: squads stay with the golem, more are called, it stomps when somebody is near
	-- `crowd`: whoever waits inside is called at once, every 40 seconds, and stays where it comes out
	-- `slow`: seconds a beginner lets pass before the next stomp; and calls squads only twice a minute
	local function play(night, war, body, stomps, squads, seconds, slow, crowd)
		local move = WarConfig.Golem.Moves.Stomp
		local seen = { Most = 0, Kinds = {}, Downs = 0 }
		local stompAt, upAt, callAt = 0, 0, 0
		local troops = war.Sides[ME].Troops
		local took = os.clock()
		while night.Phase ~= "Dawn" and night.Phase ~= "Lost" and night.Clock < (seconds or 900) do
			local events = WarSim.Step(war, DT)
			if body.Down then
				if upAt == 0 then
					upAt = night.Clock + WarConfig.Golem.DownSeconds
					seen.Downs += 1
				elseif night.Clock >= upAt then
					upAt = 0
					WarSim.RaiseBody(war, body.Id, body.Most * WarConfig.Golem.UpShare)
				end
			elseif stomps and night.Clock >= stompAt then
				local near, bodies = WarSim.Near(war, body.X, body.Z, move.Radius, 1)
				if #near + #bodies > 0 or #night.Golems[ME].Town.Foes > 0 then
					stompAt = night.Clock + (slow or move.Cooldown)
					WarSim.Strike(war, ME, body.X, body.Z, move.Radius, move.Squads, "Squads")
					WarSim.Strike(war, ME, body.X, body.Z, move.Radius, move.Bodies, "Bodies")
					table.insert(
						events,
						{ Kind = "Stomp", Side = ME, Body = body.Id, X = body.X, Z = body.Z, Amount = move.Radius }
					)
				end
			end
			if squads and night.Clock >= callAt then
				callAt = night.Clock
					+ (if crowd and WarSim.CountTroops(war, ME) == 0 then 40 elseif slow and not crowd then 20 else 2)
				-- Troops that wait inside the golem cost nothing
				local kind = nil
				for _, name in WarConfig.Trained do
					kind = if kind == nil and (troops[name] or 0) > 0 then name else kind
				end
				local new = nil
				if kind then
					new = WarSim.Recruit(war, ME, kind)
				end
				if new and not crowd then
					WarSim.Order(war, ME, { new.Id }, { Do = "Defend", Body = body.Id })
				end
			end
			HordesNight.Step(night, DT, events)
			local alive = #night.Rams + #night.Golems[ME].Town.Foes
			for _, squad in war.Squads do
				alive += if squad.Side == night.Wild then WarSim.Men(squad) else 0
			end
			seen.Most = math.max(seen.Most, alive)
			for _, event in night.Events do
				seen.Kinds[event.Kind] = (seen.Kinds[event.Kind] or 0) + 1
			end
			table.clear(night.Events)
		end
		seen.Step = (os.clock() - took) / (night.Clock / DT) * 1000
		return seen
	end

	local TOWNS = {
		{
			Name = "12 buildings",
			Make = function()
				return KingdomMaker.Rival(-5, "Small", 12, dice(5))
			end,
		},
		{
			Name = "50 buildings",
			Make = function()
				return KingdomMaker.Rival(-6, "Middle", 50, dice(6))
			end,
		},
		{
			Name = "finished",
			Make = function()
				return KingdomMaker.Finished(-7, "Finished")
			end,
		},
	}
	for _, town in TOWNS do
		test(`the first night over a town of {town.Name}: easily won, and lost by doing nothing`, function()
			-- As a real night begins: three squads are out, and the golem stands turned. All of these nights are lost as this is
			-- written; one may be won, so that another machine's last digits do not decide
			local lost, idle = 0, 6
			for seed = 1, idle do
				local state = town.Make()
				local night, war, body = begin(state, 1, seed * 101, state.Army)
				local golem = night.Golems[ME]
				golem.Yaw, golem.Scale = math.rad(Hordes.Turn - 90), Hordes.Field.Golem
				for _, kind in WarConfig.Start.Squads do
					war.Sides[ME].NextOut = 0
					check(WarSim.Recruit(war, ME, kind) ~= nil, "a squad stayed inside")
				end
				play(night, war, body, false, false)
				lost += if night.Phase == "Lost" then 1 else 0
				check(night.Clock > 100, `it was over after {night.Clock} seconds`)
			end
			check(lost >= idle - 1, `{lost} of {idle} nights were lost by doing nothing`)

			local won = town.Make()
			local night, war, body = begin(won, 1, 101, won.Army)
			local seen = play(night, war, body, true, true)
			print(
				string.format(
					"%s: %s after %d s, %d beaten, at most %d alive, a step %.2f ms",
					town.Name,
					night.Phase,
					night.Clock,
					night.Beaten,
					seen.Most,
					seen.Step
				)
			)
			expect(night.Phase).toBe("Dawn")
			expect(night.Wave).toBe(#Hordes.Waves)
			check(night.Clock < 400, `it took {night.Clock} seconds`)
			check(seen.Most <= Hordes.MostAlive + 3, `{seen.Most} alive`)
			for _, squad in war.Squads do
				check(squad.Side == ME, "a creature stayed after dawn")
			end
			expect(next(war.Places)).toBe(nil)
			local spoils = HordesNight.Spoils(night, won)
			check((spoils.Gems or 0) >= 1 and (spoils.Stone or 0) >= 1, "nothing won")
		end)
	end

	for _, crowd in { false, true } do
		test(
			`a beginner who stomps every ten seconds wins the first night over most towns{if crowd
				then ", all men out at once"
				else ""}`,
			function()
				local won, all = 0, 0
				for _, town in TOWNS do
					local line = ""
					for seed = 1, 4 do
						local state = town.Make()
						local night, war, body = begin(state, 1, seed * 131, state.Army)
						play(night, war, body, true, true, nil, 10, crowd)
						all += 1
						won += if night.Phase == "Dawn" then 1 else 0
						line ..= ` {night.Phase}@{night.Wave}`
					end
					print(`{town.Name}:{line}`)
				end
				check(won >= all * 0.75, `{won} of {all}`)
			end
		)
	end

	test("towers and walls hold them up", function()
		local function hold(bare)
			local total, beaten = 0, 0
			for seed = 1, 2 do
				local state = KingdomMaker.Rival(-6, "Middle", 50, dice(6))
				if bare then
					for index = #state.Buildings, 1, -1 do
						local config = CityConfig[state.Buildings[index].Kind]
						if config.Group == "Defence" or config.Defence then
							table.remove(state.Buildings, index)
						end
					end
				end
				local night, war, body = begin(state, 1, seed * 77, state.Army)
				play(night, war, body, false, false)
				total += night.Clock
				beaten += night.Beaten
			end
			return total, beaten
		end
		local with, more = hold(false)
		local without, fewer = hold(true)
		check(with > without + 20, `{with} seconds with them, {without} without`)
		check(more > fewer * 1.5, `{more} beaten with them, {fewer} without`)
	end)

	local function small()
		return KingdomMaker.Rival(-5, "Small", 12, dice(5))
	end

	test("later nights are harder", function()
		local state = small()
		local one = begin(state, 1, 5)
		local four = begin(state, 4, 5)
		local function men(night)
			local sum = 0
			for _, coming in HordesNight.Muster(night, 5) do
				sum += coming.Men
			end
			return sum
		end
		check(men(four) > men(one) * 1.4, `{men(four)} after {men(one)}`)
	end)

	test("soldiers who hold a burrow shut it", function()
		local night, war, body = begin(small(), 1, 9)
		night.Wave = 2 -- the next one opens the east
		body.Safe = true
		local shut, late = false, 0
		local hole = Hordes.Holes[2].At
		for _ = 1, 300 do
			local events = WarSim.Step(war, DT)
			HordesNight.Step(night, DT, events)
			for _, event in night.Events do
				if event.Kind == "Open" then
					-- Enough of them that nobody gets by
					for _ = 1, 6 do
						local squad = WarSim.AddSquad(war, ME, "Spears", hole.X, hole.Z)
						WarSim.Order(war, ME, { squad.Id }, { Do = "Capture", Place = "Burrow2" })
					end
				elseif event.Kind == "Shut" then
					shut = true
					expect(event.Count).toBe(2)
				elseif event.Kind == "Out" and shut and event.Z < -100 then
					late += 1
				end
			end
			table.clear(night.Events)
		end
		check(shut, "it stayed open")
		expect(late).toBe(0)
	end)

	test("a golem turns its side to them", function()
		local right = HordesNight.SideOf(1, 0, 0)
		check(right.X > 0.99, "east is right of who looks north")
		local turned = HordesNight.SideOf(1, 0, math.pi)
		check(turned.X < -0.99, "and left of who looks south")
	end)

	test("what is on a golem comes through the wire", function()
		local state = small()
		local town = HordesTown.new(state, {}, dice(3))
		HordesTown.Climb(town, "Gnawer", 30, { X = 1, Y = 0, Z = 0 })
		HordesTown.Climb(town, "Breaker", 100, { X = -1, Y = 0, Z = 0 })
		for _ = 1, 60 do
			HordesTown.Step(town, false, 0.1)
		end
		local seen = HordesTown.Read(HordesTown.Pack(town))
		expect(#seen >= #town.Foes).toBe(true)
		for index, foe in town.Foes do
			expect(seen[index].Id).toBe(foe.Id)
			expect(seen[index].Kind).toBe(foe.Kind)
			expect(seen[index].Node).toBe(foe.Node)
			expect(seen[index].Guard).toBe(false)
			expect(seen[index].To).toBe(foe.To)
		end
		expect(#HordesTown.Read(HordesTown.Pack(HordesTown.new(state, {}, dice(3))))).toBe(0)
	end)

	test("people mend between waves", function()
		local state = small()
		local town = HordesTown.new(state, {}, dice(3))
		local id = HordesTown.Batter(town, 5, false)
		check(id ~= nil, "nothing to hit")
		local hit
		for _, building in state.Buildings do
			hit = if building.Id == id then building else hit
		end
		check(hit.Health < 1, "it stood")
		for _ = 1, 600 do
			HordesTown.Mend(town, 0.1)
		end
		expect(hit.Health).toBe(1)
	end)

	test("a stomp shakes off climbers", function()
		local town = HordesTown.new(small(), {}, dice(11))
		for _ = 1, 40 do
			HordesTown.Climb(town, "Gnawer", 30, { X = 1, Y = 0, Z = 0 })
		end
		HordesTown.Stomp(town)
		check(town.Beaten > 4 and town.Beaten < 25, `{town.Beaten} of 40 fell`)
		-- Also those inside, who are at the gemstone
		local foe = town.Foes[1]
		foe.Climbing, foe.Node = 0, BoardingSim.Node("Chest", 1)
		local before = foe.Health
		HordesTown.Stomp(town)
		check(foe.Health < before and foe.Dazed > 0, "a stomp does nothing inside")
	end)
end
