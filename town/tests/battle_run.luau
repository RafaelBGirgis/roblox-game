-- Plays whole rounds with the real BattleService, RivalService and stone giants, on a flat round isle with a simple
-- stand-in for physics and for the other services. Finds errors that only show while things run, and shows how
-- players of different skill do against the stone giants.
--     cd town && ~/tools/lune/lune run tests/battle_run.luau          (a minute and a half; run.py plays the parts at once)
--     cd town && ~/tools/lune/lune run tests/battle_run.luau 12       (one part: 5, 12, 50 buildings, or eight players)
--     cd town && ~/tools/lune/lune run tests/battle_run.luau 12 20    (20 rounds: how often a gemstone decides)
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Loader = require("./roblox_loader")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local STEP = 1 / 30
local PART = process.args[1]
local NO_ARMY = process.args[3] == "none" -- the player never trained anybody
local ROUNDS = tonumber(process.args[2]) or 3 -- of every case
local now = 1000

-- Engine --------------------------------------------------------------------------------------------------------

local dataModel = roblox.Instance.new("DataModel")
local workspace = dataModel:GetService("Workspace")

-- Lune knows these properties but gives them no value
local function newInstance(class)
	local item = roblox.Instance.new(class)
	if class == "Part" then
		item.Position = Vector3.zero
		item.AssemblyMass = 1000
		item.AssemblyLinearVelocity = Vector3.zero
	end
	return item
end
roblox.implementMethod("BasePart", "SetNetworkOwner", function() end)

local function pivotTo(model, place)
	assert(place.X == place.X, "bad place")
	local turn = place * model.PrimaryPart.CFrame:Inverse()
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local at = turn * part.CFrame
			part.CFrame, part.Position = at, at.Position -- Lune keeps the two apart
		end
	end
end
roblox.implementMethod("Model", "PivotTo", pivotTo)
roblox.implementMethod("Model", "GetPivot", function(model)
	return model.PrimaryPart.CFrame
end)

local seed = 7
local function roll()
	seed = (seed * 48271) % 2147483647
	return seed / 2147483647
end
local random = {
	NextNumber = function(_, from, to)
		return (from or 0) + ((to or 1) - (from or 0)) * roll()
	end,
	NextInteger = function(_, from, to)
		return math.min(to, from + math.floor(roll() * (to - from + 1)))
	end,
	NextUnitVector = function()
		return Vector3.new(roll() - 0.5, roll() - 0.5, roll() - 0.499).Unit
	end,
}

local isleCenter, isleRadius
local rays = 0
local function onIsle(at)
	return (Vector3.new(at.X, 0, at.Z) - Vector3.new(isleCenter.X, 0, isleCenter.Z)).Magnitude <= isleRadius
end
local function raycast(_, from, way)
	rays += 1
	if onIsle(from) and from.Y >= isleCenter.Y and from.Y + way.Y <= isleCenter.Y then
		return { Position = Vector3.new(from.X, isleCenter.Y, from.Z) }
	end
	return nil
end
roblox.implementMethod("Workspace", "Raycast", raycast)
roblox.implementMethod("Workspace", "GetServerTimeNow", function()
	return now
end)
workspace.Gravity = 196.2

local handlers, sent, heartbeat = {}, {}, nil
local Players = { List = {} }
local closing, leaving
Players.PlayerRemoving = {
	Connect = function(_, action)
		leaving = action
	end,
}
local environment = Loader.Environment
local oldService = environment.game.GetService
environment.workspace = workspace
environment.Instance = { new = newInstance }
environment.Random = {
	new = function()
		return random
	end,
}
environment.RaycastParams = {
	new = function()
		return {}
	end,
}
environment.PhysicalProperties = roblox.PhysicalProperties
environment.warn = function(...)
	error(table.concat({ ... }, " "), 2)
