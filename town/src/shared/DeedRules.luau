--!strict
-- The rules of a deed: what the body must do for each kind of step, and when a deed is lost. Pure: the server steps it
-- with what it measured of the body, tests step it with made-up bodies.
local DeedConfig = require(script.Parent.Config.DeedConfig)
local Types = require(script.Parent.Config.Deeds.Types)

-- What the body does at this moment
export type Sample = {
	X: number,
	Z: number,
	Speed: number, -- 1 = running flat out
	Impact: number, -- hardest landing since the last sample
	Still: number, -- seconds without moving
	Sitting: boolean,
	Rain: number,
	Night: boolean,
	Run: number, -- 0 walking .. 1 running
}

export type Progress = {
	Step: number, -- the step to do now
	Share: number, -- 0..1 of that step
	Clock: number, -- seconds since the step before was done
	Held: number, -- seconds that count, of Stand, Sit, Run and Rain
	Count: number, -- stomps
	State: "Going" | "Done" | "Dropped",
	Why: string?, -- why it was dropped: "Late" or "Far"
	Tried: boolean, -- more was done for it than to walk by: only then is it lost, and not just passed
}

-- "Nothing", or the biggest thing that happened in this step of time
export type Change = "Nothing" | "Share" | "Step" | "Done" | "Dropped"

local DeedRules = {}

local function distance(step: Types.Step, sample: Sample): number
	return math.sqrt((sample.X - step.X) ^ 2 + (sample.Z - step.Z) ^ 2)
end

function DeedRules.new(_deed: Types.Deed): Progress
	return { Step = 1, Share = 0, Clock = 0, Held = 0, Count = 0, State = "Going", Why = nil, Tried = false }
end

-- A deed begins by coming to its first step.
function DeedRules.CanStart(deed: Types.Deed, sample: Sample): boolean
	local first = deed.Steps[1]
	return first ~= nil and (sample.Night or first.NightOnly ~= true) and distance(first, sample) <= first.Radius
end

-- Seconds a step may take.
function DeedRules.Within(step: Types.Step): number
	return step.Within or DeedConfig.Within
end

function DeedRules.SecondsLeft(progress: Progress, deed: Types.Deed): number
	local step = deed.Steps[progress.Step]
	return if step and progress.State == "Going" then math.max(0, DeedRules.Within(step) - progress.Clock) else 0
end

-- How far from a step's middle the body may stray before the deed is dropped: the way from the step before, and a leash.
function DeedRules.Reach(deed: Types.Deed, index: number): number
	local step, before = deed.Steps[index], deed.Steps[index - 1]
	local way = if before then math.sqrt((before.X - step.X) ^ 2 + (before.Z - step.Z) ^ 2) else 0
	return step.Radius + way + DeedConfig.Leash
end

-- Seconds of `dt` that count for a step that takes time.
local function counts(step: Types.Step, sample: Sample, inside: boolean, dt: number): number
	local kind = step.Kind
	local good = false
	if kind == "Stand" then
		good = inside and not sample.Sitting and sample.Still >= DeedConfig.StillSeconds
	elseif kind == "Sit" then
		good = inside and sample.Sitting
	elseif kind == "Run" then
		good = inside and not sample.Sitting and (sample.Speed >= DeedConfig.RunSpeed or sample.Run >= 0.5)
	elseif kind == "Rain" then
		good = sample.Rain >= DeedConfig.RainLeast
	end
	return if good then dt else 0
end

function DeedRules.step(progress: Progress, deed: Types.Deed, sample: Sample, dt: number): Change
	local step = deed.Steps[progress.Step]
	if progress.State ~= "Going" or step == nil then
		return "Nothing"
	end
	progress.Clock += dt
	local far = distance(step, sample)
	local kind = step.Kind
	if progress.Clock > DeedRules.Within(step) then
		progress.State, progress.Why = "Dropped", "Late"
		return "Dropped"
	elseif kind ~= "Rain" and far > DeedRules.Reach(deed, progress.Step) then
		progress.State, progress.Why = "Dropped", "Far"
		return "Dropped"
	end

	local inside = far <= step.Radius
	local share = progress.Share
	local done = false
	if step.NightOnly and not sample.Night then
		-- waits for the night; the clock runs on
		done = false
	elseif kind == "Reach" then
		local before = deed.Steps[progress.Step - 1]
		local way = if before then math.sqrt((before.X - step.X) ^ 2 + (before.Z - step.Z) ^ 2) else 0
		local left = math.max(0, far - step.Radius)
		share = if way - step.Radius > 1 then math.clamp(1 - left / (way - step.Radius), 0, 1) else 0
		done = inside
		progress.Tried = progress.Tried or share >= 0.5 or (done and progress.Step > 1)
	elseif kind == "Stomp" then
		local most = math.max(1, step.Count or 1)
		if inside and sample.Impact >= DeedConfig.StompImpact then
			progress.Count += 1
			progress.Tried = true
		end
		share = math.min(1, progress.Count / most)
		done = progress.Count >= most
	else
		local seconds = math.max(0.1, step.Seconds or 1)
		progress.Held += counts(step, sample, inside, dt)
		progress.Tried = progress.Tried or progress.Held >= 1
		share = math.min(1, progress.Held / seconds)
		done = progress.Held >= seconds
	end

	if done then
		progress.Step += 1
		progress.Share, progress.Clock, progress.Held, progress.Count = 0, 0, 0, 0
		if progress.Step > #deed.Steps then
			progress.State, progress.Share = "Done", 1
			return "Done"
		end
		return "Step"
	end
	local changed = share ~= progress.Share
	progress.Share = share
	return if changed then "Share" else "Nothing"
end

return DeedRules
