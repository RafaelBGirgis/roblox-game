--!strict
-- The map of the world on this player's side: draws the land once, knows what the town has found, asks the server to
-- travel, covers the jump, and says the name of a region one walks into. The rules of travelling are in TravelService.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeedConfig = require(Shared.Config.DeedConfig)
local DeepConfig = require(Shared.Config.DeepConfig)
local Destinations = require(Shared.Destinations)
local DiscoveryConfig = require(Shared.Config.DiscoveryConfig)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local Land = require(Shared.World.Land)
local MomentRules = require(Shared.MomentRules)
local RealmConfig = require(Shared.Config.RealmConfig)
local RegionConfig = require(Shared.Config.RegionConfig)
local Remotes = require(Shared.Remotes)
local Trade = require(Shared.Sim.Trade)
local TradeConfig = require(Shared.Config.TradeConfig)
local TravelConfig = require(Shared.Config.TravelConfig)
local Unlocks = require(Shared.Unlocks)
local WalkRoute = require(Shared.World.WalkRoute)
local WalkTargets = require(Shared.World.WalkTargets)
local WorldConfig = require(Shared.Config.WorldConfig)

local Ui = script.Parent.Parent:WaitForChild("Ui")
local Feel = require(Ui.Feel)
local MapGuide = require(Ui.MapGuide)
local MapLayout = require(Ui.MapLayout)
local MapView = require(Ui.MapView)
local Screen = require(Ui.Screen)

local CLIENT = TravelConfig.Client
local ANSWER_SECONDS = 3 -- how long the key waits for the server
local DOOR = Destinations.Door
local MOSS = "OldMoss"
local GOLD = Color3.fromRGB(246, 184, 62)
local KEY_NAMES: { [string]: string } = { Keys = "N", Gamepad = "L1" }

local MapController = { Priority = 62 }

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local view: any = nil
local key: any = nil
local region: any = nil
local curtain: any = nil

local open = false
local drawing, drawn = false, false
local chosen: string? = nil -- a waystone
local looked: string? = nil -- another sign
local about: string? = nil -- a region
local page = 1 -- of its card
local spot: { number }? = nil -- x, z of the land that was tapped
-- Deeds as this machine saw them since joining, which is as long as DeedService remembers its waits
local seen: MapGuide.Deeds = { Going = nil, Until = {} }
local shownSigns = "" -- what the signs were made from
local asked: { Id: string, Until: number }? = nil
local readyAt = 0
local message: { Text: string, Tone: MapView.Tone, Until: number }? = nil
local jump = 0 -- counts jumps, so that an old one does not lift the curtain of a new one
local covered = false

local function mine(): any
	local store: any = controllers.TownStore
	return if store then store.Mine() else nil
end

local function hereNow(): CFrame?
	local store: any = controllers.TownStore
	local character: Model? = if store then store.Golem() else player.Character -- a hero is where the golem sleeps
	if character == nil or character.PrimaryPart == nil then
		return nil
	end
	return character:GetPivot()
end

-- What wants the whole screen, or has no use for a map of the island.
-- Whether the row of keys at the foot of the screen is away, and the map's key with it.
local function away(): boolean
	local store: any, build: any = controllers.TownStore, controllers.BuildController
	-- Fighting is true in the Deep as well
	return mine() == nil or store.IsFighting() or (build ~= nil and build.IsOpen())
end

local function busy(): boolean
	local hud: any = controllers.HudController
	return away() or (hud ~= nil and hud.IsSheetOpen())
end

local function isFound(id: string): boolean
	local state = mine()
	return if state then state.Discoveries[id] == true else false
end

local function regionName(id: string): string
	return RegionConfig.Regions[DiscoveryConfig[id].Region].Name
end

-- Where a journey goes: a waystone stands for its region.
local function placeName(id: string): string
	local place = DiscoveryConfig[id]
	return if place and place.Waystone then regionName(id) else Destinations.Places[id].Name
end

