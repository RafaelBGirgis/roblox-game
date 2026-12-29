--!strict
-- The Deep: takes a hero and their party down and brings them home, runs a level while somebody is on it, and tells clients what
-- happens. The rules are in Shared/Sim/DeepSim; clients only send where they want to go and which way they strike.
--
-- A level belongs to everybody who is on it. The camp needs no simulation. Whoever loses the body down here is the golem
-- again, and the party goes home.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage.Shared
local DeepConfig = require(Shared.Config.DeepConfig)
local DeepMap = require(Shared.Sim.DeepMap)
local DeepPlace = require(Shared.DeepPlace)
local DeepSim = require(Shared.Sim.DeepSim)
local Endless = require(Shared.Sim.Endless)
local EndlessConfig = require(Shared.Config.Deep.Endless)
local Remotes = require(Shared.Remotes)
local Validate = require(Shared.Util.Validate)
local Meshes = require(Shared.Meshes)
local KingdomTypes = require(Shared.KingdomTypes)
local PartyConfig = require(Shared.Config.PartyConfig)

local DeepDoor = require(script.Parent.Parent.World.DeepDoor)

local RULES = DeepConfig.Rules
local CAMP = DeepConfig.Camp
local UP = Vector3.yAxis
local LAST = #DeepConfig.Levels -- below it are the floors of the endless depths
local LEARN_SECONDS = 3 -- between two looks at what a hero has learned

type Goods = { [string]: number }
type Stash = { Level: number, X: number, Z: number, Until: number, Goods: Goods }
type Session = {
	Player: Player,
	Miner: DeepSim.Miner,
	Level: number,
	Host: Model?,
	SettledAt: number,
	SeenAt: number, -- when the place was last read
	RockFor: number,
	GoodX: number, -- the last place that was no rock
	GoodZ: number,
	Stash: Stash?,
	UpAt: number?, -- knocked out until then
	BankAt: number,
	StateAt: number,
	NewMap: boolean, -- the client has not got the map yet
	Counted: { Mined: number, Beaten: number },
	Party: DeepSim.Party,
	PartyId: number, -- of the town's expedition
	HeroShare: number, -- of the way to the hero's next level
	LearnAt: number,
}

local DeepService = { Priority = 65 }

local services: { [string]: any } = {}
local sessions: { [Player]: Session } = {}
local levels: { [number]: DeepSim.Level } = {}
local emptySince: { [number]: number } = {}
local carried: { [Player]: Goods } = {} -- what did not fit into the stores waits in the bag for the next visit
local movesAt = 0
local ground: Instance -- holds a part to stand on for every level
local laid: { [number]: Part } = {}
local closeAt: { [number]: number } = {} -- when somebody was last close to a floor of the endless depths
local bringing: { [Player]: boolean } = {} -- on their way down

local function try(what: string, action: () -> ())
	local ok, problem = pcall(action)
	if not ok then
		warn(`[DeepService] {what}: {problem}`)
	end
end

local function notify(player: Player, text: string, kind: "Info" | "Good" | "Bad")
	Remotes.FireClient("Notify", player, text, kind)
end

local function tell(session: Session, event: DeepSim.Event)
	Remotes.FireClient("DeepEvents", session.Player, { event })
end

-- Bodies -----------------------------------------------------------------------------------------------------------

-- The hero's body, while there is one and it lives
local function heroOf(player: Player): Model?
	local host = if services.BodyService:IsHero(player) then player.Character else nil
	if host == nil then
		return nil
	end
	local humanoid = host:FindFirstChildOfClass("Humanoid")
	return if humanoid and humanoid.Health <= 0 then nil else host
end

-- Looks where there is room ahead.
local function lookFrom(map: DeepMap.Map, x: number, z: number): (number, number)
	local bestX, bestZ, most = 0, 1, -1
	for turn = 0, 15 do
		local angle = turn / 16 * math.pi * 2
		local dx, dz = math.cos(angle), math.sin(angle)
		local far = 0
		while far < 240 and DeepMap.IsOpen(map, x + dx * far, z + dz * far) do
			far += RULES.Cell / 2
		end
		if far > most then
			bestX, bestZ, most = dx, dz, far
		end
	end
	return bestX, bestZ
end

