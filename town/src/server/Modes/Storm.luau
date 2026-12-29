--!strict
-- The battle for Harrowmead (WAR.md, "Battlefields"): the players' soldiers march out of their golems, break the gate and beat the
-- warlord who holds the castle. Whoever has neither a golem on its feet nor soldiers on the field has lost.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Battle = require(Shared.Sim.War.Battle)
local Config = require(Shared.Config.Modes.Storm)
local WarConfig = require(Shared.Config.WarConfig)
local WarSim = require(Shared.Sim.WarSim)

local LordGolem = require(script.Parent.Parent.War.LordGolem)

local OURS, HIS = 1, 2

local Mode = {}

local lord: LordGolem.LordGolem? = nil
local joined = 0

function Mode.Field(_run: any, _player: Player): any
	return { Land = Config.Realm, Castle = Config.Realm, Above = true }
end

function Mode.Start(run: any)
	joined = 0
	run.Rise = false -- a golem that falls has fallen
	local new = LordGolem.New(run, HIS, nil, Config.Lord :: any)
	lord = new
	Battle.ShutGate(run.War, new.Side)
end

function Mode.Join(run: any, player: Player)
	-- Everybody marches out by themselves, as many as there is room for
	local first: { string } = {}
	for kind, many in Config.Troops do
		for _ = 1, many do
			table.insert(first, kind)
		end
	end
	while #first > WarConfig.Most.SideSquads do
		table.remove(first)
	end
	run.AddPlayer(player, OURS, first, { Troops = Config.Troops })
	joined += 1
	local now = lord
	if now and joined > 1 then
		local troops: { [string]: number } = run.War.Sides[now.Side].Troops
		for kind, many in Config.Lord.Troops do
			troops[kind] = (troops[kind] or 0) + math.floor(many * run.War.Kinds[kind].Men * Config.MorePerPlayer + 0.5)
		end
		local more = Config.Lord.Health * Config.MorePerPlayer
		now.Body.Most += more
		if not now.Body.Down then
			now.Body.Health += more
		end
	end
end

local function menOf(war: WarSim.War, team: number): number
	local sum = 0
	for id, side in war.Sides do
		if side.Team == team then
			for _, men in WarSim.MenOf(war, id) do
				sum += men
			end
		end
	end
	return sum
end

local function finish(run: any, win: boolean, text: string)
	local won: { [Player]: boolean }, coins: { [Player]: number } = {}, {}
	for player in run.Players do
		won[player] = win
		coins[player] = if win then Config.Coins.Won else Config.Coins.Lost
	end
	run.Finish({ Won = won, Title = if win then "Victory!" else "Defeat", Text = text, Coins = coins })
end

function Mode.Step(run: any, dt: number, _: { WarSim.Event })
	local now = lord
	if now == nil then
		return
	end
	now.Step(dt)
	local war: WarSim.War = run.War
	run.Info.Ours, run.Info.His = menOf(war, OURS), menOf(war, HIS)
	run.Info.Left = math.ceil(Config.Seconds - run.Clock)
	local winner = Battle.Winner(war)
	if winner == OURS then
		local left: number = run.Info.Ours
		finish(
			run,
			true,
			if left > 0
				then `Harrowmead is yours. {left} of your soldiers are still standing.`
				else "Harrowmead is yours. Your golem stood alone at the end."
		)
	elseif winner then
		finish(run, false, "Your golem has fallen, and your soldiers are beaten.")
	elseif run.Clock > Config.Seconds then
		finish(run, false, "Night falls, and the castle has held.")
	end
end

function Mode.Stop(_: any)
	local now = lord
	lord = nil
	if now then
		now.Destroy()
	end
end

return Mode
