--!strict
-- Owns every player's town: steps the simulation, carries out what the player asks for, and tells all clients.
-- A town starts when ProfileService has its save. If there is no getting at the save, the player has a town for this
-- visit only, and the saved one is never written to.
--
-- During a fight the town itself waits, unstepped, and clients see the copy that BeginBattle made. What is saved is
-- always the town itself. Spoils go to the town itself the moment they are won, so whoever hears first that a player
-- leaves or the server closes saves them.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BattleConfig = require(Shared.Config.BattleConfig)
local BoardingConfig = require(Shared.Config.BoardingConfig)
local Carve = require(Shared.Carve)
local CarveConfig = require(Shared.Config.CarveConfig)
local CityConfig = require(Shared.Config.CityConfig)
local DeepConfig = require(Shared.Config.DeepConfig)
local EndlessConfig = require(Shared.Config.Deep.Endless)
local Gear = require(Shared.Sim.Gear)
local GearConfig = require(Shared.Config.GearConfig)
local GolemConfig = require(Shared.Config.GolemConfig)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local GridConfig = require(Shared.Config.GridConfig)
local KingdomMaker = require(Shared.Sim.KingdomMaker)
local KingdomPatch = require(Shared.KingdomPatch)
local KingdomSim = require(Shared.Sim.KingdomSim)
local KingdomTypes = require(Shared.KingdomTypes)
local CliffConfig = require(Shared.Config.CliffConfig)
local LinkConfig = require(Shared.Config.LinkConfig)
local MassConfig = require(Shared.Config.MassConfig)
local Parties = require(Shared.Sim.Parties)
local PartyConfig = require(Shared.Config.PartyConfig)
local PowerConfig = require(Shared.Config.PowerConfig)
local Remotes = require(Shared.Remotes)
local RealmConfig = require(Shared.Config.RealmConfig)
local SaveConfig = require(Shared.Config.SaveConfig)
local SendConfig = require(Shared.Config.SendConfig)
local TownConfig = require(Shared.Config.TownConfig)
local Types = require(Shared.Types)
local TradeConfig = require(Shared.Config.TradeConfig)
local Unlocks = require(Shared.Unlocks)
local Validate = require(Shared.Util.Validate)

type KingdomState = KingdomTypes.KingdomState
type Goods = KingdomTypes.Goods

-- Attribute of workspace, set only in the place that finished.project.json makes: everybody has a finished kingdom for
-- the visit. Saves are neither read nor written there.
local FINISHED = "FinishedKingdom"
local FIRST_VERSION = 1 -- of a save, before the kingdom
local MAX_ID = 1e9
local MOST_PEOPLE = 10_000 -- on one expedition; KingdomSim knows how many are really free
local LONGEST_PLACE = 40 -- letters
local LONGEST_EXPEDITION = 24 * 3600
local PLANNING = TownConfig.Kingdom.Planning
local LONGEST_STEP = 2 -- after a server hiccup, never move a town further than this at once
local TOOLS: { [string]: boolean } = {
	Dig = true,
	Unmark = true,
	Fill = true,
	Floor = true,
	Road = true,
	Water = true,
	Wall = true,
	Clear = true,
}

local CARVE_TOOLS: { [string]: boolean } = { Dig = true, Raise = true, Fill = true, Unmark = true, Undo = true }

local TownService = {
	Priority = 50,
	-- Set by whoever owns the anvil: whether this player may use it now, and why not. nil = from anywhere.
	MayUseAnvil = nil :: ((player: Player) -> (boolean, string?))?,
}

type SaveData = { Town: any, SavedAt: number, FirstTown: any? } -- ProfileService's ProfileData
type Fight = {
	Town: KingdomState,
	Copy: KingdomState,
	Spoils: Goods, -- already given to Town
}

local services: { [string]: any } = {}
local towns: { [Player]: KingdomState } = {}
local fights: { [Player]: Fight } = {}
local strokes: { [Player]: { SentAt: number, ToldAt: number } } = {} -- when a painting player last heard from us
local kept: { [Player]: boolean } = {} -- the town belongs to the player's save and may be written to it

-- What clients see: the copy during a fight.
local function shownTown(player: Player): KingdomState?
	local fight = fights[player]
	return if fight then fight.Copy else towns[player]
end

