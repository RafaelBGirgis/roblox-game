--!strict
-- Computer players in the empty places of a siege. One of them draws the fists while the players climb, and the other way round.
-- They see a move a moment late and sometimes not at all, and call only what a player can call.
local Shared = script.Parent.Parent.Parent
local CONFIG = require(Shared.Config.Modes.Siege)
local SiegeSim = require(script.Parent.SiegeSim)
local SiegeWay = require(script.Parent.SiegeWay)

local BOT = CONFIG.Bot

export type Mate = {
	Role: "Climb" | "Draw",
	Seen: SiegeSim.Act?, -- the move he has thought about
	At: number, -- when he does something about it
	Heeds: boolean,
	Goal: string?, -- the stone he is after
	Around: number, -- the way he runs round it, 1 or -1
}
export type Crew = { [number]: Mate }

local SiegeCrew = {}

-- The next node on the shortest way from one node to another
local function nextOn(from: string, to: string): (string?, number)
	local far: { [string]: number } = { [to] = 0 }
	local queue = { to }
	-- Few enough nodes to go over them until nothing gets shorter
	while #queue > 0 do
		local at = table.remove(queue, 1) :: string
		for _, next in SiegeSim.Around[at] do
			local length = far[at] + 1
			if far[next.To] == nil or length < far[next.To] then
				far[next.To] = length
				table.insert(queue, next.To)
			end
		end
	end
	local best, least = nil :: string?, math.huge
	for _, next in SiegeSim.Around[from] do
		if far[next.To] < least then
			best, least = next.To, far[next.To]
		end
	end
	return best, far[from]
end
SiegeCrew.NextOn = nextOn

local function roles(siege: SiegeSim.Siege, crew: Crew)
	local bots: { number } = {}
	local drawn = false -- a player on the ground draws the fists himself
	local led = SiegeSim.Led(siege)
	for id, sieger in siege.Siegers do
		if sieger.Bot then
			table.insert(bots, id)
			if crew[id] == nil then
				crew[id] = { Role = "Climb", At = 0, Heeds = true, Around = if siege.Random() < 0.5 then -1 else 1 }
			end
		elseif sieger.State ~= "Climb" then
			drawn = true
		end
	end
	table.sort(bots)
	for index, id in bots do
		local role: "Climb" | "Draw" = "Climb"
		-- With a player among them the stones are the player's, the crown above all
		local leaves = led and (siege.Order == "Auto" or SiegeSim.Open(siege, "Crown"))
		if leaves or siege.Order == "Draw" or (siege.Order == "Auto" and not drawn and index == 1) then
			role = "Draw"
		end
		crew[id].Role = role
	end
end

local function goalOf(siege: SiegeSim.Siege, crew: Crew, id: number, from: string): string?
	local best, least = nil :: string?, math.huge
	for stone in CONFIG.Stones do
		if SiegeSim.Open(siege, stone) and not (stone == "Crown" and SiegeSim.Led(siege)) then
			local _, away = nextOn(from, stone)
			for other, mate in crew do
				if other ~= id and mate.Goal == stone and mate.Role == "Climb" then
					away += 3
				end
			end
			if crew[id].Goal == stone then
				away -= 1.5 -- he sticks to it
			end
			if away < least or (away == least and stone < (best :: string)) then
				best, least = stone, away
			end
		end
	end
	return best
end

