--!strict
-- Building mode of the kingdom, for fingers, mouse, keys and gamepads. The golem sits down and the camera glides to one of
-- the ten grids. There one either paints (rock, roads, water, walls), or has a building in hand that is moved, turned and
-- set down, or looks at what stands there. Everything shows at once and is checked by the server afterwards.
--
-- What is on screen follows from a few variables: `mapOpen`, `inspecting`, `tool` and `held`, in this order; see modeNow.
-- Texts and numbers come from Ui/CityFeed and CityWords, geometry from Ui/CityMath, strokes from Ui/CityStrokes, the
-- picture from Ui/CityBuildView and CityMarks.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local CityConfig = require(Shared.Config.CityConfig)
local CityUiConfig = require(Shared.Config.CityUiConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local KingdomRequestConfig = require(Shared.Config.KingdomRequestConfig)
local KingdomSim = require(Shared.Sim.KingdomSim)
local KingdomTypes = require(Shared.KingdomTypes)
local RemoteConfig = require(Shared.Config.RemoteConfig)
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Util.Signal)
local TownConfig = require(Shared.Config.TownConfig)
local UiConfig = require(Shared.Config.UiConfig)

local Ui = script.Parent.Parent:WaitForChild("Ui")
local CityBuildView = require(Ui.CityBuildView)
local CityFeed = require(Ui.CityFeed)
local CityLayout = require(Ui.CityLayout)
local CityMarks = require(Ui.CityMarks)
local CityMath = require(Ui.CityMath)
local CityStrokes = require(Ui.CityStrokes)
local CityWords = require(Ui.CityWords)
local Feel = require(Ui.Feel)
local Screen = require(Ui.Screen)
local Theme = require(Ui.Theme)
local ViewMath = require(Ui.ViewMath)

type State = KingdomTypes.KingdomState
type Building = KingdomTypes.Building
type GridId = KingdomTypes.GridId
type Tool = CityBuildView.Tool

local CityController = {
	Priority = 40,
	Opened = Signal.new(),
	Closed = Signal.new(),
	Relaid = Signal.new(), -- the screen while building looks different now, see Layout
}

type Pending = { Key: number, Kind: string, Grid: GridId, Plot: number, Turn: number, SentAt: number? }
type Pointer = {
	Input: InputObject,
	Touch: boolean,
	From: Vector2, -- layout pixels
	Point: Vector2,
	Time: number,
	At: Vector2?, -- the last place painted, in cells
	Painting: boolean,
	Moved: boolean,
}
type Verdict = { Spot: CityMath.Spot, Problem: string? }

local STEP_NAME = "KingdomBuild"
local BUILD = RemoteConfig.Build
local WINDOW, MAX_CALLS = (BUILD.WindowSeconds or 2) + 0.2, (BUILD.MaxCalls or 8) - 1
local TOGGLE_REST = 0.5 -- keeps Sit well inside its rate limit
local SECRETS: { [string]: { Icon: string, Text: string } } = {
	Ore = { Icon = "Ore", Text = "Ore!" },
	Spring = { Icon = "Water", Text = "A spring!" },
	Timber = { Icon = "Wood", Text = "Old wood!" },
	Crystal = { Icon = "Gems", Text = "A crystal!" },
	Fossil = { Icon = "Fossil", Text = "A fossil!" },
}

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local view: any = nil
local marks: any = nil
local mount: Screen.Mount
local layout: CityLayout.Build? = nil
local canvas = { W = 0, H = 0, Input = "Touch" :: Screen.Input }
local strokes: any = nil
local playerControls: any = nil

local isOpen = false
local lastToggle = -math.huge
local grid: GridId = "Chest"
local tool: Tool = "Place"
local group: CityWords.Group = "Homes"
local held: string? = nil
local turn, turned = 0, false -- `turned` by the player, so the nearest road no longer decides
local inspecting: number? = nil -- building id
local confirmUntil = 0
local mapOpen = false
local focused: string? = nil -- the card a stick or key is on
local area: "Cards" | "Land" = "Land" -- what the stick or the arrow keys moved last

local pending: { Pending } = {}
local pendingKey = 0
local sent: { number } = {} -- times of the last Build calls

local pointer: Pointer? = nil
local fingers: { [InputObject]: boolean } = {}
local pinching = false -- until every finger is up
local cursor: number? = nil -- the cell under the mouse, the stick's cursor, or where a thing was last pointed at
local holding = false -- a key paints
local heldKey: Enum.KeyCode? = nil
local heldDirection = Vector2.zero
local push = Vector2.zero
local repeatAt = 0
local lastStroke = -math.huge
local hintFor: number? = nil -- the request a way was worked out for
local followed: number? = nil -- the request last seen

-- Worked out again only after `forget`: when the land, the buildings, the stores or the thing in hand changed
local futureKept: State? = nil
local goalKept: CityWords.Goal? = nil
local goalKnown = false
local verdict: Verdict? = nil
local verdictFor: string? = nil
local ownKept: { Kind: string, Spot: CityMath.Spot? }? = nil
local edge: { number }? = nil
local range: { number }? = nil
local wayKept: { number }? = nil
local marked: { { Building: Building, Look: CityMarks.Look } } = {}
local shownGhost = false

local function play(name: string, loudness: number?)
	if controllers.SoundController then
		controllers.SoundController.Play(name, loudness)
	end
end

local function toast(text: string, tone: string)
	if controllers.HudController then
		controllers.HudController.Toast(text, tone)
	end
end

local function refuse(reason: string)
	toast(reason, "Bad")
	play("No")
end

local function mine(): State?
	return controllers.TownStore.Mine()
end

local function hostNow(): Model?
	return controllers.TownStore.MyHost()
end

local function isCave(id: GridId): boolean
	return GridConfig.Grids[id].Kind == "Cave"
end

local function isTouch(): boolean
	return Screen.Input() == "Touch"
end

-- The kingdom ahead of the server -----------------------------------------------------------------

local function forget()
	futureKept, goalKnown, verdictFor, ownKept, edge, range, wayKept = nil, false, nil, nil, nil, nil, nil
end

-- The kingdom as it will be once everything still on its way has arrived. The land in TownStore has the strokes already.
local function future(): State?
	local state = mine()
	if state == nil then
		return nil
	end
	local kept = futureKept
	if kept then
		return kept
	end
	local copy = table.clone(state)
	copy.Goods, copy.Buildings = table.clone(state.Goods), table.clone(state.Buildings)
	local function pay(cost: { [string]: number }, times: number)
		for good, amount in cost do
			copy.Goods[good] = (copy.Goods[good] or 0) - amount * times
		end
	end
	for _, name in { "Road", "Wall" } :: { KingdomTypes.Tool } do
		pay(KingdomSim.PaintCost(name), strokes.Unpaid(name))
	end
	for _, entry in pending do
		local cost, coins = KingdomSim.CostOf(state, entry.Kind)
		pay(cost, 1)
		copy.Coins -= coins
		table.insert(copy.Buildings, {
			Id = entry.Key,
			Kind = entry.Kind,
			Grid = entry.Grid,
			Plot = entry.Plot,
			Turn = entry.Turn,
			Level = 1,
			Health = 1,
			Progress = 0,
			Work = 0,
		})
	end
	futureKept = copy
	return copy
end

local function goalNow(): CityWords.Goal?
	if not goalKnown then
		local state = mine()
		goalKept = if state and state.Request
			then CityWords.Goal(state, KingdomRequestConfig[state.Request.Kind])
			else nil
		goalKnown = true
	end
	return goalKept
end

