--!strict
-- Night hordes (WAR.md, HORDES.md): creatures climb out of the mine and up the players' golems, for their gemstones. The rules
-- are in Sim/War/HordesNight; here they meet the server: who defends, the towns that are fought over, what clients hear.
--
-- A town fights as in a battle: what breaks is a copy (TownService:BeginBattle), and the town itself is back afterwards.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Hordes = require(Shared.Config.Modes.Hordes)
local HordesNight = require(Shared.Sim.War.HordesNight)
local HordesTown = require(Shared.Sim.War.HordesTown)
local KingdomTypes = require(Shared.KingdomTypes)
local Meshes = require(Shared.Meshes)
local ModeService = require(script.Parent.Parent.Services.ModeService)
local WarSim = require(Shared.Sim.WarSim)

type Run = ModeService.Run
type Defender = { State: KingdomTypes.KingdomState, AwayAt: number?, Seen: boolean }
-- What clients are told with every step in which something is up: creatures on golems by side, packed by HordesTown, and events
export type Told = { Towns: { { Side: number, On: buffer } }, Events: { HordesNight.Event } }

local TEAM = 1
local MESHES = { "DeepShared" }

local ModeHordes = {}

local night: HordesNight.Night? = nil
local defenders: { [Player]: Defender } = {}
local quitting: { Player } = {} -- whose town could not come
local finished = false
local won: { [Player]: number } = setmetatable({}, { __mode = "k" }) :: any -- nights in a row, for this visit

local function standFor(run: Run, index: number): Vector3
	-- The first in the middle, the others beside it, away from the mine
	local turn = (index - 1) * 2.1 - 0.6
	local out = if index == 1 then 0 else Hordes.Beside
	local field = assert(run.Field, "no battlefield")
	local x = field.X + Hordes.Stand.X + math.cos(turn) * out
	local z = field.Z + Hordes.Stand.Z + math.sin(turn) * out
	return Vector3.new(x, field.HeightAt(x, z), z)
end

local function countOf(list: { [any]: any }): number
	local count = 0
	for _ in list do
		count += 1
	end
	return count
end

-- Looks a little past the mine: the camera gets behind it, and the golem would hide the fight
local function place(run: Run, player: Player, index: number)
	local at, mine = standFor(run, index), Hordes.Holes[1].At
	local field = assert(run.Field, "no battlefield")
	local there = Vector3.new(field.X + mine.X, at.Y, field.Z + mine.Z)
	run.Services.BodyService:Teleport(player, CFrame.lookAt(at, there) * CFrame.Angles(0, math.rad(Hordes.Turn), 0))
end

-- The meadow before the mine, by night
function ModeHordes.Field(_run: Run, _player: Player)
	return Hordes.Field
end

function ModeHordes.Start(_run: Run)
	night, finished = nil, false
	table.clear(defenders)
	table.clear(quitting)
	for _, set in MESHES do
		Meshes.Want(set)
	end
end

function ModeHordes.Join(run: Run, player: Player)
	run.AddPlayer(player, TEAM, nil, { Troops = Hordes.Troops })
	place(run, player, countOf(defenders) + 1)
	local state: KingdomTypes.KingdomState? = run.Services.TownService:BeginBattle(player)
	local body = run.GolemOf(player)
	if state == nil or body == nil then
		if state then
			run.Services.TownService:EndBattle(player)
		end
		run.Say("Your town is not ready for the night yet.", "Bad", player)
		table.insert(quitting, player)
		return
	end
	local now = night
	if now == nil then
		local dice = Random.new()
		now = HordesNight.new(run.War, 1 + (won[player] or 0), TEAM, function(): number
			return dice:NextNumber()
		end, run.Field)
		night = now
	end
	defenders[player] = { State = state, AwayAt = nil, Seen = false }
	HordesNight.Join(now :: HordesNight.Night, player.UserId, body.Id, state, state.Army or {}, 1)
	run.Say("Night falls. Something is climbing out of the mine.", "Bad", player)
end

function ModeHordes.Leave(run: Run, player: Player)
	if defenders[player] then
		defenders[player] = nil
		run.Services.TownService:EndBattle(player)
	end
	if night then
		HordesNight.Leave(night, player.UserId)
	end
end

function ModeHordes.Stop(run: Run)
	for player in defenders do
		run.Services.TownService:EndBattle(player)
	end
	table.clear(defenders)
	table.clear(quitting)
	night = nil
end

