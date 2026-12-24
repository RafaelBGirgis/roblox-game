--!strict
-- The arithmetic of a fight. Pure Luau like TownSim: no services, no Instances, no clock, no randomness but the
-- `roll` it is given, so the `luau` CLI can play thousands of fights. BattleService does the rest.
--
-- Directions are in the frame of the giant who is hit: X to their right, Y up, Z behind them.
local BattleConfig = require(script.Parent.Parent.Config.BattleConfig)
local Cave = require(script.Parent.Parent.Cave)
local CavePlans = require(script.Parent.Parent.Config.CavePlans)
local BuildingConfig = require(script.Parent.Parent.Config.BuildingConfig)
local DistrictConfig = require(script.Parent.Parent.Config.DistrictConfig)
local GolemConfig = require(script.Parent.Parent.Config.GolemConfig)
local TownConfig = require(script.Parent.Parent.Config.TownConfig)
local TownSim = require(script.Parent.TownSim)
local Types = require(script.Parent.Parent.Types)

type TownState = Types.TownState
type Building = Types.Building
type DistrictId = Types.DistrictId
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
	Shields: { [DistrictId]: number }, -- share of a hit that gets through
	Shove: number, -- the rest multiply; 1 = nothing special
	Stomp: number,
	Dash: number,
	DashWait: number,
	VolleyWait: number,
	Mend: number, -- building health per second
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
local BASE_SCALE = TownConfig.Tiers[1].Scale
local HEAD_ABOVE_TORSO = 1.42 -- between the centres of the two body parts, in body units
local DISTRICTS: { DistrictId } = { "LeftShoulder", "Chest", "RightShoulder", "Back", "Head" }

-- A thing to make a cave pretty: no weapon, no target, and nobody counts it.
local function isDecor(building: Building): boolean
	return BuildingConfig[building.Kind].Decor == true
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

-- Share of a hit that gets through the shields of a district.
local function throughShields(state: TownState, district: DistrictId): number
	local through = 1
	for _, building in state.Buildings do
		local weapon = BattleConfig.Weapons[building.Kind]
		if building.District == district and weapon and weapon.Role == "Shield" and BattleSim.IsWorking(building) then
			through *= 1 - weapon.Amount * building.Health
		end
	end
	return math.max(RULES.ShieldFloor, through)
end

-- Decorations are no weapons and don't count.
function BattleSim.FinishedCount(state: TownState): number
	local count = 0
	for _, building in state.Buildings do
		if building.Progress >= 1 and not isDecor(building) then
			count += 1
		end
	end
	return count
end

function BattleSim.CanEnter(state: TownState): (boolean, string?)
	if BattleSim.FinishedCount(state) < RULES.MinBuildings then
		return false, `Finish {RULES.MinBuildings} buildings first. They are your weapons!`
	end
	return true, nil
end