-- Whether the golem has been there and the way is open.
local function canTravel(id: string): boolean
	local place, state = Destinations.Places[id], mine()
	return place ~= nil and state ~= nil and isFound(id) and Unlocks.IsRegionOpen(state, place.Region)
end

-- What the key on the card would travel to.
local function destination(): string?
	local id = chosen or looked
	return if id and canTravel(id) then id else nil
end

-- Where the key to walk would lead: what it is called, x and z. Not under the mist, and not out to sea.
local function walkGoal(): (string?, number, number)
	local state = mine()
	local id = chosen or looked
	local to: any = if id then WalkTargets.Of(id) elseif about then spot else nil
	if state == nil or to == nil or controllers.WalkController == nil then
		return nil, 0, 0
	end
	local over = Land.RegionAt(to[1], to[2])
	if over == nil or not Unlocks.IsRegionOpen(state, over) then
		return nil, 0, 0
	end
	local name = RegionConfig.Regions[over].Name
	if id then
		local place = DiscoveryConfig[id]
		local index = tonumber(string.match(id, "^Gather(%d+)$"))
		if place and not place.Waystone then
			name = if isFound(id) then place.Name else "something hidden"
		elseif index then
			name = `the {string.lower(GoodsConfig[WorldConfig.Gathers[index].Good].Name)}`
		elseif id == MOSS then
			name = WorldConfig.OldMoss.Name
		elseif Destinations.Sites[id] then
			name = Destinations.Sites[id].Name
		elseif DeedConfig.Deeds[id] then
			name = DeedConfig.Deeds[id].Name
		end
	end
	return name, to[1], to[2]
end

-- What the key to walk says; nil where there is none.
local function walkKey(): string?
	return if walkGoal() then "Walk" else nil
end

-- What goes on in the world: MomentController knows, and without it the clock that it reads itself.
local function momentNow(): MapGuide.Moment?
	local found, now = pcall(function(): any
		local controller: any = controllers.MomentController
		local ask: (() -> any)? = if controller and type(controller.Now) == "function" then controller.Now else nil
		return if ask then ask() else nil
	end)
	local moment = if found then MapGuide.Moment(now) else nil
	if moment == nil then
		local ok, clock = pcall(function(): any
			return workspace:GetAttribute("WeatherClock")
		end)
		if ok and type(clock) == "number" then
			moment = MapGuide.Moment(MomentRules.At(clock))
		end
	end
	local store: any = controllers.TownStore
	local state = if store then store.Mine() else nil
	if moment and state and not Unlocks.IsRegionOpen(state, moment.Region) then
		return nil -- under the mist
	end
	return moment
end

local function isCooling(id: string): boolean
	return (seen.Until[id] or 0) > os.clock()
end

-- Signs ----------------------------------------------------------------------------------------------------------------