local function put(session: Session, x: number, z: number, dx: number, dz: number)
	local now = os.clock()
	local miner = session.Miner
	miner.X, miner.Z = x, z
	session.GoodX, session.GoodZ = x, z
	session.RockFor = 0
	session.SettledAt = now + RULES.SettleSeconds
	session.SeenAt = now
	local at = DeepPlace.ToWorld(session.Level, x, z)
	services.BodyService:Teleport(session.Player, CFrame.lookAt(at, at + Vector3.new(dx, 0, dz)), true)
end

local function setBody(session: Session)
	local player = session.Player
	services.BodyService:SetFighting(player, true, true) -- no sitting, no quakes, doors shut
	services.BodyService:SetSpeedShare(player, if session.Miner.Down then 0 else 1)
end

-- Where the golem really is. What can't be is put back.
local function read(session: Session, level: DeepSim.Level?, now: number)
	local host = session.Host
	local torso = if host then host:FindFirstChild("UpperTorso") else nil
	if torso == nil or not torso:IsA("BasePart") or now < session.SettledAt then
		return
	end
	local seconds = math.max(now - session.SeenAt, 1 / 60)
	session.SeenAt = now
	local miner = session.Miner
	local position = torso.Position
	local x, z = DeepPlace.ToLocal(session.Level, position)
	local height = position.Y - DeepPlace.Center(session.Level).Y
	local far = math.sqrt((x - miner.X) ^ 2 + (z - miner.Z) ^ 2)
	-- Written so that NaN is caught too
	if not (height > -10 and height < 90 and far <= RULES.FastestStep * seconds + 12) then
		put(session, session.GoodX, session.GoodZ, 0, -1)
		return
	end
	local open: boolean
	if level then
		local slack = RULES.RockSlack
		local map = level.Map
		open = DeepMap.IsOpen(map, x, z)
			or DeepMap.IsOpen(map, x + slack, z)
			or DeepMap.IsOpen(map, x - slack, z)
			or DeepMap.IsOpen(map, x, z + slack)
			or DeepMap.IsOpen(map, x, z - slack)
	else
		open = math.sqrt(x * x + z * z) < (RULES.CampRadius + 2) * RULES.Cell
	end
	if open then
		miner.X, miner.Z = x, z
		session.GoodX, session.GoodZ = x, z
		session.RockFor = 0
	else
		-- The rules go on with the last good place
		session.RockFor += seconds
		if session.RockFor > RULES.RockSeconds then
			put(session, session.GoodX, session.GoodZ, 0, -1)
		end
	end
end

-- Ground -----------------------------------------------------------------------------------------------------------

local function stayClose(number: number, now: number)
	if number > LAST then
		closeAt[number] = now
	end
end

-- What one stands on. The levels have it from the start, a floor of the endless depths once somebody is near.
local function layGround(number: number)
	stayClose(number, os.clock())
	if laid[number] then
		return
	end
	local look = DeepConfig.Levels[number]
	local width = if look then RULES.Size * RULES.Cell else (RULES.CampRadius * 2 + 6) * RULES.Cell
	local floor = Instance.new("Part")
	floor.Name = `Floor{number}`
	floor.Anchored = true
	floor.Size = Vector3.new(width, 8, width)
	floor.CFrame = CFrame.new(DeepPlace.Center(number) - UP * 4)
	floor.Color = if look then look.Floor else CAMP.Floor
	floor.Material = if look and look.Ground then look.Ground else Enum.Material.Slate
	floor.TopSurface = Enum.SurfaceType.Smooth
	floor.CastShadow = false
	floor.Transparency = 1 -- they would hang in the sky over the island; DeepWorld shows the one a player stands on
	floor.Parent = ground
	laid[number] = floor
end

-- Levels -----------------------------------------------------------------------------------------------------------

local function levelOf(number: number): DeepSim.Level
	local level = levels[number]
	if level == nil then
		local day = math.floor(os.time() / RULES.DaySeconds)
		level = DeepSim.NewLevel(number, day, os.time() % 1000003 + number)
		levels[number] = level
		layGround(number)
	end
	emptySince[number] = nil
	return level
end

