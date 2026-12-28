--!strict
-- The giants wake (WAR.md): one of the seven sleepers gets up and walks at a castle, and everybody stands together against
-- him, on a battlefield that looks like his land. What he does is in Sim/War/GiantsSim; here he gets his place on the server, and players hear of him.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local GiantsConfig = require(Shared.Config.Modes.Giants)
local GiantsField = require(Shared.Sim.War.GiantsField)
local GiantsSim = require(Shared.Sim.War.GiantsSim)
local GolemConfig = require(Shared.Config.GolemConfig)
local Meshes = require(Shared.Meshes)
local ModeService = require(script.Parent.Parent.Services.ModeService)
local RealmConfig = require(Shared.Config.RealmConfig)
local WarSim = require(Shared.Sim.WarSim)

type Run = ModeService.Run
type State = { Fight: GiantsSim.Fight, Zero: number, Act: GiantsSim.Act?, Phase: string }

local TRY = "TryGiant" -- attribute of workspace: the key of the giant who is to wake, only in Studio

local states: { [Run]: State } = {}
local chosen: { [Run]: string } = {}
local last: string? = nil -- so that it is somebody else the next time

local Giants = {}

local function choose(): string
	local wanted = if RunService:IsStudio() then workspace:GetAttribute(TRY) else nil
	if type(wanted) == "string" and GiantsConfig.Giants[wanted] then
		return wanted
	end
	local ids: { string } = {}
	for id in GiantsConfig.Giants do
		if id ~= last then
			table.insert(ids, id)
		end
	end
	return ids[math.random(#ids)]
end

local function countPlayers(run: Run): number
	local many = 0
	for _ in run.Players do
		many += 1
	end
	return many
end

local function realmName(note: GiantsSim.Note): string
	local realm = if note.Realm then RealmConfig.Realms[note.Realm] else nil
	return if realm then realm.Name else "the kingdom"
end

local function publish(run: Run, state: State)
	local view: any = GiantsSim.View(state.Fight)
	local zero = workspace:GetServerTimeNow() - run.War.Clock
	if math.abs(zero - state.Zero) > 0.1 then
		state.Zero = zero
	end
	view.Zero = state.Zero
	run.Info = view
	-- A blow can't wait for the next state, or its warning would be too short
	local act = state.Fight.Act
	if act ~= state.Act or state.Fight.Phase ~= state.Phase then
		state.Act, state.Phase = act, state.Fight.Phase
		run.Tell(view)
	end
end

-- The land he sleeps in, and the castle of the kingdom he walks at. Before Start
function Giants.Field(run: Run, _player: Player)
	local id = choose()
	last, chosen[run] = id, id
	local giant = GiantsConfig.Giants[id]
	return { Land = giant.Region, Flat = GiantsConfig.Field.Flat, Castle = giant.Realm }
end

function Giants.Start(run: Run)
	local id = chosen[run]
	chosen[run] = nil
	local giant = GiantsConfig.Giants[id]
	local set = GolemConfig.Sculpted[giant.Kind]
	if set then
		Meshes.Want(`{set}Light`)
		Meshes.Want(set)
	end
	local fight = GiantsSim.New(run.War, id, 1, (run :: any).Field)
	local state: State = { Fight = fight, Zero = -math.huge, Act = nil, Phase = "" }
	states[run] = state
	publish(run, state)
end

function Giants.Join(run: Run, player: Player)
	local fight = states[run].Fight
	run.AddPlayer(player, GiantsConfig.Players, GiantsConfig.Squads)
	-- Before him, in the way to the castle, and beside the others
	local others: { { number } } = {}
	local own: WarSim.Body? = nil
	for _, body in run.War.Bodies do
		if body.Kind ~= "Golem" then
			continue
		elseif body.Side == player.UserId then
			own = body
		else
			table.insert(others, { body.X, body.Z })
		end
	end
	local field = fight.Field
	local x, z = GiantsField.StartOf(field, others)
	local him = run.War.Bodies[fight.Body]
	local ground = Vector3.new(x, field.HeightAt(x, z), z)
	run.Services.BodyService:Teleport(player, CFrame.lookAt(ground, Vector3.new(him.X, ground.Y, him.Z)))
	if own then
		local dx, dz = x - own.X, z - own.Z
		WarSim.MoveBody(run.War, own.Id, x, z)
		for _, squad in run.War.Squads do
			if squad.Side == own.Side then
				squad.X += dx
				squad.Z += dz
			end
		end
	end
	GiantsSim.SetPlayers(fight, countPlayers(run))
	run.Say(`{fight.Giant.Name}. {fight.Giant.Story}`, "Info", player)
end

function Giants.Leave(run: Run, _player: Player)
	GiantsSim.SetPlayers(states[run].Fight, math.max(1, countPlayers(run)))
end

local function finish(run: Run, fight: GiantsSim.Fight, won: boolean)
	local coins: { [Player]: number }, who: { [Player]: boolean } = {}, {}
	for player in run.Players do
		coins[player], who[player] = GiantsSim.CoinsFor(fight), won
	end
	local name = fight.Giant.Name
	local text = if won
		then `{name} lies down where he stood, and the castle is whole.`
		else "The castle is rubble tonight. By morning its people have built it up again."
	run.Finish({
		Won = who,
		Title = if won then "The giant sleeps" else "Nobody stopped him",
		Text = text,
		Coins = coins,
	})
end

function Giants.Step(run: Run, dt: number, _events: { any })
	local state = states[run]
	local fight = state.Fight
	for _, note in GiantsSim.Step(fight, dt) do
		local kind, name = note.Kind, fight.Giant.Name
		if kind == "Comes" then
			run.Say(`{name} walks at {realmName(note)}. Its soldiers have joined you.`, "Bad")
		elseif kind == "Reaches" then
			run.Say(`{name} is at the walls of {realmName(note)}!`, "Bad")
		elseif kind == "Falls" then
			run.Say(`The walls of {realmName(note)} have fallen.`, "Bad")
		elseif kind == "Kneels" then
			run.Say("He is on his knees. All at him now!", "Good")
		elseif kind == "GetsUp" then
			run.Say("He gets up. Away from his feet!", "Bad")
		elseif kind == "Sleeps" then
			run.Say(`{name} is tired. He lies down again.`, "Good")
		elseif kind == "Say" and note.Text then
			run.Say(note.Text, (note.Tone or "Info") :: any)
		elseif kind == "Won" or kind == "Lost" then
			finish(run, fight, kind == "Won")
		end
	end
	publish(run, state)
end

function Giants.Stop(run: Run)
	states[run] = nil
end

return Giants