local function refreshSigns()
	local state = mine()
	if state == nil then
		return
	end
	local found: { string } = {}
	for id, is in state.Discoveries or {} do
		if is and (DiscoveryConfig[id] or Destinations.Sites[id]) then
			table.insert(found, id)
		end
	end
	table.sort(found)
	local moment = momentNow()
	local double = if moment and moment.Running then moment.Region else ""
	local stars, regions = MapGuide.Stars(state)
	local gamepad = Screen.Input() == "Gamepad"
	local what =
		`signs {table.concat(found, " ")} stars {stars} going {seen.Going or ""} double {double} gamepad {gamepad} cooling`
	for _, deed in DeedConfig.List do
		if isCooling(deed.Id) then
			what ..= " " .. deed.Id
		end
	end
	local realms: { string } = {}
	local trades = Unlocks.IsOpen(state, "Trade")
	for id, realm in RealmConfig.Realms do
		if Unlocks.IsRegionOpen(state, realm.Region) and (trades or isFound(id)) then
			table.insert(realms, id)
		end
	end
	table.sort(realms)
	what ..= ` realms {table.concat(realms, " ")}`
	for _, id in MapGuide.Regions do
		what ..= if MapGuide.HasStar(state, id) then " *" .. id else ""
	end
	if what == shownSigns then
		return
	end
	shownSigns = what
	view.SetStars(stars, regions)

	local known: { [string]: boolean } = {}
	for _, id in found do
		local place = DiscoveryConfig[id]
		if place and place.Waystone then
			known[place.Region] = true
		end
	end
	local ids: { string } = {}
	for id in DiscoveryConfig do
		table.insert(ids, id)
	end
	table.sort(ids, function(a: string, b: string)
		return DiscoveryConfig[a].Order < DiscoveryConfig[b].Order
	end)
	local stones: { MapView.Stone } = {}
	local signs: { MapView.Sign } = {}
	local function sign(new: MapView.Sign)
		new.Key = new.Go and gamepad
		table.insert(signs, new)
	end
	local doorX, doorY = MapLayout.At(DeepConfig.Door.Position.X, DeepConfig.Door.Position.Z)
	sign({ Id = DOOR, X = doorX, Y = doorY, Look = "Door", Icon = "Deep", Go = canTravel(DOOR) })
	-- He never walks, and may be too far away to be there on this machine
	local mossX, mossY = MapLayout.At(WorldConfig.OldMoss.Position.X, WorldConfig.OldMoss.Position.Z)
	sign({ Id = MOSS, X = mossX, Y = mossY, Look = "Moss", Icon = "Golem" })
	for _, id in ids do
		local place = DiscoveryConfig[id]
		if place.Deed then
			continue -- a rune, no place
		end
		local x, y = MapLayout.At(place.Position.X, place.Position.Z)
		if place.Waystone then
			local stone: MapView.Stone = {
				Id = id,
				Name = regionName(id),
				X = x,
				Y = y,
				Found = isFound(id),
				Star = MapGuide.HasStar(state, place.Region),
			}
			table.insert(stones, stone)
		elseif isFound(id) then
			sign({ Id = id, X = x, Y = y, Look = "Place", Icon = id, Go = canTravel(id) })
		elseif known[place.Region] then
			sign({ Id = id, X = x, Y = y, Look = "Unknown", Icon = "" })
		end
	end
	-- The little kingdoms, once this town trades (TRADE.md) or has been there
	for _, id in realms do
		local x, y = MapLayout.At(RealmConfig.Realms[id].X, RealmConfig.Realms[id].Z)
		sign({ Id = id, X = x, Y = y, Look = "Place", Icon = "Castle", Go = canTravel(id) })
	end
	for index, gather in WorldConfig.Gathers do
		local at = Land.RegionAt(gather.At.X, gather.At.Z)
		if at and known[at] then
			local x, y = MapLayout.At(gather.At.X, gather.At.Z)
			local color = GoodsConfig[gather.Good].Color
			sign({ Id = `Gather{index}`, X = x, Y = y, Look = "Good", Icon = "", Color = color })
		end
	end
	-- Deeds are always there, faintly: what there is to do should not be a secret
	for _, deed in DeedConfig.List do
		local first = deed.Steps[1]
		local x, y = MapLayout.At(first.X, first.Z)
		local going = seen.Going == deed.Id
		local paysMore = DeedConfig.RegionOf[deed.Id] == double
		sign({
			Id = deed.Id,
			X = x,
			Y = y,
			Look = "Deed",
			Icon = "",
			Color = if isCooling(deed.Id) and not going
				then Color3.fromRGB(163, 146, 128)
				elseif paysMore then GOLD
				else nil,
			Faint = not going and not paysMore,
		})
	end
	view.SetSigns(stones, signs)
end

local function describe(id: string): (string, string)
	if id == DOOR then
		return "The Deep", "The stair down into the dark. Ore and gems are there, and things with teeth."
	elseif id == MOSS then
		return WorldConfig.OldMoss.Name,
			"A giant with a town of his own. Stand still beside him and he builds a bridge."
	end
	local realm = RealmConfig.Realms[id]
	if realm then
		local state = mine()
		local shut = if state then Trade.Shut(state, id) else nil
		return realm.Name, `{TradeConfig.Markets[id].Text} {shut or "Your caravans can go there."}`
	end
	local index = tonumber(string.match(id, "^Gather(%d+)$"))
	local gather = if index then WorldConfig.Gathers[index] else nil
	if gather then
		local good = GoodsConfig[gather.Good].Name
		return good, `Stand still there and your people pick up {string.lower(good)}.`
	end
	local deed = DeedConfig.Deeds[id]
	if deed then
		return deed.Name, `{deed.Hint} {MapGuide.DeedText(deed, seen, os.clock(), momentNow())}`
	end
	local place = DiscoveryConfig[id]
	if isFound(id) then
		return place.Name, place.Story
	end
	return "Something is hidden here", place.Hint
