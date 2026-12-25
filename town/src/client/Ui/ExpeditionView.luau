--!strict
-- The expedition sheet: the parties that are out or back, and the page where a new one is put together.
-- It shows what it is told and reports taps; ExpeditionController knows the town.
local Layout = require(script.Parent.Layout)
local ExpeditionArt = require(script.Parent.ExpeditionArt)
local ExpeditionLayout = require(script.Parent.ExpeditionLayout)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Theme = require(script.Parent.Theme)

local ExpeditionView = {}

export type Page = "Parties" | "Plan"
export type GoodLine = { Id: string, Text: string, Color: Color3 }
export type Party = {
	Id: number,
	Place: string, -- picture
	Name: string,
	Status: string,
	Share: number, -- of the way, 0..1
	Back: boolean,
	Busy: boolean, -- asked to unpack, no answer yet
	Goods: { GoodLine },
}
export type Spot = { Id: string, Name: string, Locked: boolean }
export type Plan = {
	Place: string,
	People: number,
	Free: string,
	CanLess: boolean,
	CanMore: boolean,
	Seconds: number,
	Note: string?, -- instead of the goods: why it cannot be
	Goods: { GoodLine },
	Send: string,
	CanSend: boolean,
}
export type Actions = {
	Close: () -> (),
	Back: () -> (),
	Other: () -> (),
	New: () -> (),
	Unpack: (id: number) -> (),
	Place: (id: string) -> (),
	People: (change: number) -> (),
	Time: (seconds: number) -> (),
	Send: () -> (),
}

local CHIP = 22 -- height of a good with its number
local OTHER = 62 -- width of the key that leads over to the other sheet
local NIGHT = Color3.fromRGB(36, 28, 24)

-- Goods one after the other, wrapped inside the holder. Widths come from the words, so nothing has to be measured.
local function goodsRow(parent: GuiObject, name: string)
	local holder = Kit.Box({ Name = name, Parent = parent })
	local shown = ""
	local row = { Root = holder }
	function row.Set(goods: { GoodLine }, width: number)
		local key = tostring(width)
		for _, good in goods do
			key ..= `|{good.Id} {good.Text}`
		end
		if key == shown then
			return
		end
		shown = key
		holder:ClearAllChildren()
		local x, y = 0, 0
		for _, good in goods do
			local w = 22 + #good.Text * 7.8 + 6
			if x > 0 and x + w > width then
				x, y = 0, y + CHIP
			end
			local chip = Kit.Box({
				Name = good.Id,
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(w, CHIP),
				Parent = holder,
			})
			if Icons.Exists(good.Id) then
				Kit.Icon(good.Id, {
					Name = "Icon",
					Position = UDim2.fromOffset(0, 2),
					Size = UDim2.fromOffset(18, 18),
					Parent = chip,
				})
			else
				local dot = Kit.new("Frame", {
					Name = "Icon",
					BackgroundColor3 = good.Color,
					Position = UDim2.fromOffset(2, 4),
					Size = UDim2.fromOffset(14, 14),
					Parent = chip,
				})
				Kit.Corner(dot, 5)
				Kit.Stroke(dot, good.Color:Lerp(Theme.Ink, 0.4), 1)
			end
			Kit.Label({
				Name = "Text",
				Text = good.Text,
				TextSize = 14,
				Position = UDim2.fromOffset(22, 0),
				Size = UDim2.new(1, -22, 1, 0),
				Parent = chip,
			})
			x += w
		end
	end
	return row
end

local function picture(parent: GuiObject): Frame
	local well = Kit.new("Frame", { Name = "Picture", ClipsDescendants = true, Parent = parent })
	Kit.Corner(well, 10)
	return well
end

