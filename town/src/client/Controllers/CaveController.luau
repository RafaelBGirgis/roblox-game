--!strict
-- Building mode inside the golem. Three tools: Dig and Fill paint the rock with a finger, the mouse or a cursor moved
-- by stick or keys; Place puts something where it fits, and offers to dig where it does not. Everything shows at once
-- and is checked by the server afterwards, see Ui/CaveStrokes. BuildController owns the screen, the cards and what is
-- in hand; it passes input on while a district with a cave is in view.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local BuildingConfig = require(Shared.Config.BuildingConfig)
local Cave = require(Shared.Cave)
local DistrictConfig = require(Shared.Config.DistrictConfig)
local Remotes = require(Shared.Remotes)
local RequestConfig = require(Shared.Config.RequestConfig)
local TownConfig = require(Shared.Config.TownConfig)
local Types = require(Shared.Types)
local UiConfig = require(Shared.Config.UiConfig)

local Ui = script.Parent.Parent:WaitForChild("Ui")
local BuildView = require(Ui.BuildView)
local CaveMath = require(Ui.CaveMath)
local CaveStrokes = require(Ui.CaveStrokes)
local CaveView = require(Ui.CaveView)
local Feel = require(Ui.Feel)
local Layout = require(Ui.Layout)
local Screen = require(Ui.Screen)
local Theme = require(Ui.Theme)
local ViewMath = require(Ui.ViewMath)

type DistrictId = Types.DistrictId
type TownState = Types.TownState
type Building = Types.Building

-- What BuildController lends.
export type Hooks = {
	Buildings: () -> { Building }, -- those on their way as well
	Picked: () -> string?,
	-- Why `kind` can't be built at a plot, once the cave looks like `dug`
	Problem: (kind: string, plot: number, dug: string) -> string?,
	Place: (plot: number) -> (),
	Inspect: (building: Building) -> (),
	Inspecting: () -> boolean,
	CloseInspect: () -> (),
	ToolChanged: () -> (), -- other cards, another layout
	ToCards: () -> (), -- the cursor left the cave towards the cards
	NudgeCards: () -> (),
	Refresh: () -> (),
	Counted: () -> (), -- only the words in the bar are out of date
	Refuse: (reason: string) -> (),
}

type Pointer = {
	Input: InputObject,
	Touch: boolean,
	From: Vector2, -- layout pixels
	Point: Vector2,
	Time: number,
	Grid: Vector2?, -- the last place painted, in cells
	Painting: boolean,
	Moved: boolean,
}
type Verdict = { Spot: CaveMath.Spot, Problem: string?, Kind: string }

local CaveController = { Priority = 39 }

local TOOLS: { Layout.Tool } = { "Dig", "Fill", "Place" }
local SECRETS: { [string]: { Icon: string, Text: string } } = {
	Ore = { Icon = "Ore", Text = "Ore!" },
	Spring = { Icon = "Water", Text = "A spring!" },
	Timber = { Icon = "Wood", Text = "Old wood!" },
	Crystal = { Icon = "Crystal", Text = "A crystal!" },
	Fossil = { Icon = "Fossil", Text = "A fossil!" },
}

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local hooks: Hooks
local view: any = nil
local mount: Screen.Mount
local layout: Layout.Build? = nil
local strokes: any = nil

local district: DistrictId? = nil -- the cave in view
local shape: Cave.Shape
local tool: Layout.Tool = "Dig"

local pointer: Pointer? = nil
local fingers: { [InputObject]: boolean } = {}
local pinching = false -- until every finger is up
local cursor: number? = nil -- the cell under the mouse, the stick's cursor, or where a thing was last pointed at
local holding = false -- a key paints
local heldKey: Enum.KeyCode? = nil
local heldDirection = Vector2.zero
local push = Vector2.zero
local repeatAt = 0

local digs = 0 -- cells dug since the game began
local lastStroke = -math.huge
local lastPlace: Vector2? = nil -- the middle of the last stroke, in cells
local room: { Cells: { number }, District: DistrictId }? = nil -- what the hand shows

-- Worked out again only after a `refresh`: when the cave, its buildings or the thing in hand changed
local edge: { number }? = nil
local spots: { number }? = nil
local verdict: Verdict? = nil
local verdictFor: string? = nil

local function play(name: string, loudness: number?)
	if controllers.SoundController then
		controllers.SoundController.Play(name, loudness)
	end
end

local function buildings(): { Building }
	return hooks.Buildings()
end

local function dug(): string
	return strokes.Dug(district)
end

-- Between the screen and the rock --------------------------------------------------------------------

