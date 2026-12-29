--!strict
-- The screen of a war (WAR.md): what one has, what to do, the squads and what they can be told, and the golem's moves.
-- It shows what it is told and reports presses; ModeController knows the war.
local War = script.Parent
local Client = War.Parent
local AboveMap = require(War.AboveMap)
local Kit = require(Client:WaitForChild("Ui").Kit)
local MoveKey = require(Client:WaitForChild("Battle").MoveKey)
local Theme = require(Client.Ui.Theme)
local WarIcons = require(War.WarIcons)
local WarLayout = require(War.WarLayout)

export type Tone = "Info" | "Good" | "Bad"
export type Chip = { Id: number, Look: string, Men: number, Share: number, Chosen: boolean, Fighting: boolean }
export type ModeKey = { Id: string, Text: string, Icon: string?, Color: Color3?, Left: string? }
export type Actions = {
	All: () -> (),
	Squad: (id: number) -> (),
	Follow: () -> (),
	Hold: () -> (),
	Call: () -> (),
	Map: () -> (),
	Charge: () -> (),
	Form: () -> (),
	Move: (move: string) -> (),
	Leave: () -> (),
	Golem: () -> (), -- a press on its health: choose it, the second time look there
	CallAll: () -> (), -- in a battle seen from above: out of the golem
	CallKind: (order: number) -> (),
	Look: (x: number, z: number) -> (), -- on the small map
}

local TONES: { [string]: Color3 } = { Info = Theme.Text, Good = Theme.Good, Bad = Theme.Bad }
local SAY_SECONDS = 4.5

local WarScreen = {}

local function place(thing: GuiObject, at: { X: number, Y: number, W: number, H: number })
	thing.Position = UDim2.fromOffset(at.X, at.Y)
	thing.Size = UDim2.fromOffset(at.W, at.H)
end

local function icon(name: string, props: { [string]: any }): Frame
	local holder = Kit.Box(props)
	WarIcons.Draw(holder, name)
	return holder
end

-- The row of squads; also at the foot of the map
-- `calls`: the row of those who wait inside instead, which has one colour
function WarScreen.Bar(parent: Instance, onAll: () -> (), onSquad: (id: number) -> (), calls: boolean?)
	local bar = {}
	local holder: ScrollingFrame = Kit.new("ScrollingFrame", {
		Name = if calls then "Calls" else "Squads",
		BackgroundTransparency = 1,
		ScrollBarThickness = 0,
		ClipsDescendants = true,
		CanvasSize = UDim2.new(),
		Parent = parent,
	})
	local size = { W = 50, H = 54 }
	local tall = false
	type Made = { Key: Kit.Key, Icon: Frame, Look: string, Men: TextLabel, Bar: Kit.Bar }
	local made: { [number]: Made } = {}
	local all = Kit.Key(
		{ Name = if calls then "CallAll" else "All", Text = "All", TextSize = 16, Color = Theme.Stone, Parent = holder },
		onAll
	)
	local shown: { Chip } = {}
	local calm = false

	-- Seen from above, the field is what is colourful: who is chosen is blue, and nothing else
	function bar.Calm(on: boolean)
		calm = on
	end

	local function put(root: GuiObject, index: number)
		local x, y = index * (size.W + 4), 0
		if tall then
			-- Two beside each other, in a column
			x, y = (index % 2) * (size.W + 4), math.floor(index / 2) * (size.H + 4)
		end
		root.Position = UDim2.fromOffset(x, y)
		root.Size = UDim2.fromOffset(size.W, size.H)
	end
	local function arrange()
		put(all.Root, 0)
		for index, chip in shown do
			put(made[chip.Id].Key.Root, index)
		end
		local count = #shown + 1
		holder.CanvasSize = if tall
			then UDim2.fromOffset(0, math.ceil(count / 2) * (size.H + 4))
			else UDim2.fromOffset(count * (size.W + 4), 0)
	end

	-- `column`: two beside each other, from top to bottom
	function bar.Apply(at: { X: number, Y: number, W: number, H: number }, w: number, h: number, column: boolean?)
		place(holder, at)
		size = { W = w, H = h }
		tall = column == true
		arrange()
	end

	function bar.Show(on: boolean)
		holder.Visible = on
	end

	function bar.Set(chips: { Chip })
		local seen: { [number]: boolean } = {}
		local everyone = #chips > 0
		for _, chip in chips do
			seen[chip.Id] = true
			everyone = everyone and chip.Chosen
			local one = made[chip.Id]
			if one == nil then
				local id = chip.Id
				local key = Kit.Key(
					{ Name = `{if calls then "Call" else "Squad"}{id}`, Color = Theme.Stone, Parent = holder },
					function()
						onSquad(id)
					end
				)
				local new: Made = {
					Key = key,
					Look = chip.Look,
					Icon = icon(chip.Look, {
						Name = "Icon",
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.new(0.5, 0, 0, 4),
						Size = UDim2.fromOffset(24, 24),
						Parent = key.Face,
					}),
					Men = Kit.Label({
						Name = "Men",
						Heading = true,
						TextSize = 13,
						TextColor3 = Theme.OnColor,
						TextXAlignment = Enum.TextXAlignment.Center,
						Position = UDim2.new(0, 0, 1, -24),
						Size = UDim2.new(1, 0, 0, 15),
						Parent = key.Face,
					}),
					Bar = Kit.Bar({
						Name = "Health",
						Position = UDim2.new(0, 6, 1, -8),
						Size = UDim2.new(1, -12, 0, 4),
						Parent = key.Face,
					}, Theme.Leaf),
				}
				Kit.Outline(new.Men, 1.5)
				made[id], one = new, new
			end
			local now = one :: Made
			now.Men.Text = tostring(chip.Men)
			now.Bar.Set(chip.Share, if chip.Share < 0.35 then Theme.Berry else Theme.Leaf)
			now.Key.SetColor(
				if calls
					then Theme.Persimmon
					elseif calm and chip.Chosen then Theme.Sky
					elseif chip.Fighting then Theme.Berry
					elseif chip.Chosen then Theme.Persimmon
					else Theme.Stone
			)
			now.Key.SetFocus(chip.Chosen)
		end
		for id, one in made do
			if not seen[id] then
				one.Key.Root:Destroy()
				made[id] = nil
			end
		end
		all.SetFocus(everyone)
		all.SetColor(
			if calls
				then Theme.Persimmon
				elseif not everyone then Theme.Stone
				elseif calm then Theme.Sky
				else Theme.Persimmon
		)
		shown = chips
		arrange()
	end
	return bar
