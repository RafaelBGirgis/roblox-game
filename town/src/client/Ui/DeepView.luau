--!strict
-- The screens of the Deep: health, bag, party, danger, the three keys, the way home, the anvil and the lift. DeepController
-- feeds it; it decides nothing.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)
local DeepPlace = require(Shared.DeepPlace)
local DeepSim = require(Shared.Sim.DeepSim)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local InsideConfig = require(Shared.Config.InsideConfig)
local PartyConfig = require(Shared.Config.PartyConfig)
local PowerConfig = require(Shared.Config.PowerConfig)

local MoveKey = require(script.Parent.Parent:WaitForChild("Battle").MoveKey)
local DeepIcons = require(script.Parent.DeepIcons)
local DeepLayout = require(script.Parent.DeepLayout)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Theme = require(script.Parent.Theme)

export type Mode = "None" | "Door" | "Camp" | "Mine"
export type Place = "Anvil" | "Lift" | "Stair" | "Door" | "Smith" | "Keeper" | "Cook" | "Shelf"
export type Tone = "Info" | "Good" | "Bad"
export type Mark = { Name: string, Angle: number, Far: number }
export type Actions = {
	HitDown: () -> (),
	HitUp: () -> (),
	Dash: () -> (),
	Skill: () -> (),
	Leave: () -> (), -- the player said yes
	Use: (place: Place) -> (),
	Go: (level: number) -> (),
	Buy: (id: string) -> (),
	Closed: () -> (), -- the anvil or the lift was put away
}

local RULES = DeepConfig.Rules
local MOST_DANGER = RULES.Danger.Most
local MAX_LOOT = 4
local LOOT_SECONDS = 1.6
local CENTER = Enum.TextXAlignment.Center

local TONES: { [Tone]: Color3 } = { Info = Theme.Sky, Good = Theme.Leaf, Bad = Theme.Berry }
local PLACES: { [Place]: { Text: string, Icon: string, Color: Color3 } } = {
	Anvil = { Text = "Anvil", Icon = "Anvil", Color = Theme.Persimmon },
	Lift = { Text = "Ride", Icon = "Lift", Color = Theme.Leaf },
	Stair = { Text = "Go home", Icon = "Up", Color = Theme.Sky },
	Door = { Text = "The mine", Icon = "Down", Color = Theme.Wood },
	Smith = { Text = "Talk", Icon = "Talk", Color = Theme.Honey },
	Keeper = { Text = "Talk", Icon = "Talk", Color = Theme.Honey },
	Cook = { Text = "Talk", Icon = "Talk", Color = Theme.Honey },
	Shelf = { Text = "Finds", Icon = "Shelf", Color = Theme.Wood },
}
-- Where a find that is still missing is: the guardian's, the group's, the secret room's
local FIND_HINTS = { "The guardian has it.", "A riddle of this level.", "Behind a cracked wall." }
local REWARD_WORDS: { [string]: string } =
	{ Health = "health", Fist = "fist", Pick = "pick", Bag = "bag", Heal = "healing" }
local SPEECH_SECONDS = 6
local LAST = #DeepConfig.Levels -- the endless depths are below it
local MARKS: { [string]: Color3 } = {
	Lift = Theme.Leaf,
	Shaft = Theme.Sky,
	Stash = Theme.Honey,
	Guardian = Theme.Berry,
	Seal = Theme.Berry,
	Coffer = Theme.Berry,
}
local MOODS =
	{ "Quiet", "Quiet", "Restless", "Restless", "Dangerous", "Dangerous", "Very dangerous", "Get out!", "Get out!" }

-- Which number of DeepSim's stats a power changes, and how to say it
local POWERS: { [string]: { Icon: string, Color: Color3, Stat: string, Word: string, After: string } } = {
	Skin = { Icon = "HeartPale", Color = Theme.Berry, Stat = "Health", Word = "Health", After = "" },
	Fists = { Icon = "Shove", Color = Theme.Persimmon, Stat = "Fist", Word = "Hits for", After = "" },
	Pick = { Icon = "Dig", Color = Theme.Wood, Stat = "Pick", Word = "Digs for", After = "" },
	Bag = { Icon = "BagPale", Color = Theme.Leaf, Stat = "Bag", Word = "Carries", After = "" },
	Core = { Icon = "Core", Color = Theme.Sky, Stat = "Heal", Word = "Heals", After = " a second" },
}

local powerOrder: { string } = {}
for id in PowerConfig do
	table.insert(powerOrder, id)
end
table.sort(powerOrder, function(a: string, b: string): boolean
	return PowerConfig[a].Order < PowerConfig[b].Order
end)

local function goodsInOrder(goods: { [string]: number }): { string }
	local list: { string } = {}
	for good, amount in goods do
		if GoodsConfig[good] and amount > 0 then
			table.insert(list, good)
		end
	end
	table.sort(list, function(a: string, b: string): boolean
		return GoodsConfig[a].Order < GoodsConfig[b].Order
	end)
	return list
end

local function short(value: number): string
	local rounded = math.floor(value * 10 + 0.5) / 10
	return if rounded % 1 == 0 then string.format("%d", rounded) else string.format("%.1f", rounded)
end

-- What can be found on a level, most precious first
local function foundOn(level: number): { string }
	local has: { [string]: boolean } = {}
	for kind in DeepConfig.Levels[level].Veins do
		for good in DeepConfig.Veins[kind].Loot do
			has[good] = true
		end
	end
	local list: { string } = {}
	for index = #DeepConfig.Worth, 1, -1 do
		if has[DeepConfig.Worth[index]] then
			table.insert(list, DeepConfig.Worth[index])
		end
	end
	return list
end

local DeepView = {}

local function icon(name: string, props: { [string]: any }): Frame
	local holder = Kit.Box(props)
	DeepIcons.Draw(name, holder)
	return holder
end

-- What a good looks like, a little larger than the words beside it
local function dot(parent: Instance, good: string, x: number, y: UDim, size: number): Frame
	return Kit.Icon(good, {
		Name = "Dot",
		Position = UDim2.new(UDim.new(0, x - 3), y - UDim.new(0, 3)),
		Size = UDim2.fromOffset(size + 6, size + 6),
		Parent = parent,
	})
end

