-- The giants wake on the real server (WAR.md, "Battlefields"): the ground is pretended, everything else is real. Two players stand
-- apart before the giant, their soldiers march out, they tire him out, one leaves, and both come home as they were.
--   lune run tests/war_giants_field.luau
local Stage = require("./war_stage")

local Loader, Environment, Vector3 = Stage.Loader, Stage.Environment, Stage.Vector3
local check, last, pass, newPlayer = Stage.check, Stage.last, Stage.pass, Stage.newPlayer
local handlers, bodies, coins, warned = Stage.handlers, Stage.bodies, Stage.coins, Stage.warned

local built = 0
Loader.Replace("src/server/World/FieldBuilder.luau", {
	Build = function()
		built += 1
		return {
			BreakGate = function() end,
			Destroy = function()
				built -= 1
			end,
		}
	end,
})
Environment.workspace.GetServerTimeNow = function()
	return os.clock()
end
local ModeService = Stage.Load()
local GiantsConfig = Loader.Require("src/shared/Config/Modes/Giants.luau")
Environment.Random.new = function()
	return {
		NextNumber = function()
			return math.random()
		end,
	}
end

local anna, ben = newPlayer(1, "Anna", 100), newPlayer(2, "Ben", 200)
local home = { [anna] = bodies[anna].At, [ben] = bodies[ben].At }

local function giantOf(run)
	for _, body in run.War.Bodies do
		if body.Kind == "Giant" then
			return body
		end
	end
	return nil
end
local function squadsOf(run, side)
	local list = {}
	for id, squad in run.War.Squads do
		if squad.Side == side then
			table.insert(list, id)
		end
	end
	return list
end

local function play(fights, leaves)
	local ok, reason = ModeService:Go(anna, "Giants")
	check(ok, `does not start: {reason} {table.concat(warned, " ")}`)
	local run = ModeService:Now()
	check(run.Field and run.Field.Castle and built == 1, "no battlefield")
	check(ModeService:Join(ben), "Ben cannot join")
	local a, b, him = bodies[anna].At, bodies[ben].At, giantOf(run)
	check(math.abs(run.GolemOf(anna).X - a.X) < 1, "her golem fights elsewhere")
	check(math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2) >= GiantsConfig.Start.Apart - 0.1, "they stand in each other")
	check(math.sqrt((a.X - him.X) ^ 2 + (a.Z - him.Z) ^ 2) < GiantsConfig.Start.Away + 5, "far from him")
	check(him.Most > GiantsConfig.Health, "he is no stronger against two")
	local seconds, most = 0, 0
	while ModeService:Now() == run and seconds < 800 do
		pass(1)
		seconds += 1
		if ModeService:Now() ~= run then
			break
		end
		if leaves and seconds == 40 then
			ModeService:Leave(ben)
			check(him.Most == GiantsConfig.Health, "he does not notice that Ben is gone")
			check(math.abs(bodies[ben].At.X - home[ben].X) < 1, "Ben is not at home")
		end
		for _, player in if fights then { anna, ben } else {} do
			local me = if run.Players[player] then run.GolemOf(player) else nil
			if me == nil or me.Down then
				continue
			end
			local mine = squadsOf(run, player.UserId)
			most = math.max(most, #mine)
			if seconds % 6 == 0 then
				handlers.WarRecruit(player, "All")
			end
			if seconds % 5 == 0 and #mine > 0 and not him.Safe then
				handlers.WarOrder(player, "Attack", mine, nil, nil, "Body", him.Id)
			end
			local at = bodies[player].At
			local dx, dz = him.X - at.X, him.Z - at.Z
			local far = math.sqrt(dx * dx + dz * dz)
			if far > him.Radius + 40 then
				bodies[player].At = Vector3.new(at.X + dx / far * 20, at.Y, at.Z + dz / far * 20)
			end
			handlers.WarMove(player, "Throw", him.X, him.Z)
			handlers.WarMove(player, "Stomp", me.X, me.Z)
		end
	end
	local how = last("WarResult", anna)[1]
	print(`{if how.Won then "won" else "lost"} after {seconds} s, {most} squads out. {how.Text}`)
	check(built == 0 and bodies[anna].Held == nil, "the ground is still there")
	check(math.abs(bodies[anna].At.X - home[anna].X) < 1, "not at home")
	return how.Won, seconds
end

local lost, long = play(false, false)
check(not lost and long > 150, "won by doing nothing")
local wins = 0
for try = 1, 4 do
	local won, seconds = play(true, try > 2)
	wins += if won then 1 else 0
	check(seconds > 60 and seconds < 420, `{seconds} s`)
end
check(wins >= 3, `only {wins} of 4 won`)
check((coins[anna] or 0) > 0 and #warned == 0, `warnings: {table.concat(warned, ", ")}`)
print("war_giants_field: ok")
