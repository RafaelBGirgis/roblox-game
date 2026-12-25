-- Plays the expedition screen without Roblox: the real controller, view and rules against a pretend server, on phones,
-- tablets and monitors. Checks that every key can be hit and nothing covers anything else.
--   lune run tests/expedition_ui.luau              # the checks
--   lune run tests/expedition_ui.luau /tmp/exped   # and every page as JSON for tests/preview/expedition.mjs
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Fake = require("./ui_fake")

local out = process.args[1]
local ME = Fake.Me
local HOUR = 3600
local check, signal, node, load = Fake.check, Fake.signal, Fake.node, Fake.load
local replaced, loaded, services, root = Fake.replaced, Fake.loaded, Fake.services, Fake.root
local inputBegan, run, wait = Fake.inputBegan, Fake.run, Fake.wait
local shown, find, inspect, capture = Fake.shown, Fake.find, Fake.inspect, Fake.capture
local SCREENS = Fake.Screens
local function relayout(width: number, height: number)
	Fake.Relayout(width, height)
end

-- The pretend server
local Expeditions = load(node("src/shared/Sim/Expeditions"))
local Config = load(node("src/shared/Config/ExpeditionConfig"))
local town, sent, notify
local answering = true
local changed = signal()
local fighting = false
local store = {
	Changed = changed,
	Mine = function()
		return sent
	end,
	IsFighting = function()
		return fighting
	end,
}
local function copy(value)
	if type(value) ~= "table" then
		return value
	end
	local other = {}
	for key, item in value do
		other[key] = copy(item)
	end
	return other
end
local function push()
	sent = copy(town)
	changed:Fire(ME, sent)
end
replaced["src/shared/Remotes.luau"] = {
	OnClientEvent = function(name, fn)
		check(name == "Notify", name)
		notify = fn
	end,
	FireServer = function(name, ...)
		if not answering then
			return
		end
		local rule = if name == "SendExpedition" then Expeditions.Send else Expeditions.Unpack
		check(name == "SendExpedition" or name == "Unpack", name)
		local ok, text = rule(town, ...)
		if text then
			notify(text, if ok then "Info" else "Bad")
		end
		push()
	end,
}
local function fresh(): any
	return {
		TownId = ME,
		MostPeople = 60,
		NextId = 41,
		Buildings = { { Id = 1, Kind = "WayfarersHall", Progress = 1, Health = 1, Work = 1 } },
		People = { Settlers = 40, Crafters = 20 },
		Workers = { Settlers = { Free = 11, Needed = 20 }, Crafters = { Free = 3, Needed = 12 } },
		Goods = {},
		Limits = {},
		Expeditions = {},
		Totals = {},
	}
end

town = fresh()
town.Limits = { Stone = 1000, Gems = 1000 }
local Controller = load(node("src/client/Controllers/ExpeditionController"))
-- The caravans are open as well: then a key leads over to them, and the words beside it get less room
local trade = {
	IsReady = function()
		return true
	end,
	Open = function() end,
}
Controller:Init({ TownStore = store, TradeController = trade })
relayout(375, 650)

-- Before the town knows expeditions nothing opens and nothing breaks
sent = { Buildings = {} }
run(Controller.Start, Controller)
Controller.Open()
check(not Controller.IsOpen(), "opened without a town that knows expeditions")
push()
check(not Controller.IsOpen(), "opened by itself with nothing to show")

local W, H = 375, 650
local function tap(name: string, card: string?)
	local item = find(name, W, H, card)
	check(item, `no key {name}`)
	item.Thing.Activated:Fire()
end
local function text(name: string, card: string?): string
	for _, item in shown(W, H) do
		if item.Thing.Name == name and item.Thing.ClassName == "TextLabel" then
			if card == nil then
				return item.Thing.Text
			end
			for _, above in item.Under do
				if above.Name == card then
					return item.Thing.Text
				end
			end
		end
	end
	error(`no text {name}`)
end

-- A player sends a party, waits, and unpacks it
Controller.Open()
check(Controller.IsOpen(), "did not open")
tap("New")
check(text("Number") == "4", "starts with four people")
for _ = 1, 20 do
	tap("More")
end
check(text("Number") == "12", `twelve are the most, not {text("Number")}`)
for _ = 1, 20 do
	tap("Less")
