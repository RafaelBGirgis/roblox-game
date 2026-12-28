-- The map of the world without Roblox: the real controller, view and land against a pretend server, from the smallest
-- phone to a big monitor. Checks that everything fits, that the map's key stands clear of the HUD, and every tap.
--   lune run tests/map_ui.luau                  # the checks
--   lune run tests/map_ui.luau /tmp/map.json    # and pictures for: node tests/preview/ui.mjs /tmp/map.json /tmp
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Stub = require("./ui_stub")
local Loader = Stub.Loader
local Vector3, CFrame, UDim2 = roblox.Vector3, roblox.CFrame, roblox.UDim2

local out = process.args[1]
local ME = 7
local clock = 1000
local checks = 0
local function check(value: any, text: string?)
	checks += 1
	if not value then
		error(text or "failed", 2)
	end
end

-- Time stands still until wait() moves it
local threads = {}
local function run(fn, ...)
	local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
	local ok, pause = coroutine.resume(thread, ...)
	check(ok, tostring(pause))
	if coroutine.status(thread) == "suspended" then
		table.insert(threads, { Thread = thread, At = clock + (pause or 0) })
	end
end
local function wait(seconds: number)
	local goal = clock + seconds
	while clock < goal do
		clock = math.min(goal, clock + 0.05)
		for index = #threads, 1, -1 do
			local entry = threads[index]
			if entry.At <= clock + 1e-6 then
				table.remove(threads, index)
				run(entry.Thread)
			end
		end
	end
end
Loader.Environment.task = {
	wait = function(seconds)
		return coroutine.yield(seconds or 0)
	end,
	spawn = run,
	defer = run,
	delay = function(seconds, fn, ...)
		table.insert(threads, { Thread = coroutine.create(fn), At = clock + seconds })
	end,
}
Loader.Environment.os = {
	clock = function()
		return clock
	end,
}
Loader.Environment.warn = function(text)
	error(text)
end

local input, focusOf = "Touch", Stub.Services.GuiService
local began = Stub.Signal()
Stub.Services.UserInputService = { InputBegan = began }
local body = { At = CFrame.new(0, 12, 0) }
local character = {
	PrimaryPart = {},
	GetPivot = function()
		return body.At
	end,
}
local me = { UserId = ME, DisplayName = "Me", Character = character }
local friend = {
	UserId = 8,
	DisplayName = "Pebbles",
	Character = {
		PrimaryPart = {},
		GetPivot = function()
			return CFrame.new(-900, 20, 1500)
		end,
	},
}
Stub.Services.Players = {
	LocalPlayer = me,
	GetPlayers = function()
		return { me, friend }
	end,
}

local mounts = {}
local shots = {}
local dump = require("./preview/ui_dump")(Stub)
Loader.Replace("src/client/Ui/Screen.luau", {
	Input = function()
		return input
	end,
	Mount = function(name, order, onLayout)
		local root = Stub.New("Frame")
		root.BackgroundTransparency = 1
		root.Size = UDim2.fromScale(1, 1)
		mounts[name] = { Root = root, Order = order, Layout = onLayout }
		return mounts[name]
	end,
})
Loader.Replace("src/client/Ui/Feel.luau", { Buzz = function() end })
local heard, asked = {}, {}
Loader.Replace("src/shared/Remotes.luau", {
	OnClientEvent = function(name, fn)
		heard[name] = function(...)
			run(fn, ...) -- each in its own thread, as in Roblox
		end
	end,
	FireServer = function(name, ...)
		table.insert(asked, { name, ... })
	end,
})

local Controller = Loader.Require("src/client/Controllers/MapController.luau")
local MapLayout = Loader.Require("src/client/Ui/MapLayout.luau")
local CityLayout = Loader.Require("src/client/Ui/CityLayout.luau")
local DeepLayout = Loader.Require("src/client/Ui/DeepLayout.luau")
local Discoveries = Loader.Require("src/shared/Config/DiscoveryConfig.luau")
local Regions = Loader.Require("src/shared/Config/RegionConfig.luau").Regions
local Config = Loader.Require("src/shared/Config/TravelConfig.luau")

local town: any, fighting, building, sheet = nil, false, false, false
local momentNow: () -> any = function()
	return nil
end
local changed, opened, closed = Stub.Signal(), Stub.Signal(), Stub.Signal()
local function push()
	changed:Fire(ME, town)
end
local walk: any = nil -- what the golem walks by itself
local walks = {}
Controller:Init({
	WalkController = {
		Now = function()
			return walk
		end,
		Go = function(name, x, z)
			table.insert(walks, { Name = name, X = x, Z = z })
		end,
		Stop = function()
			walk = nil
		end,
		LeftText = function()
			return "2 min left"
		end,
	},
	TownStore = {
		Changed = changed,
		Mine = function()
			return town
		end,
		IsFighting = function()
			return fighting
		end,
		Golem = function()
			return me.Character
		end,
	},
	BuildController = {
		Opened = opened,
		Closed = closed,
		IsOpen = function()
			return building
		end,
	},
	HudController = {
		IsSheetOpen = function()
			return sheet
		end,
		CloseSheets = function()
			sheet = false
			return true
		end,
	},
	BattleController = { Changed = Stub.Signal() },
	DeepController = { Changed = Stub.Signal() },
	-- Written by somebody else at the same time: it may answer, answer nonsense, or fail
	MomentController = {
		Now = function()
			return momentNow()
		end,
	},
})

local W, H = 740, 302
local function resize(w: number, h: number)
	W, H = w, h
	for _, mount in mounts do
		mount.Layout(w, h, input, mount)
	end