local function closeEmpty(now: number)
	-- Whoever is on a floor or right above it is close, and so is whoever may start on it from the camp
	for _, session in sessions do
		local start = if session.Level == 0 then Endless.Start(services.TownService:GetDepth(session.Player)) else nil
		if start then
			stayClose(start, now)
		end
		stayClose(session.Level, now)
		stayClose(session.Level + 1, now)
	end
	for number, at in closeAt do
		if levels[number] == nil and now - at > EndlessConfig.GroundSeconds then
			if laid[number] then
				laid[number]:Destroy()
			end
			laid[number], closeAt[number] = nil, nil
		end
	end
	for number, level in levels do
		if next(level.Miners) then
			emptySince[number] = nil
		elseif emptySince[number] == nil then
			emptySince[number] = now
		elseif now - emptySince[number] > (if number > LAST then EndlessConfig.KeepSeconds else RULES.KeepSeconds) then
			levels[number] = nil
			emptySince[number] = nil
		end
	end
end

local function count(session: Session)
	local miner, counted = session.Miner, session.Counted
	local mined, beaten = miner.Mined - counted.Mined, miner.Beaten - counted.Beaten
	if mined > 0 or beaten > 0 then
		counted.Mined, counted.Beaten = miner.Mined, miner.Beaten
		try("counting", function()
			services.TownService:CountDeep(session.Player, { Mined = mined, MobsBeaten = beaten })
		end)
	end
end

local function bank(session: Session, now: number)
	local miner = session.Miner
	if now < session.BankAt or next(miner.Bag) == nil then
		return
	end
	session.BankAt = now + RULES.BankSeconds
	session.StateAt = 0
	local town = services.TownService
	local ok, fitted = pcall(town.Deposit, town, session.Player, table.clone(miner.Bag), true)
	if not ok then
		warn(`[DeepService] banking for {session.Player.Name}: {fitted}`)
		return
	end
	local banked: Goods = {}
	for good, amount in fitted do
		local have = miner.Bag[good] or 0
		-- What fitted is the difference of two stocks, so 7 can come back as 6.999999999999886
		local out = math.min(have, math.round(amount * 1000) / 1000)
		if out > 0 then
			-- A crumb of rounding is not goods: it would keep the bag from ever being empty
			miner.Bag[good] = if have - out > 0.001 then have - out else nil
			banked[good] = out
		end
	end
	if next(banked) then
		tell(session, { Kind = "Banked", Goods = banked })
	end
	if next(miner.Bag) then
		-- The same news again and again would only be noise
		session.BankAt = now + RULES.BankSeconds * 5
		tell(session, { Kind = "StoresFull", Goods = table.clone(miner.Bag) })
	end
	count(session)
end

-- Asks for the sculptures of a place and of the levels one can go to from there, and lays their ground.
local function makeReady(player: Player, number: number)
	Meshes.Want("CityHero")
	Meshes.Want("CityPeople")
	for _, set in DeepConfig.Sets.Always do
		Meshes.Want(set)
	end
	local town = services.TownService
	local near = if number == 0
		then { 1, town:GetDeepest(player), Endless.Start(town:GetDepth(player)) or 1 }
		else { number, number + 1 }
	for _, level in near do
		for _, set in DeepConfig.SetsOf(level) do
			Meshes.Want(set)
		end
		if DeepConfig.Levels[level] then
			layGround(level)
		end
	end
end

-- Somebody stands on a floor of the endless depths: that may be a record, and there may be a landmark behind them.
local function reach(session: Session, number: number)
	local player, town = session.Player, services.TownService
	local before = town:GetDepth(player)
	if number <= before then
		return
	end
	town:CountDeep(player, { Depth = number })
	tell(session, { Kind = "Record", Amount = number })
	if Endless.Marks(number) > Endless.Marks(before) then
		session.Party.Gift = town:GetGift(player, session.Party.Hero)
		tell(session, { Kind = "Landmark", Amount = Endless.Marks(number) })
		for _, other in Players:GetPlayers() do
			if other ~= player then
				notify(other, `{player.DisplayName} has reached floor {number} of the endless depths!`, "Info")
			end
		end
	end
end

-- To the camp (0) or a level, whatever was before.
local function go(session: Session, number: number)
	makeReady(session.Player, number)
	local miner = session.Miner
	local before = levels[session.Level]
	if before then
		DeepSim.Leave(before, miner.Id)
	end
	session.Level = number
	session.NewMap = true
	session.StateAt = 0
	if number == 0 then
		miner.Safe = true
		miner.Out = 0
		put(session, CAMP.Start.X, CAMP.Start.Z, 0, -1)
		session.BankAt = 0
	else
		local level = levelOf(number)
		local entry = DeepSim.EntrySpot(level)
		DeepSim.Enter(level, miner, entry)
		put(session, entry.X, entry.Z, lookFrom(level.Map, entry.X, entry.Z))
		services.TownService:CountDeep(session.Player, { Deepest = math.min(number, LAST) })
		if number > LAST then
			reach(session, number)
		end
	end
