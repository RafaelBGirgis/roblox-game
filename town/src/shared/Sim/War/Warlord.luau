--!strict
-- What every golem that no player leads knows about a fight (WAR.md): what a squad is worth, and whom to strike. Pure. How it leads its
-- soldiers is in Sim/War/Captain.
local WarConfig = require(script.Parent.Parent.Parent.Config.WarConfig)
local WarSim = require(script.Parent.Parent.WarSim)

export type Blow = { Move: "Stomp" | "Throw", X: number, Z: number }

local MOVES = WarConfig.Golem.Moves

local Warlord = {}

local function apart(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

-- What a squad is worth in a fight
function Warlord.Worth(war: WarSim.War, squad: WarSim.Squad): number
	local kind = war.Kinds[squad.Kind]
	return math.sqrt(squad.Health * squad.Health / squad.PerMan * kind.Damage)
end

-- The blow it strikes now, if any. `ready`: when its moves can be made again (ModeService.Strike keeps it).
function Warlord.Blow(
	war: WarSim.War,
	lord: { Side: number, BlowAt: number, Numbers: { Aim: number, Pause: number }, Golems: number? },
	body: WarSim.Body,
	ready: { [string]: number }
): Blow?
	if war.Clock < lord.BlowAt then
		return nil
	end
	local close, x: number?, z: number?, least = 0, nil, nil, MOVES.Throw.Range :: number
	local function look(at: number, atZ: number, side: number, weight: number)
		if side == 0 or not WarSim.Enemies(war, lord.Side, side) then
			return
		end
		local far = apart(at, atZ, body.X, body.Z)
		if far <= MOVES.Stomp.Radius then
			close += 1
		end
		if far * weight < least and far < MOVES.Throw.Range then
			x, z, least = at, atZ, far * weight
		end
	end
	for _, squad in war.Squads do
		look(squad.X, squad.Z, squad.Side, 1)
	end
	for _, other in war.Bodies do
		if not other.Down and not other.Safe then
			look(other.X, other.Z, other.Side, lord.Golems or 0.8)
		end
	end
	local wanted: Blow? = nil
	if close > 0 and war.Clock >= (ready.Stomp or 0) then
		wanted = { Move = "Stomp", X = body.X, Z = body.Z }
	elseif x and z and war.Clock >= (ready.Throw or 0) then
		local aim = lord.Numbers.Aim
		wanted = { Move = "Throw", X = x + (war.Random() * 2 - 1) * aim, Z = z + (war.Random() * 2 - 1) * aim }
	end
	if wanted then
		lord.BlowAt = war.Clock + lord.Numbers.Pause * (0.8 + war.Random() * 0.4)
	end
	return wanted
end

return table.freeze(Warlord)
