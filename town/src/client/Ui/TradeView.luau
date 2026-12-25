--!strict
-- The trade sheet: the caravans on the road, and the page where a new one is loaded. It shows what it is told and reports
-- taps; TradeController knows the town.
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Theme = require(script.Parent.Theme)
local TradeLayout = require(script.Parent.TradeLayout)

local TradeView = {}

export type Page = "Caravans" | "Plan"
export type Tone = "Info" | "Good" | "Bad"
export type Caravan = {
	Id: number,
	Color: Color3,
	Name: string,
	Status: string,
	Share: number, -- of the whole trip, 0..1
	Load: string,
	Again: boolean,
}
export type Realm = { Id: string, Name: string, Color: Color3 }
export type Choice = { Id: string, Name: string, Chosen: boolean, Extra: boolean? }
export type Plan = {
	Realm: string,
	Loads: { Choice },
	Brings: { Choice },
	Result: string,
	Again: boolean,
	CanSend: boolean,
}
export type Actions = {
	Close: () -> (),
	Back: () -> (),
	Other: () -> (),
	New: () -> (),
	Stay: (id: number) -> (), -- turns "goes again" on or off
	Realm: (id: string) -> (),
	Load: (good: string) -> (),
	Bring: (good: string) -> (),
	Again: () -> (),
	Send: () -> (),
}

local ROOMY = 360 -- pixels a whole line under the title needs
local OTHER = 62 -- width of the key that leads over to the other sheet
local NIGHT = Color3.fromRGB(36, 28, 24)
local SKY, GROUND = Color3.fromRGB(233, 214, 178), Color3.fromRGB(122, 140, 84)
local STONE, ROOF = Color3.fromRGB(184, 168, 138), Color3.fromRGB(125, 74, 60)

-- A gate between two towers under the kingdom's flag, drawn from plain frames. x, y, w, h in a square at the picture's foot.
local CASTLE: { { any } } = {
	{ 0.44, 0.02, 0.05, 0.4, ROOF },
	{ 0.49, 0.04, 0.3, 0.2, "Flag" },
	{ 0.3, 0.32, 0.4, 0.5, STONE },
	{ 0.08, 0.44, 0.2, 0.42, STONE },
	{ 0.72, 0.44, 0.2, 0.42, STONE },
	{ 0.05, 0.36, 0.26, 0.12, ROOF },
	{ 0.69, 0.36, 0.26, 0.12, ROOF },
	{ 0.42, 0.54, 0.16, 0.32, NIGHT },
}

local function drawCastle(well: Frame, color: Color3, width: number, height: number)
	local key = `{color:ToHex()} {math.round(width)}x{math.round(height)}`
	if well:GetAttribute("Art") == key then
		return
	end
	well:SetAttribute("Art", key)
	well.BackgroundColor3 = SKY
	local old = well:FindFirstChild("Art")
	if old then
		old:Destroy()
	end
	local holder = Kit.Box({ Name = "Art", Size = UDim2.fromScale(1, 1), Parent = well })
	local side = math.min(width, height)
	local function add(x: number, y: number, w: number, h: number, shade: Color3, z: number)
		Kit.new("Frame", {
			Name = "Shape",
			BackgroundColor3 = shade,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, h),
			ZIndex = z,
			Parent = holder,
		})
	end
	add(0, height - side * 0.18, width, side * 0.18 + 1, GROUND, 1)
	for index, shape in CASTLE do
		add(
			(width - side) / 2 + shape[1] * side,
			height - side + shape[2] * side,
			shape[3] * side,
			shape[4] * side,
			if shape[5] == "Flag" then color else shape[5],
			index + 1
		)
	end
end

local function picture(parent: GuiObject): Frame
	local well = Kit.new("Frame", { Name = "Picture", ClipsDescendants = true, Parent = parent })
	Kit.Corner(well, 10)
	return well
end

