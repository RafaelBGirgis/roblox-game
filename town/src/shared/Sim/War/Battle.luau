--!strict
-- What every fight on a battlefield shares (WAR.md, "Battlefields"): the gate of a castle, and who has won. Pure.
local FieldConfig = require(script.Parent.Parent.Parent.Config.FieldConfig)
local WarSim = require(script.Parent.Parent.WarSim)

local Battle = {}

-- Shuts the castle's gate for everybody who is no friend of `side`. nil when there is no castle.
function Battle.ShutGate(war: WarSim.War, side: number): WarSim.Body?
	local field = war.Field
	local castle = if field then field.Castle else nil
	if castle == nil then
		return nil
	end
	local gate = WarSim.AddBody(war, {
		Side = side,
		Kind = "Gate",
		Name = "The gate",
		X = castle.GateX,
		Z = castle.GateZ,
		Radius = FieldConfig.Gate.Radius,
		Health = FieldConfig.Gate.Health,
		Tag = nil,
	})
	war.Gate = if gate then gate.Id else nil
	return gate
end

-- Can this team still fight? Not without soldiers on the field once nobody can come out any more
function Battle.Stands(war: WarSim.War, team: number): boolean
	local golem, troops = false, false
	for _, squad in war.Squads do
		if war.Sides[squad.Side].Team == team then
			return true
		end
	end
	for _, body in war.Bodies do
		if body.Kind == "Golem" and not body.Down and war.Sides[body.Side].Team == team then
			golem = true
			troops = troops or WarSim.CountTroops(war, body.Side) > 0
		end
	end
	return golem and troops
end

-- The team that has won, of 1 and 2; 0 when both are beaten; nil while they fight
function Battle.Winner(war: WarSim.War): number?
	local one, two = Battle.Stands(war, 1), Battle.Stands(war, 2)
	if one and two then
		return nil
	end
	return if one then 1 elseif two then 2 else 0
end

return table.freeze(Battle)
