--!strict
-- Finds the way for a golem that walks by itself (Shared/World/WalkRoute). The player's own machine walks it, like all of the
-- golem's movement; it asks here because only the server has the whole world with everything solid in it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Body = require(Shared.Body)
local Land = require(Shared.World.Land)
local Remotes = require(Shared.Remotes)
local Unlocks = require(Shared.Unlocks)
local Validate = require(Shared.Util.Validate)
local WalkConfig = require(Shared.Config.WalkConfig)
local WalkRoute = require(Shared.World.WalkRoute)

type Spot = { X: number, Z: number, Room: number }

local WalkService = { Priority = 71 }

local FARTHEST = 6000 -- from the middle of the world, for numbers from clients
local MOST_ASK = 1e6
local SQUARE = 48 -- land without anything solid on it is remembered in squares
local FORGET = 300 -- seconds
local AFRESH = 4 -- squares each way around a golem that got stuck, looked at anew
local LOW, HIGH = -100, 700 -- between these heights is everything one can bump into there

local services: { [string]: any } = {}
local asking: { [Player]: number } = {} -- the newest wish; an older search stops
local avoided: { [Player]: { Spot } } = {} -- where this walk got stuck
local bare: { [number]: boolean } = {}
local bareSince = -math.huge

local function refusal(player: Player, x: number, z: number): string?
	local deep: any, battle: any = services.DeepService, services.BattleService
	local host: Model? = services.BodyService:GetHost(player)
	local state = services.TownService:GetState(player.UserId)
	local humanoid = if host then host:FindFirstChildOfClass("Humanoid") else nil
	if host == nil or state == nil or (humanoid and humanoid.Health <= 0) then
		return "Your golem is not ready yet."
	elseif deep and deep:IsDeep(player) then
		return "Come up from the Deep first."
	elseif battle and battle:IsFighting(player.UserId) then
		return "Finish your fight first."
	end
	local region = Land.RegionAt(x, z)
	local step = if region then Unlocks.OfRegion(region) else nil
	return if step then Unlocks.Refusal(state, step.Id) else nil
end

-- Every other golem, where it stands now, and Old Moss
local function othersOf(player: Player, scale: number): { Spot }
	local list: { Spot } = {}
	local mine: Model? = services.BodyService:GetHost(player)
	for _, host in CollectionService:GetTagged("TownHost") do
		if host ~= mine and host:IsA("Model") and host:IsDescendantOf(workspace) then
			local at: Vector3? = services.BodyService:BodyPosition(host)
			if at then
				table.insert(list, { X = at.X, Z = at.Z, Room = (scale + Body.Scale(host)) * WalkConfig.BodyRoom })
			end
		end
	end
	return list
end

-- Says whether something solid is where a body of this size would be
local function lookout(player: Player, scale: number): (number, number, number) -> boolean
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local left: { Instance } = { workspace.Terrain }
	-- Golems walk away, so a circle stands for each of them. Old Moss never does, and his arms and legs reach far out of his.
	local npc: any = services.NpcService
	local moss: Instance? = if npc then npc:GetHost() else nil
	for _, host in CollectionService:GetTagged("TownHost") do
		if host ~= moss then
			table.insert(left, host)
		end
	end
	for _, ramp in CollectionService:GetTagged("Stair") do
		table.insert(left, ramp)
	end
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(left, other.Character)
		end
	end
	params.FilterDescendantsInstances = left
	params.RespectCanCollide = true
	params.MaxParts = 1
	if os.clock() - bareSince > FORGET then
		bare, bareSince = {}, os.clock()
	end
	local spots = othersOf(player, scale)
	for _, spot in (avoided[player] or {}) :: { Spot } do
		table.insert(spots, spot)
	end
	local half = math.max(WalkConfig.LeastHalf, WalkConfig.HalfUnits * scale)
	local low, high = WalkConfig.StepUnits * scale, WalkConfig.HeightUnits * scale
	local size = Vector3.new(half * 2, high - low, half * 2)
	local wide = SQUARE + WalkConfig.HalfUnits * 2 * 16 -- also right for the largest golem at its edge
	return function(x: number, y: number, z: number): boolean
		for _, spot in spots do
			if (spot.X - x) ^ 2 + (spot.Z - z) ^ 2 < spot.Room * spot.Room then
				return true
			end
		end
		local column, row = math.round(x / SQUARE), math.round(z / SQUARE)
		local key = column * 8192 + row
		local empty = bare[key]
		if empty == nil then
			local middle = CFrame.new(column * SQUARE, (LOW + HIGH) / 2, row * SQUARE)
			empty = #workspace:GetPartBoundsInBox(middle, Vector3.new(wide, HIGH - LOW, wide), params) == 0
			bare[key] = empty
		end
		return not empty and #workspace:GetPartBoundsInBox(CFrame.new(x, y + (low + high) / 2, z), size, params) > 0
	end