local function climb(siege: SiegeSim.Siege, crew: Crew, sieger: SiegeSim.Sieger, mate: Mate)
	local spot = sieger.Spot :: SiegeSim.Spot
	local act = siege.Giant.Act
	local danger = if act and not act.Landed and siege.Clock >= mate.At and mate.Heeds then act.Move else nil
	if (danger == "Shake" or SiegeSim.Shaking(siege)) and mate.Heeds then
		SiegeSim.Hold(siege, sieger.Id, true)
		return
	end
	if sieger.Held then
		SiegeSim.Hold(siege, sieger.Id, false)
	end
	if danger == "Swat" and act and act.Spot and SiegeSim.Between(spot, act.Spot) < CONFIG.SwatReach + 0.05 then
		if sieger.Toward == nil then
			local at = SiegeSim.NodeAt(spot)
			local ways = if at then SiegeSim.Around[at] else nil
			SiegeSim.Go(
				siege,
				sieger.Id,
				if ways then ways[1 + math.floor(siege.Random() * #ways) % #ways].To else SiegeSim.NearNode(spot)
			)
		end
		return
	end
	local node = SiegeSim.NodeAt(spot)
	if node == nil then
		if sieger.Toward == nil then
			SiegeSim.Go(siege, sieger.Id, SiegeSim.NearNode(spot))
		end
		return
	end
	mate.Goal = goalOf(siege, crew, sieger.Id, node)
	local ledge = CONFIG.Nodes[node].Ledge
	if mate.Goal == node and mate.Role == "Climb" and SiegeSim.StoneAt(siege, sieger) then
		if sieger.Grip > BOT.LeaveAt then
			SiegeSim.Hammer(siege, sieger.Id)
			return
		elseif not ledge then
			SiegeSim.Go(siege, sieger.Id, "Nape")
			return
		end
	end
	if ledge and sieger.Grip < BOT.RestUntil then
		return
	end
	if mate.Role == "Draw" and SiegeSim.Led(siege) then
		SiegeSim.Go(siege, sieger.Id, (SiegeWay.Down(spot))) -- back to the ground, to shout
	elseif mate.Goal and mate.Goal ~= node then
		SiegeSim.Go(siege, sieger.Id, (nextOn(node, mate.Goal)))
	end
end

local function walk(sieger: SiegeSim.Sieger, x: number, z: number, dt: number)
	local dx, dz = x - sieger.X, z - sieger.Z
	local away = math.sqrt(dx * dx + dz * dz)
	if away > 1 then
		local step = math.min(away, CONFIG.SiegerPace * dt)
		sieger.X += dx / away * step
		sieger.Z += dz / away * step
	end
end

local function onFoot(siege: SiegeSim.Siege, sieger: SiegeSim.Sieger, mate: Mate, dt: number)
	local giant = siege.Giant
	local act = giant.Act
	if act and not act.Landed and act.X and act.Z and siege.Clock >= mate.At and mate.Heeds then
		local reach = if act.Move == "Stomp" then CONFIG.StompRadius else CONFIG.SlamRadius
		local dx, dz = sieger.X - act.X, sieger.Z - act.Z
		local away = math.sqrt(dx * dx + dz * dz)
		if away < reach + 6 then
			if away < 1 then
				dx, dz, away = 1, 0, 1
			end
			walk(sieger, act.X + dx / away * (reach + 12), act.Z + dz / away * (reach + 12), dt)
			return
		end
	end
	if mate.Role == "Climb" then
		if SiegeSim.Grab(siege, sieger.Id) then
			return
		end
		local x, z
		if giant.Knelt then
			x, z = SiegeSim.HoldAt(siege, "HipL")
		else
			-- The leg whose knee still glows, or the nearer one
			local left = giant.Stones.KneeL > 0
			if left == (giant.Stones.KneeR > 0) then
				left = sieger.Id % 2 == 0
			end
			x, z = SiegeSim.HoldAt(siege, if left then "FootL" else "FootR")
		end
		walk(sieger, x, z, dt)
		return
	end
	-- Before its face, a little to one side, always moving
	SiegeSim.Shout(siege, sieger.Id)
	local turn = giant.Turn + 0.35 * mate.Around
	walk(sieger, giant.X - math.sin(turn) * BOT.Stand, giant.Z - math.cos(turn) * BOT.Stand, dt * 0.8)
	if siege.Random() < dt * 0.15 then
		mate.Around = -mate.Around
	end
end

function SiegeCrew.Think(siege: SiegeSim.Siege, crew: Crew, dt: number)
	roles(siege, crew)
	local act = siege.Giant.Act
	for id, mate in crew do
		local sieger = siege.Siegers[id]
		if not sieger then
			crew[id] = nil
			continue
		end
		if act and mate.Seen ~= act then
			mate.Seen = act
			mate.At = siege.Clock + BOT.Eyes[1] + (BOT.Eyes[2] - BOT.Eyes[1]) * siege.Random()
			mate.Heeds = siege.Random() < BOT.Heeds
		end
		if sieger.State == "Climb" then
			if mate.Role == "Draw" and SiegeSim.Height(sieger.Spot :: SiegeSim.Spot) < 0.6 then
				SiegeSim.LetGo(siege, id)
			else
				climb(siege, crew, sieger, mate)
			end
		elseif sieger.State == "Ground" then
			mate.Goal = nil
			onFoot(siege, sieger, mate, dt)
		end
	end
end

return SiegeCrew
