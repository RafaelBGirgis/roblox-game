--!strict
-- The arithmetic of a fight. Pure Luau like TownSim: no services, no Instances, no clock, no randomness but the
-- `roll` it is given, so the `luau` CLI can play thousands of fights. BattleService does the rest.
--
-- Directions are in the frame of the giant who is hit: X to their right, Y up, Z behind them.
local BattleConfig = require(script.Parent.Parent.Config.BattleConfig)
local CityConfig = require(script.Parent.Parent.Config.CityConfig)
local Grid = require(script.Parent.Parent.Grid)
local GridConfig = require(script.Parent.Parent.Config.GridConfig)
local KingdomTypes = require(script.Parent.Parent.KingdomTypes)
local Mass = require(script.Parent.Parent.Mass)
local PowerConfig = require(script.Parent.Parent.Config.PowerConfig)
local TownConfig = require(script.Parent.Parent.Config.TownConfig)
local Types = require(script.Parent.Parent.Types)

type KingdomState = KingdomTypes.KingdomState
type Building = KingdomTypes.Building
type GridId = KingdomTypes.GridId
type Fighter = Types.Fighter

export type Shot = {
	Building: Building?, -- nil: pebbles from the hand
	Look: string,
	Damage: number,
	Speed: number,
	Arc: number,
	Splash: number, -- studs around the bang; 0 = direct hits only
	Slow: number, -- seconds
	Push: number,
}

export type Loadout = {
	Courage: number, -- the most this town can have now
	Shots: { Shot }, -- one volley, damage already shared out
	Shields: { [GridId]: number }, -- share of a hit that gets through
	Shove: number, -- the rest multiply; 1 = nothing special
	Stomp: number,
	Dash: number,
	DashWait: number,
	VolleyWait: number,
	Mend: number, -- building health per second
	Down: number, -- of the usual time out after losing all courage
	Steady: number, -- a push is this many times weaker
}

export type Hit = {
	Amount: number, -- courage lost
	BuildingId: number?, -- the building that took it
	Broken: boolean, -- and broke
	Down: boolean, -- out of courage
}

export type Path = { Rise: number, Gravity: number, Time: number }

local BattleSim = {}

local RULES = BattleConfig.Rules
local BASE_SCALE = RULES.Size.From -- the smallest body in a fight

-- A thing to make a town pretty: no weapon, no target, and nobody counts it.
local function isDecor(building: Building): boolean
	return CityConfig[building.Kind].Decor == true
end

function BattleSim.IsWorking(building: Building): boolean
	return building.Progress >= 1 and building.Health >= TownConfig.BrokenBelow
end

local function lerp(from: number, to: number, share: number): number
	return from + (to - from) * share
end

-- Several buildings with the same effect: the strongest counts fully, each further one less.
local function stack(amounts: { number }): number
	table.sort(amounts, function(a: number, b: number)
		return a > b
	end)
	local total, share = 0, 1
	for _, amount in amounts do
		total += amount * share
		share *= RULES.StackShare
	end
	return total
end

-- How much more than a new golem's, from the level of one power.
local function powerOf(state: KingdomState, id: string): number
	local power = PowerConfig[id]
	return 1 + (state.Power[id] or 0) * power.PerLevel * power.InBattle
end

local function peopleOf(state: KingdomState): number
	local count = 0
	for _, amount in state.People do
		count += amount
	end
	return math.floor(count + 1e-6)
end

-- Whether a building stands in this part of the body: on the grid itself, or on a storey over it (STOREYS.md).
local function standsIn(building: Building, grid: GridId): boolean
	return building.Grid == grid or GridConfig.Grids[building.Grid].Over == grid
end

-- Share of a hit that gets through the shields of a grid.
local function throughShields(state: KingdomState, grid: GridId): number
	local through = 1
	for _, building in state.Buildings do
		local weapon = BattleConfig.Weapons[building.Kind]
		if standsIn(building, grid) and weapon and weapon.Role == "Shield" and BattleSim.IsWorking(building) then
			through *= 1 - weapon.Amount * building.Health
		end
	end
	return math.max(RULES.ShieldFloor, through)
end

-- Decorations are no weapons and don't count.
function BattleSim.FinishedCount(state: KingdomState): number
	local count = 0
	for _, building in state.Buildings do
		if building.Progress >= 1 and not isDecor(building) then
			count += 1
		end
	end
	return count
