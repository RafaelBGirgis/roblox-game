--!strict
-- Parties for the mine on this player's side (DEEP.md, "Parties"): puts one together out of what the town has, and asks the
-- server to let the player lead it or to send it alone. The rules are in Sim/Parties; the server has the last word.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)
local Endless = require(Shared.Sim.Endless)
local EndlessConfig = require(Shared.Config.Deep.Endless)
local ExpeditionConfig = require(Shared.Config.ExpeditionConfig)
local Gear = require(Shared.Sim.Gear)
local GearConfig = require(Shared.Config.GearConfig)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local InsideConfig = require(Shared.Config.InsideConfig)
local KingdomTypes = require(Shared.KingdomTypes)
local Meshes = require(Shared.Meshes)
local Parties = require(Shared.Sim.Parties)
local PartyConfig = require(Shared.Config.PartyConfig)
local Remotes = require(Shared.Remotes)

local Ui = script.Parent.Parent:WaitForChild("Ui")
local Feel = require(Ui.Feel)
local PartyArt = require(Ui.PartyArt)
local PartyView = require(Ui.PartyView)
local Screen = require(Ui.Screen)

type KingdomState = KingdomTypes.KingdomState

local ANSWER_SECONDS = 4 -- how long the keys wait for the server
local MESSAGE_SECONDS = 5
local SLOT_NAMES: { [string]: string } = { Weapon = "A weapon", Armour = "Armour", Rune = "A rune stone" }
local SOLDIERS = 8 -- of the first suggestion; the other places are for those who carry

local PartyController = { Priority = 61 }

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local view: any = nil
local open = false
local asked: { Lead: boolean, Until: number, Parties: number }? = nil
local message: { Text: string, Until: number }? = nil
local dressing = false -- the page with the gear is open
local piece = "RootTusk" -- the one that is told about there
local chosen = { Level = 1, Hero = "", Crew = {} :: Parties.Crew, Seconds = 3600 }

-- nil until the town is one that knows parties
local function mine(): KingdomState?
	local store = controllers.TownStore
	local state: any = store and store.Mine()
	return if state and state.Expeditions and state.Army and state.Power then state else nil
end

local function deepest(state: KingdomState): number
	return math.max(1, state.Totals.Deepest or 1)
end

-- How deep this town has been in the endless depths
local function depth(state: KingdomState): number
	return state.Totals.Depth or 0
end

-- A party that makes sense: soldiers first, one of each kind after the other, and settlers to dig and carry.
local function suggest(state: KingdomState): Parties.Crew
	local crew: Parties.Crew = {}
	local count = 0
	local function add(kind: string): boolean
		local have = crew[kind] or 0
		if count >= PartyConfig.Most or have >= Parties.Free(state, kind) then
			return false
		end
		crew[kind] = have + 1
		count += 1
		return true
	end
	local more = true
	while more and count < SOLDIERS do
		more = false
		for _, kind in PartyConfig.Order do
			if PartyConfig.Kinds[kind].Army and count < SOLDIERS then
				more = add(kind) or more
			end
		end
	end
	repeat
	until not add("Settlers")
	return crew
end

