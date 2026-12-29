--!nonstrict
-- Coming and going of the heroes (HERO.md): who may go inside, whose stage is which, and the steps of a visit.
return function(h)
	local Inside = h.load("Inside")
	local InsideConfig = h.load("Config/InsideConfig")
	local InsideRules = h.load("InsideRules")
	local RemoteConfig = h.load("Config/RemoteConfig")
	local expect, test, check = h.expect, h.test, h.check

	local function facts(change)
		local all = { Body = true, Town = true, Fighting = false, Deep = false, Boarded = false }
		for key, value in change or {} do
			all[key] = value
		end
		return all
	end

	test("the game of the hero has one switch, and its numbers make sense", function()
		-- On or off: the build team switches it on after a run in Studio, and every test passes either way
		expect(type(InsideConfig.Enabled)).toBe("boolean")
		check(InsideConfig.ReadySeconds > 0 and InsideConfig.ReadySeconds <= 10, "how long a hero is held")
		check(InsideConfig.EnterRest > 0 and InsideConfig.DoorRest > 0, "rests")
		check(InsideConfig.Foot.ZoomMin < InsideConfig.Foot.Zoom and InsideConfig.Foot.Zoom < InsideConfig.Foot.ZoomMax)
	end)

	test("only a golem at peace lets its player inside", function()
		expect(InsideRules.Refusal(facts())).toBeNil()
		for _, key in { "Fighting", "Deep", "Boarded" } do
			local why = InsideRules.Refusal(facts({ [key] = true }))
			check(type(why) == "string" and #why > 0, key)
		end
		for _, key in { "Body", "Town" } do
			local why = InsideRules.Refusal(facts({ [key] = false }))
			check(type(why) == "string" and #why > 0, key)
		end
		-- A fight counts before anything else that is wrong as well
		expect(InsideRules.Refusal(facts({ Fighting = true, Deep = true }))).toBe(
			InsideRules.Refusal(facts({ Fighting = true }))
		)
	end)

	test("everybody has a stage of their own, the lowest that is free", function()
		local book = InsideRules.new(3)
		local a = InsideRules.Enter(book, 11, 0)
		local b = InsideRules.Enter(book, 22, 0)
		local c = InsideRules.Enter(book, 33, 0)
		expect(a.Slot).toBe(0)
		expect(b.Slot).toBe(1)
		expect(c.Slot).toBe(2)
		expect(InsideRules.Count(book)).toBe(3)
		-- Full: the fourth hears why
		local d, why = InsideRules.Enter(book, 44, 0)
		expect(d).toBeNil()
		check(type(why) == "string" and #why > 0, "no word for a full house")
		expect(InsideRules.IsInside(book, 44)).toBe(false)
		-- The stage that is left is the next one given
		local left = InsideRules.Leave(book, 22, 10)
		expect(left.Slot).toBe(1)
		expect(InsideRules.IsInside(book, 22)).toBe(false)
		local e = InsideRules.Enter(book, 44, 10)
		expect(e.Slot).toBe(1)
		-- Never two on one stage, whatever the order
		local seen = {}
		for id, visit in book.Visits do
			check(not seen[visit.Slot], `two on stage {visit.Slot}`)
			seen[visit.Slot] = id
			expect(book.Taken[visit.Slot]).toBe(id)
		end
	end)

	test("stages stand apart, and all of them far from everything else", function()
		local most = InsideConfig.Slots
		check(most >= 12, "room for a full server")
		local first, last = Inside.Origin(0), Inside.Origin(most - 1)
		check(first.X ~= last.X or first.Z ~= last.Z, "all stages at one place")
		for slot = 0, most - 1 do
			local at = Inside.Origin(slot)
			-- The island reaches 2,800 studs from the middle of the world; the Deep begins at X 0, Z 4,500
			check(math.sqrt(at.X * at.X + at.Z * at.Z) > 5000, `stage {slot} is near the island`)
			check(at.Y + InsideConfig.Floor > 1000, `stage {slot} is low`)
			check(
				math.abs(at.X) < 100000 and math.abs(at.Z) < 100000,
				`stage {slot} is too far for a body to stand steady`
			)
		end
	end)

	test("a visit is held until the ground is there, or long enough", function()
		local book = InsideRules.new()
		local visit = InsideRules.Enter(book, 7, 100)
		expect(visit.Step).toBe("Held")
		-- Nobody is let go early
		expect(#InsideRules.Due(book, 100 + InsideConfig.ReadySeconds - 0.1)).toBe(0)
		expect(visit.Step).toBe("Held")
		-- The client says its ground is built: once
		expect(InsideRules.Ready(book, 7)).toBe(true)
		expect(visit.Step).toBe("Free")
		expect(InsideRules.Ready(book, 7)).toBe(false)
		expect(#InsideRules.Due(book, 1000)).toBe(0)
		-- A client that never says so does not keep its hero held for ever
		local slow = InsideRules.Enter(book, 8, 200)
		local due = InsideRules.Due(book, 200 + InsideConfig.ReadySeconds)
		expect(#due).toBe(1)
		expect(due[1]).toBe(8)
		expect(slow.Step).toBe("Free")
		expect(#InsideRules.Due(book, 300)).toBe(0)
		-- Fallen out and put back: held again, from then
		expect(InsideRules.Hold(book, 8, 400)).toBe(true)
		expect(slow.Step).toBe("Held")
		expect(#InsideRules.Due(book, 401)).toBe(0)
		expect(#InsideRules.Due(book, 400 + InsideConfig.ReadySeconds)).toBe(1)
		-- Words from somebody who is not inside mean nothing
		expect(InsideRules.Ready(book, 99)).toBe(false)
		expect(InsideRules.Hold(book, 99, 0)).toBe(false)
	end)

	test("in and out, but not twice with one press", function()
		local book = InsideRules.new()
		expect(InsideRules.MayLeave(book, 5, 0)).toBe(false)
		local visit = InsideRules.Enter(book, 5, 50)
		check(visit ~= nil)
		-- Asking again changes nothing and says nothing
		local again, why = InsideRules.Enter(book, 5, 60)
		expect(again).toBeNil()
		expect(why).toBeNil()
		expect(InsideRules.Count(book)).toBe(1)
		-- The same press can't take the player out again
		expect(InsideRules.MayLeave(book, 5, 50.1)).toBe(false)
		expect(InsideRules.MayLeave(book, 5, 50 + InsideConfig.EnterRest)).toBe(true)
		check(InsideRules.Leave(book, 5, 60) ~= nil)
		expect(InsideRules.Leave(book, 5, 60)).toBeNil()
		-- Nor straight back in
		local soon = InsideRules.Enter(book, 5, 60.1)
		expect(soon).toBeNil()
		local later = InsideRules.Enter(book, 5, 60 + InsideConfig.EnterRest)
		check(later ~= nil and later.Slot == 0 and later.Step == "Held", "back in after a rest")
		-- Whoever leaves the game leaves nothing behind
		check(InsideRules.Forget(book, 5) ~= nil)
		expect(InsideRules.Count(book)).toBe(0)
		expect(next(book.Taken)).toBeNil()
		expect(next(book.RestUntil)).toBeNil()
		-- A leave that was forced (a fight began) needs no rest before it
		local forced = InsideRules.Enter(book, 6, 0)
		check(forced ~= nil and InsideRules.Leave(book, 6, 0.01) ~= nil, "a fight takes the player out at once")
	end)

	test("the remotes of the hero are declared, and what a client may send is limited", function()
		for _, name in { "InsideEnter", "InsideLeave", "InsideReady" } do
			local remote = RemoteConfig[name]
			check(remote ~= nil and remote.Direction == "ToServer", name)
			check(remote and remote.MaxCalls and remote.MaxCalls <= 8 and remote.WindowSeconds >= 2, name)
		end
		check(RemoteConfig.InsideState ~= nil and RemoteConfig.InsideState.Direction == "ToClient", "InsideState")
		-- A hero can go in and out as often as the rules let them without meeting the limit
		local enter = RemoteConfig.InsideEnter
		check(enter.WindowSeconds / enter.MaxCalls <= InsideConfig.EnterRest, "the limit is tighter than the rest")
	end)
end
