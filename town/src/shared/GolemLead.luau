--!strict
-- The player's golem as a piece one commands, in a battle seen from above (WAR.md): it walks where it was sent, goes for whom it was
-- sent at, and stomps and throws by itself when somebody is near enough. HeftController does the walking.
local Shared = script.Parent
local Battlefield = require(Shared.World.Battlefield)
local WarConfig = require(Shared.Config.WarConfig)
local WarView = require(Shared.WarView)

export type Hands = {
	Me: number,
	Body: () -> WarView.Body?,
	At: () -> (number?, number?), -- where it stands on this machine
	Steer: (way: Vector3?) -> (),
	Ready: (move: string) -> boolean,
	Move: (move: string, x: number, z: number) -> (),
}
type Goal = { X: number, Z: number, Kind: string?, Id: number? }

local MOVES = WarConfig.Golem.Moves
local ARRIVED = 9 -- studs
local NEAR = 130 -- it throws by itself at enemies this near
local EVERY = 0.25 -- seconds between two looks round
local CLOSE = 0.75 -- of a stomp's reach: so near it goes to whom it attacks

local GolemLead = {}

function GolemLead.new(field: Battlefield.Field, view: WarView.View, hands: Hands)
	local lead = {}
	local goal: Goal? = nil
	local way: { { number } } = {}
	local lookIn, wayIn = 0, 0
	local aim: { number }? = nil

	function lead.Go(x: number, z: number)
		goal, wayIn = { X = x, Z = z }, 0
	end
	function lead.Attack(kind: "Squad" | "Body", id: number, x: number, z: number)
		goal, wayIn = { X = x, Z = z, Kind = kind :: string, Id = id :: number? } :: Goal, 0
	end
	function lead.Stop()
		goal = nil
		hands.Steer(nil)
	end
	function lead.Goal(): Goal?
		return goal
	end
	-- Where it would throw a rock by itself
	function lead.Aim(): (number?, number?)
		if aim then
			return aim[1], aim[2]
		end
		return nil, nil
	end

	local function targetOf(now: Goal): (any, number)
		if now.Kind == "Squad" then
			return view.Squads[now.Id :: number], 0
		end
		local body = view.Bodies[now.Id :: number]
		return if body and not body.Down then body else nil, if body then body.Radius else 0
	end

	-- A gate that is shut is in the way of all that is behind it
	local function gateBefore(x: number, z: number, toX: number, toZ: number): WarView.Body?
		if field.InYard(x, z) == field.InYard(toX, toZ) then
			return nil
		end
		for _, body in view.Bodies do
			if body.Kind == "Gate" and not body.Down and WarView.Enemies(view, hands.Me, body.Side) then
				return body
			end
		end
		return nil
	end

	local function fight(x: number, z: number, wanted: any, wantedRadius: number)
		local stomp, throw = false, nil :: { number }?
		local least = NEAR
		local function look(side: number, bx: number, bz: number, radius: number)
			if WarView.Enemies(view, hands.Me, side) then
				local far = math.sqrt((bx - x) ^ 2 + (bz - z) ^ 2) - radius
				stomp = stomp or far < MOVES.Stomp.Radius * 0.8
				if far < least then
					throw, least = { bx, bz }, far
				end
			end
		end
		for _, squad in view.Squads do
			look(squad.Side, squad.X, squad.Z, 0)
		end
		for _, body in view.Bodies do
			if not body.Down and not body.Safe then
				look(body.Side, body.X, body.Z, body.Radius)
			end
		end
		if wanted and math.sqrt((wanted.X - x) ^ 2 + (wanted.Z - z) ^ 2) - wantedRadius < MOVES.Throw.Range * 0.9 then
			throw = { wanted.X, wanted.Z }
		end
		aim = throw
		if stomp and hands.Ready("Stomp") then
			hands.Move("Stomp", x, z)
		elseif throw and hands.Ready("Throw") then
			hands.Move("Throw", throw[1], throw[2])
		end
	end

	function lead.Step(dt: number)
		local body = hands.Body()
		local x, z = hands.At()
		if body == nil or body.Down or body.Safe or x == nil or z == nil then
			aim = nil
			hands.Steer(nil)
			return
		end
		local now = goal
		local target: any, radius = nil, 0
		if now and now.Kind then
			target, radius = targetOf(now)
			if target == nil then
				goal, now = nil, nil -- beaten
			else
				now.X, now.Z = target.X, target.Z
			end
		end
		local toX: number?, toZ: number?, stop = nil, nil, ARRIVED
		if now then
			toX, toZ = now.X, now.Z
			local gate = gateBefore(x, z, now.X, now.Z)
			if gate then
				target, radius = gate, gate.Radius
				toX, toZ = gate.X, gate.Z
			end
			if target then
				stop = radius + MOVES.Stomp.Radius * CLOSE
			end
		end
		lookIn -= dt
		if lookIn <= 0 then
			lookIn = EVERY
			fight(x, z, target, radius)
		end
		if toX == nil or toZ == nil then
			hands.Steer(nil)
			return
		end
		local endX, endZ = toX :: number, toZ :: number
		if math.sqrt((endX - x) ^ 2 + (endZ - z) ^ 2) <= stop then
			hands.Steer(nil)
			if target == nil then
				goal = nil
			end
			return
		end
		wayIn -= dt
		if wayIn <= 0 then
			wayIn = 1
			way = field.Find(x, z, endX, endZ)
		end
		local nextOne = way[1]
		while #way > 1 and math.sqrt((nextOne[1] - x) ^ 2 + (nextOne[2] - z) ^ 2) < ARRIVED * 1.6 do
			table.remove(way, 1)
			nextOne = way[1]
		end
		local dx, dz = nextOne[1] - x, nextOne[2] - z
		local long = math.sqrt(dx * dx + dz * dz)
		if long > 0.5 then
			hands.Steer(Vector3.new(dx / long, 0, dz / long))
		end
	end
	return lead
end

return table.freeze(GolemLead)