local function frontOf(id: DistrictId): number
	return -DistrictConfig[id].Size.Y / 2
end

-- What a point on the screen lies on at some depth of the cave, in cells from the outer corner of cell 1.
local function gridAt(point: Vector2, depth: number): Vector2?
	local id, camera = district, workspace.CurrentCamera
	local host: Model? = controllers.TownStore.MyHost()
	local deck = if host and id then Body.DeckCFrame(host, id) else nil
	if camera == nil or host == nil or deck == nil then
		return nil
	end
	local screen = mount.ToScreen(point)
	local ray = camera:ScreenPointToRay(screen.X, screen.Y)
	local origin, direction = deck:PointToObjectSpace(ray.Origin), deck:VectorToObjectSpace(ray.Direction)
	local scale = Body.Scale(host)
	local along = (depth * scale - origin.Z) / (if math.abs(direction.Z) < 1e-4 then 1e-4 else direction.Z)
	if along <= 0 then
		return nil
	end
	local hit = (origin + direction * along) / scale
	return Vector2.new(hit.X / shape.Cell.X + shape.Columns / 2, hit.Y / shape.Cell.Y)
end

local function project(deck: CFrame, scale: number, camera: Camera, x: number, y: number, depth: number): Vector2
	local place = Vector3.new((x - shape.Columns / 2) * shape.Cell.X, y * shape.Cell.Y, depth) * scale
	local seen = camera:WorldToScreenPoint(deck * place)
	return mount.ToLayout(Vector2.new(seen.X, seen.Y))
end

-- The cell a finger means for a thing: the rock it lies on, or the place in the hollow behind.
local function cellUnder(point: Vector2): number?
	local front = gridAt(point, frontOf(district :: DistrictId))
	local cell = if front then CaveMath.CellAt(shape, front) else nil
	if cell == nil or string.byte(dug(), cell) ~= 49 then
		return cell
	end
	local deep = gridAt(point, UiConfig.ThingDepth)
	local behind = if deep then CaveMath.CellAt(shape, deep) else nil
	return if behind and string.byte(dug(), behind) == 49 then behind else cell
end

-- With `exact` only what can be seen there; otherwise also what the rock's edge half hides.
local function buildingUnder(point: Vector2, exact: boolean): Building?
	local list, id = buildings(), district :: DistrictId
	for _, depth in { UiConfig.ThingDepth, frontOf(id) } do
		local grid = gridAt(point, if exact then frontOf(id) else depth)
		local cell = if grid then CaveMath.CellAt(shape, grid) else nil
		if cell and exact then
			cell = if string.byte(dug(), cell) == 49 then cellUnder(point) else nil
		end
		local found = if cell then Cave.BuildingAt(shape, list, id, cell) else nil
		if found then
			return found
		end
	end
	return nil
end

-- Painting ---------------------------------------------------------------------------------------

local function refresh()
	edge, spots, verdict, verdictFor = nil, nil, nil, nil
end

local function onPainted(count: number)
	if count > 0 then
		if tool == "Dig" then
			digs += count
		end
		play(if tool == "Dig" then "Dig" else "Fill", math.clamp(count / UiConfig.DugSoundCells, 0.5, 1))
		Feel.Buzz("Dig")
		refresh()
		hooks.Counted()
	end
end

local function paint(cells: { number })
	onPainted(strokes.Paint(cells, buildings()))
end

local function paintTo(at: Pointer, point: Vector2)
	local id, current = district, layout
	if id == nil or current == nil then
		return
	end
	local free, extra = current.Free, UiConfig.StrokeOutside
	local from, to = ViewMath.Clip(at.Point, point, {
		X = free.X - extra,
		Y = free.Y - extra,
		W = free.W + extra * 2,
		H = free.H + extra * 2,
	})
	if from == nil or to == nil then
		at.Grid = nil
		return
	end
	local depth = frontOf(id)
	local start = at.Grid or gridAt(from, depth)
	local goal = gridAt(to, depth)
	if start and goal then
		paint(CaveMath.Line(shape, start, goal))
	end
	at.Grid = if to == point then goal else nil -- it left the picture and may come back somewhere else
end

local function begin(at: Pointer)
	at.Painting = true
	strokes.Begin(district, tool == "Fill")
	local point = at.Point
	at.Point = at.From
	paintTo(at, at.From)
	at.Point = at.From
	paintTo(at, point)
	at.Point = point
end