end

-- The region something on the map lies in.
local function regionOf(id: string): string?
	local at: Vector3? = nil
	local index = tonumber(string.match(id, "^Gather(%d+)$"))
	if id == DOOR then
		at = DeepConfig.Door.Position
	elseif id == MOSS then
		at = WorldConfig.OldMoss.Position
	elseif index and WorldConfig.Gathers[index] then
		at = WorldConfig.Gathers[index].At
	elseif RealmConfig.Realms[id] then
		return RealmConfig.Realms[id].Region
	elseif DeedConfig.Deeds[id] then
		return DeedConfig.RegionOf[id]
	elseif DiscoveryConfig[id] then
		return DiscoveryConfig[id].Region
	end
	return if at then Land.RegionAt(at.X, at.Z) else nil
end

-- What still keeps the golem from something on the map, "Frostcrown opens when 52 people live on you.", or nil.
local function shutBy(id: string): string?
	local state = mine()
	local place = regionOf(id)
	local step = if id == DOOR then Unlocks.Step("Deep") elseif place then Unlocks.OfRegion(place) else nil
	return if state and step then Unlocks.Refusal(state, step.Id) else nil
end

local ABOUT, ABOUT_SHORT = "About the region", "Region"

-- Everything about a region, a page at a time.
local function regionCard(id: string)
	local width, height, size = view.CardRoom()
	local pieces = MapGuide.Pieces(id, mine(), seen, os.clock(), momentNow())
	local pages = MapGuide.Pages(pieces, width, height, size)
	page = if page > #pages then 1 else page
	view.SetCard({
		Name = RegionConfig.Regions[id :: RegionConfig.RegionId].Name,
		Text = pages[page] or "",
		CanGo = false,
		More = if #pages > 1 then `More  {page}/{#pages}` else nil,
		Walk = walkKey(),
	}, nil)
end

-- What the key to travel says, and whether it can be pressed.
local function goKey(): (string, boolean)
	local left = readyAt - os.clock()
	if asked then
		return "...", false
	end
	return if left > 0 then `In {math.ceil(left)} s` else "Jump", left <= 0
end

local function refreshCard()
	local id = chosen
	if id == nil then
		if looked then
			local name, text = describe(looked)
			local shut = shutBy(looked)
			if shut then
				text = if looked == DOOR then `{shut} {text}` else shut
			end
			local inRegions = regionOf(looked) ~= nil
			if destination() == nil then
				if Destinations.Sites[looked] and not isFound(looked) and shut == nil then
					text ..= " Go there once, and you can travel back."
				end
				local walk = walkKey()
				view.SetCard({
					Name = name,
					Text = text,
					CanGo = false,
					More = if not inRegions then nil elseif walk then ABOUT_SHORT else ABOUT,
					Walk = walk,
				}, nil)
				return
			end
			local go, ready = goKey()
			view.SetCard({
				Name = name,
				Text = text,
				Go = go,
				CanGo = ready,
				More = if inRegions then ABOUT_SHORT else nil,
				Walk = walkKey(),
			}, nil)
			return
		elseif about then
			regionCard(about)
			return
		end
		local walker: any = controllers.WalkController
		local walking = if walker ~= nil then walker.Now() else nil
		if walking then
			view.SetCard({
				Name = `Walking to {walking.Name}`,
				Text = `{walker.LeftText()}. Your golem goes by itself. Move it by hand, and it is yours again.`,
				CanGo = false,
				Walk = "Stop",
			}, nil)
			return
		end
		local any = false
		for other in Destinations.Places do
			any = any or canTravel(other)
		end
		view.SetCard({
			Name = "Where to?",
			Text = if any
				then "Tap the land or a sign, and your golem can walk there by itself. Places that glow are only a jump away."
				else "Tap the land, and your golem can walk there by itself. Look for a tall stone with a light: once found, you can jump back to it.",
			CanGo = false,
		}, nil)
		return
	end
	local place = DiscoveryConfig[id]
	if not isFound(id) then
		local walk = walkKey()
		local shut = shutBy(id)
		view.SetCard({
			Name = if shut then regionName(id) else "Not found yet",
			Text = shut or place.Hint,
			CanGo = false,
			More = if walk then ABOUT_SHORT else ABOUT,
			Walk = walk,
		}, id)
		return
	end
	local go, ready = goKey()
	view.SetCard({
		Name = `Travel to {regionName(id)}?`,
		Text = RegionConfig.Regions[place.Region].Text,
		Go = go,
		CanGo = ready,
		More = ABOUT_SHORT,
		Walk = walkKey(),
	}, id)