end
environment.task = require("@lune/task")
local Remotes = {
	OnServerEvent = function(name, action)
		handlers[name] = action
	end,
	FireClient = function(name)
		sent[name] = (sent[name] or 0) + 1
	end,
}
local tally = {}
local soldiers = {} -- BoardingEvents by kind
local winners = {} -- of every round: { Reason, Mine, At }
local roundAt = 0
local lastState, lastBoarding
function Remotes.FireAllClients(name, payload)
	sent[name] = (sent[name] or 0) + 1
	if name == "BattleEvents" then
		for _, event in payload do
			tally[event.Kind] = (tally[event.Kind] or 0) + 1
			tally.Last = event
			tally.Reason = event.Reason or tally.Reason
			if event.Kind == "RoundStart" then
				roundAt = now
			elseif event.Kind == "RoundEnd" then
				table.insert(winners, {
					Gem = event.Reason == "Gemstone",
					Mine = event.To ~= nil and event.To > 0,
					Seconds = now - roundAt,
				})
			end
			if event.Kind == "Hit" and event.Grid == "Chest" then
				tally.ChestHit = (tally.ChestHit or 0) + 1
			elseif event.Kind == "Fell" then
				local who = (if event.To < 0 then "Rival" else "Player") .. (if event.From then "Pushed" else "Alone")
				tally[who] = (tally[who] or 0) + 1
			elseif event.Kind == "Down" then
				local who = if event.To < 0 then "RivalDown" else "PlayerDown"
				tally[who] = (tally[who] or 0) + 1
			end
		end
	elseif name == "BoardingEvents" then
		for _, event in payload do
			soldiers[event.Kind] = (soldiers[event.Kind] or 0) + 1
		end
	elseif name == "BoardingState" then
		lastBoarding = payload
	elseif name == "BattleState" then
		lastState = payload
	end
end
environment.game = {
	GetService = function(_, name)
		if name == "Players" then
			return Players
		elseif name == "RunService" then
			return {
				IsServer = function()
					return true
				end,
				Heartbeat = {
					Connect = function(_, action)
						heartbeat = action
					end,
				},
			}
		elseif name == "CollectionService" then
			return {
				AddTag = function(_, item, tag)
					item:AddTag(tag)
				end,
			}
		end
		return oldService(nil, name)
	end,
	BindToClose = function(_, action)
		closing = action
	end,
}
Loader.Replace("src/shared/Remotes.luau", Remotes)

-- Other services --------------------------------------------------------------------------------------------------

local RULES = Loader.Require("src/shared/Config/BattleConfig.luau").Rules
local TownConfig = Loader.Require("src/shared/Config/TownConfig.luau")
local BattleSim = Loader.Require("src/shared/Sim/BattleSim.luau")
local BoardingSim = Loader.Require("src/shared/Sim/BoardingSim.luau")
local BoardingConfig = Loader.Require("src/shared/Config/BoardingConfig.luau")
local GolemConfig = Loader.Require("src/shared/Config/GolemConfig.luau")
local KingdomMaker = Loader.Require("src/shared/Sim/KingdomMaker.luau")
isleCenter, isleRadius = RULES.Isle.Center, RULES.Isle.Radius

local bodies, towns, copies, rewards = {}, {}, {}, {}
local HOME = CFrame.new(20, 12, 30)

local function part(name, size, at, parent)
	local item = roblox.Instance.new("Part")
	item.Name, item.Size, item.CFrame, item.Position, item.Parent = name, size, CFrame.new(at), at, parent
	return item
end
local function makeBody(player, scale)
	local model = roblox.Instance.new("Model")
	model.PrimaryPart = part("UpperTorso", Vector3.new(2, 1.6, 1) * scale, Vector3.new(0, 3.2 * scale, 0), model)
	part("Head", Vector3.new(1.2, 1.2, 1.2) * scale, Vector3.new(0, 4.62 * scale, 0), model)
	model:SetAttribute("BodyScale", scale)
	model.Parent = workspace
	bodies[player] = {
		Model = model,
		Scale = scale,
		Knock = Vector3.zero,
		Rise = 0,
		Walk = Vector3.zero,
		Share = 1,
		Fighting = false,
	}
	pivotTo(model, HOME)
