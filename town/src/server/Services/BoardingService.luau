--!strict
-- The soldiers' side of a fight on Battle Isle: runs Sim/BoardingSim for the golems that fight, throws ropes when a
-- player asks for it, lets stone giants do the same, and tells clients where everybody is.
--
-- BattleService owns the round and calls in here: Join and Leave with its entry, Restart when a round starts, Step on every
-- tick of a round, and Stomp, Hit and Knockdown when they happen. Step gives back who has taken a gemstone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BoardingConfig = require(Shared.Config.BoardingConfig)
local BoardingSim = require(Shared.Sim.BoardingSim)
local GolemConfig = require(Shared.Config.GolemConfig)
local GridConfig = require(Shared.Config.GridConfig)
local KingdomTypes = require(Shared.KingdomTypes)
local Parties = require(Shared.Sim.Parties)
local Remotes = require(Shared.Remotes)
local Validate = require(Shared.Util.Validate)

-- The part of BattleService's Entry that counts here. It is read again on every step.
export type Golem = {
	State: KingdomTypes.KingdomState,
	Player: Player?,
	Host: Model?,
	Position: Vector3, -- middle of the upper torso
	Look: Vector3, -- level
	Scale: number,
}

local BoardingService = { Priority = 58 }

local RIVALS = BoardingConfig.Rivals
local KINDS: { [string]: boolean } = {}
for _, kind in BoardingConfig.Trained do
	KINDS[kind] = true
end
local ORDERS: { [string]: boolean } = { Board = true, Home = true }

local random = Random.new()
local battle = BoardingSim.new(function(): number
	return random:NextNumber()
end)
local golems: { [number]: Golem } = {}
local services: { [string]: any } = {}
local thinkAt: { [number]: number } = {} -- stone giants, on the battle's clock
local chests: { [number]: boolean } = {} -- whose chest has enemies in it
local waited = 0
local sinceSent = 0

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- Body units between two golems, seen from above.
local function apart(a: Golem, b: Golem): number
	return flat(a.Position - b.Position).Magnitude / ((a.Scale + b.Scale) / 2)
end

-- The nearest golem that ropes can reach.
local function neighbour(townId: number): number?
	local own = golems[townId]
	local best: number? = nil
	local nearest = BoardingConfig.ReachUnits
	for id, other in golems do
		-- Of the stone giants only the one who goes for a player sends soldiers to them, see RivalService
		local rivals = services.RivalService
		local mine = own.Player ~= nil or other.Player == nil or rivals == nil or rivals:GoesFor(townId, id)
		if id ~= townId and other.Host and mine then
			local distance = apart(own, other)
			if distance <= nearest then
				best, nearest = id, distance
			end
		end
	end
	return best
end

local function board(townId: number, kinds: { [string]: boolean }?): (boolean, string?)
	local own = golems[townId]
	if own == nil or own.Host == nil then
		return false, "Get up first."
	end
	local target = neighbour(townId)
	if target == nil then
		return false, "Get closer to another golem."
	end
	local other = golems[target]
	local way = flat(own.Position - other.Position)
	local source = if way.Magnitude > 1e-3 then way.Unit else other.Look
	local right = other.Look:Cross(Vector3.yAxis)
	local direction = { X = source:Dot(right), Y = 0, Z = -source:Dot(other.Look) }
	return BoardingSim.Board(battle, townId, target, direction, kinds)
end

-- Players -------------------------------------------------------------------------------------------------------------

-- A list of kinds from a client; nil if it is not one.
local function readKinds(value: unknown): { [string]: boolean }?
	if typeof(value) ~= "table" then
		return nil
	end
	local list = value :: { [any]: any }
	local kinds: { [string]: boolean } = {}
	for index = 1, #BoardingConfig.Trained do
		local kind = list[index]
		if kind == nil then
			break
		elseif not Validate.Key(kind, KINDS) then
			return nil
		end
		kinds[kind] = true
	end
	return if next(kinds) then kinds else nil
end

local function onOrder(player: Player, order: unknown, picked: unknown)
	local golem = golems[player.UserId]
	if golem == nil or golem.Player ~= player or not Validate.Key(order, ORDERS) then
		return
	end
	local done: boolean, reason: string?
	if order == "Home" then
		done, reason = BoardingSim.Recall(battle, player.UserId)
	else
		local kinds = readKinds(picked)
		if kinds == nil then
			return
		end
		done, reason = board(player.UserId, kinds)
	end
	if not done and reason then
		Remotes.FireClient("Notify", player, reason, "Info")
	end
end

-- Stone giants --------------------------------------------------------------------------------------------------------

local function think(townId: number)
	local side = battle.Sides[townId]
	if battle.Clock < (thinkAt[townId] or 0) or side == nil then
		return
	end
	thinkAt[townId] = battle.Clock + 1
	local grip = side.Grip
	if grip and grip.Share >= RIVALS.HomeFrom then
		BoardingSim.Recall(battle, townId)
	elseif BoardingSim.AtHome(battle, townId) >= RIVALS.LeastWave and board(townId, nil) then
		thinkAt[townId] = battle.Clock + BoardingConfig.WaveSeconds + RIVALS.PauseSeconds
	end
end