end

local function drop(session: Session)
	local miner = session.Miner
	local goods = DeepSim.Spill(miner, RULES.StashShare)
	if next(goods) and session.Level > 0 then
		session.Stash = {
			Level = session.Level,
			X = session.GoodX,
			Z = session.GoodZ,
			Until = os.clock() + RULES.StashSeconds,
			Goods = goods,
		}
	end
end

-- Coming and going -----------------------------------------------------------------------------------------------------

-- Everybody sees how far a hero has come: client/Deep/DeepLegend draws it.
local function showRank(session: Session)
	-- Only a look: nobody stays at home for it
	try("the glow", function()
		local host = heroOf(session.Player)
		if host then
			host:SetAttribute("HeroKind", session.Party.Hero)
			host:SetAttribute("HeroRank", services.TownService:GetHeroRank(session.Player, session.Party.Hero))
		end
	end)
end

-- A hero of this town leads people down, straight to a level. Says why not, if it can't be.
local function lead(player: Player, number: number, hero: string, crew: KingdomTypes.Crew)
	if sessions[player] or bringing[player] then
		return
	end
	local golem, town = services.BodyService:GetHost(player), services.TownService
	local humanoid = if golem then golem:FindFirstChildOfClass("Humanoid") else nil
	if golem == nil or (humanoid and humanoid.Health <= 0) or town:GetState(player.UserId) == nil then
		notify(player, "Your golem is not ready yet.", "Bad")
		return
	elseif services.BattleService and services.BattleService:IsFighting(player.UserId) then
		notify(player, "Finish your fight first.", "Bad")
		return
	elseif services.ModeService and services.ModeService:IsIn(player) then
		notify(player, "Leave the war first.", "Bad")
		return
	elseif services.BoardingService and services.BoardingService:Boarders(player.UserId) > 0 then
		notify(player, "Soldiers are on your golem. See to them first.", "Bad")
		return
	end
	if services.InsideService then
		services.InsideService:Leave(player)
	end
	local id, reason = town:LeadParty(player, number, hero, crew)
	if id == nil then
		notify(player, reason or "They can't go now.", "Bad")
		return
	end
	bringing[player] = true
	local level = levelOf(number)
	local entry = level.Map.Entry
	local at = DeepPlace.ToWorld(number, entry.X, entry.Z)
	local ok, done, why = pcall(function(): (boolean, string?)
		return services.BodyService:BecomeHero(
			player,
			CFrame.new(at),
			{ Kind = hero, Size = PartyConfig.Size, Speed = PartyConfig.HeroSpeed }
		)
	end)
	bringing[player] = nil
	if not ok or not done then
		town:ReturnParty(player, id, {})
		if ok then
			notify(player, why or "Your golem is not ready yet.", "Bad")
		else
			warn(`[DeepService] {player.Name} setting out: {done}`)
			try("back to the golem", function()
				services.BodyService:BecomeGolem(player)
			end)
		end
		return
	end
	local heroLevel, share = town:TeachHero(player, hero, 0)
	local party: DeepSim.Party = { Hero = hero, Level = heroLevel, Crew = crew, Gift = town:GetGift(player, hero) }
	local miner = DeepSim.NewMiner(player.UserId, town:GetPower(player), town:GetFinds(player), party)
	miner.Bag = carried[player] or {}
	carried[player] = nil
	local session: Session = {
		Player = player,
		Miner = miner,
		Level = 0,
		Host = heroOf(player),
		SettledAt = 0,
		SeenAt = 0,
		RockFor = 0,
		GoodX = 0,
		GoodZ = 0,
		Stash = nil,
		UpAt = nil,
		BankAt = 0,
		StateAt = 0,
		NewMap = true,
		Counted = { Mined = 0, Beaten = 0 },
		Party = party,
		PartyId = id,
		HeroShare = share,
		LearnAt = 0,
	}
	sessions[player] = session
	setBody(session)
	showRank(session)
	go(session, number)
end

-- For TownService, which has looked at what the client sent.
function DeepService:Lead(player: Player, number: number, hero: string, crew: KingdomTypes.Crew)
	try(`{player.Name} leading a party`, function()
		lead(player, number, hero, crew)
	end)