-- What a finished stroke leads to: a word when nothing could change, the next request when it did.
local function finish(tappedAt: Vector2?)
	local stroke: CaveStrokes.Stroke? = strokes.End()
	if stroke == nil then
		return
	end
	lastStroke = os.clock()
	if #stroke.Cells > 0 then
		local sum = Vector2.zero
		for _, cell in stroke.Cells do
			local column, row = Cave.At(shape, cell)
			sum += Vector2.new(column - 0.5, row - 0.5)
		end
		lastPlace = sum / #stroke.Cells
	else
		local building = tappedAt and buildingUnder(tappedAt, false)
		if building then
			hooks.Inspect(building)
			return
		elseif stroke.Reason then
			hooks.Refuse(stroke.Reason)
		end
	end
	refresh()
	hooks.Refresh()
end

local function release()
	if pointer or holding then
		pointer, holding = nil, false
		finish()
	end
end

-- Placing ----------------------------------------------------------------------------------------

-- Where the thing goes while nobody points anywhere: near the last stroke, else near the heart.
local function ownSpot(kind: string): CaveMath.Spot?
	local id = district :: DistrictId
	local list = spots or CaveMath.Spots(shape, dug(), buildings(), id, kind)
	spots = list
	local middle = lastPlace or Vector2.new(shape.Columns / 2, shape.Rows - 2.5)
	local best: number?, bestDistance = nil, math.huge
	for _, plot in list do
		local left, right, bottom, top = Cave.Footprint(shape, kind, plot)
		local distance = (Vector2.new((left + right - 1) / 2, (bottom + top - 1) / 2) - middle).Magnitude
		if distance < bestDistance then
			best, bestDistance = plot, distance
		end
	end
	if best then
		return { Plot = best, Fits = true }
	end
	local cells, plot = CaveMath.Room(shape, dug(), buildings(), id, kind)
	return if cells and plot
		then { Plot = plot, Fits = false, Reason = "It needs a bigger room.", Dig = cells }
		else nil
end

local function judge(): Verdict?
	local kind = hooks.Picked()
	if kind == nil or tool ~= "Place" or district == nil then
		return nil
	end
	local key = `{kind} {cursor}`
	if key == verdictFor then
		return verdict
	end
	local spot = if cursor
		then CaveMath.Snap(shape, dug(), buildings(), district :: DistrictId, kind, cursor)
		else ownSpot(kind)
	verdictFor = key
	if spot == nil then
		verdict = nil
		return nil
	end
	local then_ = dug()
	for _, cell in spot.Dig or {} do
		then_ = Cave.Set(then_, cell, true)
	end
	verdict = {
		Spot = spot,
		Kind = kind,
		Problem = if spot.Fits or spot.Dig then hooks.Problem(kind, spot.Plot, then_) else spot.Reason,
	}
	return verdict
end

local function place(found: Verdict)
	if found.Problem then
		hooks.Refuse(found.Problem)
	elseif found.Spot.Fits then
		cursor = if Screen.Input() == "Touch" then nil else cursor
		hooks.Place(found.Spot.Plot)
		refresh()
	else
		-- The bubble at the ghost says why, and offers to dig
		play("No")
		Feel.Buzz("Tap")
	end
end

-- Digs away what is in the way, and puts the thing there.
local function digOut()
	local found = judge()
	if found == nil or found.Spot.Dig == nil or found.Problem then
		return
	end
	local count = strokes.Carve(district, found.Spot.Dig, false, buildings())
	digs += count
	lastStroke = os.clock()
	play("Dig")
	Feel.Buzz("Place")
	refresh()
	if count == #(found.Spot.Dig :: { number }) then
		cursor = if Screen.Input() == "Touch" then nil else cursor
		hooks.Place(found.Spot.Plot)
	end
	hooks.Refresh()
end

local function useCursor()
	local found = judge()
	local cell = cursor
	local building = cell and Cave.BuildingAt(shape, buildings(), district :: DistrictId, cell)
	if building then
		hooks.Inspect(building)
	elseif found and found.Spot.Dig and found.Problem == nil then
		digOut()
	elseif found then
		place(found)
	else
		hooks.NudgeCards()
	end
end

local function undo()
	local id = district
	if id == nil then
		return
	end
	release()
	local count = strokes.Undo(id, buildings())
	if count > 0 then
		play("Undo")
		Feel.Buzz("Tap")
		view.Bump("Undo")
	else
		hooks.Refuse("Nothing to undo.")
	end
	lastStroke = os.clock()
	refresh()
	hooks.Refresh()
end

-- For BuildController ----------------------------------------------------------------------------

function CaveController.Tool(): Layout.Tool?
	return if district then tool else nil
end

