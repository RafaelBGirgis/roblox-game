--!strict
-- Those who follow a hero through a level of the mine (DEEP.md, "Parties"): they keep up, go for the creatures near the
-- hero, dig, and are knocked out. Decides where they go and when they strike; the blows themselves are DeepSim's.
local Shared = script.Parent.Parent
local DeepConfig = require(Shared.Config.DeepConfig)
local DeepMap = require(script.Parent.DeepMap)
local PartyConfig = require(Shared.Config.PartyConfig)

local RULES = DeepConfig.Rules

export type State = "Follow" | "Fight" | "Dig"
export type Mate = {
	Id: number, -- negative, so that nobody takes it for a player
	Owner: number,
	Kind: string,
	Figure: number, -- which of its kind's figures
	Slot: number, -- place behind the hero
	X: number,
	Z: number,
	DX: number, -- the way it faces
	DZ: number,
	Health: number,
	MaxHealth: number,
	State: State,
	HitAt: number, -- when the next blow is possible
	HurtAt: number,
	LostFor: number,
	Swing: number, -- counts its blows
}
type Place = { X: number, Z: number }
-- What this module reads of a level and its people; the types are DeepSim's
type Mob = { X: number, Z: number, Kind: string, State: string, Health: number }
type Vein = { X: number, Z: number, Kind: string, Left: number }
export type Leader = {
	Id: number,
	X: number,
	Z: number,
	WayX: number,
	WayZ: number,
	Safe: boolean,
	Down: boolean,
	Mates: { Mate },
	Mend: number, -- how many times faster everybody heals
}
export type Around = {
	Map: DeepMap.Map,
	Clock: number,
	Mobs: { Mob },
	Veins: { Vein },
	Field: { [number]: number }, -- steps to the leader
	CanDig: (vein: Vein) -> boolean, -- hard enough a pick, and room for what is in it
	Strike: (mate: Mate, mob: Mob) -> (),
	Dig: (mate: Mate, index: number) -> (),
}

local DeepCrew = {}

local function gap(a: Place, b: Place): number
	return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
end

