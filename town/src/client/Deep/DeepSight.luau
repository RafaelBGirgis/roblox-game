--!strict
-- Keeps the hero in sight: tells which of the bodies drawn down there stand between the camera and the hero, so that they
-- can be drawn see-through for as long as they do. Pure numbers, touches no part.
local DeepSight = {}

local MOST = 0.8 -- how see-through they become
local STEPS = 8 -- between nothing and all of it, so that parts are not written to every frame
local SPEED = 7 -- of the whole way, a second
local HERO_WIDE = 4 -- half of the hero, in studs
local HERO_LOW = 4 -- above the feet: whoever hides less than this hides nothing that matters
local NEAR_HERO = 0.95 -- of the way from the camera to the hero; beside or behind the hero nobody is in the way

local eye: Vector3? = nil
local hero = Vector3.zero

-- Every frame, before anything asks. `feet`: where the hero stands; nil when there is nobody to look at.
function DeepSight.Look(from: Vector3?, feet: Vector3?)
	eye = if feet then from else nil
	hero = feet or Vector3.zero
end

-- Whether an upright body of this size, standing there, hides the hero.
function DeepSight.Hides(foot: Vector3, radius: number, height: number): boolean
	local from = eye
	if from == nil then
		return false
	end
	local wayX, wayZ = hero.X - from.X, hero.Z - from.Z
	local long = wayX * wayX + wayZ * wayZ
	if long < 1 then
		return false -- straight from above
	end
	local x, z = foot.X - from.X, foot.Z - from.Z
	local share = (x * wayX + z * wayZ) / long
	if share > NEAR_HERO then
		return false
	end
	share = math.max(0, share)
	local aside = math.sqrt((x - wayX * share) ^ 2 + (z - wayZ * share) ^ 2)
	-- The nearer to the camera, the less of the way the hero takes up
	if aside > radius + HERO_WIDE * share then
		return false
	end
	local sight = from.Y + (hero.Y + HERO_LOW - from.Y) * share
	return sight < foot.Y + height
end

-- How far a body has faded, 0..1, one frame later.
function DeepSight.Ease(now: number, hides: boolean, dt: number): number
	return if hides then math.min(1, now + dt * SPEED) else math.max(0, now - dt * SPEED)
end

-- What that is as LocalTransparencyModifier.
function DeepSight.Clear(share: number): number
	return math.floor(share * STEPS + 0.5) / STEPS * MOST
end

return table.freeze(DeepSight)