-- Dresses the body in the town's stone. The body's trouble must never keep a town from loading.
local function dress(player: Player, state: KingdomState)
	local bodies = services.BodyService
	if bodies.SetGolem then
		local ok, problem = pcall(bodies.SetGolem, bodies, player, state.Golem)
		if not ok then
			warn(`[TownService] {player.Name}'s golem: {problem}`)
		end
	end
end

-- Only goods that exist, in amounts that are numbers.
local function cleaned(goods: Goods): Goods
	local result: Goods = {}
	for good, amount in goods do
		if GoodsConfig[good] and Validate.Number(amount, 0) and amount > 0 then
			result[good] = amount
		end
	end
	return result
end

local function isDeep(player: Player): boolean
	local deep = services.DeepService
	return deep ~= nil and deep:IsDeep(player)
end

-- What the golem's power and its packed rock mean to its body.
local function strengthen(player: Player, state: KingdomState)
	services.BodyService:SetPower(player, state.Power)
	services.BodyService:SetMass(player, state.Mass, state.Cliffs)
end

-- Weather and water don't reach a town whose golem is in the Deep, nobody else can visit, and the place far above a
-- level means nothing. Running still turns the mills.
local function quieten(sensors: Types.Sensors)
	sensors.Impact = 0
	sensors.Rain = 0
	sensors.Sun = 0
	sensors.Cold = 0
	sensors.Submerged = 0
	sensors.Gathering = nil
	sensors.Friend = false
	sensors.At = nil
end

-- ProfileService calls this before every save.
local function putInSave(player: Player, data: SaveData)
	local state = towns[player]
	if state and kept[player] then
		local town = KingdomSim.Export(state)
		local bytes = #HttpService:JSONEncode(town)
		if bytes > SaveConfig.MostBytes then
			-- The last good one stays. It can't happen while Export and Import keep their limits.
			warn(`[TownService] {player.Name}'s town takes {bytes} bytes and is not saved`)
			return
		end
		data.Town = town
		data.SavedAt = os.time()
	end
end

-- The town in a save, brought up to today. nil when it can't be read.
local function savedTown(player: Player, data: SaveData): KingdomState?
	local ok, result = pcall(function(): KingdomState?
		local state = KingdomSim.Import(data.Town, player.UserId, player.DisplayName)
		if state and data.SavedAt > 0 then
			KingdomSim.Away(state, math.max(0, os.time() - data.SavedAt))
		end
		return state
	end)
	if not ok or result == nil then
		warn(`[TownService] {player.Name}'s saved town can't be read and is left alone: {result}`)
		return nil
	end
	return result
end

-- The save is in (`data`), or is out of reach for now (nil). It may still come in later, during play.
local function onProfile(player: Player, data: SaveData?)
	if player.Parent ~= Players then
		return
	end
	local before = towns[player]
	local state: KingdomState? = nil
	local notice: string? = nil
	if workspace:GetAttribute(FINISHED) == true then
		state = before or KingdomMaker.Finished(player.UserId, player.DisplayName)
	elseif data == nil then
		notice = "We can't reach your saved town. It is safe, but today's town won't be kept."
	elseif data.Town == nil then
		kept[player] = true
	else
		state = savedTown(player, data)
		if state == nil then
			notice = "We can't read your saved town. We left it alone; today's town won't be kept."
		else
			kept[player] = true
			if type(data.Town) == "table" and data.Town.Version == FIRST_VERSION then
				data.FirstTown = data.Town -- as it was before it became a kingdom, in case anything is ever missed
			end
			if before then
				Remotes.FireClient("Notify", player, "We found your saved town!", "Good")
			end
		end
	end
	local town = state or before or KingdomSim.new(player.UserId, player.DisplayName)
	towns[player] = town
	if notice then
		Remotes.FireClient("Notify", player, notice, "Bad")
	end
	if town ~= before then
		local fight = fights[player]
		if fight then
			KingdomSim.Deposit(town, fight.Spoils) -- the town that won them is gone
		end
		services.BodyService:SetTier(player, town.Tier)
		dress(player, town)
		strengthen(player, town)
		services.StateService:Show(shownTown(player), player)
	end
end

local function explainWait(player: Player)
	task.wait(SaveConfig.LoadNoticeSeconds)
	if towns[player] == nil and player.Parent == Players then
		Remotes.FireClient("Notify", player, "Your people are still packing. One moment...", "Info")
	end
