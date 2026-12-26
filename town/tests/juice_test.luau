--!nonstrict
-- What moments feel like (Config/JuiceConfig): every one has sounds that exist, and a foot is heard once each time it
-- comes down, whatever the size and pace of the walk.
return function(h)
	local check, expect = h.check, h.expect
	local Juice = h.load("Config/JuiceConfig")
	local Sounds = h.load("Config/SoundConfig")
	local Takes = h.load("Config/SoundTakes")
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
		for _, name in { "StepStone", "StepSoft", "StepWater", "StepCrumbs", "Landed", "Quake" } do
			check(Sounds[name] ~= nil, name)
		end
	end)

	h.test("sounds that come often have a rest and vary", function()
		for _, name in { "Dig", "DigOut", "StepStone", "StepSoft", "StepWater", "Built" } do
			local def = Sounds[name]
			check(def.Rest ~= nil and def.Vary ~= nil, name)
		end
		for name, def in Sounds do
			for _, layer in def.Layers do
				check(not layer.Climbs or def.Climb ~= nil, `{name} climbs without Climb`)
			end
		end
	end)

	-- The loudest layer of a sound, as measured (Config/SoundTakes)
	local function level(name)
		local most = 0
		for _, layer in Sounds[name].Layers do
			for _, id in { layer.Id, table.unpack(layer.Or or {}) } do
				check(Takes[id] ~= nil, `{name}: recording {id} was not measured, see Config/SoundTakes`)
				most = math.max(most, layer.Volume * (if Takes[id] then Takes[id].Level else 0))
			end
		end
		return most
	end

	h.test("steps are quieter than building, building than unlocking, and nothing clips", function()
		local step = math.max(level("StepStone"), level("StepSoft"), level("StepWater"), level("StepCrumbs"))
		for _, name in { "Place", "Built", "Rose" } do
			check(level(name) > step * 1.4, `{name} drowns in steps`)
			check(level("Unlocked") > level(name), `{name} is louder than an unlock`)
			check(level("Trumpets") > level(name), `{name} is louder than a castle`)
		end
		for _, moment in Juice.Moments do
			if moment.Sound and moment.Sound ~= "Warning" then
				check(level(moment.Sound) <= 400, `{moment.Sound} is too loud`)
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