end

local function refreshSub()
	local now = message
	if now and os.clock() < now.Until then
		view.SetSub(now.Text, now.Tone)
		return
	end
	message = nil
	if not drawn then
		view.SetSub("Drawing the map...", "Info")
		return
	end
	local moment = momentNow()
	if moment and moment.Running and not view.HasBanner() then
		view.SetSub(MapGuide.MomentShort(moment), "Good")
		return
	end
	local here = hereNow()
	local id = if here then Land.RegionAt(here.X, here.Z) else nil
	view.SetSub(if id then `You are in {RegionConfig.Regions[id].Name}.` else "You are out at sea.", "Info")
end

-- The same mist that stands at the edge of shut land in the world
local misty = ""
local function refreshMist()
	local state = mine()
	if state == nil then
		return
	end
	local shut: { [string]: boolean } = {}
	local what = ""
	for _, id in MapGuide.Regions do
		if not Unlocks.IsRegionOpen(state, id) then
			shut[id] = true
			what ..= id .. " "
		end
	end
	if what ~= misty then
		misty = what
		view.SetMist(if what == ""
			then {}
			else MapLayout.Mist(function(id: string): boolean
				return shut[id] == true
			end))
	end
end

-- The banner over the card, and circles on the land: where the moment is, and which region the card is about.
local function refreshMoment()
	local moment = momentNow()
	local glows: { MapView.Glow } = {}
	local function circle(id: string, share: number, look: "Moment" | "Next" | "Chosen")
		local place = RegionConfig.Regions[id :: RegionConfig.RegionId]
		if place then
			table.insert(glows, {
				Name = look,
				At = MapLayout.Circle(place.X, place.Z, place.Radius * share),
				Look = look,
			})
		end
	end
	if moment then
		view.SetMoment(MapGuide.MomentText(moment), moment.Running)
		circle(moment.Region, 0.5, if moment.Running then "Moment" else "Next")
	else
		view.SetMoment(nil, false)
	end
	if about then
		circle(about, 0.62, "Chosen")
	end
	view.SetGlows(glows)
end

-- Everybody -------------------------------------------------------------------------------------------------------------

local function refreshWalkers()
	local list: { MapView.Walker } = {}
	local function add(id: number, name: string, at: CFrame, look: "Me" | "Player")
		-- Who is in the Deep or on Battle Isle is not on this map
		if at.Y > CLIENT.RegionLift or not Land.IsInside(at.X, at.Z) then
			return
		end
		local x, y = MapLayout.At(at.X, at.Z)
		local way = at.LookVector
		local turn = math.deg(math.atan2(way.Z, way.X))
		table.insert(list, { Id = id, Name = name, X = x, Y = y, Look = look, Turn = turn })
	end
	for _, other in Players:GetPlayers() do
		local character = other.Character
		if other ~= player and character and character.PrimaryPart then
			add(other.UserId, other.DisplayName, character:GetPivot(), "Player")
		end
	end
	local here = hereNow()
	if here then
		add(player.UserId, player.DisplayName, here, "Me")
	end
	view.SetWalkers(list)