end

-- What the hero has learned since the last time goes to the town.
local function learn(session: Session)
	local miner, party = session.Miner, session.Party
	local learned = miner.Learned
	if learned <= 0 then
		return
	end
	miner.Learned = 0
	local level, share = services.TownService:TeachHero(session.Player, party.Hero, learned)
	session.HeroShare = share
	if level > party.Level then
		party.Level = level
		showRank(session)
		tell(session, { Kind = "LevelUp", Id = miner.Id, Name = party.Hero, Amount = level, X = miner.X, Z = miner.Z })
		session.StateAt = 0
	end
end

-- The party is home and the player is the golem again, where it sat.
local function release(session: Session)
	local player = session.Player
	if sessions[player] ~= session then
		return
	end
	local level = levels[session.Level]
	if level then
		DeepSim.Leave(level, session.Miner.Id)
	end
	count(session)
	try("the party", function()
		learn(session)
		services.TownService:ReturnParty(player, session.PartyId, session.Miner.Hurt)
	end)
	sessions[player] = nil
	if player.Parent ~= Players then
		return
	end
	if next(session.Miner.Bag) then
		carried[player] = session.Miner.Bag
	end
	try("body", function()
		services.BodyService:SetFighting(player, false)
	end)
	try("the glow", function()
		if player.Character then
			player.Character:SetAttribute("HeroRank", nil)
		end
	end)
	try("the golem", function()
		services.BodyService:BecomeGolem(player)
	end)
	Remotes.FireClient("DeepState", player, {})
end

-- Whoever has been further down before may always go there again; but every floor of the endless depths has its goal.
local function mayGoDown(player: Player, number: number): boolean
	local town = services.TownService
	if number > LAST then
		local level = levels[number]
		return level ~= nil and DeepSim.IsGoalDone(level)
	end
	return town:GetDeepest(player) > number or DeepSim.IsGateOpen(number, town:GetFinds(player), town:GetPower(player))
end

local function near(session: Session, spot: { X: number, Z: number }): boolean
	local miner = session.Miner
	return (miner.X - spot.X) ^ 2 + (miner.Z - spot.Z) ^ 2 <= (RULES.UseRadius * 1.3) ^ 2
end

local function onEnter(player: Player, number: unknown)
	if not Validate.Integer(number, 0, EndlessConfig.Most) then
		return
	end
	local goal = number :: number
	local session = sessions[player]
	if session == nil or session.Miner.Down or goal == session.Level or os.clock() < session.SettledAt then
		return
	end
	if session.Level == 0 then
		if not near(session, CAMP.Lift) then
			return
		elseif goal > LAST then
			if not Endless.MayStart(services.TownService:GetDepth(player), goal) then
				return
			end
		elseif goal > services.TownService:GetDeepest(player) then
			notify(player, `Find the shaft on level {goal - 1} first.`, "Bad")
			return
		end
	else
		-- From a level a lift goes up to the camp, and the shaft one further down
		local level = levels[session.Level]
		local lift = if level then DeepSim.LiftAt(level.Map, session.Miner.X, session.Miner.Z) else nil
		if lift == nil or (goal ~= 0 and not (lift == "Shaft" and goal == session.Level + 1)) then
			return
		elseif goal ~= 0 and not mayGoDown(player, session.Level) then
			notify(player, "This shaft is still barred.", "Bad")
			return
		end
		session.BankAt = 0
		bank(session, os.clock())
	end
	go(session, goal)
end

local function onLeave(player: Player)
	local session = sessions[player]
	if session == nil or session.Miner.Down then
		return
	end
	if session.Level > 0 and not session.Miner.Safe then
		DeepSim.Spill(session.Miner, RULES.StashShare)
	end
	session.BankAt = 0
	try("banking", function()
		bank(session, os.clock())
	end)
	release(session)
end

-- A level unit vector, or nil. Written so that NaN fails too.
local function levelUnit(value: unknown): Vector3?
	if typeof(value) ~= "Vector3" then
		return nil
	end
	local flat = Vector3.new((value :: Vector3).X, 0, (value :: Vector3).Z)
	return if flat.Magnitude > 0.05 and flat.Magnitude < 2 then flat.Unit else nil
end

local function onHit(player: Player, direction: unknown)
	local session, way = sessions[player], levelUnit(direction)
	local level = if session then levels[session.Level] else nil
	if session and level and way then
		DeepSim.Hit(level, session.Miner.Id, way.X, way.Z)
	end
