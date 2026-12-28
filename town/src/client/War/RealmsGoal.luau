--!strict
-- The line at the top of the screen for the wars over the kingdoms: what is to be done now. Shared by client/Modes/Kingdoms and
-- client/Modes/Warlord. Kit is ModeController.Kit.
local RealmsGoal = {}

-- A golem that is down goes before everything else. True when there is one.
function RealmsGoal.Gem(kit: any): boolean
	local me = kit.War.Sides[kit.Me]
	if me == nil then
		return false
	end
	for _, place in kit.War.Places do
		if place.For then
			local owner = kit.War.Sides[place.Owner]
			if place.For == me.Team then
				kit.Goal(`{place.Name} lies open! Send your squads into the ring.`, place.Share)
			else
				local whose = if place.Owner == kit.Me then "Your" elseif owner then `{owner.Name}'s` else "A"
				kit.Goal(`{whose} gemstone lies open! Guard it.`, place.Share)
			end
			return true
		end
	end
	return false
end

-- Says it once when a golem goes down
function RealmsGoal.Events(kit: any, events: { any })
	for _, event in events do
		local body = if event.Kind == "BodyDown" then kit.War.Bodies[event.Body] else nil
		local me = kit.War.Sides[kit.Me]
		local side = if body then kit.War.Sides[body.Side] else nil
		if body and me and side and side.Team ~= me.Team then
			kit.Say(`{body.Name} is down! Take the gemstone!`, "Good")
		end
	end
end

return table.freeze(RealmsGoal)