function CaveController.SetTool(new: Layout.Tool)
	if new == tool then
		return
	end
	release()
	tool = new
	cursor = if Screen.Input() == "Touch" then nil else cursor
	refresh()
	if district then
		hooks.ToolChanged()
	end
end

-- A district comes into view. Returns true when it has a cave, which is then in this controller's hands.
function CaveController.Enter(id: DistrictId, with: Layout.Tool?): boolean
	release()
	local found = Cave.Shape(id)
	cursor, lastPlace, room = nil, nil, nil
	refresh()
	if found == nil then
		district = nil
	else
		shape, district = found, id
		tool = with or tool
		lastStroke = -math.huge
	end
	view.SetShown(district ~= nil)
	controllers.CameraController.SetPainting(district ~= nil)
	return district ~= nil
end

function CaveController.Leave()
	release()
	district = nil
	table.clear(fingers)
	pinching = false
	heldKey, push = nil, Vector2.zero
	view.SetShown(false)
	controllers.CameraController.SetPainting(false)
end

function CaveController.Apply(newLayout: Layout.Build, input: Screen.Input)
	layout = newLayout
	view.Apply(newLayout, input)
end

-- Something changed that may move the thing in hand: the town, the cards, a building on its way.
function CaveController.Refresh()
	refresh()
	if district then
		view.SetTool(tool, strokes.CanUndo(district))
		view.SetInspecting(hooks.Inspecting())
	end
end

-- Forgets where the player pointed, for a new thing in hand.
function CaveController.Unpoint()
	if Screen.Input() == "Touch" then
		cursor = nil
	end
end

-- Where the ghost of the thing in hand stands.
function CaveController.Ghost(): (number?, boolean)
	local found = judge()
	if found then
		return found.Spot.Plot, found.Spot.Fits and found.Problem == nil
	end
	return nil, false
end

-- True while dug cells wait to be sent: a building in a new room must not overtake them.
function CaveController.Busy(): boolean
	return strokes.Busy()
end

function CaveController.Dug(): string
	return dug()
end

function CaveController.OldestSent(): number?
	return strokes.OldestSent()
end

function CaveController.Refused()
	strokes.Refused()
	CaveController.Refresh()
end

-- How far a request for digging is, as whole cells, with what the server has not counted yet.
function CaveController.Goal(state: TownState): (number?, number?)
	local request = state.Request
	local config = request and RequestConfig[request.Kind]
	if request == nil or config == nil or config.Goal ~= "Dig" then
		return nil, nil
	end
	local id = district or config.District
	local more = if id then strokes.Uncounted(id) else 0
	return math.min(config.Amount, math.round(request.Progress * config.Amount) + more), config.Amount
end

local function words(): (string, "Do" | "No")
	local input = Screen.Input()
	if tool == "Fill" then
		return if input == "Gamepad" then "Hold A and move to put rock back." else "Draw to put rock back.", "Do"
	elseif tool == "Dig" then
		return if input == "Touch"
			then "Draw on the rock with your finger."
			elseif input == "Keys" then "Hold the mouse button and draw on the rock."
			else "Hold A and move the stick to dig.",
			"Do"
	end
	local kind = hooks.Picked()
	if kind == nil then
		return if cursor then "Good spot! Now pick something." else "Pick something for your cave.", "Do"
	end
	local found = judge()
	if found == nil then
		return "No room left. Fill or dig somewhere.", "No"
	elseif found.Problem then
		return found.Problem, "No"
	elseif not found.Spot.Fits then
		return `The {BuildingConfig[kind].Name} needs a bigger room.`, "No"
	end
	return if input == "Touch"
		then "Tap where it goes."
		elseif input == "Keys" then "Click where it goes."
		else "Move it, then press A.",
		"Do"
end

-- What the bar says under the district's name, and how far a request for digging is, 0..1.
function CaveController.Text(state: TownState): (string, "Do" | "No", number?)
	if hooks.Inspecting() then
		return "What shall we do with it?", "Do", nil
	end
	local done, amount = CaveController.Goal(state)
	if tool == "Dig" and done and amount and done < amount then
		return `Dig a room: {done} of {amount}`, "Do", done / amount
	end
	local text, tone = words()
	return text, tone, nil
end