end

-- The way ahead of a golem that walks by itself, and a flag at its end or at the spot that was tapped --------------------

local DOT = 90 -- studs between two dots
local dots: { MapView.Dot } = {}
local dotted: any = nil
local function refreshWay()
	local walker: any = controllers.WalkController
	local walk = if walker ~= nil then walker.Now() else nil
	local track: WalkRoute.Track? = if walk then walk.Track else nil
	if track ~= dotted then
		dotted, dots = track, {}
		if track then
			for along = DOT / 2, track.Length - DOT / 2, DOT do
				local x, y = MapLayout.At(WalkRoute.At(track, along))
				table.insert(dots, { X = x, Y = y, Along = along })
			end
		end
	end
	view.SetWay(dots, if walk then walk.Along else 0)
	local at: { number }? = if about then spot elseif walk and not (chosen or looked) then { walk.X, walk.Z } else nil
	if at then
		local x, y = MapLayout.At(at[1], at[2])
		view.SetFlag({ X = x, Y = y })
	else
		view.SetFlag(nil)
	end
end

-- Opening and closing ---------------------------------------------------------------------------------------------------

local function focus()
	GuiService.SelectedObject = if open and Screen.Input() == "Gamepad" then view.First(chosen) else nil
end

local function refresh()
	local wait = asked
	if wait and os.clock() > wait.Until then
		asked = nil
	end
	refreshSigns()
	refreshMist()
	refreshCard()
	refreshMoment()
	refreshSub()
	refreshWalkers()
	refreshWay()
end

local function refreshKey()
	key.SetVisible(not covered and not away())
end

-- The land is measured and drawn in small bites, so that no frame gets long.
local function draw()
	if drawing then
		return
	end
	drawing = true
	if view.Paint() then
		drawn = true
		return
	end
	local begun = os.clock()
	local tiles = MapLayout.Tiles(function()
		if os.clock() - begun > TravelConfig.Map.BudgetSeconds then
			task.wait()
			begun = os.clock()
		end
	end)
	local bite = TravelConfig.Map.TilesPerFrame
	for from = 1, #tiles, bite do
		view.AddTiles(tiles, from, from + bite - 1)
		task.wait()
	end
	view.AddLines(MapLayout.Rivers(), TravelConfig.Map.Colors.Shoal, TravelConfig.Map.RiverStuds)
	view.AddLines(MapLayout.Roads(), TravelConfig.Map.Road, TravelConfig.Map.RoadStuds)
	drawn = true
end

function MapController.IsOpen(): boolean
	return open
end

-- Whether a region's name stands over the world.
function MapController.IsSaying(): boolean
	return region.IsShown()
end

function MapController.Close()
	if open then
		open = false
		message = nil
		asked = nil
		view.SetOpen(false)
		focus()
		refreshKey()
	end
end

function MapController.Open()
	if open or covered or mine() == nil or controllers.TownStore.IsFighting() then
		return
	end
	local build, hud = controllers.BuildController, controllers.HudController
	if (build and build.IsOpen()) or (hud and not hud.CloseSheets()) then
		return
	end
	open = true
	chosen, looked, about, page, spot = nil, nil, nil, 1, nil
	region.Hide()
	refresh()
	view.SetOpen(true)
	focus()
	refreshKey()
	task.spawn(draw)
end

local function toggle()
	if open then
		MapController.Close()
	else
		MapController.Open()
	end
end

local function go()
	local id = destination()
	if id == nil or asked or os.clock() < readyAt then
		return
	end
	asked = { Id = id, Until = os.clock() + ANSWER_SECONDS }
	Remotes.FireServer("Travel", id)
	Feel.Buzz("Place")
	refreshCard()
end

-- The key to walk, or to stop walking.
local function walk()
	local name, x, z = walkGoal()
	local walker = controllers.WalkController
	if name then
		Feel.Buzz("Place")
		walker.Go(name, x, z)
		MapController.Close()
	elseif walker and not (chosen or looked or about) then
		walker.Stop()
		refresh()
	end
