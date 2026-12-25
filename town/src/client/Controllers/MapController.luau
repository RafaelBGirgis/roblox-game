--!strict
-- The map of the world on this player's side: draws the land once, knows what the town has found, asks the server to
-- travel, covers the jump, and says the name of a region one walks into. The rules of travelling are in TravelService.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)
local DiscoveryConfig = require(Shared.Config.DiscoveryConfig)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local Land = require(Shared.World.Land)
local RegionConfig = require(Shared.Config.RegionConfig)
local Remotes = require(Shared.Remotes)
local TravelConfig = require(Shared.Config.TravelConfig)
local WorldConfig = require(Shared.Config.WorldConfig)

local Ui = script.Parent.Parent:WaitForChild("Ui")
local Feel = require(Ui.Feel)
local MapLayout = require(Ui.MapLayout)
local MapView = require(Ui.MapView)
local Screen = require(Ui.Screen)

local CLIENT = TravelConfig.Client
local ANSWER_SECONDS = 3 -- how long the key waits for the server
local DOOR = "DeepDoor"
local MOSS = "OldMoss"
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
	local character = player.Character
	if character == nil or character.PrimaryPart == nil then
		return nil
	end
	return character:GetPivot()
end

-- What wants the whole screen, or has no use for a map of the island.
local function busy(): boolean
	local store: any, build: any, hud: any =
		controllers.TownStore, controllers.BuildController, controllers.HudController
	if mine() == nil or store.IsFighting() then -- which is true in the Deep as well
		return true
	end
	return (build and build.IsOpen()) or (hud and hud.IsSheetOpen()) or false
end

local function isFound(id: string): boolean
	local state = mine()
	return if state then state.Discoveries[id] == true else false
end

local function regionName(id: string): string
	return RegionConfig.Regions[DiscoveryConfig[id].Region].Name
end

-- Signs ----------------------------------------------------------------------------------------------------------------

local function refreshSigns()
	local state = mine()
	if state == nil then
		return
	end
	local found: { string } = {}
	for id, is in state.Discoveries or {} do
		if is and DiscoveryConfig[id] then
			table.insert(found, id)
		end
	end
	table.sort(found)
	local what = "signs " .. table.concat(found, " ")
	if what == shownSigns then
		return
	end
	shownSigns = what

	local known: { [string]: boolean } = {}
	for _, id in found do
		if DiscoveryConfig[id].Waystone then
			known[DiscoveryConfig[id].Region] = true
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
		table.insert(signs, new)
	end
	local doorX, doorY = MapLayout.At(DeepConfig.Door.Position.X, DeepConfig.Door.Position.Z)
	sign({ Id = DOOR, X = doorX, Y = doorY, Look = "Door", Icon = "Deep" })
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
			local stone: MapView.Stone = { Id = id, Name = regionName(id), X = x, Y = y, Found = isFound(id) }
			table.insert(stones, stone)
		elseif isFound(id) then
			sign({ Id = id, X = x, Y = y, Look = "Place", Icon = id })
		elseif known[place.Region] then
			sign({ Id = id, X = x, Y = y, Look = "Unknown", Icon = "" })
		end
	end
	for index, gather in WorldConfig.Gathers do
		local at = Land.RegionAt(gather.At.X, gather.At.Z)
		if at and known[at] then
			local x, y = MapLayout.At(gather.At.X, gather.At.Z)
			local color = GoodsConfig[gather.Good].Color
			sign({ Id = `Gather{index}`, X = x, Y = y, Look = "Good", Icon = "", Color = color })
		end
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
	local index = tonumber(string.match(id, "^Gather(%d+)$"))
	local gather = if index then WorldConfig.Gathers[index] else nil
	if gather then
		local good = GoodsConfig[gather.Good].Name
		return good, `Stand still there and your people pick up {string.lower(good)}.`
	end
	local place = DiscoveryConfig[id]
	if isFound(id) then
		return place.Name, place.Story
	end
	return "Something is hidden here", place.Hint
end

local function refreshCard()
	local id = chosen
	if id == nil then
		if looked then
			local name, text = describe(looked)
			view.SetCard({ Name = name, Text = text, CanGo = false }, nil)
			return
		end
		local any = false
		for other, place in DiscoveryConfig do
			any = any or (place.Waystone == true and isFound(other))
		end
		view.SetCard({
			Name = "Where to?",
			Text = if any
				then "Choose a glowing stone to travel there."
				else "Find a tall stone with a light in it. Then you can travel back to it from here.",
			CanGo = false,
		}, nil)
		return
	end
	local place = DiscoveryConfig[id]
	if not isFound(id) then
		view.SetCard({ Name = "Not found yet", Text = place.Hint, CanGo = false }, id)
		return
	end
	local left = readyAt - os.clock()
	local waiting = asked ~= nil
	view.SetCard({
		Name = `Travel to {regionName(id)}?`,
		Text = RegionConfig.Regions[place.Region].Text,
		Go = if waiting then "..." elseif left > 0 then `In {math.ceil(left)} s` else "Go!",
		CanGo = not waiting and left <= 0,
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
	local here = hereNow()
	local id = if here then Land.RegionAt(here.X, here.Z) else nil
	view.SetSub(if id then `You are in {RegionConfig.Regions[id].Name}.` else "You are out at sea.", "Info")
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
	refreshCard()
	refreshSub()
	refreshWalkers()
end

local function refreshKey()
	key.SetVisible(not open and not covered and not busy())
end

-- The land is measured and drawn in small bites, so that no frame gets long.
local function draw()
	if drawing then
		return
	end
	drawing = true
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
	chosen, looked = nil, nil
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
	local id = chosen
	if id == nil or not isFound(id) or asked or os.clock() < readyAt then
		return
	end
	asked = { Id = id, Until = os.clock() + ANSWER_SECONDS }
	Remotes.FireServer("Travel", id)
	Feel.Buzz("Place")
	refreshCard()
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

local function onTravelled(step: string, id: string)
	asked = nil
	if step == "Go" and DiscoveryConfig[id] then
		jump += 1
		covered = true
		MapController.Close()
		curtain.Close(`Off to {regionName(id)}...`)
		refreshKey()
		uncover(jump, CLIENT.MostCovered)
	elseif step == "There" then
		readyAt = os.clock() + TravelConfig.Cooldown
		uncover(jump, CLIENT.Settle)
	elseif step == "Stay" then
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
	end)
	view = MapView.new(sheet.Root, {
		Close = MapController.Close,
		Stone = function(id: string)
			chosen, looked = id, nil
			refreshCard()
			focus()
		end,
		Look = function(x: number, y: number)
			chosen, looked = nil, view.SignAt(x, y)
			refreshCard()
		end,
		Go = go,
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
			if chosen and Screen.Input() == "Gamepad" then
				local before = chosen
				chosen = nil
				refreshCard()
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
