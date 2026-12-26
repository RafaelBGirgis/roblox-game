--!nonstrict
-- A simulated golem who mines, fights, dodges and brings the haul home. Shared by the tests of the Deep.
return function(h)
	local DeepConfig = h.load("Config/DeepConfig")
	local DeepMap = h.load("Sim/DeepMap")
	local DeepSim = h.load("Sim/DeepSim")
	local PowerConfig = h.load("Config/PowerConfig")
	local check = h.check
	local RULES = DeepConfig.Rules
	local DT = 1 / RULES.StepRate

	local function count(goods)
		return DeepSim.Count(goods)
	end

	-- Every power on this level, or as far as it goes
	local function power(level)
		local result = {}
		for id, config in PowerConfig do
			result[id] = math.min(level, config.MostLevel)
		end
		return result
	end

	local function away(level, x, z, dx, dz, far)
		return DeepMap.IsOpen(level.Map, x + dx * far, z + dz * far)
	end

	-- `skill`: how often a warning is seen in time. Returns what came home, falls, blows taken.
	-- `hunt`: only the guardian counts, from the edge of its hollow until one of the two falls; no way back to the light.
	-- `party`: see DeepSim.Party; the hero calls the rune as soon as a creature is near.
	-- `finish`: on a floor of the endless depths, does what opens the shaft and stops there, or at the first fall.
	local function play(number, strength, skill, minutes, seed, hunt, party, finish)
		local level = DeepSim.NewLevel(number, seed, seed)
		local dice = DeepMap.Dice(seed + 99)
		local miner = DeepSim.NewMiner(1, power(strength), nil, party)
		DeepSim.Enter(level, miner, level.Map.Entry)
		local home, falls, hurts, beaten, seen = {}, 0, 0, 0, {}
		local field, fieldAt, goal = nil, 0, nil
		local guardian = DeepConfig.Levels[number].Boss
		local won = false
		if hunt then
			local arena = level.Map.Arena
			local far = DeepConfig.Boss.Wakes - 20
			local x, z = arena.X, arena.Z
			for turn = 0, 15 do
				local angle = (turn + seed) / 16 * math.pi * 2
				x, z = arena.X + math.cos(angle) * far, arena.Z + math.sin(angle) * far
				if DeepMap.Clear(level.Map, x, z, arena.X, arena.Z) then
					break
				end
			end
			miner.X, miner.Z = x, z
			miner.Safe = false
		end
		local downUntil = nil
		local mostSteps = 0

		local walk
		local function steer(toX, toZ, dt)
			local x, z = miner.X, miner.Z
			walk(toX, toZ, dt)
			if not DeepMap.IsOpen(level.Map, miner.X, miner.Z) then
				-- Cut a corner: back to the middle of the way
				miner.X, miner.Z = DeepMap.Middle(level.Map.Size, DeepMap.CellAt(level.Map.Size, x, z))
			end
		end
		function walk(toX, toZ, dt)
			if DeepMap.Clear(level.Map, miner.X, miner.Z, toX, toZ) then
				local far = math.sqrt((toX - miner.X) ^ 2 + (toZ - miner.Z) ^ 2)
				local step = math.min(far, 46 * dt)
				if far > 0.01 then
					miner.X += (toX - miner.X) / far * step
					miner.Z += (toZ - miner.Z) / far * step
				end
				return
			end
			local cell = DeepMap.CellAt(level.Map.Size, toX, toZ)
			if cell ~= fieldAt then
				field, fieldAt = DeepMap.Field(level.Map, cell, math.huge), cell
			end
			local size = level.Map.Size
			local here = DeepMap.CellAt(size, miner.X, miner.Z)
			local best, lowest = here, field[here] or math.huge
			for _, next in { here - size, here + size, here - 1, here + 1 } do
				if field[next] and field[next] < lowest then
					best, lowest = next, field[next]
				end
			end
			local x, z = DeepMap.Middle(size, best)
			local far = math.max(0.01, math.sqrt((x - miner.X) ^ 2 + (z - miner.Z) ^ 2))
			local step = math.min(far, 46 * dt)
			miner.X += (x - miner.X) / far * step
			miner.Z += (z - miner.Z) / far * step
		end

		for _ = 1, minutes * 60 / DT do
			if downUntil then
				if level.Clock >= downUntil then
					downUntil = nil
					DeepSim.Spill(miner, RULES.StashShare) -- what they never fetch
					for good, amount in miner.Bag do
						home[good] = (home[good] or 0) + amount
					end
					miner.Bag = {}
					miner.Health = miner.Stats.Health
					DeepSim.Enter(level, miner, level.Map.Entry)
				end
			else
				-- Danger first
				local fled = false
				for _, mark in level.Marks do
					if seen[mark.Id] == nil then
						seen[mark.Id] = dice.Range(0, 1) < skill
					end
					if seen[mark.Id] and mark.Speed == 0 and mark.At - level.Clock < mark.Radius / 46 + 0.35 then
						local x, z = miner.X - mark.X, miner.Z - mark.Z
						local along = math.clamp(x * mark.DX + z * mark.DZ, 0, mark.Length)
						local offX, offZ = x - mark.DX * along, z - mark.DZ * along
						local far = math.sqrt(offX * offX + offZ * offZ)
						if far < mark.Radius + 5 then
							if mark.At - level.Clock < 0.2 then
								DeepSim.Dash(level, 1) -- too late to walk
							end
							if far < 0.5 then
								offX, offZ, far = mark.DZ + 0.01, -mark.DX, 1
							end
							local dx, dz = offX / far, offZ / far
							if not away(level, miner.X, miner.Z, dx, dz, 12) then
								dx, dz = -dz, dx
							end
							if away(level, miner.X, miner.Z, dx, dz, 46 * DT) then
								miner.X += dx * 46 * DT
								miner.Z += dz * 46 * DT
							end
							fled = true
							break
						end
					elseif
						seen[mark.Id]
						and mark.Speed > 0
						and math.abs(
								(level.Clock + 0.15 - mark.At) * mark.Speed
									- math.sqrt((miner.X - mark.X) ^ 2 + (miner.Z - mark.Z) ^ 2)
							)
							< 8
					then
						DeepSim.Dash(level, 1)
					end
				end
				if not fled then
					local foe, nearest = nil, 45
					for _, mob in level.Mobs do
						local far = math.sqrt((mob.X - miner.X) ^ 2 + (mob.Z - miner.Z) ^ 2)
						if far < nearest and mob.State ~= "Hide" and mob.State ~= "Sleep" and mob.State ~= "Rise" then
							foe, nearest = mob, far
						end
					end
					local bag = count(miner.Bag)
					if hunt then
						-- What bites at its heels first, then the guardian
						if foe == nil or nearest > 20 then
							foe = nil
							for _, mob in level.Mobs do
								if mob.Kind == guardian and mob.State ~= "Sleep" and mob.State ~= "Rise" then
									foe = mob
									nearest = math.sqrt((mob.X - miner.X) ^ 2 + (mob.Z - miner.Z) ^ 2)
								end
							end
						end
					elseif
						miner.Health < miner.Stats.Health * 0.35
						or (goal == "Heal" and miner.Health < miner.Stats.Health * 0.95)
					then
						goal = "Heal"
						foe = nil
					elseif bag >= miner.Stats.Bag * 0.9 then
						goal = "Bank"
					elseif goal == "Heal" or goal == "Bank" and bag == 0 then
						goal = nil
					end
					if foe and party and nearest < 40 then
						DeepSim.Skill(level, 1)
					end
					if foe then
						local far = math.max(0.01, nearest)
						if nearest < RULES.Hit.Reach + DeepConfig.Mobs[foe.Kind].Radius - 2 then
							DeepSim.Hit(level, 1, (foe.X - miner.X) / far, (foe.Z - miner.Z) / far)
						else
							steer(foe.X, foe.Z, DT)
						end
					elseif hunt then
						steer(level.Map.Arena.X, level.Map.Arena.Z, DT)
					elseif goal then
						local lift = level.Map.Entry
						local shaft = level.Map.Shaft
						if
							shaft
							and (shaft.X - miner.X) ^ 2 + (shaft.Z - miner.Z) ^ 2 < (lift.X - miner.X) ^ 2 + (lift.Z - miner.Z) ^ 2
						then
							lift = shaft
						end
						steer(lift.X, lift.Z, DT)
						if miner.Safe then
							for good, amount in miner.Bag do
								home[good] = (home[good] or 0) + amount
							end
							miner.Bag = {}
						end
					else
						local best, least = nil, math.huge
						local wish = if finish then level.Goal.Kind else nil
						for _, site in if wish == "Seals" or wish == "Waves" then level.Sites else {} do
							if site.Kind == (if wish == "Seals" then "RuneSeal" else "RoomGuarded") then
								local far = math.sqrt((site.X - miner.X) ^ 2 + (site.Z - miner.Z) ^ 2)
								if far < least and (site.Left > 0 or wish == "Waves") then
									best, least = site, far
								end
							end
						end
						if wish == "Guardian" then
							best, least = level.Map.Arena, 0
						end
						for _, vein in if best then {} else level.Veins do
							local kind = DeepConfig.Veins[vein.Kind]
							if vein.Left > 0 and miner.Stats.PickLevel >= kind.Pick then
								local far = math.sqrt((vein.X - miner.X) ^ 2 + (vein.Z - miner.Z) ^ 2)
								local worth = (kind.Loot.Gems or 0) * 25 + (kind.Loot.Ore or 0) * 6
								if far - worth < least then
									best, least = vein, far - worth
								end
							end
						end
						if best then
							local far = math.sqrt((best.X - miner.X) ^ 2 + (best.Z - miner.Z) ^ 2)
							if far < RULES.Hit.Reach + 2 then
								far = math.max(far, 0.01)
								DeepSim.Hit(level, 1, (best.X - miner.X) / far, (best.Z - miner.Z) / far)
							else
								steer(best.X, best.Z, DT)
							end
						end
					end
				end
			end
			for _, event in DeepSim.Step(level, DT) do
				if event.Kind == "Hurt" then
					hurts += 1
				elseif event.Kind == "Down" then
					falls += 1
					downUntil = level.Clock + RULES.DownSeconds
				elseif event.Kind == "MobDown" then
					beaten += 1
					won = won or event.Name == guardian
				end
			end
			if hunt and (won or falls > 0) then
				break
			elseif finish and (falls > 0 or DeepSim.IsGoalDone(level)) then
				won = falls == 0
				break
			end
			mostSteps = math.max(mostSteps, #level.Mobs)
			check(DeepMap.IsOpen(level.Map, miner.X, miner.Z), "the simulated player walked into rock")
			for _, mob in level.Mobs do
				check(mob.X == mob.X and DeepMap.IsOpen(level.Map, mob.X, mob.Z), `{mob.Kind} stands in rock`)
			end
			check(count(miner.Bag) <= miner.Stats.Bag, "more in the bag than fits")
		end
		return {
			Home = home,
			Falls = falls,
			Hurts = hurts,
			Beaten = beaten,
			Most = mostSteps,
			Won = won,
			Seconds = level.Clock,
			Miner = miner,
			Level = level,
		}
	end

	-- The guardian of a level, `runs` times: how often it falls, and how long that takes.
	local function duel(number, strength, skill, runs)
		local wins, seconds = 0, 0
		for seed = 1, runs do
			local result = play(number, strength, skill, 6, seed, true)
			if result.Won then
				wins += 1
				seconds += result.Seconds
			end
		end
		return wins / runs, if wins > 0 then seconds / wins else 0
	end

	local function average(number, strength, skill)
		local sum = { Falls = 0, Hurts = 0, Beaten = 0, Most = 0, Home = {} }
		local runs, minutes = 4, 8
		for seed = 1, runs do
			local result = play(number, strength, skill, minutes, seed)
			for good, amount in result.Home do
				sum.Home[good] = (sum.Home[good] or 0) + amount / runs / minutes
			end
			sum.Falls += result.Falls / runs / minutes
			sum.Hurts += result.Hurts / runs / minutes
			sum.Beaten += result.Beaten / runs / minutes
			sum.Most = math.max(sum.Most, result.Most)
		end
		local text = {}
		for _, good in DeepConfig.Worth do
			table.insert(text, string.format("%s %.1f", good, sum.Home[good] or 0))
		end
		print(
			string.format(
				"  level %d, power %2d, skill %.1f | a minute: %s | beaten %.1f, hurt %.1f, falls %.2f, most mobs %d",
				number,
				strength,
				skill,
				table.concat(text, ", "),
				sum.Beaten,
				sum.Hurts,
				sum.Falls,
				sum.Most
			)
		)
		return sum
	end

	return { Power = power, Play = play, Average = average, Duel = duel }
end