end

function BattleSim.CanEnter(state: KingdomState): (boolean, string?)
	if BattleSim.FinishedCount(state) < RULES.MinBuildings then
		return false, `Finish {RULES.MinBuildings} buildings first. They are your weapons!`
	end
	return true, nil
end

-- What the town can do in a fight right now. Broken and unfinished buildings give nothing.
function BattleSim.Loadout(state: KingdomState): Loadout
	local amounts: { [string]: { number } } = { Heart = {}, Shove = {}, Stomp = {}, Dash = {}, Reload = {}, Mend = {} }
	local shields: { [GridId]: number } = {}
	local shots: { Shot } = {}
	for id in GridConfig.Grids do
		shields[id] = throughShields(state, id)
	end
	for _, building in state.Buildings do
		local weapon = BattleConfig.Weapons[building.Kind]
		if weapon == nil or not BattleSim.IsWorking(building) then
			continue
		end
		local amount = weapon.Amount * building.Health
		if building.Kind == "House" then
			amount *= 1 + RULES.HouseLevelCourage * (building.Level - 1)
		end
		if weapon.Role == "Shot" then
			local shot = weapon.Shot
			if shot then
				table.insert(shots, {
					Building = building,
					Look = shot.Look,
					Damage = amount,
					Speed = shot.Speed,
					Arc = shot.Arc,
					Splash = shot.Splash,
					Slow = shot.Slow or 0,
					Push = shot.Push or 0,
				})
			end
		elseif weapon.Role ~= "Shield" then
			table.insert(amounts[weapon.Role], amount)
		end
	end

	if #shots == 0 then
		local pebbles = RULES.Volley.BaseShot
		shots[1] = {
			Look = "Pebble",
			Damage = pebbles.Damage,
			Speed = pebbles.Speed,
			Arc = 0.2,
			Splash = 0,
			Slow = 0,
			Push = 0,
		}
	end
	table.sort(shots, function(a: Shot, b: Shot)
		if a.Damage ~= b.Damage then
			return a.Damage > b.Damage
		end
		return (if a.Building then a.Building.Id else 0) < (if b.Building then b.Building.Id else 0)
	end)
	while #shots > RULES.Volley.MostShots do
		table.remove(shots)
	end
	local fists = powerOf(state, "Fists")
	local crowd = math.min(1, (RULES.Volley.FullShots / #shots) ^ RULES.Volley.CrowdPower)
	for _, shot in shots do
		shot.Damage *= crowd * fists
		shot.Push *= crowd
	end

	local core = powerOf(state, "Core")
	local wind = stack(amounts.Shove)
	local people = peopleOf(state)
	local courage = RULES.BaseCourage
		+ RULES.PeopleCourage * people / (people + RULES.PeopleHalf)
		+ stack(amounts.Heart)
	return {
		Courage = math.min(RULES.MaxCourage, courage) * powerOf(state, "Skin") * Mass.Factor(state.Mass, "Courage"),
		Shots = shots,
		Shields = shields,
		Shove = (1 + wind) * fists * Mass.Factor(state.Mass, "Hit"),
		Stomp = (1 + stack(amounts.Stomp)) * fists,
		Dash = (1 + wind * RULES.WindmillDash) * Mass.Factor(state.Mass, "Dash"),
		DashWait = math.max(0.3, 1 - stack(amounts.Dash)),
		VolleyWait = math.max(0.5, 1 - stack(amounts.Reload)),
		Mend = stack(amounts.Mend) * core,
		Down = 1 / core,
		Steady = Mass.Factor(state.Mass, "Steady"),
	}
end

-- After buildings broke or were mended: the new loadout, with the fighter's courage inside its new limit.
function BattleSim.Refresh(state: KingdomState, fighter: Fighter): Loadout
	local loadout = BattleSim.Loadout(state)
	fighter.MaxCourage = loadout.Courage
	fighter.Courage = math.min(fighter.Courage, loadout.Courage)
	return loadout
end

-- Everything mended and brave again.
function BattleSim.Restore(state: KingdomState, fighter: Fighter): Loadout
	for _, building in state.Buildings do
		if building.Progress >= 1 then
			building.Health = 1
		end
	end
	local loadout = BattleSim.Refresh(state, fighter)
	fighter.Courage = loadout.Courage
	return loadout
end

-- Mends the most damaged building that still works; when all of those are whole, a broken one.
function BattleSim.Mend(state: KingdomState, amount: number)
	local best: Building? = nil
	for _, building in state.Buildings do
		if building.Progress < 1 or building.Health >= 1 or isDecor(building) then
			continue
		end
		local works = BattleSim.IsWorking(building)
		if
			best == nil
			or (works and not BattleSim.IsWorking(best))
			or (works == BattleSim.IsWorking(best) and building.Health < best.Health)
		then
			best = building
		end
	end
	if best then
		best.Health = math.min(1, best.Health + amount)
	end
end

-- Hits --------------------------------------------------------------------------------------------------------

local function hasTarget(state: KingdomState, grid: GridId): boolean
	if not state.Open[grid] then
		return false
	end
	for _, building in state.Buildings do
		if standsIn(building, grid) and BattleSim.IsWorking(building) and not isDecor(building) then
			return true
		end
	end
	return false
end

-- The part of the golem that faces `from`, the direction the hit comes from. Never land that is still wild, and never
-- a bare head, arm or leg: those are smaller than what is behind them.
function BattleSim.HitGrid(state: KingdomState, from: Vector3): GridId
	local length = math.sqrt(from.X ^ 2 + from.Y ^ 2 + from.Z ^ 2)
	local flat = math.sqrt(from.X ^ 2 + from.Z ^ 2)
	local up = if length > 1e-6 then from.Y / length else 0
	local behind = if flat > 1e-6 then from.Z / flat else 0
	local right = from.X >= 0
	if up >= RULES.HeadFrom then
		if hasTarget(state, "Crown") then
			return "Crown"
		elseif hasTarget(state, "Skull") then
			return "Skull"
		end
	elseif up <= -RULES.LegsFrom then
		local leg: GridId = if right then "RightLeg" else "LeftLeg"
		if hasTarget(state, leg) then
			return leg
		end
	end
	if behind >= RULES.BackFrom then
		if up >= RULES.SkullFrom and hasTarget(state, "Skull") then
			return "Skull"
		elseif state.Open.Back then
			return "Back"
		end
	end
	if -behind >= RULES.FrontFrom and state.Open.Chest then
		return "Chest"
	end
	local arm: GridId = if right then "RightArm" else "LeftArm"
	if math.abs(up) <= RULES.ArmBelow and hasTarget(state, arm) then
		return arm
	end
	return if right and state.Open.RightShoulder then "RightShoulder" else "LeftShoulder"
end

-- Where a hit from `from` lands on the open side of a cave, in the space of Grid.Place: straight ahead is the middle,
-- and the further to one side it comes from, the nearer to that side it lands.
local function caveSpot(grid: GridId, from: Vector3?): (number, number)
	local land = GridConfig.Grids[grid]
	local x, y = land.Center.X, land.Center.Y + land.Rows * GridConfig.Cell / 2
	if from then
		local length = math.sqrt(from.X ^ 2 + from.Y ^ 2 + from.Z ^ 2)
		if length > 1e-6 then
			local edge = math.sqrt(1 - RULES.FrontFrom ^ 2) -- the furthest to the side that still counts as the front
			x += math.clamp(from.X / length / edge, -1, 1) * (land.Columns - 1) / 2 * GridConfig.Cell
			y += math.clamp(from.Y / length / RULES.HeadFrom, -1, 1) * (land.Rows - 1) / 2 * GridConfig.Cell
		end
	end
	return x, y
end

-- The working building of a grid that is nearest to the hit: in a cave to where it lands, on a deck the one that
-- stands furthest towards `from`.
local function buildingFacing(state: KingdomState, grid: GridId, from: Vector3?): Building?
	local cave = GridConfig.Grids[grid].Kind == "Cave"
	local x, y = 0, 0
	if cave then
		x, y = caveSpot(grid, from)
	end
	local best: Building? = nil
	local most = -math.huge
	for _, building in state.Buildings do
		if not standsIn(building, grid) or isDecor(building) or not BattleSim.IsWorking(building) then
			continue
		end
		local at = Grid.Stand(grid, building.Kind, building.Plot, building.Turn)
		local score = -building.Plot * 1e-6
		if cave then
			local middle = at.Y + CityConfig[building.Kind].Fit.H * GridConfig.Cell / 2
			score -= (x - at.X) ^ 2 + (y - middle) ^ 2
		elseif from then
			score += at.X * from.X + at.Y * from.Y + at.Z * from.Z
		end
		if score > most then
			best, most = building, score
		end
	end
	return best
end

-- Takes courage from the fighter and health from a building of theirs. `from` picks the building that faces the hit.
-- The chest's doors keep part of a hit out. Bracing holds them shut: then the giant feels the hit, but not the town inside.
function BattleSim.ApplyHit(
	state: KingdomState,
	fighter: Fighter,
	damage: number,
	grid: GridId,
	bracing: boolean,
	from: Vector3?
): Hit
	if not (damage > 0 and damage < math.huge) or fighter.Courage <= 0 then
		return { Amount = 0, Broken = false, Down = false }
	end
	local left = damage * throughShields(state, grid)
	if bracing then
		left *= RULES.Brace.DamageShare
	end
	local inside = grid == "Chest"
	if inside then
		left *= RULES.DoorShare
	end

	local building = if inside and bracing then nil else buildingFacing(state, grid, from)
	local broken = false
	if building then
		local fragile = math.max(RULES.LeastFragile, CityConfig[building.Kind].Fragile)
		building.Health = math.max(0, building.Health - left * fragile / RULES.BuildingHealth)
		broken = not BattleSim.IsWorking(building)
	end
	local amount = math.min(fighter.Courage, left * (if building then RULES.BodyShare else RULES.BareShare))
	fighter.Courage -= amount
	return {
		Amount = amount,
		BuildingId = if building then building.Id else nil,
		Broken = broken,
		Down = fighter.Courage <= 1e-6,
	}
end

-- Sizes and strengths -----------------------------------------------------------------------------------------

-- How big a body of this scale is on Battle Isle, see BattleConfig.Rules.Size.
function BattleSim.BodySize(scale: number): number
	local tiers = TownConfig.Tiers
	local least, most = tiers[1].Scale, tiers[#tiers].Scale
	return lerp(RULES.Size.From, RULES.Size.To, math.clamp((scale - least) / (most - least), 0, 1))
end

-- The size that counts in a fight: bigger giants reach further, but not as much further as they look.
function BattleSim.FightScale(scale: number): number
	return BASE_SCALE + (scale - BASE_SCALE) * RULES.SizeShare
end

-- How far apart two bodies can be for a shove or stomp of `range` body units to land, in studs.
function BattleSim.Reach(range: number, mine: number, theirs: number): number
	return range * BattleSim.FightScale(mine) + RULES.Shove.Girth * theirs
end

-- Multiplies every hit from a town of `mine` buildings on one of `theirs`.
function BattleSim.Underdog(mine: number, theirs: number): number
	local rule = RULES.Underdog
	return math.clamp(((theirs + rule.Head) / (mine + rule.Head)) ^ rule.Power, rule.Least, rule.Most)
end

function BattleSim.PushFactor(pusherScale: number, pushedScale: number, bracing: boolean): number
	local factor = BattleSim.FightScale(pusherScale) / BattleSim.FightScale(pushedScale)
	return if bracing then factor * RULES.Brace.PushShare else factor
end

function BattleSim.ShoveDamage(loadout: Loadout): number
	return RULES.Shove.Damage * loadout.Shove
end

-- `share`: 0 beside the foot .. 1 at the edge of the stomp.
function BattleSim.StompDamage(loadout: Loadout, share: number): number
	return RULES.Stomp.Damage * loadout.Stomp * lerp(1, RULES.Stomp.EdgeShare, math.clamp(share, 0, 1))
end

function BattleSim.Cooldown(loadout: Loadout, move: Types.BattleMove): number
	if move == "Shove" then
		return RULES.Shove.Cooldown
	elseif move == "Stomp" then
		return RULES.Stomp.Cooldown
	elseif move == "Volley" then
		return RULES.Volley.Cooldown * loadout.VolleyWait
	elseif move == "Dash" then
		return RULES.Dash.Cooldown * loadout.DashWait
	end
	return RULES.Brace.Cooldown
end

-- Shots -------------------------------------------------------------------------------------------------------

-- How a shot gets to a place `flat` studs away and `up` studs higher. At time t it is t * Rise - Gravity * t² / 2
-- above its start; the lob is a quarter of Arc * distance high.
function BattleSim.Path(flat: number, up: number, speed: number, arc: number): Path
	local distance = math.max(flat, 4)
	local time = distance / speed
	local gravity = 2 * arc * distance / time ^ 2
	return { Rise = up / time + gravity * time / 2, Gravity = gravity, Time = time }
end

-- Seconds until a shot has fallen `drop` studs under its start, at most `longest`.
function BattleSim.FlightSeconds(rise: number, gravity: number, drop: number, longest: number): number
	local time = longest
	if gravity > 1e-6 then
		local root = rise ^ 2 + 2 * gravity * drop
		time = if root > 0 then (rise + math.sqrt(root)) / gravity else 0
	elseif rise < -1e-6 then
		time = -drop / rise
	end
	return math.clamp(time, 0, longest)
end

-- How close the way from A to B comes to an upright body (a line at X, Z between two heights), and where on the way
-- (0..1). For the short ways of one server step.
function BattleSim.Closest(
	from: Vector3,
	to: Vector3,
	x: number,
	z: number,
	low: number,
	high: number
): (number, number)
	local dx, dy, dz = to.X - from.X, to.Y - from.Y, to.Z - from.Z
	local flat = dx * dx + dz * dz
	local middle = if flat > 1e-9 then math.clamp(((x - from.X) * dx + (z - from.Z) * dz) / flat, 0, 1) else 0
	local best, bestAt = math.huge, 0
	for _, at in { 0, middle, 1 } do
		local y = from.Y + dy * at
		local gapX, gapZ = from.X + dx * at - x, from.Z + dz * at - z
		local gapY = math.max(0, low - y, y - high)
		local gap = math.sqrt(gapX * gapX + gapY * gapY + gapZ * gapZ)
		if gap < best then
			best, bestAt = gap, at
		end
	end
	return best, bestAt
end

-- Rounds ------------------------------------------------------------------------------------------------------

-- Most points; then most courage taken from others. Nobody wins a round in which nobody did anything.
function BattleSim.Winner(results: { { TownId: number, Points: number, Dealt: number } }): number?
	local best: { TownId: number, Points: number, Dealt: number }? = nil
	for _, result in results do
		if result.Points <= 0 and result.Dealt <= 0 then
			continue
		end
		if
			best == nil
			or result.Points > best.Points
			or (result.Points == best.Points and result.Dealt > best.Dealt)
		then
			best = result
		end
	end
	return if best then best.TownId else nil
end

-- The order of the score list: most points first. `winner` stands on top whatever the points say, because a gemstone
-- wins a round without any.
function BattleSim.Ranking(fighters: { Types.Fighter }, winner: number?): { Types.Fighter }
	local list = table.clone(fighters)
	table.sort(list, function(a: Types.Fighter, b: Types.Fighter)
		if (a.TownId == winner) ~= (b.TownId == winner) then
			return a.TownId == winner
		elseif a.Points ~= b.Points then
			return a.Points > b.Points
		end
		return a.TownId < b.TownId
	end)
	return list
end

-- The hint to brace ------------------------------------------------------------------------------------------

-- A blow that would knock out somebody with this much courage left, or send them flying. `damage` and `push` as the
-- one who is hit would feel them unbraced.
function BattleSim.BigBlow(damage: number, push: number, courage: number): boolean
	return damage * RULES.BareShare >= courage or push >= RULES.BraceHint.FlyPush
end

-- Whether a player who took `braced` blows braced so far, and is `bracing` or not right now, is told to brace.
function BattleSim.WantsBraceHint(braced: number, bracing: boolean): boolean
	return not bracing and braced < RULES.BraceHint.Braces
end

-- `key`: the name of the key or gamepad button that braces; nil where the button on the screen is touched.
function BattleSim.BraceHintText(key: string?): string
	return if key then string.format(RULES.BraceHint.Keys, key) else RULES.BraceHint.Touch
end

-- Stone giants ------------------------------------------------------------------------------------------------

-- Who goes for a player: one stone giant at a time, see Rules.Rivals.PlayerClaim.
export type Claim = { By: number, Until: number, FreeAt: number }

-- Whether this stone giant may go for the player with this claim on them, or go on doing so.
function BattleSim.MayGoFor(claim: Claim?, rival: number, now: number): boolean
	if claim == nil or now >= claim.FreeAt then
		return true
	end
	return claim.By == rival and now < claim.Until
end

-- The claim of a stone giant who goes for a player now. Call it only when MayGoFor says so.
function BattleSim.GoFor(claim: Claim?, rival: number, now: number): Claim
	if claim and claim.By == rival and now < claim.Until then
		return claim
	end
	local rule = RULES.Rivals.PlayerClaim
	return { By = rival, Until = now + rule.Seconds, FreeAt = now + rule.Seconds + rule.Pause }
end

-- The stone giant lets go early: it fell, left, or found somebody else. The pause starts now.
function BattleSim.LetGo(claim: Claim?, rival: number, now: number): Claim?
	if claim and claim.By == rival and now < claim.Until then
		return { By = rival, Until = now, FreeAt = now + RULES.Rivals.PlayerClaim.Pause }
	end
	return claim
end

-- Seconds of glowing eyes before a stone giant of this level (0..1) strikes. Players get time to read and brace
-- before a big blow; between stone giants nothing changes.
function BattleSim.RivalWarning(level: number, big: boolean, atPlayer: boolean): number
	local rule = RULES.Rivals
	local usual = lerp(rule.Warning[1], rule.Warning[2], level)
	return if big and atPlayer then math.max(usual, rule.PlayerWarning) else usual
end

-- Whether stone giants may throw at this player again. `last`: when the last volley at them was announced.
function BattleSim.MayVolleyAtPlayer(last: number?, now: number): boolean
	return last == nil or now - last >= RULES.Rivals.PlayerVolleySeconds
end

-- Share of the damage of a thrown rock or a shove that somebody takes. Those of a stone giant who is not going for a
-- player are meant for another giant; `goesFor`: this giant is the one who goes for this player now.
function BattleSim.RockShare(byRival: boolean, atPlayer: boolean, goesFor: boolean): number
	return if byRival and atPlayer and not goesFor then RULES.Rivals.StrayShare else 1
end

-- Whom a shove hits, of all it reaches: the nearest whose Share (RockShare) is not 0. A player who stands between two
-- fighting giants is no shield for either. Returns the place in the list.
function BattleSim.ShoveHits(reached: { { Distance: number, Share: number } }): number?
	local best: number? = nil
	local nearest = math.huge
	for index, one in reached do
		if one.Share > 0 and one.Distance < nearest then
			best, nearest = index, one.Distance
		end
	end
	return best
end

-- A kind of stone that nobody in the fight has, from `kinds`; when all are taken, the one fewest have. `roll`: 0..1.
function BattleSim.FreeKind(kinds: { string }, taken: { string }, roll: number): string
	local sorted = table.clone(kinds)
	table.sort(sorted)
	local count: { [string]: number } = {}
	for _, kind in taken do
		count[kind] = (count[kind] or 0) + 1
	end
	local least = math.huge
	for _, kind in sorted do
		least = math.min(least, count[kind] or 0)
	end
	local free: { string } = {}
	for _, kind in sorted do
		if (count[kind] or 0) == least then
			table.insert(free, kind)
		end
	end
	return free[math.clamp(math.floor(roll * #free) + 1, 1, #free)]
end

-- What a fighter hears about the spoils: `won` is what they earned and `fitted` what their stores had room for.
function BattleSim.SpoilsText(won: { [string]: number }, fitted: { [string]: number }): string
	local parts: { string } = {}
	local isAll = true
	for _, good in { "Wood", "Ore" } do
		local amount = math.floor((fitted[good] or 0) + 1e-6)
		if amount > 0 then
			table.insert(parts, `{amount} {string.lower(good)}`)
		end
		isAll = isAll and amount >= (won[good] or 0)
	end
	if #parts == 0 then
		return "Your stores are full, so there is no room for the spoils."
	end
	local text = `{table.concat(parts, " and ")} to take home!`
	return if isAll then text else `{text} Your stores have no room for the rest.`
end

-- 0 for the smallest town, 1 for the biggest.
function BattleSim.Level(buildings: number): number
	local rivals = RULES.Rivals
	return math.clamp((buildings - rivals.MinBuildings) / (rivals.MaxBuildings - rivals.MinBuildings), 0, 1)
end

return table.freeze(BattleSim)
