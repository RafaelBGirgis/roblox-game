--!strict
-- The town book: everything there is to find, a page for each kind. What was found is shown with its story, the rest
-- as a silhouette with a hint. BookView.Read turns a town into pages; the view draws one page at a time.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared.Config.CityConfig)
local CliffConfig = require(Shared.Config.CliffConfig)
local Cliffs = require(Shared.Cliffs)
local DiscoveryConfig = require(Shared.Config.DiscoveryConfig)
local FestivalConfig = require(Shared.Config.FestivalConfig)
local GolemConfig = require(Shared.Config.GolemConfig)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local KingdomSim = require(Shared.Sim.KingdomSim)
local LinkConfig = require(Shared.Config.LinkConfig)
local Mass = require(Shared.Mass)
local MassConfig = require(Shared.Config.MassConfig)
local ResidentConfig = require(Shared.Config.ResidentConfig)
local TownConfig = require(Shared.Config.TownConfig)
local KingdomTypes = require(Shared.KingdomTypes)
local UiConfig = require(Shared.Config.UiConfig)
local Unlocks = require(Shared.Unlocks)

local CityWords = require(script.Parent.CityWords)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Theme = require(script.Parent.Theme)

export type Entry = {
	Id: string,
	Found: boolean,
	Title: string,
	Text: string, -- story or hint
	Extra: string?, -- a short line under the story
	Look: { Kind: "Person" | "Icon" | "Model" | "Golem" | "None", Coat: Color3?, Hat: string?, Icon: string? },
	Progress: number?, -- 0..1, for wonders that are still on their way
	Pick: ("Free" | "Mine")?, -- a stone the golem can be made of, or is
	Link: { Word: string, Can: boolean }?, -- a bridge or stairs: what the key says, and whether it can be done now
	Pack: { More: boolean, Less: boolean }?, -- a part of the golem: whether rock can be packed on, and taken off
	-- The cliffs of a part: the kinds whose price is there while a ledge is free, and whether something can be cleared
	Settle: { Can: { [string]: boolean }, Clear: boolean }?,
}

export type Page = {
	Key: string,
	Title: string,
	Tab: string,
	Icon: string,
	Height: number, -- of a card
	Wide: boolean?, -- its cards are never side by side
	Found: number,
	Total: number,
	Entries: { Entry },
}

export type Fresh = { [string]: { [string]: boolean } } -- page → entry → not read yet

local BookView = {}

local SHADE = Color3.fromRGB(176, 152, 118) -- silhouettes
local PICTURE = 56
local GAP = 8

-- Pages -------------------------------------------------------------------------------------------

local function sorted(config: { [string]: any }): { string }
	local keys = {}
	for key in config do
		table.insert(keys, key)
	end
	table.sort(keys, function(a, b)
		return config[a].Order < config[b].Order
	end)
	return keys
end

local function finish(page: Page): Page
	for _, entry in page.Entries do
		if entry.Found then
			page.Found += 1
		end
	end
	return page
end

local function blank(key: string, title: string, tab: string, icon: string, height: number, total: number): Page
	return { Key = key, Title = title, Tab = tab, Icon = icon, Height = height, Found = 0, Total = total, Entries = {} }
end

