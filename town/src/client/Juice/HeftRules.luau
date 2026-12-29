--!strict
-- The arithmetic of weight, without anything of Roblox's in it: tests/heft_test runs it.
export type Spring = { At: number, Speed: number }
-- Which way the body goes (a direction on the ground) and how fast, 0..1 of its pace
export type Drive = { X: number, Z: number, Share: number }
export type Pull = {
	StartSeconds: number,
	StopSeconds: number,
	Turn: number, -- radians a second
	Pivot: number,
	Breakaway: number,
}

local HeftRules = {}

function HeftRules.Spring(): Spring
	return { At = 0, Speed = 0 }
end

-- `quick` in radians a second; `damping` 1 comes to rest without swinging over
function HeftRules.Swing(spring: Spring, goal: number, quick: number, damping: number, dt: number): number
	local left = math.min(dt, 0.1)
	while left > 0 do
		local step = math.min(left, 1 / 120)
		spring.Speed += ((goal - spring.At) * quick * quick - spring.Speed * 2 * damping * quick) * step
		spring.At += spring.Speed * step
		left -= step
	end
	return spring.At
end

-- Knocks a resting spring so that it goes about `far` before it comes back.
function HeftRules.Knock(spring: Spring, far: number, quick: number, damping: number)
	local late = math.sqrt(math.max(1e-3, 1 - damping * damping))
	spring.Speed += far * quick * math.exp(damping / late * math.atan2(late, damping))
end

-- One frame of a heavy body that is asked to go (wishX, wishZ), length 0..1: it turns at its own pace, slows down to turn
-- far, and gets going and stops over a while.
function HeftRules.Drive(drive: Drive, wishX: number, wishZ: number, pull: Pull, dt: number)
	local wish = math.min(1, math.sqrt(wishX * wishX + wishZ * wishZ))
	local goal = 0
	if wish > 0.05 then
		local cross, dot = drive.X * wishZ - drive.Z * wishX, drive.X * wishX + drive.Z * wishZ
		local off = math.atan2(cross, dot)
		local turn = math.clamp(off, -pull.Turn * dt, pull.Turn * dt)
		local cos, sin = math.cos(turn), math.sin(turn)
		drive.X, drive.Z = drive.X * cos - drive.Z * sin, drive.X * sin + drive.Z * cos
		goal = wish * math.max(pull.Pivot, math.cos(off - turn))
	end
	if goal > drive.Share then
		-- Taking Breakaway into account, it is at the full pace after StartSeconds
		local push = math.log((pull.Breakaway + 1) / pull.Breakaway) / pull.StartSeconds
		drive.Share = math.min(goal, drive.Share + push * (pull.Breakaway + drive.Share) * dt)
	else
		drive.Share = math.max(goal, drive.Share - dt / pull.StopSeconds)
	end
end

-- A leg of two bones that has to reach over `span`: how far the upper bone turns away from the straight line, in radians, and
-- the span it really reaches.
function HeftRules.Knee(upper: number, lower: number, span: number): (number, number)
	local reach = math.clamp(span, math.abs(upper - lower) + 0.01, (upper + lower) * 0.9999)
	local cos = (upper * upper + reach * reach - lower * lower) / (2 * upper * reach)
	return math.acos(math.clamp(cos, -1, 1)), reach
end

return table.freeze(HeftRules)