-- Whether a stroke of so many cells is paid for. The strokes on the way are in `count` already.
local function afford(name: KingdomTypes.Tool, count: number): (boolean, string?)
	local state = mine()
	local cost = KingdomSim.PaintCost(name)
	if state == nil or next(cost) == nil then
		return true, nil
	end
	local missing = CityWords.Missing(CityWords.Cost(state, CityWords.StrokeCost(cost, count), 0))
	return missing == nil, missing
end

local function dropPending(entry: Pending)
	local index = table.find(pending, entry)
	if index then
		table.remove(pending, index)
	end
	controllers.StageController.Patch({ Removed = { entry.Key } })
	forget()
end

-- Between the screen and the land ------------------------------------------------------------------

local base: CFrame? = nil -- the body part of the grid in view, this frame
local scale = 1

local function measure(): boolean
	local host = hostNow()
	if host == nil then
		base = nil
		return false
	end
	scale = Body.Scale(host)
	base = CityMath.Base(host, grid, scale)
	return base ~= nil
end

-- What a point on the screen lies on, in cells from the outer corner of cell 1.
local function pointOn(point: Vector2, inside: boolean): Vector2?
	local camera, frame = workspace.CurrentCamera, base
	if camera == nil or frame == nil then
		return nil
	end
	local screen = mount.ToScreen(point)
	local ray = camera:ScreenPointToRay(screen.X, screen.Y)
	return CityMath.Hit(
		grid,
		frame:PointToObjectSpace(ray.Origin) / scale,
		frame:VectorToObjectSpace(ray.Direction),
		inside
	)
end

local function byteAt(cell: number): number
	local state = mine()
	return if state then string.byte(state.Land[grid].Cells, cell) or 0 else 0
end

-- The cell a finger means: the rock it lies on, or the place in the hollow behind.
local function cellUnder(point: Vector2): number?
	local at = pointOn(point, false)
	local cell = if at then CityMath.CellAt(grid, at) else nil
	if cell == nil or not isCave(grid) or byteAt(cell) ~= 49 then
		return cell
	end
	local deep = pointOn(point, true)
	local behind = if deep then CityMath.CellAt(grid, deep) else nil
	return if behind and byteAt(behind) == 49 then behind else cell
end

local function buildingUnder(point: Vector2): Building?
	local state, host, camera = mine(), hostNow(), workspace.CurrentCamera
	if state == nil then
		return nil
	end
	local renderer = controllers.StageController.Renderer
	if renderer and host and camera then
		local screen = mount.ToScreen(point)
		local id, _, building = renderer.Pick(camera:ScreenPointToRay(screen.X, screen.Y), host)
		if id == grid and building then
			return CityWords.Building(state, building)
		end
	end
	local cell = cellUnder(point)
	return if cell then Grid.BuildingAt(grid, state.Buildings, cell) else nil
end

local function project(place: Vector3): Vector2?
	local camera, frame = workspace.CurrentCamera, base
	if camera == nil or frame == nil then
		return nil
	end
	local seen = camera:WorldToScreenPoint(frame * (place * scale))
	return if seen.Z > 0 then mount.ToLayout(Vector2.new(seen.X, seen.Y)) else nil
end

-- The middle of a cell on the screen: on the rock's face, or on the ground.
local function middleOf(cell: number): Vector2?
	local place = Grid.Place(grid, cell)
	if isCave(grid) then
		place = Vector3.new(place.X, place.Y + GridConfig.Cell / 2, CityMath.Front(grid))
	end
	return project(place)
end

-- What is on screen --------------------------------------------------------------------------------

local function modeNow(): CityBuildView.Mode
	return if mapOpen
		then "Map"
		elseif inspecting then "Building"
		elseif tool ~= "Place" then "Paint"
		elseif held then "Hold"
		else "Cards"
end

local function ownSpot(state: State, kind: string): CityMath.Spot?
	local kept = ownKept
	if kept and kept.Kind == kind then
		return kept.Spot
	end
	local plot, face, cells = Grid.FindRoom(state, grid, kind)
	local spot: CityMath.Spot? = nil
	if plot then
		-- On a deck the cells are the road to its door, and it can stand there without
		local rock = isCave(grid) and #cells > 0
		spot = {
			Plot = plot,
			Turn = face,
			Fits = not rock,
			Reason = if rock then "It needs a bigger room." else nil,
			Dig = if rock then cells else nil,
		}
	end
	ownKept = { Kind = kind, Spot = spot }
	return spot
end

-- Where the thing in hand would go, and what is wrong with that.
local function judge(): Verdict?
	local state, kind = future(), held
	if state == nil or kind == nil or tool ~= "Place" then
		return nil
	end
	local key = `{kind} {cursor} {turn} {turned}`
	if key == verdictFor then
		return verdict
	end
	verdictFor = key
	local spot = if cursor then CityMath.Snap(state, grid, kind, cursor, turn, turned) else ownSpot(state, kind)
	if spot == nil then
		verdict = nil
		return nil
	end
	if cursor == nil and turned then
		spot = table.clone(spot)
		spot.Turn = turn
		local fits, reason = Grid.Fits(state, grid, kind, spot.Plot, turn)
		spot.Fits, spot.Reason = fits, reason
	end
	verdict = {
		Spot = spot,
		Problem = CityWords.PlaceReason(kind, grid) or CityWords.Blocked(state, kind) or (if spot.Fits or spot.Dig
			then nil
			else spot.Reason or "That doesn't fit there."),
	}
	return verdict
end

local function showHeader(state: State)
	local goal = goalNow()
	view.SetHeader(
		GridConfig.Grids[grid].Name,
		if goal then goal.Text else GridConfig.Grids[grid].Hint,
		if goal then goal.Share else nil,
		if goal then goal.Counted else nil
	)
	view.SetGoods(CityWords.Bar(state, if layout then layout.GoodsShown else 4, CityController.Focus()))
end

local function showPaint(state: State)
	local stroke: CityStrokes.Stroke? = strokes.Current()
	view.SetPaint(
		CityFeed.Paint(
			state,
			tool :: KingdomTypes.Tool,
			if stroke then #stroke.Cells else 0,
			if stroke then stroke.Reason else nil,
			isTouch()
		)
	)
end

local function statusOf(found: Verdict?, kind: string): (string, boolean)
	local input = Screen.Input()
	if found == nil then
		return "No room left here. Try another part of you.", false
	elseif found.Problem then
		return found.Problem, false
	elseif not found.Spot.Fits then
		return `The {CityConfig[kind].Name} needs a bigger room.`, false
	end
	local fine = if input == "Touch"
		then "Tap where it goes, then build."
		elseif input == "Keys" then "Click where it goes."
		else "Move it, then press A."
	return fine, true
end

local function showHold(state: State, kind: string)
	local found = judge()
	local text, good = statusOf(found, kind)
	view.SetHold({
		Card = CityFeed.Card(state, kind, grid, nil),
		Status = text,
		Good = good,
		CanTurn = not isCave(grid),
		CanPlace = good or (found ~= nil and found.Problem == nil and found.Spot.Dig ~= nil),
		Keys = Screen.Input() == "Keys",
	})
end

-- Signs over buildings that need the player. Few of them, so the list is made once and only its places change.
local function gatherMarks(state: State)
	table.clear(marked)
	local selected = if inspecting then CityWords.Building(state, inspecting) else nil
	local near: { [number]: number }? = nil
	if selected and selected.Progress >= 1 then
		local config = CityConfig[selected.Kind]
		if config.Serves and config.Range then
			near = Grid.Near(state, selected.Id, config.Range)
		end
	end
	for _, building in state.Buildings do
		if building.Grid == grid and building.Progress >= 1 and building.Id ~= inspecting then
			local look: CityMarks.Look? = nil
			if near then
				look = if near[building.Id] and building.Kind == "House" then "Focus" else nil
			elseif building.Health < TownConfig.BrokenBelow then
				look = "Broken"
			elseif building.Lacks == "Road" then
				look = "Road"
			elseif building.Kind == "House" and (building.Rise or 0) >= 1 then
				look = "Rise"
			end
			if look then
				table.insert(marked, { Building = building, Look = look })
			end
		end
	end