end
check(text("Number") == "2", "two are the least")
tap("Hills")
check(string.find(text("Note"), "70") ~= nil, "a locked place says when it opens")
tap("Send")
check(#town.Expeditions == 0, "sent to a locked place")
tap("Gems")
tap("Time7200")
for _ = 1, 3 do
	tap("More")
end
tap("Send")
check(#town.Expeditions == 1 and town.Expeditions[1].People == 5, "the party did not set out")
check(town.Expeditions[1].Seconds == 7200 and town.Expeditions[1].Place == "Gems", "wrong party")
check(string.find(text("Status", "Party1"), "2 h left") ~= nil, text("Status", "Party1"))
-- The clock runs on without the server, also when a state repeats the old number
wait(600)
push()
wait(0.5)
check(string.find(text("Status", "Party1"), "1 h 50 min") ~= nil, text("Status", "Party1"))
wait(9000)
check(string.find(text("Status", "Party1"), "Almost home") ~= nil, "must not say back before the server does")
check(find("Unpack", W, H, "Party1") == nil, "nothing to unpack yet")
local marks = {}
Controller.Changed:Connect(function(count)
	table.insert(marks, count)
end)
Expeditions.Step(town, 7200)
push()
check(marks[1] == 1 and Controller.Waiting() == 1, "the HUD is not told")
tap("Unpack", "Party1")
check(#town.Expeditions == 0 and (town.Goods.Stone or 0) > 0, "not unpacked")
check(Controller.Waiting() == 0, "still waiting")

-- Stores that are full: the reason shows on the sheet, and the rest stays
town.Limits = { Stone = 10, Gems = 0 }
town.Goods = {}
town.Workers.Settlers.Free = 11
check(Expeditions.Send(town, "Gems", 12, 8 * HOUR), "send")
Expeditions.Step(town, 8 * HOUR)
push()
tap("Unpack", "Party1")
check(string.find(text("Sub"), "full") ~= nil, text("Sub"))
check(#town.Expeditions == 1, "the rest is gone")

-- A server that never answers does not lock the sheet
town = fresh()
push()
answering = false
tap("New")
tap("Send")
check(string.find(text("Why"), "pack") ~= nil, "no sign of sending")
wait(10)
check(find("New", W, H), "still waiting for the server")
answering = true

-- B on a gamepad goes one page back, then closes; a fight closes at once and keeps it shut
Fake.Input = "Gamepad"
tap("New")
check(services.GuiService.SelectedObject.Name == "Send", "a gamepad needs somewhere to start")
inputBegan:Fire({ KeyCode = roblox.Enum.KeyCode.ButtonB })
check(find("New", W, H), "B goes back to the parties")
inputBegan:Fire({ KeyCode = roblox.Enum.KeyCode.ButtonB })
check(not Controller.IsOpen(), "B closes")
Fake.Input = "Touch"
Controller.Open()
fighting = true
wait(0.5)
check(not Controller.IsOpen(), "a fight closes the sheet")
Controller.Open()
check(not Controller.IsOpen(), "not in a fight")
fighting = false

-- Somebody who comes back to the game sees at once what was found
Fake.Forget()
loaded["src/client/Controllers/ExpeditionController.luau"] = nil
loaded["src/client/Ui/ExpeditionView.luau"] = nil
town = fresh()
check(Expeditions.Send(town, "Gems", 5, 2 * HOUR), "send")
check(Expeditions.Send(town, "Meadow", 5, 8 * HOUR), "send")
Expeditions.Away(town, 3 * HOUR)
sent = nil
Controller = load(node("src/client/Controllers/ExpeditionController"))
Controller:Init({ TownStore = store, TradeController = trade })
relayout(W, H)
run(Controller.Start, Controller)
push()
check(Controller.IsOpen(), "should open by itself when a party is back")

-- Every page on every screen
local function visit(name: string, before: () -> ())
	before()
	for _, screen in SCREENS do
		W, H = screen[2], screen[3]
		relayout(W, H)
		inspect(`{name} on {screen[1]}`, W, H)
		if out then
			capture(`{name}-{screen[1]}`, W, H)
		end
	end
end
visit("back", function() end)
visit("plan", function()
	tap("New")
	tap("Time28800")
end)
visit("plan-locked", function()
	tap("Hills")
end)
visit("full", function()
	-- The most text a card ever has to hold
	town = fresh()
	town.Workers.Settlers.Free = 12
	check(Expeditions.Send(town, "Meadow", 10, 8 * HOUR), "send")
	Expeditions.Step(town, 17 * 60)
	table.insert(town.Expeditions, 1, {
		Id = 99,
		Place = "Meadow",
		People = 12,
		Seconds = 8 * HOUR,
		Left = 0,
		Brings = { Grain = 1728, Wool = 864, Herbs = 864 },
	})
	tap("Back")
	push()
	Controller.Close()
	Controller.Open()
end)
visit("no-hall", function()
	town = fresh()
	town.Buildings = {}
	push()
end)
visit("busy", function()
	town = fresh()
	town.Workers.Settlers.Free, town.Workers.Crafters.Free = 0, 0
	push()
end)

if out then
	fs.writeDir(out)
	fs.writeFile(`{out}/expedition.json`, serde.encode("json", Fake.Pages))
end
print(`expedition screen: all checks passed on {#SCREENS} screens`)
