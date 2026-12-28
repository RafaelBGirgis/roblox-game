--!strict
-- The hero inside the golem (HERO.md, "Coming and going"), behind Inside.On(). A player asks to go inside: the
-- golem sits down where it stands and waits there (BodyService:BecomeHero), and the player's body, as the hero of its
-- golem kind, stands at Inside.Start on a stage of its own, far from the island. Asking to leave, dying, leaving the game
-- and anything that moves the golem or takes it into a fight end the visit: the player is the golem again where it sat.
--
-- The stage has no parts here: each player's own machine draws its kingdom there and builds the ground. So a hero's place
-- gives no rights at all. Paint, Build and every other remote are checked as they always were.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local GolemConfig = require(Shared.Config.GolemConfig)
local Inside = require(Shared.Inside)
local InsideConfig = require(Shared.Config.InsideConfig)
local InsideRules = require(Shared.InsideRules)
local KingdomTypes = require(Shared.KingdomTypes)
local Remotes = require(Shared.Remotes)

local InsideService = { Priority = 60 }

local TICK = 0.1

local services: { [string]: any } = {}
local book = InsideRules.new()

local function notify(player: Player, text: string)
	Remotes.FireClient("Notify", player, text, "Bad")
end

local function tell(player: Player, visit: InsideRules.Visit?, state: KingdomTypes.KingdomState?)
	if player.Parent ~= Players then
		return
	end
	Remotes.FireClient("InsideState", player, {
		Inside = visit ~= nil,
		Slot = if visit then visit.Slot else 0,
		Hero = if state and GolemConfig.Kinds[state.Golem] then state.Golem else GolemConfig.Default,
	})
end

local function facts(player: Player): InsideRules.Facts
	local battle: any, deep: any, boarding: any = services.BattleService, services.DeepService, services.BoardingService
	local host: Model? = services.BodyService:GetHost(player)
	local humanoid = if host then host:FindFirstChildOfClass("Humanoid") else nil
	local id = player.UserId
	return {
		Body = host ~= nil and (humanoid == nil or humanoid.Health > 0),
		Town = services.TownService:GetState(id) ~= nil,
		Fighting = (battle ~= nil and battle:IsFighting(id) == true)
			or (services.ModeService ~= nil and services.ModeService:IsIn(player)),
		Deep = deep ~= nil and deep:IsDeep(player) == true,
		Boarded = boarding ~= nil and (boarding:IsChestBoarded(id) == true or boarding:Boarders(id) > 0),
	}
end

-- The ground a hero begins on, in the world, looking into the room it stands before, or at the heart of a cavern
local function startOf(state: KingdomTypes.KingdomState, slot: number): CFrame
	local grid, start, look = Inside.Start(state)
	local low, high = Inside.Room(grid)
	local at = Inside.Origin(slot) + start
	if look and (look - start).Magnitude > 0.1 then
		return CFrame.lookAt(at, Inside.Origin(slot) + look)
	end
	local ahead = if (low.Z + high.Z) / 2 >= start.Z then 1 else -1
	return CFrame.lookAt(at, at + Vector3.new(0, 0, ahead))
end

local function leave(player: Player)
	local visit = InsideRules.Leave(book, player.UserId, os.clock())
	if visit == nil then
		return
	end
	local ok, problem = pcall(function()
		services.BodyService:BecomeGolem(player)
	end)
	if not ok then
		warn(`[InsideService] {player.Name} coming out: {problem}`)
	end
	tell(player, nil, nil)
end

local function onEnter(player: Player)
	if player.Parent ~= Players or InsideRules.IsInside(book, player.UserId) then
		return
	end
	local reason = InsideRules.Refusal(facts(player))
	if reason then
		notify(player, reason)
		return
	end
	local state: KingdomTypes.KingdomState? = services.TownService:GetState(player.UserId)
	if state == nil then
		return
	end
	local visit, full = InsideRules.Enter(book, player.UserId, os.clock())
	if visit == nil then
		if full then
			notify(player, full)
		end
		return
	end
	local ok, done, why = pcall(function(): (boolean, string?)
		return services.BodyService:BecomeHero(player, startOf(state, visit.Slot))
	end)
	if not ok or not done then
		InsideRules.Forget(book, player.UserId)
		if not ok then
			warn(`[InsideService] {player.Name} going inside: {done}`)
			pcall(function()
				services.BodyService:BecomeGolem(player)
			end)
		end
		local words = if ok then why else nil
		if words then
			notify(player, words)
		end
		return
	end
	tell(player, visit, state)
end

local function onLeave(player: Player)
	if InsideRules.MayLeave(book, player.UserId, os.clock()) then
		leave(player)
	end
end

local function onReady(player: Player)
	if InsideRules.Ready(book, player.UserId) then
		services.BodyService:HoldHero(player, false)
	end
end

local function step()
	local now = os.clock()
	local bodies = services.BodyService
	for _, id in InsideRules.Due(book, now) do
		local player = Players:GetPlayerByUserId(id)
		if player then
			bodies:HoldHero(player, false)
		end
	end
	for id, visit in table.clone(book.Visits) do
		local player = Players:GetPlayerByUserId(id)
		if player == nil then
			InsideRules.Forget(book, id)
			continue
		end
		if not bodies:IsHero(player) then
			-- The body was lost, or somebody took the golem away: the visit is over
			InsideRules.Leave(book, id, now)
			tell(player, nil, nil)
			continue
		end
		local busy = facts(player)
		if busy.Fighting or busy.Deep then
			leave(player)
			continue
		end
		-- Fell out of the stage: back to the start, held until the ground is there
		local at: Vector3? = bodies:HeroPosition(player)
		local state: KingdomTypes.KingdomState? = services.TownService:GetState(id)
		local floor = Inside.Origin(visit.Slot).Y + InsideConfig.Floor
		if at and state and (at ~= at or at.Y < floor) then
			bodies:PlaceHero(player, startOf(state, visit.Slot))
			InsideRules.Hold(book, id, now)
			tell(player, visit, state)
		end
	end
end

-- Whether this player walks inside their golem now
function InsideService:IsInside(player: Player): boolean
	return InsideRules.IsInside(book, player.UserId)
end

-- Brings a player out, whoever asks: the golem stands again where it sat. Nothing happens to one who is not inside.
function InsideService:Leave(player: Player)
	leave(player)
end

function InsideService:Init(loaded: { [string]: any })
	services = loaded
end

function InsideService:Start()
	if not Inside.On() then
		return
	end
	Remotes.OnServerEvent("InsideEnter", onEnter)
	Remotes.OnServerEvent("InsideLeave", onLeave)
	Remotes.OnServerEvent("InsideReady", onReady)
	Players.PlayerRemoving:Connect(function(player: Player)
		InsideRules.Forget(book, player.UserId)
	end)
	local waited = 0
	RunService.Heartbeat:Connect(function(dt: number)
		waited += dt
		if waited < TICK then
			return
		end
		waited = 0
		local ok, problem = pcall(step)
		if not ok then
			warn(`[InsideService] {problem}`)
		end
	end)
end

return InsideService