end

local function onDash(player: Player, direction: unknown)
	local session, way = sessions[player], levelUnit(direction)
	local level = if session then levels[session.Level] else nil
	if session and level and way and DeepSim.Dash(level, session.Miner.Id) then
		services.BodyService:Push(player, way * RULES.Dash.Speed)
	end
end

local function onSkill(player: Player)
	local session = sessions[player]
	local level = if session then levels[session.Level] else nil
	if session and level then
		DeepSim.Skill(level, session.Miner.Id)
	end
end

-- Somebody puts a party together: what they are going to see takes a while to make
local function onLook(player: Player)
	if sessions[player] == nil and services.TownService:GetState(player.UserId) then
		makeReady(player, 0)
	end
end

-- For TownService: the anvil stands in the camp.
local function mayUseAnvil(player: Player): (boolean, string?)
	local session = sessions[player]
	if session == nil or session.Level ~= 0 then
		return false, "The anvil is in the camp of the Deep."
	end
	session.StateAt = 0 -- what is bought now shows at once
	return true, nil
end

-- News ---------------------------------------------------------------------------------------------------------------

local function mapFor(level: DeepSim.Level): (DeepMap.Map, { number }, { number })
	local map = table.clone(level.Map)
	map.Lurkers = {} -- that would spoil it
	local left: { number } = {}
	for index, vein in level.Veins do
		left[index] = vein.Left / DeepConfig.Veins[vein.Kind].Toughness
	end
	local siteLeft: { number } = {}
	for index, site in level.Sites do
		siteLeft[index] = site.Left / (DeepConfig.Levels[level.Number].Sites[site.Kind].Toughness or 1)
	end
	return map, left, siteLeft
end

local function standing(miner: DeepSim.Miner): { [string]: number }
	local up: { [string]: number } = {}
	for _, mate in miner.Mates do
		up[mate.Kind] = (up[mate.Kind] or 0) + 1
	end
	return up
end

local function sendState(session: Session, now: number)
	session.StateAt = now + RULES.StateSeconds
	local miner = session.Miner
	local level = levels[session.Level]
	local map: DeepMap.Map?, left: { number }?, siteLeft: { number }? = nil, nil, nil
	if level and session.NewMap then
		map, left, siteLeft = mapFor(level)
	end
	session.NewMap = false
	local friends: { [string]: number } = {}
	for player, other in sessions do
		friends[tostring(player.UserId)] = other.Level
	end
	local stash = session.Stash
	local service = services.TownService
	local town = service:GetState(session.Player.UserId)
	local state: DeepPlace.State = {
		Level = session.Level,
		Map = map,
		Left = left,
		SiteLeft = siteLeft,
		Health = miner.Health,
		MaxHealth = miner.Stats.Health,
		Bag = miner.Bag,
		BagMost = miner.Stats.Bag,
		Danger = if session.Level > 0 then DeepSim.Danger(miner) else 0,
		Lift = if level then DeepSim.LiftAt(level.Map, miner.X, miner.Z) else nil,
		Down = miner.Down,
		Deepest = service:GetDeepest(session.Player),
		Depth = service:GetDepth(session.Player),
		Goal = if level then level.Goal else nil,
		Power = service:GetPower(session.Player),
		Goods = if town then town.Goods else {},
		Stash = if stash
			then {
				Level = stash.Level,
				X = stash.X,
				Z = stash.Z,
				Seconds = math.max(0, stash.Until - now),
				Count = DeepSim.Count(stash.Goods),
			}
			else nil,
		Finds = service:GetFinds(session.Player),
		Party = {
			Hero = session.Party.Hero,
			Level = session.Party.Level,
			Share = session.HeroShare,
			Skill = if level then math.max(0, miner.SkillAt - level.Clock) else 0,
			Cooldown = DeepSim.SkillWait(session.Party),
			Up = standing(miner),
			Hurt = miner.Hurt,
		},
		Friends = friends,
	}
	Remotes.FireClient("DeepState", session.Player, state)
end