-- How each golem stands, and whether it ran away from the night
local function lookAt(run: Run, now: HordesNight.Night)
	local field = assert(run.Field, "no battlefield")
	local index = 0
	for player, defender in defenders do
		index += 1
		local golem, body = now.Golems[player.UserId], run.GolemOf(player)
		local host: Model? = run.Services.BodyService:GetHost(player)
		if golem == nil or body == nil then
			continue
		end
		golem.Body = body.Id
		if host then
			local look: Vector3 = run.Services.BodyService:Look(player)
			local scale = host:GetAttribute("BodyScale")
			golem.Yaw = math.atan2(-look.X, -look.Z)
			golem.Scale = if type(scale) == "number" then scale else golem.Scale
		end
		local dx, dz = body.X - field.X - Hordes.Stand.X, body.Z - field.Z - Hordes.Stand.Z
		if dx * dx + dz * dz <= Hordes.Leash ^ 2 then
			defender.AwayAt = nil
		elseif defender.AwayAt == nil then
			defender.AwayAt = run.Clock
			run.Say("Turn back! The horde is at the mine, and your people need you there.", "Bad", player)
		elseif run.Clock - defender.AwayAt >= Hordes.AwaySeconds then
			defender.AwayAt = nil
			place(run, player, index)
		end
	end
end

local function sayWhat(run: Run, now: HordesNight.Night, event: HordesNight.Event)
	local kind, count = event.Kind, event.Count or 0
	if kind == "Wave" then
		if Hordes.Waves[count].King then
			run.Say(`The last wave, and {Hordes.King.Name} leads it.`, "Bad")
		else
			run.Say(`Wave {count} of {#Hordes.Waves}. Here they come!`, "Bad")
		end
	elseif kind == "Calm" then
		run.Say("Beaten back! Your wounded are on their feet again. Call them out.", "Good")
	elseif kind == "Open" then
		run.Say(`The ground breaks open in {Hordes.Holes[count].Name}. Squads that hold the hole shut it.`, "Bad")
	elseif kind == "Shut" then
		run.Say("The hole is shut. Nothing comes out of it any more.", "Good")
	elseif kind == "Held" or kind == "Fallen" then
		for player in defenders do
			if player.UserId == event.Side then
				run.Say(
					if kind == "Held"
						then "They have hold of your gemstone! Stomp to shake them off."
						else "Your gemstone is gone.",
					"Bad",
					player
				)
			elseif kind == "Fallen" then
				run.Say("A gemstone is gone. The others still hold!", "Bad", player)
			end
		end
	elseif kind == "Dawn" then
		run.Night(false)
		run.Say("The sun is up, and the rest of them run.", "Good")
	elseif kind == "Lost" and next(now.Golems) then
		run.Say("The gemstone is gone. The horde goes home with it.", "Bad")
	end
end

local function finish(run: Run, now: HordesNight.Night)
	finished = true
	local dawn = now.Phase == "Dawn"
	local coins: { [Player]: number }, winners: { [Player]: boolean } = {}, {}
	for player, defender in defenders do
		winners[player] = dawn
		coins[player] = HordesNight.Coins(now, defender.State)
		ModeService:Reward(player, 0, HordesNight.Spoils(now, defender.State))
		if dawn then
			won[player] = (won[player] or 0) + 1
		end
	end
	run.Finish({
		Won = winners,
		Coins = coins,
		Title = if dawn then "Dawn" else "The night is lost",
		Text = if dawn
			then `Night {now.Level} is over, and {now.Beaten} creatures went back into the mine. Your town is whole again. The next night will be harder.`
			else `You held out until wave {now.Wave} of {#Hordes.Waves}. Your gemstone and your town are back, whole. Try walls and towers on the side they climb.`,
	})
end

function ModeHordes.Step(run: Run, dt: number, events: { WarSim.Event })
	while #quitting > 0 do
		local player = table.remove(quitting) :: Player
		if run.Players[player] then
			ModeService:Leave(player)
		end
	end
	local now = night
	if now == nil or finished then
		return
	end
	lookAt(run, now)
	HordesNight.Step(now, dt, events)

	local towns = {}
	local grips: { [string]: number } = {}
	for player, defender in defenders do
		local golem = now.Golems[player.UserId]
		if golem then
			local town = golem.Town
			if #town.Foes > 0 or defender.Seen then
				defender.Seen = #town.Foes > 0
				table.insert(towns, { Side = player.UserId, On = HordesTown.Pack(town) })
			end
			if town.Held or town.Taken then
				grips[tostring(player.UserId)] = if town.Taken then 1 else math.round(town.Grip * 100) / 100
			end
		end
	end
	local touched: { [number]: boolean } = {}
	for _, event in now.Events do
		sayWhat(run, now, event)
		if (event.Kind == "Broken" or event.Kind == "Hit") and event.Side then
			touched[event.Side] = true
		end
	end
	for side in touched do
		run.Services.StateService:Touch(side)
	end
	if #towns > 0 or #now.Events > 0 then
		local told: Told = { Towns = towns, Events = table.clone(now.Events) }
		run.Tell(told)
	end
	table.clear(now.Events)

	local info = run.Info
	info.Phase = now.Phase
	info.Wave, info.Waves = now.Wave, #Hordes.Waves
	info.Level = now.Level
	info.Seconds = math.max(0, math.ceil(now.PhaseEnds - now.Clock))
	info.Left = HordesNight.Left(now)
	info.Grips = grips
	if (now.Phase == "Dawn" or now.Phase == "Lost") and now.Clock >= now.PhaseEnds then
		finish(run, now)
	end
end

return ModeHordes