end

-- Brings the haul of a golem that is still in the Deep into the town, before its last save. Whoever hears first that
-- the player leaves, ProfileService, DeepService or this one, does it; after that it does nothing.
local function goHome(player: Player)
	local deep = services.DeepService
	if deep then
		local ok, problem = pcall(deep.GoHome, deep, player)
		if not ok then
			warn(`[TownService] {player.Name} coming up from the Deep: {problem}`)
		end
	end
end

local function removePlayer(player: Player)
	local state = towns[player]
	if state == nil then
		return
	end
	goHome(player)
	-- ProfileService hears of this too, before or after; whoever is first puts the town in the save.
	local data: SaveData? = services.ProfileService:GetData(player)
	if data then
		putInSave(player, data)
	end
	towns[player] = nil
	fights[player] = nil
	strokes[player] = nil
	kept[player] = nil
	services.StateService:Hide(state.TownId)
end

local function stepTown(player: Player, state: KingdomState, dt: number)
	local sensors: Types.Sensors = services.BodyService:Sample(player)
	sensors.Friend = services.BridgeService:IsOpen(state.TownId)
	if isDeep(player) then
		quieten(sensors)
	end
	local tier = state.Tier
	local coins = state.Coins
	local events = KingdomSim.Step(state, sensors, dt)
	if workspace:GetAttribute(FINISHED) == true then
		-- What it has won stays; its taxes would bury that within seconds, so they bring no more than its usual treasure
		coins = math.min(coins, state.Coins)
		KingdomMaker.Provide(state)
		state.Coins = math.max(state.Coins, coins)
	end
	if state.Tier ~= tier then
		services.BodyService:SetTier(player, state.Tier)
	end
	services.StateService:Report(state.TownId, events)
end

-- Shows a change the player made, or tells the player why it could not be. A change may come with a word as well.
local function answer(player: Player, state: KingdomState, done: boolean, reason: string?)
	if done then
		services.StateService:Touch(state.TownId)
		if reason then
			Remotes.FireClient("Notify", player, reason, "Info")
		end
	else
		Remotes.FireClient("Notify", player, reason or "That didn't work.", "Bad")
	end
end

-- Why the player can't build or order anything now; nil when they can.
local function busyWith(player: Player): string?
	if fights[player] then
		return "Not in the middle of a fight!"
	elseif isDeep(player) then
		return "Come up from the Deep first."
	end
	return nil
end

-- The player's town, if it may be changed now.
local function openTown(player: Player): KingdomState?
	local why = busyWith(player)
	if why then
		Remotes.FireClient("Notify", player, why, "Bad")
		return nil
	end
	return towns[player]
end

local function onBuild(player: Player, kind: unknown, grid: unknown, plot: unknown, turn: unknown)
	if
		not Validate.Key(kind, CityConfig :: any)
		or not Validate.Key(grid, GridConfig.Grids :: any)
		or not Validate.Integer(turn, 0, 3)
	then
		return
	end
	local id = grid :: KingdomTypes.GridId
	local land = GridConfig.Grids[id]
	if not Validate.Integer(plot, 1, land.Columns * land.Rows) then
		return
	end
	local state = openTown(player)
	if state then
		answer(player, state, KingdomSim.Build(state, kind :: string, id, plot :: number, turn :: number))
	end
end

