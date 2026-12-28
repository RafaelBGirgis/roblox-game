--!strict
-- The giants wake (WAR.md): one of the seven sleepers gets up and walks at the kingdoms, and everybody stands together against
-- him. What he does is in Sim/War/GiantsSim; here he gets his place on the server, and players hear of him.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local GiantsConfig = require(Shared.Config.Modes.Giants)
local GiantsField = require(Shared.Sim.War.GiantsField)
local GiantsSim = require(Shared.Sim.War.GiantsSim)
local GolemConfig = require(Shared.Config.GolemConfig)
local Land = require(Shared.World.Land)
local Meshes = require(Shared.Meshes)
local ModeService = require(script.Parent.Parent.Services.ModeService)
local RealmConfig = require(Shared.Config.RealmConfig)

type Run = ModeService.Run
type State = { Fight: GiantsSim.Fight, Open: { BasePart }, Zero: number, Act: GiantsSim.Act?, Phase: string }

local TRY = "TryGiant" -- attribute of workspace: the key of the giant who is to wake, only in Studio
local STREAM_SECONDS = 6
local REACH = 190 -- studs round Wake in which the invisible stones are his, when he shares a region with others

local states: { [Run]: State } = {}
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

-- Nobody bumps into the place where he lay while he is up
local function openBed(giant: GiantsConfig.Giant): { BasePart }
	local opened: { BasePart } = {}
	local island = workspace:FindFirstChild("Island")
	local region = island and island:FindFirstChild(giant.Region)
	local from = if giant.Only then region else region and region:FindFirstChild(giant.Landmark, true)
	if from == nil then
		return opened
	end
	for _, part in from:GetDescendants() do
		if not part:IsA("BasePart") or not part.CanCollide then
			continue
		end
		if giant.Only then
			local dx, dz = part.Position.X - giant.Wake[1], part.Position.Z - giant.Wake[2]
			if part.Name ~= "Solid" or dx * dx + dz * dz > REACH * REACH then
				continue
			end
		end
		part.CanCollide = false
		table.insert(opened, part)
	end
	return opened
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

function Giants.Start(run: Run)
	local id = choose()
	last = id
	local giant = GiantsConfig.Giants[id]
	local set = GolemConfig.Sculpted[giant.Kind]
	if set then
		Meshes.Want(`{set}Light`)
		Meshes.Want(set)
	end
	local fight = GiantsSim.New(run.War, id, 1)
	local state: State = { Fight = fight, Open = openBed(giant), Zero = -math.huge, Act = nil, Phase = "" }
	states[run] = state
	publish(run, state)
end

local function isBlocked(x: number, z: number, scale: number): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	-- Another golem in the way does count
	params.RespectCanCollide = true
	local at = Vector3.new(x, Land.TravelAt(x, z) + 3.2 * scale, z)
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(at), Vector3.new(2, 4, 2) * scale, params) do
		if not part:IsA("Terrain") then
			return true
		end
	end
	for _, host in CollectionService:GetTagged("TownHost") do
		if host:IsA("Model") then
			local there = host:GetPivot().Position
			if (there.X - x) ^ 2 + (there.Z - z) ^ 2 < (GiantsConfig.Start.Apart * 0.8) ^ 2 then
				return true
			end
		end
	end
	return false
end

function Giants.Join(run: Run, player: Player)
	local state = states[run]
	local fight = state.Fight
	local host: Model?, _ = run.Services.BodyService:GetHost(player)
	local scale = if host then tonumber(host:GetAttribute("BodyScale")) or 8 else 8
	local him = run.War.Bodies[fight.Body]
	local x, z = GiantsField.StartOf(fight.Id, 1, function(atX: number, atZ: number): boolean
		return isBlocked(atX, atZ, scale)
	end)
	local ground = Vector3.new(x, Land.TravelAt(x, z), z)
	task.spawn(function()
		pcall(function()
			player:RequestStreamAroundAsync(ground, STREAM_SECONDS)
		end)
	end)
	local aim = if him then Vector3.new(him.X, ground.Y, him.Z) else ground + Vector3.zAxis
	run.Services.BodyService:Teleport(player, CFrame.lookAt(ground, aim))
	run.AddPlayer(player, GiantsConfig.Players, GiantsConfig.Squads)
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
	local standing = 0
	for _, wall in fight.Walls do
		standing += if wall.Fallen then 0 else 1
	end
	local name = fight.Giant.Name
	local text = if not won
		then "The kingdoms on his way are rubble tonight. By morning their people have built them up again."
		elseif standing == #fight.Walls then `{name} lies in his bed again, and not one wall has fallen.`
		else `{name} lies in his bed again. The people build up again what he broke.`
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
	local state = states[run]
	states[run] = nil
	if state then
		for _, part in state.Open do
			part.CanCollide = true
		end
	end
end

return Giants
