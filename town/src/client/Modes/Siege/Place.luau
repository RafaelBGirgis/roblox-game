--!strict
-- Whether this machine may put a climbing golem on the stone. The server holds the golem still meanwhile and says "it climbs" in
-- messages, but where it stands comes by another way and can be here first. When the server has moved it, home or down to the
-- ground, one more write from here would win: the golem would be let go where the climb was, for good on an empty battlefield.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local CONFIG = require(Shared.Config.Modes.Siege)

export type Held = {
	Wrote: Vector3?, -- where this machine put it last
	Until: number, -- the server has just moved it: hands off until then
}

local FIELD = CONFIG.Flat * 2 -- studs from Home; whoever is farther off is not in this siege any more
local MOVED = 4 -- studs: more than rounding, less than any move of the server
local HANDS_OFF = 0.6 -- seconds, until the message has come too

local Place = {}

function Place.New(): Held
	return { Wrote = nil, Until = 0 }
end

-- `at`: where it is now
function Place.May(held: Held, at: Vector3, now: number): boolean
	local dx, dz = at.X - CONFIG.Home.X, at.Z - CONFIG.Home.Z
	if dx * dx + dz * dz > FIELD * FIELD then
		held.Wrote = nil
		return false
	end
	local wrote = held.Wrote
	if wrote and (at - wrote).Magnitude > MOVED then
		held.Wrote, held.Until = nil, now + HANDS_OFF
	end
	return now >= held.Until
end

function Place.Let(held: Held)
	held.Wrote, held.Until = nil, 0
end

return Place
