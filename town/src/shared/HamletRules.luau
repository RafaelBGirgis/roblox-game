--!strict
-- The rules of the hamlets: how far the tiny village of a region has grown by the deeds done there, and what that
-- gives. Pure. The counts are KingdomState.Helped (region -> deeds done), saved with the kingdom.
local HamletConfig = require(script.Parent.Config.HamletConfig)

local HamletRules = {}

local NEEDS: { number } = HamletConfig.Needs

HamletRules.TopStage = #NEEDS
HamletRules.Most = NEEDS[#NEEDS] -- more deeds than this are not counted

-- 0 a camp .. 3 a small town
function HamletRules.Stage(deeds: number): number
	local stage = 0
	for index, need in NEEDS do
		if deeds >= need then
			stage = index
		end
	end
	return stage
end

-- On the way to the next stage: deeds done since this stage began, how many it takes, and the share 0..1.
-- At the top stage: 0, 0, 1.
function HamletRules.Progress(deeds: number): (number, number, number)
	local stage = HamletRules.Stage(deeds)
	local need = NEEDS[stage + 1]
	if need == nil then
		return 0, 0, 1
	end
	local from = if stage > 0 then NEEDS[stage] else 0
	local have = math.max(0, deeds - from)
	return have, need - from, math.clamp(have / (need - from), 0, 1)
end

-- Deeds still to do there for the next stage; 0 at the top
function HamletRules.Left(deeds: number): number
	local have, need = HamletRules.Progress(deeds)
	return need - have
end

function HamletRules.IsRegion(region: any): boolean
	return type(region) == "string" and (HamletConfig.Hamlets :: { [string]: HamletConfig.Hamlet })[region] ~= nil
end

-- A count as it may be kept: whole, 0 .. Most. Anything else is 0.
function HamletRules.Count(value: any): number
	if type(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(math.floor(value), 0, HamletRules.Most)
end

-- Deeds done in `region`, from KingdomState.Helped (which old states do not have)
function HamletRules.Deeds(helped: { [string]: number }?, region: string?): number
	if helped == nil or region == nil then
		return 0
	end
	return HamletRules.Count(helped[region])
end

function HamletRules.StageOf(helped: { [string]: number }?, region: string?): number
	return HamletRules.Stage(HamletRules.Deeds(helped, region))
end

-- One more deed was done in `region`. Changes `helped`; says whether the hamlet grew by it, and its stage.
function HamletRules.Add(helped: { [string]: number }, region: string?): (boolean, number)
	if not HamletRules.IsRegion(region) then
		return false, 0
	end
	local key = region :: string
	local before = HamletRules.Count(helped[key])
	local after = HamletRules.Count(before + 1)
	helped[key] = after
	return HamletRules.Stage(after) > HamletRules.Stage(before), HamletRules.Stage(after)
end

-- What was saved, made safe: only known regions, whole numbers 0 .. Most, none of 0
function HamletRules.Clean(saved: any): { [string]: number }
	local helped: { [string]: number } = {}
	if type(saved) ~= "table" then
		return helped
	end
	for region in HamletConfig.Hamlets :: { [string]: HamletConfig.Hamlet } do
		local count = HamletRules.Count(saved[region])
		if count > 0 then
			helped[region] = count
		end
	end
	return helped
end

-- By how much gathering by hand in `region` counts: 1, and GatherPerStage more for each stage of its hamlet
function HamletRules.GatherShare(helped: { [string]: number }?, region: string?): number
	return 1 + HamletRules.StageOf(helped, region) * HamletConfig.GatherPerStage
end

-- A share that came from outside the simulation, kept within what the rules can give
function HamletRules.SafeShare(share: number?): number
	if share == nil or share ~= share then
		return 1
	end
	return math.clamp(share, 1, 1 + HamletRules.TopStage * HamletConfig.GatherPerStage)
end

-- Whether (x, z) is on a hamlet's own ground, or within `margin` studs of it. Nothing tall may grow there: neither what
-- the server places (World/Layout) nor the blades of the terrain's own grass (World/Land).
function HamletRules.OnGround(x: number, z: number, margin: number?): boolean
	for _, hamlet in HamletConfig.Hamlets do
		local room = (hamlet.Room or HamletConfig.Room) + (margin or 0)
		local dx, dz = x - hamlet.X, z - hamlet.Z
		if dx * dx + dz * dz < room * room then
			return true
		end
	end
	return false
end

return HamletRules