function TradeView.new(root: Frame, slots: number, realms: { Realm }, actions: Actions)
	local view = {}
	local sheet: TradeLayout.Sheet? = nil
	local page: Page? = nil
	local caravans: { Caravan } = {}
	local reason: string? = nil
	local plan: Plan? = nil
	local hasOther = false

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
	local function key(name: string, icon: string, press: () -> ()): Kit.Key
		return Kit.Key({ Name = name, Icon = icon, IconSize = 20, Color = Theme.Stone, Parent = panel }, press)
	end
	local close = key("Close", "Close", actions.Close)
	local back = key("Back", "Left", actions.Back)
	local other = Kit.Key({
		Name = "Other",
		Icon = "Expedition",
		IconSize = 18,
		Text = "Trips",
		TextSize = 13,
		Stack = true,
		Color = Theme.Leaf,
		Parent = panel,
	}, actions.Other)

	-- The caravans
	local home = Kit.Box({ Name = "Caravans", Size = UDim2.fromScale(1, 1), Parent = panel })
	local cards: { any } = {}
	for index = 1, slots do
		local card = Kit.new("Frame", { Name = `Caravan{index}`, BackgroundColor3 = Theme.PaperDeep, Parent = home })
		Kit.Corner(card, 14)
		local full = Kit.Box({ Name = "Full", Size = UDim2.fromScale(1, 1), Parent = card })
		local function words(name: string): TextLabel
			return Kit.Label({
				Name = name,
				TextSize = 14,
				TextColor3 = Theme.InkSoft,
				TextWrapped = true,
				Parent = full,
			})
		end
		table.insert(cards, {
			Card = card,
			Full = full,
			Picture = picture(full),
			Name = Kit.Label({ Name = "Name", Heading = true, TextSize = 17, Parent = full }),
			Status = words("Status"),
			Bar = Kit.Bar({ Name = "Bar", BackgroundColor3 = Theme.PaperEdge, Parent = full }, Theme.Honey),
			Load = words("Load"),
			Again = Kit.Key({
				Name = "Stay",
				Text = "Goes again",
				TextSize = 15,
				Color = Theme.Leaf,
				Parent = full,
			}, function()
				local caravan = caravans[index]
				if caravan then
					actions.Stay(caravan.Id)
				end
			end),
			New = Kit.Key({
				Name = "New",
				Text = "New caravan",
				TextSize = 17,
				Icon = "Plus",
				IconSize = 18,
				Color = Theme.Persimmon,
				Parent = card,
			}, function()
				if reason == nil then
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
		})
	end

	-- A new one
	local form = Kit.Box({ Name = "Plan", Size = UDim2.fromScale(1, 1), Parent = panel })
	local places: { [string]: any } = {}
	for _, realm in realms do
		local button: TextButton = Kit.new("TextButton", {
			Name = realm.Id,
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = Theme.PaperDeep,
			Parent = form,
		})
		Kit.Corner(button, 12)
		local well = picture(button)
		local night = Kit.new("Frame", {
			Name = "Night",
			BackgroundColor3 = NIGHT,
			BackgroundTransparency = 0.4,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 20,
			Parent = well,
		})
		Kit.Corner(night, 10)
		Kit.Icon("Lock", {
			Name = "Lock",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(20, 20),
			Parent = night,
		})
		button.Activated:Connect(function()
			actions.Realm(realm.Id)
		end)
		places[realm.Id] = {
			Key = button,
			Picture = well,
			Night = night,
			Ring = Kit.Stroke(button, Theme.Persimmon, 3),
			Name = Kit.Label({
				Name = "Name",
				Text = realm.Name,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Center,
				Parent = button,
			}),
		}
	end
	local function word(name: string, text: string): TextLabel
		return Kit.Label({ Name = name, Heading = true, Text = text, TextSize = 14, Parent = form })
	end
	local loadWord, bringWord = word("LoadWord", "Load"), word("BringWord", "Bring")
	local function choices(name: string, press: (good: string) -> ()): { any }
		local list = {}
		for index = 1, TradeLayout.Choices do
			local shown = ""
			local one: any
			local made = Kit.Key({
				Name = `{name}{index}`,
				Text = "",
				TextSize = 12,
				Icon = "Coins",
				IconSize = 18,
				Stack = true,
				Radius = 11,
				Color = Theme.Stone,
				Parent = form,
			}, function()
				if shown ~= "" then
					press(shown)
				end
			end)
			-- Pays extra now
			local star = Kit.new("Frame", {
				Name = "Star",
				AnchorPoint = Vector2.new(0.5, 0.5),
				BackgroundColor3 = Theme.Honey,
				Position = UDim2.new(1, -8, 0, 8),
				Size = UDim2.fromOffset(12, 12),
				ZIndex = 6,
				Parent = made.Root,
			})
			Kit.Corner(star, 6)
			Kit.Stroke(star, Theme.OnColor, 2)
			one = {
				Key = made,
				Set = function(choice: Choice?)
					made.Root.Visible = choice ~= nil
					if choice == nil then
						return
					end
					if shown ~= choice.Id then
						shown = choice.Id
						Icons.Draw(made.Icon :: Frame, choice.Id)
						made.SetText(choice.Name)
					end
					star.Visible = choice.Extra == true
					made.SetColor(if choice.Chosen then Theme.Persimmon else Theme.Stone)
				end,
			}
			table.insert(list, one)
		end
		return list
	end
	local loads = choices("Load", actions.Load)
	local brings = choices("Bring", actions.Bring)
	local result = Kit.Label({
		Name = "Result",
		TextSize = 13,
		TextColor3 = Theme.InkSoft,
		TextWrapped = true,
		LineHeight = 0.95,
		Parent = form,
	})
	local again = Kit.Key(
		{ Name = "Again", Text = "Once", TextSize = 15, Color = Theme.Stone, Parent = form },
		function()
			actions.Again()
		end
	)
	local send = Kit.Key({ Name = "Send", Text = "Send", TextSize = 19, Color = Theme.Leaf, Parent = form }, function()
		if plan and plan.CanSend then
			actions.Send()
		end
	end)

	local function showCaravans()
		local at = sheet
		if at == nil then
			return
		end
		for index, entry in cards do
			local caravan = caravans[index]
			local isNext = index == #caravans + 1
			entry.Full.Visible = caravan ~= nil
			entry.New.Root.Visible = isNext and reason == nil
			entry.Why.Visible = isNext and reason ~= nil
			entry.Why.Text = reason or ""
			entry.Card.BackgroundTransparency = if index <= #caravans + 1 then 0 else 0.55
			if caravan then
				drawCastle(entry.Picture, caravan.Color, at.Card.Picture.W, at.Card.Picture.H)
				entry.Name.Text = caravan.Name
				entry.Status.Text = caravan.Status
				entry.Bar.Set(caravan.Share)
				entry.Load.Text = caravan.Load
				entry.Again.SetText(if caravan.Again then "Goes again" else "Goes once")
				entry.Again.SetColor(if caravan.Again then Theme.Leaf else Theme.Stone)
			end
		end
	end

	local function showPlan()
		local now = plan
		if now == nil then
			return
		end
		for id, entry in places do
			entry.Ring.Enabled = id == now.Realm
			entry.Key.BackgroundColor3 = if id == now.Realm then Theme.Paper else Theme.PaperDeep
		end
		for index, one in loads do
			one.Set(now.Loads[index])
		end
		for index, one in brings do
			one.Set(now.Brings[index])
		end
		result.Text = now.Result
		again.SetText(if now.Again then "Again and again" else "Once")
		again.SetColor(if now.Again then Theme.Leaf else Theme.Stone)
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
		back.Root.Visible = page == "Plan"
		other.Root.Visible = page ~= "Plan" and hasOther
		local shift = if page == "Plan" then at.Back.W + 6 elseif hasOther then OTHER + 6 else 0
		for label, where in { [title] = at.Title, [sub] = at.Sub } :: { [TextLabel]: Layout.Rect } do
			Layout.Place(label, { X = where.X + shift, Y = where.Y, W = where.W - shift, H = where.H })
		end
		for index, entry in cards do
			local rects, card = at.Card, at.Cards[index]
			Layout.Place(entry.Card, card)
			Layout.Place(entry.Picture, rects.Picture)
			Layout.Place(entry.Name, rects.Name)
			Layout.Place(entry.Status, rects.Status)
			Layout.Place(entry.Bar.Root, rects.Bar)
			Layout.Place(entry.Load, rects.Load)
			Layout.Place(entry.Again.Root, rects.Again)
			local w = math.min(180, card.W - 16)
			Layout.Place(entry.New.Root, { X = (card.W - w) / 2, Y = (card.H - 52) / 2, W = w, H = 52 })
		end
		for index, realm in realms do
			local entry = places[realm.Id]
			Layout.Place(entry.Key, at.Realms[index])
			Layout.Place(entry.Picture, at.Picture)
			Layout.Place(entry.Name, at.RealmName)
			drawCastle(entry.Picture, realm.Color, at.Picture.W, at.Picture.H)
		end
		Layout.Place(loadWord, at.LoadWord)
		Layout.Place(bringWord, at.BringWord)
		for index = 1, TradeLayout.Choices do
			Layout.Place(loads[index].Key.Root, at.Loads[index])
			Layout.Place(brings[index].Key.Root, at.Brings[index])
		end
		Layout.Place(result, at.Result)
		Layout.Place(again.Root, at.Again)
		Layout.Place(send.Root, at.Send)
		showCaravans()
		showPlan()
	end

	function view.Apply(width: number, height: number)
		sheet = TradeLayout.Sheet(width, height, slots, #realms)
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
		home.Visible = name == "Caravans"
		form.Visible = name == "Plan"
		title.Text = if name == "Plan" then "Load a caravan" else "Trade"
		arrange()
		if before == nil then
			Kit.Bump(panel, 0.05)
		end
	end

	-- Whether a key leads over to the expeditions
	function view.SetOther(there: boolean)
		if hasOther ~= there then
			hasOther = there
			arrange()
		end
	end

	-- `short`: what narrow phones say instead
	function view.SetSub(text: string, tone: Tone, short: string?)
		local narrow = sheet ~= nil and sheet.Sub.W < ROOMY
		sub.Text = if narrow and short then short else text
		sub.TextColor3 = if tone == "Good"
			then Theme.Leaf:Lerp(Theme.Ink, 0.35)
			elseif tone == "Bad" then Theme.Berry
			else Theme.InkSoft
	end

	-- `why`: why no more can be sent, nil when they can.
	function view.SetCaravans(list: { Caravan }, why: string?)
		caravans = list
		reason = why
		showCaravans()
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
		local new = cards[#caravans + 1]
		return if new and new.New.Root.Visible then new.New.Root else close.Root
	end

	return view
end

return TradeView