-- `progress` says how near the town is to a wonder, 0..1. Parts of the state that are missing count as empty. `golem` is
-- the stone to show as this golem's own, if that is not what the state says (yet).
function BookView.Read(state: KingdomTypes.KingdomState, progress: (kind: string) -> number, golem: string?): { Page }
	local loose = state :: any
	local lived: { string } = loose.Residents or {}
	local held: { [string]: number } = loose.Festivals or {}
	local seen: { [string]: boolean } = loose.Discoveries or {}

	local residents = blank("Residents", "Residents", "Residents", "Person", 104, 0)
	for _, id in sorted(ResidentConfig) do
		local config = ResidentConfig[id]
		local found = table.find(lived, id) ~= nil
		table.insert(residents.Entries, {
			Id = id,
			Found = found,
			Title = if found then config.Name else "???",
			Text = if found then `"{config.Hello}"` else config.Hint,
			Extra = if found then `{config.Role}: {config.GiftText}` else nil,
			Look = {
				Kind = "Person" :: "Person",
				Coat = Color3.fromRGB(config.Color[1], config.Color[2], config.Color[3]),
				Hat = config.Hat :: string,
			},
		})
	end

	local festivals = blank("Festivals", "Festivals", "Festivals", "Festival", 96, 0)
	for _, id in sorted(FestivalConfig) do
		local config = FestivalConfig[id]
		local times = held[id] or 0
		local now = loose.Festival == id
		local found = times > 0 or now
		table.insert(festivals.Entries, {
			Id = id,
			Found = found,
			Title = if found then config.Name else "???",
			Text = if found then config.Story else config.Hint,
			Extra = if now
				then "Going on right now!"
				elseif times == 1 then "Held once"
				elseif times > 1 then `Held {times} times`
				else nil,
			Look = { Kind = "Icon" :: "Icon" },
		})
	end

	local places = blank("Places", "Hidden places", "Places", "Places", 84, 0)
	for _, id in sorted(DiscoveryConfig) do
		local config = DiscoveryConfig[id]
		local found = seen[id] == true
		table.insert(places.Entries, {
			Id = id,
			Found = found,
			Title = if found then config.Name else "???",
			Text = if found then config.Story else config.Hint,
			Look = { Kind = "Icon" :: "Icon" },
		})
	end

	local wonders = blank("Wonders", "Wonders", "Wonders", "Wonder", 90, 0)
	for _, kind in sorted(CityConfig) do
		local config = CityConfig[kind]
		local culture = config.Culture
		if culture then
			local found = false
			for _, building in state.Buildings do
				found = found or (building.Kind == kind and building.Progress >= 1)
			end
			local share = if found then nil else progress(kind)
			table.insert(wonders.Entries, {
				Id = kind,
				Found = found,
				Title = config.Name,
				Text = if found
					then config.Description
					elseif share and share >= 1 then "Ready! Build it on your body."
					else UiConfig.Cultures[culture].How,
				Extra = if found then "Built by your people" else nil,
				Look = { Kind = "Model" :: "Model" },
				Progress = share,
			})
		end
	end

	local stones = blank("Golems", "What you are made of", "Your stone", "Golem", 92, 0)
	local own = golem or loose.Golem or GolemConfig.Default
	local living = 0
	for _, count in state.People do
		living += count
	end
	local most = math.floor(math.max(state.MostPeople or 0, living))
	for _, id in sorted(GolemConfig.Kinds) do
		local config = GolemConfig.Kinds[id]
		local found = most >= config.UnlockPopulation or own == id
		table.insert(stones.Entries, {
			Id = id,
			Found = found,
			Title = config.Name,
			Text = config.Text,
			Extra = if found then nil else `Needs {config.UnlockPopulation} people. You had {most}.`,
			Look = { Kind = "Golem" :: "Golem" },
			Pick = if own == id then "Mine" :: "Mine" elseif found then "Free" :: "Free" else nil,
		})
	end

	for _, page in { residents, festivals, places, wonders, stones } do
		page.Total = #page.Entries
	end

	-- How much rock is packed on, part by part
	local levels: { [string]: number } = loose.Mass or {}
	local stock = math.floor(((loose.Goods or {}).Stone or 0) + 1e-6)
	local shape = blank("Mass", `Pack on rock: you have {stock} stone`, "Your shape", "Dig", 112, 0)
	for _, id in sorted(MassConfig.Parts) do
		local config = MassConfig.Parts[id]
		local level = levels[id] or 0
		local cost = Mass.Cost(level)
		shape.Found += level
		shape.Total += MassConfig.MostLevel
		table.insert(shape.Entries, {
			Id = id,
			Found = true,
			Title = config.Name,
			Text = `{config.Text}. A little slower.`,
			Extra = if cost then `Level {level}. Next: {cost} stone` else `Level {level}, as big as it gets`,
			Look = { Kind = "Golem" :: "Golem" },
			Pack = { More = cost ~= nil and stock >= cost, Less = level > 0 },
		})
	end

	-- What stands on the ledges in that rock
	local villages = blank("Cliffs", "Cliff villages", "Cliffs", "House", 108, 0)
	villages.Wide = true
	local settled: Cliffs.Settled = loose.Cliffs or {}
	local kinds = sorted(CliffConfig.Kinds)
	local told, payable = {}, {}
	for _, kind in kinds do
		local config = CliffConfig.Kinds[kind]
		local price = {}
		payable[kind] = true
		for good, amount in config.Cost do
			table.insert(price, `{amount} {string.lower(GoodsConfig[good].Name)}`)
			payable[kind] = payable[kind] and ((loose.Goods or {})[good] or 0) >= amount
		end
		table.sort(price)
		table.insert(told, `{config.Name}: {string.lower(config.Text)}, for {table.concat(price, ", ")}.`)
	end
	table.insert(villages.Entries, {
		Id = "Kinds",
		Found = true,
		Title = "What fits on a ledge",
		Text = table.concat(told, "\n"),
		Extra = "Pack on more rock, and more ledges open.",
		Look = { Kind = "None" :: "None" },
	})
	for _, id in sorted(MassConfig.Parts) do
		local every = CliffConfig.LevelsPerLedge[id]
		if every == nil then
			continue
		end
		local level = levels[id] or 0
		local open, whole = Cliffs.Open(id, level), Cliffs.Open(id, MassConfig.MostLevel)
		local list = settled[id] or {}
		local counts = {}
		local can: { [string]: boolean } = {}
		for _, kind in kinds do
			local count = Cliffs.Count({ [id] = list }, kind)
			if count > 0 then
				table.insert(counts, `{count} {string.lower(CliffConfig.Kinds[kind].Name)}`)
			end
			can[kind] = #list < open and payable[kind]
		end
		villages.Found += #list
		villages.Total += whole
		table.insert(villages.Entries, {
			Id = id,
			Found = open > 0,
			Title = MassConfig.Parts[id].Name,
			Text = if #counts > 0
				then table.concat(counts, ", ")
				elseif open > 0 then "Nobody lives here yet."
				else "No ledges yet.",
			Extra = if #list < open
				then `{open - #list} of {open} ledges free`
				elseif open < whole then `Next ledge at rock level {(open + 1) * every}`
				else "Every ledge is taken",
			Look = { Kind = "None" :: "None" },
			Settle = { Can = can, Clear = #list > 0 },
		})
	end

	-- Bridges and stairs between two towns that are both open
	local links = blank("Links", "Bridges and stairs", "Bridges", "Bridge", 136, 0)
	links.Wide = true
	for _, id in sorted(LinkConfig.Links) do
		local config = LinkConfig.Links[id]
		if loose.Land == nil or not (loose.Open[config.A] and loose.Open[config.B]) then
			continue
		end
		local level = (loose.Links or {})[id] or 0
		local cost = KingdomSim.LinkCost(state, id)
		local can, reason = false, nil :: string?
		if cost then
			can, reason = KingdomSim.CanLink(state, id)
		end
		links.Total += #LinkConfig.Levels
		links.Found += level
		local text = if level > 0 then LinkConfig.Levels[level].Text else LinkConfig.Levels[1].Text
		if level > 0 then
			for _, place in { Grid.LinkEnds(id) } do
				if #Grid.Neighbours(state, place.Grid, place.Cell) < 2 then
					text = `No street leads to it on the {GridConfig.Grids[place.Grid].Name} yet.`
				end
			end
		end
		local extra = "As good as it gets"
		if cost then
			local parts: { string } = {}
			local goods = CityWords.Cost(state, cost, 0)
			for _, part in goods do
				table.insert(parts, `{part.Amount} {string.lower(GoodsConfig[part.Good].Name)}`)
			end
			local short = CityWords.Missing(goods)
			extra = if reason and short == nil
				then reason
				else `{LinkConfig.Levels[level + 1].Name[config.Look]}: {table.concat(parts, ", ")}`
		end
		table.insert(links.Entries, {
			Id = id,
			Found = true,
			Title = config.Name,
			Text = text,
			Extra = extra,
			Look = { Kind = "Icon" :: "Icon", Icon = config.Look :: string },
			Link = if cost then { Word = if level == 0 then "Build" else "Improve", Can = can } else nil,
		})
	end

	local legends = blank("Legends", "Town legends", "Legends", "Book", 56, TownConfig.MaxLegends)
	for index = #state.Legends, 1, -1 do -- newest first
		table.insert(legends.Entries, {
			Id = state.Legends[index],
			Found = true,
			Title = "",
			Text = state.Legends[index],
			Look = { Kind = "None" :: "None" },
		})
	end
	finish(legends)
	if #state.Legends < TownConfig.MaxLegends then
		table.insert(legends.Entries, {
			Id = "Next",
			Found = false,
			Title = "",
			Text = if #state.Legends == 0
				then "No stories yet. Do something people will talk about."
				else "The next page is empty. What will you do?",
			Look = { Kind = "None" :: "None" },
		})
	end
	local pages = { finish(residents), finish(festivals), finish(places), finish(wonders), finish(stones), legends }
	if Unlocks.IsOpen(loose, "Mass") or shape.Found > 0 then
		local last = #pages
		table.insert(pages, last, villages) -- before the legends
		table.insert(pages, last, shape)
	end
	if #links.Entries > 0 then
		local last = #pages
		table.insert(pages, last, links)
	end
	return pages
end

-- View --------------------------------------------------------------------------------------------

export type Actions = {
	Close: () -> (),
	Turn: (key: string) -> (), -- a page was opened
	Preview: (kind: string, viewport: ViewportFrame) -> (), -- puts the building's model in
	Pick: (golem: string) -> (), -- be made of this stone from now on
	Link: (link: string) -> (), -- build a bridge or stairs, or make them better
	Pack: (part: string, more: boolean) -> (), -- pack rock onto a part of the golem, or take some off
	Settle: (part: string, kind: string | false) -> (), -- put something on a free ledge, or clear the last one
}

type Tab = { Key: Kit.Key, Count: TextLabel, Dot: Frame }

local function dotIn(parent: Instance): Frame
	local dot = Kit.new("Frame", {
		Name = "Dot",
		BackgroundColor3 = Theme.Berry,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -5, 0, 5),
		Size = UDim2.fromOffset(12, 12),
		ZIndex = 5,
		Visible = false,
		Parent = parent,
	})
	Kit.Corner(dot, 6)
	return dot
