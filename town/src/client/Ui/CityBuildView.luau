--!strict
-- The picture of building mode: the little golem with its ten districts, goods, tools, and one panel that holds the
-- cards, the thing in hand, a stroke, a building or the map of the golem. CityController decides what it shows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityUiConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.CityUiConfig)

local CityBar = require(script.Parent.CityBar)
local CityCheck = require(script.Parent.CityCheck)
local CityFloorsView = require(script.Parent.CityFloorsView)
local CityLayout = require(script.Parent.CityLayout)
local CityPlanView = require(script.Parent.CityPlanView)
local CityWords = require(script.Parent.CityWords)
local Icons = require(script.Parent.Icons)
local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Pieces = require(script.Parent.Pieces)
local Skin = require(script.Parent.Skin)
local Theme = require(script.Parent.Theme)

export type Tool = "Place" | "Dig" | "Raise" | "Unmark" | "Fill" | "Floor" | "Road" | "Water" | "Wall" | "Clear"
export type Brush = number | "Box" -- so many cells across, or a rectangle drawn from corner to corner
-- "Look" is the city view with nothing open: no panel at all.
-- "Plan" is the card of a planned building, "Plans" the list of them, "Check" the line of problems (CityPlanView)
export type Mode = "Cards" | "Hold" | "Paint" | "Building" | "Map" | "Plan" | "Plans" | "Check" | "Look"

-- The people's request in short: a building's model or an icon, and two or three words
export type Asked = { Kind: string?, Icon: string, Text: string }

export type Card = {
	Kind: string,
	Name: string,
	Text: string,
	Flow: CityWords.Flow,
	Workers: string?, -- "3 Settlers"
	Cost: { CityWords.CostPart },
	Reason: string?, -- why it can't be built yet
	Locked: boolean, -- not enough people yet
	Elsewhere: boolean, -- it can only stand on another part of the golem
	Wanted: boolean, -- the people are asking for one
	Progress: number?, -- towards a wonder, 0..1
}

export type Hold = {
	Card: Card,
	Status: string,
	Good: boolean,
	CanTurn: boolean,
	CanPlace: boolean,
	Place: string, -- the words on the key: "Build here", "Plan it", or what has to come first
	Keys: boolean, -- show the keys' letters
	Plan: boolean?, -- a second key that lays it out without building
	Row: boolean?, -- a key for rows; with a mouse they are dragged
	Rowing: boolean?, -- the next drag draws a row
	Reach: string?, -- a service: "Reaches 8 homes, 5 of them new."
	Services: { CityCheck.Service }?, -- a house: what reaches the spot
}

export type Paint = {
	Tool: Tool,
	Title: string,
	Text: string,
	Now: string?, -- "12 pieces of road"
	Cost: { CityWords.CostPart },
	Problem: string?,
	Tip: string,
	Brush: Brush,
	Digging: string?, -- "34 squares left, about 40 s"
	Round: boolean?, -- the round brush of a cavern
}

type Plan = {
	Main: boolean,
	Row: "Below" | "Line" | "None",
	Bar: boolean,
	Size: number,
	Tight: boolean,
	Brief: boolean?, -- the next level in a few words
}

export type Inspect = {
	Title: string,
	Work: string,
	Share: number,
	Broken: boolean,
	Lacks: string?, -- in plain words; nil when all is well
	Text: string,
	Flow: CityWords.Flow,
	Workers: string?,
	Needs: { CityWords.Need }?,
	Repair: { CityWords.CostPart }?,
	Rise: { Can: boolean, Text: string, Cost: { CityWords.CostPart }, Roof: string? }?,
	Level: string?, -- "Level 1 of 3", for what can rise
	Next: string?, -- what the next level gives; nil at the top
	NextBrief: string?, -- the same in a few words, for when the card is full
	Repeats: boolean?, -- Lacks only says what the pictures of the needs show
	Remove: string, -- "Remove", or "Really?"
	CanRemove: boolean,
	CanMove: boolean?,
}

export type Place = {
	Id: string,
	Name: string,
	Open: boolean,
	People: number, -- to open it
	Alert: boolean, -- something there is broken or cut off
	Wanted: boolean,
	Floors: { CityFloorsView.Floor }?, -- of a cave, from above
}

export type Actions = CityPlanView.Actions & {
	NewFloor: (grid: string) -> (), -- the key of a floor that isn't there yet
	Done: () -> (),
	Goods: () -> (),
	Request: () -> (),
	Map: () -> (), -- the little golem was tapped
	Go: (grid: string) -> (),
	Tool: (tool: Tool) -> (),
	Undo: () -> (),
	Redo: () -> (),
	Whole: () -> (), -- see all of it, or go near again
	North: () -> (), -- the city view turns back to north
	Brush: (brush: Brush) -> (),
	StopDigging: () -> (),
	Group: (group: string) -> (),
	Pick: (kind: string) -> (),
	Turn: () -> (),
	Place: () -> (),
	Plan: () -> (), -- lay the thing in hand out without building it
	Row: () -> (), -- the next drag draws a row, or no longer
	Move: () -> (), -- the building whose card is open goes into the hand
	PutBack: () -> (),
	Repair: () -> (),
	Rise: () -> (),
	Remove: () -> (),
	CloseBuilding: () -> (),
	Preview: (kind: string, viewport: ViewportFrame) -> (), -- puts the building's model in
}

local STONE = Color3.fromRGB(176, 170, 158)
local PICTURE = 50

local CityBuildView = {}

-- How many lines words take at this size in a box this wide, by the widths Pieces counts with.
function CityBuildView.Lines(text: string, size: number, width: number): number
	local lines, at = 1, 0
	for word in string.gmatch(text, "%S+") do
		local wide = Pieces.Width(word .. " ", size)
		if at > 0 and at + wide > width then
			lines += 1
			at = 0
		end
		at += wide
	end
	return lines
end

