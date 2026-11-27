--!strict
-- Pure economy math shared by server (authoritative) and client (display only).
local Config = script.Parent.Config
local GameConfig = require(Config.GameConfig)
local SeedConfig = require(Config.SeedConfig)
local MutationConfig = require(Config.MutationConfig)
local UpgradeConfig = require(Config.UpgradeConfig)
local Types = require(script.Parent.Types)
local PerkConfig = require(Config.PerkConfig)
local SeasonConfig = require(Config.SeasonConfig)

local Economy = {}

function Economy.MutationMultiplier(mutation: string?): number
	if mutation == nil then
		return 1
	end
	local def = MutationConfig[mutation]
	return if def then def.Multiplier else 1
end

-- Base coins/second of a Sprout before player multipliers.
function Economy.SproutIncome(record: Types.SproutRecord): number
	local seed = SeedConfig.ById[record.SeedId]
	if seed == nil then
		return 0
	end
	return seed.Income * Economy.MutationMultiplier(record.Mutation)
end

-- Sell value: a fraction of the seed's price, boosted only by mutations. The player's income multiplier
-- (rebirths, Double Income pass) deliberately does NOT apply, otherwise buy-plant-sell becomes a
-- risk-free coin loop. Plain seeds always sell below their price; mutated ones are worth cashing in.
-- math.floor of a product like 580 x 0.8 x 1.16 can land a hair under the exact whole number
-- (floating point) and lose a coin or a second; this nudge makes whole results round correctly.
local EPSILON = 1e-6

function Economy.SproutSellPrice(record: Types.SproutRecord, perks: { [string]: number }?): number
	local seed = SeedConfig.ById[record.SeedId]
	if seed == nil then
		return 0
	end
	local haggle = 1 + PerkConfig.Value(perks, "Haggler")
	return math.floor(
		seed.Price * GameConfig.SellPriceFraction * Economy.MutationMultiplier(record.Mutation) * haggle + EPSILON
	)
end

function Economy.RebirthMultiplier(rebirths: number): number
	return 1 + rebirths * GameConfig.RebirthMultiplierStep
end

function Economy.RebirthCost(rebirths: number): number
	return math.floor(GameConfig.RebirthBaseCost * GameConfig.RebirthCostGrowth ^ rebirths)
end

-- Price of the next level, or nil when maxed.
function Economy.UpgradeCost(upgradeId: string, currentLevel: number): number?
	local upgrade = UpgradeConfig.Upgrades[upgradeId]
	if upgrade == nil then
		return nil
	end
	return upgrade.Costs[currentLevel + 1]
end

function Economy.GrowSeconds(seedId: string, growthLevel: number): number
	local seed = SeedConfig.ById[seedId]
	if seed == nil then
		return math.huge
	end
	return math.max(1, math.floor(seed.GrowSeconds * (1 - growthLevel * UpgradeConfig.GrowthPercentPerLevel) + EPSILON))
end

function Economy.UnlockedSoil(upgrades: Types.Upgrades, perks: { [string]: number }?): number
	local bonus = PerkConfig.Value(perks, "GreenStart")
	return math.min(UpgradeConfig.TotalSoil, UpgradeConfig.BaseSoil + upgrades.Soil + bonus)
end

-- Sprout Index key for a seed + optional mutation ("Normal" when unmutated).
function Economy.IndexKey(seedId: string, mutation: string?): string
	return `{seedId}|{mutation or "Normal"}`
end

local function monthDay(month: number, day: number): number
	return month * 100 + day
end

-- True when a seed is available right now (non-seasonal seeds always are).
function Economy.SeedInSeason(seedId: string, unixTime: number): boolean
	local seed = SeedConfig.ById[seedId]
	if seed == nil then
		return false
	end
	local season = seed.Season
	if season == nil then
		return true
	end
	local now = DateTime.fromUnixTimestamp(unixTime):ToUniversalTime()
	local today = monthDay(now.Month, now.Day)
	local from = monthDay(season.FromMonth, season.FromDay)
	local to = monthDay(season.ToMonth, season.ToDay)
	if from <= to then
		return today >= from and today <= to
	end
	return today >= from or today <= to -- wraps past New Year
end

-- The seasonal event running right now (it follows its featured seed's window), or nil.
function Economy.ActiveSeasonEvent(unixTime: number): SeasonConfig.SeasonEvent?
	for _, event in SeasonConfig.List do
		if Economy.SeedInSeason(event.SeedId, unixTime) then
			return event
		end
	end
	return nil
end

-- Unix time when a seasonal seed's current window ends (nil if not seasonal or not in season).
function Economy.SeasonEndsAt(seedId: string, unixTime: number): number?
	local seed = SeedConfig.ById[seedId]
	if seed == nil or seed.Season == nil or not Economy.SeedInSeason(seedId, unixTime) then
		return nil
	end
	local season = seed.Season
	local now = DateTime.fromUnixTimestamp(unixTime):ToUniversalTime()
	local year = now.Year
	if
		monthDay(season.FromMonth, season.FromDay) > monthDay(season.ToMonth, season.ToDay)
		and monthDay(now.Month, now.Day) >= monthDay(season.FromMonth, season.FromDay)
	then
		year += 1 -- window wraps into next year
	end
	return DateTime.fromUniversalTime(year, season.ToMonth, season.ToDay, 23, 59, 59).UnixTimestamp
end

-- UTC day number for daily rewards.
function Economy.DayNumber(unixTime: number): number
	return unixTime // 86400
end

-- Pedestals 1..12 come from upgrades, 13..16 from the Extra Pedestals pass.
function Economy.IsPedestalUnlocked(index: number, upgrades: Types.Upgrades, hasPedestalPass: boolean): boolean
	local upgradeable = UpgradeConfig.TotalPedestals - UpgradeConfig.PassPedestals
	if index <= upgradeable then
		return index <= math.min(upgradeable, UpgradeConfig.BasePedestals + upgrades.Pedestals)
	end
	return hasPedestalPass and index <= UpgradeConfig.TotalPedestals
end

return table.freeze(Economy)
