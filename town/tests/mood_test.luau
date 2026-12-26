--!nonstrict
-- The mood of the areas (Shared/World/Mood, Config/MoodConfig): one for each region, bright, without a jump between two
-- of them, and none on Battle Isle, in the mine and out at sea.
return function(h)
	local check = h.check
	local Mood = h.load("World/Mood")
	local Config = h.load("Config/MoodConfig")
	local Regions = h.load("Config/RegionConfig").Regions
	local Battle = h.load("Config/BattleConfig")
	local neutral = Config.Neutral

	local function at(x, y, z)
		return { X = x, Y = y, Z = z }
	end

	local function same(a, b)
		for name, value in a do
			if type(value) == "number" and math.abs(value - b[name]) > 1e-6 then
				return false
			end
		end
		return true
	end

	h.test("a mood for every region, none of them dark", function()
		for id in Regions do
			local mood = Config.Moods[id]
			check(mood ~= nil, `{id} has none`)
			local tint = mood.Tint
			check(math.min(tint.R, tint.G, tint.B) > 0.88, `{id}: the tint darkens`)
			check(mood.Density <= 0.33 and mood.Haze <= 2.8, `{id}: too thick to see the sleepers`)
			check(math.abs(mood.Saturation) <= 0.1 and math.abs(mood.Contrast) <= 0.07, `{id}: too strong`)
		end
	end)

	h.test("none on Battle Isle, in the mine and out at sea", function()
		check(same(Mood.At(Battle.Rules.Isle.Center, false), neutral), "Battle Isle")
		check(same(Mood.At(at(-1150, 2000, 350), false), neutral), "the mine")
		check(same(Mood.At(at(0, 0, 9000), false), neutral), "the sea")
	end)

	h.test("walking through all areas it never jumps", function()
		for _, line in { { -2000, 350, 2000, 150 }, { 160, -400, 160, 3000 }, { -1330, 1400, 1420, 1620 } } do
			local before = nil
			for part = 0, 400 do
				local share = part / 400
				local mood =
					Mood.At(at(line[1] + (line[3] - line[1]) * share, 10, line[2] + (line[4] - line[2]) * share), false)
				if before then
					check(math.abs(mood.Density - before.Density) < 0.02, "density jumps")
					check(math.abs(mood.Tint.B - before.Tint.B) < 0.02, "tint jumps")
				end
				before = mood
			end
		end
	end)
end