end

local function refresh()
	local state = future()
	if not isOpen or state == nil or layout == nil then
		return
	end
	if inspecting and CityWords.Building(state, inspecting) == nil then
		inspecting = nil
	end
	if not state.Open[grid] then
		grid = "Chest"
	end
	local mode = modeNow()
	local goal = goalNow()
	view.SetMode(mode)
	view.SetTools(CityWords.Tools(state, grid), tool, strokes.CanUndo(grid))
	view.SetPlaces(CityFeed.Places(state, goal), grid)
	showHeader(state)
	if mode == "Cards" then
		local wanted = if goal then goal.Kind else nil
		view.SetCards(
			CityFeed.Cards(state, group, grid, wanted),
			group,
			CityWords.OpenGroups(state),
			if wanted then CityConfig[wanted].Group else nil
		)
	elseif mode == "Hold" and held then
		showHold(state, held)
	elseif mode == "Paint" then
		showPaint(state)
	elseif mode == "Building" and inspecting then
		local building = CityWords.Building(state, inspecting) :: Building
		view.SetBuilding(
			CityFeed.Inspect(state, building, CityFeed.RepairWood(state, building), os.clock() < confirmUntil)
		)
	end
	gatherMarks(state)
	-- One finger moves the view while there is nothing in hand
	controllers.CameraController.SetPainting(mode == "Paint" or mode == "Hold")
end

-- Doing --------------------------------------------------------------------------------------------

-- further down
local setGrid: (id: GridId) -> ()
local relayout: () -> ()

local function onPainted(count: number)
	if count > 0 then
		play(if tool == "Dig" then "Dig" else "Fill", math.clamp(count / UiConfig.DugSoundCells, 0.5, 1))
		Feel.Buzz("Dig")
		forget()
	end
	local state = future()
	if state then
		showPaint(state)
		showHeader(state)
	end
end

local function paint(cells: { number })
	local state = future()
	if state and #cells > 0 then
		onPainted(strokes.Paint(cells, state))
	end
end

local function paintTo(at: Pointer, point: Vector2)
	local current = layout
	if current == nil then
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
		at.At = nil
		return
	end
	local start = at.At or pointOn(from, false)
	local goal = pointOn(to, false)
	if start and goal then
		paint(CityMath.Line(grid, start, goal))
	end
	at.At = if to == point then goal else nil -- it left the picture and may come back somewhere else
end

local function begin(at: Pointer)
	at.Painting = true
	strokes.Begin(grid, tool)
	local point = at.Point
	at.Point = at.From
	paintTo(at, at.From)
	at.Point = at.From
	paintTo(at, point)
	at.Point = point
end

local function inspect(building: Building)
	if building.Id <= 0 then
		return -- the server has not said yes yet
	end
	inspecting, confirmUntil, mapOpen = building.Id, 0, false
	range = nil
	play("Pick")
	refresh()
	-- Some have a sheet of their own; the card with mending and taking down waits under it
	local sheet = CityWords.SheetOf(building)
	local hud: any = controllers.HudController
	if sheet and hud then
		hud.OpenPlace(sheet)
	end
end

local function closeInspect()
	inspecting = nil
	range = nil
	refresh()
end

-- What a finished stroke leads to: a word when nothing could change.
local function finish(tappedAt: Vector2?)
	local stroke: CityStrokes.Stroke? = strokes.End()
	if stroke == nil then
		return
	end
	lastStroke = os.clock()
	if #stroke.Cells == 0 then
		local building = if tappedAt then buildingUnder(tappedAt) else nil
		if building then
			inspect(building)
			return
		elseif stroke.Reason then
			refuse(stroke.Reason)
		end
	end
	forget()
	refresh()
end

local function release()
	if pointer or holding then
		pointer, holding = nil, false
		finish()
	end
end

local function setTool(new: Tool)
	release()
	mapOpen, inspecting = false, nil
	if new == "Place" and tool == "Place" then
		held = nil -- from the thing in hand back to the cards
	end
	tool = new
	cursor = if isTouch() then nil else cursor
	if new ~= "Place" then
		held = nil
	end
	play("Pick")
	forget()
	refresh()
end

-- Sets the thing in hand down where the ghost stands.
local function build(found: Verdict)
	local kind = held :: string
	pendingKey -= 1
	local entry: Pending =
		{ Key = pendingKey, Kind = kind, Grid = grid, Plot = found.Spot.Plot, Turn = found.Spot.Turn }
	table.insert(pending, entry)
	forget()
	controllers.StageController.Patch({
		Buildings = {
			{
				Id = entry.Key,
				Kind = kind,
				Grid = grid,
				Plot = entry.Plot,
				Turn = entry.Turn,
				Level = 1,
				Health = 1,
				Progress = 0.02,
				Work = 0,
			},
		},
	})
	play("Place")
	Feel.Buzz("Place")
	cursor = if isTouch() then nil else cursor
	-- Homes and small things come in rows; of the others one is usually what was wanted
	local state = future()
	local again = CityConfig[kind].Group == "Homes" or CityConfig[kind].Group == "Small"
	if not again or state == nil or CityWords.Blocked(state, kind) or judge() == nil then
		held = nil
	end
	refresh()
end

-- Digs away what is in the way, and puts the thing there.
local function digOut()
	local found, state = judge(), future()
	if found == nil or found.Spot.Dig == nil or found.Problem or state == nil then
		return
	end
	local cells = found.Spot.Dig :: { number }
	local count = strokes.Carve(grid, cells, "Dig", state)
	lastStroke = os.clock()
	play("Dig")
	Feel.Buzz("Place")
	forget()
	if count == #cells then
		build({ Spot = { Plot = found.Spot.Plot, Turn = found.Spot.Turn, Fits = true } })
	else
		refresh()
	end
end

local function place()
	local found = judge()
	if found == nil then
		refuse("No room left here. Try another part of you.")
	elseif found.Problem then
		refuse(found.Problem)
	elseif found.Spot.Fits then
		build(found)
	else
		digOut()
	end
end

local function turnHeld()
	if held and not isCave(grid) then
		local found = judge()
		turn = ((if found then found.Spot.Turn else turn) + 1) % 4
		-- It turns where it stands, also when nobody pointed there
		cursor = cursor or (if found then found.Spot.Plot else nil)
		turned = true
		play("Pick")
		Feel.Buzz("Tap")
		forget()
		refresh()
	end
end

local function hold(kind: string?)
	held, turn, turned = kind, 0, false
	cursor = if isTouch() then nil else cursor
	if kind then
		tool = "Place"
		group = CityConfig[kind].Group
		area = "Land"
		inspecting, mapOpen = nil, false
		view.FocusCard(nil)
	end
	forget()
end

-- Another open part of the golem where a kind can stand, the one with room first.
local function gridFor(state: State, kind: string): GridId?
	local any: GridId? = nil
	for _, id in CityWords.GridOrder do
		if state.Open[id] and CityWords.PlaceReason(kind, id) == nil then
			any = if any then any else id :: GridId
			if Grid.FindRoom(state, id, kind) then
				return id
			end
		end
	end
	return any
end

local function pick(kind: string)
	local state = future()
	if state == nil then
		return
	end
	local reason = CityWords.Blocked(state, kind)
	if reason then
		refuse(reason)
		return
	end
	play("Pick")
	Feel.Buzz("Tap")
	local elsewhere = CityWords.PlaceReason(kind, grid)
	hold(kind)
	if elsewhere then
		local where = gridFor(state, kind)
		if where == nil then
			hold(nil)
			refuse(elsewhere)
			return
		end
		toast(`{elsewhere} Here is a good place!`, "Info")
		setGrid(where)
	else
		refresh()
	end
