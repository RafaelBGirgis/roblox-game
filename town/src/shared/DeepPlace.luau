--!strict
-- Where the Deep is in the world, and how its news travels. Level 0 is the camp, whose X and Z count from its middle;
-- those of a level count from its corner, as in Sim/DeepMap.
local DeepConfig = require(script.Parent.Config.DeepConfig)
local Endless = require(script.Parent.Config.Deep.Endless)
local DeepMap = require(script.Parent.Sim.DeepMap)
local DeepCrew = require(script.Parent.Sim.DeepCrew)
local DeepSim = require(script.Parent.Sim.DeepSim)
local PartyConfig = require(script.Parent.Config.PartyConfig)

local RULES = DeepConfig.Rules
local GRID = Endless.Grid
local HALF = RULES.Cell * RULES.Size / 2

-- What the DeepState remote brings, only to the player it is about. Map comes with the first state of every visit to a
-- level. `Level` nil: the player is back on the island.
export type State = {
	Level: number?,
	Map: DeepMap.Map?, -- without its lurkers
	Left: { number }?, -- with Map: what is left of every vein, 0..1
	SiteLeft: { number }?, -- with Map: the same for every site
	Health: number,
	MaxHealth: number,
	Bag: { [string]: number },
	BagMost: number,
	Danger: number, -- 0..Rules.Danger.Most, with fractions
	Lift: string?, -- "Entry" or "Shaft" while standing in its light
	Down: boolean,
	Deepest: number, -- the deepest level this golem may go to
	Depth: number, -- the deepest floor of the endless depths it has ever reached; 0 for none
	Goal: DeepSim.Goal?, -- what opens the shaft of this floor
	Power: { [string]: number },
	Goods: { [string]: number }, -- in the town, for the anvil
	Stash: { Level: number, X: number, Z: number, Seconds: number, Count: number }?,
	Finds: number, -- see DeepSim.HasFind
	Party: {
		Hero: string, -- a key of PartyConfig.Heroes
		Level: number,
		Share: number, -- of the way to the next level
		Skill: number, -- seconds until the rune can be called
		Cooldown: number, -- seconds from one call to the next
		Up: { [string]: number }, -- who still stands, by kind
		Hurt: { [string]: number }, -- who was knocked out
	},
	Friends: { [string]: number }, -- UserId as text → level, of everybody down here
}

export type Move = { Id: number, Kind: string, X: number, Z: number, Angle: number, Health: number, State: string }

local DeepPlace = {}

-- The middle of the floor.
function DeepPlace.Center(level: number): Vector3
	local floor = level - #DeepConfig.Levels - 1
	if floor < 0 then
		return RULES.Origin + Vector3.new(RULES.Apart * level, 0, 0)
	end
	-- The endless depths in rows behind them. Far down the rows begin again: nobody is on two floors so far apart
	local row = floor // GRID.Across % GRID.Rows + 1
	return RULES.Origin + Vector3.new(RULES.Apart * (floor % GRID.Across), 0, RULES.Apart * row)
end

function DeepPlace.ToWorld(level: number, x: number, z: number): Vector3
	local center = DeepPlace.Center(level)
	if level == 0 then
		return center + Vector3.new(x, 0, z)
	end
	return center + Vector3.new(x - HALF, 0, z - HALF)
end

function DeepPlace.ToLocal(level: number, position: Vector3): (number, number)
	local center = DeepPlace.Center(level)
	if level == 0 then
		return position.X - center.X, position.Z - center.Z
	end
	return position.X - center.X + HALF, position.Z - center.Z + HALF
end

-- Mobs, ten times a second: 12 bytes each -------------------------------------------------------------------------

local KINDS: { string } = {}
for kind in DeepConfig.Mobs do
	table.insert(KINDS, kind)
end
table.sort(KINDS) -- the same on both sides
local STATES = { "Rise", "Hunt", "Warn", "Rest", "Stun", "Hide", "Sleep", "Flee", "Under" }
local EACH = 12