function DeepView.new(root: Frame, actions: Actions)
	local view = { CardFirst = nil :: GuiObject? }
	local mode: Mode = "None"
	local state: DeepPlace.State? = nil
	local width, height, touch = 360, 640, true
	local layout: DeepLayout.Mine? = nil
	local open: "Anvil" | "Lift" | "Shelf" | nil = nil

	-- Down there -------------------------------------------------------------------------------------------------
	local hud = Kit.Box({ Name = "Hud", Size = UDim2.fromScale(1, 1), ZIndex = 2, Visible = false, Parent = root })

	-- Red edges when it hurts
	local edges = Kit.Box({ Name = "Hurt", Size = UDim2.fromScale(1, 1), ZIndex = 1, Visible = false, Parent = root })
	local edgeFrames: { Frame } = {}
	for side = 0, 3 do
		local upright = side % 2 == 1
		local edge = Kit.new("Frame", {
			Name = "Edge" .. side,
			BackgroundColor3 = Theme.Berry,
			AnchorPoint = Vector2.new(if side == 1 then 1 else 0, if side == 2 then 1 else 0),
			Position = if side == 1
				then UDim2.new(1, 200, 0, 0)
				elseif side == 2 then UDim2.new(0, 0, 1, 200)
				elseif side == 0 then UDim2.fromOffset(0, -200)
				else UDim2.fromOffset(-200, 0),
			Size = if upright then UDim2.new(0.16, 200, 1, 0) else UDim2.new(1, 0, 0.16, 200),
			Parent = edges,
		})
		Kit.new("UIGradient", {
			Rotation = ({ 90, 180, 270, 0 })[side + 1],
			Transparency = NumberSequence.new(0, 1),
			Parent = edge,
		})
		edgeFrames[side + 1] = edge
	end
	local hurtCount = 0

	-- Health
	local health = Kit.Panel({ Name = "Health", Parent = hud })
	icon("Heart", { Position = UDim2.new(0, 7, 0.5, -14), Size = UDim2.fromOffset(28, 28), Parent = health })
	local healthBar = Kit.Bar({
		Name = "Bar",
		Position = UDim2.new(0, 42, 1, -17),
		Size = UDim2.new(1, -52, 0, 11),
		Parent = health,
	}, Theme.Leaf)
	local healthText = Kit.Label({
		Name = "Number",
		Heading = true,
		TextSize = 17,
		Position = UDim2.fromOffset(42, 3),
		Size = UDim2.new(1, -52, 0, 22),
		Parent = health,
	})

	-- Bag: how full, and with what
	local bag = Kit.Panel({ Name = "Bag", Parent = hud })
	icon("Bag", { Position = UDim2.new(0, 8, 0.5, -13), Size = UDim2.fromOffset(26, 26), Parent = bag })
	local bagText = Kit.Label({
		Name = "Number",
		Heading = true,
		TextSize = 17,
		Position = UDim2.fromOffset(42, 3),
		Size = UDim2.fromOffset(70, 22),
		Parent = bag,
	})
	local bagWord = Kit.Label({
		Name = "Word",
		Heading = true,
		TextSize = 13,
		TextColor3 = Theme.Bad,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.new(1, -60, 0, 4),
		Size = UDim2.fromOffset(50, 20),
		Parent = bag,
	})
	local bagTrack = Kit.new("Frame", {
		Name = "Track",
		BackgroundColor3 = Theme.Well,
		Position = UDim2.new(0, 42, 1, -17),
		Size = UDim2.new(1, -52, 0, 11),
		Parent = bag,
	})
	Kit.Corner(bagTrack, 4)
	local bagFills: { [string]: Frame } = {}
	for _, good in DeepConfig.Worth do
		bagFills[good] = Kit.new("Frame", {
			Name = good,
			BackgroundColor3 = GoodsConfig[good].Color,
			Size = UDim2.fromScale(0, 1),
			Visible = false,
			Parent = bagTrack,
		})
		Kit.Corner(bagFills[good], 3)
	end

	-- The hero, how far they are to their next level, and who still stands
	local party = Kit.Panel({ Name = "Party", Parent = hud })
	local partyName = Kit.Label({
		Name = "Name",
		Heading = true,
		TextSize = 15,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(9, 3),
		Size = UDim2.new(1, -62, 0, 19),
		Parent = party,
	})
	local partyIcon =
		icon("Person", { Position = UDim2.new(1, -70, 0, 4), Size = UDim2.fromOffset(17, 17), Parent = party })
	local partyCount = Kit.Label({
		Name = "Count",
		Heading = true,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.new(1, -56, 0, 3),
		Size = UDim2.fromOffset(48, 19), -- as wide as 12/12
		Parent = party,
	})
	local partyBar = Kit.Bar({
		Name = "Bar",
		Position = UDim2.new(0, 9, 1, -12),
		Size = UDim2.new(1, -18, 0, 7),
		Parent = party,
	}, Theme.Honey)

	-- Where one is and how dangerous it has become
	local danger = Kit.Panel({ Name = "Danger", Parent = hud })
	local dangerEdge = danger:FindFirstChildOfClass("UIStroke") :: UIStroke
	local levelName = Kit.Label({
		Name = "Level",
		Heading = true,
		TextSize = 15,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(9, 4),
		Size = UDim2.new(1, -18, 0, 18),
		Parent = danger,
	})
	local dangerWord = Kit.Label({
		Name = "Word",
		TextSize = 12,
		TextColor3 = Theme.TextSoft,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.new(1, -107, 0, 4),
		Size = UDim2.fromOffset(98, 18),
		Parent = danger,
	})
	local pips: { { Fill: Frame, Shown: number } } = {}
	for index = 1, MOST_DANGER do
		local track = Kit.new("Frame", {
			Name = "Pip" .. index,
			BackgroundColor3 = Theme.Well,
			Position = UDim2.new((index - 1) / MOST_DANGER * 0.94 + 0.03, 1, 1, -17),
			Size = UDim2.new(0.94 / MOST_DANGER, -3, 0, 10),
			Parent = danger,
		})
		Kit.Corner(track, 4)
		local fill = Kit.new("Frame", {
			Name = "Fill",
			BackgroundColor3 = if index <= 3
				then Theme.Leaf:Lerp(Theme.Honey, (index - 1) / 2)
				else Theme.Honey:Lerp(Theme.Berry, math.min(1, (index - 3) / (MOST_DANGER - 4))),
			Size = UDim2.fromScale(0, 1),
			Visible = false,
			Parent = track,
		})
		Kit.Corner(fill, 4)
		pips[index] = { Fill = fill, Shown = 0 }
	end
	local dangerStep = 0

	-- Leaving, asked twice
	local confirm: Frame
	local confirmTitle: TextLabel, confirmText: TextLabel
	local function askLeave(ask: boolean)
		confirm.Visible = ask
		if not ask then
			return
		end
		local now = state
		if mode == "Camp" then
			confirmTitle.Text, confirmText.Text = "Go home?", "Everybody comes along, back up to your golem."
		elseif now and now.Lift == nil and next(now.Bag) then
			confirmTitle.Text, confirmText.Text = "Give up here?", "You lose half your bag. At a lift you keep it all."
		else
			confirmTitle.Text, confirmText.Text = "Go home?", "Everybody comes along. Nothing gets lost."
		end
	end
	local leave = Kit.Key({ Name = "Leave", Color = Theme.Stone, Parent = hud }, function()
		askLeave(not confirm.Visible)
	end)
	icon("Leave", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(24, 24),
		Parent = leave.Face,
	})
	confirm = Kit.Panel({ Name = "Confirm", Radius = 18, Visible = false, Active = true, ZIndex = 8, Parent = hud })
	confirmTitle = Kit.Label({
		Name = "Title",
		Heading = true,
		TextSize = 18,
		TextXAlignment = CENTER,
		Position = UDim2.fromOffset(8, 6),
		Size = UDim2.new(1, -16, 0, 24),
		Parent = confirm,
	})
	confirmText = Kit.Label({
		Name = "Text",
		TextSize = 13,
		TextColor3 = Theme.TextSoft,
		TextWrapped = true,
		TextXAlignment = CENTER,
		Position = UDim2.fromOffset(12, 30),
		Size = UDim2.new(1, -24, 0, 36),
		Parent = confirm,
	})
	local leaveYes = Kit.Key({
		Name = "Yes",
		Text = "Leave",
		TextSize = 17,
		Color = Theme.Berry,
		Position = UDim2.fromOffset(12, 72),
		Size = UDim2.new(0.5, -18, 0, 46),
		Parent = confirm,
	}, function()
		askLeave(false)
		actions.Leave()
	end)
	Kit.Key({
		Name = "No",
		Text = "Stay",
		TextSize = 17,
		Color = Theme.Leaf,
		Position = UDim2.new(0.5, 6, 0, 72),
		Size = UDim2.new(0.5, -18, 0, 46),
		Parent = confirm,
	}, function()
		askLeave(false)
	end)

	-- Compass
	type MarkView = { Root: Frame, Arrow: Frame, Label: TextLabel, Name: string, Text: string, Turn: number }
	local markViews: { MarkView } = {}
	for index = 1, 3 do
		local chip = Kit.Panel({ Name = "Way" .. index, Radius = 10, Visible = false, Parent = hud })
		local round = Kit.new("Frame", {
			Name = "Round",
			Position = UDim2.new(0, 3, 0.5, -12),
			Size = UDim2.fromOffset(24, 24),
			Parent = chip,
		})
		Kit.Corner(round, 12)
		local arrow = icon("Up", {
			Name = "Arrow",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(16, 16),
			Parent = round,
		})
		markViews[index] = {
			Root = chip,
			Arrow = arrow,
			Label = Kit.Label({
				Name = "Text",
				TextSize = 12,
				Position = UDim2.fromOffset(31, 0),
				Size = UDim2.new(1, -34, 1, 0),
				Parent = chip,
			}),
			Name = "",
			Text = "",
			Turn = 999,
		}
	end

	-- The big one
	-- Two of them on some floors of the endless depths: they share the place
	local bosses = {}
	for index = 1, 2 do
		local place = Kit.Panel({ Name = "Boss" .. index, Radius = 12, Visible = false, Parent = hud })
		bosses[index] = {
			Root = place,
			Name = Kit.Label({
				Name = "Name",
				Heading = true,
				TextSize = 14,
				TextXAlignment = CENTER,
				Position = UDim2.fromOffset(6, 1),
				Size = UDim2.new(1, -12, 0, 17),
				Parent = place,
			}),
			Bar = Kit.Bar({
				Name = "Bar",
				Position = UDim2.new(0, 10, 1, -14),
				Size = UDim2.new(1, -20, 0, 9),
				Parent = place,
			}, Theme.Berry),
		}
	end
	local bossCount = 0
	local function placeBosses(place: Layout.Rect)
		local gap = 6
		local wide = if bossCount > 1 then (place.W - gap) / 2 else place.W
		for index, one in bosses do
			Layout.Place(one.Root, { X = place.X + (index - 1) * (wide + gap), Y = place.Y, W = wide, H = place.H })
		end
	end

	-- What opens the shaft of a floor in the endless depths: in the same place, while no guardian is awake
	local hasGoal = false
	local goal = Kit.Panel({ Name = "Goal", Radius = 12, Visible = false, Parent = hud })
	local goalName = Kit.Label({
		Name = "Name",
		Heading = true,
		TextSize = 14,
		TextXAlignment = CENTER,
		Position = UDim2.fromOffset(6, 1),
		Size = UDim2.new(1, -12, 0, 17),
		Parent = goal,
	})
	local goalBar = Kit.Bar({
		Name = "Bar",
		Position = UDim2.new(0, 10, 1, -14),
		Size = UDim2.new(1, -20, 0, 9),
		Parent = goal,
	}, Theme.Honey)

	-- One line of help, and big news
	local notice = Kit.Panel({ Name = "Notice", Radius = 12, Visible = false, Parent = hud })
	local noticeText = Kit.Label({
		Name = "Text",
		Text = "", -- the banner asks whether a line waits underneath
		Heading = true,
		TextSize = 15,
		TextColor3 = Theme.OnColor,
		TextXAlignment = CENTER,
		TextWrapped = true,
		Position = UDim2.fromOffset(6, 0),
		Size = UDim2.new(1, -12, 1, 0),
		Parent = notice,
	})
	local noticeCount, bannerCount, downCount = 0, 0, 0
	local banner = Kit.Panel({
		Name = "Banner",
		BackgroundColor3 = Theme.Persimmon,
		Edge = Theme.OnColor,
		Radius = 20,
		ZIndex = 4,
		Visible = false,
		Parent = hud,
	})
	local speech =
		Kit.Panel({ Name = "Speech", Edge = Theme.Honey, Radius = 16, ZIndex = 5, Visible = false, Parent = hud })
	local speechCount = 0
	local badge = Kit.new("Frame", {
		Name = "Badge",
		BackgroundColor3 = Theme.Honey,
		Position = UDim2.fromOffset(8, 8),
		Size = UDim2.fromOffset(40, 36),
		Parent = speech,
	})
	Kit.Corner(badge, 12)
	icon("Talk", { Position = UDim2.fromOffset(9, 7), Size = UDim2.fromOffset(22, 22), Parent = badge })
	local speechName = Kit.Label({
		Name = "Name",
		Heading = true,
		TextSize = 15,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(58, 6),
		Size = UDim2.new(1, -66, 0, 18),
		Parent = speech,
	})
	local speechText = Kit.Label({
		Name = "Text",
		TextSize = 14,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(58, 25),
		Size = UDim2.new(1, -66, 1, -29),
		Parent = speech,
	})
	local bannerTitle = Kit.Label({
		Name = "Title",
		Heading = true,
		TextColor3 = Theme.OnColor,
		TextXAlignment = CENTER,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(8, 6),
		Size = UDim2.new(1, -16, 0, 36),
		Parent = banner,
	})
	local bannerSub = Kit.Label({
		Name = "Sub",
		TextSize = 14,
		TextColor3 = Theme.OnColor,
		TextXAlignment = CENTER,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		Position = UDim2.fromOffset(10, 43),
		Size = UDim2.new(1, -20, 1, -46),
		Parent = banner,
	})
	local wake = Kit.Panel({
		Name = "Wake",
		BackgroundColor3 = Theme.Persimmon,
		Edge = Theme.OnColor,
		Radius = 14,
		ZIndex = 4,
		Visible = false,
		Parent = hud,
	})
	local wakeCount = 0
	local wakeName = Kit.Label({
		Name = "Title",
		Heading = true,
		TextSize = 16,
		TextColor3 = Theme.OnColor,
		TextXAlignment = CENTER,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(8, 4),
		Size = UDim2.new(1, -16, 0, 18),
		Parent = wake,
	})
	local wakeText = Kit.Label({
		Name = "Sub",
		TextSize = 13,
		TextColor3 = Theme.OnColor,
		TextXAlignment = CENTER,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(8, 22),
		Size = UDim2.new(1, -16, 0, 17),
		Parent = wake,
	})
	local down = Kit.Panel({ Name = "Down", Radius = 22, ZIndex = 9, Visible = false, Parent = hud })
	Kit.Label({
		Name = "Title",
		Heading = true,
		Text = "Your hero was knocked out",
		TextSize = 24,
		TextXAlignment = CENTER,
		Position = UDim2.fromOffset(10, 16),
		Size = UDim2.new(1, -20, 0, 32),
		Parent = down,
	})
	local downText = Kit.Label({
		Name = "Text",
		Text = "",
		TextSize = 15,
		TextColor3 = Theme.TextSoft,
		TextWrapped = true,
		TextXAlignment = CENTER,
		Position = UDim2.fromOffset(14, 56),
		Size = UDim2.new(1, -28, 0, 48),
		Parent = down,
	})

	-- What goes into the bag
	local loot = Kit.Box({ Name = "Loot", Parent = hud })
	type LootView = { Root: Frame, Dot: Frame, Label: TextLabel, Shown: number }
	local lootViews: { LootView } = {}
	for index = 1, MAX_LOOT do
		local row = Kit.new("Frame", {
			Name = "Loot" .. index,
			BackgroundColor3 = Theme.Slate,
			Size = UDim2.fromOffset(108, DeepLayout.LootRow - 2),
			Visible = false,
			Parent = loot,
		})
		Kit.Corner(row)
		lootViews[index] = {
			Root = row,
			Dot = dot(row, "Stone", 5, UDim.new(0.5, -6), 12),
			Label = Kit.Label({
				Heading = true,
				TextSize = 14,
				Position = UDim2.fromOffset(23, 0),
				Size = UDim2.new(1, -25, 1, 0),
				Parent = row,
			}),
			Shown = 0,
		}
	end
	local nextLoot = 0

	-- Keys
	local held = { Hit = false, Dash = false, Skill = false }
	local hit = MoveKey.new(hud, "Hit", "Hit", Theme.Persimmon, function()
		held.Hit = true
		actions.HitDown()
	end, function()
		held.Hit = false
		actions.HitUp()
	end)
	local hitIcon = hit.Root:FindFirstChild("Icon", true)
	if hitIcon then
		DeepIcons.Draw("Dig", hitIcon :: Frame)
	end
	local dash = MoveKey.new(hud, "Dash", "Dash", Theme.Sky, function()
		held.Dash = true
		actions.Dash()
	end, function()
		held.Dash = false
	end)
	-- The rune has the colour and the sign of whoever leads, so it is made when that is known
	local rune: MoveKey.MoveKey? = nil
	local runeOf, runeHint = "", nil :: string?
	local runeWait = 1
	local function showRune(hero: string)
		local config = PartyConfig.Heroes[hero]
		if hero == runeOf or config == nil then
			return
		end
		if rune then
			rune.Root:Destroy()
		end
		runeOf = hero
		local shown = config.Skill.Color:Lerp(Theme.Shade, 0.22) -- white must stay readable on it
		local key = MoveKey.new(hud, "Skill", "Rune", shown, function()
			held.Skill = true
			actions.Skill()
		end, function()
			held.Skill = false
		end)
		local sign = key.Root:FindFirstChild("Icon", true)
		if sign then
			DeepIcons.Draw(config.Skill.Kind, sign :: Frame)
		end
		if layout then
			key.Apply(layout.Skill, layout.Round, runeHint)
		end
		key.Root.Visible = mode == "Mine"
		rune = key
	end
	local nearPlace: Place? = nil
	local nearKeys: { [string]: Kit.Key } = {}
	for place, look in PLACES do
		local key = Kit.Key({
			Name = "Near" .. place,
			Text = look.Text,
			TextSize = 20,
			Color = look.Color,
			Parent = root,
		}, function()
			actions.Use(place)
		end)
		icon(look.Icon, {
			Name = "Icon",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 14, 0.5, 0),
			Size = UDim2.fromOffset(28, 28),
			Parent = key.Face,
		})
		if key.Label then
			key.Label.Position = UDim2.fromOffset(46, 0)
			key.Label.Size = UDim2.new(1, -56, 1, 0)
		end
		key.Root.ZIndex = 3
		key.Root.Visible = false
		nearKeys[place] = key
	end

	-- The sheet for the anvil and the lift ------------------------------------------------------------------------
	local shade: TextButton = Kit.new("TextButton", {
		Name = "Shade",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 10,
		Visible = false,
		Parent = root,
	})
	Kit.Dim(shade, 0.5)
	local sheet = Kit.Panel({ Name = "Sheet", Carved = true, Active = true, Parent = shade })
	local sheetTitle = Kit.Label({
		Name = "Title",
		Heading = true,
		TextSize = 23,
		Position = UDim2.fromOffset(18, 6),
		Size = UDim2.new(1, -80, 0, 44),
		Parent = sheet,
	})
	local close = Kit.Key({
		Name = "Close",
		Icon = "Close",
		IconSize = 18,
		Color = Theme.Stone,
		Position = UDim2.new(1, -50, 0, 6),
		Size = UDim2.fromOffset(Theme.Tap, Theme.Tap),
		Parent = sheet,
	}, function()
		view.Close()
	end)
	shade.Activated:Connect(function()
		view.Close()
	end)
	local function newList(name: string): ScrollingFrame
		return Kit.new("ScrollingFrame", {
			Name = name,
			BackgroundTransparency = 1,
			ScrollBarThickness = 5,
			ScrollBarImageColor3 = Theme.Edge,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			CanvasSize = UDim2.new(),
			Visible = false,
			Parent = sheet,
		})
	end
	local anvilList, liftList, shelfList = newList("Anvil"), newList("Lift"), newList("Shelf")

	local function newRow(list: ScrollingFrame, name: string): Frame
		local row = Kit.new("Frame", { Name = name, BackgroundColor3 = Theme.Well, Parent = list })
		Kit.Corner(row)
		return row
	end

	-- Coloured dots with a number or a name; each is as wide as `each`
	local function chips(holder: Frame, list: { { Good: string, Text: string, Bad: boolean } }, each: number)
		holder:ClearAllChildren()
		for index, chip in list do
			local x = (index - 1) * each
			dot(holder, chip.Good, x, UDim.new(0.5, -6), 12)
			Kit.Label({
				Text = chip.Text,
				TextSize = 12,
				TextColor3 = if chip.Bad then Theme.Bad else Theme.Text,
				Position = UDim2.fromOffset(x + 15, 0),
				Size = UDim2.new(0, each - 16, 1, 0),
				Parent = holder,
			})
		end
	end

	type PowerRow = { Root: Frame, Name: TextLabel, Gain: TextLabel, Cost: Frame, Key: Kit.Key, Shown: string }
	local powerRows: { [string]: PowerRow } = {}
	for _, id in powerOrder do
		local look = POWERS[id]
		local row = newRow(anvilList, id)
		local round = Kit.new("Frame", {
			Name = "Round",
			BackgroundColor3 = if look then look.Color else Theme.Stone,
			Position = UDim2.fromOffset(8, 7),
			Size = UDim2.fromOffset(38, 38),
			Parent = row,
		})
		Kit.Corner(round, 19)
		icon(if look then look.Icon else "Hammer", {
			Position = UDim2.fromOffset(8, 8),
			Size = UDim2.fromOffset(22, 22),
			Parent = round,
		})
		powerRows[id] = {
			Root = row,
			Name = Kit.Label({
				Name = "Name",
				Heading = true,
				TextSize = 16,
				Position = UDim2.fromOffset(54, 2),
				Size = UDim2.new(1, -60, 0, 18),
				Parent = row,
			}),
			Gain = Kit.Label({
				Name = "Gain",
				TextSize = 13,
				TextColor3 = Theme.TextSoft,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(54, 19),
				Size = UDim2.new(1, -60, 0, 16),
				Parent = row,
			}),
			Cost = Kit.Box({ Name = "Cost", Parent = row }),
			Key = Kit.Key({
				Name = "Buy",
				Text = "Forge",
				TextSize = 17,
				Color = Theme.Persimmon,
				Parent = row,
			}, function()
				actions.Buy(id)
			end),
			Shown = "",
		}
	end

	local function drawAnvil()
		local place = DeepLayout.Anvil(width, height)
		Layout.Place(sheet, place.Panel)
		sheetTitle.Text = "The Anvil"
		anvilList.Position = UDim2.fromOffset(10, place.Top)
		anvilList.Size = UDim2.new(1, -20, 1, -place.Top - 8)
		anvilList.CanvasSize = UDim2.fromOffset(0, place.RowHeight * #powerOrder)
		local across = place.Panel.W - 20 - (if place.Scrolls then 8 else 0)
		local now = state
		local power = if now then now.Power else {}
		local goods = if now then now.Goods else {}
		local before = DeepSim.StatsOf(power) :: any
		for index, id in powerOrder do
			local row = powerRows[id]
			local config, look = PowerConfig[id], POWERS[id]
			local level = math.floor(power[id] or 0)
			local cost = DeepSim.PowerCost(id, level)
			row.Root.Position = UDim2.fromOffset(0, (index - 1) * place.RowHeight)
			row.Root.Size = UDim2.fromOffset(across, place.RowHeight - 6)
			local free = place.RowHeight - 6
			-- Beside each other where it is wide; the price and the key under the words on a phone
			local textW = if place.Tall then across - 60 else across - place.KeyWidth - 70
			row.Name.Size = UDim2.fromOffset(textW, 18)
			row.Gain.Size = UDim2.fromOffset(textW, 15)
			local costW = across - place.KeyWidth - (if place.Tall then 24 else 70)
			row.Key.Root.Size = UDim2.fromOffset(place.KeyWidth, 44)
			row.Key.Root.Position =
				UDim2.fromOffset(across - place.KeyWidth - 8, if place.Tall then free - 48 else (free - 44) / 2)
			row.Cost.Position = UDim2.fromOffset(
				if place.Tall then 10 else 54,
				if place.Tall then free - 38 else math.min(free - 18, 40)
			)
			row.Cost.Size = UDim2.fromOffset(costW, if place.Tall then 24 else 18)
			row.Name.Text = `{config.Name}   {level} / {config.MostLevel}`

			-- The words change only with the level; the price also with what the town has
			local payable = cost ~= nil
			local list: { { Good: string, Text: string, Bad: boolean } } = {}
			local shown = `{level}|{costW}`
			if cost then
				for _, good in goodsInOrder(cost) do
					local have = math.floor(goods[good] or 0)
					local lacks = have < cost[good]
					payable = payable and not lacks
					table.insert(list, {
						Good = good,
						Text = if lacks then `{have}/{cost[good]} {good}` else `{cost[good]} {good}`,
						Bad = lacks,
					})
					shown ..= `|{have}`
				end
			end
			row.Key.SetEnabled(payable)
			row.Key.SetText(if cost == nil then "Done" elseif payable then "Forge" else "Need more")
			if row.Key.Label then
				row.Key.Label.TextSize = if payable or cost == nil then 17 else 14
			end
			if shown == row.Shown then
				continue
			end
			row.Shown = shown
			chips(row.Cost, list, math.min(108, costW / math.max(1, #list)))
			if look == nil then
				row.Gain.Text = config.Text
			elseif cost == nil then
				row.Gain.Text = `{look.Word} {short(before[look.Stat])}{look.After}. The best there is.`
			else
				local better = table.clone(power)
				better[id] = level + 1
				local after = DeepSim.StatsOf(better) :: any
				local text = `{look.Word} {short(before[look.Stat])} → {short(after[look.Stat])}{look.After}`
				if id == "Pick" then
					for _, vein in DeepConfig.Veins do
						if vein.Pick == level + 1 then
							text ..= `, breaks {vein.Name}!`
						end
					end
				end
				row.Gain.Text = text
			end
		end
	end

	-- The lift: a shaft with a stop for the camp, one for each level and one for all floors below them
	local ride: DeepLayout.Ride = { Current = 0, Deepest = 1, CanGoDown = false }
	type StopRow = { Root: Frame, Lamp: Frame, Name: TextLabel, Text: TextLabel, Finds: Frame, Key: Kit.Key, Lock: Frame }
	local rope = Kit.new("Frame", { Name = "Rope", BackgroundColor3 = Theme.TextSoft, ZIndex = 2, Parent = liftList })
	local cage = Kit.new("Frame", { Name = "Cage", BackgroundColor3 = Theme.Persimmon, ZIndex = 4, Parent = liftList })
	Kit.Corner(cage)
	icon("Lift", { Position = UDim2.fromOffset(6, 5), Size = UDim2.fromOffset(22, 22), Parent = cage })
	local stops: { [number]: StopRow } = {}
	-- The floor that the last stop leads to now
	local function goesTo(): number
		return if ride.Current >= LAST then ride.Current + 1 else ride.Floor or LAST + 1
	end
	for level = 0, LAST + 1 do
		local look: any = if level == 0 then DeepConfig.Camp else DeepConfig.Levels[level]
		local row = newRow(liftList, "Stop" .. level)
		-- The rock of that depth, with the shaft cut through it
		local rock = Kit.new("Frame", {
			Name = "Rock",
			BackgroundColor3 = look.Rock,
			Size = UDim2.new(0, 50, 1, 0),
			Parent = row,
		})
		Kit.Corner(rock, 14)
		Kit.new("Frame", {
			Name = "Shaft",
			BackgroundColor3 = look.Fog,
			Position = UDim2.fromOffset(9, 0),
			Size = UDim2.new(0, 32, 1, 0),
			Parent = rock,
		})
		local lamp = Kit.new("Frame", {
			Name = "Lamp",
			BackgroundColor3 = look.Glow,
			Position = UDim2.new(0, 20, 0.5, -5),
			Size = UDim2.fromOffset(10, 10),
			ZIndex = 3,
			Parent = rock,
		})
		Kit.Corner(lamp, 5)
		local finds = Kit.Box({ Name = "Finds", Parent = row })
		if level > 0 then
			local list = {}
			for _, good in foundOn(level) do
				table.insert(list, { Good = good, Text = good, Bad = false })
			end
			chips(finds, list, 56)
		end
		local lock = Kit.Icon("Lock", { Name = "Lock", Size = UDim2.fromOffset(24, 24), Parent = row })
		stops[level] = {
			Root = row,
			Lamp = lamp,
			Name = Kit.Label({
				Name = "Name",
				Heading = true,
				Text = if level == 0
					then look.Name
					elseif level > LAST then "The Endless Depths"
					else `{level}  {look.Name}`,
				TextSize = 16,
				Position = UDim2.fromOffset(60, 3),
				Size = UDim2.new(1, -66, 0, 18),
				Parent = row,
			}),
			Text = Kit.Label({
				Name = "Text",
				TextSize = 12,
				TextColor3 = Theme.TextSoft,
				TextWrapped = true,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextYAlignment = Enum.TextYAlignment.Top,
				Parent = row,
			}),
			Finds = finds,
			Key = Kit.Key({ Name = "Go", Text = "Go", TextSize = 18, Color = Theme.Leaf, Parent = row }, function()
				actions.Go(if level > LAST then goesTo() else level)
			end),
			Lock = lock,
		}
	end

	local function drawLift()
		local place = DeepLayout.Lift(width, height)
		Layout.Place(sheet, place.Panel)
		sheetTitle.Text = "The Lift"
		liftList.Position = UDim2.fromOffset(10, place.Top)
		liftList.Size = UDim2.new(1, -20, 1, -place.Top - 8)
		local count = LAST + 2
		liftList.CanvasSize = UDim2.fromOffset(0, place.RowHeight * count)
		local across = place.Panel.W - 20 - (if place.Scrolls then 8 else 0)
		local rowH = place.RowHeight - 4
		for level, stop in stops do
			local can = DeepLayout.Stop(level, ride)
			stop.Root.Position = UDim2.fromOffset(0, level * place.RowHeight)
			stop.Root.Size = UDim2.fromOffset(across, rowH)
			local right = across - place.KeyWidth - 8
			stop.Key.Root.Position = UDim2.fromOffset(right, math.floor((rowH - 44) / 2))
			stop.Key.Root.Size = UDim2.fromOffset(place.KeyWidth, 44)
			stop.Key.Root.Visible = can == "Go"
			stop.Lock.Position = UDim2.fromOffset(right + (place.KeyWidth - 24) / 2, (rowH - 24) / 2)
			stop.Lock.Visible = can == "Locked"
			-- Where it is wide, what is found stands at the right of the words; those of the depths need the room
			local findsW = if place.Tall or level == 0 or level > LAST then 0 else math.min(232, right - 60 - 210)
			local textW = right - 66 - findsW - (if findsW > 0 then 14 else 0)
			stop.Finds.Visible = level > 0 and can ~= "Locked" and (place.Tall or findsW > 0)
			stop.Finds.Position = if place.Tall
				then UDim2.fromOffset(60, rowH - 22)
				else UDim2.fromOffset(right - findsW - 2, (rowH - 18) / 2)
			stop.Finds.Size = UDim2.fromOffset(if place.Tall then textW else findsW, 18)
			stop.Name.Size = UDim2.fromOffset(textW, 18)
			stop.Text.Position = UDim2.fromOffset(60, 21)
			stop.Text.Size = UDim2.fromOffset(textW, if place.Tall then rowH - 44 else rowH - 22)
			stop.Lamp.BackgroundTransparency = if can == "Locked" then 0.75 else 0
			stop.Name.TextColor3 = if can == "Locked" then Theme.TextSoft else Theme.Text
			if can == "Locked" then
				local gate = if level == ride.Deepest + 1 then ride.Gate else nil
				stop.Text.Text = if gate then gate else `Find the shaft on level {level - 1}.`
			elseif can == "Here" then
				stop.Text.Text = if level > LAST
					then `You are on floor {ride.Current}. Its shaft is still barred.`
					else "You are here."
			elseif level > LAST and can == "Go" then
				local floor = goesTo()
				stop.Text.Text = `Floor {floor}, {DeepConfig.Levels[floor].Name}. {DeepConfig.Levels[floor].Text}`
			elseif can == "Camp" then
				stop.Text.Text = "Ride to the camp first."
			elseif level == 0 then
				stop.Text.Text = "Safe and warm. The anvil is here."
			else
				local risk = if ride.Risk then ride.Risk[level] else nil
				stop.Text.Text = if risk
					then `{risk} {DeepConfig.Levels[level].Text}`
					else DeepConfig.Levels[level].Text
			end
			local risks: { [number]: string } = ride.Risk or {}
			local warned = can == "Go" and risks[level] ~= nil
			stop.Text.TextColor3 = if warned then Theme.Berry else Theme.TextSoft
		end
		local at = math.min(ride.Current, LAST + 1)
		rope.Position = UDim2.fromOffset(24, 0)
		rope.Size = UDim2.fromOffset(2, at * place.RowHeight + rowH / 2)
		cage.Position = UDim2.fromOffset(8, at * place.RowHeight + (rowH - 32) / 2)
		cage.Size = UDim2.fromOffset(34, 32)
	end

	-- The shelf: a row for each level with its three finds, and what all three give
	type FindCell = { Root: Frame, Dot: Frame, Name: TextLabel, Text: TextLabel }
	type ShelfRow = { Root: Frame, Name: TextLabel, Reward: TextLabel, Cells: { FindCell } }
	local shelfRows: { ShelfRow } = {}
	for level, look in DeepConfig.Levels do
		local row = newRow(shelfList, "Level" .. level)
		local rock = Kit.new("Frame", {
			Name = "Rock",
			BackgroundColor3 = look.Rock,
			Size = UDim2.new(0, 50, 1, 0),
			Parent = row,
		})
		Kit.Corner(rock, 14)
		local lamp = Kit.new("Frame", {
			Name = "Lamp",
			BackgroundColor3 = look.Glow,
			Position = UDim2.new(0, 18, 0.5, -7),
			Size = UDim2.fromOffset(14, 14),
			Parent = rock,
		})
		Kit.Corner(lamp, 7)
		local cells: { FindCell } = {}
		for index = 1, 3 do
			local cell = Kit.Box({ Name = "Find" .. index, Parent = row })
			local token = Kit.new("Frame", {
				Name = "Dot",
				BackgroundColor3 = look.Glow,
				Position = UDim2.fromOffset(0, 3),
				Size = UDim2.fromOffset(10, 10),
				Rotation = if index == 2 then 45 else 0,
				Parent = cell,
			})
			Kit.Corner(token, if index == 2 then 2 else 5)
			cells[index] = {
				Root = cell,
				Dot = token,
				Name = Kit.Label({
					Name = "Name",
					Heading = true,
					TextSize = 13,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Position = UDim2.fromOffset(15, 0),
					Size = UDim2.new(1, -17, 0, 16),
					Parent = cell,
				}),
				Text = Kit.Label({
					Name = "Text",
					TextSize = 11,
					TextColor3 = Theme.TextSoft,
					TextWrapped = true,
					TextTruncate = Enum.TextTruncate.AtEnd,
					TextYAlignment = Enum.TextYAlignment.Top,
					Position = UDim2.fromOffset(15, 16),
					Size = UDim2.new(1, -17, 1, -16),
					Parent = cell,
				}),
			}
		end
		shelfRows[level] = {
			Root = row,
			Name = Kit.Label({
				Name = "Name",
				Heading = true,
				Text = `{level}  {look.Name}`,
				TextSize = 16,
				TextTruncate = Enum.TextTruncate.AtEnd,
				Position = UDim2.fromOffset(60, 3),
				Parent = row,
			}),
			Reward = Kit.Label({
				Name = "Reward",
				TextSize = 12,
				TextTruncate = Enum.TextTruncate.AtEnd,
				TextXAlignment = Enum.TextXAlignment.Right,
				Parent = row,
			}),
			Cells = cells,
		}
	end

	local function drawShelf()
		local place = DeepLayout.Shelf(width, height)
		Layout.Place(sheet, place.Panel)
		sheetTitle.Text = "The Finds"
		shelfList.Position = UDim2.fromOffset(10, place.Top)
		shelfList.Size = UDim2.new(1, -20, 1, -place.Top - 8)
		shelfList.CanvasSize = UDim2.fromOffset(0, place.RowHeight * #shelfRows)
		local across = place.Panel.W - 20 - (if place.Scrolls then 8 else 0)
		local rowH = place.RowHeight - 4
		local now = state
		local have = if now then now.Finds else 0
		for level, row in shelfRows do
			local look = DeepConfig.Levels[level]
			local list: { { Name: string, Text: string } } = look.Finds or {}
			local reward = look.Reward
			row.Root.Position = UDim2.fromOffset(0, (level - 1) * place.RowHeight)
			row.Root.Size = UDim2.fromOffset(across, rowH)
			local free = across - 68
			local nameW = if place.Tall then free else math.floor(free * 0.4)
			row.Name.Size = UDim2.fromOffset(nameW, 18)
			local count = 0
			for index, cell in row.Cells do
				local find = list[index]
				local found = find ~= nil and DeepSim.HasFind(have, level, index)
				count += if found then 1 else 0
				if place.Tall then
					local each = math.floor((rowH - 42) / 3)
					cell.Root.Position = UDim2.fromOffset(60, 40 + (index - 1) * each)
					cell.Root.Size = UDim2.fromOffset(free, each - 2)
				else
					local each = math.floor(free / 3)
					cell.Root.Position = UDim2.fromOffset(60 + (index - 1) * each, 25)
					cell.Root.Size = UDim2.fromOffset(each - 8, rowH - 29)
				end
				cell.Dot.BackgroundColor3 = if found then look.Glow else Theme.Edge
				cell.Name.Text = if found and find then find.Name else "?"
				cell.Name.TextColor3 = if found then Theme.Text else Theme.TextSoft
				cell.Text.Text = if found and find then find.Text else FIND_HINTS[index]
			end
			row.Reward.Position = if place.Tall then UDim2.fromOffset(60, 21) else UDim2.fromOffset(60 + nameW, 4)
			row.Reward.Size = UDim2.fromOffset(if place.Tall then free else free - nameW, 16)
			row.Reward.TextXAlignment = if place.Tall then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
			local all = count == 3
			row.Reward.TextColor3 = if all then Theme.Good else Theme.TextSoft
			if reward == nil or reward.Name == nil then
				row.Reward.Text = `{count} of 3`
			elseif all then
				row.Reward.Text = `{reward.Name}: {reward.Text}`
			else
				local gain = math.floor((reward.Share or 0) * 100 + 0.5)
				row.Reward.Text =
					`{count} of 3.  All three: {reward.Name}, +{gain}% {REWARD_WORDS[reward.Stat] or reward.Stat}`
			end
		end
	end

	local function show(which: "Anvil" | "Lift" | "Shelf" | nil)
		open = which
		askLeave(false)
		hit.LetGo()
		shade.Visible = which ~= nil
		anvilList.Visible = which == "Anvil"
		liftList.Visible = which == "Lift"
		shelfList.Visible = which == "Shelf"
		if which == nil then
			view.CardFirst = nil
			return
		end
		view.CardFirst = close.Root
		if which == "Anvil" then
			drawAnvil()
			view.CardFirst = powerRows[powerOrder[1]].Key.Root
		elseif which == "Shelf" then
			drawShelf()
		else
			drawLift()
			for level = LAST + 1, 0, -1 do
				if DeepLayout.Stop(level, ride) == "Go" then
					view.CardFirst = stops[level].Key.Root
					break
				end
			end
		end
		Kit.Bump(sheet, 0.05)
	end

	function view.OpenAnvil()
		show("Anvil")
	end

	function view.OpenLift(options: DeepLayout.Ride)
		ride = options
		show("Lift")
	end

	function view.OpenShelf()
		show("Shelf")
	end

	function view.Close()
		if open then
			show(nil)
			actions.Closed()
		end
	end

	function view.IsOpen(): boolean
		return open ~= nil
	end

	-- What is shown ---------------------------------------------------------------------------------------------------
	local function showParts()
		local below = mode == "Camp" or mode == "Mine"
		hud.Visible = below
		hit.Root.Visible = mode == "Mine"
		dash.Root.Visible = mode == "Mine"
		if rune then
			rune.Root.Visible = mode == "Mine"
		end
		for place, key in nearKeys do
			key.Root.Visible = place == nearPlace and mode ~= "None"
		end
	end

	function view.Mode(newMode: Mode)
		if newMode == mode then
			return
		end
		mode = newMode
		speech.Visible = false
		askLeave(false)
		hit.LetGo()
		dash.LetGo()
		if rune then
			rune.LetGo()
		end
		if open then
			show(nil)
			actions.Closed()
		end
		if mode ~= "Mine" then
			for _, one in bosses do
				one.Root.Visible = false
			end
			goal.Visible = false
			edges.Visible = false
			down.Visible = false
			for _, mark in markViews do
				mark.Root.Visible = false
			end
		end
		showParts()
	end

	function view.Near(place: Place?)
		if place == nearPlace then
			return
		end
		nearPlace = place
		speech.Visible = false
		showParts()
		if place then
			Kit.Bump(nearKeys[place].Root, 0.08)
		end
	end

	function view.Layout(newWidth: number, newHeight: number, input: string)
		width, height, touch = newWidth, newHeight, input == "Touch"
		local new = DeepLayout.Mine(width, height, touch)
		layout = new
		showParts()
		Layout.Place(health, new.Health)
		Layout.Place(bag, new.Bag)
		Layout.Place(party, new.Party)
		-- Upright there is only room for the name and the number
		local wide = new.Party.W >= 185
		partyIcon.Visible = wide
		partyName.Size = UDim2.new(1, if wide then -84 else -64, 0, 19)
		Layout.Place(danger, new.Danger)
		Layout.Place(leave.Root, new.Leave)
		placeBosses(new.Boss)
		Layout.Place(goal, new.Boss)
		Layout.Place(notice, new.Notice)
		Layout.Place(banner, new.Banner)
		Layout.Place(wake, new.Wake)
		Layout.Place(speech, DeepLayout.Speech(new.Banner))
		Layout.Place(confirm, new.Confirm)
		Layout.Place(down, new.Down)
		Layout.Place(loot, new.Loot)
		for index, mark in markViews do
			Layout.Place(mark.Root, new.Compass[index])
		end
		for place, key in nearKeys do
			Layout.Place(key.Root, if place == "Door" then DeepLayout.Island(width, height, touch) else new.Near)
		end
		local hints: { [string]: string } = if touch
			then {}
			elseif input == "Gamepad" then { Hit = "RT", Dash = "B", Skill = "Y" }
			else { Hit = "Click", Dash = "Q", Skill = "R" }
		hit.Apply(new.Hit, new.Round, hints.Hit)
		dash.Apply(new.Dash, new.Round, hints.Dash)
		runeHint = hints.Skill
		if rune then
			rune.Apply(new.Skill, new.Round, runeHint)
		end
		bannerTitle.TextSize = math.min(30, new.Banner.W / 11)
		-- In a small panel the level's name and the word for the danger do not fit beside each other
		local roomy = new.Danger.W >= 250
		dangerWord.Visible = roomy
		levelName.Size = UDim2.new(1, if roomy then -116 else -18, 0, 18)
		levelName.TextSize = if new.Danger.W < 200 then 14 else 15
		if open == "Anvil" then
			drawAnvil()
		elseif open == "Lift" then
			drawLift()
		end
	end

	-- News ------------------------------------------------------------------------------------------------------------
	local function drawBag(new: DeepPlace.State)
		local count = DeepSim.Count(new.Bag)
		local most = math.max(1, new.BagMost)
		local text = `{count}/{new.BagMost}`
		if text ~= bagText.Text then
			bagText.Text = text
			bagText.TextColor3 = if count >= most then Theme.Bad else Theme.Text
			bagWord.Text = if count >= most then "Full!" else ""
			if count >= most then
				Kit.Bump(bag, 0.08)
			end
		end
		local from = 0
		for index = #DeepConfig.Worth, 1, -1 do
			local good = DeepConfig.Worth[index]
			local share = (new.Bag[good] or 0) / most
			local fill = bagFills[good]
			fill.Visible = share > 0
			if share > 0 then
				fill.Position = UDim2.fromScale(from, 0)
				fill.Size = UDim2.fromScale(math.min(share, 1 - from), 1)
				from += share
			end
		end
	end

	local function drawParty(new: DeepPlace.State)
		local up, all = 0, 0
		for _, count in new.Party.Up do
			up += count
		end
		all = up
		for _, count in new.Party.Hurt do
			all += count
		end
		local hero = InsideConfig.Heroes[new.Party.Hero]
		partyName.Text = `{if hero then hero.Name else "Hero"}, level {new.Party.Level}`
		local text = `{up}/{all}`
		if text ~= partyCount.Text then
			if partyCount.Text ~= "" and up < all then
				Kit.Bump(party, 0.08)
			end
			partyCount.Text = text
			partyCount.TextColor3 = if up * 2 < all then Theme.Bad else Theme.Text
		end
		partyBar.Set(new.Party.Share)
		runeWait = math.max(1, new.Party.Cooldown)
		showRune(new.Party.Hero)
	end

	local function drawDanger(new: DeepPlace.State)
		local level = new.Level or 0
		levelName.Text = if level == 0 then DeepConfig.Camp.Name else `{level}  {DeepConfig.Levels[level].Name}`
		local value = if level == 0 then 0 else math.clamp(new.Danger, 0, MOST_DANGER)
		for index, pip in pips do
			local share = math.floor(math.clamp(value - index + 1, 0, 1) * 20 + 0.5) / 20
			if share ~= pip.Shown then
				pip.Shown = share
				pip.Fill.Visible = share > 0
				pip.Fill.Size = UDim2.fromScale(share, 1)
			end
		end
		local step = math.floor(value)
		local lit = level == 0 or new.Lift ~= nil
		dangerWord.Text = if lit then "Safe" else MOODS[step + 1] or MOODS[#MOODS]
		local alarm = not lit and step >= MOST_DANGER - 2
		dangerWord.TextColor3 = if alarm then Theme.Bad elseif lit then Theme.Good else Theme.TextSoft
		levelName.TextColor3 = if alarm then Theme.Bad else Theme.Text
		dangerEdge.Color = if alarm then Theme.Berry else Theme.Edge
		dangerEdge.Thickness = 4
		dangerEdge.Enabled = alarm
		-- Every state that comes in makes the last two steps throb
		if step > dangerStep or alarm then
			Kit.Bump(danger, if alarm then 0.1 else 0.06)
		end
		dangerStep = step
	end

	function view.State(new: DeepPlace.State)
		state = new
		local share = new.Health / math.max(1, new.MaxHealth)
		-- Never above the most: 220.00000000000003 would be shown as 221/220
		local most = math.floor(new.MaxHealth + 0.5)
		healthText.Text = `{math.min(most, math.ceil(new.Health))}/{most}`
		healthBar.Set(share, if share > 0.6 then Theme.Leaf elseif share > 0.3 then Theme.Honey else Theme.Berry)
		healthText.TextColor3 = if share <= 0.3 then Theme.Bad else Theme.Text
		drawBag(new)
		drawParty(new)
		drawDanger(new)
		if open == "Anvil" then
			drawAnvil()
		elseif open == "Shelf" then
			drawShelf()
		end
	end

	-- Every frame. `Hit` and `Dash`: share of the cooldown left. `Skill`: seconds left
	function view.Tick(seconds: { Hit: number, Dash: number, Skill: number }, compass: { Mark })
		if mode ~= "Mine" then
			return
		end
		hit.Set(seconds.Hit, seconds.Hit * RULES.Hit.Cooldown, held.Hit, true)
		dash.Set(seconds.Dash, seconds.Dash * RULES.Dash.Cooldown, held.Dash, true)
		if rune then
			rune.Set(seconds.Skill / runeWait, seconds.Skill, held.Skill, true)
		end
		for index, chip in markViews do
			local mark = compass[index]
			if mark == nil then
				if chip.Name ~= "" then
					chip.Name = ""
					chip.Root.Visible = false
				end
				continue
			end
			if chip.Name ~= mark.Name then
				chip.Name = mark.Name
				local round = chip.Arrow.Parent :: Frame
				round.BackgroundColor3 = MARKS[mark.Name] or Theme.Stone
			end
			chip.Root.Visible = true
			local turn = math.floor(math.deg(mark.Angle) / 3 + 0.5) * 3
			if turn ~= chip.Turn then
				chip.Turn = turn
				chip.Arrow.Rotation = turn
			end
			-- In a golem's steps, not in studs
			local text = `{if mark.Name == "Stash" then "Your bag" else mark.Name} {math.floor(mark.Far / 10 + 0.5)}`
			if text ~= chip.Text then
				chip.Text = text
				chip.Label.Text = text
			end
		end
	end

	function view.Notice(text: string, tone: Tone)
		noticeCount += 1
		local mine = noticeCount
		noticeText.Text = text
		notice.BackgroundColor3 = TONES[tone] or Theme.Sky
		notice.Visible = not banner.Visible
		Kit.Bump(notice, 0.06)
		task.delay(3.2, function()
			if noticeCount == mine then
				notice.Visible = false
				noticeText.Text = ""
			end
		end)
	end

	-- What somebody in the camp says, until one walks away.
	function view.Say(name: string, text: string)
		speechCount += 1
		local mine = speechCount
		speechName.Text = name
		speechText.Text = text
		notice.Visible = false
		speech.Visible = true
		Kit.Bump(speech, 0.06)
		task.delay(SPEECH_SECONDS, function()
			if speechCount == mine then
				speech.Visible = false
			end
		end)
	end

	function view.Banner(title: string, sub: string, seconds: number)
		bannerCount += 1
		local mine = bannerCount
		bannerTitle.Text, bannerSub.Text = title, sub
		banner.Visible = true
		notice.Visible = false
		Kit.Bump(banner, 0.1)
		task.delay(seconds, function()
			if bannerCount == mine then
				banner.Visible = false
				notice.Visible = noticeText.Text ~= "" -- it waited underneath
			end
		end)
	end

	-- A guardian wakes or rages. Nothing waits for it: it only covers the name of the level
	function view.Wake(name: string, text: string, seconds: number)
		wakeCount += 1
		local mine = wakeCount
		wakeName.Text, wakeText.Text = name, text
		wake.Visible = true
		Kit.Bump(wake, 0.1)
		task.delay(seconds, function()
			if wakeCount == mine then
				wake.Visible = false
			end
		end)
	end

	-- `share` of the health that was lost
	function view.Hurt(share: number)
		hurtCount += 1
		local mine = hurtCount
		local clear = 1 - math.clamp(0.35 + share * 2, 0.35, 0.85)
		edges.Visible = true
		for _, edge in edgeFrames do
			edge.BackgroundTransparency = clear
			Kit.Tween(edge, 0.55, { BackgroundTransparency = 1 })
		end
		Kit.Bump(health, 0.1)
		task.delay(0.6, function()
			if hurtCount == mine then
				edges.Visible = false
			end
		end)
	end

	-- `guardian`: one that is hurt as well, and stays so for `minutes`
	function view.Down(seconds: number, guardian: string?, minutes: number?)
		downText.Text = if guardian
			then `Half the bag stays behind, and {guardian} is still hurt.\nGo back within {minutes or 1} minutes!`
			else "The others carry them to the camp.\nHalf the bag stays behind. Go and fetch it!"
		downCount += 1
		local mine = downCount
		down.Visible = true
		askLeave(false)
		hit.LetGo()
		Kit.Bump(down, 0.12)
		task.delay(seconds, function()
			if downCount == mine then
				down.Visible = false
			end
		end)
	end

	-- The guardians that are awake. `beaten`: how many of them are down, where there are two
	function view.Boss(list: { { Name: string, Share: number } }, beaten: string?)
		local count = math.min(#list, #bosses)
		if count ~= bossCount then
			bossCount = count
			if layout then
				placeBosses(layout.Boss)
			end
		end
		for index, one in bosses do
			local now = list[index]
			one.Root.Visible = now ~= nil and mode == "Mine"
			if now then
				one.Name.Text = if beaten and count == 1 then `{now.Name}, {beaten}` else now.Name
				one.Bar.Set(now.Share)
			end
		end
		goal.Visible = hasGoal and count == 0 and mode == "Mine"
	end

	-- How much of the screen, from its top, is behind the panels up to a guardian's bar: 0..1
	function view.Covered(): number
		local camera = workspace.CurrentCamera
		local tall = if camera then camera.ViewportSize.Y else 0
		if layout == nil or tall < 1 then
			return 0
		end
		local inset = GuiService:GetGuiInset().Y
		local root = bosses[1].Root
		return math.clamp((root.AbsolutePosition.Y + root.AbsoluteSize.Y + inset) / tall, 0, 0.5)
	end

	-- What opens the shaft of a floor, and how much of it is done; nil on the levels above
	function view.Goal(text: string?, share: number?)
		hasGoal = text ~= nil
		goal.Visible = hasGoal and bossCount == 0 and mode == "Mine"
		if text and goalName.Text ~= text then
			goalName.Text = text
			goalBar.Set(share or 0, if (share or 0) >= 1 then Theme.Leaf else Theme.Honey)
			Kit.Bump(goal, 0.06)
		end
	end

	function view.Loot(goods: { [string]: number })
		local place = layout
		if place == nil then
			return
		end
		for _, good in goodsInOrder(goods) do
			nextLoot = nextLoot % MAX_LOOT + 1
			local row = lootViews[nextLoot]
			row.Shown += 1
			local mine = row.Shown
			DeepIcons.Draw(good, row.Dot)
			row.Label.Text = `+{goods[good]} {GoodsConfig[good].Name}`
			row.Root.Visible = true
			-- From below up to the bag
			local y = (nextLoot - 1) * DeepLayout.LootRow
			row.Root.Position = UDim2.fromOffset(40, y + 26)
			Kit.Tween(row.Root, 0.3, { Position = UDim2.fromOffset(0, y) }, Enum.EasingStyle.Back)
			task.delay(LOOT_SECONDS, function()
				if row.Shown == mine then
					row.Root.Visible = false
				end
			end)
		end
		Kit.Bump(bag, 0.06)
	end

	-- For a gamepad: the question about leaving can be answered too
	function view.ConfirmFirst(): GuiObject?
		return if confirm.Visible then leaveYes.Root else nil
	end

	showParts()
	return view
end

return DeepView
