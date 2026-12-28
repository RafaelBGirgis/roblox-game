-- The round brush of the caverns without Roblox: Ui/CityCarve against the real rules on the other side of a slow line.
-- What the player sees at once is what the server says later; a refusal goes away again; undo and redo keep step.
--   lune run tests/ui_carve.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
require("./roblox_loader").Caverns(true)
local Stub = require("./ui_stub")
local Loader = Stub.Loader
local Vector2 = roblox.Vector2

local clock = 1000
Loader.Environment.os = setmetatable({
	clock = function()
		return clock
	end,
}, { __index = os })

local Carve = Loader.Require("src/shared/Carve.luau")
local CarveConfig = Loader.Require("src/shared/Config/CarveConfig.luau")
local CityCarve = Loader.Require("src/client/Ui/CityCarve.luau")
local CityWords = Loader.Require("src/client/Ui/CityWords.luau")
local Grid = Loader.Require("src/shared/Grid.luau")
local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local KingdomMaker = Loader.Require("src/shared/Sim/KingdomMaker.luau")
local KingdomSim = Loader.Require("src/shared/Sim/KingdomSim.luau")

local passed, failed = 0, 0
local function check(ok, what)
	if ok then
		passed += 1
	else
		failed += 1
		print(`  failed: {what}`)
	end
end

