--!strict
-- Travelling to found places: whoever has been at one (Shared/Destinations) can jump to it from anywhere in the overworld.
-- Clients only send which; everything else is decided here, twice: when they ask, and again just before the jump.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local ArrivalView = require(Shared.ArrivalView)
local Body = require(Shared.Body)
local Destinations = require(Shared.Destinations)
local Land = require(Shared.World.Land)
local Models = require(Shared.Models)
local RegionConfig = require(Shared.Config.RegionConfig)
local Remotes = require(Shared.Remotes)
local TravelConfig = require(Shared.Config.TravelConfig)
local UiConfig = require(Shared.Config.UiConfig)
local Unlocks = require(Shared.Unlocks)
local Validate = require(Shared.Util.Validate)
local WorldConfig = require(Shared.Config.WorldConfig)

-- Somebody who stands somewhere, or is about to
export type Standing = { X: number, Z: number, Scale: number }
type Reserved = { X: number, Z: number, Scale: number, Until: number, Player: Player }

local TravelService = { Priority = 70 }

local services: { [string]: any } = {}
local travelling: { [Player]: boolean } = {}
local readyAt: { [Player]: number } = {}
local reserved: { Reserved } = {}

local function notify(player: Player, text: string)
	Remotes.FireClient("Notify", player, text, "Bad")
end

-- Why this player can't travel to `id` now; nil if nothing speaks against it.
local function refusal(player: Player, id: string): string?
	local deep: any, battle: any = services.DeepService, services.BattleService
	local host: Model? = services.BodyService:GetHost(player)
	local humanoid = if host then host:FindFirstChildOfClass("Humanoid") else nil
	if host == nil or (humanoid and humanoid.Health <= 0) then
		return "Your golem is not ready yet."
	elseif deep and deep:IsDeep(player) then
		return "Come up from the Deep first."
	elseif battle and battle:IsFighting(player.UserId) then
		return "Finish your fight first."
	elseif services.ModeService and services.ModeService:IsIn(player) then
		return "Leave the war first."
	elseif host:GetAttribute("Sitting") then
		return "Stand up first, your people are still building."
	end
	local state = services.TownService:GetState(player.UserId)
	if state == nil then
		return "Your golem is not ready yet."
	elseif not state.Discoveries[id] then
		return "Walk there once. Then you can travel to it."
	end
	local step = Unlocks.OfRegion(Destinations.Places[id].Region)
	return if step then Unlocks.Refusal(state, step.Id) else nil
end

-- Everybody else's place, also of those who are on their way.
local function othersOf(player: Player, now: number): { Standing }
	local list: { Standing } = {}
	local function add(host: Model?)
		local at: Vector3? = if host then services.BodyService:BodyPosition(host) else nil
		if host and at then
			table.insert(list, { X = at.X, Z = at.Z, Scale = Body.Scale(host) })
		end
	end
	for _, other in Players:GetPlayers() do
		if other ~= player then
			local host: Model? = services.BodyService:GetHost(other)
			add(host)
		end
	end
	local npc: any = services.NpcService
	if npc then
		add(npc:GetHost())
	end
	for index = #reserved, 1, -1 do
		local place = reserved[index]
		if now >= place.Until then
			table.remove(reserved, index)
		elseif place.Player ~= player then
			table.insert(list, { X = place.X, Z = place.Z, Scale = place.Scale })
		end
	end
	return list
end

-- Whether something solid stands where the body would be.
local function isBlocked(at: Vector3, scale: number): boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = CollectionService:GetTagged("TownHost")
	params.RespectCanCollide = true
	local box = Vector3.new(2, 4, 2) * scale
	for _, part in workspace:GetPartBoundsInBox(CFrame.new(at + Vector3.new(0, 3.2 * scale, 0)), box, params) do
		if not part:IsA("Terrain") then
			return true
		end
	end
	return false
end

-- A body at `at`, turned so far to the left of `place` that the camera behind it sees the place beside its arm.
local function lookPast(at: Vector3, place: Vector3, scale: number): CFrame
	local x, z = place.X - at.X, place.Z - at.Z
	local far = math.max(1, math.sqrt(x * x + z * z))
	local aside = math.rad(TravelConfig.Aside)
	-- The triangle of camera, body and place
	local behind = UiConfig.WalkDistance * scale
	local turn = aside + math.asin(math.min(1, behind * math.sin(aside) / far))
	local cos, sin = math.cos(turn), math.sin(turn)
	return CFrame.lookAt(at, Vector3.new(at.X + x * cos + z * sin, at.Y, at.Z + z * cos - x * sin))
end

