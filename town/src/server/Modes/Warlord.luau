--!strict
-- Rival warlord (WAR.md): all players together against one golem that holds three kingdoms, sends raids and grows for as long as he
-- is left alone. Take his gemstone to win. When he holds six kingdoms, or gets a gemstone of ours, the war is lost.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Config = require(Shared.Config.Modes.Warlord)
local Field = require(Shared.Config.Modes.Kingdoms)
local Land = require(Shared.World.Land)
local Realms = require(Shared.Sim.War.Realms)
local WarSim = require(Shared.Sim.WarSim)

local LordGolem = require(script.Parent.Parent.War.LordGolem)

local OURS, HIS = 1, 2

local Mode = {}

local lord: LordGolem.LordGolem? = nil
local since: number? = nil -- he holds enough
local joined = 0 -- how many have come to this war
local grown = 0 -- whole minutes he has been told about

local function many(run: any): number
	local count = 0
	for _ in run.Players do
		count += 1
	end
	return count
end

function Mode.Start(run: any)
	lord, since, joined, grown = nil, nil, 0, 0
	-- He comes first, so that his kingdoms are his from the start
	local new = LordGolem.New(run, HIS, Field.Starts[HIS] :: any, Config.Lord :: any)
	lord = new
	local owners: { [string]: number } = {}
	for _, id in Config.Holds do
		owners[id] = new.Side
	end
	Realms.Lay(run.War, owners)
end

function Mode.Join(run: any, player: Player)
	local start = Field.Starts[OURS]
	local x, z = start.X + (many(run) - 1) * Field.Apart, start.Z
	local at = Vector3.new(x, Land.TravelAt(x, z), z)
	run.Services.BodyService:Teleport(player, CFrame.lookAt(at, Vector3.new(start.LookX, at.Y, start.LookZ)))
	run.AddPlayer(player, OURS)
	joined += 1
	local now = lord
	if now and joined > 1 then
		-- More enemies, more courage; leaving again doesn't take it from him
		local more = Config.Lord.Health * Config.HealthPerPlayer
		now.Body.Most += more
		if not now.Body.Down then
			now.Body.Health += more
		end
	end
end

local function finish(run: any, win: boolean, text: string)
	local won: { [Player]: boolean }, coins: { [Player]: number } = {}, {}
	local held = math.min(math.floor(run.Clock / 60) * Config.Coins.PerMinute, Config.PerMinuteMost)
	for player in run.Players do
		won[player] = win
		coins[player] = (if win then Config.Coins.Won else Config.Coins.Lost) + held
	end
	run.Finish({ Won = won, Title = if win then "Victory!" else "Defeat", Text = text, Coins = coins })
end

function Mode.Step(run: any, dt: number, _: { WarSim.Event })
	local now = lord
	if now == nil then
		return
	end
	local war: WarSim.War = run.War
	local minutes = run.Clock / 60
	local more = math.min(Config.GrowthMost, Config.Growth * minutes) + Config.PerPlayer * (many(run) - 1)
	WarSim.Give(war, now.Side, more * dt / 60)
	now.Step(dt)
	if math.floor(minutes / 4) > grown then
		grown = math.floor(minutes / 4)
		run.Say("The warlord grows stronger. Don't leave him alone!", "Bad")
	end

	local lost, taker = Realms.Gems(war)
	if lost and taker then
		if lost == now.Body then
			finish(run, true, `{war.Sides[taker].Name} took the warlord's gemstone. The kingdoms are free.`)
		else
			finish(run, false, `The warlord took the gemstone of {lost.Name}.`)
		end
		return
	end
	local his = Realms.Held(war, HIS)
	since = if his >= Config.Loses then since or run.Clock else nil
	local from = since
	run.Info.Held = { Realms.Held(war, OURS), his }
	run.Info.Ahead = if from then HIS else 0
	run.Info.WinIn = if from then math.ceil(Config.LosesHold - (run.Clock - from)) else 0
	if from and run.Clock - from >= Config.LosesHold then
		finish(run, false, `The warlord holds {his} kingdoms. Nobody can stop him any more.`)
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