-- Broken things, for BuildView's red rings.
function CaveController.Markers(state: TownState): { BuildView.Marker }
	local list = {}
	local id, camera = district, workspace.CurrentCamera
	local host: Model? = controllers.TownStore.MyHost()
	local deck = if host and id then Body.DeckCFrame(host, id) else nil
	if camera and host and deck then
		for _, building in state.Buildings do
			if building.District == id and building.Progress >= 1 and building.Health < TownConfig.BrokenBelow then
				local left, right, _, top = Cave.Footprint(shape, building.Kind, building.Plot)
				table.insert(list, {
					Position = project(
						deck,
						Body.Scale(host),
						camera,
						(left + right - 1) / 2,
						top - 0.5,
						UiConfig.ThingDepth
					),
					Look = "Broken" :: "Broken",
					Focus = false,
				})
			end
		end
	end
	return list
end

-- Input ------------------------------------------------------------------------------------------

local function layoutPoint(input: InputObject): Vector2
	return mount.ToLayout(Vector2.new(input.Position.X, input.Position.Y))
end

-- A finger or the left button went down on the cave.
function CaveController.Began(input: InputObject)
	local touch = input.UserInputType == Enum.UserInputType.Touch
	if touch then
		fingers[input] = true
		local count = 0
		for _ in fingers do
			count += 1
		end
		if count > 1 then
			-- Two fingers move the camera. The first one may have dug by then without meaning to.
			local at = pointer
			pinching = true
			pointer = nil
			if at and at.Painting then
				if os.clock() - at.Time < UiConfig.PinchSeconds then
					strokes.Cancel(buildings())
					refresh()
					hooks.Refresh()
				else
					finish()
				end
			end
			cursor = nil
			return
		end
	end
	if pinching then
		return
	end
	local point = layoutPoint(input)
	local new: Pointer = {
		Input = input,
		Touch = touch,
		From = point,
		Point = point,
		Time = os.clock(),
		Painting = false,
		Moved = false,
	}
	pointer = new
	if tool == "Place" then
		cursor = cellUnder(point)
	elseif not touch then
		begin(new)
	end
end

function CaveController.Changed(input: InputObject, processed: boolean)
	local at = pointer
	local mouse = input.UserInputType == Enum.UserInputType.MouseMovement
	if at and (at.Input == input or (mouse and not at.Touch)) then
		local point = layoutPoint(input)
		at.Moved = at.Moved or (point - at.From).Magnitude > UiConfig.StrokeWander
		if tool == "Place" then
			at.Point = point
			cursor = cellUnder(point) or cursor
		elseif at.Painting then
			paintTo(at, point)
			at.Point = point
			cursor = if at.Grid then CaveMath.CellAt(shape, at.Grid) else nil
		else
			at.Point = point
			if at.Moved then
				begin(at)
			end
		end
	elseif mouse and Screen.Input() == "Keys" and not holding then
		-- The ring, or the thing in hand, follows the mouse; over a panel it stays away
		if processed then
			cursor = if tool == "Place" then cursor else nil
		else
			local point = layoutPoint(input)
			local front = if tool == "Place" then nil else gridAt(point, frontOf(district :: DistrictId))
			local cell = if tool == "Place"
				then cellUnder(point)
				elseif front then CaveMath.CellAt(shape, front)
				else nil
			cursor = cell or (if tool == "Place" then cursor else nil)
		end
	end
end

function CaveController.Ended(input: InputObject)
	fingers[input] = nil
	if next(fingers) == nil and input.UserInputType == Enum.UserInputType.Touch then
		pinching = false
	end
	local at = pointer
	if at == nil or at.Input ~= input then
		if at == nil or at.Touch or input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
	end
	local held = at :: Pointer
	pointer = nil
	local cancelled = input.UserInputState == Enum.UserInputState.Cancel
	if tool ~= "Place" then
		if not held.Painting and not cancelled then
			begin(held) -- a quick tap digs one cell
		end
		finish(if held.Moved then nil else held.From)
		if held.Touch then
			cursor = nil
		end
		return
	end
	if cancelled then
		return
	end
	local building = if held.Moved then nil else buildingUnder(held.From, hooks.Picked() ~= nil)
	if building then
		cursor = nil
		if building.Id > 0 then
			hooks.Inspect(building)
		end
		return
	elseif hooks.Inspecting() then
		cursor = nil
		hooks.CloseInspect()
		return
	end
	cursor = cellUnder(held.Point)
	if cursor == nil then
		return
	end
	local found = judge()
	-- The held thing doesn't go here, but something else is drawn under the finger: that was meant.
	local near = if found
			and not found.Spot.Fits
			and not held.Moved
			and string.byte(dug(), cursor :: number) == 49
		then buildingUnder(held.From, false)
		else nil
	if near and near.Id > 0 then
		cursor = nil
		refresh()
		hooks.Inspect(near)
		return
	elseif found then
		place(found)
	elseif hooks.Picked() == nil then
		play("Pick")
		hooks.NudgeCards()
	end
	hooks.Refresh()