function ExpeditionView.new(
	root: Frame,
	slots: number,
	spots: { Spot },
	times: { number },
	timeName: (seconds: number) -> string,
	actions: Actions
)
	local view = {}
	local sheet: ExpeditionLayout.Sheet? = nil
	local page: Page? = nil
	local parties: { Party } = {}
	local sendReason: string? = nil
	local plan: Plan? = nil

	local shade: TextButton = Kit.new("TextButton", {
		Name = "Shade",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		Parent = root,
	})
	shade.Activated:Connect(function()
		actions.Close()
	end)
	Kit.Dim(shade, 0.55)
	local panel = Kit.Panel({ Name = "Panel", Radius = 22, Active = true, Parent = shade })
	local title = Kit.Label({ Name = "Title", Heading = true, TextSize = 23, Parent = panel })
	local sub = Kit.Label({ Name = "Sub", TextSize = 14, TextColor3 = Theme.InkSoft, Parent = panel })
	local close = Kit.Key({
		Name = "Close",
		Icon = "Close",
		IconSize = 18,
		Color = Theme.Stone,
		Parent = panel,
	}, actions.Close)
	local back = Kit.Key({
		Name = "Back",
		Icon = "Left",
		IconSize = 20,
		Color = Theme.Stone,
		Parent = panel,
	}, actions.Back)

	-- Over to the caravans, which share a key of the HUD with the parties
	local hasOther = false
	local other = Kit.Key({
		Name = "Other",
		Icon = "Caravan",
		IconSize = 18,
		Text = "Trade",
		TextSize = 13,
		Stack = true,
		Color = Theme.Honey,
		Parent = panel,
	}, actions.Other)

	-- The parties
	local home = Kit.Box({ Name = "Parties", Size = UDim2.fromScale(1, 1), Parent = panel })
	local cards: { any } = {}
	for index = 1, slots do
		local card = Kit.new("Frame", { Name = `Party{index}`, BackgroundColor3 = Theme.PaperDeep, Parent = home })
		Kit.Corner(card, 14)
		local full = Kit.Box({ Name = "Full", Size = UDim2.fromScale(1, 1), Parent = card })
		local status = Kit.Label({ Name = "Status", TextColor3 = Theme.InkSoft, TextWrapped = true, Parent = full })
		local entry = {
			Card = card,
			Full = full,
			Picture = picture(full),
			Name = Kit.Label({ Name = "Name", Heading = true, TextSize = 17, Parent = full }),
			Status = status,
			Bar = Kit.Bar({ Name = "Bar", BackgroundColor3 = Theme.PaperEdge, Parent = full }, Theme.Honey),
			Goods = goodsRow(full, "Goods"),
			Unpack = Kit.Key({
				Name = "Unpack",
				Text = "Unpack",
				TextSize = 18,
				Color = Theme.Leaf,
				Parent = full,
			}, function()
				local party = parties[index]
				if party and party.Back and not party.Busy then
					actions.Unpack(party.Id)
				end
			end),
			New = Kit.Key({
				Name = "New",
				Text = "Send people",
				TextSize = 18,
				Icon = "Plus",
				IconSize = 18,
				Color = Theme.Persimmon,
				Parent = card,
			}, function()
				if sendReason == nil then
					actions.New()
				end
			end),
			Why = Kit.Label({
				Name = "Why",
				TextSize = 15,
				TextColor3 = Theme.InkSoft,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center,
				Position = UDim2.fromOffset(12, 6),
				Size = UDim2.new(1, -24, 1, -12),
				Parent = card,
			}),
		}
		table.insert(cards, entry)
	end

	-- A new party
	local form = Kit.Box({ Name = "Plan", Size = UDim2.fromScale(1, 1), Parent = panel })
	local places = {}
	for _, spot in spots do
		local key: TextButton = Kit.new("TextButton", {
			Name = spot.Id,
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = Theme.PaperDeep,
			Parent = form,
		})
		Kit.Corner(key, 12)
		local well = picture(key)
		local night = Kit.new("Frame", {
			Name = "Night",
			BackgroundColor3 = NIGHT,
			BackgroundTransparency = 0.45,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 20,
			Parent = well,
		})
		Kit.Corner(night, 10)
		Kit.Icon("Lock", {
			Name = "Lock",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(26, 26),
			Parent = night,
		})
		key.Activated:Connect(function()
			actions.Place(spot.Id)
		end)
		places[spot.Id] = {
			Key = key,
			Picture = well,
			Night = night,
			Ring = Kit.Stroke(key, Theme.Persimmon, 3),
			Name = Kit.Label({
				Name = "Name",
				Text = spot.Name,
				TextSize = 14,
				LineHeight = 0.9,
				TextWrapped = true,
				TextXAlignment = Enum.TextXAlignment.Center,
				Parent = key,
			}),
		}
	end
	local less = Kit.Key({ Name = "Less", Text = "-", TextSize = 26, Color = Theme.Sky, Parent = form }, function()
		actions.People(-1)
	end)
	local more = Kit.Key({ Name = "More", Text = "+", TextSize = 24, Color = Theme.Sky, Parent = form }, function()
		actions.People(1)
	end)
	local count = Kit.Box({ Name = "Count", Parent = form })
	Kit.Icon("Person", {
		Name = "Icon",
		Position = UDim2.new(0, 10, 0.5, -13),
		Size = UDim2.fromOffset(24, 24),
		Parent = count,
	})
	local number = Kit.Label({
		Name = "Number",
		Heading = true,
		TextSize = 24,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(34, 0),
		Size = UDim2.new(1, -38, 1, 0),
		Parent = count,
	})
	local free = Kit.Label({ Name = "Free", TextColor3 = Theme.InkSoft, TextWrapped = true, Parent = form })
	local hours: { [number]: Kit.Key } = {}
	for _, seconds in times do
		hours[seconds] = Kit.Key({
			Name = `Time{seconds}`,
			Text = timeName(seconds),
			TextSize = 15,
			Color = Theme.Stone,
			Radius = 11,
			Parent = form,
		}, function()
			actions.Time(seconds)
		end)
	end
	local result = Kit.Box({ Name = "Result", Parent = form })
	local note = Kit.Label({
		Name = "Note",
		TextColor3 = Theme.InkSoft,
		TextWrapped = true,
		Size = UDim2.fromScale(1, 1),
		Parent = result,
	})
	local brings = goodsRow(result, "Goods")
	local send = Kit.Key({ Name = "Send", Text = "Send", TextSize = 20, Color = Theme.Leaf, Parent = form }, function()
		if plan and plan.CanSend then
			actions.Send()
		end
	end)

	local function showParties()
		local at = sheet
		if at == nil then
			return
		end
		for index, entry in cards do
			local party = parties[index]
			entry.Full.Visible = party ~= nil
			entry.New.Root.Visible = index == #parties + 1 and sendReason == nil
			entry.Why.Visible = index == #parties + 1 and sendReason ~= nil
			entry.Why.Text = sendReason or ""
			entry.Card.BackgroundTransparency = if index <= #parties + 1 then 0 else 0.55
			if party == nil then
				continue
			end
			local rects = at.Party
			ExpeditionArt.Draw(entry.Picture, party.Place, rects.Picture.W, rects.Picture.H)
			entry.Name.Text = party.Name
			entry.Status.Text = party.Status
			entry.Status.TextColor3 = if party.Back then Theme.Leaf:Lerp(Theme.Ink, 0.35) else Theme.InkSoft
			entry.Bar.Root.Visible = not party.Back
			entry.Bar.Set(party.Share)
			local where = if party.Back then rects.GoodsBack else rects.Goods
			Layout.Place(entry.Goods.Root, where)
			entry.Goods.Set(party.Goods, where.W)
			entry.Unpack.Root.Visible = party.Back
			entry.Unpack.SetEnabled(not party.Busy)
		end
	end

	local function showPlan()
		local at, now = sheet, plan
		if at == nil or now == nil then
			return
		end
		for id, entry in places do
			entry.Ring.Enabled = id == now.Place
			entry.Key.BackgroundColor3 = if id == now.Place then Theme.Paper else Theme.PaperDeep
		end
		number.Text = tostring(now.People)
		free.Text = now.Free
		less.SetEnabled(now.CanLess)
		more.SetEnabled(now.CanMore)
		for seconds, key in hours do
			key.SetColor(if seconds == now.Seconds then Theme.Persimmon else Theme.Stone)
		end
		note.Visible = now.Note ~= nil
		note.Text = now.Note or ""
		brings.Root.Visible = now.Note == nil
		brings.Root.Size = UDim2.fromScale(1, 1)
		brings.Set(now.Goods, at.Result.W)
		send.SetText(now.Send)
		send.SetEnabled(now.CanSend)
	end

	local function arrange()
		local at = sheet
		if at == nil then
			return
		end
		Layout.Place(panel, at.Panel)
		Layout.Place(close.Root, at.Close)
		Layout.Place(back.Root, at.Back)
		Layout.Place(other.Root, { X = at.Back.X, Y = at.Back.Y, W = OTHER, H = at.Back.H })
		other.Root.Visible = page ~= "Plan" and hasOther
		local shift = if page == "Plan" then at.Back.W + 6 elseif hasOther then OTHER + 6 else 0
		for label, where in { [title] = at.Title, [sub] = at.Sub } :: { [TextLabel]: Layout.Rect } do
			Layout.Place(label, { X = where.X + shift, Y = where.Y, W = where.W - shift, H = where.H })
		end
		for index, entry in cards do
			local rects = at.Party
			Layout.Place(entry.Card, at.Cards[index])
			Layout.Place(entry.Picture, rects.Picture)
			Layout.Place(entry.Name, rects.Name)
			Layout.Place(entry.Status, rects.Status)
			Layout.Place(entry.Bar.Root, rects.Bar)
			Layout.Place(entry.Unpack.Root, rects.Unpack)
			local card = at.Cards[index]
			local w = math.min(180, card.W - 16)
			Layout.Place(entry.New.Root, { X = (card.W - w) / 2, Y = (card.H - 52) / 2, W = w, H = 52 })
		end
		for index, spot in spots do
			local entry = places[spot.Id]
			Layout.Place(entry.Key, at.Places[index])
			Layout.Place(entry.Picture, at.Picture)
			Layout.Place(entry.Name, at.PlaceName)
			ExpeditionArt.Draw(entry.Picture, spot.Id, at.Picture.W, at.Picture.H)
		end
		Layout.Place(less.Root, at.Less)
		Layout.Place(count, at.Count)
		Layout.Place(more.Root, at.More)
		Layout.Place(free, at.Free)
		for index, seconds in times do
			Layout.Place(hours[seconds].Root, at.Times[index])
		end
		Layout.Place(result, at.Result)
		Layout.Place(send.Root, at.Send)
		showParties()
		showPlan()
	end

	function view.Apply(width: number, height: number)
		sheet = ExpeditionLayout.Sheet(width, height, slots, #spots, #times)
		arrange()
	end

	-- nil closes the sheet.
	function view.Open(name: Page?)
		local before = page
		page = name
		shade.Visible = name ~= nil
		if name == nil then
			return
		end
		home.Visible = name == "Parties"
		form.Visible = name == "Plan"
		back.Root.Visible = name == "Plan"
		title.Text = if name == "Plan" then "Where to?" else "Expeditions"
		arrange()
		if before == nil then
			Kit.Bump(panel, 0.05)
		end
	end

	-- Whether a key leads over to the caravans
	function view.SetOther(there: boolean)
		if hasOther ~= there then
			hasOther = there
			arrange()
		end
	end

	function view.SetSub(text: string, tone: "Info" | "Good" | "Bad")
		sub.Text = text
		sub.TextColor3 = if tone == "Good"
			then Theme.Leaf:Lerp(Theme.Ink, 0.35)
			elseif tone == "Bad" then Theme.Berry
			else Theme.InkSoft
	end

	-- `reason`: why no more can be sent, nil when they can.
	function view.SetParties(list: { Party }, reason: string?)
		parties = list
		sendReason = reason
		showParties()
	end

	function view.SetLocked(id: string, locked: boolean)
		places[id].Night.Visible = locked
	end

	function view.SetPlan(now: Plan)
		plan = now
		showPlan()
	end

	-- Where a gamepad starts.
	function view.First(): GuiObject
		if page == "Plan" then
			return send.Root
		end
		for index, entry in cards do
			if parties[index] and parties[index].Back then
				return entry.Unpack.Root
			end
		end
		local new = cards[#parties + 1]
		return if new and new.New.Root.Visible then new.New.Root else close.Root
	end

	return view
end

return ExpeditionView
