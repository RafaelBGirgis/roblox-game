-- The battle for Harrowmead on the real server (WAR.md, "Battlefields"): the ground is pretended, everything else is real. A player
-- who breaks the gate and leads everybody at the warlord wins, one who does nothing loses, and both come home as they were.
--   lune run tests/war_storm.luau
local Stage = require("./war_stage")

local Loader, Environment, Vector3 = Stage.Loader, Stage.Environment, Stage.Vector3
local check, last, pass, newPlayer = Stage.check, Stage.last, Stage.pass, Stage.newPlayer
local handlers, bodies, coins, warned = Stage.handlers, Stage.bodies, Stage.coins, Stage.warned

local built, broken = 0, 0
Loader.Replace("src/server/World/FieldBuilder.luau", {
	Build = function(field)
		built += 1
		return {
			BreakGate = function()
				broken = 1
			end,
			Destroy = function()
				built -= 1
			end,
		}
	end,
})
Environment.game.GetService(Environment.game, "ReplicatedStorage")
local tagged, shown, giants = {}, {}, 0
local realService = Environment.game.GetService
Environment.game = setmetatable({
	GetService = function(self, name)
		if name == "CollectionService" then
			return {
				AddTag = function(_, model, tag)
					tagged[model] = tag
				end,
			}
		end
		return realService(self, name)
	end,
}, { __index = Environment.game })
Loader.Replace("src/server/World/RivalBody.luau", {
	RootHeight = 2.5,
	Build = function()
		giants += 1
		local root = { Position = Vector3.zero, Parent = true }
		local model = {
			Parent = true,
			PivotTo = function(_, frame)
				root.Position = frame.Position
			end,
			Destroy = function(self)
				self.Parent, root.Parent = nil, nil
				giants -= 1
			end,
		}
		return {
			Model = model,
			Root = root,
			Turn = {},
			Limbs = { LeftArm = {}, RightArm = {}, LeftLeg = {}, RightLeg = {} },
		}
	end,
})
Stage.Services.StateService = {
	Show = function(_, state)
		shown[state.TownId] = state
	end,
	Hide = function(_, id)
		shown[id] = nil
	end,
}
local ModeService = Stage.Load()
local WarSim = Loader.Require("src/shared/Sim/WarSim.luau")

Environment.Random.new = function()
	return {
		NextNumber = function()
			return math.random()
		end,
	}
end

math.randomseed(7) -- the same battles every time
local anna = newPlayer(1, "Anna", 100)
newPlayer(2, "Ben", 200)
local home = bodies[anna].At

local function go()
	local ok, reason = ModeService:Go(anna, "Storm")
	check(ok, `does not start: {reason}`)
	local run = ModeService:Now()
	check(run.Field and run.Field.Castle and built == 1, "no battlefield")
	check(bodies[anna].Held == 6.5, "not held at the size of a battle")
	check(math.abs(bodies[anna].At.X - run.Field.Starts[1].X) < 1, "not at the start")
	check(last("ModeState", anna)[1].Field.Castle == "Harrowmead", "the client does not know where")
	return run
end
local function mine(run)
	local list = {}
	for id, squad in run.War.Squads do
		if squad.Side == 1 then
			table.insert(list, id)
		end
	end
	return list
end
local function gateOf(run)
	return run.War.Bodies[run.War.Gate]
end

