--!nonstrict
-- The warlord's mind and the wars over the kingdoms (WAR.md): two warlords play whole matches against each other, and one of them
-- a player who only does the simplest things.
return function(h)
	local test, check = h.test, h.check
	local Config = h.load("Config/Modes/Kingdoms")
	local Lone = h.load("Config/Modes/Warlord")
	local Realms = h.load("Sim/War/Realms")
	local Land = h.load("World/Land")
	local WarConfig = h.load("Config/WarConfig")
	local WarSim = h.load("Sim/WarSim")
	local Warlord = h.load("Sim/War/Warlord")
	local DT = WarConfig.StepSeconds
	local MOVES = WarConfig.Golem.Moves

	local function with(mind, health)
		local numbers = table.clone(Config.Lord)
		numbers.Mind, numbers.Health = table.clone(Config.Lord.Mind), health or Config.Lord.Health
		for key, value in mind do
			numbers.Mind[key] = value
		end
		return numbers
	end
	-- Somebody who knows what they are doing, and somebody who plays for the first time
	local KEEN = with({ ThinkEvery = 3, Dare = 1.15, Speed = 30, Pause = 6.5 }, 1100)
	local NOVICE = with({ ThinkEvery = 15, Dare = 1.3, Speed = 30, Pause = 14 }, 1100)

	local function new(seed)
		return WarSim.New(function()
			seed = (seed * 48271) % 2147483647
			return seed / 2147483647
		end)
	end
	local function side(war, team, start, numbers)
		local id = WarSim.WildId(war)
		WarSim.AddSide(war, id, { Name = `Team {team}`, Team = team, Color = "Red", Supplies = numbers.Supplies })
		local body = WarSim.AddBody(war, {
			Side = id,
			Kind = "Golem",
			Name = `Lord {team}`,
			X = start.X,
			Z = start.Z,
			Radius = WarConfig.Golem.Radius,
			Health = numbers.Health,
		})
		for index, kind in numbers.Squads do
			WarSim.AddSquad(war, id, kind, start.X + index * 14, start.Z + 20)
		end
		return Warlord.New(id, body.Id, start.X, start.Z, numbers.Mind), body
	end
	-- What ModeService and the mode do for the golem of a warlord
	local function lead(war, lord, body, state)
		state.Ready = state.Ready or {}
		if state.Blow and war.Clock >= state.Blow.At then
			local blow, move = state.Blow, MOVES[state.Blow.Move]
			state.Blow = nil
			if not body.Down then
				WarSim.Strike(war, lord.Side, blow.X, blow.Z, move.Radius, move.Squads, "Squads")
				WarSim.Strike(war, lord.Side, blow.X, blow.Z, move.Radius, move.Bodies, "Bodies")
			end
		end
		if body.Down then
			state.UpAt = state.UpAt or war.Clock + WarConfig.Golem.DownSeconds
			if war.Clock >= state.UpAt then
				state.UpAt = nil
				WarSim.RaiseBody(war, body.Id, body.Most * WarConfig.Golem.UpShare)
			end
		else
			local dx, dz = lord.GoX - body.X, lord.GoZ - body.Z
			local far = math.sqrt(dx * dx + dz * dz)
			if far > 4 then
				local go = math.min(1, lord.Numbers.Speed * DT / far)
				WarSim.MoveBody(war, body.Id, body.X + dx * go, body.Z + dz * go)
			end
			if war.Clock - body.HurtAt > WarConfig.Golem.HealAfter then
				body.Health = math.min(body.Most, body.Health + WarConfig.Golem.HealPerSecond * DT)
			end
		end
		local blow = Warlord.Step(war, lord, state.Ready)
		if blow then
			state.Ready[blow.Move] = war.Clock + MOVES[blow.Move].Cooldown
			state.Blow = { At = war.Clock + MOVES[blow.Move].WindUp, Move = blow.Move, X = blow.X, Z = blow.Z }
		end
	end
	local function match(seed, one, two)
		local war = new(seed)
		Realms.Lay(war)
		local a, bodyA = side(war, 1, Config.Starts[1], one)
		local b, bodyB = side(war, 2, Config.Starts[2], two)
		local stateA, stateB = {}, {}
		local holds, since, taken, downs, most = nil, 0, 0, 0, 0
		while war.Clock < Config.Seconds do
			lead(war, a, bodyA, stateA)
			lead(war, b, bodyB, stateB)
			for _, event in WarSim.Step(war, DT) do
				if event.Kind == "PlaceTaken" then
					taken += 1
				elseif event.Kind == "BodyDown" then
					downs += 1
				end
			end
			local count = 0
			for _ in war.Squads do
				count += 1
			end
			most = math.max(most, count)
			local lost = Realms.Gems(war)
			if lost then
				return {
					Won = if lost == bodyA then 2 else 1,
					How = "Gem",
					At = war.Clock,
					Taken = taken,
					Downs = downs,
					Most = most,
				}
			end
			local leads = nil
			for team = 1, 2 do
				if Realms.Held(war, team) >= Config.Win then
					leads = team
				end
			end
			if leads ~= holds then
				holds, since = leads, war.Clock
			elseif holds and war.Clock - since >= Config.WinHold then
				return { Won = holds, How = "Held", At = war.Clock, Taken = taken, Downs = downs, Most = most }
			end
		end
		return {
			Won = 0,
			How = "Time",
			At = war.Clock,
			Taken = taken,
			Downs = downs,
			Most = most,
			A = Realms.Held(war, 1),
			B = Realms.Held(war, 2),
		}
	end

	test("both teams begin on dry, open ground", function()
		for _, start in Config.Starts do
			check(Land.IsInside(start.X, start.Z), "outside of the land")
			check(Land.TravelAt(start.X, start.Z) > 1, `{start.X}, {start.Z} is wet`)
		end
	end)

	test("matches between equals are won by both sides, in time", function()
		local won = { [0] = 0, 0, 0 }
		for seed = 1, 6 do
			local result = match(seed * 77, KEEN, KEEN)
			won[result.Won] += 1
			print(
				`  {result.How} {result.Won} at {math.floor(result.At)} s: {result.Taken} taken, {result.Downs} golems down, {result.Most} squads {result.A or ""} {result.B or ""}`
			)
			check(result.Taken >= 5, "nobody takes anything")
			check(result.At > 200, "over too soon")
		end
		check(won[1] > 0 and won[2] > 0, `the start decides: {won[1]} to {won[2]}`)
	end)

	test("a beginner beats the warlord more often than not, but not always", function()
		local won = 0
		for seed = 1, 8 do
			won += if match(seed * 131, NOVICE, Config.Lord).Won == 1 then 1 else 0
		end
		print(`  {won} of 8`)
		check(won >= 4 and won <= 7, `{won} of 8`)
	end)

	-- Rival warlord, against somebody who plays like the warlord of the other war, or does nothing at all
	local function lone(seed, plays)
		local war = new(seed)
		local lord, body = side(war, 2, Config.Starts[2], Lone.Lord)
		local owners = {}
		for _, id in Lone.Holds do
			owners[id] = lord.Side
		end
		Realms.Lay(war, owners)
		local player, own = side(war, 1, Config.Starts[1], KEEN)
		-- A player goes for the golem himself
		local state, his, since, downs = {}, {}, nil, 0
		while war.Clock < 15 * 60 do
			local more = math.min(Lone.GrowthMost, Lone.Growth * war.Clock / 60) + Lone.Lord.Extra
			WarSim.Give(war, lord.Side, more * DT / 60)
			lead(war, lord, body, his)
			if plays then
				lead(war, player, own, state)
			end
			for _, event in WarSim.Step(war, DT) do
				downs += if event.Kind == "BodyDown" then 1 else 0
			end
			local lost = Realms.Gems(war)
			if lost then
				return lost == body, war.Clock, `gemstone, {downs} down`
			end
			since = if Realms.Held(war, 2) >= Lone.Loses then since or war.Clock else nil
			if since and war.Clock - since >= Lone.LosesHold then
				return false, war.Clock, `he holds six, {downs} down`
			end
		end
		return nil, war.Clock, `nobody: {Realms.Held(war, 1)} to {Realms.Held(war, 2)}, {downs} down`
	end
	test("whoever does nothing loses to the warlord, but not at once", function()
		local won, at, how = lone(5, false)
		print(`  {won} at {math.floor(at)} s, {how}`)
		check(won == false, "he never wins")
		check(at > 180, "too soon")
	end)
	test("the warlord of the lone war can be held off", function()
		for seed = 1, 2 do
			local won, at, how = lone(seed * 31, true)
			print(`  {won} at {math.floor(at)} s, {how}`)
			check(won ~= false or at > 300, "no chance")
		end
	end)
end
