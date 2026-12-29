--!strict
-- Coming and going of the heroes (HERO.md, "Coming and going"): who may go inside, which stage is whose, and the steps
-- of a visit. Pure: InsideService keeps a Book and does what it says.
--
-- A visit begins "Held": the hero stands at the start and is not let go until the player's own machine has built the
-- ground there (Ready), or InsideConfig.ReadySeconds have passed (Due). Then it is "Free" until it ends (Leave).
local InsideConfig = require(script.Parent.Config.InsideConfig)

-- What is known of a player who asks to go inside
export type Facts = {
	Body: boolean, -- there is a body, alive and in the world
	Town: boolean, -- the kingdom is loaded
	Fighting: boolean, -- on Battle Isle
	Deep: boolean,
	Boarded: boolean, -- soldiers of another golem are aboard
}
export type Step = "Held" | "Free"
export type Visit = { Id: number, Slot: number, Step: Step, Since: number }
export type Book = {
	Most: number, -- stages there are
	Visits: { [number]: Visit }, -- by the player's id
	Taken: { [number]: number }, -- slot -> the player's id
	RestUntil: { [number]: number },
}

local InsideRules = {}

function InsideRules.new(most: number?): Book
	return { Most = most or InsideConfig.Slots, Visits = {}, Taken = {}, RestUntil = {} }
end

-- Why this player can't go inside now, in words for them; nil when nothing speaks against it.
function InsideRules.Refusal(facts: Facts): string?
	if not facts.Body or not facts.Town then
		return "Your golem is not ready yet."
	elseif facts.Fighting then
		return "Finish your fight first."
	elseif facts.Deep then
		return "Come up from the Deep first."
	elseif facts.Boarded then
		return "Not now: there are strangers aboard!"
	end
	return nil
end

function InsideRules.Visit(book: Book, id: number): Visit?
	return book.Visits[id]
end

function InsideRules.IsInside(book: Book, id: number): boolean
	return book.Visits[id] ~= nil
end

-- How many are inside
function InsideRules.Count(book: Book): number
	local count = 0
	for _ in book.Visits do
		count += 1
	end
	return count
end

-- Begins a visit on the lowest stage that is free. Without a visit the reason follows, or nothing at all when the
-- player is inside already or has only just come or gone: that needs no words.
function InsideRules.Enter(book: Book, id: number, now: number): (Visit?, string?)
	if book.Visits[id] or now < (book.RestUntil[id] or -math.huge) then
		return nil, nil
	end
	for slot = 0, book.Most - 1 do
		if book.Taken[slot] == nil then
			local visit: Visit = { Id = id, Slot = slot, Step = "Held", Since = now }
			book.Visits[id] = visit
			book.Taken[slot] = id
			book.RestUntil[id] = now + InsideConfig.EnterRest
			return visit, nil
		end
	end
	return nil, "It is crowded inside the golems right now. Try again soon."
end

-- The player's machine has built its ground. True when that lets the hero go.
function InsideRules.Ready(book: Book, id: number): boolean
	local visit = book.Visits[id]
	if visit == nil or visit.Step ~= "Held" then
		return false
	end
	visit.Step = "Free"
	return true
end

-- Those who have been held long enough: they are let go, and listed, lowest id first.
function InsideRules.Due(book: Book, now: number): { number }
	local due: { number } = {}
	for id, visit in book.Visits do
		if visit.Step == "Held" and now - visit.Since >= InsideConfig.ReadySeconds then
			visit.Step = "Free"
			table.insert(due, id)
		end
	end
	table.sort(due)
	return due
end

-- Holds a hero again who was put back at the start
function InsideRules.Hold(book: Book, id: number, now: number): boolean
	local visit = book.Visits[id]
	if visit == nil then
		return false
	end
	visit.Step, visit.Since = "Held", now
	return true
end

-- May the player ask to leave now? Not in the moment after coming in: a key pressed twice must not undo itself.
function InsideRules.MayLeave(book: Book, id: number, now: number): boolean
	return book.Visits[id] ~= nil and now >= (book.RestUntil[id] or -math.huge)
end

-- Ends a visit, whoever asked for it, and frees its stage. The visit as it was, or nil if there was none.
function InsideRules.Leave(book: Book, id: number, now: number): Visit?
	local visit = book.Visits[id]
	if visit == nil then
		return nil
	end
	book.Visits[id] = nil
	if book.Taken[visit.Slot] == id then
		book.Taken[visit.Slot] = nil
	end
	book.RestUntil[id] = now + InsideConfig.EnterRest
	return visit
end

-- The player left the game: nothing of them is kept.
function InsideRules.Forget(book: Book, id: number): Visit?
	local visit = InsideRules.Leave(book, id, 0)
	book.RestUntil[id] = nil
	return visit
end

return table.freeze(InsideRules)