-- Whoever does nothing is beaten, or the time runs out
local run = go()
pass(20)
check(#mine(run) == 10, `{#mine(run)} squads came out by themselves`)
handlers.WarForm(anna, mine(run), "Wall")
handlers.WarForm(anna, mine(run), "Nonsense")
for _, id in mine(run) do
	check(run.War.Squads[id].Form == "Wall", "no wall")
end
pass(13 * 60)
check(ModeService:Now() == nil, "it never ends")
local result = last("WarResult", anna)[1]
check(result.Won == false, "won by doing nothing")
check(bodies[anna].At.X == home.X and bodies[anna].Held == nil and built == 0, "not home as before")
print(`doing nothing: {result.Text}`)

local moved = 0 -- studs of the warlord in a battle
-- Somebody plays: `walks` goes from side to side before the warlord, so that his rocks miss. Without it they play for the first time:
-- stand still there, throw every ten seconds, and not well
local left = 0 -- soldiers after a battle that was won
local function play(tries, walks)
	local wins, long = 0, 0
	for try = 1, tries do
		local run = go()
		broken = 0
		local seconds, open, ended = 0, 0, 0
		local before
		while ModeService:Now() == run and seconds < 800 do
			pass(1)
			seconds += 1
			if ModeService:Now() ~= run then
				break
			end
			ended += if run.Info.Over then 1 else 0
			if seconds % 6 == 0 then
				handlers.WarRecruit(anna, "All")
			end
			local gate, me = gateOf(run), run.GolemOf(anna)
			local lord
			for _, body in run.War.Bodies do
				if body.Side < 0 and body.Kind == "Golem" then
					lord = body
				end
			end
			if lord then
				moved += if before then math.sqrt((lord.X - before.X) ^ 2 + (lord.Z - before.Z) ^ 2) / 24 else 0
				before = { X = lord.X, Z = lord.Z }
			end
			if seconds % 5 == 0 and #mine(run) >= (if open > 0 then 1 else 5) then
				if not gate.Down then
					handlers.WarOrder(anna, "Attack", mine(run), nil, nil, "Body", gate.Id)
				else
					handlers.WarOrder(anna, "Charge", mine(run))
				end
			end
			-- The golem walks up behind them and throws
			if seconds > 15 and not me.Down then
				local castle = run.Field.Castle
				local x = castle.GateX - (if gate.Down then -36 else 150)
				local z = if walks then castle.GateZ + (if seconds % 4 < 2 then 30 else -30) else castle.GateZ
				local at = bodies[anna].At
				bodies[anna].At =
					Vector3.new(at.X + math.clamp(x - at.X, -25, 25), at.Y, at.Z + math.clamp(z - at.Z, -25, 25))
			end
			local target = if gate.Down then lord else gate
			if target == nil or target.Down then
				for _, squad in run.War.Squads do
					target = if squad.Side < 0 then squad else target
				end
			end
			if target and not target.Down and not me.Down then
				local miss = if walks then 0 else 24
				if walks or seconds % 10 == 0 then
					handlers.WarMove(
						anna,
						"Throw",
						target.X + (math.random() * 2 - 1) * miss,
						target.Z + (math.random() * 2 - 1) * miss
					)
					handlers.WarMove(anna, "Stomp", me.X, me.Z)
				end
			end
			if gate.Down and open == 0 then
				open = seconds
			elseif gate.Down then
				check(broken == 1, "the gate still stands")
			end
		end
		local how = last("WarResult", anna)[1]
		left += if how.Won then run.Info.Ours / tries else 0
		print(`{try}: {if how.Won then "won" else "lost"} after {seconds} s, gate open after {open} s. {how.Text}`)
		check(ended >= 4 and ended <= 6, `{ended} s to see the end`)
		wins += if how.Won then 1 else 0
		long += seconds / tries
		check(built == 0, "the ground is still there")
	end
	return wins, long
end
print("Who keeps moving:")
local wins, long = play(12, true)
check(wins >= 7, `only {wins} of 12 won`)
check(long > 90 and long < 420, `a battle of {long} s`)
print(`soldiers left: {math.floor(left)}`)
left = 0
print("Who plays for the first time:")
local still = play(12, false)
print(`{wins} and {still} of 12, soldiers left: {math.floor(left)}, he walks {math.floor(moved)} studs`)
check(moved > 60, `the warlord stands about: {moved} studs a battle`)
check((coins[anna] or 0) > 0 and #warned == 0, `warnings: {table.concat(warned, ", ")}`)
print("war_storm: ok")