-- The cells of a stroke, each once; nil unless it is a clean list of at most `longest` whole numbers from 1 to `most`.
local function readCells(cells: unknown, most: number, longest: number): { number }?
	if typeof(cells) ~= "table" then
		return nil
	end
	local list = cells :: { unknown }
	if #list < 1 or #list > longest then
		return nil
	end
	local wanted: { number }, seen: { [number]: boolean } = {}, {}
	for key, cell in list do
		if not Validate.Integer(key, 1, #list) or not Validate.Integer(cell, 1, most) then
			return nil
		end
		if not seen[cell :: number] then
			seen[cell :: number] = true
			table.insert(wanted, cell :: number)
		end
	end
	return wanted
end

-- Tells the player why a stroke did nothing, and everybody what the ground is like now.
local function afterStroke(player: Player, state: KingdomState, id: KingdomTypes.GridId, count: number, reason: string?)
	local now = os.clock()
	local last = strokes[player] or { SentAt = -math.huge, ToldAt = -math.huge }
	strokes[player] = last
	if reason and now - last.ToldAt >= SendConfig.PaintNoticeSeconds then
		last.ToldAt = now
		Remotes.FireClient("Notify", player, reason, "Bad")
	end
	if count == 0 then
		-- The client may have shown its stroke already: this puts the ground back as it is
		local shown = shownTown(player)
		if shown and now - last.SentAt >= SendConfig.PaintSeconds then
			last.SentAt = now
			Remotes.FireClient("TownChange", player, state.TownId, KingdomPatch.Ground(shown, id))
		end
	elseif now - last.SentAt >= SendConfig.PaintSeconds then
		last.SentAt = now
		services.StateService:Touch(state.TownId)
	end
end

-- Painting sends many of these. The one who paints sees the result at once, though not every time; the others soon.
local function onPaint(player: Player, grid: unknown, cells: unknown, tool: unknown)
	if not Validate.Key(grid, GridConfig.Grids :: any) or not Validate.Key(tool, TOOLS) then
		return
	end
	local id = grid :: KingdomTypes.GridId
	local land = GridConfig.Grids[id]
	local wanted = readCells(cells, land.Columns * land.Rows, SendConfig.PaintMostCells)
	local state = towns[player]
	if wanted == nil or state == nil then
		return
	end
	local count, reason = 0, busyWith(player)
	if reason == nil then
		count, reason = KingdomSim.Paint(state, id, wanted, tool :: KingdomTypes.Tool)
	end
	afterStroke(player, state, id, count, reason)
end

-- The points of a stroke: a plain list of finite places in or near the grid. nil for anything else.
local function readPoints(points: unknown, columns: number, rows: number): { Vector2 }?
	if typeof(points) ~= "table" then
		return nil
	end
	local list = points :: { unknown }
	if #list > CarveConfig.MostPoints then
		return nil
	end
	local beyond = CarveConfig.Beyond
	local wanted: { Vector2 } = {}
	for key, point in list do
		if not Validate.Integer(key, 1, #list) or typeof(point) ~= "Vector2" then
			return nil
		end
		local place = point :: Vector2
		if
			not Validate.Number(place.X, -beyond, columns + beyond)
			or not Validate.Number(place.Y, -beyond, rows + beyond)
		then
			return nil
		end
		table.insert(wanted, place)
	end
	return wanted
end

-- A free stroke in a cavern
local function onCarve(player: Player, grid: unknown, tool: unknown, points: unknown, radius: unknown)
	if not Validate.Key(grid, GridConfig.Grids :: any) or not Validate.Key(tool, CARVE_TOOLS) then
		return
	end
	local id = grid :: KingdomTypes.GridId
	if not Carve.Is(id) or not Validate.Integer(radius, 1, #CarveConfig.Radius) then
		return
	end
	local land = GridConfig.Grids[id]
	local wanted = readPoints(points, land.Columns, land.Rows)
	local state = towns[player]
	if wanted == nil or state == nil or (#wanted == 0 and tool ~= "Undo") then
		return
	end
	local count, reason = 0, busyWith(player)
	if reason == nil then
		count, reason = KingdomSim.Carve(state, id, tool :: KingdomTypes.CarveTool, wanted, radius :: number)
	end
	afterStroke(player, state, id, count, reason)
end

-- The stairs to a storey over a cavern (STOREYS.md)
local function onOpenStorey(player: Player, storey: unknown)
	if
		not Validate.Key(storey, GridConfig.Grids :: any)
		or GridConfig.Grids[storey :: KingdomTypes.GridId].Kind ~= "Storey"
	then
		return
	end
	local state = openTown(player)
	if state then
		answer(player, state, KingdomSim.OpenStorey(state, storey :: KingdomTypes.GridId))
	end
end

-- A row of plots: built where it can be paid now, if the player wants that, and planned where not.
local function onPlan(player: Player, kind: unknown, grid: unknown, plots: unknown, turn: unknown, now: unknown)
	if
		not Validate.Key(kind, CityConfig :: any)
		or not Validate.Key(grid, GridConfig.Grids :: any)
		or not Validate.Integer(turn, 0, 3)
		or not Validate.Boolean(now)
	then
		return
	end
	local id = grid :: KingdomTypes.GridId
	local land = GridConfig.Grids[id]
	local wanted = readCells(plots, land.Columns * land.Rows, PLANNING.MostRow)
	if wanted == nil then
		return
	end
	local state = openTown(player)
	if state then
		local built, planned, reason =
			KingdomSim.Plan(state, kind :: string, id, wanted, turn :: number, now :: boolean)
		answer(player, state, built + planned > 0, reason)
	end
end

-- Without ids all plans go. Plans that are gone already are nothing to complain about.
local function onUnplan(player: Player, ids: unknown)
	local wanted: { number }? = nil
	if ids ~= nil then
		wanted = readCells(ids, MAX_ID, PLANNING.MostPlans)
		if wanted == nil then
			return
		end
	end
	local state = openTown(player)
	if state and KingdomSim.Unplan(state, wanted) > 0 then
		services.StateService:Touch(state.TownId)
	end
end

local function onPlansWait(player: Player, wait: unknown)
	if not Validate.Boolean(wait) then
		return
	end
	local state = openTown(player)
	if state and (state.PlansWait == true) ~= wait then
		KingdomSim.SetPlansWait(state, wait :: boolean)
		services.StateService:Touch(state.TownId)
	end
end

local function onMove(player: Player, buildingId: unknown, grid: unknown, plot: unknown, turn: unknown)
	if
		not Validate.Integer(buildingId, 1, MAX_ID)
		or not Validate.Key(grid, GridConfig.Grids :: any)
		or not Validate.Integer(turn, 0, 3)
	then
		return
	end
	local id = grid :: KingdomTypes.GridId
	local land = GridConfig.Grids[id]
	if not Validate.Integer(plot, 1, land.Columns * land.Rows) then
		return
	end
	local state = openTown(player)
	if state then
		answer(player, state, KingdomSim.Move(state, buildingId :: number, id, plot :: number, turn :: number))
	end
end

-- Remotes that name a building or an expedition.
local function onId(name: string, action: (state: KingdomState, id: number) -> (boolean, string?))
	Remotes.OnServerEvent(name, function(player: Player, id: unknown)
		if not Validate.Integer(id, 1, MAX_ID) then
			return
		end
		local state = openTown(player)
		if state then
			answer(player, state, action(state, id :: number))
		end
	end)
end

local function onSend(player: Player, place: unknown, people: unknown, seconds: unknown)
	if
		-- Which places there are is for Sim/Expeditions to know
		not Validate.String(place, LONGEST_PLACE)
		or string.match(place :: string, "^%a+$") == nil
		or not Validate.Integer(people, 1, MOST_PEOPLE)
		or not Validate.Integer(seconds, 1, LONGEST_EXPEDITION)
	then
		return
	end
	local state = openTown(player)
	if state then
		answer(player, state, KingdomSim.Send(state, place :: string, people :: number, seconds :: number))
	end
end

-- A party into the mine: with its player if there are no seconds, which is DeepService's business, or alone
local function onParty(player: Player, level: unknown, hero: unknown, crew: unknown, seconds: unknown)
	local clean = Parties.Clean(crew)
	if
		clean == nil
		or not Validate.Integer(level, 1, EndlessConfig.Most)
		or not Validate.Key(hero, PartyConfig.Heroes :: any)
		or not Validate.Integer(seconds, 0, LONGEST_EXPEDITION)
	then
		return
	end
	local state = openTown(player)
	if state == nil then
		return
	end
	local shut = Unlocks.Refusal(state, "Deep")
	if shut then
		answer(player, state, false, shut)
	elseif seconds == 0 then
		if services.DeepService then
			services.DeepService:Lead(player, level :: number, hero :: string, clean)
		end
	else
		answer(player, state, KingdomSim.SendParty(state, level :: number, hero :: string, clean, seconds :: number))
	end
end

-- A caravan to a little kingdom (TRADE.md). It sets out from where the golem stands, which TradeService keeps up to date.
local function onSendCaravan(player: Player, realm: unknown, good: unknown, back: unknown, again: unknown)
	if
		not Validate.Key(realm, RealmConfig.Realms :: any)
		or not Validate.Key(good, TradeConfig.Worth :: any)
		or not (back == "Coins" or Validate.Key(back, TradeConfig.Worth :: any))
		or not Validate.Boolean(again)
	then
		return
	end
	local state = openTown(player)
	if state then
		answer(
			player,
			state,
			KingdomSim.SendCaravan(state, realm :: string, good :: string, back :: string, again :: boolean)
		)
	end
end

local function onCaravanAgain(player: Player, id: unknown, again: unknown)
	if not Validate.Integer(id, 1, MAX_ID) or not Validate.Boolean(again) then
		return
	end
	local state = openTown(player)
	if state then
		answer(player, state, KingdomSim.CaravanAgain(state, id :: number, again :: boolean))
	end
end

-- A hero puts on a piece of gear or takes it off
local function onWear(player: Player, hero: unknown, piece: unknown)
	if not Validate.Key(hero, PartyConfig.Heroes :: any) or not Validate.Key(piece, GearConfig.Pieces :: any) then
		return
	end
	local state = openTown(player)
	if state then
		answer(player, state, Gear.Wear(state, hero :: string, piece :: string))
	end
end

local function onTrain(player: Player, kind: unknown)
	if not Validate.Key(kind, BoardingConfig.Kinds :: any) then
		return
	end
	local state = openTown(player)
	if state then
		answer(player, state, KingdomSim.Train(state, kind :: string))
	end
end

-- The heart grows by one level, if the shards and the goods are there (INNER.md). No arguments.
local function onGrowHeart(player: Player)
	local state = openTown(player)
	if state then
		answer(player, state, KingdomSim.GrowHeart(state))
	end
end

local function onPickGolem(player: Player, kind: unknown)
	if not Validate.Key(kind, GolemConfig.Kinds) then
		return
	end
	local state = openTown(player)
	if state == nil or state.Golem == kind then
		return
	end
	local done, reason = KingdomSim.PickGolem(state, kind :: string)
	if done then
		dress(player, state)
	end
	answer(player, state, done, reason)
end

local function onPackMass(player: Player, part: unknown, more: unknown)
	if not Validate.Key(part, MassConfig.Parts :: any) or type(more) ~= "boolean" then
		return
	end
	local state = openTown(player)
	if state then
		local shut = if more then Unlocks.Refusal(state, "Mass") else nil
		if shut then
			answer(player, state, false, shut)
			return
		end
		local done, reason = KingdomSim.PackMass(state, part :: string, more)
		if done then
			strengthen(player, state)
		end
		answer(player, state, done, reason)
	end
end

local function onSettleCliff(player: Player, part: unknown, kind: unknown)
	if
		not Validate.Key(part, CliffConfig.LevelsPerLedge :: any)
		or not (kind == false or Validate.Key(kind, CliffConfig.Kinds :: any))
	then
		return
	end
	local state = openTown(player)
	if state then
		local wanted = if type(kind) == "string" then kind else nil
		local shut = if wanted then Unlocks.Refusal(state, "Mass") else nil
		if shut then
			answer(player, state, false, shut)
			return
		end
		local done, reason = KingdomSim.SettleCliff(state, part :: string, wanted)
		if done then
			strengthen(player, state)
		end
		answer(player, state, done, reason)
	end
end

local function onBuildLink(player: Player, link: unknown)
	if not Validate.Key(link, LinkConfig.Links :: any) then
		return
	end
	local state = openTown(player)
	if state then
		answer(player, state, KingdomSim.Link(state, link :: string))
	end
end

local function onBuyPower(player: Player, id: unknown)
	if not Validate.Key(id, PowerConfig :: any) then
		return
	end
	local done, reason = TownService:BuyPower(player, id :: string)
	if not done then
		Remotes.FireClient("Notify", player, reason or "That didn't work.", "Bad")
	end
end

function TownService:Init(loaded: { [string]: any })
	services = loaded
	-- Here, because ProfileService starts first and may have a save in at once
	loaded.ProfileService.BeforeSave = putInSave
	loaded.ProfileService.BeforeClose = goHome
	loaded.ProfileService.ProfileLoaded:Connect(onProfile)
end

function TownService:Start()
	Remotes.OnServerEvent("Build", onBuild)
	Remotes.OnServerEvent("Paint", onPaint)
	Remotes.OnServerEvent("Carve", onCarve)
	Remotes.OnServerEvent("OpenStorey", onOpenStorey)
	Remotes.OnServerEvent("Plan", onPlan)
	Remotes.OnServerEvent("Unplan", onUnplan)
	Remotes.OnServerEvent("PlansWait", onPlansWait)
	Remotes.OnServerEvent("Move", onMove)
	onId("Rise", KingdomSim.Rise)
	onId("Repair", KingdomSim.Repair)
	onId("Remove", KingdomSim.Remove)
	onId("Unpack", KingdomSim.Unpack)
	Remotes.OnServerEvent("SendExpedition", onSend)
	Remotes.OnServerEvent("PartyGo", onParty)
	Remotes.OnServerEvent("WearGear", onWear)
	Remotes.OnServerEvent("SendCaravan", onSendCaravan)
	Remotes.OnServerEvent("CaravanAgain", onCaravanAgain)
	Remotes.OnServerEvent("Train", onTrain)
	Remotes.OnServerEvent("PickGolem", onPickGolem)
	Remotes.OnServerEvent("BuyPower", onBuyPower)
	Remotes.OnServerEvent("PackMass", onPackMass)
	Remotes.OnServerEvent("SettleCliff", onSettleCliff)
	Remotes.OnServerEvent("BuildLink", onBuildLink)
	Remotes.OnServerEvent("GrowHeart", onGrowHeart)

	Players.PlayerAdded:Connect(explainWait)
	Players.PlayerRemoving:Connect(removePlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(explainWait, player)
	end

	while true do
		local dt = math.min(task.wait(TownConfig.StepSeconds), LONGEST_STEP)
		for player, state in table.clone(towns) do
			if fights[player] or towns[player] ~= state then
				continue
			end
			-- One town's trouble must not stop time for the others.
			local ok, problem = pcall(stepTown, player, state, dt)
			if not ok then
				warn(`[TownService] {player.Name}'s town: {problem}`)
			end
		end
	end
end

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

-- Puts the player's town aside and returns a copy to fight with, which clients see from now on. The caller changes the
-- copy; nothing here steps it. nil, and maybe a reason to show, when the player has no town yet, is fighting already or is
-- in the Deep.
function TownService:BeginBattle(player: Player): (KingdomState?, string?)
	local state = towns[player]
	if state == nil or fights[player] then
		return nil, nil
	elseif isDeep(player) then
		return nil, "Come up from the Deep first."
	end
	local copy = deepCopy(state) :: KingdomState
	fights[player] = { Town = state, Copy = copy, Spoils = {} }
	services.StateService:Show(copy, player)
	return copy, nil
end

-- Puts what a fighter has won (resource -> amount) into the stores of the town itself, right away. Clients see it when
-- the fight ends. Does nothing for a player who is not fighting.
function TownService:GiveSpoils(player: Player, spoils: Goods): Goods
	local fight, state = fights[player], towns[player]
	if fight == nil or state == nil then
		return {}
	end
	local won = cleaned(spoils)
	for good, amount in won do
		fight.Spoils[good] = (fight.Spoils[good] or 0) + amount
	end
	state.Totals.Fights = (state.Totals.Fights or 0) + 1 -- whoever gets spoils has fought a whole round
	return KingdomSim.Deposit(state, won)
end

-- Brings the town itself back, with KeepDamageShare of the fight's damage. Does nothing for a player who is not fighting.
function TownService:EndBattle(player: Player)
	local fight = fights[player]
	local state = towns[player]
	if fight == nil or state == nil then
		return
	end
	fights[player] = nil
	-- A save that came in during the fight brought another town, which did not fight.
	if fight.Town == state then
		KingdomSim.KeepDamage(state, fight.Copy, BattleConfig.Rules.KeepDamageShare)
	end
	services.BodyService:Sample(player) -- forgets a landing on Battle Isle, which is no quake
	services.StateService:Show(state, player)
end

-- For the Deep ------------------------------------------------------------------------------------------------

-- Puts goods into the player's stores, also during a fight. Returns what fitted. `whole`: no parts of a piece.
function TownService:Deposit(player: Player, goods: Goods, whole: boolean?): Goods
	local state = towns[player]
	if state == nil then
		return {}
	end
	local fitted = KingdomSim.Deposit(state, cleaned(goods), whole)
	if fights[player] == nil then
		services.StateService:Touch(state.TownId)
	end
	return fitted
end

-- Coins for the treasury, also during a fight.
function TownService:Pay(player: Player, coins: number)
	local state = towns[player]
	if state and Validate.Number(coins, 0) then
		state.Coins += math.floor(coins)
		if fights[player] == nil then
			services.StateService:Touch(state.TownId)
		end
	end
end

-- Levels by key of PowerConfig; every key is there.
function TownService:GetPower(player: Player): { [string]: number }
	local state = towns[player]
	local levels: { [string]: number } = {}
	for id in PowerConfig do
		levels[id] = if state then state.Power[id] or 0 else 0
	end
	return levels
end

function TownService:BuyPower(player: Player, id: string): (boolean, string?)
	local state = towns[player]
	if state == nil then
		return false, "Your town is not ready yet."
	elseif fights[player] then
		return false, "Not in the middle of a fight!"
	end
	local mayUse = TownService.MayUseAnvil
	if mayUse then
		local may, why = mayUse(player)
		if not may then
			return false, why or "Go to the anvil first."
		end
	end
	local done, reason = KingdomSim.BuyPower(state, id)
	if done then
		strengthen(player, state)
		services.StateService:Touch(state.TownId)
	end
	return done, reason
end

-- A party its player leads sets out: its Id, or nil and why not. ReturnParty ends it.
function TownService:LeadParty(player: Player, level: number, hero: string, crew: KingdomTypes.Crew): (number?, string?)
	local state = towns[player]
	if state == nil or fights[player] then
		return nil, "Your town is not ready yet."
	end
	local id, reason = Parties.Lead(state, level, hero, crew)
	if id then
		services.StateService:Touch(state.TownId)
	end
	return id, reason
end

-- They are home; `hurt` are those who were knocked out, by kind.
function TownService:ReturnParty(player: Player, id: number, hurt: KingdomTypes.Crew)
	local state = towns[player]
	if state then
		Parties.Return(state, id, hurt)
		services.StateService:Touch(state.TownId)
	end
end

-- The hero has learned something. Returns their level now, and the share of the way to the next.
function TownService:TeachHero(player: Player, hero: string, experience: number): (number, number)
	local state = towns[player]
	if state == nil then
		return 1, 0
	end
	if experience > 0 then
		Parties.Teach(state, hero, experience)
		services.StateService:Touch(state.TownId)
	end
	return Parties.HeroLevel(state, hero)
end

-- The guardian or the secret room of a level leaves something, or nothing: the piece, and how often it was found now.
function TownService:FindGear(
	player: Player,
	level: number,
	source: GearConfig.Source,
	day: number,
	hero: string
): (string?, number)
	local state = towns[player]
	if state == nil then
		return nil, 0
	end
	local id = Gear.Find(state, level, source, day, hero, math.random(), math.random())
	if id == nil then
		return nil, 0
	end
	services.StateService:Touch(state.TownId)
	return id, Gear.Count(state, id)
end

-- What a hero gives their party, with all they wear.
function TownService:GetGift(player: Player, hero: string): PartyConfig.Gift
	local state = towns[player]
	return if state then Gear.GiftOf(state, hero) else PartyConfig.Heroes[hero].Gift
end

-- How much of a legend a hero is, see Gear.Rank.
function TownService:GetHeroRank(player: Player, hero: string): number
	local state = towns[player]
	return if state then Gear.Rank(state, hero, (Parties.HeroLevel(state, hero))) else 0
end

-- What a golem did down there, see KingdomSim.CountDeep.
function TownService:CountDeep(
	player: Player,
	counts: {
		Mined: number?,
		MobsBeaten: number?,
		Deepest: number?,
		Depth: number?,
		Finds: number?,
	}
)
	local state = towns[player]
	if state then
		KingdomSim.CountDeep(state, counts)
	end
end

-- What the golem found in the Deep, a bit for each: see DeepSim.HasFind.
function TownService:GetFinds(player: Player): number
	local state = towns[player]
	return if state then state.Totals.Finds or 0 else 0
end

-- The deepest level the player's golem may ride to.
function TownService:GetDeepest(player: Player): number
	local state = towns[player]
	return math.clamp(if state then state.Totals.Deepest else 1, 1, #DeepConfig.Levels)
end

-- The deepest floor of the endless depths the player's golem has ever reached, 0 for none.
function TownService:GetDepth(player: Player): number
	local state = towns[player]
	return if state then state.Totals.Depth or 0 else 0
end

-- The town of a player (UserId) as clients see it now, if there is one.
function TownService:GetState(townId: number): KingdomState?
	for player, state in towns do
		if state.TownId == townId then
			return shownTown(player)
		end
	end
	return nil
end

return TownService