end
local function rects(name: string)
	return Stub.Rects(mounts[name].Root, W, H)
end
local function find(mount: string, name: string)
	for _, item in rects(mount) do
		if item.Object.Name == name then
			return item
		end
	end
	return nil
end
local function tap(name: string)
	local item = find("TownMap", name)
	check(item, `no {name} to tap`)
	Stub.Tap(item.Object)
end
-- The card's words are always there while the map is open: found once, as looking through the whole map takes long
local kept: { [string]: any } = {}
local function text(name: string): string
	if kept[name] then
		return kept[name].Text
	end
	local item = find("TownMap", name)
	if item and (name == "CardName" or name == "CardText") then
		kept[name] = item.Object
	end
	return if item then item.Object.Text else ""
end
local function press(code: string, processed: boolean?)
	began:Fire({ KeyCode = roblox.Enum.KeyCode[code] }, processed == true)
end
local function hasKey(): boolean
	return find("TownMapKey", "MapKey") ~= nil
end
local function overlaps(a, b): boolean
	return a.X < b.X + b.W - 0.6 and b.X < a.X + a.W - 0.6 and a.Y < b.Y + b.H - 0.6 and b.Y < a.Y + a.H - 0.6
end

resize(740, 302)
run(Controller.Start, Controller)
wait(1)
check(not hasKey(), "a key before there is a town")
Controller.Open()
check(not Controller.IsOpen(), "opened without a town")
town = { Discoveries = {}, MostPeople = 1000, Totals = {}, Trade = { Caravans = {}, Realms = {} } }
push()
check(hasKey(), "no key")
wait(2)
check(find("TownMapKey", "Region") == nil, "nobody walks into the place where they wake up")

-- Nothing found yet: all stones grey, and no riddles
Controller.Open()
check(Controller.IsOpen() and hasKey(), "did not open, or the key does not wait under it like the others")
check(string.find(text("CardText"), "tall stone"), "no hint what to look for")
tap("WayElderwood")
check(text("CardName") == "Not found yet" and find("TownMap", "Go") == nil, "a stone nobody has found")
check(find("TownMap", "OldBoot") == nil, "a riddle in a region without its stone")
check(find("TownMap", "Gather1") == nil, "goods in a region without its stone")

-- A click on the land tells about what is near it
town.Discoveries = { WayHome = true, WayElderwood = true, TeaTable = true }
push()
check(find("TownMap", "TeaTable") and find("TownMap", "HatStump") and find("TownMap", "HollowTree"), "signs missing")
check(find("TownMap", "MarbleRing") == nil, "a riddle in a region without its stone")
local map = find("TownMap", "Map")
local mapValues = Stub.Data[map.Object].Values
mapValues.AbsoluteSize = roblox.Vector2.new(map.W, map.H)
mapValues.AbsolutePosition = roblox.Vector2.new(map.X, map.Y)
-- The map is where it is on a screen of this size
local function aim()
	local now = find("TownMap", "Map")
	mapValues.AbsoluteSize = roblox.Vector2.new(now.W, now.H)
	mapValues.AbsolutePosition = roblox.Vector2.new(now.X, now.Y)
end
local function look(id: string)
	aim()
	local sign = find("TownMap", id)
	map.Object.Activated:Fire({ Position = Vector3.new(sign.X + sign.W / 2, sign.Y + sign.H / 2, 0) })
end
look("TeaTable")
check(text("CardText") == Discoveries.TeaTable.Story, text("CardText"))
look("HatStump")
check(text("CardText") == Discoveries.HatStump.Hint, "an unfound place should give its hint")
look("DeepDoor")
check(text("CardName") == "The Deep", text("CardName"))

look("OldMoss")
check(text("CardName") == "Old Moss", text("CardName"))

-- A tap on the land beside every sign tells about the region: all of it, a page at a time
local Guide = Loader.Require("src/client/Ui/MapGuide.luau")
local Deeds = Loader.Require("src/shared/Config/DeedConfig.luau")
local Hamlets = Loader.Require("src/shared/Config/HamletConfig.luau")
local Moments = Loader.Require("src/shared/Config/MomentConfig.luau")
local MomentRules = Loader.Require("src/shared/MomentRules.luau")
local function touch(x: number, z: number)
	local sx, sy = MapLayout.At(x, z)
	aim()
	local now = find("TownMap", "Map")
	map.Object.Activated:Fire({ Position = Vector3.new(now.X + sx * now.W, now.Y + sy * now.H, 0) })
end
-- Somewhere in the region where no sign is under the thumb
local function openRegion(id: string, bySign: boolean?)
	local at = Regions[id]
	for ring = 0, if bySign then -1 else 6 do
		for turn = 0, 7 do
			local angle = turn * math.pi / 4
			touch(at.X + math.cos(angle) * ring * 50, at.Z + math.sin(angle) * ring * 50)
			if text("CardName") == at.Name then
				return
			end
		end
	end
	-- Signs all over it: the card of any of them has a key to its region
	look(Guide.DeedsOf(id)[1].Id)
	check(text("CardName") ~= at.Name and find("TownMap", "More"), `{id}: no way from a sign to its region`)
	tap("More")
	check(text("CardName") == at.Name, `{id}: the key on a sign's card leads to {text("CardName")}`)
