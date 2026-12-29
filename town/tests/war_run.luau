-- The war's server (WAR.md): the real ModeService with a pretend mode, pretend bodies and two pretend players. Joining, orders,
-- blows, a golem that goes down and gets up, errors in a mode, and that everybody comes home as they were.
--   lune run tests/war_run.luau
local Stage = require("./war_stage")

local Loader, Vector3, Players = Stage.Loader, Stage.Vector3, Stage.Players
local check, last, pass, newPlayer = Stage.check, Stage.last, Stage.pass, Stage.newPlayer
local everybody, attributes, tried, warned = Stage.everybody, Stage.attributes, Stage.tried, Stage.warned
local handlers, bodies, coins, towns, deep = Stage.handlers, Stage.bodies, Stage.coins, Stage.towns, Stage.deep

Loader.Replace("src/shared/Config/ModeConfig.luau", {
	Kingdoms = {
		On = true,
		Name = "Test war",
		Text = "",
		Icon = "Castle",
		Order = 1,
		People = 36,
		Open = true,
		Most = 2,
	},
	Off = { On = false, Name = "Off", Text = "", Icon = "Castle", Order = 2, People = 0, Open = true, Most = 2 },
})

local WarConfig = Loader.Require("src/shared/Config/WarConfig.luau")
local WarSim = Loader.Require("src/shared/Sim/WarSim.luau")
local WarView = Loader.Require("src/shared/WarView.luau")

-- A mode that only notes what it is told
local heard, breaks = {}, nil
local asked = nil
local mode = {
	Start = function(run)
		table.insert(heard, "Start")
		local foe = WarSim.WildId(run.War)
		WarSim.AddSide(run.War, foe, { Name = "Foe", Team = 9, Color = "Red" })
		run.Info.Foe = foe
		WarSim.AddPlace(run.War, { Id = "Hill", Name = "Hill", X = 60, Z = 0, Radius = 40, Seconds = 5 })
	end,
	Join = function(run, player)
		table.insert(heard, "Join " .. player.Name)
		run.Say(`Welcome, {player.Name}`, "Info", player)
		run.AddPlayer(player, 1)
	end,
	Leave = function(_, player)
		table.insert(heard, "Leave " .. player.Name)
	end,
	Step = function(run)
		if breaks then
			error("broken on purpose")
		elseif run.Info.End then
			run.Finish(run.Info.End)
		end
	end,
	Ask = function(_, player, action, a)
		asked = `{player.Name} {action} {a}`
	end,
	Stop = function()
		table.insert(heard, "Stop")
	end,
}
Loader.Replace("src/server/Modes/Kingdoms.luau", mode)

local ModeService = Stage.Load()

local ann, ben, cat = newPlayer(1, "Ann", 0), newPlayer(2, "Ben", 100), newPlayer(3, "Cat", 200)

-- Who may start
handlers.ModeGo(ann, 7)
handlers.ModeGo(ann, "Nothing")
check(ModeService:Now() == nil, "nonsense started a war")
handlers.ModeGo(ann, "Off")
check(ModeService:Now() == nil, "a mode that is off started")
towns[1].MostPeople = 5
handlers.ModeGo(ann, "Kingdoms")
check(ModeService:Now() == nil, "a small town started a war")
towns[1].MostPeople = 40
deep[ann] = true
handlers.ModeGo(ann, "Kingdoms")
check(ModeService:Now() == nil, "somebody in the mine started a war")
deep[ann] = nil

handlers.ModeGo(ann, "Kingdoms")
local run = ModeService:Now()
check(run ~= nil, "no war: " .. tostring(warned[1]))
check(ModeService:IsIn(ann) and not ModeService:IsIn(ben), "who is in it")
check(last("ModeState", ann)[1].In == true and last("ModeState", ben)[1].In == false, "everybody hears of it")
local toldAt, saidAt = 0, 0
for index, one in Stage.Sent do
	if one.Player == ann and one.Name == "ModeState" and one.Args[1].In then
		toldAt = index
	elseif one.Player == ann and one.Name == "WarSay" then
		saidAt = index
	end
end
check(toldAt > 0 and saidAt > toldAt, "what a mode says on joining comes before the screen that shows it")
check(WarSim.CountSquads(run.War, 1) == 3, "the first squads")
check(bodies[ann].Share == WarConfig.Golem.Speed, "a golem at war walks faster")

-- What clients get reads back the same
local view = WarView.New()
WarView.Read(view, last("WarState", ann)[1])
check(view.Sides[1].Name == "Ann" and view.Places.Hill ~= nil, "the state on the client")
local mine = {}
for id, squad in view.Squads do
	check(squad.Men == run.War.Kinds[squad.Kind].Men, "men on the client")
	table.insert(mine, id)
