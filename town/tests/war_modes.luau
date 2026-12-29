-- The wars over the kingdoms on the real server (WAR.md): War of the Seven Kingdoms and Rival warlord. The ground and the warlord's
-- stone body are pretended, everything else is real: whole wars, map and battles, of a player who does the simplest things.
--   lune run tests/war_modes.luau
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
local state -- of the campaign that runs
local Campaign = table.clone(Loader.Require("src/shared/Sim/War/Campaign.luau"))
local newCampaign = Campaign.New
Campaign.New = function(rules)
	state = newCampaign(rules)
	return state
end
Loader.Replace("src/shared/Sim/War/Campaign.luau", Campaign)
local ModeService = Stage.Load()
local Kingdoms = Loader.Require("src/shared/Config/Modes/Kingdoms.luau")
local Lone = Loader.Require("src/shared/Config/Modes/Warlord.luau")
Environment.Random.new = function()
	return {
		NextNumber = function()
			return math.random()
		end,
	}
end
math.randomseed(11)

local ann, ben, cat = newPlayer(1, "Ann", 0), newPlayer(2, "Ben", 100), newPlayer(3, "Cat", 200)
local home = bodies[ann].At
local function sound()
	check(#warned == 0, tostring(warned[1]))
end
local function infoOf(player)
	return last("WarState", player)[3]
end
local function board(player)
	return last("WarBoard", player)[1]
end

-- Who stands on which side, and who takes over from whom
handlers.ModeGo(ann, "Kingdoms")
pass(1)
sound()
local run = ModeService:Now()
check(run and run.Field == nil and bodies[ann].At.X == home.X, "a war begins on the map, and nobody is moved")
check(next(run.War.Squads) == nil and next(run.War.Bodies) == nil, "soldiers in the overworld")
local info = infoOf(ann)
check(info.Armies["1"].Team == 1 and info.Armies["-2"].Team == 2 and info.Held[1] == 1, "no warlord")
check(board(ann).RealmHarrowmead.Color == "Blue" and board(ann).RealmHoarhold.Color == "Grey", "colours")
handlers.ModeGo(ben, "Kingdoms")
pass(1)
info = infoOf(ben)
check(info.Armies["2"].Team == 2 and info.Armies["-2"] == nil, "Ben doesn't take over from the warlord")
handlers.ModeGo(cat, "Kingdoms")
handlers.ModeLeave(ben)
pass(1)
info = infoOf(ann)
check(info.Armies["3"].Team == 1 and info.Armies["-2"] ~= nil, "he does not come back")
handlers.WarTap(ann, "RealmNowhere", 0, 0)
handlers.WarTap(ann, nil, 0 / 0, 0)
handlers.WarTap(ann, "Army1", 0, 0)
handlers.WarTap(ann, "RealmHoarhold", 0, 0)
pass(0.4)
check(infoOf(ann).Armies["1"].Realm == "Hoarhold", "a tap on a kingdom")
check(board(ann)["Army-2"].Beside == "RealmRustgate" and board(ann).Army1.Beside == nil, "who stands beside a kingdom")
local odds = infoOf(ann).Armies["1"].Odds
check(odds.RealmHoarhold == "Good" and odds.RealmRustgate and odds.RealmHarrowmead == nil, "no odds")

-- On the way there it becomes too strong: one warning, and a new one only for a new order
local function warnings()
	local many = 0
	for _, call in Stage.Sent do
		many += if call.Name == "WarSay" and string.find(tostring(call.Args[1]), "too strong") then 1 else 0
	end
	return many
end
local before, hoarhold = warnings(), state.Realms.Hoarhold
check(before == 0, "warned without a reason")
local guards = hoarhold.Troops
hoarhold.Troops = { Shieldwall = 40 }
pass(1)
check(warnings() == 1, `{warnings()} warnings on the way`)
handlers.WarTap(ann, "RealmHoarhold", 0, 0)
check(warnings() == 2, "no warning for the new order")
hoarhold.Troops = guards

-- Ann storms it, Cat comes along
handlers.WarTap(cat, "RealmHoarhold", 0, 0)
pass(12)
sound()
check(run.Field and run.Field.Spec.Castle == "Hoarhold" and built == 1, "no battle at the gate")
check(run.War.Sides[1].Team == 1 and run.War.Sides[3].Team == 1 and run.War.Sides[3].Troops, "both of them")
check(infoOf(ann).Fight.Attacker == 1 and infoOf(ann).Fight.Men[2] > 20, "guards on the walls")
handlers.ModeGo(ben, "Kingdoms")
pass(2)
sound()
check(run.War.Sides[2] and next(run.War.Sides[2].Troops) == nil, "he brings soldiers from far away")
-- Whoever falls in one battle walks again after it
run.GolemOf(ann).Down = true
pass(0.2)
check(bodies[ann].Share == 0 and bodies[ann].Sitting, "a fallen golem walks")
run.EndBattle()
check(bodies[ann].Share > 0 and not bodies[ann].Sitting, "can't walk in the next battle")
handlers.ModeLeave(ben)
handlers.ModeLeave(cat)
handlers.ModeLeave(ann)
pass(1)
sound()
check(ModeService:Now() == nil and built == 0 and bodies[ann].At.X == home.X and bodies[ann].Held == nil, "not home")

-- Whole wars ------------------------------------------------------------------------------------------------------------------

local function mine(war, id)
	local list = {}
	for squadId, squad in war.Squads do
		if squad.Side == id then
			table.insert(list, squadId)
		end
	end
	return list
end

-- One second of somebody who fights simply: everybody out, at the gate, at the golem
local function fight(run, player, seconds)
	local war, id = run.War, player.UserId
	local me = run.GolemOf(player)
	if me == nil or run.Info.Over then
		return
	end
	if seconds % 6 == 0 then
		handlers.WarRecruit(player, "All")
	end
	local gate = if war.Gate then war.Bodies[war.Gate] else nil
	local shut = gate and not gate.Down
	local isIn = gate and war.Sides[gate.Side].Team == war.Sides[id].Team
	local target, least = nil, 320
	for _, body in war.Bodies do
		if body.Kind == "Golem" and not body.Down and war.Sides[body.Side].Team ~= war.Sides[id].Team then
			target = body
		end
	end
	if target == nil then
		for _, squad in war.Squads do
			local far = math.abs(squad.X - me.X) + math.abs(squad.Z - me.Z)
			if war.Sides[squad.Side].Team ~= war.Sides[id].Team and far < least then
				target, least = squad, far
			end
		end
	end
	if seconds % 5 == 0 and seconds > 8 then
		if shut and not isIn then
			handlers.WarOrder(player, "Attack", mine(war, id), nil, nil, "Body", gate.Id)
		elseif not shut then
			handlers.WarOrder(player, "Charge", mine(war, id))
		end
	end
	if shut and not isIn then
		target = gate
	end
	if me.Down then
		return
	end
	if not isIn and seconds > 12 and target then
		local x, z = target.X - (if shut then 130 else 36), target.Z + (if seconds % 4 < 2 then 26 else -26)
		local at = bodies[player].At
		bodies[player].At =
			Vector3.new(at.X + math.clamp(x - at.X, -25, 25), at.Y, at.Z + math.clamp(z - at.Z, -25, 25))
	end
	if target then
		handlers.WarMove(player, "Throw", target.X, target.Z)
		handlers.WarMove(player, "Stomp", me.X, me.Z)
	end
end

-- On the map: home when few are left, else at the nearest kingdom that isn't theirs
local function march(run, player)
	local tokens = run.Board.Tokens
	local army = run.Info.Armies[tostring(player.UserId)]
	local at = tokens[`Army{player.UserId}`]
	if army == nil or at == nil or army.Held > 0 then
		return
	end
	local few = at.Men < 6
	local own = if army.Team == 1 then "Blue" else "Red"
	local best, least = nil, math.huge
	for id, token in tokens do
		if token.Realm and (token.Color == own) == few then
			local far = math.sqrt((token.X - at.X) ^ 2 + (token.Z - at.Z) ^ 2)
			if far < least then
				best, least = id, far
			end
		end
	end
	if best then
		handlers.WarTap(player, best, 0, 0)
	else
		for id, token in tokens do
			if not token.Realm and token.Color ~= own then
				handlers.WarTap(player, id, 0, 0)
			end
		end
	end
end

local function war(id, players, most)
	for _, player in players do
		handlers.ModeGo(player, id)
	end
	local run = ModeService:Now()
	check(run, `no {id}`)
	local seconds, fights, fightAt, long, inFight = 0, 0, 0, 0, 0
	while ModeService:Now() == run and seconds < most do
		if run.Field then
			if fights ~= run.Fight then
				fights, fightAt = run.Fight, seconds
				for _, player in players do
					local body = bodies[player]
					check(body.Share > 0 and not body.Sitting, `{id}: their golem can't walk in battle {fights}`)
				end
			end
			inFight += 1
			long = math.max(long, seconds - fightAt)
			for _, player in players do
				fight(run, player, seconds - fightAt)
			end
		elseif seconds % 3 == 0 then
			for _, player in players do
				march(run, player)
			end
		end
		pass(1)
		seconds += 1
		sound()
	end
	check(ModeService:Now() == nil, `{id} never ends`)
	local how = last("WarResult", players[1])[1]
	print(
		`{id}, {#players} playing: {if how.Won then "won" else "lost"} after {math.floor(seconds / 60)} min, {seconds - inFight} s on the map, {fights} battles, the longest {long} s. {how.Text}`
	)
	check(built == 0 and bodies[players[1]].At.X == home.X, "not home")
	return how.Won, seconds, fights
end

local paid = coins[ann] or 0
local TRIES = 3
local won, long = 0, 0
for _ = 1, TRIES do
	local ok, seconds = war("Kingdoms", { ann }, 7200)
	won += if ok then 1 else 0
	long += seconds / TRIES
end
check(won >= TRIES * 0.6, `only {won} of {TRIES} won`)
check(long > 240 and long < 2400, `wars of {long} s`)
check(coins[ann] > paid and Kingdoms.Coins.Won > 0, "no coins")
won = 0
for _ = 1, TRIES do
	won += if war("Warlord", { ann }, 9000) then 1 else 0
end
check(won >= 1, "nobody can beat the warlord")
war("Warlord", { ann, ben }, 9000)
check(Lone.Rules.Win[2] == 6, "six kingdoms")

-- Who does nothing at all loses
handlers.ModeGo(ann, "Warlord")
for _ = 1, 3600 do
	if ModeService:Now() then
		pass(1)
	end
end
sound()
check(ModeService:Now() == nil and not last("WarResult", ann)[1].Won, "won by doing nothing")
print("war_modes: ok")