end

-- The jump --------------------------------------------------------------------------------------------------------------

local function uncover(mineJump: number, after: number)
	task.wait(after)
	if jump ~= mineJump or not covered then
		return
	end
	curtain.Fade()
	covered = false
	task.wait(CLIENT.FadeOut)
	if jump == mineJump then
		curtain.Hide()
	end
	refreshKey()
end

-- Tells the camera where the golem goes, for the first look at the place.
local function bindCamera(place: Vector3?)
	local camera: any = controllers.CameraController
	if camera ~= nil then
		camera.Bound(place)
	end
end

local function onTravelled(step: string, id: string)
	asked = nil
	if step == "Go" and Destinations.Places[id] then
		jump += 1
		covered = true
		bindCamera(Destinations.Places[id].Position)
		local walker: any = controllers.WalkController
		if walker ~= nil then
			walker.Stop()
		end
		MapController.Close()
		curtain.Close(`Off to {placeName(id)}...`)
		refreshKey()
		uncover(jump, CLIENT.MostCovered)
	elseif step == "There" then
		readyAt = os.clock() + TravelConfig.Cooldown
		uncover(jump, CLIENT.Settle)
		local thisJump = jump
		task.delay(CLIENT.BoundSeconds, function()
			if jump == thisJump then
				bindCamera(nil) -- the next jump may be to a fight
			end
		end)
	elseif step == "Stay" then
		bindCamera(nil)
		uncover(jump, 0)
	end
end

-- Regions ----------------------------------------------------------------------------------------------------------------

local inRegion: string? = nil
local nextRegion: string? = nil
local nextSince = 0
local toldAt: { [string]: number } = {}

local function lookForRegion()
	if open or covered or busy() then
		return -- told afterwards, if one is somewhere else then
	end
	local here = hereNow()
	if here == nil or here.Y > CLIENT.RegionLift then
		return
	end
	local id: string? = Land.RegionAt(here.X, here.Z)
	local now = os.clock()
	if id == nil or id == inRegion then
		nextRegion = nil
		return
	elseif id ~= nextRegion then
		nextRegion, nextSince = id, now
		return
	elseif now - nextSince < CLIENT.RegionSure then
		return
	end
	local first = inRegion == nil
	inRegion = id
	nextRegion = nil
	-- Nobody walks into the place where they wake up
	if not first and now - (toldAt[id] or -math.huge) >= CLIENT.RegionPause then
		local place = RegionConfig.Regions[id :: RegionConfig.RegionId]
		task.spawn(region.Show, place.Name, place.Text, CLIENT.RegionSeconds)
	end
	toldAt[id] = now
end

-- Start ------------------------------------------------------------------------------------------------------------------

function MapController:Init(loaded: { [string]: any })
	controllers = loaded
	-- Under the HUD's sheets, so that they cover the key
	local low = Screen.Mount("TownMapKey", 4, function(width: number, height: number, input: Screen.Input)
		local touch = input == "Touch"
		key.Apply(MapLayout.Key(width, height, touch), KEY_NAMES[input])
		region.Apply(MapLayout.Region(width, height, touch))
	end)
	local made: any = MapView.Key(low.Root, toggle)
	made.SetVisible(false)
	key = made
	region = MapView.Region(low.Root)
	local sheet = Screen.Mount("TownMap", 9, function(width: number, height: number)
		view.Apply(width, height)
		if open then
			refresh() -- the card's pages and the moment's place follow the sheet
		end
	end)
	view = MapView.new(sheet.Root, {
		Close = MapController.Close,
		Stone = function(id: string)
			chosen, looked, about = id, nil, nil
			refreshCard()
			refreshMoment()
			focus()
		end,
		Look = function(x: number, y: number)
			chosen, looked = nil, view.SignAt(x, y)
			local before = about
			local wx, wz = MapLayout.World(x, y)
			about = if looked then nil else Land.RegionAt(wx, wz)
			spot = { wx, wz }
			page = if about == before then page else 1
			refreshCard()
			refreshMoment()
			refreshWay()
		end,
		Sign = function(id: string)
			chosen, looked, about = nil, id, nil
			refreshCard()
			refreshMoment()
			focus()
		end,
		Go = go,
		Walk = walk,
		More = function()
			local thing = chosen or looked
			if thing then
				-- From a sign or a stone to all of its region
				spot = WalkTargets.Of(thing)
				chosen, looked, about, page = nil, nil, regionOf(thing), 0
				refreshMoment()
				refreshWay()
			end
			page += 1
			Feel.Buzz("Place")
			refreshCard()
		end,
	})
	curtain = MapView.Curtain(Screen.Mount("TownTravel", 30, function() end).Root)