end

-- One cell further. Left and right as on the screen, where the body's right is on the left.
local function moveCursor(direction: Vector2)
	local id = district :: DistrictId
	local cell = cursor
	if cell == nil then
		local found = judge()
		cell = if found then found.Spot.Plot else nil
		if cell == nil then
			local floor = Vector2.new(math.ceil(shape.Columns / 2), shape.Rows - 3)
			cell = Cave.Cell(shape, floor.X, floor.Y)
		end
	end
	local column, row = Cave.At(shape, cell :: number)
	local nextColumn, nextRow = column - direction.X, row - direction.Y
	if not Cave.Within(shape, nextColumn, nextRow) then
		local side = layout ~= nil and layout.Cards.X > layout.Free.X + layout.Free.W
		if tool == "Place" and (if side then direction.X > 0 else direction.Y > 0) then
			hooks.ToCards()
		end
		return
	end
	local new = Cave.Cell(shape, nextColumn, nextRow)
	cursor = new
	if holding then
		paint({ new })
	end
	controllers.CameraController.Show(
		Vector2.new(
			(nextColumn - (shape.Columns + 1) / 2) * shape.Cell.X,
			(nextRow - (shape.Rows + 1) / 2) * shape.Cell.Y
		)
	)
	if id then
		hooks.Refresh()
	end
end

function CaveController.Direction(key: Enum.KeyCode, direction: Vector2)
	heldKey, heldDirection = key, direction
	repeatAt = os.clock() + UiConfig.KeyRepeatFirst
	moveCursor(direction)
end

function CaveController.Stick(new: Vector2)
	push = if new.Magnitude > 0.5 then new else Vector2.zero
end

-- Return, Space or A.
function CaveController.Accept()
	if tool == "Place" then
		useCursor()
	elseif pointer == nil and not holding then
		holding = true
		if cursor == nil then
			moveCursor(Vector2.zero)
		end
		strokes.Begin(district, tool == "Fill")
		paint({ cursor :: number })
	end
end