end

-- Where it stands now is not the way: a circle in front of it is left out of the next one. What stands there may be newer
-- than what is remembered of the land.
local function avoid(player: Player, host: Model, at: Vector3, scale: number)
	local column, row = math.round(at.X / SQUARE), math.round(at.Z / SQUARE)
	for x = column - AFRESH, column + AFRESH do
		for z = row - AFRESH, row + AFRESH do
			bare[x * 8192 + z] = nil
		end
	end
	local look = host:GetPivot().LookVector
	local room = math.max(WalkConfig.Cell, scale * 1.5)
	local list = avoided[player] or {}
	avoided[player] = list
	table.insert(list, { X = at.X + look.X * room * 1.3, Z = at.Z + look.Z * room * 1.3, Room = room })
end

local function find(player: Player, ask: number, x: number, z: number, again: boolean)
	local reason = refusal(player, x, z)
	if reason then
		Remotes.FireClient("WalkWay", player, ask, nil, reason)
		return
	end
	local host = services.BodyService:GetHost(player) :: Model
	local at: Vector3? = services.BodyService:BodyPosition(host)
	if at == nil then
		return
	end
	local scale = Body.Scale(host)
	if not again then
		avoided[player] = nil
	elseif #(avoided[player] or {}) < WalkConfig.MostTries then
		avoid(player, host, at, scale)
	end
	local state = services.TownService:GetState(player.UserId)
	local begun = os.clock()
	local stopped = {} -- thrown to leave the search
	local ok, way = pcall(
		WalkRoute.Find,
		{
			From = { at.X, at.Z },
			To = { x, z },
			Scale = scale,
			Blocked = lookout(player, scale),
			IsShut = function(region: string?): boolean
				return not Unlocks.IsRegionOpen(state, region)
			end,
			Rest = function()
				if os.clock() - begun > WalkConfig.BudgetSeconds then
					task.wait()
					begun = os.clock()
					if asking[player] ~= ask then
						error(stopped)
					end
				end
			end,
		} :: WalkRoute.Asked
	)
	if asking[player] ~= ask then
		return
	elseif not ok then
		warn(`[WalkService] {player.Name} to {x}, {z}: {way}`)
		Remotes.FireClient("WalkWay", player, ask, nil, "Your golem can't find the way.")
	elseif way == nil then
		Remotes.FireClient("WalkWay", player, ask, nil, "Your golem can't get there.")
	else
		local found = way :: WalkRoute.Way
		Remotes.FireClient(
			"WalkWay",
			player,
			ask,
			WalkRoute.Pack(found.Points),
			if found.Reached then nil else "That is as near as your golem can get."
		)
	end
end

local function onWalkTo(player: Player, ask: unknown, x: unknown, z: unknown, again: unknown)
	if
		not Validate.Integer(ask, 0, MOST_ASK)
		or not Validate.Number(x, -FARTHEST, FARTHEST)
		or not Validate.Number(z, -FARTHEST, FARTHEST)
		or not Validate.Boolean(again)
	then
		return
	end
	asking[player] = ask :: number
	find(player, ask :: number, x :: number, z :: number, again :: boolean)
end

function WalkService:Init(loaded: { [string]: any })
	services = loaded
end

function WalkService:Start()
	Remotes.OnServerEvent("WalkTo", onWalkTo)
	Players.PlayerRemoving:Connect(function(player: Player)
		asking[player], avoided[player] = nil, nil
	end)
end

return WalkService
