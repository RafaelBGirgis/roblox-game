--!strict
-- Moments (Config/MomentConfig): which one is on, how far it is, and what comes next, from the seconds of the
-- WeatherClock attribute of workspace alone. Pure: the server (double pay for deeds), every client (what is seen
-- and heard) and the tests get the same answer for the same seconds.
local MomentConfig = require(script.Parent.Config.MomentConfig)

export type Moment = MomentConfig.Moment

export type Now = {
	Moment: Moment?, -- the one that is on
	Index: number?, -- its place in MomentConfig.Moments
	Share: number, -- 0..1 of it; 0 when none is on
	Left: number, -- seconds until it ends; 0 when none is on
	Next: Moment, -- the one that begins after `NextIn` seconds
	NextIndex: number,
	NextIn: number,
}

local MomentRules = {}

MomentRules.Reach = 900 -- studs from the region's middle within which a client shows the moment
MomentRules.Fade = 0.08 -- share of a moment at each end that `Strength` takes to rise and fall

local function count(): number
	return #MomentConfig.Moments
end

-- Seconds that are not a number, or below zero, count as the server's start.
local function clean(seconds: any): number
	if type(seconds) ~= "number" or seconds ~= seconds or seconds < 0 then
		return 0
	end
	return math.min(seconds, 1e12)
end

function MomentRules.At(seconds: any): Now
	local moments = MomentConfig.Moments
	local every = math.max(MomentConfig.Every, 1)
	local long = math.clamp(MomentConfig.Long, 0, every)
	local since = clean(seconds) - MomentConfig.First
	if since < 0 or count() == 0 then
		return {
			Moment = nil,
			Index = nil,
			Share = 0,
			Left = 0,
			Next = moments[1],
			NextIndex = 1,
			NextIn = math.max(-since, 0),
		}
	end
	local round = math.floor(since / every)
	local within = since - round * every
	local index = round % count() + 1
	local nextIndex = index % count() + 1
	local on = within < long
	return {
		Moment = if on then moments[index] else nil,
		Index = if on then index else nil,
		Share = if on then math.clamp(within / long, 0, 1) else 0,
		Left = if on then long - within else 0,
		Next = moments[nextIndex],
		NextIndex = nextIndex,
		NextIn = every - within,
	}
end

-- The region whose moment is on, or nil.
function MomentRules.RegionAt(seconds: any): string?
	local moment = MomentRules.At(seconds).Moment
	return if moment then moment.Region else nil
end

-- The moment that doubles deeds of this region right now, or nil.
function MomentRules.Doubling(seconds: any, region: string?): Moment?
	local moment = MomentRules.At(seconds).Moment
	return if moment and region ~= nil and moment.Region == region then moment else nil
end

-- How many times a deed of this region pays right now: MomentConfig.Reward during its moment, otherwise 1.
function MomentRules.Pays(seconds: any, region: string?): number
	return if MomentRules.Doubling(seconds, region) then math.max(MomentConfig.Reward, 1) else 1
end

-- "double" for 2, for notices.
function MomentRules.Times(times: number): string
	return if times == 2 then "double" elseif times == 3 then "triple" else `{times} times as much`
end

-- 0..1: rises at the start of a moment and falls at its end, for moments that want to fade by one number.
function MomentRules.Strength(share: number): number
	if share ~= share then
		return 0
	end
	local edge = math.min(share, 1 - share) / MomentRules.Fade
	local t = math.clamp(edge, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Whether somebody at (x, z) is near enough to the middle (cx, cz) of a region to be shown its moment.
function MomentRules.InReach(x: number, z: number, cx: number, cz: number, reach: number?): boolean
	local dx, dz = x - cx, z - cz
	local most = reach or MomentRules.Reach
	return dx * dx + dz * dz <= most * most
end

-- The line for a player who was told of moment `told` (its place in MomentConfig.Moments) once it is no longer on, else nil.
function MomentRules.Farewell(told: number?, now: Now): string?
	if told == nil or now.Index == told then
		return nil
	end
	local moment = MomentConfig.Moments[told]
	return if moment then `{moment.Name} is over for now. It will be back!` else nil
end

-- "2:05", for the map.
function MomentRules.Clock(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

return MomentRules