end
check(last("WarState", ben) == nil, "somebody outside heard of the war")

-- Orders
handlers.WarOrder(ann, "Capture", mine, nil, nil, "Place", "Hill")
handlers.WarOrder(ben, "Move", mine, 0, 0)
handlers.WarOrder(ann, "Move", { "x" }, 0, 0)
handlers.WarOrder(ann, "Move", mine, 0 / 0, 0)
handlers.WarOrder(ann, "Fly", mine, 0, 0)
handlers.WarOrder(ann, "Attack", mine, 0, 0, "Body", 1.5)
for _, id in mine do
	check(run.War.Squads[id].Order.Place == "Hill", "an order that nobody may give was obeyed")
end
pass(20)
check(run.War.Places.Hill.Owner == 1, "the hill is taken")
WarView.ReadMoves(view, last("WarMoves", ann)[1])
for id, squad in run.War.Squads do
	check(math.abs(view.Squads[id].X - squad.X) < 0.2, "moves on the client")
end

-- A second player, and no third
handlers.ModeGo(ben, "Kingdoms")
handlers.ModeGo(cat, "Kingdoms")
check(ModeService:IsIn(ben) and not ModeService:IsIn(cat), "a mode for two players")
check(run.War.Sides[2].Color ~= run.War.Sides[1].Color, "every player has a colour")

-- Blows of a golem
local foe = run.Info.Foe
local victim = WarSim.AddSquad(run.War, foe, "Spears", 25, 0)
local before = victim.Health
handlers.WarMove(ann, "Stomp", 0, 0)
handlers.WarMove(ann, "Jump", 0, 0)
pass(0.2)
check(victim.Health > before - 30, "a stomp needs a moment")
pass(0.8)
check(victim.Health < before - 20, "a stomp hurts")
local after = victim.Health
handlers.WarMove(ann, "Stomp", 0, 0)
pass(0.4)
check(victim.Health > after - 30, "stomps need a pause")

-- Down, sitting, and up again
WarSim.RemoveSquad(run.War, victim.Id)
local golem = run.GolemOf(ann)
WarSim.HurtBody(run.War, golem.Id, 1e6, foe)
pass(1)
check(golem.Down and bodies[ann].Sitting and bodies[ann].Share == 0, "a beaten golem sits down")
pass(WarConfig.Golem.DownSeconds + 1)
check(not golem.Down and not bodies[ann].Sitting and golem.Health > 0, "and gets up again")

-- Held: a mode moves the body itself
run.Hold(ann, true)
bodies[ann].At = Vector3.new(500, 30, 0)
pass(0.5)
check(golem.X ~= 500 and golem.Safe, "a held golem stays")
run.Hold(ann, false)

handlers.ModeAsk(ben, "Wagon", 3)
check(asked == "Ben Wagon 3", "asking the mode")
asked = nil
handlers.ModeAsk(cat, "Wagon", 3)
handlers.ModeAsk(ben, "Wagon", {})
check(asked == nil, "nonsense asked")

-- One leaves, the war goes on
bodies[ben].At = Vector3.new(900, 30, 0)
handlers.ModeLeave(ben)
check(not ModeService:IsIn(ben) and ModeService:Now() == run, "one leaves")
check(math.abs(bodies[ben].At.X - 100) < 0.1 and bodies[ben].Share == 1, "and is where they were before")
check(run.War.Sides[2] == nil, "nothing of theirs stays")

-- The end
run.Info.End = { Won = { [ann] = true }, Title = "Won", Text = "", Coins = { [ann] = 1e9 } }
pass(0.5)
check(ModeService:Now() == nil and not ModeService:IsIn(ann), "it ends")
check(coins[ann] == WarConfig.MostCoins, "no more coins than there may be")
check(last("WarResult", ann)[1].Won == true, "the result")
check(run.Folder.Gone, "its parts are gone")
check(heard[#heard] == "Stop", "the mode hears of it")

-- An error in a mode ends the run only
breaks = true
handlers.ModeGo(ann, "Kingdoms")
pass(0.5)
check(ModeService:Now() == nil and not ModeService:IsIn(ann), "a broken mode ends")
check(#warned == 1, "and says why")
breaks = nil

-- In Studio, for everybody
attributes.TryMode = "Kingdoms"
tried.Fire()
check(ModeService:IsIn(ann) and ModeService:IsIn(ben), "TryMode")
table.remove(everybody, 1)
Players.PlayerRemoving.Fire(ann)
Players.PlayerRemoving.Fire(ben)
check(ModeService:Now() == nil, "nobody left, no war")
print("war_run: ok")