local TOOL_KEYS: { [Enum.KeyCode]: () -> () } = {
	[Enum.KeyCode.G] = function()
		CaveController.SetTool("Dig")
	end,
	[Enum.KeyCode.F] = function()
		CaveController.SetTool("Fill")
	end,
	[Enum.KeyCode.P] = function()
		CaveController.SetTool("Place")
	end,
	[Enum.KeyCode.ButtonX] = function()
		CaveController.SetTool(TOOLS[(table.find(TOOLS, tool) :: number) % #TOOLS + 1])
	end,
	[Enum.KeyCode.Z] = undo,
	[Enum.KeyCode.ButtonY] = undo,
}

-- Keys that only mean something in a cave. Returns whether this was one.
function CaveController.Key(key: Enum.KeyCode): boolean
	local action = TOOL_KEYS[key]
	if action then
		action()
	end
	return action ~= nil
end

function CaveController.KeyEnded(key: Enum.KeyCode)
	if key == heldKey then
		heldKey = nil
	elseif key == Enum.KeyCode.Thumbstick1 then
		push = Vector2.zero
	elseif holding and (key == Enum.KeyCode.ButtonA or key == Enum.KeyCode.Return or key == Enum.KeyCode.Space) then
		holding = false
		finish()
	end
end

-- Every frame ------------------------------------------------------------------------------------

local function inside(point: Vector2, area: Layout.Rect): boolean
	return point.X > area.X and point.X < area.X + area.W and point.Y > area.Y and point.Y < area.Y + area.H
end

-- The rock the hand digs: a room for a hut, row by row from the side that is open.
local function handRoom(id: DistrictId): { number }?
	local current = room
	if current and current.District == id then
		for _, cell in current.Cells do
			if string.byte(dug(), cell) == 48 then
				return current.Cells
			end
		end
	end
	local cells = CaveMath.Room(shape, dug(), buildings(), id, "Hut")
	if cells == nil then
		return nil
	end
	local middle = (shape.Columns + 1) / 2
	table.sort(cells, function(a, b)
		local columnA, rowA = Cave.At(shape, a)
		local columnB, rowB = Cave.At(shape, b)
		if rowA ~= rowB then
			return rowA > rowB
		end
		local outwards = math.abs(columnA - middle) < math.abs(columnB - middle)
		return if rowA % 2 == 1 then outwards else not outwards
	end)
	room = { Cells = cells, District = id }
	return cells
end

local function needsHint(state: TownState): boolean
	if pointer or holding or os.clock() - lastStroke < UiConfig.HintRestSeconds then
		return false
	end
	local done, amount = CaveController.Goal(state)
	if done and amount then
		return done < amount
	end
	return digs == 0 and dug() == Cave.Start(shape)
end

local function draw(state: TownState, camera: Camera, host: Model, deck: CFrame)
	local id = district :: DistrictId
	local current = layout :: Layout.Build
	local free, list, time = current.Free, buildings(), os.clock()
	local scale, front = Body.Scale(host), frontOf(id)
	local still = GuiService.ReducedMotionEnabled
	local function at(x: number, y: number, depth: number): Vector2
		return project(deck, scale, camera, x, y, depth)
	end
	local function middleOf(cell: number): Vector2
		local column, row = Cave.At(shape, cell)
		return at(column - 0.5, row - 0.5, front)
	end
	local cellSize = (at(0, shape.Rows / 2, front) - at(1, shape.Rows / 2, front)).Magnitude

	local kind = hooks.Picked()
	local dots: { CaveView.Dot } = {}
	local function dot(point: Vector2, size: number, color: Color3, transparency: number)
		if inside(point, free) then
			table.insert(dots, { Position = point, Size = size, Color = color, Transparency = transparency })
		end
	end
	local held = pointer
	local handAt: Vector2?, pressed = nil, false
	if tool == "Dig" then
		local cells = edge or CaveMath.Edge(shape, dug(), list, id)
		edge = cells
		local near = if held then held.Point elseif cursor then middleOf(cursor) else nil
		for _, cell in cells do
			-- Not quite in the middle: a neat row would look like graph paper
			local column, row = Cave.At(shape, cell)
			local point =
				at(column - 0.5 + (cell * 37 % 11 - 5) * 0.045, row - 0.5 + (cell * 53 % 11 - 5) * 0.045, front)
			local far = if near then math.clamp((point - near).Magnitude / (cellSize * 4), 0, 1) else 1
			dot(point, 7 - far * 2, Theme.OnColor, 0.2 + far * 0.4)
		end
		local stroke: CaveStrokes.Stroke? = strokes.Current()
		for _, cell in if stroke then stroke.Waiting else {} do
			dot(middleOf(cell), 11, Theme.Honey, 0.2)
		end
		local cells2 = if needsHint(state) and not hooks.Inspecting() then handRoom(id) else nil
		if cells2 then
			local breath = if still then 0 else 0.12 * math.sin(time * 4)
			for _, cell in cells2 do
				if string.byte(dug(), cell) == 48 then
					dot(middleOf(cell), math.max(10, cellSize * 0.55), Theme.Honey, 0.35 + breath)
				end
			end
			if Screen.Input() ~= "Gamepad" then
				-- Down, over the room and up again
				local along = (time % (UiConfig.HintStrokeSeconds + 0.7)) / UiConfig.HintStrokeSeconds
				pressed = along < 1
				local step = 1 + math.min(along, 1) * (#cells2 - 1)
				local before = middleOf(cells2[math.floor(step)])
				handAt = before:Lerp(middleOf(cells2[math.min(#cells2, math.floor(step) + 1)]), step % 1)
			end
		end
	elseif tool == "Place" and kind and not hooks.Inspecting() then
		local found = spots or CaveMath.Spots(shape, dug(), list, id, kind)
		spots = found
		local hangs = BuildingConfig[kind].Hangs
		for _, plot in found do
			local column, row = Cave.At(shape, plot)
			dot(at(column - 0.5, if hangs then row - 0.2 else row - 0.85, UiConfig.ThingDepth), 9, Theme.Leaf, 0.15)
		end
	end
	view.SetDots(dots)

	-- The ring: around the cell, and wider than the thumb that hides it
	local under = if tool == "Place" then nil elseif held and held.Painting then held.Point else nil
	if under and held and held.Touch then
		view.SetRing(under, math.max(cellSize * 1.2, 58), Theme.Honey)
	elseif cursor and tool ~= "Place" then
		local may = if tool == "Dig" then Cave.CanDig else Cave.CanFill
		local good = holding or held ~= nil or may(shape, dug(), list, id, cursor)
		view.SetRing(middleOf(cursor), cellSize * 1.05, if good then Theme.Honey else Theme.Stone)
	else
		view.SetRing(nil, 0, Theme.Honey)
	end

	-- The thing in hand
	local found = if hooks.Inspecting() then nil else judge()
	if found and kind then
		local left, right, bottom, top = Cave.Footprint(shape, kind, found.Spot.Plot)
		local a = at(left - 1, bottom - 1, UiConfig.ThingDepth)
		local b = at(right, top, UiConfig.ThingDepth)
		local good = found.Spot.Fits and found.Problem == nil
		local canDig = found.Spot.Dig ~= nil and found.Problem == nil
		view.SetFootprint({
			Low = a:Min(b),
			High = a:Max(b),
			Good = good,
			Text = if good then nil elseif canDig then "Too much rock here." else found.Problem or found.Spot.Reason,
			DigOut = if canDig and not (held and held.Moved) then "Dig it out" else nil,
		})
		if good and #state.Buildings == 0 and held == nil and Screen.Input() ~= "Gamepad" and cursor == nil then
			pressed = time % 1.4 > 0.9
			handAt = (a + b) / 2
		end
	else
		view.SetFootprint(nil)
	end
	view.SetHand(handAt, pressed)
end

function CaveController.Step(state: TownState)
	local time = os.clock()
	local id = district
	if id == nil then
		return
	end
	local at = pointer
	if at and tool ~= "Place" and not at.Painting and time - at.Time > UiConfig.StrokeSeconds then
		begin(at)
	end
	if heldKey and time > repeatAt then
		repeatAt = time + UiConfig.KeyRepeat
		moveCursor(heldDirection)
	elseif push ~= Vector2.zero and time > repeatAt then
		repeatAt = time + UiConfig.KeyRepeat / math.clamp(push.Magnitude, 0.5, 1)
		moveCursor(
			if math.abs(push.X) > math.abs(push.Y)
				then Vector2.new(math.sign(push.X), 0)
				else Vector2.new(0, math.sign(push.Y))
		)
	end
	local camera = workspace.CurrentCamera
	local host: Model? = controllers.TownStore.MyHost()
	local deck = if host then Body.DeckCFrame(host, id) else nil
	if camera and host and deck and layout then
		draw(state, camera, host, deck)
	end
end

-- BuildController hands over its screen before anything else happens.
function CaveController.Attach(newMount: Screen.Mount, newHooks: Hooks)
	mount, hooks = newMount, newHooks
	view = CaveView.new(newMount.Root, {
		Tool = CaveController.SetTool,
		Undo = undo,
		DigOut = digOut,
	})
end

local function onEvent(townId: number, event: Types.TownEvent)
	local where = event.District
	if townId ~= player.UserId or where == nil or Cave.Shape(where) == nil then
		return
	end
	if event.Kind == "Dug" and event.Cells then
		strokes.Heard(where, event.Cells, event.Amount == 1)
		controllers.TownStore.SetDug(where, strokes.Dug(where))
		refresh()
	elseif event.Kind == "Secret" then
		local found = SECRETS[event.Id or ""]
		Feel.Buzz("Place")
		local camera, cell = workspace.CurrentCamera, event.Amount
		local host: Model? = controllers.TownStore.MyHost()
		local deck = if host then Body.DeckCFrame(host, where) else nil
		if found and cell and where == district and camera and host and deck then
			local column, row = Cave.At(shape, cell)
			local text = event.Text
			view.Pop(
				project(deck, Body.Scale(host), camera, column - 0.5, row - 0.5, frontOf(where)),
				found.Icon,
				if text and #text <= 14 then text else found.Text
			)
		end
	end
end

function CaveController:Init(loaded: { [string]: any })
	controllers = loaded
	strokes = CaveStrokes.new({
		Send = function(where, cells, fill)
			Remotes.FireServer("Dig", where, cells, fill)
		end,
		Show = function(where, cells, fill)
			controllers.TownStore.SetDug(where, strokes.Dug(where))
			local crumble = controllers.TownRenderer and controllers.TownRenderer.Crumble
			if crumble then
				crumble(where, cells, fill)
			end
		end,
		Lost = function()
			play("Undo", 0.6)
			if district then
				hooks.Refuse("That didn't go through. Try again.")
				CaveController.Refresh()
			end
		end,
	})
	controllers.TownStore.Predict = strokes.Meet
end

function CaveController:Start()
	-- Also after building mode was closed: the last stroke still has to get there
	RunService:BindToRenderStep("TownDig", Enum.RenderPriority.Camera.Value + 1, function()
		strokes.Step()
	end)
	controllers.TownStore.Event:Connect(onEvent)
	UserInputService.WindowFocusReleased:Connect(function()
		if district then
			release()
			table.clear(fingers)
			pinching = false
			heldKey, push = nil, Vector2.zero
		end
	end)
end

return CaveController
