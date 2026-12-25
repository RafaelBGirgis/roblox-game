--!nonstrict
-- What is left out of the picture: the rules of Shared/DetailRules (OVERWORLD.md, budgets), and Config/DetailConfig.
return function(h)
	local check, expect = h.check, h.expect
	local Rules = h.load("DetailRules")
	local Config = h.load("Config/DetailConfig")

	local function degrees(longest, distance)
		return math.deg(math.atan(longest / distance))
	end

	h.test("each quality keeps what looks bigger than its degrees", function()
		for quality, limit in { High = 1, Medium = 1.5, Low = 2.2 } do
			local factor = Rules.Factor(quality, false)
			for _, longest in { 0.5, 2, 9, 40, 300 } do
				-- Coming nearer, and going away: never left out while it looks bigger than the limit
				for distance = 1, 4000, 7 do
					if degrees(longest, distance) >= limit then
						check(
							not Rules.Hides(true, distance, longest, factor),
							`{quality}: {longest} stays out at {distance}`
						)
						check(
							not Rules.Hides(false, distance, longest, factor),
							`{quality}: {longest} goes at {distance}`
						)
					end
				end
				check(Rules.Hides(false, longest * factor * 1.2, longest, factor), `{quality}: {longest} never goes`)
			end
		end
		check(Config.Degrees.High <= 1 and Config.Degrees.Medium <= 1.5 and Config.Degrees.Low <= 2.2, "degrees grew")
		check(Config.Degrees.Auto == Config.Degrees.High, "Auto is High")
	end)

	h.test("phones are one step lower", function()
		expect(Rules.Factor("High", true), Rules.Factor("Medium", false))
		expect(Rules.Factor("Auto", true), Rules.Factor("Medium", false))
		expect(Rules.Factor("Medium", true), Rules.Factor("Low", false))
		expect(Rules.Factor("Low", true), Rules.Factor("Low", false))
		expect(Rules.Factor("Nonsense", false), Rules.Factor("High", false))
		check(Rules.Factor("High", false) > Rules.Factor("Medium", false), "High keeps less than Medium")
		check(Rules.Factor("Medium", false) > Rules.Factor("Low", false), "Medium keeps less than Low")
	end)

	h.test("nothing flickers at the edge", function()
		local factor = Rules.Factor("Medium", false)
		local longest = 4
		local edge = longest * factor
		check(Config.Hysteresis >= 0.05 and Config.Hysteresis <= 0.3, "hysteresis out of range")
		-- A camera that sways a few studs around any distance changes the part at most once
		for _, middle in
			{ edge * 0.9, edge, edge * (1 + Config.Hysteresis / 2), edge * (1 + Config.Hysteresis), edge * 1.3 }
		do
			for _, start in { true, false } do
				local hidden, changes = start, 0
				for tick = 1, 200 do
					local distance = middle + math.sin(tick) * edge * Config.Hysteresis * 0.45
					local now = Rules.Hides(hidden, distance, longest, factor)
					if now ~= hidden then
						changes += 1
						hidden = now
					end
				end
				check(changes <= 1, `changed {changes} times around {middle}`)
			end
		end
		check(Rules.Hides(false, edge * (1 + Config.Hysteresis) + 0.1, longest, factor), "does not go beyond the edge")
		check(not Rules.Hides(false, edge * (1 + Config.Hysteresis) - 0.1, longest, factor), "goes before the edge")
		check(Rules.Hides(true, edge + 0.1, longest, factor), "comes back too early")
		check(not Rules.Hides(true, edge - 0.1, longest, factor), "does not come back")
	end)

	h.test("solid things a golem can run into are never left out", function()
		check(Rules.Keeps(Config.SolidStuds + 0.1, true), "a wide solid part")
		check(not Rules.Keeps(Config.SolidStuds + 0.1, false), "a wide part without collision")
		check(not Rules.Keeps(Config.SolidStuds - 0.1, true), "a small solid part")
		expect(Rules.Longest(2, 7, 3), 7)
		expect(Config.SolidStuds, 12)
	end)

	h.test("squares: every place has one, neighbours differ", function()
		local size = Config.CellStuds
		check(size >= 48 and size <= 96, "squares of about 64 studs")
		local seen = {}
		for x = -36 * size, 36 * size, size do
			for z = -33 * size, 33 * size, size do
				local ix, iz = Rules.Cell(x + 1, z + 1)
				local key = Rules.CellKey(ix, iz)
				check(seen[key] == nil, `two squares with the key {key}`)
				seen[key] = true
				local jx, jz = Rules.Cell(x + size - 1, z + size - 1)
				check(ix == jx and iz == jz, "one square, two cells")
			end
		end
		local ax, az = Rules.Cell(-0.5, -0.5)
		expect(ax, -1)
		expect(az, -1)
	end)

	h.test("what is said of a whole square is true of every part in it", function()
		local size = Config.CellStuds
		local seed = 7
		local function dice()
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed / 2147483648
		end
		local verdicts = { Shown = 0, Hidden = 0, Mixed = 0 }
		for _ = 1, 3000 do
			local factor = Rules.Factor(({ "High", "Medium", "Low" })[math.floor(dice() * 3) + 1], false)
			local eye = { X = (dice() - 0.5) * 3000, Y = dice() * 400 - 50, Z = (dice() - 0.5) * 3000 }
			local parts, least, most, low, high = {}, math.huge, 0, math.huge, -math.huge
			local big = if dice() < 0.5 then 3 else 120
			for index = 1, 6 do
				local part = { X = dice() * size, Y = dice() * 80, Z = dice() * size, Longest = 0.2 + dice() * big }
				parts[index] = part
				least, most = math.min(least, part.Longest), math.max(most, part.Longest)
				low, high = math.min(low, part.Y), math.max(high, part.Y)
			end
			local flat = math.sqrt((eye.X - size / 2) ^ 2 + (eye.Z - size / 2) ^ 2)
			local verdict = Rules.CellVerdict(flat, eye.Y - low, eye.Y - high, least, most, factor)
			verdicts[verdict] += 1
			if verdict ~= "Mixed" then
				for _, part in parts do
					local distance = math.sqrt((eye.X - part.X) ^ 2 + (eye.Y - part.Y) ^ 2 + (eye.Z - part.Z) ^ 2)
					for _, was in { true, false } do
						check(
							Rules.Hides(was, distance, part.Longest, factor) == (verdict == "Hidden"),
							`{verdict}, but a part of {part.Longest} at {distance} is not`
						)
					end
				end
			end
		end
		check(verdicts.Shown > 0 and verdicts.Hidden > 0 and verdicts.Mixed > 0, "not every verdict was tried")
	end)

	h.test("the camera must move before anything is looked at again", function()
		check(not Rules.Moved(0, 0, 0), "moved without moving")
		check(not Rules.Moved(Config.MoveStuds - 0.1, 0, 0), "moved too early")
		check(Rules.Moved(0, Config.MoveStuds, 0), "did not move")
		check(Config.MoveStuds >= 4 and Config.MoveStuds <= 24, "MoveStuds out of range")
		check(Config.PartsPerFrame >= 100 and Config.PartsPerFrame <= 600, "the budget of a frame is small")
	end)
end