-- Enemies in a chest: its doors stand open, so that everybody sees what happens to the gem.
local function lookAtChests()
	table.clear(chests)
	for _, unit in battle.Units do
		if unit.Status == "Aboard" and not chests[unit.On] and BoardingSim.Place(unit.Node) == "Chest" then
			chests[unit.On] = true
		end
	end
	for townId, golem in golems do
		-- RivalService moves the doors of stone giants, and BodyService those of players when they come and go
		local host = golem.Host
		if golem.Player and host then
			local doors = if chests[townId] then GolemConfig.DoorOpen else GolemConfig.DoorShut
			if host:GetAttribute("ChestDoor") ~= doors then
				host:SetAttribute("ChestDoor", doors)
			end
		end
	end
end

-- News ----------------------------------------------------------------------------------------------------------------

local function send()
	if #battle.Events > 0 then
		Remotes.FireAllClients("BoardingEvents", battle.Events)
		battle.Events = {}
	end
	if sinceSent >= BoardingConfig.SendSeconds then
		sinceSent = 0
		Remotes.FireAllClients("BoardingState", BoardingSim.Snapshot(battle))
	end
end

-- For BattleService ---------------------------------------------------------------------------------------------------

function BoardingService:Join(golem: Golem)
	local state = golem.State
	local players, soldiers = 0, 0
	for townId, other in golems do
		local side = battle.Sides[townId]
		if other.Player and side then
			players += 1
			soldiers += BoardingSim.ArmySize(side.Army)
		end
	end
	golems[state.TownId] = golem
	thinkAt[state.TownId] = nil
	-- Army is part of a player's town, without those who are in the mine or resting; stone giants get one that fits theirs
	local army = if golem.Player
		then BoardingSim.CleanArmy(Parties.ArmyAtHome(state))
		else BoardingSim.RivalArmy(#state.Buildings, if players > 0 then soldiers / players else nil)
	BoardingSim.Join(battle, state, army)
end

function BoardingService:Leave(townId: number)
	golems[townId] = nil
	chests[townId] = nil
	thinkAt[townId] = nil
	BoardingSim.Leave(battle, townId)
	-- At once, also when nobody is left to step
	sinceSent = BoardingConfig.SendSeconds
	send()
end

function BoardingService:Restart()
	table.clear(thinkAt)
	waited = 0
	BoardingSim.Restart(battle)
	lookAtChests()
	sinceSent = BoardingConfig.SendSeconds
	send()
end

-- The round is over. After a gem was taken everybody stays where they are, to enjoy it or not.
function BoardingService:Finish()
	if battle.Winner == nil then
		BoardingSim.Finish(battle)
		lookAtChests()
	end
	sinceSent = BoardingConfig.SendSeconds
	send()
end

-- While a round runs. Gives back the TownId that has taken a gemstone, once: the round is over then.
function BoardingService:Step(dt: number): number?
	if battle.Winner then
		return nil
	end
	waited += dt
	sinceSent += dt
	local stepped = false
	while waited >= BoardingConfig.StepSeconds do
		waited -= BoardingConfig.StepSeconds
		BoardingSim.Step(battle, BoardingConfig.StepSeconds)
		stepped = true
	end
	if stepped then
		lookAtChests()
	end
	for _, rope in BoardingSim.Ropes(battle) do
		local from, to = golems[rope.From], golems[rope.To]
		if from == nil or to == nil or apart(from, to) > BoardingConfig.SnapUnits then
			BoardingSim.Snap(battle, rope.From, rope.To)
		end
	end
	if battle.Winner == nil then
		for townId, golem in golems do
			if golem.Player == nil then
				think(townId)
			end
		end
	else
		sinceSent = BoardingConfig.SendSeconds
	end
	send()
	return battle.Winner
end

-- This golem's own stomp has landed.
function BoardingService:Stomp(townId: number)
	BoardingSim.Stomp(battle, townId)
end

function BoardingService:Hit(townId: number, grid: GridConfig.GridId, damage: number)
	BoardingSim.Hit(battle, townId, grid, damage)
end

function BoardingService:Knockdown(townId: number, seconds: number)
	BoardingSim.Knockdown(battle, townId, seconds)
end

function BoardingService:IsChestBoarded(townId: number): boolean
	return chests[townId] == true
end

-- How many enemies are on this golem.
function BoardingService:Boarders(townId: number): number
	local count = 0
	for _, unit in battle.Units do
		if unit.On == townId and unit.Status == "Aboard" then
			count += 1
		end
	end
	return count
end

-- Has soldiers who could go over now, or are on the ropes: a stone giant then walks up to somebody.
function BoardingService:WantsClose(townId: number): boolean
	local side = battle.Sides[townId]
	if side == nil or battle.Winner then
		return false
	end
	for _, unit in battle.Units do
		if unit.Owner == townId and unit.Status == "Crossing" then
			return true
		end
	end
	return battle.Clock >= math.max(side.NextWave, thinkAt[townId] or 0)
		and BoardingSim.AtHome(battle, townId) >= RIVALS.LeastWave
end

function BoardingService:Init(loaded: { [string]: any })
	services = loaded
end

function BoardingService:Start()
	Remotes.OnServerEvent("BoardingOrder", onOrder)
end

return BoardingService
