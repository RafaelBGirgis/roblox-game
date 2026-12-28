-- The wars over the kingdoms on the real server (WAR.md): War of the Seven Kingdoms and Rival warlord, with the real warlord whose
-- stone body alone is pretended. Who stands on which side, who takes over from whom, and every way in which a war ends.
--   lune run tests/war_modes.luau
local Stage = require("./war_stage")

local Loader, Environment, Vector3 = Stage.Loader, Stage.Environment, Stage.Vector3
local check, last, pass, newPlayer = Stage.check, Stage.last, Stage.pass, Stage.newPlayer
local handlers, bodies, coins, warned = Stage.handlers, Stage.bodies, Stage.coins, Stage.warned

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
local Realms = Loader.Require("src/shared/Sim/War/Realms.luau")
local Config = Loader.Require("src/shared/Config/Modes/Kingdoms.luau")
local Lone = Loader.Require("src/shared/Config/Modes/Warlord.luau")

local ann, ben, cat = newPlayer(1, "Ann", 0), newPlayer(2, "Ben", 100), newPlayer(3, "Cat", 200)
local function sound()
	check(#warned == 0, tostring(warned[1]))
end
local function lordOf(run)
	for id, side in run.War.Sides do
		if id < 0 then
			return side
		end
	end
	return nil
end
local function golemOf(run, side)
	for _, body in run.War.Bodies do
		if body.Side == side then
			return body
		end
	end
	return nil
end
local function give(run, side, many)
	local left = many
	for id in Config.Realms do
		if left > 0 then
			run.War.Places[id].Owner = side
			left -= 1
		end
	end
end

-- Alone: the warlord is on the other side
handlers.ModeGo(ann, "Kingdoms")
sound()
local run = ModeService:Now()
check(run and run.War.Sides[1].Team == 1, "no war")
check(math.abs(bodies[ann].At.X - Config.Starts[1].X) < 1, "Ann begins at the start")
local lord = lordOf(run)
check(lord and lord.Team == 2 and giants == 1 and shown[-300] ~= nil, "no warlord")
pass(20)
sound()
check(last("WarState", ann)[3].Held[1] == 0, "what the client is told")
local golem = golemOf(run, lord.Id)
check(math.abs(golem.X - Config.Starts[2].X) + math.abs(golem.Z - Config.Starts[2].Z) > 20, "the warlord stands still")

-- Ben takes over from him
WarSim.HurtBody(run.War, golem.Id, 1, 1)
run.War.Places.Rustgate.Owner = lord.Id
handlers.ModeGo(ben, "Kingdoms")
sound()
check(run.War.Sides[2].Team == 2, "both on one side")
check(run.War.Places.Rustgate.Owner == 2, "his kingdoms are Ben's now")
check(WarSim.CountSquads(run.War, 2) > 3, "his squads are Ben's now")
check(lordOf(run) == nil and giants == 0 and shown[-300] == nil, "he is still there")
handlers.ModeGo(cat, "Kingdoms")
check(run.War.Sides[3].Team == 1 and lordOf(run) ~= nil and giants == 1, "two against one, and he helps the one")
handlers.ModeLeave(cat)
check(lordOf(run) == nil, "even again")
handlers.ModeLeave(ben)
check(lordOf(run) ~= nil and lordOf(run).Team == 2, "and he fills the place that is left")
pass(1)
sound()

-- Four kingdoms, long enough
for id, squad in run.War.Squads do
	if squad.Side ~= 1 then
		WarSim.RemoveSquad(run.War, id)
	end
end
give(run, 1, 4)
pass(1)
check(last("WarState", ann)[3].Ahead == 1, "nobody is ahead")
for _ = 1, Config.WinHold + 2 do
	-- Nobody comes back for them here
	for id, squad in run.War.Squads do
		if squad.Side ~= 1 then
			WarSim.RemoveSquad(run.War, id)
		end
	end
	pass(1)
end
sound()
check(ModeService:Now() == nil, "four kingdoms don't win")
check(last("WarResult", ann)[1].Won and last("WarResult", ann)[1].Title == "Victory!", "the result")
check(coins[ann] == Config.Coins.Won + 4 * Config.Coins.PerKingdom, `coins: {coins[ann]}`)
check(giants == 0 and shown[-300] == nil, "the warlord stays behind")

-- The gemstone of the warlord
handlers.ModeGo(ann, "Warlord")
sound()
run = ModeService:Now()
lord = lordOf(run)
check(Realms.Held(run.War, 2) == #Lone.Holds and Realms.Held(run.War, 1) == 0, "what he holds from the start")
golem = golemOf(run, lord.Id)
local one = golem.Most
handlers.ModeGo(ben, "Warlord")
check(run.War.Sides[2].Team == run.War.Sides[1].Team and golem.Most > one, "together, and he braver")
pass(60)
sound()
WarSim.HurtBody(run.War, golem.Id, 1e6, 1)
pass(0.4)
local gem
for id, place in run.War.Places do
	if place.For then
		gem = id
	end
end
check(gem, "no gemstone")
for id, squad in run.War.Squads do
	if squad.Side < 0 then
		WarSim.RemoveSquad(run.War, id)
	end
end
local ids = {}
for index = 1, 3 do
	table.insert(ids, WarSim.AddSquad(run.War, 1, "Spears", golem.X + index * 5, golem.Z).Id)
end
handlers.WarOrder(ann, "Capture", ids, nil, nil, "Place", gem)
pass(Config.Gem.Seconds + 1)
sound()
check(ModeService:Now() == nil and last("WarResult", ben)[1].Won, "his gemstone doesn't win")

-- A gemstone closes again when the golem gets up, and ours loses the war
handlers.ModeGo(ann, "Warlord")
run = ModeService:Now()
lord = lordOf(run)
golem = run.GolemOf(ann)
WarSim.HurtBody(run.War, golem.Id, 1e6, lord.Id)
pass(0.4)
check(run.War.Places[`Gem {golem.Id}`] ~= nil, "ours lies open too")
pass(19)
check(run.War.Places[`Gem {golem.Id}`] == nil and not golem.Down, "and closes")
WarSim.HurtBody(run.War, golem.Id, 1e6, lord.Id)
pass(0.4)
run.War.Places[`Gem {golem.Id}`].Owner = lord.Id
pass(0.4)
check(ModeService:Now() == nil and not last("WarResult", ann)[1].Won, "losing it loses the war")

-- Six kingdoms in his hand
handlers.ModeGo(ann, "Warlord")
run = ModeService:Now()
lord = lordOf(run)
for id, squad in run.War.Squads do
	if squad.Side >= 0 then
		WarSim.RemoveSquad(run.War, id) -- nobody takes them back
	end
end
for _ = 1, Lone.LosesHold + 2 do
	if ModeService:Now() then
		give(run, lord.Id, 6)
	end
	pass(1)
end
sound()
check(ModeService:Now() == nil and not last("WarResult", ann)[1].Won, "six kingdoms don't lose")
check(giants == 0, "stone giants stay behind")
print("war_modes: ok")
