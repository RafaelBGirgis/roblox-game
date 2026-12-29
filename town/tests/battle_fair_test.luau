--!nonstrict
-- How fair Battle Isle is to somebody new: the rules that decide it, and many rounds of a simple model of such a player
-- against two stone giants, under the old rules and the new ones.
--
-- The model is a model and not real players. It uses the real numbers and the real rules that are pure (courage, damage,
-- cooldowns, who may go for whom, how long a blow is announced, how often rocks are thrown at a player, and all of the
-- soldiers' fight in BoardingSim), and stands in for everything that needs bodies with a few numbers of its own, which
-- are in MODEL below: walking takes a fixed time, a shove that is not braced sends the player out of reach of the ropes
-- and sometimes off the isle, and a share of thrown rocks miss. The new player reacts in 1.2 seconds, walks to a giant,
-- sends soldiers whenever the ropes are ready, braces half of the big blows that are announced in time, and never
-- attacks. What it shows is the direction and the size of a change, not the share of rounds real players will win.
return function(h)
	local BattleSim = h.load("Sim/BattleSim")
	local BattleConfig = h.load("Config/BattleConfig")
	local BoardingSim = h.load("Sim/BoardingSim")
	local BoardingConfig = h.load("Config/BoardingConfig")
	local KingdomMaker = h.load("Sim/KingdomMaker")
	local expect, test, check = h.expect, h.test, h.check
	local RULES = BattleConfig.Rules
	local RIVALS = RULES.Rivals

	-- Rules -------------------------------------------------------------------------------------------------------

	test("only one stone giant goes for a player at a time, and hands over after a pause", function()
		local rule = RIVALS.PlayerClaim
		check(BattleSim.MayGoFor(nil, -10, 0), "nobody has them yet")
		local claim = BattleSim.GoFor(nil, -10, 100)
		check(BattleSim.MayGoFor(claim, -10, 100 + rule.Seconds - 0.1), "the one who has them goes on")
		check(not BattleSim.MayGoFor(claim, -11, 100 + rule.Seconds - 0.1), "nobody else meanwhile")
		check(not BattleSim.MayGoFor(claim, -10, 100 + rule.Seconds), "its time is up")
		check(not BattleSim.MayGoFor(claim, -11, 100 + rule.Seconds + rule.Pause - 0.1), "a pause for the player")
		check(BattleSim.MayGoFor(claim, -11, 100 + rule.Seconds + rule.Pause), "the next one")
		check(BattleSim.MayGoFor(claim, -10, 100 + rule.Seconds + rule.Pause), "or the same again")
		expect(BattleSim.GoFor(claim, -10, 105)).toBe(claim) -- going on does not make it longer
		local early = BattleSim.LetGo(claim, -10, 110)
		check(not BattleSim.MayGoFor(early, -10, 111) and not BattleSim.MayGoFor(early, -11, 111), "let go: the pause")
		check(BattleSim.MayGoFor(early, -11, 110 + rule.Pause), "and then the next one")
		expect(BattleSim.LetGo(claim, -11, 110)).toBe(claim) -- somebody else's claim is not theirs to end
		check(rule.Seconds >= 10 and rule.Pause >= 3, "long enough to be felt")
	end)

	test("a big blow at a player is announced in time to read and brace; nothing changes between giants", function()
		for _, level in { 0, 0.5, 1 } do
			local usual = RIVALS.Warning[1] + (RIVALS.Warning[2] - RIVALS.Warning[1]) * level
			expect(BattleSim.RivalWarning(level, true, true)).toBe(RIVALS.PlayerWarning)
			expect(BattleSim.RivalWarning(level, false, true)).toBe(usual)
			expect(BattleSim.RivalWarning(level, true, false)).toBe(usual)
			expect(BattleSim.RivalWarning(level, false, false)).toBe(usual)
		end
		check(RIVALS.PlayerWarning >= 1.2, "time to read six words and press a key")
		check(RIVALS.PlayerWarning >= RULES.Stomp.WindUp, "a stomp's wind-up fits into it")
		check(RULES.BraceHint.ShowSeconds >= RIVALS.PlayerWarning, "the hint stays until the blow lands")
	end)

	test("the hint to brace comes back until three blows were taken braced", function()
		expect(RULES.BraceHint.Braces).toBe(3)
		check(BattleSim.WantsBraceHint(2, false), "two are not enough")
		check(not BattleSim.WantsBraceHint(3, false), "three are")
		check(BattleSim.WantsBraceHint(0, false), "and after a knockout the count starts again")
	end)

	test("stone giants throw at a player far less often, and fewer rocks", function()
		check(BattleSim.MayVolleyAtPlayer(nil, 5), "the first volley")
		check(not BattleSim.MayVolleyAtPlayer(5, 5 + RIVALS.PlayerVolleySeconds - 0.1), "not again so soon")
		check(BattleSim.MayVolleyAtPlayer(5, 5 + RIVALS.PlayerVolleySeconds), "after a while")
		check(RIVALS.PlayerVolleySeconds >= 2 * RULES.Volley.Cooldown, "far less often than they could")
		check(RIVALS.PlayerShots <= RULES.Volley.MostShots / 2, "and at most half a volley")
	end)

	test("the giants' own fight does not hurt a player who stands near", function()
		expect(RIVALS.StrayShare).toBe(0)
		expect(BattleSim.RockShare(true, true, false)).toBe(0) -- a rock meant for another giant
		expect(BattleSim.RockShare(true, true, true)).toBe(1) -- the giant who goes for them
		expect(BattleSim.RockShare(true, false, false)).toBe(1) -- giants hit each other as ever
		expect(BattleSim.RockShare(false, true, false)).toBe(1) -- players hit each other as ever
		expect(BattleSim.RockShare(false, false, false)).toBe(1)
	end)

	test("a shove of a giant who goes for another one passes a player by", function()
		local function hits(goesFor, byRival)
			return BattleSim.ShoveHits({
				{ Distance = 12, Share = BattleSim.RockShare(byRival, false, false) }, -- another giant
				{ Distance = 5, Share = BattleSim.RockShare(byRival, true, goesFor) }, -- a player, nearer
			})
		end
		expect(hits(false, true)).toBe(1) -- meant for the giant behind the player, and it lands there
		expect(hits(true, true)).toBe(2) -- the giant who goes for the player hits them as ever
		expect(hits(false, false)).toBe(2) -- and so does another player: the nearest
		expect(BattleSim.ShoveHits({ { Distance = 5, Share = BattleSim.RockShare(true, true, false) } })).toBe(nil)
		expect(BattleSim.ShoveHits({})).toBe(nil)
	end)

	test("every golem in a round has its own kind of stone", function()
		local kinds = { "Slate", "Clay", "Ember", "Fieldstone", "Crystal" }
		local taken = { "Clay" } -- the player's
		for index = 1, 4 do
			local kind = BattleSim.FreeKind(kinds, taken, (index * 0.37) % 1)
			check(not table.find(taken, kind), `{kind} is taken already`)
			table.insert(taken, kind)
		end
		-- More golems than kinds: the kinds that fewest have
		local sixth = BattleSim.FreeKind(kinds, taken, 0.5)
		table.insert(taken, sixth)
		local count = {}
		for _, kind in taken do
			count[kind] = (count[kind] or 0) + 1
			check(count[kind] <= 2, `{kind} three times`)
		end
		expect(BattleSim.FreeKind(kinds, {}, 0)).toBe("Clay") -- sorted, so the same dice give the same stone
		expect(BattleSim.FreeKind(kinds, {}, 0.999)).toBe("Slate")
		expect(BattleSim.FreeKind({ "Clay" }, { "Clay", "Clay" }, 0.3)).toBe("Clay")
	end)

	-- The model ---------------------------------------------------------------------------------------------------

	local MODEL = {
		Buildings = 25, -- the new player's town; one barracks:
		Army = { Spears = 3, Archers = 2, Climbers = 1 },
		Reaction = 1.2, -- seconds from a warning to a held key
		BraceShare = 0.5, -- of the big blows that are announced in time
		WalkSeconds = 9, -- from a spawn to a giant
		BackSeconds = 3, -- after an unbraced shove, until the ropes reach again
		CloseSeconds = 4, -- a giant, to its new target
		SnapChance = 0.6, -- an unbraced shove tears the player's ropes
		FallChance = 0.08, -- and sends them off the isle
		ShotHits = 0.6, -- share of thrown rocks that hit
		Step = 0.1,
	}
	local OLD = { Claims = false, Warning = false, Volleys = false, Armies = false }
	local NEW = { Claims = true, Warning = true, Volleys = true, Armies = true }
	local PLAYER = 1
	local DEBUG = false

	local function v(x, y, z)
		return { X = x, Y = y, Z = z }
	end

	local function dice(seed)
		local state = seed * 7919 + 13
		return function()
			state = (state * 48271) % 2147483647
			return state / 2147483647
		end
	end

	-- Stone giants' soldiers: as many as BoardingSim gives them now, or two more than the player as it was before.
	local function rivalArmy(buildings, against, new)
		if new then
			return BoardingSim.RivalArmy(buildings, against)
		end
		local rule = BoardingConfig.Rivals
		local size = math.clamp(math.floor(buildings / rule.PerBuildings), rule.Least, rule.Most)
		size = math.min(size, against + 2)
		local climbers, archers = size // 4, size // 3
		return { Spears = size - climbers - archers, Archers = archers, Climbers = climbers }
	end

	local function between(pair, level)
		return pair[1] + (pair[2] - pair[1]) * level
	end

	-- One round. Gives back who won, and what happened to the player.
	local function round(seed, rules)
		local roll = dice(seed)
		local battle = BoardingSim.new(roll)
		local fighters, byId = {}, {}
		local function add(id, name, buildings, army)
			local state = KingdomMaker.Rival(id, name, buildings, roll)
			local view = { TownId = id, Name = name, Courage = 0, MaxCourage = 0, Points = 0, Status = "Fighting" }
			local loadout = BattleSim.Restore(state, view)
			local level = BattleSim.Level(BattleSim.FinishedCount(state))
			local fighter = {
				Id = id,
				State = state,
				View = view,
				Loadout = loadout,
				IsPlayer = id == PLAYER,
				Level = level,
				Power = if id == PLAYER then 1 else between(RIVALS.Power, level),
				Likes = if #loadout.Shots >= 3 and roll() < 0.6 then "Far" else "Near",
				Dealt = 0,
				BackAt = 0,
				Ready = { Shove = 0, Stomp = 0, Volley = 0 },
				MoveAt = 0,
				RetargetAt = 0,
				CloseAt = 0,
				WaveAt = 0,
			}
			table.insert(fighters, fighter)
			byId[id] = fighter
			BoardingSim.Join(
				battle,
				state,
				army or rivalArmy(#state.Buildings, BoardingSim.ArmySize(MODEL.Army), rules.Armies)
			)
			return fighter
		end
		local player = add(PLAYER, "New", MODEL.Buildings, MODEL.Army)
		local size =
			math.clamp(math.floor(MODEL.Buildings * RIVALS.TownShare + 0.5), RIVALS.MinBuildings, RIVALS.MaxBuildings)
		add(-10, "Gravel Greta", size)
		add(-11, "Slate Sam", size)
		BoardingSim.Restart(battle)

		local now = 0
		local claim, volleyAt = nil, nil
		local goal = if roll() < 0.5 then -10 else -11 -- the giant the player walks to
		local nearAt = MODEL.WalkSeconds -- from then on the ropes reach
		local braceReady, bracing = 0, false
		local seen = { Hits = 0, Knockouts = 0, Big = 0, Braced = 0, Volleys = 0 }

		local function up(fighter)
			return fighter.View.Status == "Fighting"
		end

		local function down(fighter, by, points)
			fighter.View.Courage = 0
			fighter.View.Status = "Down"
			local seconds = RULES.DownSeconds * fighter.Loadout.Down
			fighter.BackAt = now + seconds
			fighter.Pending = nil
			BoardingSim.Knockdown(battle, fighter.Id, seconds)
			by.View.Points += points
			if fighter.IsPlayer then
				seen.Knockouts += 1
				bracing = false
			else
				claim = BattleSim.LetGo(claim, fighter.Id, now)
				fighter.Target = nil
			end
		end

		-- One blow or one rock. True when it knocked them out.
		local function strike(from, to, damage, braced)
			if not up(to) then
				return false
			end
			local balance = BattleSim.Underdog(BattleSim.FinishedCount(from.State), BattleSim.FinishedCount(to.State))
			local grid = BattleSim.HitGrid(to.State, v(roll() - 0.5, (roll() - 0.5) * 0.4, roll() - 0.5))
			local hit = BattleSim.ApplyHit(to.State, to.View, damage * from.Power * balance, grid, braced, nil)
			from.Dealt += hit.Amount
			to.Loadout = BattleSim.Refresh(to.State, to.View)
			BoardingSim.Hit(battle, to.Id, grid, hit.Amount)
			if to.IsPlayer and hit.Amount > 0 then
				seen.Hits += 1
			end
			if hit.Broken then
				from.View.Points += RULES.Points.Broken
			end
			if hit.Down then
				down(to, from, RULES.Points.Knockout)
			end
			return hit.Down
		end

		-- Whether the player takes this blow braced. Rivals brace stomps by chance, as they do.
		local function braces(to, move, warning, big)
			if not to.IsPlayer then
				return move == "Stomp" and roll() < between(RIVALS.BraceChance, to.Level)
			end
			if big and warning >= MODEL.Reaction and now >= braceReady and roll() < MODEL.BraceShare then
				braceReady = now + RULES.Brace.Cooldown + 1
				seen.Braced += 1
				return true
			end
			return false
		end

		local function isBig(from, to, move, shots)
			local damage, push = 0, 0
			if move == "Shove" then
				damage, push = BattleSim.ShoveDamage(from.Loadout), RULES.Shove.Push * from.Loadout.Shove
			elseif move == "Stomp" then
				damage, push = BattleSim.StompDamage(from.Loadout, 0.5), RULES.Stomp.Push
			else
				for index, shot in from.Loadout.Shots do
					if shots and index > shots then
						break
					end
					damage += shot.Damage
					push = math.max(push, shot.Push)
				end
			end
			local balance = BattleSim.Underdog(BattleSim.FinishedCount(from.State), BattleSim.FinishedCount(to.State))
			return BattleSim.BigBlow(damage * from.Power * balance, push, to.View.Courage)
		end

		local function land(from, pending)
			local to = pending.To
			if not up(from) or not up(to) then
				return
			end
			local move = pending.Move
			from.Ready[move] = now + BattleSim.Cooldown(from.Loadout, move)
			from.MoveAt = now + between(RIVALS.Pause, from.Level) * (0.7 + 0.7 * roll())
			local braced = braces(to, move, pending.Warning, pending.Big)
			if move == "Shove" then
				local out = strike(from, to, BattleSim.ShoveDamage(from.Loadout), braced)
				if to.IsPlayer and not braced and not out then
					if roll() < MODEL.FallChance then
						down(to, from, RULES.Points.Fall)
					else
						nearAt = math.max(nearAt, now + MODEL.BackSeconds)
						if roll() < MODEL.SnapChance then
							for _, rope in BoardingSim.Ropes(battle) do
								if rope.From == PLAYER or rope.To == PLAYER then
									BoardingSim.Snap(battle, rope.From, rope.To)
								end
							end
						end
					end
				end
			elseif move == "Stomp" then
				BoardingSim.Stomp(battle, from.Id)
				strike(from, to, BattleSim.StompDamage(from.Loadout, 0.5), braced)
			else
				if to.IsPlayer then
					seen.Volleys += 1
				end
				for index, shot in from.Loadout.Shots do
					if pending.Shots and index > pending.Shots then
						break
					end
					if roll() < MODEL.ShotHits and strike(from, to, shot.Damage, braced) then
						break
					end
				end
			end
		end

		local function mayTarget(giant, other)
			return other ~= giant
				and up(other)
				and (not other.IsPlayer or not rules.Claims or BattleSim.MayGoFor(claim, giant.Id, now))
		end

		local function retarget(giant)
			local best, least = nil, math.huge
			for _, other in fighters do
				if mayTarget(giant, other) then
					local crowd = 0
					for _, friend in fighters do
						if friend ~= giant and not friend.IsPlayer and friend.Target == other then
							crowd += 1
						end
					end
					local score = (1 + 0.6 * crowd) * (if other.IsPlayer then 1 else 1.25) * (0.8 + 0.4 * roll())
					if score < least then
						best, least = other, score
					end
				end
			end
			if best ~= giant.Target then
				if giant.Target and giant.Target.IsPlayer then
					claim = BattleSim.LetGo(claim, giant.Id, now)
				end
				giant.CloseAt = now + MODEL.CloseSeconds
			end
			if best and best.IsPlayer and rules.Claims then
				claim = BattleSim.GoFor(claim, giant.Id, now)
			end
			giant.Target = best
			giant.RetargetAt = now + RIVALS.RetargetSeconds * (0.7 + 0.6 * roll())
		end

		local function think(giant)
			local target = giant.Target
			if target == nil or now >= giant.RetargetAt or not mayTarget(giant, target) then
				retarget(giant)
				target = giant.Target
			end
			if target == nil or giant.Pending or now < giant.MoveAt then
				return
			end
			local near = giant.Likes == "Near" and now >= giant.CloseAt
			local boarders = false
			for _, unit in battle.Units do
				boarders = boarders or (unit.On == giant.Id and unit.Status == "Aboard")
			end
			local stompChance =
				math.max(if near then 0.4 else 0, if boarders then BoardingConfig.Rivals.StompChance else 0)
			local move, shots = nil, nil
			if now >= giant.Ready.Stomp and roll() < stompChance * RIVALS.ThinkSeconds * 4 then
				move = "Stomp"
			elseif near and now >= giant.Ready.Shove then
				move = "Shove"
			elseif
				not near
				and now >= giant.Ready.Volley
				and (not target.IsPlayer or not rules.Volleys or BattleSim.MayVolleyAtPlayer(volleyAt, now))
			then
				move = "Volley"
				if target.IsPlayer and rules.Volleys then
					volleyAt, shots = now, RIVALS.PlayerShots
				end
			end
			if move == nil then
				return
			end
			-- A stomp only reaches whoever stands near
			if move == "Stomp" and not near then
				BoardingSim.Stomp(battle, giant.Id)
				giant.Ready.Stomp = now + BattleSim.Cooldown(giant.Loadout, "Stomp")
				giant.MoveAt = now + between(RIVALS.Pause, giant.Level)
				return
			end
			local big = target.IsPlayer and isBig(giant, target, move, shots)
			local warning = if rules.Warning
				then BattleSim.RivalWarning(giant.Level, big, target.IsPlayer)
				else between(RIVALS.Warning, giant.Level)
			if big then
				seen.Big += 1
			end
			giant.Pending =
				{ Move = move, To = target, At = now + warning, Warning = warning, Big = big, Shots = shots }
		end

		-- Stone giants send soldiers to whoever they are close to, as BoardingService does
		local function ropes(giant)
			local side = battle.Sides[giant.Id]
			if now < giant.WaveAt or side == nil then
				return
			end
			giant.WaveAt = now + 1
			local grip = side.Grip
			local target = giant.Target
			if grip and grip.Share >= BoardingConfig.Rivals.HomeFrom then
				BoardingSim.Recall(battle, giant.Id)
			elseif
				target
				and up(target)
				and now >= giant.CloseAt
				and (not target.IsPlayer or now >= nearAt)
				and BoardingSim.AtHome(battle, giant.Id) >= BoardingConfig.Rivals.LeastWave
				and BoardingSim.Board(battle, giant.Id, target.Id, v(roll() - 0.5, 0, roll() - 0.5), nil)
			then
				giant.WaveAt = now + BoardingConfig.WaveSeconds + BoardingConfig.Rivals.PauseSeconds
			end
		end

		local winner = nil
		local steps = math.floor(RULES.RoundSeconds / MODEL.Step + 0.5)
		for step = 1, steps do
			now = step * MODEL.Step
			for _, fighter in fighters do
				if fighter.View.Status == "Down" and now >= fighter.BackAt then
					fighter.View.Status = "Fighting"
					fighter.Loadout = BattleSim.Restore(fighter.State, fighter.View)
					if fighter.IsPlayer then
						nearAt = now + MODEL.WalkSeconds
					else
						fighter.CloseAt = now + MODEL.CloseSeconds
					end
				end
			end
			for _, fighter in fighters do
				if not fighter.IsPlayer and up(fighter) then
					if step % 3 == 0 then
						think(fighter)
					end
					local pending = fighter.Pending
					if pending and now >= pending.At then
						fighter.Pending = nil
						land(fighter, pending)
					end
					ropes(fighter)
				end
			end
			-- The player: sends everybody over whenever the ropes are ready
			if up(player) and now >= nearAt and step % 10 == 0 and up(byId[goal]) then
				BoardingSim.Board(battle, PLAYER, goal, v(-1, 0, 0), nil)
			end
			BoardingSim.Step(battle, MODEL.Step)
			if battle.Winner then
				winner = battle.Winner
				break
			end
		end
		if winner == nil then
			local results = {}
			for _, fighter in fighters do
				table.insert(results, { TownId = fighter.Id, Points = fighter.View.Points, Dealt = fighter.Dealt })
			end
			winner = BattleSim.Winner(results)
		end
		seen.Seconds = now
		seen.Won = winner == PLAYER
		seen.Gem = battle.Winner ~= nil
		if DEBUG then
			local whose = nil
			for id, side in battle.Sides do
				if side.Grip and side.Grip.Share >= 1 then
					whose = id
				end
			end
			print("ROUND", seed, "winner", winner, "gem", battle.Winner, "of", whose, "at", now)
		end
		return seen
	end

	local function many(rules, rounds)
		local total = { Won = 0, Gem = 0, Hits = 0, Knockouts = 0, Big = 0, Braced = 0, Volleys = 0, Seconds = 0 }
		for seed = 1, rounds do
			local seen = round(seed, rules)
			total.Won += if seen.Won then 1 else 0
			total.Gem += if seen.Gem then 1 else 0
			for _, key in { "Hits", "Knockouts", "Big", "Braced", "Volleys", "Seconds" } do
				total[key] += seen[key]
			end
		end
		for key, value in total do
			total[key] = value / rounds
		end
		return total
	end

	test("a model of a new player: about half of the rounds won, far fewer rocks, fewer knockouts", function()
		local rounds = 120
		local before, after = many(OLD, rounds), many(NEW, rounds)
		local function line(name, seen)
			return string.format(
				"%s: won %.0f%%, round %.0f s, hits taken %.1f, volleys at them %.1f, knockouts %.2f, big blows %.1f, braced %.1f",
				name,
				seen.Won * 100,
				seen.Seconds,
				seen.Hits,
				seen.Volleys,
				seen.Knockouts,
				seen.Big,
				seen.Braced
			)
		end
		local noArmies = table.clone(NEW)
		noArmies.Armies = false
		print(line("FAIR new rules, giants' armies as before", many(noArmies, rounds)))
		print(line("FAIR old rules", before))
		print(line("FAIR new rules", after))
		check(after.Won >= 0.3 and after.Won <= 0.7, `about half of the rounds: {after.Won}`)
		check(after.Won > before.Won, `more than before: {before.Won} -> {after.Won}`)
		check(after.Hits <= before.Hits * 0.5, `at most half the hits: {before.Hits} -> {after.Hits}`)
		check(after.Knockouts < before.Knockouts, `fewer knockouts: {before.Knockouts} -> {after.Knockouts}`)
		check(after.Braced >= after.Big * 0.3, `braces a good share of the big blows: {after.Braced} of {after.Big}`)
		check(before.Braced == 0, "under the old rules a warning was too short to react to")
	end)
end