-- Where a body of this scale arrives: beside the place on the side of its region's middle, in the same region (the next
-- one may be shut), on dry and fairly level ground, clear of `others`, looking past the place (TravelConfig.Aside). `blocked`
-- says no to a place for reasons of its own. Spots far above or below the place are the second choice, and the last are those
-- where the camera or the golem's arms would be in `scenery` or in a hill. nil when there is no room at all.
function TravelService.Spot(
	id: string,
	scale: number,
	others: { Standing },
	blocked: ((at: Vector3, scale: number) -> boolean)?,
	scenery: { ArrivalView.Box }?
): CFrame?
	local place = Destinations.Places[id]
	local region = RegionConfig.Regions[place.Region]
	local center = place.Position
	local inside = math.atan2(region.Z - center.Z, region.X - center.X)
	local gaps = {}
	for ring = 0, TravelConfig.Rings - 1 do
		table.insert(gaps, TravelConfig.Gap * scale + ring * TravelConfig.RingStep)
	end
	for _, gap in TravelConfig.CloseGaps do
		table.insert(gaps, gap * scale)
	end
	local far: CFrame?, hidden: CFrame? = nil, nil -- second and third choice
	for _, gap in gaps do
		local out = place.Radius + gap
		for index = 0, TravelConfig.PlacesOnRing - 1 do
			-- 0, 1, -1, 2, -2: the best side first
			local turn = if index % 2 == 1 then (index + 1) / 2 else -index / 2
			local angle = inside + turn / TravelConfig.PlacesOnRing * math.pi * 2
			local x, z = center.X + math.cos(angle) * out, center.Z + math.sin(angle) * out
			local free = true
			for _, other in others do
				local room = (scale + other.Scale) * TravelConfig.BodyShare + TravelConfig.Room
				if (other.X - x) ^ 2 + (other.Z - z) ^ 2 < room * room then
					free = false
					break
				end
			end
			if not free or Land.SlopeAt(x, z) > TravelConfig.SteepMost or Land.RegionAt(x, z) ~= place.Region then
				continue
			end
			local height = Land.HeightAt(x, z)
			local at = Vector3.new(x, height + TravelConfig.Lift, z)
			if height < WorldConfig.WaterLevel + TravelConfig.DryAbove or (blocked and blocked(at, scale)) then
				continue
			end
			local spot = lookPast(at, center, scale)
			local isLevel = math.abs(height - center.Y) <= TravelConfig.LevelMost
			if not isLevel and far then
				continue
			elseif
				scenery
				and not (
					ArrivalView.HasRoom(scenery, Land.HeightAt, at, spot.LookVector, scale)
					and ArrivalView.IsClear(scenery, Land.HeightAt, at, spot.LookVector, center, scale)
				)
			then
				hidden = hidden or spot
			elseif isLevel then
				return spot
			else
				far = spot
			end
		end
	end
	return far or hidden
end

-- The jump itself. True once the golem stands there.
local function travel(player: Player, id: string): boolean
	local host: Model? = services.BodyService:GetHost(player)
	if host == nil then
		return false
	end
	local scale = Body.Scale(host)
	local island = workspace:FindFirstChild("Island")
	local scenery = if island
		then ArrivalView.List(island, Destinations.Places[id].Position, TravelConfig.SceneryReach * scale)
		else nil
	local spot = TravelService.Spot(id, scale, othersOf(player, os.clock()), isBlocked, scenery)
	if spot == nil then
		notify(player, "It is too crowded there. Try again soon.")
		return false
	end
	local place: Reserved = {
		X = spot.X,
		Z = spot.Z,
		Scale = scale,
		Until = os.clock() + TravelConfig.FadeSeconds + TravelConfig.StreamSeconds + TravelConfig.ReserveSeconds,
		Player = player,
	}
	table.insert(reserved, place)
	Remotes.FireClient("Travelled", player, "Go", id)
	task.wait(TravelConfig.FadeSeconds)
	Models.Dress({ spot.Position }) -- while the picture is dark
	-- The land there first, or the golem would fall through it on the player's own machine
	pcall(function()
		player:RequestStreamAroundAsync(spot.Position, TravelConfig.StreamSeconds)
	end)
	if player.Parent ~= Players then
		return false
	end
	-- A fight may have begun meanwhile
	local reason = refusal(player, id)
	if reason then
		place.Until = 0
		notify(player, reason)
		Remotes.FireClient("Travelled", player, "Stay", id)
		return false
	end
	place.Until = os.clock() + TravelConfig.ReserveSeconds
	services.BodyService:Teleport(player, spot)
	Remotes.FireClient("Travelled", player, "There", id)
	return true
end

local function onTravel(player: Player, id: unknown)
	if not Validate.String(id, 40) or not Validate.Key(id, Destinations.Places) then
		return
	end
	local key = id :: string
	if travelling[player] then
		notify(player, "Hold tight, you are already on your way!")
		return
	end
	local reason = refusal(player, key)
	local left = (readyAt[player] or 0) - os.clock()
	if reason then
		notify(player, reason)
		return
	elseif left > 0 then
		notify(player, `Your golem is still dizzy. Try again in {math.ceil(left)} s.`)
		return
	end
	travelling[player] = true
	local ok, problem = pcall(travel, player, key)
	travelling[player] = nil
	if not ok then
		warn(`[TravelService] {player.Name} to {key}: {problem}`)
		if player.Parent == Players then
			Remotes.FireClient("Travelled", player, "Stay", key)
		end
	elseif problem and player.Parent == Players then
		readyAt[player] = os.clock() + TravelConfig.Cooldown
	end
end

function TravelService:Init(loaded: { [string]: any })
	services = loaded
end

function TravelService:Start()
	Remotes.OnServerEvent("Travel", onTravel)
	Players.PlayerRemoving:Connect(function(player: Player)
		travelling[player] = nil
		readyAt[player] = nil
	end)
end

return TravelService