end

function MapController:Start()
	local function blocked()
		if busy() then
			MapController.Close()
			region.Hide()
		end
		refreshKey()
	end
	local build: any, battle: any, deep: any =
		controllers.BuildController, controllers.BattleController, controllers.DeepController
	if build then
		build.Opened:Connect(blocked)
		build.Closed:Connect(blocked)
	end
	if battle then
		battle.Changed:Connect(blocked)
	end
	if controllers.ModeController then
		controllers.ModeController.Changed:Connect(blocked)
	end
	if deep then
		deep.Changed:Connect(blocked)
	end
	controllers.TownStore.Changed:Connect(function(townId: number)
		if townId == player.UserId then
			if open then
				refresh()
			end
			refreshKey()
		end
	end)
	Remotes.OnClientEvent("Travelled", onTravelled)
	-- Which deed goes on and which ones rest: the same message that DeedController shows
	Remotes.OnClientEvent(
		"Deed",
		function(id: unknown, _step: unknown, _share: unknown, state: unknown, seconds: unknown)
			local deed = if type(id) == "string" then DeedConfig.Deeds[id] else nil
			if deed == nil then
				return
			end
			if state == "Done" then
				seen.Until[deed.Id] = os.clock() + math.max(deed.Again, DeedConfig.CooldownFloor)
			elseif state == "Dropped" then
				seen.Until[deed.Id] = os.clock() + DeedConfig.RetrySeconds
			elseif state == "Resting" then
				seen.Until[deed.Id] = os.clock() + (if type(seconds) == "number" then seconds else 0)
				return
			end
			seen.Going = if state == "Done" or state == "Dropped" or state == "Passed" then nil else deed.Id
			if open then
				refresh()
			end
		end
	)
	Remotes.OnClientEvent("Notify", function(text: string, tone: string)
		-- The HUD's own message lies under the map
		if open then
			local kind: MapView.Tone = if tone == "Good" or tone == "Bad" then tone else "Info"
			message = { Text = text, Tone = kind, Until = os.clock() + CLIENT.MessageSeconds }
			asked = nil
			refresh()
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		local code = input.KeyCode
		if open and code == Enum.KeyCode.ButtonB then
			if (chosen or looked or about) and Screen.Input() == "Gamepad" then
				local before = chosen or looked
				chosen, looked, about = nil, nil, nil
				refreshCard()
				refreshMoment()
				GuiService.SelectedObject = view.First(before)
			else
				MapController.Close()
			end
		elseif code == Enum.KeyCode.N or code == Enum.KeyCode.ButtonL1 then
			-- With a sheet of the HUD open L1 turns its pages; on Battle Isle and underground it may be a move
			if open or (not processed and not busy()) then
				toggle()
			end
		end
	end)
	task.delay(TravelConfig.Map.StartAfter, draw)
	local refreshAt, regionAt = 0, 0
	while true do
		task.wait(CLIENT.MoveSeconds)
		local now = os.clock()
		if open then
			if busy() then
				MapController.Close()
			else
				refreshWalkers()
				refreshWay()
				if now > refreshAt then
					refreshAt = now + 0.5
					refresh()
				end
			end
		end
		if now > regionAt then
			regionAt = now + 0.3
			refreshKey()
			lookForRegion()
			if busy() then
				region.Hide()
			end
		end
	end
end

return MapController