end
-- Every page of the card, by its key; ends on the first page again.
local function readAll(where: string): (string, number)
	local all, pages = "", 0
	local card = find("TownMap", "Card")
	-- Only the card is looked at for each page: the whole map takes long
	local function part(name: string)
		for _, item in Stub.Rects(card.Object, card.W, card.H) do
			if item.Object.Name == name then
				return item
			end
		end
		return nil
	end
	local first = part("CardText").Object.Text
	local more
	repeat
		local words = part("CardText")
		more = part("More")
		local lines = Guide.Lines(words.Object.Text, words.W, words.Object.TextSize)
		check(
			lines * words.Object.TextSize * 0.98 <= words.H + 1,
			`{where}: {lines} lines of the card do not fit in {words.H}`
		)
		check(words.Object.TextSize >= 13, `{where}: letters too small for a phone`)
		check(words.X >= 0 and words.Y >= 0 and words.X + words.W <= card.W and words.Y + words.H <= card.H, where)
		all ..= words.Object.Text .. "\n"
		pages += 1
		if more then
			check(more.W >= 44 and more.H >= 44, `{where}: the key for more is too small`)
			check(not overlaps(more, words), `{where}: words under the key for more`)
			check(
				string.find(more.Object.Face:FindFirstChild("Text").Text, `{pages}/`),
				`{where}: page {pages} not counted`
			)
			Stub.Tap(more.Object)
		end
	until not more or part("CardText").Object.Text == first or pages > 30
	check(pages <= 30, `{where}: the pages never end`)
	return (string.gsub(all, "%s+", " ")), pages
end
local function has(all: string, piece: string, where: string)
	check(string.find(all, (string.gsub(piece, "%s+", " ")), 1, true), `{where}: nothing about "{piece}" in: {all}`)