-- Something to keep, once for every golem.
local function keep(session: Session, index: number)
	local number, service = session.Level, services.TownService
	local finds = service:GetFinds(session.Player)
	if number == 0 or number > LAST or DeepSim.HasFind(finds, number, index) then
		return
	end
	local more = DeepSim.WithFind(finds, number, index)
	service:CountDeep(session.Player, { Finds = more })
	session.StateAt = 0
	tell(session, { Kind = "Found", Level = number, Amount = index })
	if DeepSim.HasReward(more, number) then
		tell(session, { Kind = "Reward", Level = number })
	end
end

local function react(session: Session, event: DeepSim.Event, now: number)
	local player = session.Player
	if event.Kind == "Hurt" then
		session.StateAt = 0
		local push = Vector3.new(event.DX or 0, 0, event.DZ or 0) * (event.Speed or 0)
		if push.Magnitude > 1 then
			services.BodyService:Push(player, push + UP * 18)
		end
	elseif event.Kind == "Down" then
		session.UpAt = now + RULES.DownSeconds
		session.StateAt = 0
		services.BodyService:SetSpeedShare(player, 0)
	elseif event.Kind == "Find" then
		keep(session, event.Amount or 0)
	elseif event.Kind == "Spoils" then
		local town, party = services.TownService, session.Party
		local day = math.floor(os.time() / RULES.DaySeconds)
		local from = DeepConfig.Levels[session.Level].Area or session.Level
		local id, count = town:FindGear(player, from, event.Name :: any, day, party.Hero)
		if id then
			party.Gift = town:GetGift(player, party.Hero) -- they may have put it on
			showRank(session)
			session.StateAt = 0
			tell(session, { Kind = "Gear", Id = session.Miner.Id, Name = id, Amount = count, X = event.X, Z = event.Z })
		end
	elseif
		event.Kind == "Stolen"
		or event.Kind == "Heal"
		or event.Kind == "Calm"
		or event.Kind == "Loot"
		or event.Kind == "Lit"
		or event.Kind == "Dark"
		or event.Kind == "Skill"
		or event.Kind == "MateDown"
	then
		session.StateAt = 0
	end
end

-- Every step -----------------------------------------------------------------------------------------------------------

local function stepSession(session: Session, dt: number, now: number)
	local player, miner = session.Player, session.Miner
	local before = session.Host
	session.Host = heroOf(player)
	local host = session.Host
	if host == nil or host ~= before then
		-- Reset or lost the body: that is a fall, and the party goes home without its hero
		if session.Level > 0 and not miner.Safe then
			DeepSim.Spill(miner, RULES.StashShare)
		end
		release(session)
		notify(player, "Your people came home without you.", "Info")
		return
	end
	read(session, levels[session.Level], now)

	if now >= session.LearnAt then
		session.LearnAt = now + LEARN_SECONDS
		learn(session)
	end
	DeepSim.SetPower(miner, services.TownService:GetPower(player), services.TownService:GetFinds(player))
	if session.UpAt and now >= session.UpAt then
		session.UpAt = nil
		drop(session)
		miner.Down = false
		miner.Health = miner.Stats.Health
		services.BodyService:SetSpeedShare(player, 1)
		go(session, 0)
	end
	if session.Level == 0 then
		miner.Health = math.min(miner.Stats.Health, miner.Health + miner.Stats.Heal * RULES.LiftHeal * dt)
		for _, mate in miner.Mates do
			local more = mate.MaxHealth * PartyConfig.Heal * miner.Mend * RULES.LiftHeal * dt
			mate.Health = math.min(mate.MaxHealth, mate.Health + more)
		end
	end
	if session.Level == 0 or (miner.Safe and not miner.Down) then
		bank(session, now)
	end

	local stash = session.Stash
	if stash then
		if now >= stash.Until then
			session.Stash = nil
			session.StateAt = 0
		elseif
			stash.Level == session.Level
			and not miner.Down
			and (miner.X - stash.X) ^ 2 + (miner.Z - stash.Z) ^ 2 <= RULES.StashReach ^ 2
		then
			local got = DeepSim.Pack(miner, stash.Goods)
			if next(got) then
				for good, amount in got do
					local rest = stash.Goods[good] - amount
					stash.Goods[good] = if rest > 0 then rest else nil
				end
				tell(session, { Kind = "Loot", Id = miner.Id, Goods = got, X = stash.X, Z = stash.Z })
				session.StateAt = 0
			end
			if next(stash.Goods) == nil then
				session.Stash = nil
			end
		end
	end

	-- Reaching the shaft opens the next level for good, once it is not barred any more
	local level = levels[session.Level]
	local deeper = session.Level + 1
	if
		level
		and deeper <= LAST
		and DeepSim.LiftAt(level.Map, miner.X, miner.Z) == "Shaft"
		and services.TownService:GetDeepest(player) < deeper
		and mayGoDown(player, session.Level)
	then
		services.TownService:CountDeep(player, { Deepest = deeper })
		tell(session, { Kind = "Deeper", Amount = deeper })
		session.StateAt = 0
	end