end

local function undo()
	release()
	local state = future()
	local count = if state then strokes.Undo(grid, state) else 0
	if count > 0 then
		play("Undo")
		Feel.Buzz("Tap")
	else
		refuse("Nothing to undo.")
	end
	lastStroke = os.clock()
	forget()
	refresh()
end

local function repair()
	local state = mine()
	local building = if state and inspecting then CityWords.Building(state, inspecting) else nil
	local cost = if state and building then CityFeed.RepairWood(state, building) else nil
	if state == nil or building == nil or cost == nil then
		return
	end
	local missing = CityWords.Missing(CityWords.Cost(state, { Wood = cost }, 0))
	if missing then
		refuse(missing)
		return
	end
	Remotes.FireServer("Repair", building.Id)
	Feel.Buzz("Place")
end

local function rise()
	local state = mine()
	local building = if state and inspecting then CityWords.Building(state, inspecting) else nil
	local info = if state and building then CityWords.Rise(state, building) else nil
	if building == nil or info == nil then
		return
	elseif not info.Can then
		refuse(info.Text)
		return
	end
	Remotes.FireServer("Rise", building.Id)
	play("Place")
	Feel.Buzz("Place")
end

local function remove()
	local id = inspecting
	if id == nil then
		return
	elseif os.clock() >= confirmUntil then
		confirmUntil = os.clock() + UiConfig.ConfirmSeconds
		task.delay(UiConfig.ConfirmSeconds + 0.05, refresh)
		refresh()
		return
	end
	confirmUntil = 0
	Remotes.FireServer("Remove", id)
	play("Removed")
	closeInspect()
end

-- Going from part to part ----------------------------------------------------------------------------

function relayout()
	if canvas.W <= 0 then
		return
	end
	local new = CityLayout.Build(canvas.W, canvas.H)
	layout = new
	view.Apply(new, canvas.Input)
	marks.Apply(new.Free, canvas.Input)
	if isOpen then
		local free = new.Free
		controllers.CameraController.SetFree(
			mount.ToScreen(Vector2.new(free.X + free.W / 2, free.Y + free.H / 2)) + GuiService:GetGuiInset(),
			Vector2.new(free.W, free.H) * mount.Scale
		)
	end
	CityController.Relaid:Fire()
end

function setGrid(id: GridId)
	release()
	grid = id
	cursor, inspecting, mapOpen, turned = nil, nil, false, false
	local state = mine()
	if state and tool ~= "Place" and not table.find(CityWords.Tools(state, id), tool) then
		-- From rock to open land the brush changes with the ground
		tool = if isCave(id) then "Dig" else "Road"
	end
	if held and CityWords.PlaceReason(held, id) then
		held = nil
	end
	marks.Clear()
	forget()
	controllers.StageController.SetFocus(id)
	controllers.CameraController.FocusDistrict(id)
	refresh()
end

local function stepGrid(direction: number)
	local state = mine()
	if state == nil then
		return
	end
	local order = CityWords.GridOrder
	local index = table.find(order, grid) or 1
	for _ = 1, #order do
		index = (index - 1 + direction) % #order + 1
		if state.Open[order[index]] then
			break
		end
	end
	play("Pick")
	if order[index] ~= grid then
		setGrid(order[index])
	end
end

local function go(id: string)
	local state = mine()
	if state and not state.Open[id :: GridId] then
		refuse(`{GridConfig.Grids[id :: GridId].Name} opens at {GridConfig.Grids[id :: GridId].People} people.`)
	else
		play("Pick")
		setGrid(id :: GridId)
	end
end

-- What a request asks for goes into the hand, wherever that is.
local function takeUp(goal: CityWords.Goal)
	local state = future()
	local where: GridId = if goal.Grid then goal.Grid else grid
	if state == nil then
		return
	end
	if goal.Building then
		held, tool, inspecting = nil, "Place", nil
	elseif goal.Tool then
		held, tool = nil, goal.Tool :: Tool
	elseif goal.Kind then
		if CityWords.Blocked(state, goal.Kind) == nil then
			hold(goal.Kind)
		else
			held, tool = nil, "Place"
			group = CityConfig[goal.Kind].Group
		end
	end
	setGrid(where)
	if goal.Building then
		inspecting = goal.Building
		refresh()
	end
	if goal.Cell then
		local _, half = CityMath.Middle(where)
		local column, row = Grid.At(where, goal.Cell)
		controllers.CameraController.Show(
			Vector2.new((column - 0.5) * GridConfig.Cell - half.X, (row - 0.5) * GridConfig.Cell - half.Y)
		)
	end
end

-- Every frame ----------------------------------------------------------------------------------------

local function send()
	local time = os.clock()
	while sent[1] and time - sent[1] > WINDOW do
		table.remove(sent, 1)
	end
	for index = 1, #pending do
		local entry = pending[index]
		if entry == nil then
			break
		end
		local at = entry.SentAt
		if at == nil then
			-- Its room has to be dug first; and a very fast thumb waits its turn instead of being dropped by the limit
			if strokes.Busy() or #sent >= MAX_CALLS then
				break
			end
			entry.SentAt = time
			table.insert(sent, time)
			Remotes.FireServer("Build", entry.Kind, entry.Grid, entry.Plot, entry.Turn)
		elseif time - at > UiConfig.PendingSeconds then
			dropPending(entry)
			refuse("That didn't go through. Try again.")
			refresh()
			break
		end
	end
end

local function within(point: Vector2, where: CityLayout.Rect): boolean
	return point.X > where.X and point.X < where.X + where.W and point.Y > where.Y and point.Y < where.Y + where.H
end

local dots: { CityMarks.Dot } = {}
local dotPool: { CityMarks.Dot } = {}
local function dot(point: Vector2?, size: number, color: Color3, transparency: number)
	if point == nil or layout == nil or not within(point, layout.Free) then
		return
	end
	local index = #dots + 1
	local entry = dotPool[index]
	if entry == nil then
		entry = { Position = point, Size = size, Color = color, Transparency = transparency }
		dotPool[index] = entry
	end
	entry.Position, entry.Size, entry.Color, entry.Transparency = point, size, color, transparency
	dots[index] = entry
end

-- The cells the hand shows: a room or a way that was asked for and is not there yet.
local function hintCells(state: State): { number }?
	if pointer or holding or os.clock() - lastStroke < UiConfig.HintRestSeconds then
		return nil
	end
	local goal, request = goalNow(), state.Request
	if goal == nil or request == nil or goal.Tool ~= tool or (goal.Grid and goal.Grid ~= grid) then
		return nil
	end
	if wayKept and hintFor == request.Id then
		return wayKept
	end
	hintFor = request.Id
	local cells: { number } = {}
	if goal.Cell then
		cells = CityMath.WayTo(state, grid, goal.Cell)
	elseif tool == "Dig" then
		local _, _, room = Grid.FindRoom(state, grid, "House")
		cells = room
	end
	wayKept = cells
	return cells
end