-- What the town can do in a fight right now. Broken and unfinished buildings give nothing.
function BattleSim.Loadout(state: TownState): Loadout
	local amounts: { [string]: { number } } = { Heart = {}, Shove = {}, Stomp = {}, Dash = {}, Reload = {}, Mend = {} }
	local shields: { [DistrictId]: number } = {}
	local shots: { Shot } = {}
	for _, district in DISTRICTS do
		shields[district] = throughShields(state, district)
	end
	for _, building in state.Buildings do
		local weapon = BattleConfig.Weapons[building.Kind]
		if weapon == nil or not BattleSim.IsWorking(building) then
			continue
		end
		local amount = weapon.Amount * building.Health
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
	local crowd = math.min(1, (RULES.Volley.FullShots / #shots) ^ RULES.Volley.CrowdPower)
	for _, shot in shots do
		shot.Damage *= crowd
		shot.Push *= crowd
	end

	local hearts = 0
	for _, amount in amounts.Heart do
		hearts += amount
	end
	local wind = stack(amounts.Shove)
	return {
		Courage = math.min(
			RULES.MaxCourage,
			RULES.BaseCourage + RULES.CouragePerPerson * math.floor(state.Population) + hearts
		),
		Shots = shots,
		Shields = shields,
		Shove = 1 + wind,
		Stomp = 1 + stack(amounts.Stomp),
		Dash = 1 + wind * RULES.WindmillDash,
		DashWait = math.max(0.3, 1 - stack(amounts.Dash)),
		VolleyWait = math.max(0.5, 1 - stack(amounts.Reload)),
		Mend = stack(amounts.Mend),
	}
end

-- After buildings broke or were mended: the new loadout, with the fighter's courage inside its new limit.
function BattleSim.Refresh(state: TownState, fighter: Fighter): Loadout
	local loadout = BattleSim.Loadout(state)
	fighter.MaxCourage = loadout.Courage
	fighter.Courage = math.min(fighter.Courage, loadout.Courage)
	return loadout
end

-- Everything mended and brave again.
function BattleSim.Restore(state: TownState, fighter: Fighter): Loadout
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
function BattleSim.Mend(state: TownState, amount: number)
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

-- The part of town that faces `from`, the direction the hit comes from. Never land that is still wild.
function BattleSim.HitDistrict(state: TownState, from: Vector3): DistrictId
	local length = math.sqrt(from.X ^ 2 + from.Y ^ 2 + from.Z ^ 2)
	local flat = math.sqrt(from.X ^ 2 + from.Z ^ 2)
	if length > 1e-6 and from.Y / length >= RULES.HeadFrom and state.Unlocked.Head then
		return "Head"
	end
	if flat > 1e-6 and from.Z / flat >= RULES.BackFrom and state.Unlocked.Back then
		return "Back"
	end
	if flat > 1e-6 and -from.Z / flat >= RULES.FrontFrom and state.Unlocked.Chest then
		return "Chest"
	end
	return if from.X >= 0 and state.Unlocked.RightShoulder then "RightShoulder" else "LeftShoulder"
end

-- The working building of a cave nearest to where a hit from `from` lands on the chest: straight ahead is the middle of
-- the rock, and the further to one side the hit comes from, the nearer to that side it lands.
local function buildingInCave(state: TownState, district: DistrictId, shape: Cave.Shape, from: Vector3?): Building?
	local x, y = (shape.Columns + 1) / 2, (shape.Rows + 1) / 2
	if from then
		local length = math.sqrt(from.X ^ 2 + from.Y ^ 2 + from.Z ^ 2)
		if length > 1e-6 then
			local edge = math.sqrt(1 - RULES.FrontFrom ^ 2) -- the furthest to the side that still counts as the front
			x += math.clamp(from.X / length / edge, -1, 1) * (shape.Columns - 1) / 2
			y += math.clamp(from.Y / length / RULES.HeadFrom, -1, 1) * (shape.Rows - 1) / 2
		end
	end
	local best: Building? = nil
	local least = math.huge
	for _, building in state.Buildings do
		if building.District == district and BattleSim.IsWorking(building) and not isDecor(building) then
			local left, right, bottom, top = Cave.Footprint(shape, building.Kind, building.Plot)
			local gap = (x - (left + right) / 2) ^ 2 + (y - (bottom + top) / 2) ^ 2 + building.Plot * 1e-6
			if gap < least then
				best, least = building, gap
			end
		end
	end
	return best
end

-- The working building of a district that stands furthest towards `from`.
local function buildingFacing(state: TownState, district: DistrictId, from: Vector3?): Building?
	local shape = Cave.Shape(district)
	if shape then
		return buildingInCave(state, district, shape, from)
	end
	local best: Building? = nil
	local most = -math.huge
	local land = DistrictConfig[district]
	local lift = if land.BodyPart == "Head" then HEAD_ABOVE_TORSO else 0
	for _, building in state.Buildings do
		if building.District ~= district or not BattleSim.IsWorking(building) then
			continue
		end
		local plot = land.Plots[building.Plot]
		local score = -building.Plot * 1e-6
		if from and plot then
			score += (land.Deck.X + plot.X) * from.X
			score += (land.Deck.Y + plot.Y + lift) * from.Y
			score += (land.Deck.Z + plot.Z) * from.Z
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
	state: TownState,
	fighter: Fighter,
	damage: number,
	district: DistrictId,
	bracing: boolean,
	from: Vector3?
): Hit
	if not (damage > 0 and damage < math.huge) or fighter.Courage <= 0 then
		return { Amount = 0, Broken = false, Down = false }
	end
	local left = damage * throughShields(state, district)
	if bracing then
		left *= RULES.Brace.DamageShare
	end
	local inside = DistrictConfig[district].Inside == true
	if inside then
		left *= RULES.DoorShare
	end

	local building = if inside and bracing then nil else buildingFacing(state, district, from)
	local broken = false
	if building then
		local fragile = math.max(RULES.LeastFragile, BuildingConfig[building.Kind].Fragile)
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
	return math.clamp((math.max(1, theirs) / math.max(1, mine)) ^ rule.Power, rule.Least, rule.Most)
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

-- Stone giants ------------------------------------------------------------------------------------------------

-- 0 for the smallest town, 1 for the biggest.
function BattleSim.Level(buildings: number): number
	local rivals = RULES.Rivals
	return math.clamp((buildings - rivals.MinBuildings) / (rivals.MaxBuildings - rivals.MinBuildings), 0, 1)
end

-- A cave made by hand for a town of this many people, sometimes the other way round.
local function pickPlan(people: number, roll: () -> number): (CavePlans.Plan, boolean)
	local most = 0
	for _, plan in CavePlans.Rivals do
		if plan.People <= people then
			most = math.max(most, plan.People)
		end
	end
	local plans: { CavePlans.Plan } = {}
	for _, plan in CavePlans.Rivals do
		if plan.People == most then
			table.insert(plans, plan)
		end
	end
	return plans[math.clamp(1 + math.floor(roll() * #plans), 1, #plans)], roll() < 0.5
end

-- Digs a hand-made cave into a district of a town without a player and puts its decorations in. Returns the rooms: the
-- plot and the height of each. `flip` swaps left and right.
function BattleSim.UsePlan(
	state: TownState,
	district: DistrictId,
	plan: CavePlans.Plan,
	flip: boolean
): { { Plot: number, Height: number } }
	local shape = assert(Cave.Shape(district), `no cave in {district}`)
	local function across(column: number): number
		return if flip then shape.Columns + 1 - column else column
	end
	local picture = plan.Picture
	if flip then
		picture = {}
		for row, line in plan.Picture do
			picture[row] = string.reverse(line)
		end
	end
	local dug = Cave.Read(shape, picture)
	state.Caves[district] = { Dug = dug, Found = dug }
	for _, thing in plan.Things do
		table.insert(state.Buildings, {
			Id = state.NextBuildingId,
			Kind = thing.Kind,
			District = district,
			Plot = Cave.Cell(shape, across(thing.Column), thing.Row),
			Health = 1,
			Progress = 1,
		})
		state.NextBuildingId += 1
	end
	local rooms = {}
	for index, room in plan.Rooms do
		rooms[index] = { Plot = Cave.Cell(shape, across(room.Column), room.Row), Height = room.Height }
	end
	return rooms
end

-- A finished town with about the people a player has at that size. `roll` gives 0..1.
function BattleSim.MakeTown(townId: number, name: string, buildings: number, roll: () -> number): TownState
	local state = TownSim.new(townId, name)
	state.Population = math.max(TownConfig.StartPopulation, math.floor(buildings * 3))
	state.MostPeople = state.Population
	while state.Tier < #TownConfig.Tiers and state.Population >= TownConfig.Tiers[state.Tier + 1].Population do
		state.Tier += 1
	end
	state.Mood = 0.9

	-- What it may build, in the order it becomes possible
	local kinds: { string } = {}
	for kind, config in BuildingConfig do
		if BattleConfig.Weapons[kind] and config.UnlockPopulation <= state.Population then
			table.insert(kinds, kind)
		end
	end
	table.sort(kinds, function(a, b)
		return BuildingConfig[a].Order < BuildingConfig[b].Order
	end)

	local plots: { { District: DistrictId, Plot: number, Height: number } } = {}
	for _, district in DISTRICTS do
		if DistrictConfig[district].UnlockPopulation <= state.Population then
			state.Unlocked[district] = true
			if Cave.Shape(district) then
				local plan, flip = pickPlan(state.Population, roll)
				for _, room in BattleSim.UsePlan(state, district, plan, flip) do
					table.insert(plots, { District = district, Plot = room.Plot, Height = room.Height })
				end
			else
				for plot in DistrictConfig[district].Plots do
					table.insert(plots, { District = district, Plot = plot, Height = math.huge })
				end
			end
		end
	end

	local stones: { string } = {}
	for kind, config in GolemConfig.Kinds do
		if config.UnlockPopulation <= state.Population then
			table.insert(stones, kind)
		end
	end
	table.sort(stones)
	state.Golem = stones[math.clamp(1 + math.floor(roll() * #stones), 1, #stones)]

	-- Where a kind can go. `inside`: only in a cave, unless there is no room in one.
	local function spotsFor(kind: string, inside: boolean?): { number }
		local fit = BuildingConfig[kind].Fit
		local spots: { number }, caves: { number } = {}, {}
		for index, place in plots do
			if TownSim.CanStand(kind, place.District) and (if fit then fit.H else 3) <= place.Height then
				table.insert(spots, index)
				if DistrictConfig[place.District].Cave then
					table.insert(caves, index)
				end
			end
		end
		return if inside and #caves > 0 then caves else spots
	end

	local used: { [string]: number } = {}
	for index = 1, math.min(buildings, #plots) do
		-- Every third is a home; the rest is anything, but not a third of the same and only one of each wonder
		local kind = if roll() < 0.5
				and state.Population >= BuildingConfig.Cottage.UnlockPopulation
				and #spotsFor("Cottage") > 0
			then "Cottage"
			else "Hut"
		if index % 3 ~= 1 then
			local allowed: { string } = {}
			for _, option in kinds do
				local limit = if BuildingConfig[option].Culture then 1 else 2
				if
					option ~= "Hut"
					and option ~= "Cottage"
					and (used[option] or 0) < limit
					and #spotsFor(option) > 0
				then
					table.insert(allowed, option)
				end
			end
			if #allowed > 0 then
				kind = allowed[math.clamp(1 + math.floor(roll() * #allowed), 1, #allowed)]
			end
		end
		used[kind] = (used[kind] or 0) + 1
		local spots = spotsFor(kind, index == 1) -- the first home is beside the heart
		local place = table.remove(plots, spots[math.clamp(1 + math.floor(roll() * #spots), 1, #spots)]) :: any
		table.insert(state.Buildings, {
			Id = state.NextBuildingId,
			Kind = kind,
			District = place.District,
			Plot = place.Plot,
			Health = 1,
			Progress = 1,
		})
		state.NextBuildingId += 1
		state.Housing += BuildingConfig[kind].Housing or 0
	end
	return state
end

return table.freeze(BattleSim)
