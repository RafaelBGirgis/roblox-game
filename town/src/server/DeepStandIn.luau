--!strict
-- What the Deep needs from a town: a place to bank goods and a memory for strength. Uses TownService as soon as it has
-- these functions (KINGDOM.md), and until then a small town of its own that is forgotten when the player leaves.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DeepSim = require(ReplicatedStorage.Shared.Sim.DeepSim)
local GoodsConfig = require(ReplicatedStorage.Shared.Config.GoodsConfig)

export type Goods = { [string]: number }
export type Counts = { Mined: number?, MobsBeaten: number?, Deepest: number? }

type Home = { Goods: Goods, Power: { [string]: number }, Deepest: number }

local DeepStandIn = {}

local town: any = nil
local homes: { [Player]: Home } = {}

local function homeOf(player: Player): Home
	local home = homes[player]
	if home == nil then
		local goods: Goods = {}
		for id, good in GoodsConfig do
			goods[id] = good.Start
		end
		home = { Goods = goods, Power = {}, Deepest = 1 }
		homes[player] = home
	end
	return home
end

-- TownService if it can do this already.
local function real(what: string): any
	return if town and town[what] then town else nil
end

function DeepStandIn.Use(townService: any)
	town = townService
end

-- Whether buying power is this module's work and not TownService's.
function DeepStandIn.Sells(): boolean
	return real("BuyPower") == nil
end

-- What fitted into the stores.
function DeepStandIn.Deposit(player: Player, goods: Goods): Goods
	local service: any = real("Deposit")
	if service ~= nil then
		return service:Deposit(player, goods)
	end
	local home = homeOf(player)
	local fitted: Goods = {}
	for id, amount in goods do
		local put = math.min(amount, GoodsConfig[id].Limit - home.Goods[id])
		if put > 0 then
			home.Goods[id] += put
			fitted[id] = put
		end
	end
	return fitted
end

function DeepStandIn.GetPower(player: Player): { [string]: number }
	local service: any = real("GetPower")
	if service ~= nil then
		return service:GetPower(player)
	end
	return homeOf(player).Power
end

function DeepStandIn.BuyPower(player: Player, id: string): (boolean, string?)
	local service: any = real("BuyPower")
	if service ~= nil then
		return service:BuyPower(player, id)
	end
	local home = homeOf(player)
	local cost = DeepSim.PowerCost(id, home.Power[id] or 0)
	if cost == nil then
		return false, "It can't get any stronger."
	end
	for good, amount in cost do
		if home.Goods[good] < amount then
			return false, `Needs {amount} {string.lower(GoodsConfig[good].Name)}.`
		end
	end
	for good, amount in cost do
		home.Goods[good] -= amount
	end
	home.Power[id] = (home.Power[id] or 0) + 1
	return true, nil
end

-- What the town has, for the prices at the anvil.
function DeepStandIn.Goods(player: Player): Goods
	local service: any = real("Deposit")
	if service ~= nil then
		local state: any = service:GetState(player.UserId)
		return if state then (state.Goods or {}) :: any else {}
	end
	return homeOf(player).Goods
end

function DeepStandIn.Count(player: Player, counts: Counts)
	local service: any = real("CountDeep")
	if service ~= nil then
		service:CountDeep(player, counts)
	end
	local home = homeOf(player)
	home.Deepest = math.max(home.Deepest, counts.Deepest or 1)
end

function DeepStandIn.Deepest(player: Player): number
	local service: any = real("GetDeepest")
	if service ~= nil then
		return math.max(1, service:GetDeepest(player))
	end
	return homeOf(player).Deepest
end

Players.PlayerRemoving:Connect(function(player: Player)
	-- After whoever still wants to bank something for them
	task.defer(function()
		homes[player] = nil
	end)
end)

return DeepStandIn
