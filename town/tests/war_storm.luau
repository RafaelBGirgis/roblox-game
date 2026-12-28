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

local anna = newPlayer(1, "Anna", 100)
newPlayer(2, "Ben", 200)
local home = bodies[anna].At

local function go()
	local ok, reason = ModeService:Go(anna, "Storm")
	check(ok, `does not start: {reason}`)
	local run = ModeService:Now()
	check(run.Field and run.Field.Castle and built == 1, "no battlefield")
	check(bodies[anna].Held == 8, "not held at the size of a battle")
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
pass(8)
check(#mine(run) == 3, `{#mine(run)} squads came out by themselves`)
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

-- Whoever leads well wins
local wins, long = 0, 0
for try = 1, 8 do
	run = go()
	broken = 0
	local seconds, open = 0, 0
	while ModeService:Now() == run and seconds < 800 do
		pass(1)
		seconds += 1
		if ModeService:Now() ~= run then
			break
		end
		local own = run.War.Sides[1]
		for kind, men in own.Troops do
			if men > 0 then
				handlers.WarRecruit(anna, kind)
			end
		end
		local gate, me = gateOf(run), run.GolemOf(anna)
		if seconds % 5 == 0 and #mine(run) >= (if open > 0 then 1 else 5) then
			if not gate.Down then
				handlers.WarOrder(anna, "Attack", mine(run), nil, nil, "Body", gate.Id)
			else
				handlers.WarOrder(anna, "Charge", mine(run))
			end
		end
		-- The golem walks up behind them and throws
		if seconds > 15 then
			local x = run.Field.Castle.GateX - (if gate.Down then -20 else 150)
			local at = bodies[anna].At
			bodies[anna].At = Vector3.new(at.X + math.clamp(x - at.X, -25, 25), at.Y, at.Z)
		end
		local target = if gate.Down then nil else gate
		for _, body in run.War.Bodies do
			if gate.Down and body.Side < 0 and body.Kind == "Golem" and not body.Down then
				target = body
			end
		end
		if target and not me.Down then
			handlers.WarMove(anna, "Throw", target.X, target.Z)
			handlers.WarMove(anna, "Stomp", me.X, me.Z)
		end
		if gate.Down and open == 0 then
			open = seconds
		elseif gate.Down then
			check(broken == 1, "the gate still stands")
		end
	end
	local how = last("WarResult", anna)[1]
	print(`{try}: {if how.Won then "won" else "lost"} after {seconds} s, gate open after {open} s. {how.Text}`)
	wins += if how.Won then 1 else 0
	long += seconds / 8
	check(built == 0, "the ground is still there")
end
check(wins >= 5, `only {wins} of 8 won`)
check(long > 90 and long < 420, `a battle of {long} s`)
check((coins[anna] or 0) > 0 and #warned == 0, `warnings: {table.concat(warned, ", ")}`)
print("war_storm: ok")