function DeepPlace.PackMoves(mobs: { DeepSim.Mob }): buffer
	local packed = buffer.create(#mobs * EACH)
	for index, mob in mobs do
		local at = (index - 1) * EACH
		buffer.writeu16(packed, at, mob.Id % 65536)
		buffer.writeu8(packed, at + 2, table.find(KINDS, mob.Kind) or 1)
		buffer.writeu8(packed, at + 3, table.find(STATES, mob.State) or 1)
		buffer.writeu16(packed, at + 4, math.clamp(math.floor(mob.X * 64 + 0.5), 0, 65535))
		buffer.writeu16(packed, at + 6, math.clamp(math.floor(mob.Z * 64 + 0.5), 0, 65535))
		buffer.writei16(packed, at + 8, math.floor(math.atan2(mob.DZ, mob.DX) * 10000))
		buffer.writeu16(packed, at + 10, math.clamp(math.ceil(mob.Health / mob.MaxHealth * 65535), 0, 65535))
	end
	return packed
end

-- Angle: of the way it faces, atan2(Z, X).
function DeepPlace.UnpackMoves(packed: buffer): { Move }
	local moves: { Move } = {}
	for at = 0, buffer.len(packed) - EACH, EACH do
		table.insert(moves, {
			Id = buffer.readu16(packed, at),
			Kind = KINDS[buffer.readu8(packed, at + 2)] or KINDS[1],
			State = STATES[buffer.readu8(packed, at + 3)] or STATES[1],
			X = buffer.readu16(packed, at + 4) / 64,
			Z = buffer.readu16(packed, at + 6) / 64,
			Angle = buffer.readi16(packed, at + 8) / 10000,
			Health = buffer.readu16(packed, at + 10) / 65535,
		})
	end
	return moves
end

-- The people of a party, as often: 12 bytes each ---------------------------------------------------------------------

export type Step = {
	Owner: number, -- which party of this level, counted from 1
	Id: number,
	Kind: string,
	Figure: number,
	State: string,
	X: number,
	Z: number,
	Angle: number,
	Health: number,
	Swing: number,
}
local DOES = { "Follow", "Fight", "Dig" }

function DeepPlace.PackCrew(parties: { { DeepCrew.Mate } }): buffer
	local count = 0
	for _, mates in parties do
		count += #mates
	end
	local packed = buffer.create(count * EACH)
	local at = 0
	for owner, mates in parties do
		for _, mate in mates do
			buffer.writeu8(packed, at, owner)
			buffer.writeu8(packed, at + 1, -mate.Id)
			buffer.writeu8(packed, at + 2, (table.find(PartyConfig.Order, mate.Kind) or 1) * 16 + mate.Figure)
			buffer.writeu8(packed, at + 3, (table.find(DOES, mate.State) or 1) * 16 + mate.Swing % 16)
			buffer.writeu16(packed, at + 4, math.clamp(math.floor(mate.X * 64 + 0.5), 0, 65535))
			buffer.writeu16(packed, at + 6, math.clamp(math.floor(mate.Z * 64 + 0.5), 0, 65535))
			buffer.writei16(packed, at + 8, math.floor(math.atan2(mate.DZ, mate.DX) * 10000))
			buffer.writeu16(packed, at + 10, math.clamp(math.ceil(mate.Health / mate.MaxHealth * 65535), 0, 65535))
			at += EACH
		end
	end
	return packed
end

function DeepPlace.UnpackCrew(packed: buffer): { Step }
	local steps: { Step } = {}
	for at = 0, buffer.len(packed) - EACH, EACH do
		local look, does = buffer.readu8(packed, at + 2), buffer.readu8(packed, at + 3)
		table.insert(steps, {
			Owner = buffer.readu8(packed, at),
			Id = buffer.readu8(packed, at + 1),
			Kind = PartyConfig.Order[look // 16] or PartyConfig.Order[1],
			Figure = look % 16,
			State = DOES[does // 16] or DOES[1],
			X = buffer.readu16(packed, at + 4) / 64,
			Z = buffer.readu16(packed, at + 6) / 64,
			Angle = buffer.readi16(packed, at + 8) / 10000,
			Health = buffer.readu16(packed, at + 10) / 65535,
			Swing = does % 16,
		})
	end
	return steps
end

return table.freeze(DeepPlace)