local function drawPaint(state: State, time: number)
	local still = GuiService.ReducedMotionEnabled
	local at = pointer
	local handAt: Vector2?, pressed = nil, false
	if tool == "Dig" then
		local cells = edge or CityMath.Edge(state, grid)
		edge = cells
		local near = if at then at.Point elseif cursor then middleOf(cursor) else nil
		for _, cell in cells do
			local point = middleOf(cell)
			local far = if near and point then math.clamp((point - near).Magnitude / 90, 0, 1) else 1
			dot(point, 7 - far * 2, Theme.OnColor, 0.2 + far * 0.4)
		end
		local stroke: CityStrokes.Stroke? = strokes.Current()
		if stroke then
			for _, cell in stroke.Waiting do
				dot(middleOf(cell), 11, Theme.Honey, 0.2)
			end
		end
	end
	local cells = hintCells(state)
	if cells and #cells > 0 then
		local breath = if still then 0 else 0.12 * math.sin(time * 4)
		for _, cell in cells do
			dot(middleOf(cell), 11, Theme.Honey, 0.3 + breath)
		end
		if Screen.Input() ~= "Gamepad" then
			-- Down, over the cells and up again
			local along = (time % (UiConfig.HintStrokeSeconds + 0.7)) / UiConfig.HintStrokeSeconds
			pressed = along < 1
			local step = 1 + math.min(along, 1) * (#cells - 1)
			local before, after =
				middleOf(cells[math.floor(step)]), middleOf(cells[math.min(#cells, math.floor(step) + 1)])
			handAt = if before and after then before:Lerp(after, step % 1) else nil
		end
	end
	marks.SetHand(handAt, pressed)
	-- The ring: around the cell, and wider than the thumb that hides it
	if at and at.Painting and at.Touch then
		marks.SetRing(at.Point, 58, Theme.Honey)
	elseif cursor then
		local here = middleOf(cursor)
		local column = Grid.At(grid, cursor)
		local beside = middleOf(if column > 1 then cursor - 1 else cursor + 1)
		local size = if here and beside then math.max(14, (here - beside).Magnitude * 1.05) else 24
		local good = holding or at ~= nil or (Grid.CanPaint(state, grid, cursor, tool :: KingdomTypes.Tool))
		marks.SetRing(here, size, if good then Theme.Honey else Theme.Stone)
	else
		marks.SetRing(nil, 0, Theme.Honey)
	end
end

-- The corners of a building on the screen.
local function cornersOf(kind: string, plot: number, face: number): (Vector2?, Vector2?)
	local bounds = CityMath.Bounds(grid, kind, plot, face)
	local cell = GridConfig.Cell
	local columns = GridConfig.Grids[grid].Columns
	local low: Vector2?, high: Vector2? = nil, nil
	for corner = 0, 7 do
		local x = GridConfig.Grids[grid].Center.X
			+ ((if corner % 2 == 0 then bounds.Left - 1 else bounds.Right) - columns / 2) * cell
		local point: Vector2?
		if isCave(grid) then
			local y = GridConfig.Grids[grid].Center.Y
				+ (if corner // 2 % 2 == 0 then bounds.Bottom - 1 else bounds.Top) * cell
			point = project(Vector3.new(x, y, GridConfig.Grids[grid].Center.Z))
		else
			local ground = Grid.Place(grid, plot)
			local deep = (if corner // 2 % 2 == 0 then bounds.Bottom - 0.5 else bounds.Top + 0.5)
				- (bounds.Bottom + bounds.Top) / 2
			local z = ground.Z + deep * cell
			local y = ground.Y + (if corner >= 4 then CityConfig[kind].Fit.H * cell else 0)
			point = project(Vector3.new(x, y, z))
		end
		if point then
			low = if low then low:Min(point) else point
			high = if high then high:Max(point) else point
		end
	end
	return low, high
end

local function drawHold(state: State, host: Model, time: number)
	local kind = held :: string
	local found = judge()
	marks.SetRing(nil, 0, Theme.Honey)
	local renderer = controllers.StageController.Renderer
	if found == nil then
		marks.SetFootprint(nil)
		marks.SetHand(nil, false)
		if renderer and shownGhost then
			renderer.ClearGhost()
			shownGhost = false
		end
		return
	end
	local spot = found.Spot
	local good = spot.Fits and found.Problem == nil
	if renderer then
		renderer.Ghost(host, kind, grid, spot.Plot, spot.Turn, good)
		shownGhost = true
	end
	local config = CityConfig[kind]
	if config.Serves and config.Range then
		local cells: { number } = range or CityMath.Range(state, grid, kind, spot.Plot, spot.Turn, config.Range)
		range = cells
		for index = 1, math.min(#cells, CityUiConfig.RangeDots) do
			dot(middleOf(cells[index]), 7, Theme.Sky, 0.25)
		end
	end
	local low, high = cornersOf(kind, spot.Plot, spot.Turn)
	local canDig = spot.Dig ~= nil and found.Problem == nil
	if low and high then
		marks.SetFootprint({
			Low = low,
			High = high,
			Plate = isCave(grid),
			Good = good,
			Text = if good then nil elseif canDig then "Too much rock here." else found.Problem or spot.Reason,
			DigOut = if canDig and not (pointer and pointer.Moved) then "Dig it out" else nil,
		})
	else
		marks.SetFootprint(nil)
	end
	-- The very first house: the hand shows where to tap
	local first = good and #state.Buildings == 0 and pointer == nil and cursor == nil and Screen.Input() ~= "Gamepad"
	marks.SetHand(if first and low and high then (low + high) / 2 else nil, time % 1.4 > 0.9)
end

local signs: { CityMarks.Marker } = {}
local signPool: { CityMarks.Marker } = {}
local function drawSigns()
	table.clear(signs)
	local current = layout
	if current == nil then
		return
	end
	for _, entry in marked do
		local building = entry.Building
		local ground = Grid.Place(grid, building.Plot)
		local config = CityConfig[building.Kind]
		local top = if isCave(grid) and config.Hangs
			then 0.5
			elseif isCave(grid) then config.Fit.H - 0.5
			else config.Fit.H
		local point = project(ground + Vector3.new(0, top * GridConfig.Cell, 0))
		if point and within(point, current.Free) then
			local index = #signs + 1
			local sign = signPool[index] or { Position = point, Look = entry.Look }
			sign.Position, sign.Look = point, entry.Look
			signPool[index], signs[index] = sign, sign
		end
	end
	marks.SetMarkers(signs)
end

-- further down
local moveCursor: (direction: Vector2) -> ()

local function step()
	local time = os.clock()
	local state, host = future(), hostNow()
	if state == nil or host == nil or not measure() then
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
	state = future() :: State
	table.clear(dots)
	local mode = modeNow()
	if mode == "Hold" then
		drawHold(state, host, time)
	else
		local renderer = controllers.StageController.Renderer
		if shownGhost and renderer then
			renderer.ClearGhost()
			shownGhost = false
		end
		marks.SetFootprint(nil)
		if mode == "Paint" then
			drawPaint(state, time)
		else
			marks.SetHand(nil, false)
			-- The stick's or the keys' own cursor, to choose a building with
			marks.SetRing(if cursor and Screen.Input() == "Gamepad" then middleOf(cursor) else nil, 30, Theme.Honey)
		end
		local building = if inspecting then CityWords.Building(state, inspecting) else nil
		local config = if building then CityConfig[building.Kind] else nil
		if building and config and config.Serves and config.Range then
			local cells = range
				or CityMath.Range(state, grid, building.Kind, building.Plot, building.Turn, config.Range)
			range = cells
			for index = 1, math.min(#cells, CityUiConfig.RangeDots) do
				dot(middleOf(cells[index]), 7, Theme.Sky, 0.25)
			end
		end
		if building then
			local low, high = cornersOf(building.Kind, building.Plot, building.Turn)
			if low and high then
				local size = high - low
				marks.SetRing((low + high) / 2, math.max(size.X, size.Y) * 1.1, Theme.Honey)
			end
		end
	end
	marks.SetDots(dots)
	drawSigns()
end

-- Opening and closing --------------------------------------------------------------------------------

-- Roblox's own walking controls: off while sitting, so that a stray thumb doesn't stand the giant up.
local function setWalking(enabled: boolean)
	pcall(function()
		if playerControls == nil then
			local module = (player :: any).PlayerScripts:FindFirstChild("PlayerModule")
			playerControls = module and (require :: any)(module):GetControls()
		end
		if playerControls then
			if enabled then
				playerControls:Enable()
			else
				playerControls:Disable()
			end
		end
	end)
	pcall(function()
		GuiService.TouchControlsEnabled = enabled
		GuiService.GuiNavigationEnabled = enabled
	end)
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat, enabled) -- it would sit on the cards
	end)
end

local function letGo()
	release()
	table.clear(fingers)
	pinching = false
	heldKey, push = nil, Vector2.zero
end

local function close(standUp: boolean)
	if not isOpen then
		return
	end
	letGo()
	isOpen = false
	RunService:UnbindFromRenderStep(STEP_NAME)
	mount.Root.Visible = false
	marks.Clear()
	if controllers.StageController.Renderer then
		controllers.StageController.Renderer.ClearGhost()
	end
	shownGhost = false
	setWalking(true)
	controllers.StageController.SetFocus(nil)
	controllers.CameraController.SetPainting(false)
	controllers.CameraController.FocusDistrict(nil)
	controllers.CameraController.SetFree(nil)
	held, cursor, inspecting, focused, mapOpen = nil, nil, nil, nil, false
	view.FocusCard(nil)
	if standUp then
		Remotes.FireServer("Sit", false)
		play("Stand")
	end
	CityController.Closed:Fire()
end

-- `start` puts something into the hand; without it, it is what the people ask for.
local function open(start: (() -> ())?): boolean
	if isOpen then
		return true
	elseif controllers.TownStore.IsFighting() then
		return false
	end
	local state, body = mine(), hostNow()
	if state == nil or body == nil or layout == nil then
		toast("Your people are still unpacking. One moment!", "Info")
		return false
	end
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health <= 0 then
		return false
	end
	isOpen = true
	lastToggle = os.clock()
	Remotes.FireServer("Sit", true)
	play("Sit")
	GuiService.SelectedObject = nil
	setWalking(false)
	mount.Root.Visible = true
	tool, held, area = "Place", nil, "Land"
	relayout()
	forget()
	local request = state.Request
	followed = if request then request.Id else nil
	if start then
		start()
	else
		local goal = goalNow()
		if goal and (goal.Kind or goal.Tool or goal.Building) then
			takeUp(goal)
		else
			setGrid(if state.Open[grid] then grid else "Chest")
		end
	end
	CityController.Opened:Fire()
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 2, function()
		local ok, problem = pcall(step)
		if not ok then
			warn("[CityController] " .. tostring(problem))
			close(true)
		end
	end)
	return true
end

-- What was asked for next goes into the hand when it follows on what was just done here.
local function follow(state: State)
	local request = state.Request
	if request == nil or followed == request.Id then
		return
	end
	followed = request.Id
	hintFor, goalKnown = nil, false
	lastStroke = -math.huge
	local goal = goalNow()
	if not isOpen or goal == nil or pointer or holding or inspecting or held then
		return
	end
	local fits = goal.Grid == nil or goal.Grid == grid
	if fits and (goal.Kind or goal.Tool) then
		takeUp(goal)
		play("Pick")
	end
end

function CityController.IsOpen(): boolean
	return isOpen
end

function CityController.Toggle()
	if os.clock() - lastToggle < TOGGLE_REST then
		return
	end
	lastToggle = os.clock()
	if isOpen then
		close(true)
	else
		open()
	end
end

-- Straight into the rooms in the golem's chest, from play or from another part of the body.
function CityController.GoInside()
	local function inside()
		local goal = goalNow()
		if goal and goal.Grid == "Chest" then
			takeUp(goal)
		else
			setGrid("Chest")
			if tool ~= "Place" and tool ~= "Dig" then
				setTool("Dig")
			end
		end
	end
	if isOpen then
		if grid ~= "Chest" then
			inside()
		end
	else
		open(inside)
	end
end

-- "Show me": to where the people's request can be done, with what it takes in hand. Places in the world are looked at.
function CityController.ShowRequest()
	local goal = goalNow()
	if goal == nil then
		return
	end
	local somewhere = goal.Kind or goal.Tool or goal.Building
	if goal.Sheet then
		controllers.HudController.OpenPlace(goal.Sheet)
	elseif somewhere then
		if isOpen then
			play("Pick")
			takeUp(goal)
		else
			open(function()
				takeUp(goal)
			end)
		end
	elseif goal.Place then
		local where = goal.Place
		local function look()
			local at: Vector3? = controllers.MarkerController.PlaceOf(where)
			if at then
				controllers.CameraController.Glance(at)
			end
		end
		if isOpen then
			close(true)
			task.delay(UiConfig.LeaveSeconds + 0.2, look)
		else
			look()
		end
	else
		controllers.HudController.OpenSheet(goal.Page or "People")
	end
end

-- To a building, with its card open.
function CityController.ShowBuilding(id: number)
	local state = mine()
	local building = if state then CityWords.Building(state, id) else nil
	if building == nil then
		return
	end
	local function show()
		held, tool = nil, "Place"
		setGrid(building.Grid)
		inspecting = id
		refresh()
	end
	if isOpen then
		show()
	else
		open(show)
	end
end

-- How the screen is laid out while building, for what the HUD still shows then.
function CityController.Layout(): CityLayout.Build?
	return layout
end

-- The brush in use, nil when none is.
function CityController.Tool(): Tool?
	return if isOpen and tool ~= "Place" then tool else nil
end

function CityController.Grid(): GridId?
	return if isOpen then grid else nil
end

-- The goods that the thing in hand or the brush costs: they come first in the bar.
function CityController.Focus(): { string }
	local goods: { string } = {}
	local cost: { [string]: number } = if not isOpen
		then {}
		elseif held then CityConfig[held].Cost
		elseif tool ~= "Place" then KingdomSim.PaintCost(tool :: KingdomTypes.Tool)
		else {}
	for _, good in CityWords.GoodOrder do
		if cost[good] then
			table.insert(goods, good)
		end
	end
	return goods
end

-- Input ----------------------------------------------------------------------------------------------

local function layoutPoint(input: InputObject): Vector2
	return mount.ToLayout(Vector2.new(input.Position.X, input.Position.Y))
end

-- One cell further, as seen on the screen.
function moveCursor(direction: Vector2)
	area = "Land"
	view.FocusCard(nil)
	local cell = cursor
	if cell == nil then
		local found = judge()
		cell = if found
			then found.Spot.Plot
			else Grid.Cell(grid, math.ceil(Grid.Of(grid).Columns / 2), math.ceil(Grid.Of(grid).Rows / 2))
	end
	local following = CityMath.StepCell(grid, cell :: number, direction, controllers.CameraController.Yaw())
	local new = if direction == Vector2.zero then cell else following
	if new == nil then
		return
	end
	cursor = new
	if holding then
		paint({ new :: number })
	end
	local _, half = CityMath.Middle(grid)
	local column, row = Grid.At(grid, new :: number)
	controllers.CameraController.Show(
		Vector2.new((column - 0.5) * GridConfig.Cell - half.X, (row - 0.5) * GridConfig.Cell - half.Y)
	)
	range = nil
	if modeNow() == "Hold" then
		refresh()
	end
end

-- Through the cards; past the first or the last one comes the next group.
local function moveFocus(direction: Vector2)
	area = "Cards"
	local order = view.Order()
	local index = if focused then table.find(order, focused) else nil
	local current = layout
	local along = direction.X
	if current and current.Down then
		along += direction.Y * current.Columns
	elseif along == 0 then
		along = direction.Y
	end
	local wanted = if index then index + along else 1
	if wanted >= 1 and wanted <= #order then
		focused = order[wanted]
	else
		local state = mine()
		local groups = CityWords.Groups
		local opened = if state then CityWords.OpenGroups(state) else {}
		local at = 1
		for spot, info in groups do
			at = if info.Id == group then spot else at
		end
		repeat
			at = (at - 1 + (if along > 0 then 1 else -1)) % #groups + 1
		until opened[groups[at].Id] or groups[at].Id == group
		group = groups[at].Id
		refresh()
		order = view.Order()
		focused = if along > 0 then order[1] else order[#order]
	end
	play("Pick", 0.5)
	view.FocusCard(focused)
end

local function direct(direction: Vector2, cards: boolean)
	if modeNow() == "Cards" and cards then
		moveFocus(direction)
	else
		moveCursor(direction)
	end
end

local function accept()
	local mode = modeNow()
	if mode == "Hold" then
		place()
	elseif mode == "Paint" then
		if pointer == nil and not holding then
			holding = true
			if cursor == nil then
				moveCursor(Vector2.zero)
			end
			strokes.Begin(grid, tool)
			paint({ cursor :: number })
		end
	elseif mode == "Building" then
		local state = mine()
		local building = if state and inspecting then CityWords.Building(state, inspecting) else nil
		if state and building and CityFeed.RepairWood(state, building) then
			repair()
		else
			rise()
		end
	elseif mode == "Cards" and area == "Cards" and focused then
		pick(focused)
	elseif mode == "Cards" and cursor then
		local state = mine()
		local building = if state then Grid.BuildingAt(grid, state.Buildings, cursor) else nil
		if building then
			inspect(building)
		else
			moveFocus(Vector2.zero)
		end
	else
		mapOpen = false
		refresh()
	end
end

local function back()
	if mapOpen then
		mapOpen = false
		refresh()
	elseif inspecting then
		closeInspect()
	elseif held then
		play("Pick")
		hold(nil)
		refresh()
	elseif tool ~= "Place" then
		setTool("Place")
	else
		CityController.Toggle()
	end
end

local function openMap()
	release()
	mapOpen = not mapOpen
	play("Pick")
	refresh()
end

local function toolAt(index: number)
	local state = mine()
	if state then
		local tools = CityWords.Tools(state, grid)
		if index == 1 then
			setTool("Place")
		elseif tools[index - 1] then
			setTool(tools[index - 1] :: Tool)
		end
	end
end

local DIRECTIONS: { [Enum.KeyCode]: { Way: Vector2, Cards: boolean } } = {
	[Enum.KeyCode.DPadUp] = { Way = Vector2.new(0, -1), Cards = true },
	[Enum.KeyCode.DPadDown] = { Way = Vector2.new(0, 1), Cards = true },
	[Enum.KeyCode.DPadLeft] = { Way = Vector2.new(-1, 0), Cards = true },
	[Enum.KeyCode.DPadRight] = { Way = Vector2.new(1, 0), Cards = true },
	[Enum.KeyCode.Up] = { Way = Vector2.new(0, -1), Cards = true },
	[Enum.KeyCode.Down] = { Way = Vector2.new(0, 1), Cards = true },
	[Enum.KeyCode.Left] = { Way = Vector2.new(-1, 0), Cards = true },
	[Enum.KeyCode.Right] = { Way = Vector2.new(1, 0), Cards = true },
	[Enum.KeyCode.W] = { Way = Vector2.new(0, -1), Cards = false },
	[Enum.KeyCode.S] = { Way = Vector2.new(0, 1), Cards = false },
	[Enum.KeyCode.A] = { Way = Vector2.new(-1, 0), Cards = false },
	[Enum.KeyCode.D] = { Way = Vector2.new(1, 0), Cards = false },
}

local ACTIONS: { [Enum.KeyCode]: () -> () } = {
	[Enum.KeyCode.ButtonA] = accept,
	[Enum.KeyCode.Return] = accept,
	[Enum.KeyCode.Space] = accept,
	[Enum.KeyCode.ButtonB] = back,
	[Enum.KeyCode.Backspace] = back,
	[Enum.KeyCode.Q] = function()
		stepGrid(-1)
	end,
	[Enum.KeyCode.E] = function()
		stepGrid(1)
	end,
	[Enum.KeyCode.ButtonL1] = function()
		stepGrid(-1)
	end,
	[Enum.KeyCode.ButtonR1] = function()
		stepGrid(1)
	end,
	[Enum.KeyCode.ButtonSelect] = openMap,
	[Enum.KeyCode.M] = openMap,
	[Enum.KeyCode.Z] = undo,
	[Enum.KeyCode.ButtonY] = undo,
	[Enum.KeyCode.R] = function()
		if inspecting then
			repair()
		else
			turnHeld()
		end
	end,
	[Enum.KeyCode.U] = rise,
	[Enum.KeyCode.X] = remove,
	[Enum.KeyCode.ButtonX] = function()
		if inspecting then
			remove()
		elseif held then
			turnHeld()
		else
			local state = mine()
			local tools = if state then CityWords.Tools(state, grid) else {}
			toolAt(((table.find(tools :: { string }, tool) or 0) + 1) % (#tools + 1) + 1)
		end
	end,
}

local NUMBERS = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
}

-- A finger or the left button went down on the land.
local function pointerDown(input: InputObject)
	local touch = input.UserInputType == Enum.UserInputType.Touch
	if touch then
		fingers[input] = true
		local count = 0
		for _ in fingers do
			count += 1
		end
		if count > 1 then
			-- Two fingers move the camera. The first one may have painted by then without meaning to.
			local at = pointer
			pinching, pointer = true, nil
			if at and at.Painting then
				local state = future()
				if state and os.clock() - at.Time < UiConfig.PinchSeconds then
					strokes.Cancel(state)
					forget()
					refresh()
				else
					finish()
				end
			end
			return
		end
	end
	if pinching or not measure() then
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
	if tool ~= "Place" and not inspecting and not touch then
		begin(new)
	end
end

local function pointAt(point: Vector2)
	local cell = cellUnder(point)
	if cell and cell ~= cursor then
		cursor = cell
		range = nil
		local state = future()
		if held and state then
			showHold(state, held)
		end
	end
end

local function pointerMoved(input: InputObject, processed: boolean)
	local mouse = input.UserInputType == Enum.UserInputType.MouseMovement
	local at = pointer
	if at and (at.Input == input or (mouse and not at.Touch)) then
		local point = layoutPoint(input)
		at.Moved = at.Moved or (point - at.From).Magnitude > UiConfig.StrokeWander
		if tool ~= "Place" and not inspecting then
			if at.Painting then
				paintTo(at, point)
				at.Point = point
				cursor = if at.At and not at.Touch then CityMath.CellAt(grid, at.At) else nil
			else
				at.Point = point
				if at.Moved then
					begin(at)
				end
			end
		else
			at.Point = point
			if held and at.Moved then
				pointAt(point)
			end
		end
	elseif mouse and Screen.Input() == "Keys" and not holding and measure() then
		-- The ring, or the thing in hand, follows the mouse; over a panel it stays where it was
		if not processed then
			if held then
				pointAt(layoutPoint(input))
			elseif tool ~= "Place" then
				local at2 = pointOn(layoutPoint(input), false)
				cursor = if at2 then CityMath.CellAt(grid, at2) else nil
			end
		elseif not held then
			cursor = nil
		end
	end
end

local function pointerUp(input: InputObject)
	fingers[input] = nil
	if next(fingers) == nil then
		pinching = false
	end
	local at = pointer
	if at == nil or (at.Input ~= input and (at.Touch or input.UserInputType ~= Enum.UserInputType.MouseButton1)) then
		return
	end
	pointer = nil
	local cancelled = input.UserInputState == Enum.UserInputState.Cancel
	if tool ~= "Place" and not inspecting then
		if not at.Painting and not cancelled then
			begin(at) -- a quick tap paints one cell
		end
		finish(if at.Moved then nil else at.From)
		if at.Touch then
			cursor = nil
		end
		return
	elseif cancelled or not measure() then
		return
	end
	if held then
		if at.Touch then
			-- The first tap brings it there, one on the thing itself sets it down
			local before = judge()
			local cell = cellUnder(at.Point)
			local onIt = false
			if cell and before and not at.Moved then
				for _, part in Grid.Footprint(grid, held, before.Spot.Plot, before.Spot.Turn) do
					onIt = onIt or part == cell
				end
			end
			if onIt then
				place()
			elseif cell then
				cursor = cell
				range = nil
				play("Pick", 0.6)
				refresh()
			end
		else
			pointAt(at.Point)
			if cellUnder(at.Point) then
				place()
			end
		end
		return
	elseif at.Moved then
		return -- the view was moved
	end
	local building = buildingUnder(at.From)
	if building then
		inspect(building)
	elseif inspecting or mapOpen then
		mapOpen = false
		closeInspect()
	elseif cellUnder(at.From) then
		view.NudgeCards()
	end
end

local function sheetOpen(): boolean
	return controllers.HudController ~= nil and controllers.HudController.IsSheetOpen()
end

local function onBegan(input: InputObject, processed: boolean)
	if processed or sheetOpen() then
		return
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.B or (key == Enum.KeyCode.ButtonY and not isOpen) then
		CityController.Toggle()
		return
	elseif key == Enum.KeyCode.I then
		CityController.GoInside()
		return
	elseif not isOpen then
		return
	end
	local kind = input.UserInputType
	if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
		pointerDown(input)
		return
	end
	local direction = DIRECTIONS[key]
	if direction then
		if not (direction.Cards and modeNow() == "Cards") then
			heldKey, heldDirection = key, direction.Way
			repeatAt = os.clock() + UiConfig.KeyRepeatFirst
		end
		if measure() then
			direct(direction.Way, direction.Cards)
		end
	elseif ACTIONS[key] then
		ACTIONS[key]()
	else
		local number = table.find(NUMBERS, key)
		if number then
			toolAt(number)
		end
	end
end

local function onChanged(input: InputObject, processed: boolean)
	if not isOpen then
		return
	elseif input.KeyCode == Enum.KeyCode.Thumbstick1 then
		local new = Vector2.new(input.Position.X, -input.Position.Y)
		push = if new.Magnitude > 0.5 and not sheetOpen() then new else Vector2.zero
	elseif
		input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement
	then
		pointerMoved(input, processed)
	end
end

local function onEnded(input: InputObject)
	if not isOpen then
		return
	end
	local kind, key = input.UserInputType, input.KeyCode
	if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
		pointerUp(input)
	elseif key == heldKey then
		heldKey = nil
	elseif key == Enum.KeyCode.Thumbstick1 then
		push = Vector2.zero
	elseif holding and (key == Enum.KeyCode.ButtonA or key == Enum.KeyCode.Return or key == Enum.KeyCode.Space) then
		holding = false
		finish()
	end
end

-- Starting -------------------------------------------------------------------------------------------

function CityController:Init(loaded: { [string]: any })
	controllers = loaded
	strokes = CityStrokes.new({
		Send = function(id, cells, name)
			Remotes.FireServer("Paint", id, cells, name)
		end,
		Show = function(id, cells, name)
			local store, stage = controllers.TownStore, controllers.StageController
			store.SetCells(id, strokes.Cells(id))
			local state = mine()
			if state then
				stage.Patch({ Land = { [id] = state.Land[id] } })
			end
			local host = hostNow()
			if host and stage.Renderer and (name == "Dig" or name == "Fill") then
				stage.Renderer.Crumble(host, id, cells, name == "Fill")
			end
			forget()
		end,
		Lost = function()
			play("Undo", 0.6)
			if isOpen then
				refuse("That didn't go through. Try again.")
				refresh()
			end
		end,
		Afford = afford,
	})
	controllers.TownStore.Predict = strokes.Meet
	mount = Screen.Mount("KingdomBuild", 6, function(width, height, input, current)
		canvas.W, canvas.H, canvas.Input = width, height, input
		mount = current
		relayout()
		refresh()
	end)
	mount.Root.Visible = false
	marks = CityMarks.new(mount.Root, digOut)
	view = CityBuildView.new(mount.Root, {
		Done = CityController.Toggle,
		Goods = function()
			controllers.HudController.OpenSheet("Goods")
		end,
		Request = CityController.ShowRequest,
		Map = openMap,
		Go = go,
		Tool = setTool,
		Undo = undo,
		Group = function(name: string)
			group = name :: CityWords.Group
			focused = nil
			play("Pick")
			refresh()
		end,
		Pick = pick,
		Turn = turnHeld,
		Place = place,
		PutBack = back,
		Repair = repair,
		Rise = rise,
		Remove = remove,
		CloseBuilding = closeInspect,
		Preview = function(kind: string, viewport: ViewportFrame)
			controllers.StageController.Preview(kind, viewport)
		end,
	})
end

local function onEvent(townId: number, event: KingdomTypes.KingdomEvent)
	if townId ~= player.UserId or event.Kind ~= "Secret" then
		return
	end
	local found = SECRETS[event.Id or ""]
	Feel.Buzz("Place")
	if isOpen and found and event.Amount and event.Grid == grid and measure() then
		local at = middleOf(event.Amount)
		if at then
			marks.Pop(at, found.Icon, found.Text)
		end
	end
end

function CityController:Start()
	-- Also after building mode was closed: the last stroke still has to get there
	RunService:BindToRenderStep("KingdomSend", Enum.RenderPriority.Camera.Value + 1, function()
		strokes.Step()
		send()
	end)
	controllers.TownStore.Changed:Connect(function(townId: number, state: State)
		if townId ~= player.UserId then
			return
		end
		for index = #pending, 1, -1 do
			local entry = pending[index]
			for _, building in state.Buildings do
				if building.Grid == entry.Grid and building.Plot == entry.Plot and building.Kind == entry.Kind then
					dropPending(entry)
					break
				end
			end
		end
		forget()
		follow(state)
		refresh()
	end)
	controllers.TownStore.Event:Connect(onEvent)
	Remotes.OnClientEvent("Notify", function(_: string, tone: string)
		-- The server said no to the oldest thing still waiting. The HUD shows the reason.
		if tone ~= "Bad" then
			return
		end
		play("No")
		local stroke: number? = strokes.OldestSent()
		local oldest = pending[1]
		if oldest and oldest.SentAt and (stroke == nil or oldest.SentAt <= stroke) then
			dropPending(oldest)
		elseif stroke then
			strokes.Refused()
		end
		forget()
		refresh()
	end)
	local battle = controllers.BattleController
	if battle and battle.Changed then
		battle.Changed:Connect(function()
			if controllers.TownStore.IsFighting() then
				close(true)
			end
		end)
	end
	UserInputService.InputBegan:Connect(onBegan)
	UserInputService.InputChanged:Connect(onChanged)
	UserInputService.InputEnded:Connect(onEnded)
	UserInputService.WindowFocusReleased:Connect(function()
		if isOpen then
			letGo()
		end
	end)
	player.CharacterRemoving:Connect(function()
		close(false)
	end)
	local function watch(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid and humanoid:IsA("Humanoid") then
			humanoid.Died:Connect(function()
				close(false)
			end)
		end
	end
	player.CharacterAdded:Connect(watch)
	if player.Character then
		watch(player.Character)
	end
end

return CityController