local function deep(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, each in value do
		copy[key] = deep(each)
	end
	return copy
end
local function same(a, b)
	local left, right = table.clone(a or {}), table.clone(b or {})
	table.sort(left)
	table.sort(right)
	return table.concat(left, " ") == table.concat(right, " ")
end

-- A player and a server with `late` seconds between them, each way
local function game(server, late)
	local own = { Server = server, Truth = deep(server), Lost = 0, Refused = 0, Shown = 0, Kept = 0, Sent = {} }
	local line = {}
	own.Carve = CityCarve.new({
		Send = function(grid, tool, points, radius)
			assert(#points <= CarveConfig.MostPoints, "too many points in a stroke")
			table.insert(own.Sent, clock)
			table.insert(line, { At = clock + late, Grid = grid, Tool = tool, Points = points, Radius = radius })
		end,
		Show = function()
			own.Shown += 1
		end,
		Lost = function()
			own.Lost += 1
		end,
		Kept = function()
			own.Kept += 1
		end,
	})
	local back = {}
	function own.Wait(seconds, work)
		for _ = 1, math.ceil(seconds / 0.05) do
			clock += 0.05
			own.Carve.Step()
			while line[1] and line[1].At <= clock do
				local call = table.remove(line, 1)
				if not own.Deaf then
					local count, reason = KingdomSim.Carve(server, call.Grid, call.Tool, call.Points, call.Radius)
					table.insert(back, { At = clock + late, No = count == 0 and reason ~= nil, State = deep(server) })
				end
			end
			if work then
				KingdomSim.DigNow(server, work, { (server.Marks and server.Marks[work] or {})[1] })
			end
			while back[1] and back[1].At <= clock do
				local answer = table.remove(back, 1)
				if answer.No then
					own.Refused += 1
					own.Carve.Refused()
				end
				own.Truth = answer.State
				own.Carve.Meet(own.Truth)
			end
		end
	end
	function own.Sees()
		local copy = table.clone(own.Truth)
		own.Carve.Foresee(copy)
		return copy
	end
	return own
end

local function agrees(own, id, what)
	local seen, real = own.Sees(), own.Server
	check(
		same(seen.Carving and seen.Carving[id], real.Carving and real.Carving[id])
			and same(seen.Raising and seen.Raising[id], real.Raising and real.Raising[id])
			and same(seen.Marks and seen.Marks[id], real.Marks and real.Marks[id])
			and Carve.Rock(id, seen.Land[id]) == Carve.Rock(id, real.Land[id]),
		what
	)
end

local heart = GridConfig.Heart
local X, Y = (heart.Left + heart.Right) / 2, heart.Bottom - 1
local FAR = Vector2.new(X, Y - 9)

-- What was wrong with one stroke is not said about the next
do
	local own = game(KingdomSim.new(1, "Ann"), 0.2)
	local state = own.Truth
	own.Carve.Begin("Chest", "Raise", 1)
	own.Carve.To(FAR, state) -- rock: there is nothing over it to raise
	local _, wrong = own.Carve.Count()
	check(wrong ~= nil, "a stroke says why it does nothing")
	local _, reason = own.Carve.End(state)
	check(reason ~= nil, "at its end as well")
	local cells, after = own.Carve.Count()
	check(cells == 0 and after == nil, `and then it is forgotten: {after}`)
end

-- A stroke is there at once, in the server's own shape
do
	local own = game(KingdomSim.new(1, "Ann"), 0.2)
	local state = own.Truth
	own.Carve.Begin("Chest", "Dig", 2)
	own.Carve.To(Vector2.new(X, Y - 6), state)
	own.Carve.To(FAR, state)
	local cells = own.Carve.Count()
	check(cells > 5, `the stroke says how much it is: {cells}`)
	check(own.Shown == 2, "and is drawn while the finger moves")
	check(own.Carve.Seen(state, "Chest").Carving ~= nil and own.Truth.Carving == nil, "over the truth, not into it")
	check(#own.Sent == 0, "nothing is sent before the finger is up")
	local count, reason = own.Carve.End(state)
	check(count == cells and reason == nil and own.Kept == 1, `the end says the same: {count} and {cells}`)
	local seen = own.Sees()
	own.Wait(0.3)
	check(same(seen.Carving.Chest, own.Server.Carving.Chest), "the server marks just what was shown")
	own.Wait(0.5)
	check(own.Carve.OldestSent() == nil and own.Lost == 0, "its answer settles it")
	agrees(own, "Chest", "after the answer")
	check(CityWords.Digging(own.Sees()) ~= nil, "the line about digging counts it")

	check(own.Carve.CanUndo("Chest") and not own.Carve.CanUndo("Skull"), "each cavern has its own undo")
	own.Carve.Undo("Chest")
	check(own.Sees().Carving == nil, "undo is seen at once")
	own.Wait(1)
	check(own.Server.Carving == nil and own.Carve.OldestSent() == nil, "and done")
	own.Carve.Redo("Chest", own.Truth)
	own.Wait(1)
	agrees(own, "Chest", "redo")
	check(same(own.Server.Carving.Chest, seen.Carving.Chest), "redo marks the same again")
end

-- Rock that nobody gets to is told
do
	local own = game(KingdomSim.new(1, "Ann"), 0.1)
	own.Carve.Draw("Chest", "Dig", { Vector2.new(4, 4) }, 2, own.Truth)
	local seen = own.Sees()
	check(string.find(CityWords.Digging(seen) or "", "Nobody can get to") ~= nil, `far away: {CityWords.Digging(seen)}`)
	own.Carve.Draw("Chest", "Dig", { Vector2.new(4, 4), Vector2.new(X, Y) }, 1, own.Truth)
	seen = own.Sees()
	check(string.find(CityWords.Digging(seen) or "", "Nobody") == nil, `with a tunnel: {CityWords.Digging(seen)}`)
end

-- Taken back before the server heard of it; a pinch; nothing to do
do
	local own = game(KingdomSim.new(1, "Ann"), 0.3)
	own.Carve.Draw("Chest", "Dig", { FAR }, 2, own.Truth)
	own.Carve.Undo("Chest")
	check(own.Sees().Carving == nil, "a stroke that was taken back at once is not seen")
	own.Wait(2)
	check(own.Server.Carving == nil and own.Lost == 0 and own.Refused == 0, "and leaves nothing")
	own.Carve.Begin("Chest", "Dig", 2)
	own.Carve.To(FAR, own.Truth)
	own.Carve.Cancel()
	own.Wait(1)
	check(own.Server.Carving == nil and not own.Carve.CanUndo("Chest"), "a cancelled stroke never was")
	local sent = #own.Sent
	local count = own.Carve.Draw("Chest", "Dig", { Vector2.new(X, Y + 1) }, 1, own.Truth)
	check(count == 0 and #own.Sent == sent, "open ground is not dug")
	local _, reason = own.Carve.Draw("Chest", "Raise", { Vector2.new(2, 2) }, 1, own.Truth)
	check(reason == "Dig there first.", `rock has no ceiling to raise: {reason}`)
end

-- A stroke longer than the remote takes goes in parts, and is one for undo
do
	local own = game(KingdomSim.new(1, "Ann"), 0.1)
	local shape = Grid.Shape("Chest")
	own.Carve.Begin("Chest", "Dig", 1)
	for round = 0, 3 do
		for step = 0, shape.Columns, 0.5 do
			local x = if round % 2 == 0 then step else shape.Columns - step
			own.Carve.To(Vector2.new(x, 1 + round * 2), own.Truth)
		end
	end
	own.Carve.End(own.Truth)
	own.Wait(1.5)
	check(#own.Sent > 2, `in parts: {#own.Sent}`)
	agrees(own, "Chest", "a long stroke")
	own.Carve.Undo("Chest")
	own.Wait(1.5)
	check(own.Server.Carving == nil, "one undo takes all of it back")
	check(not own.Carve.CanUndo("Chest"), "and there is no more")
end

-- The server never answers
do
	local own = game(KingdomSim.new(1, "Ann"), 0.1)
	own.Deaf = true
	own.Carve.Draw("Chest", "Dig", { FAR }, 2, own.Truth)
	own.Wait(5)
	check(own.Lost == 1 and own.Sees().Carving == nil, "a stroke without an answer goes away and says so")
	check(not own.Carve.CanUndo("Chest"), "and can't be undone")
end

-- Where more than rock is in the way it says what
do
	local state = KingdomSim.new(1, "Ann")
	local found = false
	for plot = 1, Grid.Count("Chest") do
		local what, _, besides = CityCarve.Room(state, "Chest", "School", plot, 0, 1)
		local _, reason = Grid.Fits(state, "Chest", "School", plot, 0)
		if what == nil and besides and reason and string.find(reason, "Dig a bigger") then
			found = true
			check(string.find(besides, "Dig a bigger") == nil, `digging is not all: {besides}`)
		end
	end
	check(found, "a place with rock and something else in the way")
end

-- What a building needs: rock away first, then a higher ceiling
do
	local own = game(KingdomSim.new(1, "Ann"), 0.1)
	local columns = Grid.Shape("Chest").Columns
	local plots, dug, raised, stands = 0, 0, 0, 0
	for plot = 1, Grid.Count("Chest"), 7 do
		local what = CityCarve.Room(own.Truth, "Chest", "School", plot, 0, 1)
		if what ~= "Dig" then
			continue
		end
		plots += 1
		if plots % 9 ~= 1 then
			continue
		end
		local server = KingdomSim.new(1, "Ann")
		local other = game(server, 0.05)
		-- A tunnel to it, or nobody gets there
		local column, row = Grid.At("Chest", plot)
		other.Carve.Draw("Chest", "Dig", { Vector2.new(X, Y), Vector2.new(column, row) }, 2, other.Truth)
		other.Carve.Draw("Chest", "Dig", CityCarve.Over("Chest", "School", plot, 0), 1, other.Truth)
		local _, waits = CityCarve.Room(other.Sees(), "Chest", "School", plot, 0, 1)
		check(waits, `the room at {plot} is marked whole`)
		other.Wait(0.3)
		KingdomSim.DigNow(server, "Chest", table.clone(server.Marks.Chest))
		other.Truth = deep(server)
		dug += 1
		local next, waiting = CityCarve.Room(other.Truth, "Chest", "School", plot, 0, 1)
		if next == "Roof" then
			raised += 1
			check(not waiting, "nobody raises it yet")
			local fits, reason = Grid.Fits(other.Truth, "Chest", "School", plot, 0)
			check(not fits and string.find(reason or "", "ceiling") ~= nil, `the rules say so too: {reason}`)
			other.Carve.Draw("Chest", "Raise", CityCarve.Over("Chest", "School", plot, 0), 1, other.Truth)
			local _, now = CityCarve.Room(other.Sees(), "Chest", "School", plot, 0, 1)
			check(now, "the ceiling over all of it is marked")
			other.Wait(0.5)
			local rock = Carve.Rock("Chest", server.Land.Chest)
			server.Land.Chest = table.clone(server.Land.Chest)
			Carve.Put("Chest", server.Land.Chest, Carve.Set(rock, server.Raising.Chest, 2))
			stands += if Grid.Fits(server, "Chest", "School", plot, 0) then 1 else 0
		end
	end
	check(columns > 0 and dug > 3, `places looked at: {dug}`)
	check(raised > 0 and stands == raised, `with rock away and the ceiling up it stands: {stands} of {raised}`)
end

-- Anything in any order on a slow line, with people digging meanwhile: in the end both sides say the same
do
	local seed = 11
	local function roll(most)
		seed = (seed * 1103515245 + 12345) % 2 ^ 31
		return math.floor(seed / 2 ^ 31 * most) + 1
	end
	local undone, drawn = 0, 0
	for run = 1, 12 do
		local server = if run % 2 == 0 then KingdomMaker.OldMoss(1, "Test", 5) else KingdomSim.new(1, "Ann")
		local own = game(server, 0.05 * roll(5))
		for _ = 1, 25 do
			local what = roll(10)
			if what <= 6 then
				local tool = ({ "Dig", "Dig", "Dig", "Raise", "Fill", "Unmark" })[what]
				local at = Vector2.new(X + roll(17) - 9, Y + roll(17) - 12)
				local places = {}
				for _ = 1, roll(4) do
					table.insert(places, at)
					at += Vector2.new((roll(33) - 17) / 4, (roll(33) - 17) / 4)
				end
				own.Carve.Draw("Chest", tool, places, roll(3), own.Truth)
				drawn += 1
			elseif what <= 8 and own.Carve.CanUndo("Chest") then
				own.Carve.Undo("Chest")
				undone += 1
			elseif own.Carve.CanRedo("Chest") then
				own.Carve.Redo("Chest", own.Truth)
			end
			own.Wait(0.05 * roll(12), if run % 3 == 0 then "Chest" else nil)
		end
		own.Wait(6)
		own.Truth = deep(server)
		own.Carve.Meet(own.Truth)
		check(own.Carve.OldestSent() == nil, `run {run}: nothing is left on its way`)
		agrees(own, "Chest", `run {run}: both say the same in the end`)
		check(own.Lost == 0, `run {run}: nothing was lost: {own.Lost}`)
	end
	check(undone > 10 and drawn > 80, `enough of everything: {drawn} strokes, {undone} undone`)
end

print(`{passed} checks passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