-- The people of a party, in the order they walk: soldiers in front.
function DeepCrew.New(owner: number, crew: { [string]: number }): { Mate }
	local mates: { Mate } = {}
	for _, kind in PartyConfig.Order do
		local config = PartyConfig.Kinds[kind]
		for number = 1, crew[kind] or 0 do
			local mate: Mate = {
				Id = -(#mates + 1),
				Owner = owner,
				Kind = kind,
				Figure = (number - 1) % #config.Figures + 1,
				Slot = #mates + 1,
				X = 0,
				Z = 0,
				DX = 0,
				DZ = -1,
				Health = config.Health,
				MaxHealth = config.Health,
				State = "Follow",
				HitAt = 0,
				HurtAt = -math.huge,
				LostFor = 0,
				Swing = 0,
			}
			table.insert(mates, mate)
		end
	end
	return mates
end

-- Where the one with this number walks: in files to the left and right of the hero. The way behind the hero stays empty, for
-- the player looks along it. `narrow`: where the walls are near, the outer files close up behind the inner ones.
local function slotOf(leader: Leader, slot: number, narrow: boolean?): Place
	local files = PartyConfig.Files
	local index = slot - 1
	local side = if index % 2 == 0 then -1 else 1
	local across, back
	if narrow then
		across, back = files.Across[1] * 0.75, files.Ahead - index // 2 * files.Along * 0.8
	else
		across, back =
			files.Across[index // 2 % #files.Across + 1], files.Ahead - index // 2 // #files.Across * files.Along
	end
	return {
		X = leader.X + leader.WayX * back - leader.WayZ * side * across,
		Z = leader.Z + leader.WayZ * back + leader.WayX * side * across,
	}
end

local function spotOf(map: DeepMap.Map, leader: Leader, slot: number): Place
	for _, narrow in { false, true } do
		local spot = slotOf(leader, slot, narrow)
		if DeepMap.IsOpen(map, spot.X, spot.Z) then
			return spot
		end
	end
	return leader
end

-- All of them beside the hero, on open ground.
function DeepCrew.Gather(map: DeepMap.Map, leader: Leader)
	for _, mate in leader.Mates do
		local spot = spotOf(map, leader, mate.Slot)
		mate.X, mate.Z = spot.X, spot.Z
		mate.LostFor = 0
	end
end

local function move(around: Around, mates: { Mate }, mate: Mate, toX: number, toZ: number, speed: number, dt: number)
	local dx, dz = toX - mate.X, toZ - mate.Z
	local far = math.sqrt(dx * dx + dz * dz)
	if far < 0.5 then
		return
	end
	dx, dz = dx / far, dz / far
	mate.DX, mate.DZ = dx, dz
	local step = math.min(far, speed * dt)
	-- Not on top of each other
	for _, other in mates do
		if other ~= mate then
			local apart = gap(other, mate)
			local room = PartyConfig.Radius * 2
			if apart < room and apart > 0.01 then
				dx += (mate.X - other.X) / apart * 0.7
				dz += (mate.Z - other.Z) / apart * 0.7
			end
		end
	end
	local map = around.Map
	if DeepMap.IsOpen(map, mate.X + dx * step, mate.Z + dz * step) then
		mate.X += dx * step
		mate.Z += dz * step
	elseif DeepMap.IsOpen(map, mate.X + dx * step, mate.Z) then
		mate.X += dx * step
	elseif DeepMap.IsOpen(map, mate.X, mate.Z + dz * step) then
		mate.Z += dz * step
	end
end

-- To the hero's side, round corners by the hero's own field.
local function follow(around: Around, leader: Leader, mate: Mate, dt: number)
	mate.State = "Follow"
	local map = around.Map
	local goal = spotOf(map, leader, mate.Slot)
	local far = gap(goal, mate)
	if far < 3 or (goal == leader and far < 10) then
		return
	end
	if DeepMap.Clear(map, mate.X, mate.Z, goal.X, goal.Z) then
		move(around, leader.Mates, mate, goal.X, goal.Z, PartyConfig.Speed * math.clamp(far / 14, 0.35, 1), dt)
		return
	end
	local cell = DeepMap.CellAt(map.Size, mate.X, mate.Z)
	local lowest = if cell then around.Field[cell] or math.huge else math.huge
	local toX, toZ = leader.X, leader.Z
	if cell then
		for _, next in { cell - map.Size, cell + map.Size, cell - 1, cell + 1 } do
			local steps = around.Field[next]
			if steps and steps < lowest then
				lowest = steps
				toX, toZ = DeepMap.Middle(map.Size, next)
			end
		end
	end
	move(around, leader.Mates, mate, toX, toZ, PartyConfig.Speed, dt)
end

local function awake(mob: Mob): boolean
	return mob.State ~= "Hide" and mob.State ~= "Sleep" and mob.State ~= "Rise" and mob.State ~= "Under"
end

local function pickMob(around: Around, leader: Leader, mate: Mate, config: PartyConfig.Kind): Mob?
	local best: Mob?, nearest = nil, math.huge
	for _, mob in around.Mobs do
		if awake(mob) then
			local far = gap(mob, mate)
			local out = math.min(gap(mob, leader), far + if config.Notice < 40 then 0 else PartyConfig.FightReach)
			if out <= config.Notice and far < nearest then
				if DeepMap.Clear(around.Map, mate.X, mate.Z, mob.X, mob.Z) then
					best, nearest = mob, far
				end
			end
		end
	end
	return best
end

-- Where this one stands to strike a creature: round it, away from the hero's own side, so that both stay in sight.
local function postOf(around: Around, leader: Leader, mate: Mate, mob: Mob, reach: number): Place?
	local wayX, wayZ = leader.X - mob.X, leader.Z - mob.Z
	local long = math.sqrt(wayX * wayX + wayZ * wayZ)
	if long < 0.5 then
		return nil
	end
	local turns = PartyConfig.Round
	local side = if mate.Slot % 2 == 0 then -1 else 1
	local turn = math.rad(turns[(mate.Slot - 1) // 2 % #turns + 1]) * side
	local far = reach * 0.85 / long
	local x = mob.X + (wayX * math.cos(turn) - wayZ * math.sin(turn)) * far
	local z = mob.Z + (wayX * math.sin(turn) + wayZ * math.cos(turn)) * far
	if DeepMap.IsOpen(around.Map, x, z) and DeepMap.Clear(around.Map, mate.X, mate.Z, x, z) then
		return { X = x, Z = z }
	end
	return nil
end

local function stepMate(around: Around, leader: Leader, mate: Mate, dt: number)
	local config = PartyConfig.Kinds[mate.Kind]
	local now = around.Clock
	if now - mate.HurtAt >= PartyConfig.HealAfter or leader.Safe then
		local pace = PartyConfig.Heal * leader.Mend * (if leader.Safe then RULES.LiftHeal else 1)
		mate.Health = math.min(mate.MaxHealth, mate.Health + mate.MaxHealth * pace * dt)
	end
	-- Left behind: they come running out of the dark
	local apart = gap(leader, mate)
	local cell = DeepMap.CellAt(around.Map.Size, mate.X, mate.Z)
	local lost = apart > PartyConfig.LostAt or cell == nil or around.Field[cell] == nil
	mate.LostFor = if lost then mate.LostFor + dt else 0
	if mate.LostFor > PartyConfig.LostSeconds or apart > PartyConfig.LostAt * 2 then
		mate.X, mate.Z = leader.X, leader.Z
		mate.LostFor = 0
	end
	if leader.Safe or leader.Down or apart > PartyConfig.FightReach + 20 then
		follow(around, leader, mate, dt)
		return
	end

	local mob = pickMob(around, leader, mate, config)
	if mob then
		mate.State = "Fight"
		local far = gap(mob, mate)
		local reach = config.Reach + DeepConfig.Mobs[mob.Kind].Radius
		if far > 0.01 then
			mate.DX, mate.DZ = (mob.X - mate.X) / far, (mob.Z - mate.Z) / far
		end
		local post = if config.Reach < 40 then postOf(around, leader, mate, mob, reach) else nil
		if far > reach or (post and gap(post, mate) > 4) then
			local faceX, faceZ = mate.DX, mate.DZ
			local goal = post or mob
			move(around, leader.Mates, mate, goal.X, goal.Z, PartyConfig.Speed, dt)
			if far <= reach then
				mate.DX, mate.DZ = faceX, faceZ -- they go round it with their eyes on it
			end
		end
		if far <= reach and now >= mate.HitAt then
			mate.HitAt = now + config.Every
			mate.Swing += 1
			around.Strike(mate, mob)
		end
		return
	end

	if config.Dig > 0 then
		local best, nearest = nil :: number?, math.huge
		for index, vein in around.Veins do
			if vein.Left > 0 and gap(vein, leader) <= PartyConfig.DigReach then
				local far = gap(vein, mate)
				-- A vein sits in the wall: straight to it is never quite clear, so its own cell is left out
				if far < nearest and around.CanDig(vein) then
					best, nearest = index, far
				end
			end
		end
		if best then
			mate.State = "Dig"
			local vein = around.Veins[best]
			local reach = config.Reach + DeepConfig.Veins[vein.Kind].Size / 2 + 3
			if nearest > reach then
				move(around, leader.Mates, mate, vein.X, vein.Z, PartyConfig.Speed * 0.8, dt)
			else
				mate.DX, mate.DZ =
					(vein.X - mate.X) / math.max(nearest, 0.01), (vein.Z - mate.Z) / math.max(nearest, 0.01)
				if now >= mate.HitAt then
					mate.HitAt = now + config.Every
					mate.Swing += 1
					around.Dig(mate, best)
				end
			end
			return
		end
	end
	follow(around, leader, mate, dt)
end

function DeepCrew.Step(around: Around, leader: Leader, dt: number)
	for _, mate in table.clone(leader.Mates) do
		stepMate(around, leader, mate, dt)
	end
end

-- The one a creature at `mob` would rather go for than somebody at `far` studs, or nil.
function DeepCrew.Tempting(map: DeepMap.Map, leader: Leader, mob: Place, far: number): Mate?
	local best: Mate?, nearest = nil, far
	for _, mate in leader.Mates do
		local seems = gap(mate, mob) / PartyConfig.Kinds[mate.Kind].Tempts
		if seems < nearest and DeepMap.Clear(map, mob.X, mob.Z, mate.X, mate.Z) then
			best, nearest = mate, seems
		end
	end
	return best
end

return table.freeze(DeepCrew)
