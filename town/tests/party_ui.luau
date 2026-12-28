-- Plays the sheet for a party into the mine without Roblox: the real controller, view and rules against a pretend server, on
-- phones, tablets and monitors. Checks that every key can be hit and nothing covers anything else.
--   lune run tests/party_ui.luau              # the checks
--   lune run tests/party_ui.luau /tmp/party   # and every page as JSON for tests/preview/ui.mjs
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Fake = require("./ui_fake")

local out = process.args[1]
local check, node, load, wait = Fake.check, Fake.node, Fake.load, Fake.wait
local W, H = 375, 650

local Parties = load(node("src/shared/Sim/Parties"))
local Gear = load(node("src/shared/Sim/Gear"))
local town, sent, notify
local answering, fighting, tripsOpened = true, false, 0
local calls = {}
local changed = Fake.signal()
local deepChanged = Fake.signal()
local store = {
	Changed = changed,
	Mine = function()
		return sent
	end,
	IsFighting = function()
		return fighting
	end,
}
local function push()
	sent = serde.decode("json", serde.encode("json", town))
	changed:Fire(Fake.Me, sent)
end
Fake.replaced["src/shared/Meshes.luau"] = {
	Find = function() end,
	Get = function() end,
	When = function() end,
}
Fake.replaced["src/shared/Remotes.luau"] = {
	OnClientEvent = function(_, fn)
		notify = fn
	end,
	FireServer = function(name, ...)
		table.insert(calls, { name, ... })
		if name == "WearGear" then
			local ok, why = Gear.Wear(town, ...)
			if not ok then
				notify(why, "Bad")
			end
			push()
		elseif name == "PartyGo" and answering then
			local level, hero, crew, seconds = ...
			local ok, text = true, nil
			if seconds == 0 then
				deepChanged:Fire(true)
			else
				ok, text = Parties.Send(town, level, hero, crew, seconds)
			end
			if text then
				notify(text, if ok then "Info" else "Bad")
			end
			push()
		end
	end,
}

local function fresh(): any
	return {
		TownId = Fake.Me,
		MostPeople = 20,
		NextId = 41,
		Mood = 0.6,
		Buildings = {},
		People = { Settlers = 14, Crafters = 6 },
		Army = { Spears = 5, Archers = 3 },
		Power = { Skin = 2, Fists = 1 },
		Workers = {},
		Goods = {},
		Limits = {},
		Expeditions = {},
		Totals = { Deepest = 1 },
	}
end

local function text(name: string, card: string?): string
	for _, item in Fake.shown(W, H) do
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
local function tap(name: string, card: string?)
	local item = Fake.find(name, W, H, card)
	check(item, `no key {name}`)
	item.Thing.Activated:Fire()
