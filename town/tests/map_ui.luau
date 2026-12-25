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
local changed, opened, closed = Stub.Signal(), Stub.Signal(), Stub.Signal()
local function push()
	changed:Fire(ME, town)
end
Controller:Init({
	TownStore = {
		Changed = changed,
		Mine = function()
			return town
		end,
		IsFighting = function()
			return fighting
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
local function text(name: string): string
	local item = find("TownMap", name)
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
town = { Discoveries = {} }
push()
check(hasKey(), "no key")
wait(2)
check(find("TownMapKey", "Region") == nil, "nobody walks into the place where they wake up")

-- Nothing found yet: all stones grey, and no riddles
Controller.Open()
check(Controller.IsOpen() and not hasKey(), "did not open")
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
local function look(id: string)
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

-- Travelling
tap("WayElderwood")
check(text("CardName") == "Travel to Elderwood?", text("CardName"))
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

-- The land
local tiles, lines = 0, 0
for _, item in mounts.TownMap.Root:GetDescendants() do
	if item.Name == "Tile" then
		tiles += 1
	elseif item.Name == "Line" then
		lines += 1
	end
end
check(tiles > 400 and tiles <= Config.Map.MostTiles, `{tiles} tiles`)

-- Every size, with everything found and with half of it
local SIZES = {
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
local shots = {}
local function color(c)
	return `rgb({math.round(c.R * 255)},{math.round(c.G * 255)},{math.round(c.B * 255)})`
end
local function dump(object)
	local size, position, anchor = object.Size, object.Position, object.AnchorPoint
	local node: any = {
		n = object.Name,
		c = object.ClassName,
		s = { size.X.Scale, size.X.Offset, size.Y.Scale, size.Y.Offset },
		p = { position.X.Scale, position.X.Offset, position.Y.Scale, position.Y.Offset },
		a = { anchor.X, anchor.Y },
		z = object.ZIndex,
		r = object.Rotation,
		b = color(object.BackgroundColor3),
		o = 1 - object.BackgroundTransparency,
		clip = object.ClipsDescendants or nil,
		kids = {},
	}
	local isText = object:IsA("TextLabel") and object.Text ~= ""
	if isText then
		node.t, node.ts, node.tc = object.Text, object.TextSize, color(object.TextColor3)
		node.to = 1 - object.TextTransparency
		node.f = if string.find(object.FontFace.Family, "Fredoka") then "h" else "b"
		node.x, node.y = object.TextXAlignment.Name, object.TextYAlignment.Name
		node.w, node.l = object.TextWrapped, object.LineHeight
	end
	for _, child in object:GetChildren() do
		if child:IsA("GuiObject") then
			if child.Visible then
				table.insert(node.kids, dump(child))
			end
		elseif child.ClassName == "UICorner" then
			node.k = { child.CornerRadius.Scale, child.CornerRadius.Offset }
		elseif child.ClassName == "UIStroke" and child.Enabled ~= false then
			node[if isText then "halo" else "st"] = { child.Thickness, color(child.Color) }
		end
	end
	return node
end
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
		if table.find({ "Title", "Sub", "Close", "Map", "Card" }, name) and item.Path == `/Shade/Panel/{name}` then
			check(item.W > 40 and item.H > 20, `{where}: {name} has no room`)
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
	check(#parts == 5, `{where}: {#parts} parts`)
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
			for _, name in { "Request", "Warning", "Goods", "Build", "Inside", "Slot1", "Slot2", "Slot3", "Toasts" } do
				check(not overlaps(region, others[name]), `{where}: a region's name lies on {name}`)
			end
			check(not overlaps(region, key), `{where}: a region's name lies on the map's key`)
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
end

Controller.Open()
local most = 0
for _, all in { false, true } do
	if all then
		for id in Discoveries do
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
		shoot(`map_{name}`, "TownMap")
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
