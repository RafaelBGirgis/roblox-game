--!nonstrict
-- What moments feel like (Config/JuiceConfig): every one has sounds that exist, and a foot is heard once each time it
-- comes down, whatever the size and pace of the walk.
return function(h)
	local check, expect = h.check, h.expect
	local Juice = h.load("Config/JuiceConfig")
	local Sounds = h.load("Config/SoundConfig")
	local FootSense = h.load("Client/FootSense")

	h.test("every moment's sound is in SoundConfig, and every event leads to a moment", function()
		for name, moment in Juice.Moments do
			check(moment.Sound == nil or Sounds[moment.Sound] ~= nil, `{name} has no sound {moment.Sound}`)
			for _, key in { "Shake", "Kick" } do
				check(moment[key] == nil or (moment[key] > 0 and moment[key] <= 1), `{name}.{key}`)
			end
		end
		for event, name in Juice.Events do
			check(Juice.Moments[name] ~= nil, `{event} leads to {name}`)
		end
		for _, name in { "StepStone", "StepSoft", "StepWater", "Landed", "Quake" } do
			check(Sounds[name] ~= nil, name)
		end
	end)

	h.test("sounds that come often have a rest, vary, and are never loud", function()
		for _, name in { "Dig", "DigOut", "StepStone", "StepSoft", "StepWater", "Built" } do
			local def = Sounds[name]
			check(def.Rest ~= nil and def.Vary ~= nil, name)
			for _, layer in def.Layers do
				check(layer.Volume <= 0.6, `{name} is loud`)
			end
		end
		for name, def in Sounds do
			for _, layer in def.Layers do
				check(not layer.Climbs or def.Climb ~= nil, `{name} climbs without Climb`)
			end
		end
	end)

	local function walk(perSecond, lift, seconds, fps)
		local foot = FootSense.new()
		local steps = 0
		for frame = 1, seconds * fps do
			local height = -3 + lift * math.max(0, math.sin(frame / fps * perSecond * 2 * math.pi))
			if FootSense.Step(foot, height, 1 / fps, 0.16) then
				steps += 1
			end
		end
		return steps
	end

	h.test("a foot is heard once a stride", function()
		for _, fps in { 20, 30, 60, 144 } do
			for _, pace in { 0.8, 1.5, 2.2 } do
				local steps = walk(pace, 0.6, 20, fps)
				check(math.abs(steps - pace * 20) <= 2, `{steps} steps at {pace} a second and {fps} frames`)
			end
		end
	end)

	h.test("standing and breathing is no step", function()
		expect(walk(0.4, 0.05, 20, 60)).toBe(0)
	end)
end