function CityBuildView.new(root: Frame, actions: Actions)
	local view = {}
	local layout: CityLayout.Build? = nil
	local input = "Touch"
	local mode: Mode = "Cards"

	-- The bar: which part of the golem, goods, done --------------------------------------------------

	-- The golem himself, a light on the part that is shown, and its name under him
	local figure = Kit.Key({
		Name = "Figure",
		Token = "Slice",
		Icon = "Golem",
		IconSize = 36,
		Color = Theme.Honey,
		ZIndex = 3,
		Parent = root,
	}, actions.Map)
	local figureIcon = figure.Icon :: Frame
	local here = Kit.new("Frame", {
		Name = "Here",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.Persimmon,
		Size = UDim2.fromScale(0.3, 0.3),
		ZIndex = 8,
		Parent = figureIcon,
	})
	Kit.new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = here })
	Kit.new("UIStroke", {
		Color = Theme.OnColor,
		Thickness = 2,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = here,
	})
	local figureName = Kit.Label({
		Name = "Part",
		Heading = true,
		TextSize = 14,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.new(0.5, -60, 1, -9),
		Size = UDim2.fromOffset(120, 18),
		Visible = false,
		ZIndex = 9,
		Parent = figure.Root,
	})
	Kit.Outline(figureName, 2.5)
	local figureHint = Kit.Shortcut(figure.Root, "")
	local goods = Pieces.GoodsBar(root, actions.Goods)
	local done = Kit.Key({
		Name = "Done",
		Text = "Done",
		TextSize = 18,
		Color = Theme.Leaf,
		Parent = root,
	}, actions.Done)

	-- Where this is, and what the people ask for
	local header = Kit.Panel({
		Name = "Header",
		Piece = "Note",
		BackgroundColor3 = Theme.Paper,
		Active = true,
		ZIndex = 3,
		Parent = root,
	})
	local title = Kit.Label({
		Name = "Title",
		Heading = true,
		TextSize = 15,
		TextColor3 = Theme.Ink,
		Position = UDim2.fromOffset(12, 3),
		Size = UDim2.new(1, -90, 0, 16),
		Parent = header,
	})
	local words = Kit.Label({
		Name = "Words",
		TextSize = 12,
		TextWrapped = true,
		LineHeight = 0.9,
		TextColor3 = Theme.InkSoft,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(12, 20),
		Size = UDim2.new(1, -88, 0, 24),
		Parent = header,
	})
	local counted = Kit.Label({
		Name = "Counted",
		Heading = true,
		TextSize = 12,
		TextColor3 = Theme.Ink,
		TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.new(1, -200, 0, 3),
		Size = UDim2.fromOffset(56, 16),
		Parent = header,
	})
	local goal = Kit.Bar({
		Name = "Goal",
		Position = UDim2.new(1, -138, 0, 8),
		Size = UDim2.fromOffset(56, 7),
		BackgroundColor3 = Theme.InkSoft,
		Parent = header,
	}, Theme.Persimmon)
	-- The whole panel is the button; this only says so
	local showMe = Kit.new("Frame", {
		Name = "ShowMe",
		BackgroundColor3 = Theme.Persimmon,
		Position = UDim2.new(1, -73, 0.5, -15),
		Size = UDim2.fromOffset(66, 30),
		Parent = header,
	})
	Kit.Paint(showMe)
	Kit.Label({
		Name = "Text",
		Heading = true,
		Text = "Show me",
		TextSize = 13,
		TextColor3 = Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.new(1, 0, 1, -3),
		Parent = showMe,
	})
	-- In the city view the request is folded to a slim chip; a tap opens it, and a tap on the open one shows the way
	local folded = Kit.Box({ Name = "Folded", Size = UDim2.fromScale(1, 1), Visible = false, Parent = header })
	local foldedMark = Kit.new("Frame", {
		Name = "Mark",
		BackgroundColor3 = Theme.Persimmon,
		Position = UDim2.new(0, 7, 0.5, -15),
		Size = UDim2.fromOffset(30, 30),
		Parent = folded,
	})
	Kit.Corner(foldedMark, 15)
	local foldedIcon = Kit.Box({
		Name = "Icon",
		Position = UDim2.fromOffset(6, 6),
		Size = UDim2.fromOffset(18, 18),
		Parent = foldedMark,
	})
	local foldedModel: ViewportFrame? = nil
	local askedSign = ""
	local foldedText = Kit.Label({
		Name = "Text",
		TextSize = 12,
		TextColor3 = Theme.Ink,
		TextWrapped = true,
		TextTruncate = Enum.TextTruncate.AtEnd,
		LineHeight = 0.9,
		Position = UDim2.fromOffset(43, 4),
		Size = UDim2.new(1, -49, 1, -15),
		Parent = folded,
	})
	local foldedGoal = Kit.Bar({
		Name = "Goal",
		Position = UDim2.new(0, 43, 1, -10),
		Size = UDim2.new(1, -53, 0, 5),
		BackgroundColor3 = Theme.InkSoft,
		Parent = folded,
	}, Theme.Persimmon)
	local headerOpen = false
	local asked: Asked? = nil
	local fitHeader: () -> ()
	Pieces.Touch(header, "Request", function()
		if layout and layout.City and not headerOpen and words.Text ~= "" then
			headerOpen = true
			fitHeader()
		else
			if layout and layout.City then
				headerOpen = false
				fitHeader()
			end
			if asked or not (layout and layout.City) then
				actions.Request()
			end
		end
	end)

	-- Tools ----------------------------------------------------------------------------------------

	local toolsBox = Kit.Box({ Name = "Tools", ZIndex = 3, Parent = root })
	local toolKeys: { [string]: Kit.Key } = {}
	local toolHints: { [string]: TextLabel } = {}
	local shownTools = ""
	local function toolKey(id: string): Kit.Key
		local known = toolKeys[id]
		if known then
			return known
		end
		local info = CityWords.ToolInfo[id]
		local key = Kit.Key({
			Name = id,
			Icon = if id == "Place" then "Hammer" else info.Icon,
			IconSize = 21,
			Text = if id == "Place" then "Build" else info.Name,
			TextSize = 13,
			Stack = true,
			Radius = 12,
			Color = Theme.Stone,
			Parent = toolsBox,
		}, function()
			actions.Tool(id :: Tool)
		end)
		toolHints[id] = Kit.Shortcut(key.Root, "")
		toolKeys[id] = key
		return key
	end

	-- Round in the city view, with a small word under the picture
	local function shape(key: Kit.Key, round: boolean)
		for _, part in key.Root:GetChildren() do
			local corner = part:FindFirstChildOfClass("UICorner")
			if corner then
				corner.CornerRadius = UDim.new(0, Theme.Radius)
			end
		end
		if key.Label and key.Icon then
			local size = if round then 20 else 21
			key.Label.TextSize = if round then 11 else 13
			key.Icon.Size = UDim2.fromOffset(size, size)
			key.Icon.Position = UDim2.new(0.5, 0, 0.5, if round then -6 else -7.5)
			key.Label.Position = UDim2.new(0, 0, 0.5, if round then 4 else 6.5)
			key.Label.Size = UDim2.new(1, 0, 0, if round then 13 else 17)
		end
	end

	local toolList: { string } = {}
	local function arrangeTools()
		if layout == nil or #toolList == 0 then
			return
		end
		local area = layout.Tools
		local spots = if layout.City
			then CityLayout.ToolSpots(layout, #toolList)
			else CityLayout.Row({ X = 0, Y = 0, W = area.W, H = area.H }, #toolList, CityLayout.ToolGap)
		for id, key in toolKeys do
			local index = table.find(toolList, id)
			key.Root.Visible = index ~= nil
			if index then
				Layout.Place(key.Root, spots[index])
				shape(key, layout.City == true)
				toolHints[id].Text = if input == "Keys" then tostring(index) else ""
			end
		end
	end

	-- Undo, redo and the looking glass lie on the view itself: they are of use with everything in hand
	local corner: { Kit.Key } = {}
	for index, info in
		{
			{ Name = "Undo", Press = actions.Undo },
			{ Name = "Redo", Press = actions.Redo },
			{ Name = "Whole", Press = actions.Whole },
		}
	do
		corner[index] = Kit.Key({
			Name = info.Name,
			Icon = info.Name,
			Token = "Slice",
			IconSize = 28,
			Color = Theme.Stone,
			Parent = root,
		}, info.Press)
		corner[index].Root.ZIndex = 3
	end
	-- The compass of the city view: all of it turns, so that its red seal shows north. A tap turns the view back there
	local compass = Kit.Key({ Name = "North", Bare = true, Color = Theme.Slate, Parent = root }, actions.North)
	compass.Root.ZIndex = 3
	compass.Root.Visible = false
	local dial: GuiObject
	if Skin.Has("Piece", "Dial") then
		dial = Skin.Back(compass.Face, "Dial", 1)
		dial.Size = UDim2.new(1, 2, 1, 6)
	else
		dial = Kit.new("Frame", {
			Name = "Dial",
			BackgroundColor3 = Theme.Paper,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -4, 1, 0),
			Parent = compass.Face,
		})
		Kit.new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = dial })
		Kit.Label({
			Name = "North",
			Heading = true,
			Text = "N",
			TextSize = 16,
			TextColor3 = Theme.Berry,
			TextXAlignment = Enum.TextXAlignment.Center,
			Position = UDim2.fromScale(0, 0.05),
			Size = UDim2.new(1, 0, 0, 18),
			Parent = dial,
		})
	end
	-- `heading`: how far the view is turned from north, in degrees.
	function view.SetCompass(heading: number)
		dial.Rotation = -heading
	end

	-- Nothing to take back: the wood lies in the shade and the arrow is only a trace
	local function setBack(key: Kit.Key, can: boolean)
		key.SetColor(if can then Theme.Stone else Theme.Stone:Lerp(Theme.Shade, 0.45))
		key.SetEnabled(can)
		if key.Base then
			key.Base.ImageColor3 = if can then Color3.new(1, 1, 1) else Color3.fromRGB(196, 186, 174)
		end
		local arrow = key.Icon and key.Icon:FindFirstChildOfClass("ImageLabel") :: ImageLabel?
		if arrow then
			arrow.ImageTransparency = if can then 0 else 0.45
		end
	end

	-- How much is left to dig, whatever else is in hand
	local diggingLine = Kit.Panel({ Name = "Digging", Radius = 13, Visible = false, ZIndex = 2, Parent = root })
	local badge = Kit.Box({
		Name = "Badge",
		BackgroundTransparency = 0,
		BackgroundColor3 = Theme.Persimmon,
		Position = UDim2.fromOffset(5, 3),
		Size = UDim2.fromOffset(22, 22),
		Parent = diggingLine,
	})
	Kit.Corner(badge, 7)
	Kit.Icon("Dig", { Position = UDim2.fromOffset(3, 3), Size = UDim2.fromOffset(16, 16), Parent = badge })
	local diggingText = Kit.Label({
		Name = "Text",
		TextSize = 13,
		Position = UDim2.fromOffset(31, 0),
		Size = UDim2.new(1, -36, 1, 0),
		Parent = diggingLine,
	})
	function view.SetDigging(text: string?)
		diggingLine.Visible = text ~= nil
		diggingText.Text = text or ""
		local current = layout
		if text and current then
			local where = table.clone(current.Digging)
			local width = math.min(where.W, Pieces.Width(text, 13) + 44)
			where.X += (where.W - width) / 2
			where.W = width
			-- A long one, about rock that nobody can get to, takes as many lines as it needs: a new one after its
			-- first sentence
			local long = Pieces.Width(text, 11) + 40 > width
			local shown = if long then (string.gsub(text, "%. ", ".\n", 1)) else text
			diggingText.TextSize = if long then 12 elseif Pieces.Width(text, 13) + 40 > width then 11 else 13
			diggingText.TextWrapped = long
			diggingText.Text = shown
			diggingText.LineHeight = if long then 0.95 else 1
			if long then
				local lines = 0
				for _, part in string.split(shown, "\n") do
					lines += math.max(1, math.ceil(Pieces.Width(part, 12) / (width - 44)))
				end
				where.H = math.max(where.H, lines * 12 + 14)
			end
			Layout.Place(diggingLine, where)
		end
	end

	function view.SetTools(tools: { string }, current: string, canUndo: boolean, canRedo: boolean)
		local list = { "Place" }
		table.move(tools, 1, #tools, 2, list)
		local sign = table.concat(list, " ")
		if sign ~= shownTools then
			shownTools, toolList = sign, list
			for _, id in list do
				toolKey(id)
			end
			arrangeTools()
		end
		for id, key in toolKeys do
			key.SetColor(if id == current then Theme.Persimmon else Theme.Stone)
			-- With nothing open Build only stands out; the ring is for what is in use
			key.SetFocus(id == current and mode ~= "Look")
		end
		setBack(corner[1], canUndo)
		setBack(corner[2], canRedo)
	end

	-- The panel ------------------------------------------------------------------------------------

	local panel = Kit.Panel({ Name = "Panel", Active = true, Radius = 16, ZIndex = 3, Parent = root })
	local pages: { [string]: Frame } = {}
	-- Tiles, Bar and Brush (Ui/CityBar) stand for Cards, Hold and Paint in the city view, under the same names: only one
	-- of each pair is ever seen
	local CITY_PAGES: { [string]: string } = { Cards = "Tiles", Hold = "Bar", Paint = "Brush" }
	local PAGE_NAMES: { [string]: string } = { Tiles = "Cards", Bar = "Hold", Brush = "Paint" }
	for _, name in { "Cards", "Hold", "Paint", "Building", "Map", "Plan", "Plans", "Check", "Tiles", "Bar", "Brush" } do
		pages[name] = Kit.Box({
			Name = PAGE_NAMES[name] or name,
			Size = UDim2.fromScale(1, 1),
			Visible = name == "Cards",
			Parent = panel,
		})
	end
	local cardLeft = false -- the card of a building lies on the left, because the building is on the right
	local planning = CityPlanView.new(root, pages, actions)
	view.SetCorner, view.SetPlan, view.SetPlans, view.SetCheck =
		planning.SetCorner, planning.SetPlan, planning.SetPlans, planning.SetCheck

	-- A tall panel is only as tall as what it holds; the cards take all there is.
	local function fitPanel()
		local rooms = if layout then layout.Rooms else nil
		panel.Visible = mode ~= "Look"
		if layout and rooms then
			-- The city view: each mode has a room of its own along the edge, and the pages lay themselves out in it
			local where = rooms[mode] or rooms.Cards
			if cardLeft and mode == "Building" then
				where = rooms.BuildingLeft
			elseif cardLeft and mode == "Plan" then
				where = rooms.PlanLeft
			end
			layout.Panel = where
			-- Tiles lie on the land by themselves, and between them the land can be touched
			Kit.ShowBody(panel, mode ~= "Cards")
			panel.Active = mode ~= "Cards"
			-- A thing in hand and the check need no brushes; a card or the map may lie where they are
			toolsBox.Visible = mode == "Look"
				or not (mode == "Hold" or mode == "Check" or CityLayout.Overlap(where, layout.Tools))
			Layout.Place(panel, where)
		elseif layout then
			Kit.ShowBody(panel, true)
			panel.Active = true
			local where = table.clone(layout.Panel)
			if mode == "Map" then
				where = CityLayout.Map(layout)
			elseif mode ~= "Cards" then
				where.H = math.min(where.H, 240)
			end
			toolsBox.Visible = not CityLayout.Overlap(where, layout.Tools)
			Layout.Place(panel, where)
		end
	end

	local floorKeys = CityFloorsView.new(root, pages.Map, actions)

	-- What is unfolded over the view hides the key of the plans, and those of the floors
	local function coverPlans()
		local over = nil
		if layout and layout.City then
			over = if mode == "Map"
				then layout.Panel
				elseif headerOpen then layout.HeaderOpen
				elseif mode == "Paint" and layout.Low then layout.Plans
				else nil
		end
		planning.SetCovered(over)
		floorKeys.SetCovered(
			if layout and layout.City
				then (if headerOpen then layout.HeaderOpen elseif mode ~= "Look" then layout.Panel else nil)
				else nil
		)
	end

	local function showPage()
		local shown = if layout and layout.City then CITY_PAGES[mode] or mode else mode
		for name, page in pages do
			page.Visible = name == shown
		end
	end

	function view.SetMode(new: Mode)
		if new ~= mode then
			mode = new
			if headerOpen and new ~= "Look" then
				headerOpen = false
				fitHeader()
			end
			fitPanel()
			showPage()
			coverPlans()
		end
	end

	-- The card of a building goes to the left when the building itself is on the right of the picture.
	function view.SetSide(left: boolean)
		if left ~= cardLeft then
			cardLeft = left
			fitPanel()
		end
	end

	function view.Mode(): Mode
		return mode
	end

	-- A round window with the building's model in it
	local function picture(parent: Instance, kind: string, size: number, dim: boolean): ViewportFrame
		local wonder = kind == "Keep"
		local viewport: ViewportFrame = Kit.new("ViewportFrame", {
			Name = "Preview",
			BackgroundColor3 = if wonder then Theme.Honey else Theme.Picture,
			Position = UDim2.fromOffset(6, 6),
			Size = UDim2.fromOffset(size, size),
			Ambient = Color3.fromRGB(170, 165, 160),
			LightColor = Color3.fromRGB(255, 246, 226),
			LightDirection = Vector3.new(-1, -2, -1),
			ImageTransparency = if dim then 0.5 else 0,
			Parent = parent,
		})
		Kit.Corner(viewport)
		actions.Preview(kind, viewport)
		return viewport
	end

	local cityBar = CityBar.new(pages, actions, picture)

	-- What it makes, or what it is, and who works there; to the right of a picture
	local function facts(parent: Instance, info: Card, x: number, y: number, w: number, minute: boolean): number
		local items = Pieces.FlowItems(info.Flow)
		if not minute and #items > 1 then
			table.remove(items) -- "a minute" is only said where there is room
		end
		if #items > 0 then
			y += Pieces.Row(parent, items, x, y, w, 12)
		end
		if info.Workers then
			y += Pieces.Row(
				parent,
				{ { Icon = "Person" }, { Text = info.Workers, Color = Theme.TextSoft } },
				x,
				y,
				w,
				12
			)
		end
		return y
	end

	-- Cards
	local tabsBox = Kit.Box({ Name = "Tabs", Parent = pages.Cards })
	local tabs: { [string]: Kit.Key } = {}
	for _, info in CityWords.Groups do
		tabs[info.Id] = Kit.Key({
			Name = info.Id,
			Icon = info.Icon,
			IconSize = 22,
			Text = info.Name,
			TextSize = 12,
			Stack = true,
			Radius = 10,
			Color = Theme.Stone,
			Parent = tabsBox,
		}, function()
			actions.Group(info.Id)
		end)
	end
	local tabDots: { [string]: Frame } = {}
	for id, key in tabs do
		local dot = Kit.new("Frame", {
			Name = "Wanted",
			BackgroundColor3 = Theme.Persimmon,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -5, 0, 5),
			Size = UDim2.fromOffset(12, 12),
			ZIndex = 6,
			Visible = false,
			Parent = key.Root,
		})
		Kit.Corner(dot, 6)
		tabDots[id] = dot
	end
	local list = Pieces.List(pages.Cards, "List")
	local cardRoots: { [string]: { Root: TextButton, Edge: UIStroke } } = {}
	local order: { string } = {}
	local signature = ""
	local focused: string? = nil

	-- A wide card: the model large at the left, and beside it only what helps to choose
	local function fillWide(face: Frame, info: Card, where: Layout.Rect, soft: boolean)
		local side = where.H - 14
		picture(face, info.Kind, side, soft)
		local x = side + 18
		local w = where.W - x - 10
		local function say(name: string, words: string, y: number, h: number, more: { [string]: any })
			local props: { [string]: any } = {
				Name = name,
				Text = words,
				TextSize = 14,
				TextWrapped = true,
				LineHeight = 0.9,
				TextColor3 = Theme.TextSoft,
				TextYAlignment = Enum.TextYAlignment.Top,
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(w, h),
				Parent = face,
			}
			for key, value in more do
				props[key] = value
			end
			Kit.Label(props)
		end
		local long = Pieces.Width(info.Name, 18) > w
		say("Title", info.Name, 6, 22, {
			Heading = true,
			TextSize = if long then 15 else 18,
			TextColor3 = if soft then Theme.TextSoft else Theme.Text,
		})
		local y = 30
		local items = Pieces.FlowItems(info.Flow)
		if #items > 1 then
			table.remove(items) -- "a minute"
		end
		if info.Workers then
			table.insert(items, { Text = " " })
			table.insert(items, { Icon = "Person" })
			table.insert(items, { Text = info.Workers, Color = Theme.TextSoft })
		end
		if #items > 0 then
			y += Pieces.Row(face, items, x, y, w, 14)
		end
		if info.Progress then
			local bar = Kit.Bar({
				Name = "Progress",
				Position = UDim2.fromOffset(x, y + 5),
				Size = UDim2.fromOffset(w, 8),
				Parent = face,
			}, Theme.Honey)
			bar.Set(info.Progress)
			y += 18
		else
			y += Pieces.Row(face, Pieces.CostItems(info.Cost, true), x, y, w, 14)
		end
		local left = where.H - y - 6
		if left < 14 then
			return
		elseif info.Reason then
			say("Reason", info.Reason, y + 1, left, { TextColor3 = if soft then Theme.TextSoft else Pieces.Bad })
		elseif info.Wanted then
			say("Wanted", "Your people ask for this!", y + 1, left, { TextColor3 = Theme.Accent })
		else
			say("Text", info.Text, y + 1, left, {})
		end
	end

	local function makeCard(info: Card, where: Layout.Rect)
		local soft = info.Locked or info.Elsewhere
		local root_: TextButton = Kit.new("TextButton", {
			Name = info.Kind,
			Text = "",
			AutoButtonColor = false,
			Selectable = false, -- CityController moves the focus itself
			BackgroundTransparency = 1,
			Parent = list,
		})
		Layout.Place(root_, where)
		local face = Kit.new("Frame", {
			Name = "Panel",
			BackgroundColor3 = if soft then Theme.Well else Theme.Card,
			Size = UDim2.fromScale(1, 1),
			Parent = root_,
		})
		local edge = Kit.Slip(face, soft, if info.Wanted then Theme.Persimmon else Theme.Edge)
		root_.Activated:Connect(function()
			actions.Pick(info.Kind)
		end)
		cardRoots[info.Kind] = { Root = root_, Edge = edge }
		if layout and layout.Down then
			fillWide(face, info, where, soft)
			return
		end
		local flat = where.H < 96 -- the smallest phones
		local side = if flat then 38 else PICTURE
		picture(face, info.Kind, side, soft)
		local x, w = side + 12, where.W - side - 17
		local long = Pieces.Width(info.Name, 14) > w
		Kit.Label({
			Name = "Title",
			Heading = true,
			Text = info.Name,
			TextSize = if long then 13 else 15,
			TextWrapped = true,
			LineHeight = 0.9,
			TextColor3 = if soft then Theme.TextSoft else Theme.Text,
			TextYAlignment = Enum.TextYAlignment.Top,
			Position = UDim2.fromOffset(x, 6),
			Size = UDim2.fromOffset(w, if long then 26 else 17),
			Parent = face,
		})
		local y = if long then 32 else 24
		if flat and #info.Flow.From > 0 then
			Pieces.Row(face, Pieces.FlowItems({ From = info.Flow.From, To = info.Flow.To }), x, y - 2, w + 60, 11)
			y += 18
		elseif #info.Flow.From > 0 or info.Flow.To or info.Workers then
			y = facts(face, info, x, y, w, false)
		else
			Kit.Label({
				Name = "Text",
				Text = info.Text,
				TextSize = 12,
				TextWrapped = true,
				LineHeight = 0.9,
				TextColor3 = Theme.TextSoft,
				TextYAlignment = Enum.TextYAlignment.Top,
				Position = UDim2.fromOffset(x, y),
				Size = UDim2.fromOffset(w, if flat then 24 else 36),
				Parent = face,
			})
			y += 36
		end
		local told = #info.Flow.From == 0 and info.Flow.To == nil and info.Workers == nil
		y = if flat then side + 8 else math.max(y, PICTURE + 10) + 2
		if info.Progress then
			local bar = Kit.Bar({
				Name = "Progress",
				Position = UDim2.fromOffset(9, y + 5),
				Size = UDim2.fromOffset(where.W - 18, 8),
				Parent = face,
			}, Theme.Honey)
			bar.Set(info.Progress)
			y += 18
		else
			y += Pieces.Row(face, Pieces.CostItems(info.Cost, true), 8, y, where.W - 12, 13)
		end
		if info.Reason and where.H - y >= 12 then
			Kit.Label({
				Name = "Reason",
				Text = info.Reason,
				TextSize = 12,
				TextWrapped = true,
				LineHeight = 0.9,
				TextColor3 = if soft then Theme.TextSoft else Pieces.Bad,
				TextYAlignment = Enum.TextYAlignment.Top,
				Position = UDim2.fromOffset(9, y + 1),
				Size = UDim2.fromOffset(where.W - 16, math.max(12, where.H - y - 4)),
				Parent = face,
			})
			y += math.ceil(Pieces.Width(info.Reason, 12) / (where.W - 20)) * 13 + 4
		elseif info.Wanted and where.H - y >= 14 then
			Kit.Label({
				Name = "Wanted",
				Text = "Your people ask for this!",
				TextSize = 12,
				TextColor3 = Theme.Accent,
				Position = UDim2.fromOffset(9, y),
				Size = UDim2.fromOffset(where.W - 16, 16),
				Parent = face,
			})
			y += 20
		end
		if not told and where.H - y >= 34 then
			Kit.Label({
				Name = "Text",
				Text = info.Text,
				TextSize = 12,
				TextWrapped = true,
				LineHeight = 0.9,
				TextColor3 = Theme.TextSoft,
				TextYAlignment = Enum.TextYAlignment.Top,
				Position = UDim2.fromOffset(9, y + 2),
				Size = UDim2.fromOffset(where.W - 16, where.H - y - 6),
				Parent = face,
			})
		end
	end

	local function signOf(info: Card): string
		local parts =
			{ info.Kind, info.Reason or "", tostring(info.Wanted), tostring(info.Locked), tostring(info.Elsewhere) }
		for _, part in info.Cost do
			table.insert(parts, if part.Short then `{part.Good}{math.floor(part.Have)}` else part.Good)
		end
		return table.concat(parts, ",")
	end

	-- `group` is the one shown; `open` the groups that have anything in them yet.
	function view.SetCards(cards: { Card }, group: string, open: { [string]: boolean }, wanted: string?)
		local current = layout
		if current == nil then
			return
		elseif current.City then
			cityBar.SetCards(current, cards, group, open, wanted)
			return
		end
		local parts = { group, `{current.Card.W}x{current.Card.H}` }
		for _, info in cards do
			table.insert(parts, signOf(info))
		end
		for _, info in CityWords.Groups do
			table.insert(parts, tostring(open[info.Id]))
		end
		table.insert(parts, wanted or "")
		local sign = table.concat(parts, "|")
		if sign == signature then
			return
		end
		local sameGroup = string.match(signature, "^%w+") == group
		signature = sign
		local shown = 0
		for _, info in CityWords.Groups do
			shown += if open[info.Id] then 1 else 0
		end
		local spots = CityLayout.Row(
			{ X = 0, Y = 0, W = current.Tabs.W, H = current.Tabs.H },
			math.max(shown, 4),
			CityLayout.TabGap
		)
		local index = 0
		for _, info in CityWords.Groups do
			local key = tabs[info.Id]
			key.Root.Visible = open[info.Id] == true
			if open[info.Id] then
				index += 1
				Layout.Place(key.Root, spots[index])
				key.SetColor(if info.Id == group then Theme.Persimmon else Theme.Stone)
				tabDots[info.Id].Visible = info.Id == wanted and wanted ~= group
			end
		end
		list:ClearAllChildren()
		table.clear(cardRoots)
		order = {}
		local gap, size = CityLayout.CardGap, current.Card
		local height = size.H - (if current.Down then 0 else 6)
		for place, info in cards do
			local column, line = place - 1, 0
			if current.Down then
				column, line = (place - 1) % current.Columns, (place - 1) // current.Columns
			end
			makeCard(info, {
				X = 2 + column * (size.W + gap),
				Y = 2 + line * (height + gap),
				W = size.W,
				H = height,
			})
			table.insert(order, info.Kind)
		end
		if current.Down then
			list.ScrollingDirection = Enum.ScrollingDirection.Y
			list.CanvasSize = UDim2.fromOffset(0, math.ceil(#cards / current.Columns) * (height + gap) + 4)
		else
			list.ScrollingDirection = Enum.ScrollingDirection.X
			list.CanvasSize = UDim2.fromOffset(#cards * (size.W + gap) + 4, 0)
		end
		if not sameGroup then
			list.CanvasPosition = Vector2.zero
		end
		view.FocusCard(focused)
	end

	function view.Order(): { string }
		return if layout and layout.City then cityBar.Order() else order
	end

	function view.FocusCard(kind: string?)
		if layout and layout.City then
			focused = kind
			cityBar.FocusCard(kind)
			return
		end
		if focused and cardRoots[focused] then
			cardRoots[focused].Edge.Color = Theme.Edge
			cardRoots[focused].Edge.Thickness = 2
		end
		focused = kind
		local card = if kind then cardRoots[kind] else nil
		if card == nil then
			return
		end
		card.Edge.Color = Theme.Sky
		card.Edge.Thickness = 4
		local at, size, seen = card.Root.Position, card.Root.Size, list.CanvasPosition
		local x = math.clamp(seen.X, at.X.Offset + size.X.Offset - list.Size.X.Offset, math.max(0, at.X.Offset - 4))
		local y = math.clamp(seen.Y, at.Y.Offset + size.Y.Offset - list.Size.Y.Offset, math.max(0, at.Y.Offset - 4))
		list.CanvasPosition = Vector2.new(math.max(0, x), math.max(0, y))
	end

	function view.NudgeCards()
		if not (layout and layout.City) then
			Kit.Bump(panel, 0.04) -- in the city view a tap on the land is a tap on the land
		end
	end

	-- The thing in hand
	local holdBox = Kit.Box({ Name = "About", Size = UDim2.new(1, 0, 1, -56), Parent = pages.Hold })
	local holdKind = ""
	local status = Kit.Label({
		Name = "Status",
		TextSize = 14,
		TextWrapped = true,
		LineHeight = 0.95,
		Position = UDim2.new(0, 12, 1, -96),
		Size = UDim2.new(1, -24, 0, 38),
		Parent = pages.Hold,
	})
	-- What the place is worth: the homes a service reaches from there, or the services that reach a house
	local reach = Kit.Box({
		Name = "Reach",
		Position = UDim2.new(0, 12, 1, -76),
		Size = UDim2.new(1, -24, 0, 18),
		Visible = false,
		Parent = pages.Hold,
	})
	local reachSign = ""
	local turn = Kit.Key({
		Name = "Turn",
		Icon = "Turn",
		IconSize = 22,
		Text = "Turn",
		TextSize = 15,
		Color = Theme.Stone,
		Parent = pages.Hold,
	}, actions.Turn)
	local row = Kit.Key({
		Name = "Row",
		Text = "Row",
		TextSize = 15,
		Color = Theme.Stone,
		Parent = pages.Hold,
	}, actions.Row)
	local place = Kit.Key({
		Name = "Place",
		Icon = "Check",
		IconSize = 20,
		Text = "Build here",
		TextSize = 16,
		Color = Theme.Leaf,
		Parent = pages.Hold,
	}, actions.Place)
	local planKey = Kit.Key({
		Name = "Plan",
		Text = "Plan",
		TextSize = 15,
		Color = Theme.Stone,
		Parent = pages.Hold,
	}, actions.Plan)
	local back = Kit.Key({
		Name = "PutBack",
		Text = "Back",
		TextSize = 15,
		Color = Theme.Stone,
		Parent = pages.Hold,
	}, actions.PutBack)

	local function showReach(info: Hold, room: number, lines: number)
		local services = info.Services or {}
		local sign = `{info.Reach} {room} {lines}`
		for _, service in services do
			sign ..= ` {service.Id}{service.On}`
		end
		if sign == reachSign then
			return
		end
		reachSign = sign
		reach:ClearAllChildren()
		if info.Reach then
			Kit.Label({
				Name = "Text",
				Text = info.Reach,
				TextSize = 13,
				TextColor3 = Theme.Rune,
				Size = UDim2.fromScale(1, 1),
				Parent = reach,
			})
			return
		end
		-- Names for all of them where there is room; else for those that reach it; else pictures only
		local function wide(names: number): number
			local sum = 0
			for _, service in services do
				local named = names == 2 or (names == 1 and service.On)
				sum += 20 + (if named then Pieces.Width(service.Name, 12) + 5 else 2)
			end
			return sum
		end
		local names = if lines > 1 or wide(2) <= room then 2 elseif wide(1) <= room then 1 else 0
		local x, y = 0, 0
		for _, service in services do
			local named = names == 2 or (names == 1 and service.On)
			local needs = 20 + (if named then Pieces.Width(service.Name, 12) + 5 else 2)
			if x > 0 and x + needs > room + 5 and y == 0 and lines > 1 then
				x, y = 0, 18
			end
			local holder = Kit.Box({
				Name = service.Id,
				Position = UDim2.fromOffset(x, y + 1),
				Size = UDim2.fromOffset(16, 16),
				Parent = reach,
			})
			Icons.Draw(holder, service.Icon, if service.On then nil else Theme.Edge)
			x += 20
			if named then
				local width = Pieces.Width(service.Name, 12)
				Kit.Label({
					Name = service.Id .. "Name",
					Text = service.Name,
					TextSize = 12,
					TextColor3 = if service.On then Theme.Text else Theme.Stone,
					Position = UDim2.fromOffset(x, y),
					Size = UDim2.fromOffset(width, 18),
					Parent = reach,
				})
				x += width + 5
			else
				x += 2
			end
		end
	end

	function view.SetHold(info: Hold)
		local current = layout
		if current == nil then
			return
		elseif current.City then
			cityBar.SetHold(current.Panel, info)
			return
		end
		local w, h = current.Panel.W, math.min(240, current.Panel.H)
		local low = h < 172 -- the smallest phones: the picture, the name and the price, and what changes
		local sign = `{info.Card.Kind} {info.Card.Name} {w} {low}`
		for _, part in info.Card.Cost do
			sign ..= if part.Short
				then ` {part.Good}{math.floor(part.Have)}/{math.ceil(part.Amount)}`
				else ` {part.Good}{math.ceil(part.Amount)}`
		end
		if sign ~= holdKind then
			holdKind = sign
			holdBox:ClearAllChildren()
			local side = if low then 38 else 56
			picture(holdBox, info.Card.Kind, side, false)
			Kit.Label({
				Name = "Title",
				Heading = true,
				Text = info.Card.Name,
				TextSize = if low then 16 else 18,
				Position = UDim2.fromOffset(side + 14, if low then 3 else 5),
				Size = UDim2.new(1, -side - 20, 0, 20),
				Parent = holdBox,
			})
			if low and #info.Card.Cost > 0 then
				Pieces.Row(
					holdBox,
					Pieces.CostLine(info.Card.Cost, w - side - 22, 13),
					side + 14,
					23,
					w - side - 22,
					13
				)
			elseif low then
				Kit.Label({
					Name = "Text",
					Text = info.Card.Text,
					TextSize = 12,
					TextColor3 = Theme.TextSoft,
					Position = UDim2.fromOffset(side + 14, 23),
					Size = UDim2.new(1, -side - 20, 0, 16),
					Parent = holdBox,
				})
			else
				local y = facts(holdBox, info.Card, 70, 26, w - 78, true)
				if y < 40 then
					Kit.Label({
						Name = "Text",
						Text = info.Card.Text,
						TextSize = 13,
						TextWrapped = true,
						LineHeight = 0.95,
						TextColor3 = Theme.TextSoft,
						TextYAlignment = Enum.TextYAlignment.Top,
						Position = UDim2.fromOffset(70, y),
						Size = UDim2.new(1, -78, 0, 34),
						Parent = holdBox,
					})
				end
				Pieces.Row(holdBox, Pieces.CostLine(info.Card.Cost, w - 20, 14), 10, math.max(66, y + 1), w - 20, 14)
			end
		end
		-- Where it goes, and under that what the place is worth
		local worth = info.Reach ~= nil or (info.Services ~= nil and #info.Services > 0)
		local one = worth and h < 200 -- room for one line each
		local two = info.Services ~= nil and #info.Services > 3 and h >= 230 and not low -- all the names, on two lines
		status.Text = info.Status
		status.TextColor3 = if info.Good then Pieces.Good else Pieces.Bad
		status.TextSize = if low or one then 13 else 14
		status.TextWrapped = not (one or two)
		if low then
			status.Position = UDim2.new(0, 12, 1, if worth then -92 else -90)
			status.Size = UDim2.new(1, -24, 0, if worth then 18 else 34)
			reach.Position = UDim2.new(0, 12, 1, -74)
		elseif one then
			status.Position = UDim2.new(0, 12, 1, -96)
			status.Size = UDim2.new(1, -24, 0, 18)
			reach.Position = UDim2.new(0, 12, 1, -77)
		elseif two then
			status.Position = UDim2.new(0, 12, 1, -116)
			status.Size = UDim2.new(1, -24, 0, 18)
			reach.Position = UDim2.new(0, 12, 1, -96)
		else
			status.Position = UDim2.new(0, 12, 1, if worth then -117 else -96)
			status.Size = UDim2.new(1, -24, 0, 38)
			reach.Position = UDim2.new(0, 12, 1, -77)
		end
		reach.Size = UDim2.new(1, -24, 0, if two then 36 else 18)
		reach.Visible = worth
		if worth then
			showReach(info, w - 24, if two then 2 else 1)
		end

		-- The keys: where there are many of them on a narrow panel, the small ones keep to themselves
		type Slot = { Key: Kit.Key, Share: number, Fixed: number }
		local keys: { Slot } = {}
		turn.Root.Visible = info.CanTurn
		row.Root.Visible = info.Row == true
		planKey.Root.Visible = info.Plan == true
		if info.CanTurn then
			table.insert(keys, { Key = turn, Share = 0.32, Fixed = 46 })
		end
		if info.Row then
			table.insert(keys, { Key = row, Share = 0.2, Fixed = 46 })
		end
		table.insert(keys, { Key = place, Share = if info.CanTurn then 0.43 else 0.7, Fixed = 0 })
		if info.Plan then
			table.insert(keys, { Key = planKey, Share = if info.Keys then 0.3 else 0.22, Fixed = 54 })
		end
		table.insert(keys, { Key = back, Share = if info.CanTurn then 0.25 else 0.3, Fixed = 50 })
		local tight = #keys >= 4 and w < 430
		if turn.Label then
			turn.SetText(if info.Keys then "Turn (R)" else "Turn")
			turn.Label.Visible = not tight
		end
		if turn.Icon then
			turn.Icon.Position = if tight then UDim2.fromScale(0.5, 0.5) else UDim2.new(0, 23, 0.5, 0)
		end
		planKey.SetText(if info.Keys then "Plan (L)" else "Plan")
		row.SetColor(if info.Rowing then Theme.Persimmon else Theme.Stone)
		row.SetFocus(info.Rowing == true)
		place.SetText(info.Place)
		if place.Icon then
			place.Icon.Visible = not tight
		end
		if place.Label then
			place.Label.TextSize = if #info.Place > 11 then 14 else 16
			place.Label.Position = UDim2.fromOffset(if tight then 4 else 36, 0)
			place.Label.Size = UDim2.new(1, if tight then -8 else -40, 1, 0)
		end
		place.SetEnabled(info.CanPlace)
		local room = w - 16 - (#keys - 1) * 6
		local sum, fixed = 0, 0
		for _, slot in keys do
			sum += slot.Share
			fixed += slot.Fixed
		end
		local x = 8
		for _, slot in keys do
			local width = if not tight
				then room * slot.Share / sum
				elseif slot.Fixed > 0 then slot.Fixed
				else room - fixed
			slot.Key.Root.Position = UDim2.new(0, math.round(x), 1, -54)
			slot.Key.Root.Size = UDim2.fromOffset(math.round(width), 48)
			x += width + 6
		end
	end

	-- A stroke
	local paintIcon = Kit.new("Frame", {
		Name = "Icon",
		BackgroundColor3 = Theme.Persimmon,
		Position = UDim2.fromOffset(10, 10),
		Size = UDim2.fromOffset(44, 44),
		Parent = pages.Paint,
	})
	Kit.Corner(paintIcon)
	local paintPicture = Kit.Box({
		Name = "Picture",
		Position = UDim2.fromOffset(9, 9),
		Size = UDim2.fromOffset(26, 26),
		Parent = paintIcon,
	})
	local paintTitle = Kit.Label({
		Name = "Title",
		Heading = true,
		TextSize = 18,
		Position = UDim2.fromOffset(64, 8),
		Size = UDim2.new(1, -74, 0, 20),
		Parent = pages.Paint,
	})
	local paintText = Kit.Label({
		Name = "Text",
		TextSize = 13,
		TextWrapped = true,
		LineHeight = 0.95,
		TextColor3 = Theme.TextSoft,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(64, 28),
		Size = UDim2.new(1, -74, 0, 32),
		Parent = pages.Paint,
	})
	local paintNow = Kit.new("Frame", {
		Name = "Now",
		BackgroundColor3 = Theme.Well,
		Parent = pages.Paint,
	})
	Kit.Corner(paintNow)
	local stop = Kit.Key({
		Name = "Stop",
		Text = "Stop digging",
		TextSize = 14,
		Color = Theme.Berry,
		Parent = pages.Paint,
	}, actions.StopDigging)
	stop.Root.Visible = false
	local brushes: { { Brush: Brush, Key: Kit.Key } } = {}
	local function brushKey(brush: Brush)
		local wide = brush == "Box"
		local key = Kit.Key({
			Name = `Brush{brush}`,
			Icon = if wide then "Box" else nil,
			IconSize = 22,
			Text = if wide then "Box" else nil,
			TextSize = 15,
			Radius = 11,
			Color = Theme.Stone,
			Parent = pages.Paint,
		}, function()
			actions.Brush(brush)
		end)
		if not wide then
			-- So many little squares, as large as the brush
			local across = brush :: number
			for index = 0, across * across - 1 do
				local square = Kit.new("Frame", {
					Name = "Square",
					BackgroundColor3 = Theme.OnColor,
					Position = UDim2.new(
						0.5,
						math.floor((index % across - across / 2) * 9),
						0.5,
						math.floor((index // across - across / 2) * 9)
					),
					Size = UDim2.fromOffset(8, 8),
					Parent = key.Face,
				})
				Kit.Corner(square, 2)
			end
		end
		table.insert(brushes, { Brush = brush, Key = key })
	end
	for _, size in CityUiConfig.Brushes do
		brushKey(size)
	end
	brushKey("Box")
	local paintTip = Kit.Label({
		Name = "Tip",
		TextSize = 12.5,
		TextWrapped = true,
		TextColor3 = Theme.TextSoft,
		TextYAlignment = Enum.TextYAlignment.Top,
		Position = UDim2.fromOffset(14, 118),
		Size = UDim2.new(1, -28, 1, -174),
		Parent = pages.Paint,
	})
	local paintSign = ""

	function view.SetPaint(info: Paint)
		if layout and layout.City then
			cityBar.SetPaint(layout.Panel, info)
			return
		end
		Icons.Draw(paintPicture, CityWords.ToolInfo[info.Tool].Icon)
		paintTitle.Text = info.Title
		paintText.Text = info.Text
		paintTip.Text = info.Tip
		for _, entry in brushes do
			entry.Key.SetColor(if entry.Brush == info.Brush then Theme.Persimmon else Theme.Stone)
			entry.Key.SetFocus(entry.Brush == info.Brush)
		end
		local waits = info.Digging ~= nil and info.Now == nil and info.Problem == nil
		stop.Root.Visible = info.Digging ~= nil
		local sign = `{info.Now} {info.Problem} {info.Digging} {info.Tool}`
		for _, part in info.Cost do
			sign ..= `{part.Good}{math.ceil(part.Amount)}/{math.floor(part.Have)}`
		end
		local current = layout
		if sign == paintSign or current == nil then
			return
		end
		paintSign = sign
		-- Low panels keep only what changes; the brushes stand in a row at the bottom
		local high = math.min(240, current.Panel.H)
		local low = high < 172
		paintText.Visible = not low
		paintTip.Visible = high >= 210
		paintIcon.Visible = not low
		paintTitle.Position = UDim2.fromOffset(if low then 12 else 64, if low then 5 else 8)
		local top = if low then 28 else 64
		local stopW = if info.Digging then 112 else 0
		paintNow.Position = UDim2.fromOffset(10, top)
		paintNow.Size = UDim2.new(1, -20 - (if stopW > 0 then stopW + 6 else 0), 0, 50)
		stop.Root.Position = UDim2.new(1, -10 - stopW, 0, top)
		stop.Root.Size = UDim2.fromOffset(112, 50)
		local room = current.Panel.W - 20 - (#brushes - 1) * 6
		local each = math.min(76, room / (#brushes + 0.5))
		local x = 10
		for index, entry in brushes do
			local width = if index == #brushes then each * 1.5 else each
			entry.Key.Root.Position = UDim2.new(0, math.floor(x), 1, -52)
			entry.Key.Root.Size = UDim2.fromOffset(math.floor(width), 46)
			x += width + 6
		end
		paintNow:ClearAllChildren()
		Kit.Corner(paintNow)
		if waits then
			-- What it says about rock that nobody can get to may be longer than two lines: then it has the box to itself
			local text = info.Digging or ""
			local long = Pieces.Width(text, 13) > (current.Panel.W - 46 - stopW) * 2
			if not long then
				Kit.Label({
					Name = "Count",
					Heading = true,
					Text = "Digging",
					TextSize = 14,
					Position = UDim2.fromOffset(10, 4),
					Size = UDim2.new(1, -20, 0, 16),
					Parent = paintNow,
				})
			end
			Kit.Label({
				Name = "Left",
				Text = text,
				TextSize = if long then 12 else 13,
				TextWrapped = true,
				LineHeight = 0.9,
				TextYAlignment = if long then Enum.TextYAlignment.Center else Enum.TextYAlignment.Top,
				Position = UDim2.fromOffset(10, if long then 3 else 20),
				Size = UDim2.new(1, -16, 0, if long then 44 else 28),
				Parent = paintNow,
			})
			return
		end
		Kit.Label({
			Name = "Count",
			Heading = true,
			Text = info.Now or (if info.Tool == "Dig" then "Draw what you want dug" else "One piece costs"),
			TextSize = 14,
			Position = UDim2.fromOffset(10, 5),
			Size = UDim2.new(1, -20, 0, 18),
			Parent = paintNow,
		})
		if info.Problem then
			Kit.Label({
				Name = "Problem",
				Text = info.Problem,
				TextSize = 13,
				TextWrapped = true,
				LineHeight = 0.9,
				TextColor3 = Pieces.Bad,
				Position = UDim2.fromOffset(10, 23),
				Size = UDim2.new(1, -20, 0, 26),
				Parent = paintNow,
			})
		else
			local items: { Pieces.Item } = {}
			for _, part in info.Cost do
				local tenths = if part.Amount < 1
					then CityWords.Rate(part.Amount)
					else CityWords.Number(math.ceil(part.Amount - 1e-6))
				table.insert(items, { Icon = part.Good })
				table.insert(items, { Text = tenths, Color = if part.Short then Pieces.Bad else Theme.Text })
				table.insert(items, { Text = `You have {CityWords.Number(part.Have)}`, Color = Theme.TextSoft })
			end
			if #items == 0 then
				-- Clearing gives back what a road, a wall or a floor cost (KingdomSim.PaintBack)
				local free = if info.Tool == "Clear" then "Free. The price comes back" else "Nothing: it is free"
				table.insert(items, { Text = free, Color = Pieces.Good })
			end
			Pieces.Row(paintNow, items, 10, 25, current.Panel.W - 44, 14)
		end
	end

	-- A building
	local about = Kit.Box({ Name = "About", Size = UDim2.new(1, 0, 1, -56), Parent = pages.Building })
	local aboutSign = ""
	Kit.Key({
		Name = "Close",
		Icon = "Close",
		IconSize = 16,
		Color = Theme.Stone,
		Position = UDim2.new(1, -52, 0, 6),
		ZIndex = 4,
		Parent = pages.Building,
	}, actions.CloseBuilding)
	local workBar = Kit.Bar({
		Name = "Work",
		Position = UDim2.fromOffset(12, 43),
		Size = UDim2.new(1, -74, 0, 7),
		Parent = pages.Building,
	}, Theme.Leaf)
	local repair = Kit.Key({
		Name = "Repair",
		Text = "Repair",
		TextSize = 14,
		Color = Theme.Persimmon,
		Parent = pages.Building,
	}, actions.Repair)
	local rise = Kit.Key({
		Name = "Rise",
		Text = "Raise",
		TextSize = 14,
		Color = Theme.Leaf,
		Parent = pages.Building,
	}, actions.Rise)
	local riseCost = Kit.Box({
		Name = "Cost",
		Position = UDim2.fromOffset(10, 22),
		Size = UDim2.new(1, -14, 0, 20),
		ZIndex = 4,
		Parent = rise.Face,
	})
	local riseSign = ""
	local move = Kit.Key({
		Name = "Move",
		Text = "Move",
		TextSize = 14,
		Color = Theme.Stone,
		Parent = pages.Building,
	}, actions.Move)
	local remove = Kit.Key({
		Name = "Remove",
		Text = "Remove",
		TextSize = 14,
		Color = Theme.Stone,
		Parent = pages.Building,
	}, actions.Remove)

	function view.SetBuilding(info: Inspect)
		local current = layout
		if current == nil then
			return
		end
		local w, h = current.Panel.W, math.min(240, current.Panel.H)
		workBar.Set(
			info.Share,
			if info.Broken or info.Share < 0.3 then Theme.Berry elseif info.Share < 0.75 then Theme.Honey else Theme.Leaf
		)
		local parts = { info.Title, info.Work, info.Lacks or info.Text, info.Workers or "", `{w}x{h}` }
		table.insert(parts, info.Level or "")
		table.insert(parts, info.Next or "")
		for _, need in info.Needs or {} do
			table.insert(parts, `{need.Id}{math.floor(need.Met * 10)}`)
		end
		if info.Rise then
			table.insert(parts, info.Rise.Text)
			table.insert(parts, tostring(info.Rise.Can))
		end
		for _, part in info.Flow.From do
			table.insert(parts, CityWords.Rate(part.Rate))
		end
		if info.Flow.To then
			table.insert(parts, CityWords.Rate(info.Flow.To.Rate))
		end
		local sign = table.concat(parts, "|")
		if sign ~= aboutSign then
			aboutSign = sign
			about:ClearAllChildren()
			local short = h < 200
			local main = info.Lacks or info.Text
			local spare = info.Lacks == nil or info.Repeats == true -- words the card can do without when room is short
			local needs = info.Needs
			local items: { Pieces.Item } = {}
			if needs == nil then
				items = Pieces.FlowItems(info.Flow)
				if info.Workers then
					if #items > 0 then
						table.insert(items, { Text = "  " })
					end
					table.insert(items, { Icon = "Person" })
					table.insert(items, { Text = info.Workers, Color = Theme.TextSoft })
				end
			end
			local wide = w - 24
			local flowWide = if short then wide - Theme.Tap - 4 else wide
			local flow = Kit.Box({ Name = "Flow", Size = UDim2.fromOffset(12 + flowWide, 19) })
			local flowTall = if #items > 0 then Pieces.Row(flow, items, 12, 0, flowWide, 13) else 0
			local levelWide = if info.Level then Pieces.Width(info.Level, 12.5) else 0
			-- Tried in turn until all of it stands over the keys: first everything, then less and smaller
			local plans: { Plan } = {
				{ Main = true, Row = "Below", Bar = true, Size = if short then 12 else 13, Tight = short },
				{ Main = not spare, Row = "Below", Bar = true, Size = if short then 12 else 13, Tight = short },
				{ Main = not spare, Row = "Below", Bar = true, Size = 12, Tight = true },
				{ Main = not spare, Row = "Below", Bar = false, Size = 11, Tight = true },
				{ Main = not spare, Row = if needs then "Line" else "None", Bar = false, Size = 11, Tight = true },
			}
			if info.NextBrief then
				local last = table.clone(plans[#plans])
				last.Brief = true
				table.insert(plans, last)
			end
			-- Under the key that closes the card a line is shorter
			local closeEnd = 6 + Theme.Tap
			type Block = { Name: string, Text: string?, Y: number, Tall: number, Wide: number }
			local function measure(plan: Plan, rolls: boolean): (number, number, { Block }, boolean)
				local top = if plan.Row == "Line"
					then 45
					elseif plan.Tight then (if plan.Bar then 44 else 36)
					else (if plan.Bar then 54 else 45)
				local pitch, gap = math.ceil(plan.Size * 0.93), if plan.Tight then 0 else 3
				local tall = 0
				local pieces: { Block } = {}
				local function add(name: string, text: string?, height: number?)
					local y = if tall > 0 then tall + gap else 0
					local room = if rolls or top + y < closeEnd then wide - Theme.Tap - 4 else wide
					local high = height or CityBuildView.Lines(text or "", plan.Size, room) * pitch
					table.insert(pieces, { Name = name, Text = text, Y = y, Tall = high, Wide = room })
					tall = y + high
				end
				if plan.Main then
					add("Lacks", main)
				end
				if plan.Row == "Below" then
					if needs then
						add("Needs", nil, if plan.Tight then 26 else 32)
					elseif flowTall > 0 then
						add("Flow", nil, flowTall)
					end
				end
				if info.Rise then
					add("RiseText", info.Rise.Text)
				end
				if info.Next then
					add("Next", if plan.Brief then info.NextBrief or info.Next else info.Next)
				end
				-- What it makes and uses is as wide as the card, so it has no place beside the key that closes it
				local clear = true
				for _, piece in pieces do
					clear = clear and (piece.Name ~= "Flow" or short or top + piece.Y >= closeEnd)
				end
				return top, tall, pieces, clear
			end
			local plan, top, tall, pieces = plans[#plans], 0, 0, {} :: { Block }
			local fits = false
			for _, tried in plans do
				plan = tried
				local clear
				top, tall, pieces, clear = measure(tried, false)
				if clear and top + tall <= h - 56 then
					fits = true
					break
				end
			end
			if not fits then
				top, tall, pieces = measure(plan, true)
			end
			local titleY, workY = if plan.Tight then 2 else 5, if plan.Tight then 21 else 25
			workBar.Root.Visible = plan.Bar
			workBar.Root.Position = UDim2.fromOffset(12, if plan.Tight then 38 else 43)
			workBar.Root.Size = UDim2.new(1, -74, 0, if plan.Tight then 4 else 7)
			Kit.Label({
				Name = "Title",
				Heading = true,
				Text = info.Title,
				TextSize = 18,
				Position = UDim2.fromOffset(12, titleY),
				Size = UDim2.new(1, -72, 0, 20),
				Parent = about,
			})
			if plan.Row ~= "Line" then
				Kit.Label({
					Name = "Work",
					Text = info.Work,
					TextSize = 12.5,
					TextColor3 = if info.Broken then Pieces.Bad else Theme.TextSoft,
					Position = UDim2.fromOffset(12, workY),
					Size = UDim2.new(1, -72, 0, 16),
					Parent = about,
				})
			end
			if info.Level then
				Kit.Label({
					Name = "Level",
					Text = info.Level,
					TextSize = 12.5,
					TextColor3 = Theme.TextSoft,
					TextXAlignment = Enum.TextXAlignment.Right,
					Position = UDim2.new(1, -60 - levelWide, 0, workY),
					Size = UDim2.fromOffset(levelWide, 16),
					Parent = about,
				})
			end
			-- Every need as a picture: green when it is met
			local function pictures(parent: Instance, x: number, y: number, room: number, most: number)
				local each = math.min(most, room / math.max(1, #(needs or {})))
				for index, need in needs or {} do
					local met = need.Met >= 0.9
					local round = Kit.new("Frame", {
						Name = need.Id,
						BackgroundColor3 = if met
							then Theme.Leaf
							elseif need.Met >= 0.4 then Theme.Honey
							else Theme.Berry,
						Position = UDim2.fromOffset(x + (index - 1) * each, y),
						Size = UDim2.fromOffset(each - 4, each - 4),
						Parent = parent,
					})
					Kit.Corner(round, if each < 30 then 6 else 9)
					local well = Kit.new("Frame", {
						BackgroundColor3 = if need.Service then Theme.Sky else Theme.Card,
						Position = UDim2.fromOffset(3, 3),
						Size = UDim2.new(1, -6, 1, -6),
						Parent = round,
					})
					Kit.Corner(well, if each < 30 then 4 else 7)
					Kit.Icon(need.Icon, {
						Position = UDim2.fromScale(0.1, 0.1),
						Size = UDim2.fromScale(0.8, 0.8),
						Parent = well,
					})
				end
			end
			if plan.Row == "Line" then
				pictures(about, 12, workY + 1, w - 72 - levelWide - 8, 24)
			end
			-- What it says stands between its name and the keys; on the smallest screens the longest of it rolls
			local body = Pieces.List(about, "Body")
			body.Position = UDim2.fromOffset(0, top)
			body.Size = UDim2.new(1, 0, 0, h - 56 - top)
			body.ScrollBarThickness = 4
			body.CanvasSize = UDim2.fromOffset(0, if fits then 0 else tall)
			for _, block in pieces do
				if block.Name == "Needs" then
					pictures(body, 12, block.Y, block.Wide + 4, block.Tall)
				elseif block.Name == "Flow" then
					flow.Position = UDim2.fromOffset(0, block.Y)
					flow.Parent = body
				else
					Kit.Label({
						Name = block.Name,
						Text = block.Text,
						TextSize = plan.Size,
						TextWrapped = true,
						LineHeight = 0.93,
						TextColor3 = if block.Name == "Lacks"
							then (if info.Lacks then Pieces.Bad else Theme.TextSoft)
							elseif block.Name == "RiseText" and info.Rise and info.Rise.Can then Pieces.Good
							else Theme.TextSoft,
						TextYAlignment = Enum.TextYAlignment.Top,
						Position = UDim2.fromOffset(12, block.Y),
						Size = UDim2.fromOffset(block.Wide, block.Tall),
						Parent = body,
					})
				end
			end
		end
		-- The keys that mean something now, side by side
		local shown: { { Key: Kit.Key, Share: number } } = {}
		repair.Root.Visible = info.Repair ~= nil
		rise.Root.Visible = info.Rise ~= nil
		remove.Root.Visible = info.CanRemove
		if info.Repair then
			local cost = info.Repair[1]
			repair.SetText(if cost then `Repair\n{math.ceil(cost.Amount)} {string.lower(cost.Good)}` else "Repair")
			repair.SetEnabled(cost == nil or not cost.Short)
			table.insert(shown, { Key = repair, Share = 1 })
		end
		if info.Rise then
			local costSign = `{info.Rise.Can}{info.Rise.Roof}`
			for _, part in info.Rise.Cost do
				costSign ..= `{part.Good}{part.Amount}{part.Short}`
			end
			if costSign ~= riseSign then
				riseSign = costSign
				rise.SetText(
					if info.Rise.Roof then "Raise the ceiling" elseif info.Rise.Can then "Raise it!" else "Raise it"
				)
				riseCost:ClearAllChildren()
				local items: { Pieces.Item } = {}
				for _, part in info.Rise.Cost do
					table.insert(items, { Icon = part.Good })
					table.insert(items, {
						Text = CityWords.Number(part.Amount),
						Color = if part.Short then Theme.Bad else Theme.OnColor,
					})
				end
				Pieces.Row(riseCost, items, 0, 0, 400, 13)
				if rise.Label then
					-- Without a price below it, the words have the whole key
					rise.Label.Size = if items[1] then UDim2.new(1, -8, 0, 22) else UDim2.new(1, -8, 1, -2)
					rise.Label.Position = UDim2.fromOffset(4, 1)
				end
			end
			rise.SetEnabled(info.Rise.Can)
			table.insert(shown, { Key = rise, Share = 1.6 })
		end
		move.Root.Visible = info.CanMove == true
		if info.CanMove then
			table.insert(shown, { Key = move, Share = 0.75 })
		end
		if info.CanRemove then
			remove.SetText(info.Remove)
			table.insert(shown, { Key = remove, Share = if #shown >= 3 then 1.15 else 1 })
		end
		local sum = 0
		for _, entry in shown do
			sum += entry.Share
		end
		local x, room = 8, math.min(w - 16 - (#shown - 1) * 6, sum * 150)
		if remove.Label then
			remove.Label.TextSize = if room / sum < 84 then 13 else 14
		end
		for _, entry in shown do
			local width = room * entry.Share / sum
			entry.Key.Root.Position = UDim2.new(0, math.round(x), 1, -54)
			entry.Key.Root.Size = UDim2.fromOffset(math.round(width), 48)
			x += width + 6
		end
	end

	-- The golem, large enough to tap
	type Block = { Key: Kit.Key, Lock: TextLabel, Dot: Frame }
	local map: { [string]: Block } = {}
	local function arrangeMap()
		local current = layout
		if current == nil then
			return
		end
		local where = CityLayout.Map(current)
		-- Where caves have floors the map is the golem cut open
		floorKeys.PlaceGolem(if current.Cut then where else nil)
		for _, block in map do
			block.Key.Root.Visible = not current.Cut
		end
		local edge = if where.H < 212 then 4 else 8
		for id, at in CityLayout.Figure({ X = edge, Y = edge, W = where.W - edge * 2, H = where.H - edge * 2 }) do
			local block = map[id]
			if block then
				Layout.Place(block.Key.Root, at)
			end
		end
	end

	-- The floors of the cave that is shown, at the side of the view
	view.SetFloors = floorKeys.SetFloors :: (list: { CityFloorsView.Floor }) -> ()

	function view.SetPlaces(places: { Place }, current: string)
		floorKeys.SetRooms(places)
		local at = CityLayout.Figure({ X = 0, Y = 0, W = 100, H = 100 })[if current == "Back" then "Chest" else current]
		here.Visible = at ~= nil
		if at then
			here.Position = UDim2.fromScale((at.X + at.W / 2) / 100, (at.Y + at.H / 2) / 100)
		end
		for _, info in places do
			if info.Id == current then
				figureName.Text = info.Name
			end
		end
		local figure = CityLayout.Figure({ X = 0, Y = 0, W = 100, H = 100 })
		for _, info in places do
			if figure[info.Id] == nil then
				continue -- on the golem cut open only
			end
			local block = map[info.Id]
			if block == nil then
				local key = Kit.Key({
					Name = info.Id,
					Text = info.Name,
					TextSize = 14,
					Radius = 11,
					Color = STONE,
					Parent = pages.Map,
				}, function()
					actions.Go(info.Id)
				end)
				local dot = Kit.new("Frame", {
					Name = "Dot",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(1, -8, 0, 8),
					Size = UDim2.fromOffset(16, 16),
					ZIndex = 6,
					Visible = false,
					Parent = key.Root,
				})
				Kit.Corner(dot, 8)
				Kit.Icon("Alert", {
					Position = UDim2.fromOffset(3, 3),
					Size = UDim2.fromOffset(10, 10),
					Parent = dot,
				})
				local new: Block = {
					Key = key,
					Lock = Kit.Label({
						Name = "Lock",
						TextSize = 12,
						TextColor3 = Theme.OnColor,
						TextXAlignment = Enum.TextXAlignment.Center,
						Position = UDim2.new(0, 0, 1, -17),
						Size = UDim2.new(1, 0, 0, 13),
						ZIndex = 3,
						Parent = key.Face,
					}),
					Dot = dot,
				}
				block = new
				map[info.Id] = new
				arrangeMap()
			end
			local here = block :: Block
			here.Key.SetColor(
				if info.Id == current
					then Theme.Persimmon
					elseif info.Open then Theme.Sky:Lerp(STONE, 0.25)
					else Theme.Stone:Lerp(Theme.Edge, 0.35)
			)
			here.Lock.Text = if info.Open then "" else `at {info.People} people`
			if here.Key.Label then
				here.Key.Label.Position = UDim2.fromOffset(2, if info.Open then 0 else -7)
				here.Key.Label.Size = UDim2.new(1, -4, 1, 0)
			end
			here.Dot.Visible = info.Open and (info.Alert or info.Wanted)
			here.Dot.BackgroundColor3 = if info.Alert then Theme.Berry else Theme.Persimmon
		end
	end

	-- The whole ----------------------------------------------------------------------------------------

	view.SetGoods = goods.Set :: (chips: { CityWords.Chip }) -> ()

	-- On the narrowest screens the words need all the room; the golem beside them shows the place too
	local narrow, headerShare = false, nil :: number?
	function fitHeader()
		local current = layout
		local city = current ~= nil and current.City == true
		local fold = city and not headerOpen
		folded.Visible = fold
		header.Visible = not city or words.Text ~= ""
		if city then
			local info: Asked = asked or { Icon = "Outside", Text = title.Text }
			foldedText.Text = info.Text
			local sign = `{info.Kind} {info.Icon}`
			if sign ~= askedSign then
				askedSign = sign
				if foldedModel then
					foldedModel:Destroy()
					foldedModel = nil
				end
				foldedIcon.Visible = info.Kind == nil
				if info.Kind then
					local model: ViewportFrame = Kit.new("ViewportFrame", {
						Name = "Preview",
						BackgroundColor3 = Theme.Picture,
						Position = UDim2.fromOffset(2, 2),
						Size = UDim2.new(1, -4, 1, -4),
						Ambient = Color3.fromRGB(170, 165, 160),
						LightColor = Color3.fromRGB(255, 246, 226),
						LightDirection = Vector3.new(-1, -2, -1),
						Parent = foldedMark,
					})
					Kit.Corner(model)
					actions.Preview(info.Kind, model)
					foldedModel = model
				else
					Icons.Draw(foldedIcon, info.Icon)
				end
			end
		end
		coverPlans()
		local wide = city and (current :: CityLayout.Build).Header.W >= 270
		local alone = headerShare == nil
		foldedText.TextSize = if wide then 17 else 13
		foldedText.Size = UDim2.new(1, -49, 1, if alone then -8 else -15)
		foldedGoal.Root.Visible = not alone
		foldedGoal.Set(headerShare or 0)
		if current and city then
			Layout.Place(header, if fold then current.Header else current.HeaderOpen or current.Header)
		end
		title.Visible, counted.Visible, words.Visible, showMe.Visible = not fold, not fold, not fold, not fold
		goal.Root.Visible = not fold
		if fold then
			return
		end
		showMe.Visible = words.Text ~= "" and (asked ~= nil or not city)
		if city then
			-- Open: the words have all there is under the name, in letters to be read at a glance
			local large = (current :: CityLayout.Build).Figure.W >= 60
			title.TextSize = if large then 18 else 16
			title.Position = UDim2.fromOffset(14, 7)
			title.Size = UDim2.new(1, -150, 0, 20)
			counted.Position = UDim2.new(1, -140, 0, 9)
			goal.Root.Position = UDim2.new(1, -73, 0, 14)
			words.TextSize = if large then 16 else 14
			words.Position = UDim2.fromOffset(14, if large then 32 else 28)
			words.Size = UDim2.new(1, -98, 1, if large then -38 else -33)
			showMe.Position = UDim2.new(1, -80, 0.5, if headerShare then -6 else -15)
			title.Visible, counted.Visible = true, true
			goal.Root.Visible = headerShare ~= nil and (headerShare > 0 or counted.Text ~= "")
			return
		end
		title.TextSize, words.TextSize = 15, 12
		title.Position, title.Size = UDim2.fromOffset(12, 3), UDim2.new(1, -90, 0, 16)
		counted.Position = UDim2.new(1, -200, 0, 3)
		goal.Root.Position = UDim2.new(1, -138, 0, 8)
		showMe.Position = UDim2.new(1, -73, 0.5, -15)
		local alone = narrow and words.Text ~= ""
		title.Visible, counted.Visible = not alone, not alone
		goal.Root.Visible = not alone and headerShare ~= nil and (headerShare > 0 or counted.Text ~= "")
		words.Position = UDim2.fromOffset(12, if alone then 5 else 20)
		words.Size = UDim2.new(1, -88, 0, if alone then 36 else 24)
	end

	-- `numbers` as "3 of 9"; a `share` of nil hides the bar.
	-- `short` is the same in a picture and a few words, for the city view's slim line; nil when nothing is asked for.
	function view.SetHeader(name: string, text: string, share: number?, numbers: string?, short: Asked?)
		asked = short
		if text ~= words.Text and text == "" then
			headerOpen = false
		end
		title.Text = name
		words.Text = text
		showMe.Visible = text ~= ""
		goal.Set(share or 0)
		counted.Text = numbers or ""
		headerShare = share
		fitHeader()
	end

	-- Unfolds the request in the city view, for players who are new to it.
	function view.OpenHeader(open: boolean)
		if open ~= headerOpen and layout and layout.City then
			headerOpen = open
			fitHeader()
		end
	end

	-- Where the unfolded request lies over the city; nil while it is folded.
	function view.OpenCard(): Layout.Rect?
		return if headerOpen and layout and layout.City and header.Visible then layout.HeaderOpen else nil
	end

	function view.Apply(new: CityLayout.Build, newInput: "Touch" | "Gamepad" | "Keys")
		layout, input = new, newInput
		Layout.Place(figure.Root, new.Figure)
		local large = new.Figure.W >= 60
		figureIcon.Size = UDim2.fromScale(0.8, 0.8)
		figureName.Visible = large
		figureHint.Text = if newInput == "Keys" and new.City then "M" else ""
		goods.Apply(new.Goods, new.GoodsShown)
		Layout.Place(done.Root, new.Done)
		Layout.Place(header, new.Header)
		narrow = new.Header.W < 260 and not new.City
		if not new.City then
			headerOpen = false
		end
		fitHeader()
		Layout.Place(toolsBox, new.Tools)
		for index, key in corner do
			Layout.Place(key.Root, new.Corner[index])
		end
		compass.Root.Visible = new.Compass ~= nil
		if new.Compass then
			Layout.Place(compass.Root, new.Compass)
		end
		fitPanel()
		showPage()
		cityBar.Reset()
		Layout.Place(tabsBox, {
			X = new.Tabs.X - new.Panel.X,
			Y = new.Tabs.Y - new.Panel.Y,
			W = new.Tabs.W,
			H = new.Tabs.H,
		})
		Layout.Place(list, {
			X = new.Cards.X - new.Panel.X,
			Y = new.Cards.Y - new.Panel.Y,
			W = new.Cards.W,
			H = new.Cards.H,
		})
		arrangeMap()
		floorKeys.Apply(new.Floors)
		coverPlans()
		planning.Apply(new, newInput)
		signature, holdKind, aboutSign, paintSign, reachSign = "", "", "", "", ""
		arrangeTools()
	end

	return view
end

return CityBuildView
