--!nonstrict
-- The weight of a golem (Client Juice/HeftRules, Config/HeftConfig): it gets going, turns and stops over a while, at any
-- frame rate, and always obeys in the end.
return function(h)
	local check = h.check
	local Rules = h.load("Client/HeftRules")
	local Config = h.load("Config/HeftConfig")

	local function pull(size)
		local move = Config.Move
		return {
			StartSeconds = move.StartSeconds[size],
			StopSeconds = move.StopSeconds[size],
			Turn = math.rad(move.Turn[size]),
			Pivot = move.Pivot,
			Breakaway = move.Breakaway,
		}
	end

	-- Seconds until `done`, at most 5
	local function untilDone(drive, x, z, size, fps, done)
		for frame = 1, 5 * fps do
			Rules.Drive(drive, x, z, pull(size), 1 / fps)
			if done(drive) then
				return frame / fps
			end
		end
		return math.huge
	end

	h.test("it gets going and stops in the time it is given", function()
		for size = 1, 2 do
			for _, fps in { 20, 60, 144 } do
				local drive = { X = 0, Z = -1, Share = 0 }
				local start = untilDone(drive, 0, -1, size, fps, function(d)
					return d.Share >= 1
				end)
				check(math.abs(start - Config.Move.StartSeconds[size]) < 0.12, `started in {start} at {fps}`)
				local stop = untilDone(drive, 0, 0, size, fps, function(d)
					return d.Share <= 0
				end)
				check(math.abs(stop - Config.Move.StopSeconds[size]) < 0.08, `stopped in {stop} at {fps}`)
			end
		end
	end)

	h.test("turning round, it slows down first and goes the new way in the end", function()
		for size = 1, 2 do
			local drive, least = { X = 0, Z = -1, Share = 1 }, 1
			local seconds = untilDone(drive, 0, 1, size, 60, function(d)
				least = math.min(least, d.Share)
				return d.Z > 0.999 and d.Share >= 1
			end)
			check(least < 0.5, `slowed to {least}`)
			check(seconds < 2.6, `took {seconds}`)
			check(math.abs(drive.X * drive.X + drive.Z * drive.Z - 1) < 1e-6, "keeps its length")
		end
	end)

	h.test("a stick pushed halfway goes at half the pace", function()
		local drive = { X = 1, Z = 0, Share = 0 }
		untilDone(drive, 0.5, 0, 1, 60, function()
			return false
		end)
		check(math.abs(drive.Share - 0.5) < 1e-6, `{drive.Share}`)
	end)

	h.test("a knock goes as far as asked and dies away", function()
		for _, part in { Config.Sink, Config.Lean } do
			for _, fps in { 30, 60, 144 } do
				local spring, most = Rules.Spring(), 0
				Rules.Knock(spring, 0.5, part.Quick, part.Damping)
				for _ = 1, 4 * fps do
					most = math.max(most, Rules.Swing(spring, 0, part.Quick, part.Damping, 1 / fps))
				end
				check(math.abs(most - 0.5) < 0.09, `went {most} at {fps}`)
				check(math.abs(spring.At) < 0.01, `still {spring.At}`)
			end
		end
	end)

	h.test("a leg reaches its foot, and never further than it is long", function()
		local upper, lower = 0.822, 0.926
		for _, span in { 0.2, 0.9, 1.4, 1.74, 2.5 } do
			local bend, reach = Rules.Knee(upper, lower, span)
			local kneeX, kneeY = upper * math.sin(bend), upper * math.cos(bend)
			local left = math.sqrt(kneeX * kneeX + (reach - kneeY) ^ 2)
			check(math.abs(left - lower) < 1e-6, `{left} at {span}`)
			check(reach <= upper + lower, `{reach}`)
		end
	end)
end