-- Keeps what was chosen within what the town has now.
local function choose(state: KingdomState)
	if not Endless.MayStart(depth(state), chosen.Level) then
		chosen.Level = math.clamp(chosen.Level, 1, math.min(deepest(state), #PartyConfig.Depths))
	end
	if PartyConfig.Heroes[chosen.Hero] == nil then
		for _, hero in PartyConfig.HeroOrder do
			if Parties.HeroRefusal(state, hero) == nil then
				chosen.Hero = hero
				break
			end
		end
		if chosen.Hero == "" then
			chosen.Hero = PartyConfig.HeroOrder[1]
		end
	end
	for kind, count in table.clone(chosen.Crew) do
		local most = math.min(count, Parties.Free(state, kind))
		chosen.Crew[kind] = if most > 0 then most else nil
	end
end

local function timeName(seconds: number): string
	return if seconds < 3600 then `{math.round(seconds / 60)} min` else `{math.round(seconds / 3600)} h`
end

local function goodsText(goods: KingdomTypes.Goods): string
	local ids: { string } = {}
	for good, amount in goods do
		if GoodsConfig[good] and amount >= 1 then
			table.insert(ids, good)
		end
	end
	table.sort(ids, function(a: string, b: string): boolean
		return GoodsConfig[a].Order < GoodsConfig[b].Order
	end)
	local parts = {}
	for _, good in ids do
		table.insert(parts, `{math.round(goods[good])} {string.lower(GoodsConfig[good].Name)}`)
	end
	return if #parts > 0 then table.concat(parts, ", ") else "nothing much"
end

-- How long it is until the first of those who rest can go again: "9 min"
local function restText(state: KingdomState, kind: string): string
	local least = math.huge
	for _, rest in state.Hurt or {} do
		if rest.Kind == kind then
			least = math.min(least, rest.Left)
		end
	end
	return `{math.max(1, math.ceil(least / 60))} min`
end

local function readyText(state: KingdomState, ready: number): string
	local word = Parties.ReadyWord(ready)
	if Endless.IsFloor(chosen.Level) then
		return `{word} {DeepConfig.Levels[chosen.Level].Text} Nobody goes this deep without you.`
	end
	local brings = Parties.Expected(state, chosen.Level, chosen.Hero, chosen.Crew, chosen.Seconds)
	return `{word} Alone in {timeName(chosen.Seconds)}: {goodsText(brings)}`
end

local function plan(state: KingdomState, can: boolean): PartyView.Plan
	local heroes: { PartyView.HeroCard } = {}
	for _, id in PartyConfig.HeroOrder do
		table.insert(heroes, {
			Id = id,
			Name = InsideConfig.Heroes[id].Name,
			Job = PartyConfig.Heroes[id].Job,
			Level = Parties.HeroLevel(state, id),
			Locked = Parties.HeroRefusal(state, id) ~= nil,
		})
	end
	local count = Parties.Count(chosen.Crew)
	local kinds: { PartyView.KindRow } = {}
	for _, id in PartyConfig.Order do
		local config = PartyConfig.Kinds[id]
		local free, going, resting = Parties.Free(state, id), chosen.Crew[id] or 0, Parties.Resting(state, id)
		table.insert(kinds, {
			Id = id,
			Name = config.Name,
			Text = if resting > 0
				then `{free} fit, {resting} rest {restText(state, id)}`
				elseif free == 0 and config.Army and (state.Army[id] or 0) == 0 then "From a Barracks"
				elseif free == 0 then "None here now"
				else config.Text,
			Count = going,
			CanLess = going > 0,
			CanMore = going < free and count < PartyConfig.Most,
		})
	end
	local hero = PartyConfig.Heroes[chosen.Hero]
	local level = Parties.HeroLevel(state, chosen.Hero)
	local ready = Parties.Ready(state, chosen.Level, chosen.Hero, chosen.Crew)
	return {
		Hero = chosen.Hero,
		Heroes = heroes,
		HeroText = `Level {level}. {hero.Text} Rune: {hero.Skill.Name}. {hero.Skill.Text}`,
		Level = chosen.Level,
		Deepest = deepest(state),
		Floor = if Endless.IsFloor(chosen.Level) then chosen.Level else Endless.Start(depth(state)),
		Kinds = kinds,
		Count = `{count} of {PartyConfig.Most} go along. Leading them brings far more.`,
		Ready = ready,
		ReadyText = readyText(state, ready),
		Time = timeName(chosen.Seconds),
		CanGo = can,
		CanSend = not Endless.IsFloor(chosen.Level),
	}
end

-- Where a piece that nobody has found yet is to be had
local function whereText(id: string): string
	local config = GearConfig.Pieces[id]
	local level = DeepConfig.Levels[config.Level]
	local boss = if level.Boss then DeepConfig.Mobs[level.Boss] else nil
	return if config.Slot == "Rune" or boss == nil
		then `Behind the cracked wall on level {config.Level}, {level.Name}.`
		else `{boss.Name} on level {config.Level} guards it.`
end

local function wardrobe(state: KingdomState): PartyView.Wardrobe
	local grades: { [string]: number }, worn: { [string]: boolean } = {}, {}
	for id in GearConfig.Pieces do
		local grade = Gear.Grade(state, id)
		grades[id] = if grade > 0 then grade else nil
		worn[id] = Gear.WornBy(state, id) == chosen.Hero
	end
	local config, count = GearConfig.Pieces[piece], Gear.Count(state, piece)
	if count == 0 then
		return {
			Grades = grades,
			Worn = worn,
			Piece = piece,
			Name = "Not found yet",
			Words = `{SLOT_NAMES[config.Slot]} from level {config.Level}`,
			Text = "",
			Note = whereText(piece),
			Key = "",
			CanWear = false,
		}
	end
	local by, more = Gear.WornBy(state, piece), Gear.ToNext(count)
	local note = if more == nil
		then "As good as it gets."
		else `Find it {more} more {if more == 1 then "time" else "times"} for the next grade.`
	if by and by ~= chosen.Hero then
		note = `{InsideConfig.Heroes[by].Name} has it now. {note}`
	end
	return {
		Grades = grades,
		Worn = worn,
		Piece = piece,
		Name = config.Name,
		Words = Gear.Words(piece, grades[piece]),
		Text = config.Text,
		Note = note,
		Key = if by == chosen.Hero then "Take off" else "Put on",
		CanWear = true,
	}
end

local function refresh()
	if not open then
		return
	end
	local state = mine()
	if state == nil then
		PartyController.Close()
		return
	end
	local now = os.clock()
	if message and now > message.Until then
		message = nil
	end
	local wait = asked
	if wait then
		if not wait.Lead and #state.Expeditions > wait.Parties then
			-- They are on their way: that is to be seen among the trips
			asked = nil
			PartyController.Close()
			local trips: any = controllers.ExpeditionController
			if trips then
				trips.Open()
			end
			return
		elseif now > wait.Until then
			asked = nil
		end
	end
	choose(state)
	local can, reason = Parties.CanGo(state, chosen.Level, chosen.Hero, chosen.Crew)
	view.SetPlan(plan(state, can and asked == nil))
	view.SetGear(if dressing then wardrobe(state) else nil)
	if message then
		view.SetSub(message.Text, true)
	elseif dressing then
		view.SetSub(`For {InsideConfig.Heroes[chosen.Hero].Name}`, false)
	elseif asked then
		view.SetSub("They take their lanterns...", false)
	elseif reason then
		view.SetSub(reason, true)
	elseif Endless.IsFloor(chosen.Level) then
		local deepestFloor = depth(state)
		local more = if Endless.Marks(deepestFloor) > 0 then " Tap again for another start." else ""
		view.SetSub(`{DeepConfig.Levels[chosen.Level].Name}. Your record: floor {deepestFloor}.{more}`, false)
	else
		view.SetSub(`Level {chosen.Level}, {DeepConfig.Levels[chosen.Level].Name}`, false)
	end
end

function PartyController.IsOpen(): boolean
	return open
end

function PartyController.Close()
	if open then
		open = false
		asked, message = nil, nil
		view.Open(false)
		GuiService.SelectedObject = nil
	end
end

-- For the door of the mine and the key of the HUD.
function PartyController.Open()
	local state, hud = mine(), controllers.HudController
	if open or view == nil or state == nil or controllers.TownStore.IsFighting() or (hud and not hud.CloseSheets()) then
		return
	end
	open = true
	dressing = false
	Remotes.FireServer("PartyLook")
	choose(state)
	if Parties.Count(chosen.Crew) < PartyConfig.Least then
		chosen.Crew = suggest(state)
	end
	view.Open(true)
	refresh()
	if Screen.Input() == "Gamepad" then
		GuiService.SelectedObject = view.First()
	end
end

local function go(seconds: number)
	local state = mine()
	if state == nil or asked then
		return
	end
	asked = { Lead = seconds == 0, Until = os.clock() + ANSWER_SECONDS, Parties = #state.Expeditions }
	message = nil
	Remotes.FireServer("PartyGo", chosen.Level, chosen.Hero, chosen.Crew, seconds)
	Feel.Buzz("Place")
	refresh()
end

function PartyController:Init(loaded: { [string]: any })
	controllers = loaded
	local mount = Screen.Mount("TownParty", 9, function(width: number, height: number)
		view.Apply(width, height)
	end)
	view = PartyView.new(mount.Root, PartyConfig.HeroOrder, #PartyConfig.Depths, PartyConfig.Order, {
		Close = PartyController.Close,
		Gear = function()
			dressing = not dressing
			message = nil
			refresh()
		end,
		Piece = function(id: string)
			piece = id
			refresh()
		end,
		Wear = function(id: string)
			message = nil
			Remotes.FireServer("WearGear", chosen.Hero, id)
			Feel.Buzz("Tap")
		end,
		Hero = function(id: string)
			chosen.Hero = id
			refresh()
		end,
		Level = function(level: number)
			local state = mine()
			if state and level > deepest(state) then
				message = {
					Text = `Lead a party to the shaft on level {level - 1} first.`,
					Until = os.clock() + MESSAGE_SECONDS,
				}
				refresh()
				return
			end
			message = nil
			chosen.Level = level
			refresh()
		end,
		Floor = function()
			local state = mine()
			local start = if state then Endless.Start(depth(state)) else nil
			if start then
				-- One landmark higher with every tap, then the deepest again
				local up = chosen.Level - EndlessConfig.Block
				chosen.Level = if Endless.IsFloor(chosen.Level) and Endless.IsFloor(up) then up else start
				refresh()
			end
		end,
		People = function(kind: string, change: number)
			local state = mine()
			if state then
				local most = PartyConfig.Most - Parties.Count(chosen.Crew) + (chosen.Crew[kind] or 0)
				local count =
					math.clamp((chosen.Crew[kind] or 0) + change, 0, math.min(most, Parties.Free(state, kind)))
				chosen.Crew[kind] = if count > 0 then count else nil
				refresh()
			end
		end,
		Lead = function()
			go(0)
		end,
		Send = function()
			go(chosen.Seconds)
		end,
		Time = function()
			local index = table.find(ExpeditionConfig.Seconds, chosen.Seconds) or 0
			chosen.Seconds = ExpeditionConfig.Seconds[index % #ExpeditionConfig.Seconds + 1]
			refresh()
		end,
	})
end

function PartyController:Start()
	controllers.TownStore.Changed:Connect(function(townId: number)
		if townId == player.UserId then
			refresh()
		end
	end)
	local deep: any = controllers.DeepController
	if deep then
		deep.Changed:Connect(PartyController.Close)
	end
	for _, set in PartyArt.Sets do
		Meshes.When(set, function()
			if open then
				view.Redraw()
			end
		end)
	end
	Remotes.OnClientEvent("Notify", function(text: string, tone: string)
		-- The HUD's own message lies under the sheet
		if open and tone == "Bad" then
			message = { Text = text, Until = os.clock() + MESSAGE_SECONDS }
			asked = nil
			refresh()
		end
	end)
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if open and input.KeyCode == Enum.KeyCode.ButtonB then
			PartyController.Close()
		end
	end)
	while true do
		task.wait(0.5)
		if open and controllers.TownStore.IsFighting() then
			PartyController.Close()
		else
			refresh()
		end
	end
end

return PartyController