end

local function stepLevel(level: DeepSim.Level, here: { Session }, dt: number, now: number, sendMoves: boolean)
	local events = DeepSim.Step(level, dt)
	local moves = if sendMoves then DeepPlace.PackMoves(level.Mobs) else nil
	local parties: { { any } } = {}
	for _, session in if sendMoves then here else {} do
		table.insert(parties, session.Miner.Mates)
	end
	local crew = if sendMoves then DeepPlace.PackCrew(parties) else nil
	for _, session in here do
		local id = session.Miner.Id
		local own: { DeepSim.Event } = {}
		for _, event in events do
			if event.For == nil or event.For == id then
				table.insert(own, event)
			end
			if event.Id == id then
				react(session, event, now)
			end
		end
		-- The map first, or the client would not know what the events are about
		if session.NewMap then
			sendState(session, now)
		end
		if #own > 0 then
			Remotes.FireClient("DeepEvents", session.Player, own)
		end
		if moves then
			Remotes.FireClient("DeepMoves", session.Player, moves)
			Remotes.FireClient("DeepCrew", session.Player, crew)
		end
	end
end

local function step(dt: number)
	local now = os.clock()
	for _, session in table.clone(sessions) do
		try(session.Player.Name, function()
			stepSession(session, dt, now)
		end)
	end
	local sendMoves = now >= movesAt
	if sendMoves then
		movesAt = now + 1 / RULES.MovesPerSecond
	end
	local on: { [number]: { Session } } = {}
	for _, session in sessions do
		if session.Level > 0 then
			on[session.Level] = on[session.Level] or {}
			table.insert(on[session.Level], session)
		end
	end
	for number, here in on do
		try(`level {number}`, function()
			stepLevel(levels[number], here, dt, now, sendMoves)
		end)
	end
	closeEmpty(now)
	for _, session in sessions do
		if now >= session.StateAt then
			try("state", function()
				sendState(session, now)
			end)
		end
	end
end

-- Public ---------------------------------------------------------------------------------------------------------------

-- No weather reaches a town whose golem is down here, and nothing there can hurt it.
function DeepService:IsDeep(player: Player): boolean
	return sessions[player] ~= nil
end

-- For a player who leaves the game: banks what is in the bag, or half of it out in the dark, as if they had been
-- knocked out. TownService asks for this before the last save.
function DeepService:GoHome(player: Player)
	local session = sessions[player]
	if session == nil then
		return
	end
	if session.Level > 0 and not session.Miner.Safe then
		DeepSim.Spill(session.Miner, RULES.StashShare)
	end
	session.BankAt = 0
	try("last banking", function()
		bank(session, os.clock())
	end)
	release(session)
end

function DeepService:Init(loaded: { [string]: any })
	services = loaded
	loaded.TownService.MayUseAnvil = mayUseAnvil
	local folder = Instance.new("Model")
	folder.Name = "DeepFloors"
	folder.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	ground = folder
	for number = 0, LAST do
		layGround(number)
	end
	DeepDoor.Build(folder)
	folder.Parent = workspace
end

function DeepService:Start()
	Remotes.OnServerEvent("DeepEnter", onEnter)
	Remotes.OnServerEvent("DeepLeave", onLeave)
	Remotes.OnServerEvent("DeepHit", onHit)
	Remotes.OnServerEvent("DeepDash", onDash)
	Remotes.OnServerEvent("DeepSkill", onSkill)
	Remotes.OnServerEvent("PartyLook", onLook)
	Players.PlayerRemoving:Connect(function(player: Player)
		DeepService:GoHome(player)
		carried[player] = nil
	end)

	local waited = 0
	RunService.Heartbeat:Connect(function(dt: number)
		waited += dt
		if waited >= 1 / RULES.StepRate then
			if next(sessions) then
				step(math.min(waited, 0.25))
			elseif next(levels) or next(closeAt) then
				closeEmpty(os.clock())
			end
			waited = 0
		end
	end)
end

return DeepService