end
local BodyService = {}
function BodyService:GetHost(player)
	return bodies[player] and bodies[player].Model, 0
end
function BodyService:SetSitting() end
function BodyService:Teleport(player, spot)
	bodies[player].Knock, bodies[player].Rise = Vector3.zero, 0
	pivotTo(bodies[player].Model, spot)
end
function BodyService:Push(player, velocity)
	bodies[player].Knock += Vector3.new(velocity.X, 0, velocity.Z)
	bodies[player].Rise = math.max(bodies[player].Rise, velocity.Y)
end
function BodyService:SetSpeedShare(player, share)
	bodies[player].Share = share
end
function BodyService:HoldScale(player, scale)
	local body = bodies[player]
	local size = scale or TownConfig.Kingdom.Tiers[towns[player.UserId].Tier].Scale
	body.Scale = size
	body.Model:SetAttribute("BodyScale", size)
end
function BodyService:SetFighting(player, fighting)
	bodies[player].Fighting = fighting
	bodies[player].Walk = Vector3.zero
end
local WorldService = {}
function WorldService:IsleSpawn(index)
	assert(index >= 1 and index <= RULES.MaxFighters, "bad spawn")
	local angle = index / RULES.MaxFighters * 2 * math.pi
	local at = isleCenter + Vector3.new(math.cos(angle), 0, math.sin(angle)) * isleRadius * 0.6 + Vector3.new(0, 14, 0)
	return environment.CFrame.lookAt(at, isleCenter + Vector3.new(0, 14, 0))
end
function WorldService:IsOnIsle(at)
	return onIsle(at)
end
local TownService = {}
function TownService:GetState(townId)
	return towns[townId]
end
function TownService:BeginBattle(player)
	local copy = table.clone(towns[player.UserId])
	copy.Buildings = {}
	for index, building in towns[player.UserId].Buildings do
		copy.Buildings[index] = table.clone(building)
	end
	copies[player] = copy
	return copy
end
function TownService:GiveSpoils(player, spoils)
	assert(copies[player], "spoils without a fight")
	rewards[player] = rewards[player] or {}
	for resource, amount in spoils do
		rewards[player][resource] = (rewards[player][resource] or 0) + amount
	end
end
function TownService:EndBattle(player)
	assert(copies[player], "EndBattle twice")
	copies[player] = nil
end

-- `skill` 0..1: how often and how well this player acts
local function addPlayer(userId, size, skill)
	local player = { UserId = userId, Name = `P{userId}`, DisplayName = `P{userId}`, Parent = Players, Skill = skill }
	towns[userId] = KingdomMaker.Rival(userId, player.Name, size, roll)
	towns[userId].Army = if NO_ARMY then {} else BoardingSim.RivalArmy(size)
	makeBody(player, TownConfig.Kingdom.Tiers[towns[userId].Tier].Scale)
	table.insert(Players.List, player)
	return player
end

local BattleService = Loader.Require("src/server/Services/BattleService.luau")
local BoardingService = Loader.Require("src/server/Services/BoardingService.luau")
local RivalService = Loader.Require("src/server/Services/RivalService.luau")
local StateService = { Shown = {} }
function StateService:Show(state)
	StateService.Shown[state.TownId] = state
end
function StateService:Hide(townId)
	assert(StateService.Shown[townId], "hid a town nobody saw")
	StateService.Shown[townId] = nil