end
local function last()
	return calls[#calls]
end

local Controller = load(node("src/client/Controllers/PartyController"))
Controller:Init({
	TownStore = store,
	DeepController = { Changed = deepChanged },
	ExpeditionController = {
		Open = function()
			tripsOpened += 1
		end,
	},
})
Fake.Relayout(W, H)
Fake.run(Controller.Start, Controller)
Controller.Open()
check(not Controller.IsOpen(), "opened before the town was there")

town = fresh()
push()
Controller.Open()
check(Controller.IsOpen(), "did not open")
check(last()[1] == "PartyLook", "the server is not asked for the sculptures")
check(text("Number", "RowSpears") == "5" and text("Number", "RowArchers") == "3", "all soldiers are suggested")
check(text("Number", "RowSettlers") == "4", `four carry, not {text("Number", "RowSettlers")}`)
tap("More", "RowSettlers")
check(text("Number", "RowSettlers") == "4", "twelve are the most")
tap("Less", "RowSpears")
tap("More", "RowSettlers")
check(text("Number", "RowSettlers") == "5", "one place was free")
for _ = 1, 9 do
	tap("Less", "RowSettlers")
end
check(text("Number", "RowSettlers") == "0", "not fewer than nobody")

-- A hero who has not come yet, and a level nobody has found
tap("HeroCrystal")
tap("Lead")
check(last()[1] == "PartyLook", "went with a hero who is not here")
check(string.find(text("Sub"), "comes with") ~= nil, text("Sub"))
tap("HeroFieldstone")
tap("Level4")
check(string.find(text("Sub"), "shaft on level 3 first") ~= nil, text("Sub"))

-- Alone
tap("Time")
tap("Send")
check(last()[1] == "PartyGo" and last()[5] == 7200, "sent for the wrong time")
check(#town.Expeditions == 1 and town.Expeditions[1].Hero == "Fieldstone", "nobody left")
check(not Controller.IsOpen() and tripsOpened == 1, "the trips should show them")

-- The hero is away now; whoever is left can go with another
Controller.Open()
check(string.find(text("Sub"), "already") ~= nil, text("Sub"))
tap("HeroClay")
for _ = 1, 4 do
	tap("More", "RowSettlers")
end
tap("Lead")
check(last()[5] == 0 and last()[3] == "Clay", "not led")
check(not Controller.IsOpen(), "the sheet stays open in the mine")

-- A server that says no, and one that says nothing
Controller.Open()
notify("Finish your fight first.", "Bad")
check(text("Sub") == "Finish your fight first.", text("Sub"))
wait(6)
answering = false
tap("Lead")
local count = #calls
tap("Lead")
check(#calls == count, "asked twice")
wait(6)
tap("Lead")
check(#calls == count + 1, "stuck when the server is silent")
wait(6)
answering = true
fighting = true
wait(0.5)
check(not Controller.IsOpen(), "a fight closes the sheet")
Controller.Open()
check(not Controller.IsOpen(), "not in a fight")
fighting = false
Fake.Input = "Gamepad"
Controller.Open()
check(Fake.services.GuiService.SelectedObject.Name == "Lead", "a gamepad needs somewhere to start")
Fake.inputBegan:Fire({ KeyCode = roblox.Enum.KeyCode.ButtonB })
check(not Controller.IsOpen(), "B closes")
Fake.Input = "Touch"

-- Gear
town = fresh()
town.MostPeople = 5000
push()
Controller.Open()
tap("Gear")
tap("HeroFieldstone")
check(text("PieceName") == "Not found yet", "nothing has been found")
check(string.find(text("PieceNote"), "Old Rootjaw") ~= nil, text("PieceNote"))
check(Fake.find("Wear", W, H) == nil, "a key for what is not there")
tap("MossRune")
check(string.find(text("PieceNote"), "cracked wall") ~= nil, text("PieceNote"))
town.Gear = { RootTusk = 2, MossRune = 1 }
push()
tap("RootTusk")
check(text("PieceWords") == "Hits 12% harder", text("PieceWords"))
tap("Wear")
check(town.Worn.Fieldstone.Weapon == "RootTusk" and text("Text", "Wear") == "Take off", "not put on")
tap("HeroClay")
check(string.find(text("PieceNote"), "Bram") ~= nil, text("PieceNote"))
tap("Wear")
check(town.Worn.Fieldstone == nil and town.Worn.Clay.Weapon == "RootTusk", "not handed over")
tap("Wear")
check(town.Worn == nil, "not taken off")
tap("Gear")
check(text("Title") == "Into the mine" and Fake.find("Lead", W, H) ~= nil, "no way back to the party")
Controller.Close()

-- Every page on every screen
local function visit(name: string, dressing: boolean?)
	push()
	Controller.Close()
	Controller.Open()
	if dressing then
		tap("Gear")
	end
	for _, screen in Fake.Screens do
		W, H = screen[2], screen[3]
		Fake.Relayout(W, H)
		Fake.inspect(`{name} on {screen[1]}`, W, H)
		if out then
			Fake.capture(`{name}-{screen[1]}`, W, H)
		end
	end
end
town = fresh()
visit("party")
town.MostPeople = 5000
town.Army = { Spears = 9, Archers = 9, Climbers = 9 }
town.Totals.Deepest = 5
town.Heroes = { Fieldstone = 9000 }
town.Hurt = { { Kind = "Settlers", Count = 3, Left = 300 }, { Kind = "Spears", Count = 7, Left = 300 } }
visit("late")
visit("gear-none", true)
town.Gear = {
	RootTusk = 2,
	BarkShield = 1,
	MossRune = 1,
	ForemanMaul = 4,
	WatcherGlaive = 11,
	HollowMail = 7,
	ForgeRune = 1,
	SporeCloak = 2,
	MorelStaff = 1,
	EmberBlade = 1,
	LidlessHelm = 2,
	RivetCoat = 1,
	AmberRune = 1,
}
town.Worn = { Fieldstone = { Weapon = "RootTusk", Armour = "HollowMail" }, Clay = { Weapon = "MorelStaff" } }
visit("gear", true)
tap("MorelStaff")
visit("gear-other", true)
town.Army = {}
town.People = {}
visit("nobody")
if out then
	fs.writeDir(out)
	fs.writeFile(`{out}/screens.json`, serde.encode("json", Fake.Pages))
end
print(`party screen: all checks passed on {#Fake.Screens} screens`)