end

function WarScreen.new(root: Frame, actions: Actions)
	local view = {}
	local layout: WarLayout.War? = nil
	local hints = false
	local has = true -- supplies or a golem
	local leads, calls = true, true -- has squads; can call some
	local onBoard = false -- the war map is open: only what is about it
	local onField = false -- a battlefield has other orders, and no map
	local above = false -- seen from above: with a small map
	local shape = { W = 1280, H = 720, Touch = false, Keys = false }
	local hud = Kit.Box({ Name = "War", Size = UDim2.fromScale(1, 1), Visible = false, Parent = root })

	-- What one has
	local supplies = Kit.Panel({ Name = "Supplies", Parent = hud })
	local cart = icon(
		"Caravan",
		{ Name = "Icon", Position = UDim2.fromOffset(7, 4), Size = UDim2.fromOffset(24, 24), Parent = supplies }
	)
	local men = icon(
		"Ranks",
		{ Name = "Men", Position = UDim2.fromOffset(8, 5), Size = UDim2.fromOffset(22, 22), Parent = supplies }
	)
	men.Visible = false
	local suppliesText = Kit.Label({
		Name = "Have",
		Heading = true,
		TextSize = 17,
		Position = UDim2.fromOffset(36, 4),
		Size = UDim2.fromOffset(46, 24),
		Parent = supplies,
	})
	local suppliesRate = Kit.Label({
		Name = "Rate",
		TextSize = 13,
		TextColor3 = Theme.TextSoft,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromOffset(80, 5),
		Size = UDim2.new(1, -88, 0, 22),
		Parent = supplies,
	})
	local golem = icon(
		"Golem",
		{ Name = "Golem", Position = UDim2.fromOffset(8, 32), Size = UDim2.fromOffset(22, 22), Parent = supplies }
	)
	local golemBar = Kit.Bar({
		Name = "Health",
		Position = UDim2.fromOffset(36, 37),
		Size = UDim2.new(1, -46, 0, 12),
		Parent = supplies,
	}, Theme.Leaf)

	local pickGolem: TextButton = Kit.new("TextButton", {
		Name = "PickGolem",
		Text = "",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 4,
		Visible = false,
		Parent = supplies,
	})
	pickGolem.Activated:Connect(function()
		actions.Golem()
	end)
	Kit.Corner(pickGolem)
	local chosenEdge = Kit.Stroke(pickGolem, Theme.Honey, 3)
	chosenEdge.Enabled = false
	view.Map = AboveMap.new(hud, actions.Look)

	-- What to do
	local goal = Kit.Panel({ Name = "Goal", Piece = "Note", BackgroundColor3 = Theme.Paper, Parent = hud })
	local goalText = Kit.Label({
		Name = "Text",
		TextSize = 14,
		LineHeight = 0.92,
		TextColor3 = Theme.Ink,
		TextWrapped = true,
		Parent = goal,
	})
	local clock = Kit.Label({
		Name = "Clock",
		Heading = true,
		TextSize = 18,
		TextColor3 = Theme.Ink,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.new(1, -66, 0, 0),
		Size = UDim2.new(0, 56, 1, 0),
		Visible = false,
		Parent = goal,
	})
	local goalBar = Kit.Bar({
		Name = "Share",
		Position = UDim2.new(0, 10, 1, -7),
		Size = UDim2.new(1, -20, 0, 4),
		Visible = false,
		Parent = goal,
	}, Theme.Persimmon)
	local function fitGoal()
		local right = if clock.Visible then 70 else 10
		goalText.Position = UDim2.fromOffset(12, 2)
		goalText.Size = UDim2.new(1, -12 - right, 1, if goalBar.Root.Visible then -10 else -4)
	end

	local message = Kit.Panel({ Name = "Message", Visible = false, ZIndex = 5, Parent = hud })
	local messageText = Kit.Label({
		Name = "Text",
		Heading = true,
		TextSize = 14,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.new(1, -16, 1, 0),
		Parent = message,
	})
	local said = 0

	-- Leaving, asked twice
	local confirm: Frame
	local leave = Kit.Key(
		{ Name = "Leave", Icon = "Close", IconSize = 18, Color = Theme.Stone, Parent = hud },
		function()
			confirm.Visible = not confirm.Visible
		end
	)
	confirm = Kit.Panel({ Name = "Confirm", Visible = false, Active = true, ZIndex = 8, Parent = hud })
	Kit.Label({
		Name = "Ask",
		Text = "Leave the war?",
		Heading = true,
		TextSize = 17,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 8),
		Size = UDim2.new(1, 0, 0, 28),
		Parent = confirm,
	})
	Kit.Key({
		Name = "Yes",
		Text = "Leave",
		Color = Theme.Berry,
		Position = UDim2.fromOffset(12, 46),
		Size = UDim2.new(0.5, -18, 0, 46),
		Parent = confirm,
	}, function()
		confirm.Visible = false
		actions.Leave()
	end)
	Kit.Key({
		Name = "No",
		Text = "Stay",
		Color = Theme.Leaf,
		Position = UDim2.new(0.5, 6, 0, 46),
		Size = UDim2.new(0.5, -18, 0, 46),
		Parent = confirm,
	}, function()
		confirm.Visible = false
	end)

	-- What squads are told
	local orders: { [string]: { Key: Kit.Key, Hint: string, Chip: TextLabel, Color: Color3, Picture: GuiObject } } = {}
	local function order(name: string, text: string, picture: string, color: Color3, hint: string, press: () -> ())
		local key = Kit.Key({ Name = name, Text = text, TextSize = 13, Color = color, Parent = hud }, press)
		local drawn = icon(picture, {
			Name = "Picture",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 6, 0.5, 0),
			Size = UDim2.fromOffset(20, 20),
			Parent = key.Face,
		})
		local label = key.Label :: TextLabel
		label.LineHeight = 0.85
		orders[name] = { Key = key, Hint = hint, Chip = Kit.Shortcut(key.Root, ""), Color = color, Picture = drawn }
	end
	order("Follow", "With me", "Follow", Theme.Leaf, "Z", actions.Follow)
	order("Hold", "Hold", "Shield", Theme.Sky, "X", actions.Hold)
	order("Call", "Call", "Call", Theme.Honey, "C", actions.Call)
	order("Map", "Map", "Places", Theme.Stone, "M", actions.Map)
	order("Charge", "Charge", "Swords", Theme.Berry, "R", actions.Charge)
	order("Form", "In line", "Ranks", Theme.Sky, "F", actions.Form)
	-- From left to right, in the world and on a battlefield
	local WORLD, FIELD = { "Follow", "Hold", "Call", "Map" }, { "Charge", "Follow", "Form", "Call" }
	local bar = WarScreen.Bar(hud, actions.All, actions.Squad)
	local callBar = WarScreen.Bar(hud, actions.CallAll, actions.CallKind, true)
	callBar.Show(false)
	local calling = false
	-- Who has no squads, and can't call any, needs no keys for them
	local function showOrders()
		local any = (leads or calls) and not onBoard
		supplies.Visible = has and not onBoard
		local now = if onField then FIELD else WORLD
		local slots = if layout then layout.Orders else nil
		for name, one in orders do
			local slot = table.find(now, name)
			one.Key.Root.Visible = slot ~= nil
				and not onBoard
				and (name == "Map" or (if name == "Call" then calls else any))
			if slot and slots then
				place(one.Key.Root, slots[slot])
				-- On the smallest phones there is room for the word or the picture
				local both = slots[slot].W >= 72
				local label = one.Key.Label :: TextLabel
				one.Picture.Visible = both
				label.Position = UDim2.fromOffset(if both then 28 else 2, 0)
				label.Size = UDim2.new(1, if both then -31 else -4, 1, 0)
			end
			one.Chip.Text = if hints then one.Hint else ""
		end
		bar.Show(any and not calling)
		callBar.Show(calling and not onBoard)
		orders.Call.Key.SetFocus(calling)
	end

	-- What the golem does
	local moves: { [string]: MoveKey.MoveKey } = {
		Stomp = MoveKey.new(hud, "Stomp", "Stomp", Theme.Wood, function()
			actions.Move("Stomp")
		end, function() end),
		Throw = MoveKey.new(hud, "Volley", "Throw", Theme.Berry, function()
			actions.Move("Throw")
		end, function() end),
	}
	local hidden = false
	local own: { Kit.Key } = {}

	local function placeMoves()
		local now = layout
		if now == nil then
			return
		end
		local free = 1
		for index, name in { "Stomp", "Throw" } do
			moves[name].Root.Visible = not hidden and not onBoard
			moves[name].Apply(
				now.Moves[index],
				now.Round,
				if hints then (if name == "Stomp" then "Q" else "E") else nil
			)
			if not hidden and not onBoard then
				free = index + 1
			end
		end
		for index, key in own do
			place(key.Root, now.Moves[free + index - 1])
		end
	end

	-- Keys of the mode, beside the moves or instead of them
	function view.SetKeys(list: { ModeKey }, onPress: (id: string) -> (), hideMoves: boolean?)
		for _, key in own do
			key.Root:Destroy()
		end
		table.clear(own)
		hidden = hideMoves == true
		for index, new in list do
			if index > 4 then
				break
			end
			local id = new.Id
			local key = Kit.Key({
				Name = `Mode{id}`,
				Text = new.Text,
				TextSize = 12,
				Color = new.Color or Theme.Sky,
				Parent = hud,
			}, function()
				onPress(id)
			end)
			local label = key.Label :: TextLabel
			label.TextYAlignment = Enum.TextYAlignment.Bottom
			label.Position = UDim2.fromOffset(2, 0)
			label.Size = UDim2.new(1, -4, 1, -5)
			if new.Icon then
				icon(new.Icon, {
					Name = "Picture",
					AnchorPoint = Vector2.new(0.5, 0),
					Position = UDim2.new(0.5, 0, 0, 6),
					Size = UDim2.fromOffset(28, 28),
					Parent = key.Face,
				})
			end
			table.insert(own, key)
		end
		placeMoves()
	end

	function view.SetMove(name: string, share: number, seconds: number, enabled: boolean)
		moves[name].Set(share, seconds, false, enabled)
	end

	function view.Apply(w: number, h: number, touch: boolean, keys: boolean)
		shape = { W = w, H = h, Touch = touch, Keys = keys }
		local now = WarLayout.War(w, h, touch, above)
		layout, hints = now, keys
		view.Map.Apply(now.Map)
		place(supplies, now.Supplies)
		place(goal, now.Goal)
		place(message, now.Message)
		place(leave.Root, now.Leave)
		place(confirm, now.Confirm)
		showOrders()
		bar.Apply(now.Bar, now.Chip.W, now.Chip.H)
		callBar.Apply(now.Bar, now.Chip.W, now.Chip.H)
		fitGoal()
		placeMoves()
	end

	function view.Free(): { X: number, Y: number, W: number, H: number }
		local now = layout
		return if now then table.clone(now.Free) else { X = 8, Y = 74, W = 172, H = 176 }
	end

	function view.SetOpen(open: boolean)
		hud.Visible = open
		confirm.Visible = false
		if not open then
			message.Visible = false
		end
	end

	function view.SetSquads(list: { Chip })
		bar.Set(list)
		local any = false
		for _, chip in list do
			any = any or chip.Chosen
		end
		for _, name in { "Follow", "Hold", "Charge", "Form" } do
			orders[name].Key.SetEnabled(any)
		end
		leads = #list > 0
		showOrders()
	end

	-- Who can be called stands in the squads' place; nil puts the squads back
	function view.SetCalls(list: { Chip }?)
		calling = list ~= nil
		callBar.Set(list or {})
		showOrders()
	end

	function view.SetBoard(on: boolean)
		if on ~= onBoard then
			onBoard = on
			showOrders()
			placeMoves()
		end
	end

	function view.SetField(on: boolean, fromAbove: boolean?)
		onField = on
		if above ~= (fromAbove == true) then
			above = fromAbove == true
			pickGolem.Visible = above
			bar.Calm(above)
			for _, one in orders do
				one.Key.SetColor(if above then Theme.Stone else one.Color)
			end
			view.Apply(shape.W, shape.H, shape.Touch, shape.Keys)
		end
		showOrders()
	end

	-- In a battle seen from above: whether the golem is chosen
	function view.SetGolem(on: boolean)
		chosenEdge.Enabled = on
	end

	-- What the key for ranks says
	function view.SetForm(text: string)
		(orders.Form.Key.Label :: TextLabel).Text = text
	end

	-- `health` nil: this player has no golem in the war. `have` nil: this side calls nobody. `waiting`: men inside the golem, instead
	-- of supplies
	function view.SetHave(supply: number?, rate: number, health: number?, down: boolean, waiting: number?)
		local have = waiting or supply
		suppliesText.Text = if have then tostring(have) else "-"
		suppliesRate.Text = if waiting then "men inside" elseif have then `+{rate} a minute` else ""
		golemBar.Set(health or 0, if down or (health or 1) < 0.35 then Theme.Berry else Theme.Leaf)
		-- Only what there is
		cart.Visible, men.Visible = have ~= nil and waiting == nil, waiting ~= nil
		suppliesText.Visible, suppliesRate.Visible = have ~= nil, have ~= nil
		local low = if have then 28 else 0
		golem.Position, golemBar.Root.Position = UDim2.fromOffset(8, 4 + low), UDim2.fromOffset(36, 9 + low)
		golem.Visible, golemBar.Root.Visible = health ~= nil, health ~= nil
		has = have ~= nil or health ~= nil
		supplies.Size = UDim2.fromOffset(supplies.Size.X.Offset, (if health then 32 else 4) + low)
		calls = have ~= nil
		showOrders()
	end

	function view.SetGoal(text: string, share: number?)
		goalText.Text = text
		goalBar.Root.Visible = share ~= nil
		if share then
			goalBar.Set(share)
		end
		fitGoal()
	end

	function view.SetClock(seconds: number?)
		clock.Visible = seconds ~= nil
		if seconds then
			local left = math.max(0, math.ceil(seconds))
			clock.Text = string.format("%d:%02d", math.floor(left / 60), left % 60)
			clock.TextColor3 = if left <= 30 then Theme.Berry else Theme.Ink
		end
		fitGoal()
	end

	function view.Say(text: string, tone: Tone)
		said += 1
		local mine = said
		messageText.Text = text
		messageText.TextColor3 = TONES[tone] or Theme.Text
		message.Visible = true
		task.delay(SAY_SECONDS, function()
			if said == mine then
				message.Visible = false
			end
		end)
	end
	return view
end

return WarScreen