end
local closePairs, closed = 0, 0
BattleService.Close:Connect(function(a, b, isClose)
	assert(a ~= b and a.View.TownId ~= b.View.TownId)
	closePairs += if isClose then 1 else -1
	closed += if isClose then 1 else 0
	assert(closePairs >= 0, "a pair ended twice")
	assert((table.find(BattleService:CloseTo(a.View.TownId), b) ~= nil) == isClose)
end)
local services = {
	StateService = StateService,
	BodyService = BodyService,
	WorldService = WorldService,
	TownService = TownService,
	BattleService = BattleService,
	RivalService = RivalService,
	BoardingService = BoardingService,
}
RivalService:Init(services)
BoardingService:Init(services)
BattleService:Init(services)
BattleService:Start()
BoardingService:Start()

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function hostOf(townId)
	for player, body in bodies do
		if player.UserId == townId then
			return body.Model
		end
	end
	for _, model in workspace:GetChildren() do
		if model:GetAttribute("TownId") == townId then
			return model
		end
	end
	return nil
end

local function play(player, body)
	local mine = body.Model.PrimaryPart.Position
	local best, least = nil, math.huge
	for _, fighter in lastState.Fighters do
		local host = hostOf(fighter.TownId)
		if fighter.TownId ~= player.UserId and fighter.Status ~= "Down" and host then
			local distance = flat(host:FindFirstChild("UpperTorso").Position - mine).Magnitude
			if distance < least then
				best, least = host, distance
			end
		end
	end
	if best == nil then
		body.Walk = Vector3.zero
		return
	end
	local way = flat(best:FindFirstChild("UpperTorso").Position - mine)
	local aim = way.Unit
	local inside = flat(isleCenter - mine)
	body.Walk = if inside.Magnitude > isleRadius * 0.85 then inside.Unit elseif least > 24 then aim else Vector3.zero
	if roll() < STEP * (0.8 + 3 * player.Skill) then
		local moves = if least < 36 then { "Shove", "Shove", "Stomp" } else { "Volley", "Dash" }
		handlers.BattleMove(player, moves[random:NextInteger(1, #moves)], aim, false)
	end
	-- Soldiers go over when somebody is near, and stomps shake off those of others
	if roll() < STEP * player.Skill then
		handlers.BoardingOrder(player, "Board", BoardingConfig.Trained)
	end
	if BoardingService:Boarders(player.UserId) > 0 and roll() < STEP * player.Skill then
		handlers.BattleMove(player, "Stomp", aim, false)
	end
	if roll() < STEP * 0.3 * player.Skill then
		handlers.BattleMove(player, "Brace", aim, true)
	end
end

local function physics()
	for _, body in bodies do
		local torso = body.Model.PrimaryPart
		local stand = 3.2 * body.Scale
		local grounded = body.Rise <= 0
			and if body.Fighting
				then onIsle(torso.Position) and torso.Position.Y - stand <= isleCenter.Y + 0.5
				else true
		body.Rise = if grounded then 0 else body.Rise - 196 * STEP
		body.Knock *= math.exp(-3.2 * STEP)
		local move = (
			body.Walk * 38 * math.sqrt(body.Scale / 4) * body.Share
			+ body.Knock
			+ Vector3.new(0, body.Rise, 0)
		) * STEP
		local at = torso.Position + move
		if grounded and body.Fighting then
			at = Vector3.new(at.X, isleCenter.Y + stand, at.Z)
		end
		local look = if body.Walk.Magnitude > 0.1 then body.Walk else torso.CFrame.LookVector
		pivotTo(body.Model, environment.CFrame.lookAt(at, at + flat(look)))
	end
	for _, model in workspace:GetChildren() do
		local root = model:FindFirstChild("Root")
		if root then
			local velocity = root.AssemblyLinearVelocity
			assert(velocity.X == velocity.X and velocity.Magnitude < 1e4, "bad velocity")
			local turn = root:FindFirstChildOfClass("AlignOrientation").CFrame
			pivotTo(model, CFrame.new(root.Position + velocity * STEP) * turn.Rotation)
		end
	end
end

local function run(seconds, check)
	for _ = 1, math.floor(seconds / STEP) do
		now += STEP
		for _, player in Players.List do
			if
				BattleService:IsFighting(player.UserId)
				and bodies[player]
				and lastState
				and lastState.Phase == "Round"
			then
				play(player, bodies[player])
			end
		end
		physics()
		heartbeat(STEP + 1e-6)
		if check then
			check()
		end
	end
end

local function rivals()
	local count = 0
	for _, fighter in lastState.Fighters do
		count += if fighter.TownId < 0 then 1 else 0
	end
	return count
end

-- Checks ------------------------------------------------------------------------------------------------------------

run(1)
assert(lastState.Phase == "Waiting" and #lastState.Fighters == 0)

local watcher = addPlayer(99, 10, 0) -- stays at home the whole time
local small = addPlayer(50, 2, 1)
handlers.BattleEnter(small, true)
assert(not BattleService:IsFighting(50), "a town of two buildings got in")

for _, case in { { 5, 0.2 }, { 5, 0.8 }, { 12, 0.2 }, { 12, 0.8 }, { 50, 0.2 }, { 50, 0.8 } } do
	if PART and PART ~= tostring(case[1]) then
		continue
	end
	table.clear(tally)
	local me = addPlayer(case[1] * 10 + case[2] * 10, case[1], case[2])
	local whole = towns[me.UserId].Buildings[1].Health
	handlers.BattleEnter(me, true)
	assert(BattleService:IsFighting(me.UserId))
	run(1.5)
	assert(rivals() == RULES.MinFighters - 1, "rivals did not come")
	-- What must be ignored
	for _, bad in { "Fly", 5, Vector3.zero, Vector3.new(0 / 0, 0, 0), Vector3.new(9, 9, 9) } do
		handlers.BattleMove(me, "Shove", bad, false)
		handlers.BattleMove(me, bad, Vector3.xAxis, false)
	end
	handlers.BattleMove(watcher, "Shove", Vector3.xAxis, false)
	table.clear(winners)
	table.clear(soldiers)
	local boardedDoors = 0
	while #winners < ROUNDS do
		run(1, function()
			for _, body in { bodies[me] } do
				local open = body.Model:GetAttribute("ChestDoor") == GolemConfig.DoorOpen
				if lastState.Phase == "Round" and BoardingService:IsChestBoarded(me.UserId) then
					assert(open, "the doors must show who is inside")
					boardedDoors += 1
				end
			end
		end)
	end
	local function n(kind)
		return tally[kind] or 0
	end
	print(
		string.format(
			"%2d buildings, skill %.1f: knocked out %d, fell %d | rivals knocked out %d, pushed off %d, fell alone %d",
			case[1],
			case[2],
			n("PlayerDown"),
			n("PlayerPushed") + n("PlayerAlone"),
			n("RivalDown"),
			n("RivalPushed"),
			n("RivalAlone")
		)
	)
	print(
		string.format(
			"   shots %d, shoves %d, stomps %d, hits %d (%d on the chest), braces %d, broken %d",
			n("Shot"),
			n("Shove"),
			n("Stomp"),
			n("Hit"),
			n("ChestHit"),
			n("BraceOn"),
			n("BuildingBroken")
		)
	)
	local gems, gemsMine, wins, seconds = 0, 0, 0, 0
	for _, round in winners do
		gems += if round.Gem then 1 else 0
		gemsMine += if round.Gem and round.Mine then 1 else 0
		wins += if round.Mine then 1 else 0
		seconds += round.Seconds
		assert(round.Gem or round.Seconds > RULES.RoundSeconds - 1, "a round ended early for no reason")
	end
	print(
		string.format(
			"   %d rounds of %d s: %d won by a gemstone (%d by the player), %d by points; the player won %d",
			#winners,
			seconds / #winners,
			gems,
			gemsMine,
			#winners - gems,
			wins
		)
	)
	print(
		string.format(
			"   ropes %d, torn %d, landed %d, knocked out %d, gems held %d, freed %d, the chest was open for %d s",
			soldiers.Rope or 0,
			soldiers.Snap or 0,
			soldiers.Landed or 0,
			soldiers.Out or 0,
			soldiers.Held or 0,
			soldiers.Freed or 0,
			boardedDoors * STEP
		)
	)
	assert((soldiers.Rope or 0) > 0 and (soldiers.Landed or 0) > 0, "nobody was boarded")
	assert((soldiers.Taken or 0) == gems, "a gem was taken and nobody won")
	assert(n("RoundEnd") == ROUNDS and n("Hit") > 0)
	assert(#lastBoarding.Sides == #lastState.Fighters, "soldiers without a golem")
	assert(n("ChestHit") > 0, "nobody was hit in the chest")
	assert(closed > 0, "nobody ever came close")
	assert(next(StateService.Shown), "clients never saw the rivals")
	-- Boarding: a win by the gemstone ends the round, whatever the points say
	run(RULES.BreakSeconds + 3)
	assert(lastState.Phase == "Round" and not BattleService:Win(12345, "Gemstone"))
	assert(BattleService:Win(me.UserId, "Gemstone") and closePairs == 0)
	run(1)
	assert(tally.RoundEnd == ROUNDS + 1 and tally.Reason == "Gemstone")
	assert(lastState.Phase == "Break" and lastState.Winner == me.UserId)
	assert(not BattleService:Win(me.UserId, "Gemstone"), "won in the break")
	handlers.BattleEnter(me, false)
	run(1)
	assert(BattleService:IsFighting(me.UserId), "left too soon")
	run(RULES.LeaveSeconds)
	assert(not BattleService:IsFighting(me.UserId))
	assert((bodies[me].Model.PrimaryPart.Position - HOME.Position).Magnitude < 1, "not home")
	assert(bodies[me].Share == 1 and not bodies[me].Fighting and copies[me] == nil)
	assert(towns[me.UserId].Buildings[1].Health == whole)
	print(`   took home {(rewards[me] or {}).Wood or 0} wood, {(rewards[me] or {}).Ore or 0} ore`)
	run(2)
	assert(#lastState.Fighters == 0 and lastState.Phase == "Waiting", "rivals stayed behind")
	assert(#lastBoarding.Sides == 0, "soldiers stayed behind")
end
assert((bodies[watcher].Model.PrimaryPart.Position - HOME.Position).Magnitude < 1, "a peaceful giant was moved")

if PART and PART ~= "eight" then
	print("battle run: all checks passed")
	process.exit(0)
end

-- Eight players: rivals make room; dying, leaving the game and shutting down give everything back
local eight = {}
for index = 1, 8 do
	eight[index] = addPlayer(index, 6 + index * 2, 0.7)
	handlers.BattleEnter(eight[index], true)
	run(3)
end
run(RULES.Rivals.StayAfterHit + 30)
assert(rivals() == 0, "rivals did not make room")
local ninth = addPlayer(9, 9, 1)
handlers.BattleEnter(ninth, true)
assert(not BattleService:IsFighting(9), "a ninth got in")

local dead = eight[1]
local old = bodies[dead]
bodies[dead] = nil
old.Model:Destroy()
run(1)
makeBody(dead, 4)
run(RULES.DownSeconds + 1)
assert(bodies[dead].Fighting and bodies[dead].Model.PrimaryPart.Position.Z < -1000, "not back on the isle")

local gone = eight[2]
gone.Parent = nil
leaving(gone)
table.remove(Players.List, table.find(Players.List, gone))
bodies[gone] = nil
assert(copies[gone] == nil and not BattleService:IsFighting(2))

table.clear(sent)
rays = 0
local begun = os.clock()
run(60)
print(
	string.format(
		"seven players: %.2f ms per step here (with the stand-in physics), %d rays",
		(os.clock() - begun) / 60 * STEP * 1000,
		rays
	)
)
print(
	`per second: BattleState {math.floor((sent.BattleState or 0) / 6) / 10}, BattleEvents {math.floor(
		(sent.BattleEvents or 0) / 6
	) / 10}`
)
closing()
assert(next(copies) == nil, "a town was not given back")
print("battle run: all checks passed")