end
Controller.Close()
Controller.Open()
check(string.find(text("CardText"), "Tap the land"), "nobody says that the land can be tapped")
for _, id in Deeds.Regions do
	openRegion(id)
	check(find("TownMap", "Chosen"), `{id}: no ring around the region`)
	check(find("TownMap", "Go") == nil, `{id}: a key to travel on a region's card`)
	local all = readAll(id)
	has(all, "Good for", id)
	has(all, `Places found: {(Guide.Found(town, id))} of {#Guide.Places(id)}`, id)
	has(all, Hamlets.Hamlets[id].Name .. " is a camp", id)
	has(all, "1 more deed here", id)
	check(#Guide.DeedsOf(id) >= 3, `{id}: only {#Guide.DeedsOf(id)} deeds`)
	for _, deed in Guide.DeedsOf(id) do
		has(all, deed.Name, id)
		has(all, "Pays " .. Guide.Pay(deed, 1), id)
		check(find("TownMap", deed.Id), `{deed.Id}: no sign on the map`)
	end
	for _, place in Guide.Places(id) do
		has(all, if town.Discoveries[place] then Discoveries[place].Name else Discoveries[place].Hint, id)
	end
end
check(find("TownMap", "Star") == nil and text("StarsText") == "0 of 8", text("StarsText"))
do
	openRegion("Rest")
	local all = readAll("runes")
	has(all, "Rune of the Runner: not yours yet. Do the deed The Runner's Round", "runes")
	town.Discoveries.RuneRunner = true
	push()
	has(readAll("runes"), "Rune of the Runner: yours. Your golem walks 6% faster.", "runes")
end

-- Deeds: what they pay, and whether they can be done now
do
	local deed = Guide.DeedsOf("Fen")[1]
	openRegion("Fen")
	has(readAll("deeds"), `{deed.Name}: Pays {Guide.Pay(deed, 1)}. Can be done now.`, "deeds")
	heard.Deed(deed.Id, 1, 0.5, "Going", 30)
	has(readAll("deeds"), `{deed.Name}: Pays {Guide.Pay(deed, 1)}. You are at it now.`, "deeds")
	heard.Deed(deed.Id, #deed.Steps, 1, "Done", 0)
	has(
		readAll("deeds"),
		`{deed.Name}: Pays {Guide.Pay(deed, 1)}. Again in {math.ceil(math.max(deed.Again, 600) / 60)} min.`,
		"deeds"
	)
	local second = Guide.DeedsOf("Fen")[2]
	heard.Deed(second.Id, 1, 0, "Dropped", 0)
	has(readAll("deeds"), `{second.Name}: Pays {Guide.Pay(second, 1)}. Again in 20 s.`, "deeds")
	wait(21)
	has(readAll("deeds"), `{second.Name}: Pays {Guide.Pay(second, 1)}. Can be done now.`, "deeds")
	heard.Deed("NoSuchDeed", 1, 0, "Done", 0)
	heard.Deed(nil, nil, nil, nil, nil)
	-- The deed's own sign says the same, and how to begin
	look(deed.Id)
	check(
		text("CardName") == deed.Name and string.find(text("CardText"), deed.Hint, 1, true),
		"a deed's sign is silent"
	)
	check(string.find(text("CardText"), "Again in"), "a deed's sign does not say when")
end

-- Hamlets grow by deeds, and a region with everything found and a small town gets its gold star
town.Helped = { Fen = 4, Downs = 9 }
push()
openRegion("Fen")
has(readAll("hamlet"), "Reedwake is a village. 5 more deeds here and it grows.", "hamlet")
openRegion("Downs")
has(readAll("hamlet"), "Breathlee is a small town, as big as it gets.", "hamlet")
check(find("TownMap", "Star") == nil and not Guide.HasStar(town, "Downs"), "a star without every place")
for _, place in Guide.Places("Downs") do
	town.Discoveries[place] = true
end
town.Helped.Junk = "many"
push()
check(text("StarsText") == "1 of 8", text("StarsText"))
check(string.find(find("TownMap", "Star").Path, "/Stones/WayDowns/Star$"), "the star is not on its region")
has(readAll("star"), "Gold star!", "star")
for _, place in Guide.Places("Downs") do
	town.Discoveries[place] = nil
end
town.Helped = nil
push()
check(find("TownMap", "Star") == nil and text("StarsText") == "0 of 8", "the star stays")

-- The moment that is on or comes next: a banner, and a glow on its region. Whatever the other side says.
resize(844, 390)
check(find("TownMap", "Moment") == nil and find("TownMap", "Next") == nil, "a moment out of nothing")
local whenOn = Moments.First + Moments.Every + 30 -- the second one
momentNow = function()
	return MomentRules.At(whenOn)
end
wait(0.6)
local second = Moments.Moments[2]
check(string.find(text("MomentText"), "Now: " .. second.Name, 1, true), text("MomentText"))
check(string.find(text("MomentText"), "pay double for 2:00", 1, true), text("MomentText"))
do
	local glow, at = find("TownMap", "Moment"), Regions[second.Region]
	local land = find("TownMap", "Map")
	local sx, sy = MapLayout.At(at.X, at.Z)
	check(string.find(glow.Path, "/Glows/Moment$"), "no glow on the land")
	check(math.abs(glow.X + glow.W / 2 - land.X - sx * land.W) < 1, "the glow is beside its region")
	check(math.abs(glow.Y + glow.H / 2 - land.Y - sy * land.H) < 1, "the glow is over or under its region")
	check(math.abs(glow.W - glow.H) < 2 and glow.W >= 20, `the glow is no circle: {glow.W} x {glow.H}`)
	openRegion(second.Region)
	local deed = Guide.DeedsOf(second.Region)[3]
	local all = readAll("moment")
	has(all, `{second.Name}: deeds pay double`, "moment")
	has(all, `{deed.Name}: Pays {Guide.Pay(deed, 2)} (double now).`, "moment")
end
momentNow = function()
	return MomentRules.At(whenOn + Moments.Long)
end
wait(0.6)
check(string.find(text("MomentText"), "Next: " .. Moments.Moments[3].Name, 1, true), text("MomentText"))
check(
	find("TownMap", "Next") and find("TownMap", "Moment").Path == "/Shade/Panel/Moment",
	"what comes next should not glow as if it were on"
)
for _, nonsense in { 7, "soon", {}, { Moment = { Region = "Atlantis", Name = 3 } }, { Next = { Region = 5 } } } do
	momentNow = function()
		return nonsense
	end
	wait(0.6)
	check(find("TownMap", "Moment") == nil and find("TownMap", "Next") == nil, "nonsense on the banner")
end
momentNow = function()
	error("not written yet")
end
wait(0.6)
check(Controller.IsOpen() and find("TownMap", "Moment") == nil, "a broken MomentController breaks the map")
momentNow = function()
	return MomentRules.At(whenOn)
end
wait(0.6)
-- Too low for a banner: the line under the title tells it, the land still glows
resize(740, 302)
wait(0.6)
check(find("TownMap", "MomentText") == nil and string.find(text("Sub"), "Now: " .. second.Name, 1, true), text("Sub"))
check(string.find(find("TownMap", "Moment").Path, "/Glows/Moment$"), "no glow on a low phone")

-- Travelling
tap("WayElderwood")
check(find("TownMap", "Chosen") == nil, "the region's ring stays under the stone's card")
check(text("CardName") == "Travel to Elderwood?", text("CardName"))
check(find("TownMap", "Go") and find("TownMap", "More"), "a found stone needs a key to go and one to its region")
tap("More")
check(text("CardName") == "Elderwood" and find("TownMap", "Go") == nil, "no way from a stone to its region")
look("TeaTable")
tap("More")
check(text("CardName") == "Waking Meadow", "no way from a place to its region")
look("DeepDoor")
check(find("TownMap", "Go") == nil and string.find(text("CardText"), "Go there once"), "a stair nobody has been to")
tap("More")
check(text("CardName") == "Waking Meadow", "no way from the stair to its region")
look("HatStump")
check(find("TownMap", "Go") == nil, "a key to a place nobody has found")
town.Discoveries.DeepDoor, town.Discoveries.Harrowmead = true, true
push()
for _, id in { "TeaTable", "DeepDoor", "Harrowmead" } do
	look(id)
	check(find("TownMap", "Go") and find("TownMap", "More"), `{id}: found, but no key to go there`)
end
tap("Go")
check(#asked == 1 and asked[1][2] == "Harrowmead", "a kingdom should be asked for")
table.clear(asked)
heard.Travelled("Go", "Harrowmead")
check(find("TownTravel", "Words").Object.Text == "Off to Harrowmead...", "the curtain names another place")
heard.Travelled("Stay", "Harrowmead")
wait(1)
Controller.Open()
town.Discoveries.DeepDoor, town.Discoveries.Harrowmead = nil, nil
push()
tap("WayFrostcrown")
check(text("CardName") == "Not found yet", text("CardName"))
tap("More")
check(text("CardName") == "Frostcrown", "no way from a stone nobody found to its region")
tap("WayElderwood")
tap("Go")
tap("Go")
check(#asked == 1 and asked[1][1] == "Travel" and asked[1][2] == "WayElderwood", "asks once")
heard.Notify("Finish your fight first.", "Bad")
check(text("Sub") == "Finish your fight first.", "the reason is hidden")
tap("Go")
check(#asked == 2, "a refusal should not lock the key")
wait(4)
tap("Go")
check(#asked == 3, "a server that never answers should not lock the key")
heard.Travelled("Go", "WayElderwood")
check(not Controller.IsOpen() and find("TownTravel", "Curtain"), "no curtain")
check(not hasKey(), "a key on the curtain")
Controller.Open()
check(not Controller.IsOpen(), "opened behind the curtain")
wait(0.6)
body.At = CFrame.new(1410, 14, 1720)
heard.Travelled("There", "WayElderwood")
wait(1.3)
check(find("TownTravel", "Curtain") == nil, "the curtain stays")
wait(1)
check(find("TownMapKey", "Region") and find("TownMapKey", "Region").Object.Visible, "no word about the new region")
Controller.Open()
tap("WayHome")
check(string.find(find("TownMap", "Go").Object.Face:FindFirstChild("Text").Text, "In %d s"), "no sign of the rest")
tap("Go")
check(#asked == 3, "travelled without a rest")
wait(9)
tap("Go")
check(#asked == 4, "the rest never ends")
heard.Travelled("Go", "WayHome")
heard.Travelled("Stay", "WayHome")
wait(1)
check(find("TownTravel", "Curtain") == nil, "the curtain stays after a refusal")
heard.Travelled("Go", "WayHome")
wait(10)
check(find("TownTravel", "Curtain") == nil, "the curtain stays when the server is silent")

-- Walking there by itself: to any land that is open, found or not, and to what stands on it
Controller.Open()
local WalkTargets = Loader.Require("src/shared/World/WalkTargets.luau")
local WalkRoute = Loader.Require("src/shared/World/WalkRoute.luau")
local Land = Loader.Require("src/shared/World/Land.luau")
local function walksTo(what: string, name: string?, to: any)
	check(find("TownMap", "Walk"), `{what}: no key to walk there`)
	tap("Walk")
	local last = walks[#walks]
	check(last and (name == nil or last.Name == name), `{what}: walks to {last and last.Name}`)
	check(math.abs(last.X - to[1]) < 1 and math.abs(last.Z - to[2]) < 1, `{what}: walks to {last.X}, {last.Z}`)
	check(not Controller.IsOpen(), `{what}: the map stays over the walk`)
	Controller.Open()
end
check(find("TownMap", "Walk") == nil, "walks without a goal")
openRegion("Fen")
do
	local at, land = find("TownMap", "Flag"), find("TownMap", "Map")
	check(at and at.Object.Visible, "no flag where the land was tapped")
	local x, z = MapLayout.World((at.X + at.W / 2 - land.X) / land.W, (at.Y + at.H / 2 - land.Y) / land.H)
	check(Land.RegionAt(x, z) == "Fen", "the flag is not in the region")
	tap("Walk")
	local last = walks[1]
	-- A pixel of the map is some ten studs
	check(last.Name == "Weeping Fen" and math.abs(last.X - x) < 20 and math.abs(last.Z - z) < 20, "walks past the flag")
	check(not Controller.IsOpen(), "the map stays over the walk")
	Controller.Open()
end
tap("WayElderwood")
check(find("TownMap", "Go") and find("TownMap", "More"), "a found stone lost its keys")
walksTo("a found stone", "Elderwood", WalkTargets.Of("WayElderwood"))
tap("WayFrostcrown")
walksTo("a stone nobody found", "Frostcrown", WalkTargets.Of("WayFrostcrown"))
look("HatStump")
walksTo("a riddle", "something hidden", WalkTargets.Of("HatStump"))
look("DeepDoor")
walksTo("the stair", "The Deep", WalkTargets.Of("DeepDoor"))
touch(-2500, 1150)
check(find("TownMap", "Walk") == nil, "walks out to sea")
town.MostPeople = 0
push()
tap("WayElderwood")
check(find("TownMap", "Walk") == nil, "walks into the mist")
-- What is shut says so, on the land and on every card
do
	local Unlocks = Loader.Require("src/shared/Unlocks.luau")
	local step = Unlocks.OfRegion("Frostcrown")
	tap("WayFrostcrown")
	check(text("CardName") == Regions.Frostcrown.Name, text("CardName"))
	check(string.find(text("CardText"), `when {step.People} people`, 1, true) ~= nil, text("CardText"))
	look("DeepDoor")
	check(string.find(text("CardText"), "The Deep opens when", 1, true) ~= nil, text("CardText"))
	local mist = find("TownMap", "Puff")
	check(mist ~= nil and string.find(mist.Path, "/Mist/", 1, true) ~= nil, "no mist over shut land")
	local puffs = MapLayout.Mist(function(id)
		return id == "Frostcrown"
	end)
	check(#puffs > 3 and #puffs < 60, `{#puffs} puffs over one region`)
	town.MostPeople = 1000
	push()
	check(find("TownMap", "Puff") == nil, "mist over land that is open")
	look("DeepDoor")
	check(string.find(text("CardText"), "opens when", 1, true) == nil, text("CardText"))
end
town.MostPeople = 1000
push()
Controller.Close()
walk = {
	Name = "Elderwood",
	X = 1400,
	Z = 1700,
	Along = 300,
	Track = WalkRoute.Track({ { 0, 0 }, { 500, 200 }, { 1400, 1700 } }),
}
Controller.Open()
check(text("CardName") == "Walking to Elderwood" and string.find(text("CardText"), "2 min left"), text("CardName"))
do
	local before = 0
	for _, item in rects("TownMap") do
		before += if item.Object.Name == "Dot" then 1 else 0
	end
	check(before > 12, `{before} dots on the way`)
	if out then
		table.insert(shots, { name = "walking", w = W, h = H, scene = "walk", root = dump(mounts.TownMap.Root) })
	end
	walk.Along = 1500
	wait(0.3)
	local after = 0
	for _, item in rects("TownMap") do
		after += if item.Object.Name == "Dot" then 1 else 0
	end
	check(after > 0 and after < before, `{after} of {before} dots are left`)
end
tap("Walk")
check(
	walk == nil and text("CardName") == "Where to?" and find("TownMap", "Dot") == nil,
	"the key does not stop the walk"
)
Controller.Close()

-- What the golem does by itself, at the top of the screen, and its key to stop
do
	local Parts = Loader.Require("src/client/Ui/MapParts.luau")
	local root = Stub.New("Frame")
	root.Size = UDim2.fromScale(1, 1)
	local stops = 0
	local sign = Parts.Walk(root, function()
		stops += 1
	end)
	for _, size in
		{ { 568, 262 }, { 667, 375 }, { 844, 390 }, { 390, 720 }, { 320, 480 }, { 1280, 660 }, { 1422, 800 } }
	do
		sign.Apply(MapLayout.Walk(size[1], size[2], true))
		sign.Show("Walking to Coral Shallows", "Finding the way...", true)
		local key, note
		for _, item in Stub.Rects(root, size[1], size[2]) do
			key = if item.Object.Name == "Stop" then item else key
			note = if item.Path == "/Walk/Time" then item else note
		end
		check(key and key.W >= 44 and key.H >= 44, `{size[1]}: no key to stop`)
		check(note == nil or not overlaps(key, note), `{size[1]}: words under the key to stop`)
		Stub.Tap(key.Object)
		if out then
			table.insert(
				shots,
				{ name = `walk_{size[1]}`, w = size[1], h = size[2], scene = "walk", root = dump(root) }
			)
		end
		sign.Show("Here we are: Coral Shallows.", "", false)
		for _, item in Stub.Rects(root, size[1], size[2]) do
			check(item.Object.Name ~= "Stop", "a key to stop nothing")
		end
	end
	check(stops == 7, "the key to stop is dead")
end

-- Regions: said once a minute, never while busy
local function said(): string?
	local box = find("TownMapKey", "Region")
	return if box then box.Object:FindFirstChild("Name").Text else nil
end
local function walk(id: string, seconds: number)
	local at = Regions[id]
	body.At = CFrame.new(at.X, 60, at.Z)
	wait(seconds)
end
walk("Fen", 2)
check(said() == "Weeping Fen", tostring(said()))
wait(3)
check(said() == nil, "the name stays")
walk("Downs", 5)
walk("Fen", 2)
check(said() == nil, "said twice in a minute")
walk("Downs", 62)
walk("Fen", 2)
check(said() == "Weeping Fen", "never said again")
wait(3)
fighting = true
walk("Rest", 3)
check(said() == nil and not hasKey(), "said in a fight")
Controller.Open()
check(not Controller.IsOpen(), "opened in a fight")
fighting = false
wait(2)
check(said() == "Giants' Rest", "not said after the fight")
building = true
opened:Fire()
check(said() == nil and not hasKey(), "over the building screen")
press("N")
check(not Controller.IsOpen(), "opened while building")
building = false
closed:Fire()

-- Keys
press("N", true)
check(not Controller.IsOpen(), "opened while typing")
press("N")
check(Controller.IsOpen(), "N opens")
press("N")
check(not Controller.IsOpen(), "N closes")
sheet = true
press("ButtonL1")
check(not Controller.IsOpen(), "L1 turns pages of the book")
sheet = false
input = "Gamepad"
press("ButtonL1")
check(Controller.IsOpen() and focusOf.SelectedObject.Name == "WayHome", "a gamepad needs somewhere to start")
tap("WayElderwood")
check(focusOf.SelectedObject.Name == "Go", "the key to go should be next")
Stub.Tap(find("TownMap", "TeaTable").Object:FindFirstChild("SignKey"))
check(text("CardName") == Discoveries.TeaTable.Name, "a gamepad cannot choose a found place")
check(focusOf.SelectedObject.Name == "Go", "no key to go to a place with a gamepad")
tap("WayElderwood")
press("ButtonB")
check(Controller.IsOpen() and focusOf.SelectedObject.Name == "WayElderwood", "B goes one step back")
press("ButtonB")
check(not Controller.IsOpen() and focusOf.SelectedObject == nil, "B closes")
input = "Touch"
Controller.Open()
sheet = true
wait(0.3)
check(not Controller.IsOpen(), "makes room for a sheet of the HUD")
sheet = false
Controller.Open()
fighting = true
wait(0.3)
check(not Controller.IsOpen(), "a fight closes the map")
fighting = false

-- The land: painted, or drawn from tiles and lines where pictures don't work
local painted = 0
for _, item in mounts.TownMap.Root:GetDescendants() do
	painted += if item.Name == "World" then 1 else 0
	check(item.Name ~= "Tile" and item.Name ~= "Line", "tiles under the painted map")
end
check(painted == 1, `{painted} painted maps`)
local MapLayout = Loader.Require("src/client/Ui/MapLayout.luau")
local plain = Stub.New("Frame")
local plainView = Loader.Require("src/client/Ui/MapView.luau").new(
	plain,
	setmetatable({}, {
		__index = function()
			return function() end
		end,
	})
)
local ground = MapLayout.Tiles(function() end)
plainView.AddTiles(ground, 1, #ground)
plainView.AddLines(MapLayout.Rivers(), Config.Map.Colors.Shoal, Config.Map.RiverStuds)
plainView.AddLines(MapLayout.Roads(), Config.Map.Road, Config.Map.RoadStuds)
local tiles, lines = 0, 0
for _, item in plain:GetDescendants() do
	if item.Name == "Tile" then
		tiles += 1
	elseif item.Name == "Line" then
		lines += 1
	end
end
check(tiles > 400 and tiles <= Config.Map.MostTiles, `{tiles} tiles`)

-- Every size, with everything found and with half of it
local SIZES = {
	{ 667, 375 },
	{ 844, 390 },
	{ 1024, 768 },
	{ 1920, 1080 },
	{ 568, 262 },
	{ 640, 302 },
	{ 640, 360 },
	{ 740, 302 },
	{ 740, 360 },
	{ 844, 340 },
	{ 932, 372 },
	{ 320, 480 },
	{ 360, 640 },
	{ 390, 720 },
	{ 430, 830 },
	{ 600, 600 },
	{ 768, 960 },
	{ 1024, 740 },
	{ 1280, 660 },
	{ 1400, 820 },
	{ 1422, 800 },
}
local function shoot(name: string, mount: string)
	if out then
		table.insert(shots, { name = name, w = W, h = H, scene = "walk", root = dump(mounts[mount].Root) })
	end
end

local function inspect(where: string)
	local panel = find("TownMap", "Panel")
	check(panel.X >= 0 and panel.Y >= 0 and panel.X + panel.W <= W and panel.Y + panel.H <= H, `{where}: off screen`)
	local buttons, parts = {}, {}
	local frames = 0
	for _, item in rects("TownMap") do
		frames += 1
		local name, class = item.Object.Name, item.Object.ClassName
		if
			table.find({ "Title", "Sub", "Close", "Map", "Card", "Stars", "Moment" }, name)
			and item.Path == `/Shade/Panel/{name}`
		then
			check(item.W > 40 and item.H >= 20, `{where}: {name} has no room`)
			check(
				item.X >= panel.X
					and item.Y >= panel.Y
					and item.X + item.W <= panel.X + panel.W + 0.6
					and item.Y + item.H <= panel.Y + panel.H + 0.6,
				`{where}: {name} sticks out of the sheet`
			)
			table.insert(parts, item)
		end
		if class == "TextButton" and name ~= "Shade" and name ~= "Map" then
			check(item.W >= 43.9 and item.H >= 43.9, `{where}: {name} is only {item.W} x {item.H}`)
			table.insert(buttons, item)
		end
	end
	local banner = MapLayout.Sheet(W, H).Moment.H > 0
	check(#parts == (if banner then 7 else 6), `{where}: {#parts} parts`)
	check(banner or (W < H and W < 340) or H < 310, `{where}: no room for the moment`)
	if not banner then
		check(string.find(text("Sub"), "Now: ", 1, true), `{where}: the moment is told nowhere`)
	end
	for _, list in { buttons, parts } do
		for i, a in list do
			for j = i + 1, #list do
				check(not overlaps(a, list[j]), `{where}: {a.Path} covers {list[j].Path}`)
			end
		end
	end
	check(#buttons >= 9, `{where}: {#buttons} keys`)
	local labels, badges = {}, {}
	local land = find("TownMap", "Map")
	for _, item in rects("TownMap") do
		if string.find(item.Path, "/Stones/Way%a+/Name$") then
			table.insert(labels, item)
		elseif string.find(item.Path, "/Stones/Way%a+/Badge$") then
			table.insert(badges, item)
		end
	end
	check(#labels == 8 and #badges == 8, `{where}: stones are missing`)
	for i, a in labels do
		check(
			a.X >= land.X and a.X + a.W <= land.X + land.W and a.Y + a.H <= land.Y + land.H,
			`{where}: {a.Object.Text} leaves the map`
		)
		for j, b in labels do
			check(i == j or not overlaps(a, b), `{where}: {a.Object.Text} covers {b.Object.Text}`)
			check(not overlaps(a, badges[j]), `{where}: {a.Object.Text} covers a stone`)
		end
	end
	local name, words, go = find("TownMap", "CardName"), find("TownMap", "CardText"), find("TownMap", "Go")
	check(words.H >= 28 and name.H >= 22, `{where}: no room for words`)
	check(not overlaps(name, words) and (go == nil or not overlaps(go, words)), `{where}: words under the key`)
	return frames
end

-- The key and the names of regions beside the HUD
for w = 540, 1500, 20 do
	for h = 260, 900, 20 do
		for _, touch in { true, false } do
			local hud = CityLayout.Hud(w, h, touch, true)
			local key = MapLayout.Key(w, h, touch)
			local where = `{w}x{h} {if touch then "touch" else "keys"}`
			check(key.W >= 44 and key.H >= 44, `{where}: the map's key is too small`)
			check(key.X >= 0 and key.Y >= 0 and key.X + key.W <= w and key.Y + key.H <= h, `{where}: key off screen`)
			local others = {
				People = hud.People,
				Goods = hud.Goods,
				Castle = hud.Castle,
				Book = hud.Book,
				Settings = hud.Settings,
				Request = hud.Request,
				Warning = hud.Warning,
				Toasts = hud.Toasts,
				Build = hud.Build,
				Inside = hud.Inside,
				Middle = hud.Middle,
				Stick = hud.Stick,
				Jump = hud.Jump,
				Banner = hud.Banner,
				Deep = DeepLayout.Island(w, h, touch),
			}
			for index, slot in hud.Slots do
				others[`Slot{index}`] = slot
			end
			for name, rect in others do
				check(not overlaps(key, rect), `{where}: the map's key lies on {name}`)
			end
			local region = MapLayout.Region(w, h, touch)
			check(region.W >= 100, `{where}: no room for a region's name ({region.W})`)
			for _, name in
				{ "Request", "Warning", "Goods", "Build", "Inside", "Slot1", "Slot2", "Slot3", "Slot4", "Toasts" }
			do
				check(not overlaps(region, others[name]), `{where}: a region's name lies on {name}`)
			end
			check(not overlaps(region, key), `{where}: a region's name lies on the map's key`)
			-- A deed's card and the walking golem's Stop key are up together
			local deed = MapLayout.Deed(w, h, touch, 250, 84)
			local roomy = w >= 800 or (w >= 600 and h >= 360 and h < 520) -- a phone sideways, a tablet, a desktop
			check(not overlaps(deed, MapLayout.Walk(w, h, touch)), `{where}: a deed's card lies on the walking sign`)
			for _, name in { "Request", "Goods", "Build", "Inside", "Slot1", "Slot2", "Slot3", "Slot4" } do
				check(not roomy or not overlaps(deed, others[name]), `{where}: a deed's card lies on {name}`)
			end
			local pin = MapLayout.Marker(w, h, touch)
			check(pin.W >= 90 and pin.H >= 80, `{where}: no room for the pin`)
		end
	end
end
for _, size in { { 320, 480 }, { 360, 640 }, { 375, 650 }, { 390, 720 }, { 430, 830 } } do
	local hud = CityLayout.Hud(size[1], size[2], true, true)
	local key = MapLayout.Key(size[1], size[2], true)
	for _, rect in { hud.Request, hud.Warning, hud.Build, hud.Inside, hud.Stick, hud.Jump, hud.Slots[1], hud.Slots[4] } do
		check(not overlaps(key, rect), `{size[1]}x{size[2]}: the map's key is covered`)
	end
	local deed = MapLayout.Deed(size[1], size[2], true, 250, 84)
	check(not overlaps(deed, MapLayout.Walk(size[1], size[2], true)), `{size[1]}x{size[2]}: a deed's card hides Stop`)
	if size[2] >= 600 then
		for _, rect in { hud.Build, hud.Inside, hud.Stick, hud.Jump } do
			check(not overlaps(deed, rect), `{size[1]}x{size[2]}: a deed's card lies on a key`)
		end
	end
end

Controller.Open()
local most = 0
for _, all in { false, true } do
	if all then
		for id in Discoveries do
			town.Discoveries[id] = true
		end
		for id in Loader.Require("src/shared/Destinations.luau").Sites do
			town.Discoveries[id] = true
		end
		push()
	end
	for _, size in SIZES do
		resize(size[1], size[2])
		local name = `{size[1]}x{size[2]}{if all then "_all" else ""}`
		tap("WayFrostcrown")
		most = math.max(most, inspect(name))
		tap("WayElderwood")
		most = math.max(most, inspect(name))
		if all then
			look("Harrowmead")
			check(find("TownMap", "Go"), `{name}: no key to travel to a kingdom`)
			most = math.max(most, inspect(name))
		end
		shoot(`map_{name}`, "TownMap")
		do
			-- Three keys side by side
			local go, foot, words = find("TownMap", "Go"), find("TownMap", "Walk"), find("TownMap", "CardText")
			check(foot and foot.W >= 44, `{name}: no room for the key to walk`)
			check(
				not overlaps(foot, words) and not (go and overlaps(foot, go)),
				`{name}: the key to walk covers something`
			)
		end
		-- A region's card, every page of it; the richest regions
		local named = table.find({ 667, 844, 1024, 1920 }, W) ~= nil
		for _, id in if named then { "Rest", "Home" } else { "Rest" } do
			openRegion(id, true)
			most = math.max(most, inspect(`{name} {id}`))
			local _, pages = readAll(`{name} {id}`)
			check(pages <= (if H < 310 or W < 340 then 16 else 9), `{name}: {pages} pages about {id}`)
			if id == "Rest" and named then
				tap("More")
				most = math.max(most, inspect(`{name} {id} 2`))
			end
			if id == "Rest" and table.find({ 667, 844, 390, 1024, 1920 }, W) then
				shoot(`region_{name}`, "TownMap")
			end
		end
	end
end
check(most <= 1650, `{most} things on the map`)
Controller.Close()
for _, size in { { 740, 302 }, { 390, 720 }, { 1400, 820 } } do
	input = if size[1] == 1400 then "Keys" else "Touch"
	resize(size[1], size[2])
	walk("Shallows", 0.1)
	wait(62)
	walk("Home", 2)
	check(said() == "Waking Meadow", tostring(said()))
	shoot(`region_{size[1]}`, "TownMapKey")
end

-- Where the marker points: the ground, wherever that is
local Land = Loader.Require("src/shared/World/Land.luau")
local World = Loader.Require("src/shared/Config/WorldConfig.luau")
Loader.Environment.workspace = {
	GetAttribute = function()
		return Vector3.new(-700, 170, 300)
	end,
}
local Marker = Loader.Require("src/client/Controllers/MarkerController.luau")
Loader.Environment.typeof = nil
for place, at in
	{
		RainValley = Vector3.new(-700, 0, 300),
		Lake = World.Lake.Center,
		Mountain = World.Mountain.Center,
		Meadow = World.Meadow.Center,
		DeepStair = Loader.Require("src/shared/Config/DeepConfig.luau").Door.Position,
	}
do
	local seen = Marker.PlaceOf(place)
	check(seen.X == at.X and seen.Z == at.Z, `{place}: elsewhere`)
	local lift = seen.Y - math.max(Land.HeightAt(at.X, at.Z), World.WaterLevel)
	check(lift > 20 and lift < 30, `{place}: {lift} over the ground`)
end
for place, list in { Grove = World.Groves, Outcrop = World.Outcrops } do
	for _, at in list do
		body.At = CFrame.new(at.X + 5, at.Y, at.Z)
		local seen = Marker.PlaceOf(place)
		check(seen.X == at.X and seen.Z == at.Z, `{place}: not the nearest`)
	end
end

if out then
	fs.writeFile(out, serde.encode("json", shots))
end
print(`map: {checks} checks passed; {tiles} tiles and {lines} lines of land, at most {most} things on screen`)
process.exit(0)