end
BookView.Dot = dotIn

function BookView.new(root: Frame, actions: Actions)
	local view = {}
	local pages: { Page } = {}
	local fresh: Fresh = {}
	local current = "Residents"
	local golemKind = GolemConfig.Default :: string -- what the player's golem is made of
	local signature = ""
	local area: Layout.Rect? = nil
	local isOpen = false

	local shade: TextButton = Kit.new("TextButton", {
		Name = "BookShade",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 10,
		Parent = root,
	})
	shade.Activated:Connect(function()
		actions.Close()
	end)
	Kit.Dim(shade, 0.55)
	local panel = Kit.Panel({ Name = "Book", Radius = 22, Active = true, Parent = shade })
	local title = Kit.Label({
		Name = "Title",
		Heading = true,
		Text = "Town book",
		TextSize = 22,
		Position = UDim2.fromOffset(18, 8),
		Size = UDim2.fromOffset(160, 34),
		Parent = panel,
	})
	local close = Kit.Key({
		Name = "Close",
		Icon = "Close",
		IconSize = 18,
		Color = Theme.Stone,
		Position = UDim2.new(1, -54, 0, 8),
		Parent = panel,
	}, actions.Close)

	local tabs: { [string]: Tab } = {}
	local tabHolder = Kit.Box({ Name = "Tabs", Parent = panel })
	local content = Kit.Box({ Name = "Content", Parent = panel })
	local heading = Kit.Label({
		Name = "Heading",
		Heading = true,
		TextSize = 20,
		Size = UDim2.new(1, -110, 0, 24),
		Parent = content,
	})
	local count = Kit.Label({
		Name = "Count",
		Heading = true,
		TextSize = 16,
		TextColor3 = Theme.InkSoft,
		TextXAlignment = Enum.TextXAlignment.Right,
		AnchorPoint = Vector2.new(1, 0),
		Size = UDim2.fromOffset(100, 24),
		Parent = content,
	})
	local bar = Kit.Bar({ Name = "Bar", Size = UDim2.new(1, 0, 0, 8), Parent = content }, Theme.Leaf)
	local list: ScrollingFrame = Kit.new("ScrollingFrame", {
		Name = "List",
		BackgroundTransparency = 1,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = Theme.PaperEdge,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		CanvasSize = UDim2.new(),
		Selectable = false,
		Parent = content,
	})
	local bars: { [string]: { Bar: Kit.Bar, Text: TextLabel } } = {}

	local function picture(entry: Entry, parent: Frame)
		local well = Kit.new("Frame", {
			Name = "Picture",
			BackgroundColor3 = if entry.Found then Color3.fromRGB(255, 226, 160) else Theme.PaperDeep,
			Position = UDim2.fromOffset(9, 9),
			Size = UDim2.fromOffset(PICTURE, PICTURE),
			Parent = parent,
		})
		Kit.Corner(well, 14)
		local tint = if entry.Found then nil else SHADE
		if entry.Look.Kind == "Model" then
			local viewport: ViewportFrame = Kit.new("ViewportFrame", {
				Name = "Preview",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				Ambient = Color3.fromRGB(170, 165, 160),
				LightColor = Color3.fromRGB(255, 246, 226),
				LightDirection = Vector3.new(-1, -2, -1),
				ImageColor3 = if entry.Found then Color3.new(1, 1, 1) else Color3.fromRGB(110, 92, 72),
				Parent = well,
			})
			actions.Preview(entry.Id, viewport)
			return
		end
		local holder = Kit.Box({
			Name = "Icon",
			Position = UDim2.fromOffset(8, 8),
			Size = UDim2.fromOffset(PICTURE - 16, PICTURE - 16),
			Parent = well,
		})
		-- A part of the golem shows the golem itself
		local kind = if entry.Pack then golemKind else entry.Id
		local stone = if entry.Look.Kind == "Golem" then GolemConfig.Kinds[kind] else nil
		if stone then
			well.BackgroundColor3 = if entry.Found then stone.Stone:Lerp(Theme.OnColor, 0.62) else Theme.PaperDeep
			-- Its colours show even while it is locked: something to look forward to
			Icons.DrawGolem(holder, kind, stone.Stone, stone.Dark, stone.Accent, stone.Glow)
			return
		elseif entry.Look.Kind == "Person" then
			Icons.DrawPerson(holder, entry.Look.Coat or Theme.Persimmon, entry.Look.Hat or "", tint)
		else
			Icons.Draw(holder, entry.Look.Icon or (if Icons.Exists(entry.Id) then entry.Id else "Places"), tint)
		end
		if not entry.Found then
			Kit.Label({
				Text = "?",
				Heading = true,
				TextSize = 24,
				TextColor3 = Theme.OnColor,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 9,
				Parent = well,
			})
		end
	end

	local function makeCard(page: Page, entry: Entry, where: Layout.Rect, isNew: boolean)
		local card = Kit.new("Frame", {
			Name = "Card",
			BackgroundColor3 = if entry.Found then Theme.OnColor else Color3.fromRGB(250, 238, 212),
			Selectable = true, -- lets a gamepad walk down the page
			Parent = list,
		})
		Layout.Place(card, where)
		Kit.Corner(card, 14)
		Kit.Stroke(card, if isNew then Theme.Persimmon else Theme.PaperEdge)
		local left, right = 14, if isNew and entry.Title == "" then 52 else 12
		if entry.Look.Kind ~= "None" then
			picture(entry, card)
			left = 9 + PICTURE + 10
		end
		if entry.Pick then
			local own = entry.Pick == "Mine"
			local key = Kit.Key({
				Name = "Pick",
				Text = if own then "This is you" else "Choose",
				TextSize = if own then 14 else 16,
				Color = if own then Theme.Stone else Theme.Leaf,
				Position = UDim2.new(1, -92, 1, -Theme.Tap - 10),
				Size = UDim2.fromOffset(82, Theme.Tap),
				Parent = card,
			}, function()
				if not own then
					actions.Pick(entry.Id)
				end
			end)
			key.Root.Selectable = not own
		end
		local link = entry.Link
		if link then
			local key = Kit.Key({
				Name = "Link",
				Text = link.Word,
				TextSize = 15,
				Color = if link.Can then Theme.Leaf else Theme.Stone,
				Position = UDim2.new(1, -96, 1, -Theme.Tap - 8),
				Size = UDim2.fromOffset(86, Theme.Tap),
				Parent = card,
			}, function()
				actions.Link(entry.Id) -- the server says why, if it can't be done
			end)
			key.Root.Selectable = link.Can
		end
		local pack = entry.Pack
		if pack then
			right = 104
			for index, more in { true, false } do
				local can = if more then pack.More else pack.Less
				local key = Kit.Key({
					Name = if more then "PackOn" else "TakeOff",
					Text = if more then "Pack on" else "Take off",
					TextSize = 15,
					Color = if can and more then Theme.Leaf else Theme.Stone,
					Position = UDim2.new(1, -96, 0, 8 + (index - 1) * (Theme.Tap + 6)),
					Size = UDim2.fromOffset(86, Theme.Tap),
					Parent = card,
				}, function()
					actions.Pack(entry.Id, more) -- the server says why, if it can't be done
				end)
				key.Root.Selectable = can
			end
		end
		local settle = entry.Settle
		if settle then
			local wide = 78
			right = 2 * wide + 24
			local order: { string | false } = {}
			for _, kind in sorted(CliffConfig.Kinds) do
				table.insert(order, kind)
			end
			table.insert(order, false :: false)
			for index, kind in order do
				local can = if kind then settle.Can[kind] == true else settle.Clear
				local key = Kit.Key({
					Name = kind or "Clear",
					Text = if kind then CliffConfig.Kinds[kind].Name else "Clear",
					TextSize = 15,
					Color = if not can then Theme.Stone elseif kind then Theme.Leaf else Theme.Persimmon,
					Position = UDim2.new(
						1,
						-(2 - (index - 1) % 2) * (wide + 6) - 4,
						0,
						8 + (index - 1) // 2 * (Theme.Tap + 6)
					),
					Size = UDim2.fromOffset(wide, Theme.Tap),
					Parent = card,
				}, function()
					actions.Settle(entry.Id, kind) -- the server says why, if it can't be done
				end)
				key.Root.Selectable = can
			end
		end
		local top = 8
		if entry.Title ~= "" then
			Kit.Label({
				Name = "Title",
				Heading = true,
				Text = entry.Title,
				TextSize = 16,
				TextColor3 = if entry.Found then Theme.Ink else Theme.InkSoft,
				Position = UDim2.fromOffset(left, top - 1),
				Size = UDim2.new(1, -left - right, 0, 19),
				Parent = card,
			})
			top += 19
		end
		if entry.Pick then
			right = 98 -- the text stays beside the key, the title may run over it
		end
		local under = if entry.Extra or entry.Progress then (if page.Height > 100 then 32 else 18) else 0
		if link or page.Key == "Links" then
			under = 50 -- the price stands beside the key, in up to three lines
		end
		Kit.Label({
			Name = "Text",
			Text = entry.Text,
			TextSize = 13,
			TextWrapped = true,
			TextColor3 = if entry.Found then Theme.Ink else Theme.InkSoft,
			TextYAlignment = if entry.Title == "" then Enum.TextYAlignment.Center else Enum.TextYAlignment.Top,
			LineHeight = 0.95,
			Position = UDim2.fromOffset(left, top),
			Size = UDim2.new(1, -left - right, 1, -top - under - 6),
			Parent = card,
		})
		if entry.Extra then
			Kit.Label({
				Name = "Extra",
				Text = entry.Extra,
				TextSize = 12,
				TextWrapped = true,
				TextColor3 = Theme.Leaf:Lerp(Theme.Ink, 0.35),
				TextYAlignment = Enum.TextYAlignment.Top,
				LineHeight = 0.95,
				Position = UDim2.new(0, left, 1, -under - 4),
				Size = UDim2.new(1, -left - (if link then 104 else right), 0, under),
				Parent = card,
			})
		elseif entry.Progress then
			local progress = Kit.Bar({
				Name = "Progress",
				Position = UDim2.new(0, left, 1, -19),
				Size = UDim2.new(1, -left - right - 44, 0, 8),
				Parent = card,
			}, Theme.Honey)
			local text = Kit.Label({
				Name = "Percent",
				Heading = true,
				TextSize = 13,
				TextXAlignment = Enum.TextXAlignment.Right,
				Position = UDim2.new(1, -right - 40, 1, -24),
				Size = UDim2.fromOffset(40, 18),
				Parent = card,
			})
			bars[entry.Id] = { Bar = progress, Text = text }
		end
		if isNew then
			local tag = Kit.new("Frame", {
				Name = "New",
				BackgroundColor3 = Theme.Persimmon,
				Position = UDim2.new(1, -46, 0, 6),
				Size = UDim2.fromOffset(40, 18),
				ZIndex = 4,
				Parent = card,
			})
			Kit.Corner(tag, 9)
			Kit.Label({
				Text = "New",
				TextSize = 12,
				TextColor3 = Theme.OnColor,
				TextXAlignment = Enum.TextXAlignment.Center,
				Size = UDim2.fromScale(1, 1),
				Parent = tag,
			})
		end
	end

	local function pageOf(key: string): Page?
		for _, page in pages do
			if page.Key == key then
				return page
			end
		end
		return nil
	end

	local function draw()
		local where, page = area, pageOf(current)
		if not isOpen or where == nil or page == nil then
			return
		end
		local newOnes = fresh[current] or {}
		local parts = { current, tostring(where.W), tostring(where.H) }
		for _, entry in page.Entries do
			table.insert(
				parts,
				`{entry.Id}:{entry.Text}:{entry.Extra or ""}:{newOnes[entry.Id] or false}:{entry.Pick or ""}:{if entry.Pack
					then `{entry.Pack.More}{entry.Pack.Less}`
					else ""}:{if entry.Link then `{entry.Link.Word}{entry.Link.Can}` else ""}`
			)
			local settle = entry.Settle
			if settle then
				for _, kind in sorted(CliffConfig.Kinds) do
					table.insert(parts, `{settle.Can[kind]}`)
				end
				table.insert(parts, `{settle.Clear}`)
			end
		end
		local newSignature = table.concat(parts, "|")
		if newSignature ~= signature then
			signature = newSignature
			list:ClearAllChildren()
			table.clear(bars)
			local wide = list.Size.X.Offset - 10 -- room for the scroll bar
			local columns = if wide >= 480 and not page.Wide then 2 else 1
			local width = (wide - 4 - (columns - 1) * GAP) / columns
			for index, entry in page.Entries do
				local column, line = (index - 1) % columns, (index - 1) // columns
				makeCard(page, entry, {
					X = 2 + column * (width + GAP),
					Y = 2 + line * (page.Height + GAP),
					W = width,
					H = page.Height,
				}, newOnes[entry.Id] == true)
			end
			local lines = math.ceil(#page.Entries / columns)
			list.CanvasSize = UDim2.fromOffset(0, lines * (page.Height + GAP) + 4)
		end
		for _, entry in page.Entries do
			local shown = bars[entry.Id]
			if shown and entry.Progress then
				shown.Bar.Set(entry.Progress)
				shown.Text.Text = `{math.floor(entry.Progress * 100)}%`
			end
		end
		heading.Text = page.Title
		count.Text = `{page.Found} of {page.Total}`
		bar.Set(if page.Total > 0 then page.Found / page.Total else 0)
	end

	local function paintTabs()
		for _, page in pages do
			local tab = tabs[page.Key]
			tab.Key.SetColor(if page.Key == current then Theme.Sky else Theme.Stone)
			tab.Count.Text = `{page.Found}/{page.Total}`
			tab.Dot.Visible = page.Key ~= current and next(fresh[page.Key] or {}) ~= nil
		end
	end

	local function arrange()
		local page = area
		if page == nil then
			return
		end
		Layout.Place(panel, page)
		local side = page.W >= 560
		local index = 0
		local contentAt: Layout.Rect
		-- On a phone's side every line counts: the tabs say well enough what this is
		local tight = side and page.H < 300
		local from = if tight then 4 elseif side and page.H < 400 then 10 else 44
		title.Visible = from > 10
		if side then
			tabHolder.Position = UDim2.fromOffset(12, from)
			tabHolder.Size = UDim2.fromOffset(162, page.H - from - 8)
			contentAt = { X = 188, Y = 10, W = page.W - 202, H = page.H - 20 }
		else
			tabHolder.Position = UDim2.fromOffset(10, 58)
			tabHolder.Size = UDim2.fromOffset(page.W - 20, 56)
			contentAt = { X = 14, Y = 122, W = page.W - 28, H = page.H - 132 }
		end
		-- With many pages on a low screen the tabs stand in two columns, with a small name under
		-- the picture, so that a thumb hits each
		local long, between = page.H - from - (if tight then 4 else 8), if tight then 2 else 3
		local columns = if side and long / #pages < Theme.Tap + between then 2 else 1
		local small = columns == 2
		for _, entry in pages do
			local tab = tabs[entry.Key]
			local key = tab.Key
			if side then
				local each = math.min(58, long / math.ceil(#pages / columns))
				local wide = 162 / columns
				key.Root.Position = UDim2.fromOffset((index % columns) * wide, index // columns * each)
				key.Root.Size = UDim2.fromOffset(if columns == 1 then wide else wide - between, each - between)
			else
				local each = (page.W - 20) / #pages
				key.Root.Position = UDim2.fromOffset(index * each + 2, 0)
				key.Root.Size = UDim2.fromOffset(each - 4, 56)
			end
			if key.Icon then
				key.Icon.Position = if small
					then UDim2.fromOffset(20, 17)
					elseif side then UDim2.new(0, 22, 0.5, 0)
					else UDim2.new(0.5, 0, 0, 19)
			end
			if key.Label then
				key.Label.Visible = side
				key.Label.TextSize = if small then 12 else 15
				key.Label.Position = if small then UDim2.new(0, 2, 1, -18) else UDim2.fromOffset(42, 0)
				key.Label.Size = if small then UDim2.new(1, -4, 0, 16) else UDim2.new(1, -46, 1, 0)
			end
			tab.Count.Position = if small
				then UDim2.new(1, -46, 0, 0)
				elseif side then UDim2.new(1, -46, 0, 0)
				else UDim2.new(0, 0, 1, -19)
			tab.Count.Size = if small
				then UDim2.new(0, 40, 0, 32)
				elseif side then UDim2.new(0, 40, 1, 0)
				else UDim2.new(1, 0, 0, 16)
			tab.Count.TextXAlignment = if side then Enum.TextXAlignment.Right else Enum.TextXAlignment.Center
			index += 1
		end
		Layout.Place(content, contentAt)
		local clear = if side then 52 else 0 -- the close key sits beside the heading
		heading.Position = UDim2.fromOffset(0, if side then 4 else 0)
		count.Position = UDim2.new(1, -clear, 0, if side then 4 else 0)
		bar.Root.Position = UDim2.fromOffset(0, if side then 34 else 27)
		bar.Root.Size = UDim2.new(1, -clear, 0, 8)
		local top = if side then 48 else 42
		list.Position = UDim2.fromOffset(0, top)
		list.Size = UDim2.fromOffset(contentAt.W, contentAt.H - top)
	end

	local function turn(key: string)
		current = key
		list.CanvasPosition = Vector2.zero
		actions.Turn(key)
		paintTabs()
		draw()
	end

	-- The pages and what is new on them. Cheap to call often: it only rebuilds what changed.
	function view.Set(newPages: { Page }, newFresh: Fresh)
		pages, fresh = newPages, newFresh
		for _, page in pages do
			for _, entry in page.Entries do
				if entry.Pick == "Mine" then
					golemKind = entry.Id
				end
			end
		end
		-- A page may open later than the others
		local more = false
		for _, page in pages do
			if tabs[page.Key] == nil then
				more = true
				local key = Kit.Key({
					Name = page.Key .. "Tab",
					Icon = page.Icon,
					IconSize = 26,
					Text = page.Tab,
					TextSize = 15,
					Parent = tabHolder,
				}, function()
					turn(page.Key)
				end)
				if key.Label then
					key.Label.TextXAlignment = Enum.TextXAlignment.Left
					key.Label.Size = UDim2.new(1, -84, 1, 0)
				end
				tabs[page.Key] = {
					Key = key,
					Count = Kit.Label({
						Name = "Count",
						TextSize = 12,
						TextColor3 = Theme.OnColor,
						ZIndex = 3,
						Parent = key.Face,
					}),
					Dot = dotIn(key.Root),
				}
			end
		end
		if more then
			arrange()
		end
		paintTabs()
		draw()
	end

	function view.Apply(layout: { Page: Layout.Rect })
		area = layout.Page
		arrange()
		draw()
	end

	-- Opens on the first page with something new, or where it was closed.
	function view.SetOpen(open: boolean)
		isOpen = open
		shade.Visible = open
		if not open then
			signature = ""
			list:ClearAllChildren() -- models and all
			table.clear(bars)
			return
		end
		local key = current
		if next(fresh[key] or {}) == nil then
			for _, page in pages do
				if next(fresh[page.Key] or {}) ~= nil then
					key = page.Key
					break
				end
			end
		end
		turn(key)
		Kit.Bump(panel, 0.03)
	end

	-- To the page before or after.
	function view.Step(direction: number)
		for index, page in pages do
			if page.Key == current then
				turn(pages[(index - 1 + direction) % #pages + 1].Key)
				return
			end
		end
	end

	-- Where a gamepad starts.
	view.First = close.Root
	return view
end

return BookView
