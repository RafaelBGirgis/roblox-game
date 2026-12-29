--!strict
-- Building mode of the kingdom, for fingers, mouse, keys and gamepads. The golem sits down and the camera glides to one of
-- the ten grids. There one either paints (rock, roads, water, walls), or has a building in hand that is moved, turned and
-- set down, or looks at what stands there. Everything shows at once and is checked by the server afterwards.
--
-- What is on screen follows from a few variables: `mapOpen`, `inspecting`, `tool` and `held`, in this order; see modeNow.
-- Texts and numbers come from Ui/CityFeed and CityWords, geometry from Ui/CityMath, strokes from Ui/CityStrokes, the
-- picture from Ui/CityBuildView and CityMarks.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local Carve = require(Shared.Carve)
local CarveConfig = require(Shared.Config.CarveConfig)
local CavernStyle = require(Shared.Config.CavernStyle)
local CityConfig = require(Shared.Config.CityConfig)
local CityUiConfig = require(Shared.Config.CityUiConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local Inside = require(Shared.Inside)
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
local CityCarve = require(Ui.CityCarve)
local CityCheck = require(Ui.CityCheck)
local CityFeed = require(Ui.CityFeed)
local CityFloors = require(Ui.CityFloors)
local CityLand = require(Ui.CityLand)
local CityLayout = require(Ui.CityLayout)
local CityMarks = require(Ui.CityMarks)
local CityMath = require(Ui.CityMath)
local CityPlans = require(Ui.CityPlans)
local CityRules = require(Ui.CityRules)
local CityStrokes = require(Ui.CityStrokes)
local CityWords = require(Ui.CityWords)
local Feel = require(Ui.Feel)
local PlayerList = require(Ui.PlayerList)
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

-- `Undone`: taken back before the server answered; it is removed the moment it stands
type Pending = { Key: number, Kind: string, Grid: GridId, Plot: number, Turn: number, SentAt: number?, Undone: boolean? }
type Pointer = {
	Input: InputObject,
	Touch: boolean,
	From: Vector2, -- layout pixels
	Point: Vector2,
	Time: number,
	At: Vector2?, -- the last place painted, in cells
	Painting: boolean,
	Moved: boolean,
	Box: Vector2?, -- the first corner of a rectangle, in cells
	Sign: number?, -- the building whose sign it went down on with a brush in hand
	EdgeSince: number?, -- when it came to the edge of the picture
}
-- `Waits`: the room for it is being dug
-- `Room`: all it lacks there is that rock is dug away, or that the ceiling is raised (CityCarve.Room)
-- `Road`: what touches it where it would stand (Plan.road)
type Verdict = { Spot: CityMath.Spot, Problem: string?, Waits: boolean?, Room: string?, Road: Road? }
-- `Touching`: the cells of road beside it; `Missing`: the few squares of road that would join it to the town
type Road = { Joined: boolean, Touching: { number }, Missing: { number }?, Rock: number? }

local STEP_NAME = "KingdomBuild"
local BUILD = RemoteConfig.Build
local WINDOW, MAX_CALLS = (BUILD.WindowSeconds or 2) + 0.2, (BUILD.MaxCalls or 8) - 1
local KEYS_ACTION, PAN_ACTION, WAY_ACTION = "KingdomKeys", "KingdomPan", "KingdomWay"
-- Over Roblox's own keys: its camera zooms with I and O and turns with the arrows, and would do so at the same time
local OVER_ROBLOX = Enum.ContextActionPriority.High.Value
-- With a mouse the thing in hand follows on the way to a key beside it, so that a key on the keyboard does it too
local ROAD_KEY = { Touch = "Add the road", Keys = "Press J: add the road", Gamepad = "Press Y: add the road" }
local NO_FLOOR = "There is no floor under it."
local CAVERN_KEYS = 6 -- Build, and the brushes of a cavern (CityWords.Tools)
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
local brushes: { [string]: CityBuildView.Brush } = {
	Dig = 3, -- the first room is wide enough for a house at once
	Raise = 2,
	Unmark = 2,
	Fill = 2,
} -- 1 for the others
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
local settled: Vector2? = nil -- where the mouse was when a thing was built; the next one waits until it moves on
local cursor: number? = nil -- the cell under the mouse, the stick's cursor, or where a thing was last pointed at
local holding = false -- a key paints
local heldKeys: { [Enum.KeyCode]: Vector2 } = {} -- that move the view
local hover: Vector2? = nil -- the mouse over the land
local hoverUntil = 0 -- the land still slides under it
local rightAt: Vector2? = nil -- the right button moves the view
local heldKey: Enum.KeyCode? = nil
local heldDirection = Vector2.zero
local push = Vector2.zero
local repeatAt = 0
local lastStroke = -math.huge
local lastStep = 0
local lookFor: number? = nil -- a cell to bring near once the camera has turned to the grid
local whole = false -- all of the grid is in view
local farthest = math.huge -- how far the camera can go from the land while it is near, in studs; then all is shown
local settledAt = 0
local lookedAt: number? = nil -- before that
local lastDeck: GridId = CityUiConfig.FirstGrid
local visited = false -- the player has been inside or outside in this session
local digging: { Kind: string, Grid: GridId, Plot: number }? = nil -- the room for the thing in hand is on its way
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
local marked: { CityCheck.Sign } = {}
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

-- Luau holds 200 names in one file; what is pressed and what is drawn are kept together
local Act, Draw = {}, {}
Act.carve = (nil :: any) :: typeof(CityCarve.new({} :: any)) -- the round brush of the caverns, made in Init
Act.eye = require(Ui.CityCamera) -- the city view's camera, for what CameraController's calls don't say

-- City planning (KINGDOM.md): what is planned, moved and undone is kept by Ui/CityPlans, what a place is worth and how
-- the buildings do by Ui/CityCheck. Here is only what the screen is at.
type Planning = {
	lifted: (state: State) -> State,
	road: (state: State, kind: string, spot: CityMath.Spot, kept: boolean) -> Road,
	short: (state: State, kind: string) -> string?,
	canRow: () -> boolean,
	rowDrop: () -> (),
	rowTo: (cell: number) -> (),
	rowDrag: (at: Pointer) -> boolean,
	laid: (built: number, planned: number, reason: string?) -> (),
	rowEnd: () -> boolean,
	toggleRow: () -> (),
	planHold: (info: CityBuildView.Hold, state: State, kind: string, found: Verdict?) -> (),
	planHeld: (found: Verdict, state: State, now: boolean) -> (),
	plan: () -> (),
	openList: () -> (),
	planKey: () -> (),
	move: () -> (),
	putDown: (found: Verdict, state: State) -> (),
	unbuild: (kind: string, id: GridId, plot: number) -> (boolean?, string?),
	rebuild: (kind: string, id: GridId, plot: number, face: number) -> boolean,
	site: (kind: string, id: GridId, plot: number, face: number) -> (),
	signs: (state: State) -> boolean,
	worth: (state: State, kind: string, spot: CityMath.Spot, time: number) -> boolean,
	keepPlan: () -> (),
	showPlans: (state: State, mode: CityBuildView.Mode) -> (),
	planUnder: (point: Vector2) -> CityPlans.Seen?,
	openPlan: (seen: CityPlans.Seen) -> (),
	closePlan: () -> (),
	planBuild: () -> (),
	planCancel: () -> (),
	plansGo: () -> (),
	plansClear: () -> (),
	checkMode: () -> (),
	showProblem: (id: number) -> (),
	leads: (building: Building) -> boolean,
}
-- What is pressed for planning. Most of it is written further down, after what it calls, and called from further up.
local Plan = ({} :: any) :: Planning
Act.plans = nil :: any -- CityPlans.new, once there are strokes
Act.check = CityCheck.new()
Act.gap = require(Ui.CityGap)
Act.onFoot = require(Shared.Config.InsideConfig).OnFoot :: boolean
Act.sight = require(Ui.CitySight) -- pointing at bodies, the grid, signs and cards of the city view
Act.see = {
	Plan = nil :: number?, -- the plan whose card is open, by the id the screen knows it by
	PlanAt = nil :: CityPlans.Seen?, -- and what it is, to find it again when the server has given it its own id
	List = false, -- the list of plans is open
	Check = false, -- check mode
	Teaches = false, -- the hint of the first dig shows
	NewFloor = nil :: GridId?, -- the floor the server was asked for, and when
	AskedAt = 0,
	PricedFloor = nil :: string?, -- the floor whose price was named last, and when
	PricedAt = 0,
	LowFloor = nil :: GridId?, -- a floor whose first press said that the ceiling is too low for its stairs
	LowAt = 0,
	RaisedFor = nil :: GridId?, -- its stairs wait for the ceiling that is being raised
	LaidFor = nil :: number?, -- how many floor keys the screen is laid out for, and whether for rock
	LaidRock = nil :: boolean?,
	Rowing = false, -- on touch: the next drag draws a row
	RowFrom = nil :: CityPlans.Spot?, -- where the row being drawn begins
	RowTo = nil :: number?, -- the cell it is drawn to
	RowKey = false, -- drawn with a held key
	Row = {} :: { CityPlans.Spot },
	Moving = nil :: number?, -- the building in hand, by id
	-- With a mouse: the place offered for the thing in hand, if it isn't Grid.FindRoom's; whether the thing stands on the offer now,
	-- away from the mouse; and how the player had turned it before
	Pin = nil :: { Kind: string, Grid: GridId, Plot: number, Turn: number, Turned: boolean }?,
	Offered = false,
	Hand = { Turn = 0, Turned = false },
	Lifted = nil :: { From: State, State: State }?, -- the kingdom without it
	Reach = nil :: string?, -- "Reaches 8 homes, 5 of them new."
	Services = nil :: { CityCheck.Service }?,
	Lit = {} :: { Building }, -- homes the service in hand would reach
	EdgeSince = nil :: number?, -- since when the mouse has rested at the edge of the screen
	Crossing = nil :: { Next: () -> (), Since: number, Inside: boolean }?, -- on the way in or out of the golem
	Led = nil :: number?, -- the building without a road whose gap was shown last
	Tiles = false, -- the city view: the groups and their tiles are open
	Step = nil :: string?, -- the step of a way into a district that was shown last (CityWords.Goal)
	Told = nil :: number?, -- the request that was unfolded by itself for a new player
	Signed = {} :: { [CityMarks.Marker]: number }, -- which building a sign on the view is about
	AsideAt = 0, -- when the view may slide again to show the building under its card
	AsideTries = 0,
	AsideFrom = Vector2.zero, -- where the building was at the last try, and how many tries did not move it
	AsideStuck = 0,
}

-- The kingdom ahead of the server -----------------------------------------------------------------

local function forget()
	futureKept, goalKnown, verdictFor, ownKept, edge, range, wayKept = nil, false, nil, nil, nil, nil, nil
	Act.check.Forget()
end

-- The brushes that cost something (TownConfig.Kingdom.Paint)
local PAID_TOOLS: { KingdomTypes.Tool } = {}
for _, name in { "Dig", "Unmark", "Fill", "Floor", "Road", "Water", "Wall", "Clear" } :: { KingdomTypes.Tool } do
	if next(KingdomSim.PaintCost(name)) then
		table.insert(PAID_TOOLS, name)
	end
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
	for _, name in PAID_TOOLS do
		pay(KingdomSim.PaintCost(name), strokes.Unpaid(name))
	end
	pay(strokes.Back(), -1)
	for _, entry in pending do
		if entry.Undone then
			continue
		end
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
	if Act.plans then
		Act.plans.Foresee(copy)
	end
	if Act.carve then
		Act.carve.Foresee(copy)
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

-- Whether a stroke of so many cells is paid for. The strokes with this brush that are on their way are in `count`
-- already; cells that cost nothing (KingdomSim.PaintCost) are not asked about. The server takes a cell's price from what is left when the cell gets there (KingdomSim.Paint), so buildings
-- and strokes with other brushes that are on their way come first.
local function afford(name: KingdomTypes.Tool, count: number): (boolean, string?)
	local state = mine()
	local cost = KingdomSim.PaintCost(name)
	if state == nil or next(cost) == nil then
		return true, nil
	end
	local left = table.clone(state)
	left.Goods = table.clone(state.Goods)
	for _, entry in pending do
		for good, amount in KingdomSim.CostOf(state, entry.Kind) do
			left.Goods[good] = (left.Goods[good] or 0) - amount
		end
	end
	for _, other in PAID_TOOLS do
		local cells = if other == name then 0 else strokes.Unpaid(other)
		for good, amount in if cells > 0 then KingdomSim.PaintCost(other) else {} do
			left.Goods[good] = (left.Goods[good] or 0) - amount * cells
		end
	end
	-- What the strokes on their way take up comes back first (KingdomSim.PaintBack)
	for good, amount in strokes.Back() do
		left.Goods[good] = (left.Goods[good] or 0) + amount
	end
	local missing = CityWords.Missing(CityWords.Cost(left, CityWords.StrokeCost(cost, count), 0))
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

-- The same for the round brush in a cavern: what the player sees there, the top of the rock, a wall of it or the floor.
function Act.freeOn(point: Vector2): Vector2?
	local state = mine()
	local from, along = Act.rayAt(point)
	if state == nil or from == nil or along.Y > -0.03 or tool == "Raise" then
		return pointOn(point, false) -- a ceiling is raised over a floor: rock before it is only in the way
	end
	local far = ((CavernStyle.WallHigh + CavernStyle.Mark.Over) * GridConfig.Cell - from.Y) / along.Y
	local top =
		CityMath.Hit(grid, Vector3.new(from.X + along.X * far, 1, from.Z + along.Z * far), -Vector3.yAxis, false)
	local rock = Carve.Rock(grid, state.Land[grid])
	local nook = if top then Carve.NookAt(grid, top.X, top.Y) else nil
	if nook and Carve.LevelAt(rock, nook) == 0 then
		return top
	end
	-- Over open ground: down to the floor, or to the wall that stands before it
	local floor = pointOn(point, false)
	if top and floor then
		local steps = math.ceil((floor - top).Magnitude * 4)
		for step = 1, steps - 1 do
			local place = top:Lerp(floor, step / steps)
			local on = Carve.NookAt(grid, place.X, place.Y)
			if on and Carve.LevelAt(rock, on) == 0 then
				return place
			end
		end
	end
	return floor
end

-- Where a place of a cavern, in cells from its corner, is on the screen: on the rock's top or on the floor.
-- `like`: as high as that place is, so that the rim of a brush over a wall stays one ring.
function Act.freeSeen(place: Vector2, state: State, like: Vector2?): Vector2?
	local info = GridConfig.Grids[grid]
	local level = like or place
	local nook = Carve.NookAt(grid, level.X, level.Y)
	local rock = tool ~= "Raise" and (nook == nil or Carve.LevelAt(Carve.Rock(grid, state.Land[grid]), nook) == 0)
	return Draw.project(
		Vector3.new(
			(place.X - info.Columns / 2) * GridConfig.Cell,
			if rock then (CavernStyle.WallHigh + CavernStyle.Mark.Over) * GridConfig.Cell else 0,
			(place.Y - info.Rows / 2) * GridConfig.Cell
		)
	)
end

-- Whether the brush in hand is the round one.
function Act.isFree(): boolean
	return CityCarve.Takes(grid, tool)
end

local function isOpenAt(cell: number): boolean
	local state = mine()
	return state ~= nil and Grid.IsDug(state.Land[grid].Cells, cell)
end

-- The cell a finger means: the rock it lies on, or the place in the hollow behind.
local function cellUnder(point: Vector2): number?
	local at = pointOn(point, false)
	local cell = if at then CityMath.CellAt(grid, at) else nil
	if cell == nil or not isCave(grid) or not isOpenAt(cell) then
		return cell
	end
	local deep = pointOn(point, true)
	local behind = if deep then CityMath.CellAt(grid, deep) else nil
	return if behind and isOpenAt(behind) then behind else cell
end

-- A point on the screen as a ray in body units, from the grid's body part.
function Act.rayAt(point: Vector2): (Vector3?, Vector3)
	local camera, frame = workspace.CurrentCamera, base
	if camera == nil or frame == nil then
		return nil, Vector3.zero
	end
	local screen = mount.ToScreen(point)
	local ray = camera:ScreenPointToRay(screen.X, screen.Y)
	local along: Vector3 = frame:VectorToObjectSpace(ray.Direction)
	return frame:PointToObjectSpace(ray.Origin) / scale, along
end

-- On open land: what stands under a finger, plans and all. Seen from low down a building's body counts, not its ground.
function Act.under(point: Vector2): Building?
	local state = future()
	local from, along = Act.rayAt(point)
	return if state and from then Act.sight.Building(state, grid, from, along) else nil
end

local function buildingUnder(point: Vector2): Building?
	local state, host, camera = mine(), hostNow(), workspace.CurrentCamera
	if state == nil then
		return nil
	elseif not isCave(grid) then
		return Act.under(point)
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
	elseif Carve.Is(grid) and not isOpenAt(cell) then
		place += Vector3.yAxis * (CavernStyle.WallHigh + CavernStyle.Mark.Over) * GridConfig.Cell -- the top of the rock, which is what is seen
	end
	return project(place)
end

Draw.middle, Draw.project = middleOf, project

-- What is on screen --------------------------------------------------------------------------------

local function modeNow(): CityBuildView.Mode
	return if mapOpen
		then "Map"
		elseif inspecting then "Building"
		elseif Act.see.Plan then "Plan"
		elseif Act.see.List then "Plans"
		elseif Act.see.Check then "Check"
		elseif tool ~= "Place" then "Paint"
		elseif held then "Hold"
		elseif isCave(grid) or Act.see.Tiles then "Cards"
		else "Look"
end

local function ownSpot(state: State, kind: string): CityMath.Spot?
	local kept = ownKept
	if kept and kept.Kind == kind then
		return kept.Spot
	end
	local plot, face, cells, first = Grid.FindRoom(state, grid, kind)
	local spot: CityMath.Spot? = nil
	if plot then
		-- On a deck the cells are the road to its door, and it can stand there without
		local rock = isCave(grid) and #cells > 0
		-- In a cavern there may be rock to dig before that, on the plot (judge offers it: CityCarve.Room) or only before its door
		local dug = first == nil or #first == 0 or (Grid.Fits(state, grid, kind, plot, face))
		local found: CityMath.Spot = {
			Plot = plot,
			Turn = face,
			Fits = not rock and dug,
			Reason = if rock or not dug then "It needs a bigger room." else nil,
			Dig = if rock then cells else nil,
		}
		spot = found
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
	if Act.see.RowFrom and verdict then
		return verdict -- the first of a row stays where the row began
	end
	local key = `{kind} {cursor} {turn} {turned}`
	if key == verdictFor then
		return verdict
	end
	verdictFor = key
	local moving = Act.see.Moving ~= nil
	state = Plan.lifted(state)
	local wait = digging
	if wait and wait.Kind == kind and wait.Grid == grid and wait.Plot == cursor then
		local fits = Grid.Fits(state, grid, kind, wait.Plot, 0)
		local floor = if fits then nil else CityLand.FloorFor(state, grid, kind, wait.Plot)
		local dig = if fits or floor then nil else CityMath.Plan(state, grid, kind, wait.Plot)
		if fits or floor or dig then
			local left, waiting = 0, CityLand.Set(state, grid)
			for _, cell in dig or {} do
				left += if waiting[cell] then 0 else 1
			end
			local there: Verdict = {
				Spot = {
					Plot = wait.Plot,
					Turn = 0,
					Fits = fits,
					Dig = dig,
					Floor = floor,
					Reason = if floor then NO_FLOOR else nil,
				},
				Waits = dig ~= nil and left == 0,
			}
			verdict = there
			return there
		end
		digging = nil
	end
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
	-- What can't be paid is planned (Plan.short). A building that moves goes only where it fits as it is.
	local helped = not moving and (spot.Dig ~= nil or spot.Floor ~= nil)
	local room: string?, waits = nil, false
	local besides: string? = nil -- what digging would not put right
	if not moving and not spot.Fits then
		room, waits, besides = CityCarve.Room(state, grid, kind, spot.Plot, spot.Turn, 1)
		helped = helped or room ~= nil
	end
	local judged: Verdict = {
		Room = room,
		Waits = waits,
		Spot = spot,
		Problem = CityWords.PlaceReason(kind, grid)
			or (if moving then nil else CityWords.Barred(state, kind))
			or (if spot.Fits or helped then nil else besides or spot.Reason or "That doesn't fit there."),
	}
	if spot.Fits and judged.Problem == nil and not isCave(grid) then
		judged.Road = Plan.road(state, kind, spot, turned)
	end
	verdict = judged
	return judged
end

local function showHeader(state: State)
	local goal = goalNow()
	view.SetHeader(
		GridConfig.Grids[grid].Name,
		if goal then goal.Text else GridConfig.Grids[grid].Hint,
		if goal then goal.Share else nil,
		if goal then goal.Counted else nil,
		if goal then CityFeed.Asked(state, goal) else nil
	)
	-- Who is new sees the whole request, with its "Show me", until the city is touched
	local request, see = state.Request, Act.see
	if
		goal
		and request
		and see.Told ~= request.Id
		and modeNow() == "Look"
		and CityWords.Most(state) < CityUiConfig.UnfoldBelow
	then
		see.Told = request.Id
		view.OpenHeader(true)
	end
	view.SetGoods(CityWords.Bar(state, if layout then layout.GoodsShown else 4, CityController.Focus()))
end

local boxCells = 0 -- in the rectangle being drawn
local function showPaint(state: State)
	local stroke: CityStrokes.Stroke? = strokes.Current()
	if Act.isFree() then
		local cells, problem = Act.carve.Count()
		local brush = if type(brushes[tool]) == "number" then brushes[tool] else 2
		view.SetPaint(CityFeed.Paint(state, tool :: KingdomTypes.Tool, cells, problem, isTouch(), brush, true))
		return
	end
	view.SetPaint(
		CityFeed.Paint(
			state,
			tool :: KingdomTypes.Tool,
			if stroke then #stroke.Cells elseif boxCells > 0 then boxCells else 0,
			if stroke then CityStrokes.Why(stroke) else nil,
			isTouch(),
			brushes[tool] or 1,
			false,
			grid
		)
	)
end

local function statusOf(found: Verdict?, kind: string): (string, boolean)
	local input = Screen.Input()
	if found == nil then
		return "No room left here. Try another part of you.", false
	elseif found.Problem then
		return found.Problem, false
	elseif found.Waits and found.Room == "Roof" then
		return "Your people are raising the ceiling. Then you can build.", true
	elseif found.Room == "Roof" then
		return `The {CityConfig[kind].Name} needs a higher ceiling.`, false
	elseif found.Waits then
		return "Your people are digging this room. Then you can build.", true
	elseif found.Spot.Floor then
		return "Nothing is under it. It needs a floor to stand on.", false
	elseif not found.Spot.Fits then
		return `The {CityConfig[kind].Name} needs a bigger room.`, false
	end
	local road = found.Road
	if road and not road.Joined then
		if road.Rock then
			return "Rock is in the way of its road.", true
		end
		return if #road.Touching > 0 then "The road beside it doesn't lead to your town." else "No road touches it yet.",
			true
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
	local info: CityBuildView.Hold = {
		Card = CityFeed.Card(state, kind, grid, nil),
		Status = text,
		Good = good,
		CanTurn = not isCave(grid),
		CanPlace = found ~= nil and found.Problem == nil and not found.Waits,
		Place = if found == nil
				or found.Problem
				or found.Spot.Fits
			then "Build here"
			elseif found.Spot.Floor then "Put a floor here"
			elseif found.Waits then (if found.Room == "Roof" then "Raising..." else "Digging...")
			elseif found.Room == "Roof" then "Raise the ceiling"
			else "Dig it out",
		Keys = Screen.Input() == "Keys",
	}
	Plan.planHold(info, state, kind, found)
	view.SetHold(info)
end

-- The mouse and the offered place. A thing in hand follows the mouse over the land. It goes back to the place that is offered when
-- the mouse points at that place, or goes over the panel: its key builds there, not wherever the way to the key led.

function Act.pin(plot: number, face: number, byHand: boolean)
	local see = Act.see
	if held and Screen.Input() == "Keys" then
		if not see.Offered then
			see.Hand = { Turn = turn, Turned = turned }
		end
		see.Pin = { Kind = held, Grid = grid, Plot = plot, Turn = face, Turned = byHand }
		see.Offered = true
	end
end

function Act.pinned(): { Plot: number, Turn: number, Turned: boolean }?
	local pin = Act.see.Pin
	return if pin and pin.Kind == held and pin.Grid == grid then pin else nil
end

-- Whether a point on the screen is on a thing that stands, or would stand, there: on its ground or, on open land, its walls.
function Act.isOn(point: Vector2, kind: string, plot: number, face: number): boolean
	local cell = cellUnder(point)
	if cell and table.find(Grid.Footprint(grid, kind, plot, face), cell) then
		return true
	elseif isCave(grid) then
		return false
	end
	-- Seen from low down the pointer is on its walls while the ground there is behind it
	local from, along = Act.rayAt(point)
	return from ~= nil and Act.sight.Meets(grid, kind, plot, face, from, along) ~= nil
end

function Act.overPanel(point: Vector2): boolean
	local at = if layout then layout.Panel else nil
	return at ~= nil and point.X >= at.X and point.X <= at.X + at.W and point.Y >= at.Y and point.Y <= at.Y + at.H
end

-- Puts the thing in hand on the offered place; false when there is none.
function Act.toOffer(): boolean
	local see, state, kind = Act.see, future(), held
	if state == nil or kind == nil or see.Moving or see.RowFrom then
		return false
	elseif see.Offered then
		return true
	end
	local pin = Act.pinned()
	if pin == nil and ownSpot(state, kind) == nil then
		return false
	end
	see.Hand = { Turn = turn, Turned = turned }
	see.Offered = true
	if pin then
		cursor, turn, turned = pin.Plot, pin.Turn, pin.Turned
	else
		cursor, turn, turned = nil, 0, false
	end
	range = nil
	showHold(state, kind)
	return true
end

-- The mouse is at this point with a thing in hand.
function Act.lead(point: Vector2, pointAt: (point: Vector2) -> ())
	local see, state, kind = Act.see, future(), held
	if state == nil or kind == nil then
		return
	elseif Act.overPanel(point) then
		Act.toOffer()
		return
	elseif see.Moving == nil and (see.Offered or not turned) then
		local spot: any = Act.pinned() or ownSpot(state, kind)
		if spot and Act.isOn(point, kind, spot.Plot, spot.Turn) and Act.toOffer() then
			return
		end
	end
	if see.Offered and cellUnder(point) then
		see.Offered = false
		turn, turned = see.Hand.Turn, see.Hand.Turned
		cursor = nil -- so that it is drawn anew
	end
	pointAt(point)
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
	if Plan.signs(state) then
		return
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
				look = if CityWords.InReach(state, building) then "Rise" else nil
			elseif building.Kind == "House" then
				local _, waits, cavern = CityWords.LowRoof(state, building)
				look = if cavern and not waits then "Rise" else nil
			end
			if look then
				table.insert(marked, { Building = building, Look = look :: CityMarks.Look })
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
	Act.fitLayout()
	local current = layout :: CityLayout.Build
	Plan.keepPlan()
	local mode = modeNow()
	local goal = goalNow()
	local groups = CityWords.OpenGroups(state)
	group = if groups[group] then group else "Homes"
	view.SetMode(mode)
	view.SetTools(CityWords.Tools(state, grid), tool, Act.plans.CanUndo(grid), Act.plans.CanRedo(grid))
	local onView = {
		Check = CityWords.Most(state) >= CityUiConfig.CheckFrom,
		Plans = #Act.plans.List() > 0,
		-- The panel says it while there is a pick in hand
		Digging = not (mode == "Paint" and (tool == "Dig" or tool == "Raise" or tool == "Unmark"))
			and CityWords.Digging(state) ~= nil,
	}
	view.SetCorner(onView.Check, Act.see.Check, #Act.plans.List(), Act.plans.Waits())
	view.SetDigging(if onView.Digging then CityWords.Digging(state) else nil)
	local taken = CityMarks.Taken(current, onView) -- what is said on the view keeps clear of these
	if current.City and mode ~= "Look" then
		table.insert(taken, current.Panel)
	end
	marks.SetTaken(taken)
	view.SetPlaces(CityFeed.Places(state, goal, grid), CityFloors.Ground(grid))
	view.SetFloors(CityFloors.List(state, grid))
	showHeader(state)
	if mode == "Cards" then
		local wanted = if goal then goal.Kind else nil
		view.SetCards(
			CityFeed.Cards(state, group, grid, wanted),
			group,
			groups,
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
	else
		Plan.showPlans(state, mode)
	end
	gatherMarks(state)
	-- One finger moves the view while there is nothing in hand
	controllers.CameraController.SetPainting(
		mode == "Hold" or (tool ~= "Place" and not inspecting),
		Screen.Input() == "Touch"
	)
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

-- The round brush: its stroke goes on to a place.
function Act.carveTo(place: Vector2)
	local state = mine()
	if state then
		Act.carve.To(place, state)
		showPaint(state)
	end
end

local function paint(line: { number })
	if Act.isFree() then
		for _, cell in line do
			local column, row = Grid.At(grid, cell)
			Act.carveTo(Vector2.new(column - 0.5, row - 0.5))
		end
		return
	end
	local state = future()
	if state and #line > 0 then
		local size = brushes[tool] or 1
		local cells = if type(size) == "number" then CityMath.Brush(grid, line, size) else line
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
		at.At = if at.Box then at.At else nil
		return
	end
	if Act.isFree() then
		local place = Act.freeOn(to)
		if place then
			Act.carveTo(place)
			at.At = place
		end
		return
	end
	local start = at.At or pointOn(from, false)
	local goal = pointOn(to, false)
	if at.Box then
		at.At = goal or at.At
		local box = if at.At then CityMath.BoxOf(grid, at.Box, at.At) else nil
		boxCells = if box then (box.Right - box.Left + 1) * (box.Top - box.Bottom + 1) else 0
		local state = future()
		if state then
			showPaint(state)
		end
		return
	end
	if start and goal then
		paint(CityMath.Line(grid, start, goal))
	end
	at.At = if to == point then goal else nil -- it left the picture and may come back somewhere else
end

function Act.beginCarve()
	local size = brushes[tool]
	Act.carve.Begin(grid, tool :: any, if type(size) == "number" then math.clamp(size, 1, #CarveConfig.Radius) else 2)
end

local function begin(at: Pointer)
	at.Painting = true
	if Act.isFree() then
		Act.beginCarve()
		paintTo(at, at.From)
		paintTo(at, at.Point)
		return
	elseif (brushes[tool] or 1) == "Box" then
		at.Box = pointOn(at.From, false)
		paintTo(at, at.Point)
		return
	end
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
	if Plan.leads(building) then
		return
	end
	inspecting, confirmUntil, mapOpen = building.Id, 0, false
	Act.see.Plan, Act.see.List, Act.see.Tiles = nil, false, false
	Act.see.AsideAt, Act.see.AsideTries = 0, 0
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

-- The same for a stroke of the round brush. `tappedAt`: where, if the finger never moved.
function Act.endCarve(tappedAt: Vector2?)
	local state = mine()
	if state == nil then
		Act.carve.Cancel()
		return
	end
	local count, reason, cells = Act.carve.End(state)
	lastStroke = os.clock()
	if count > 0 then
		play(if tool == "Fill" then "Fill" else "Dig", math.clamp(count / UiConfig.DugSoundCells, 0.5, 1))
		Feel.Buzz("Dig")
	else
		local building = if tappedAt then buildingUnder(tappedAt) else nil
		if building then
			inspect(building)
			return
		end
	end
	forget()
	local after = if #cells > 0 then future() else nil
	local stuck = if after then CityWords.StrokeOutOfReach(after, grid, cells) else nil
	if reason then
		refuse(reason)
	elseif stuck then
		toast(stuck, "Bad")
	end
	refresh()
end

-- What a finished stroke leads to: a word when nothing could change.
local function finish(at: Pointer?)
	if Act.carve.Drawing() then
		Act.endCarve(if at and not at.Moved then at.From else nil)
		return
	end
	local stroke: CityStrokes.Stroke? = strokes.End()
	local count, reason = 0, nil :: string?
	local corner = if at then at.Box else nil
	local cells: { number } = if stroke then stroke.Cells else {}
	boxCells = 0
	if stroke then
		count, reason = #stroke.Cells, CityStrokes.Why(stroke)
	elseif at and corner then
		local state = future()
		local box = CityMath.BoxOf(grid, corner, at.At or corner)
		if state and box then
			cells = CityMath.Fill(grid, box, corner)
			count, reason = strokes.Carve(grid, cells, tool :: KingdomTypes.Tool, state)
			onPainted(count)
		end
	else
		return
	end
	lastStroke = os.clock()
	local tappedAt = if at and not at.Moved then at.From else nil
	if count == 0 then
		local building = if tappedAt then buildingUnder(tappedAt) else nil
		if building then
			inspect(building)
			return
		elseif reason then
			refuse(reason)
		end
	elseif reason then
		refuse(reason) -- it stopped half way: no room for more marks, or the goods ran out
	elseif tool == "Dig" then
		-- Marked, and nobody can get there: said at once, in the words of the line that counts what is left
		local state = future()
		local stuck = if state then CityWords.StrokeOutOfReach(state, grid, cells) else nil
		if stuck then
			toast(stuck, "Bad")
		end
	end
	forget()
	refresh()
end

local function release()
	Plan.rowDrop()
	if pointer or holding then
		pointer, holding, boxCells = nil, false, 0 -- a rectangle that is not done yet is dropped
		finish()
	end
end

local function setTool(new: Tool)
	release()
	if not isCave(grid) then
		-- The city view: Build opens the tiles and closes them again, and a brush pressed again is put away
		local open = modeNow() == "Cards"
		if new ~= "Place" and new == tool and modeNow() == "Paint" then
			new, open = "Place", true
		end
		Act.see.Tiles = new == "Place" and not open
	end
	mapOpen, inspecting = false, nil
	Act.see.Plan, Act.see.List, Act.see.Check = nil, false, false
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
function Plan.site(kind: string, id: GridId, plot: number, face: number)
	pendingKey -= 1
	local entry: Pending = { Key = pendingKey, Kind = kind, Grid = id, Plot = plot, Turn = face }
	table.insert(pending, entry)
	forget()
	controllers.StageController.Patch({
		Buildings = {
			{
				Id = entry.Key,
				Kind = kind,
				Grid = id,
				Plot = entry.Plot,
				Turn = entry.Turn,
				Level = 1,
				Health = 1,
				Progress = 0.02,
				Work = 0,
			},
		},
	})
end

local function build(found: Verdict)
	local kind = held :: string
	Plan.site(kind, grid, found.Spot.Plot, found.Spot.Turn)
	Act.plans.Built(kind, grid, found.Spot.Plot, found.Spot.Turn)
	if controllers.JuiceController then
		controllers.JuiceController.AtCell("Place", grid, found.Spot.Plot)
	end
	-- The next one shows on a free spot, not on the one that was just built
	settled, hover, cursor = hover, nil, nil
	Act.see.Pin, Act.see.Offered = nil, false
	-- Homes and small things come in rows; of the others one is usually what was wanted
	local state = future()
	local again = CityConfig[kind].Group == "Homes" or CityConfig[kind].Group == "Small"
	if not again or state == nil or CityWords.Blocked(state, kind) or judge() == nil then
		held = nil
	end
	refresh()
end

-- Has the room dug that the thing in hand needs. It stays in hand, and can be built as soon as they are done.
function Act.digOut(found: Verdict, cells: { number }, state: State)
	local count, reason = strokes.Carve(grid, cells, "Dig", state)
	lastStroke = os.clock()
	forget()
	if count == 0 and reason then
		refuse(reason)
	else
		digging = { Kind = held :: string, Grid = grid, Plot = found.Spot.Plot }
		cursor = found.Spot.Plot
		Act.pin(found.Spot.Plot, 0, false)
		play("Dig")
		Feel.Buzz("Place")
		if reason then
			refuse(reason) -- not all of the room could be marked
		else
			toast("Your people dig the room first. Then build here!", "Info")
		end
	end
	refresh()
end

-- Lays the floor that is missing, and puts the thing on it.
function Act.layFloor(found: Verdict, cells: { number }, state: State)
	local count, reason, first = strokes.Carve(grid, cells, "Floor", state)
	lastStroke = os.clock()
	forget()
	local after = future()
	local short = if after then CityWords.Blocked(after, held :: string) else nil
	if count < #cells or short then
		refuse(short or reason or first or "A floor doesn't fit there.")
		refresh()
	else
		build({ Spot = { Plot = found.Spot.Plot, Turn = 0, Fits = true } })
	end
end

-- In a cavern: has the rock dug away or the ceiling raised where a building goes or stands.
function Act.makeRoom(what: string, kind: string, id: GridId, plot: number, face: number)
	local state = mine()
	if state == nil then
		return
	end
	local count, reason =
		Act.carve.Draw(id, if what == "Roof" then "Raise" else "Dig", CityCarve.Over(id, kind, plot, face), 1, state)
	lastStroke = os.clock()
	forget()
	if count == 0 or reason then
		refuse(reason or "That can't be done here.")
	else
		if held then
			Act.pin(plot, face, true)
			cursor, turn, turned = plot, face, true -- as the room is dug, or it may not fit afterwards
		end
		play("Dig")
		Feel.Buzz("Place")
		toast(
			if what == "Roof"
				then "Your people raise the ceiling first."
				else "Your people dig the room first. Then build here!",
			"Info"
		)
	end
	refresh()
end

local function place()
	local found, state = judge(), future()
	if found == nil or state == nil then
		refuse("No room left here. Try another part of you.")
	elseif found.Problem then
		refuse(found.Problem)
	elseif Act.see.Moving then
		Plan.putDown(found, state)
	elseif found.Spot.Fits then
		if Plan.short(state, held :: string) then
			Plan.planHeld(found, state, true)
		else
			build(found)
		end
	elseif found.Waits then
		toast(if found.Room == "Roof" then "They are still raising it." else "They are still digging here.", "Info")
	elseif found.Room then
		Act.makeRoom(found.Room, held :: string, grid, found.Spot.Plot, found.Spot.Turn)
	elseif found.Spot.Floor then
		Act.layFloor(found, found.Spot.Floor, state)
	elseif found.Spot.Dig then
		Act.digOut(found, found.Spot.Dig, state)
	end
end

-- Lays the road that is missing, and keeps the thing in hand; false if nothing of that kind is missing.
function Act.joinRoad(): boolean
	local found, state = if held then judge() else nil, future()
	local cells = if found and found.Road then found.Road.Missing else nil
	if found == nil or state == nil or cells == nil then
		return false
	end
	local spot = found.Spot
	local count, reason = strokes.Carve(grid, cells, "Road", state)
	lastStroke = os.clock()
	-- It stays where it is and as it is turned
	Act.pin(spot.Plot, spot.Turn, true)
	cursor, turn, turned = spot.Plot, spot.Turn, true
	forget()
	if count < #cells then
		refuse(reason or "A road can't go there.")
	else
		play("Place")
		Feel.Buzz("Place")
	end
	refresh()
	return true
end

-- The key beside the thing in hand: the road, else as the key in the bar.
function Act.help()
	if not Act.joinRoad() then
		place()
	end
end

function Act.turnHeld()
	if held and not isCave(grid) then
		local found = judge()
		turn = ((if found then found.Spot.Turn else turn) + 1) % 4
		-- It turns where it stands, also when nobody pointed there
		cursor = cursor or (if found then found.Spot.Plot else nil)
		turned = true
		Act.see.Offered = false
		if hover == nil and cursor then
			Act.pin(cursor, turn, true) -- turned with the key on the panel: it stays while the mouse is there
		end
		play("Pick")
		Feel.Buzz("Tap")
		forget()
		refresh()
	end
end

local function hold(kind: string?)
	held, turn, turned, digging = kind, 0, false, nil
	Plan.rowDrop()
	Act.check.Drop()
	local see = Act.see
	see.Moving, see.Rowing, see.Reach, see.Services, see.Lit = nil, false, nil, nil, {}
	see.Pin, see.Offered = nil, false
	if kind then
		see.Plan, see.List, see.Check, see.Tiles = nil, false, false, false
	end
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

-- Which road touches a building where it would stand, and which squares are missing if none leads to the town. Its door turns
-- to them unless the player has turned it.
function Plan.road(state: State, kind: string, spot: CityMath.Spot, kept: boolean): Road
	local touching, joined = Grid.Access(state, grid, kind, spot.Plot, spot.Turn)
	local road: Road = { Joined = joined, Touching = touching }
	if joined then
		return road
	end
	local there: Building = {
		Id = 0,
		Kind = kind,
		Grid = grid,
		Plot = spot.Plot,
		Turn = spot.Turn,
		Level = 1,
		Health = 1,
		Progress = 1,
		Work = 0,
	}
	local gap = Act.gap.Find(state, there)
	road.Rock = if gap and gap.Tool == "Dig" and gap.Grid == grid then #gap.Cells else nil
	local missing = Act.gap.Missing(state, there, CityUiConfig.RoadOffer)
	road.Missing = missing
	if missing and not kept and #touching == 0 then
		for more = 0, 3 do
			local face = (spot.Turn + more) % 4
			if
				table.find(Grid.Front(grid, kind, spot.Plot, face), missing[1])
				and Grid.Fits(state, grid, kind, spot.Plot, face)
			then
				spot.Turn = face
				break
			end
		end
	end
	return road
end

-- Another open part of the golem where a kind can stand, the one with room first.
-- `away`: only on the other side, in or out of the golem.
local function gridFor(state: State, kind: string, away: boolean?): GridId?
	local any: GridId? = nil
	for _, ground in CityWords.GridOrder do
		for _, id in if CityFloors.IsShelf(ground) then CityFloors.Of(ground) else { ground } do
			if state.Open[id] and CityWords.PlaceReason(kind, id) == nil and Act.isAway(id, true) == (away == true) then
				any = if any then any else id :: GridId
				if Grid.FindRoom(state, id, kind) then
					return id
				end
			end
		end
	end
	return any
end

local pick: (kind: string) -> ()
function pick(kind: string)
	local state = future()
	if state == nil then
		return
	end
	-- What can't be paid yet goes into the hand as well: it can be planned
	local reason = CityWords.Barred(state, kind)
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
		local over = if where == nil then gridFor(state, kind, true) else nil
		if over then
			hold(nil)
			if Act.cross(function()
				setGrid(over)
				pick(kind)
			end) then
				return
			end
		end
		if where == nil then
			hold(nil)
			Act.see.Tiles = true
			refresh()
			refuse(elsewhere)
			return
		end
		toast(`{elsewhere} Here is a good place!`, "Info")
		setGrid(where)
	else
		refresh()
	end
end

-- City planning -----------------------------------------------------------------------------------------

-- The kingdom as the thing in hand sees it: a building that is being moved is not in its own way.
function Plan.lifted(state: State): State
	local id = Act.see.Moving
	if id == nil then
		return state
	end
	local kept = Act.see.Lifted
	if kept and kept.From == state then
		return kept.State
	end
	local copy = table.clone(state)
	copy.Buildings = {}
	for _, building in state.Buildings do
		if building.Id ~= id then
			table.insert(copy.Buildings, building)
		end
	end
	Act.see.Lifted = { From = state, State = copy }
	return copy
end

-- Why the thing can't be paid at this moment, or nil. Then it is planned instead of built.
function Plan.short(state: State, kind: string): string?
	return if CityWords.Barred(state, kind) then nil else CityWords.Blocked(state, kind)
end

-- Homes and small things come in rows, once there are enough people to want streets.
function Plan.canRow(): boolean
	local state, kind = mine(), held
	if state == nil or kind == nil or Act.see.Moving or CityWords.Most(state) < CityUiConfig.PlanFrom then
		return false
	end
	local family = CityConfig[kind].Group
	return family == "Homes" or family == "Small"
end

function Plan.rowDrop()
	local see = Act.see
	if see.RowFrom then
		see.RowFrom, see.RowTo, see.RowKey, see.Row = nil, nil, false, {}
		verdictFor = nil
	end
end

function Plan.rowTo(cell: number)
	local see, state, kind = Act.see, future(), held
	local from = see.RowFrom
	if from == nil or state == nil or kind == nil or cell == see.RowTo then
		return
	end
	see.RowTo = cell
	see.Row = CityPlans.Row(state, grid, kind, from.Plot, from.Turn, cell, CityRules.MostRow)
	showHold(state, kind)
end

-- A finger or the pressed mouse moves with a thing in hand. True when that draws a row: with the mouse always, on touch
-- after the Row key. The row begins where the drag began.
function Plan.rowDrag(at: Pointer): boolean
	local see = Act.see
	if see.RowFrom == nil then
		if not Plan.canRow() or (at.Touch and not see.Rowing) then
			return false
		end
		local from = cellUnder(at.From)
		if from == nil then
			return false
		end
		cursor, verdictFor = from, nil
		local found = judge()
		if found == nil or found.Problem or found.Waits or not found.Spot.Fits then
			return false
		end
		see.RowFrom = { Plot = found.Spot.Plot, Turn = found.Spot.Turn }
	end
	local cell = cellUnder(at.Point)
	if cell then
		Plan.rowTo(cell)
	end
	return true
end

-- What was just laid out, in a word; and the next one shows on a free spot.
function Plan.laid(built: number, planned: number, reason: string?)
	lastStroke = os.clock()
	if built + planned == 0 then
		refuse(reason or "That doesn't fit there.")
	else
		play("Place")
		Feel.Buzz("Place")
		local waits = Act.plans.Waits()
		local text: string? = if reason
			then reason
			elseif planned == 0 then (if built > 1 then `{built} are being built.` else nil)
			elseif built > 0 then `{built} are being built, {planned} are planned for later.`
			elseif
				waits
			then `{if planned == 1 then "Planned" else `{planned} planned`}. Press Build them when you are ready.`
			elseif planned == 1 then "Planned. It is built when the goods are there."
			else `{planned} planned. They are built when the goods are there.`
		if text then
			toast(text, "Info")
		end
		settled, hover, cursor = hover, nil, nil
		Act.see.Pin, Act.see.Offered = nil, false
	end
	forget()
	local state = future()
	if held and state and CityWords.Barred(state, held) then
		hold(nil)
	end
	refresh()
end

-- The finger lifted, or the key: a row of two or more is laid out. False when there was none, and it is a tap as ever.
function Plan.rowEnd(): boolean
	local see = Act.see
	local row, from, kind, state = see.Row, see.RowFrom, held, future()
	Plan.rowDrop()
	if from == nil or #row < 2 or kind == nil or state == nil then
		return false
	end
	local built, planned, reason = Act.plans.Lay(state, CityPlans.Parts(kind, grid, row), not Act.plans.Waits())
	Plan.laid(built, planned, reason)
	return true
end

function Plan.toggleRow()
	Plan.rowDrop()
	Act.see.Rowing = not Act.see.Rowing
	play("Pick")
	if Act.see.Rowing then
		toast("Now drag where the row goes.", "Info")
	end
	refresh()
end

-- What planning changes of the card of the thing in hand: its key plans what can't be paid, a row has its number and
-- its price, a building that moves costs nothing, and the Plan and Row keys are there once they are useful.
function Plan.planHold(info: CityBuildView.Hold, state: State, kind: string, found: Verdict?)
	local see = Act.see
	local input = Screen.Input()
	local fits = found ~= nil and found.Problem == nil and found.Spot.Fits and not found.Waits
	info.Reach, info.Services = see.Reach, see.Services
	if see.Moving then
		local card = table.clone(info.Card)
		card.Name, card.Cost, card.Reason = `Move: {card.Name}`, {}, nil
		card.Text, card.Flow, card.Workers = "Moving is free. It keeps all it has.", { From = {} }, nil
		info.Card, info.Place, info.CanPlace = card, "Put it here", fits
		if fits then
			info.Status = if input == "Touch"
				then "Tap where it goes, then put it down."
				elseif input == "Keys" then "Click where it goes."
				else "Move it, then press A."
		elseif found and found.Problem == nil then
			info.Status, info.Good = found.Spot.Reason or "It only moves to where it fits.", false
		end
		return
	end
	local planner = CityWords.Most(state) >= CityUiConfig.PlanFrom
	local rows = Plan.canRow()
	local count = #see.Row
	if count > 1 then
		local cost, coins = KingdomSim.CostOf(state, kind)
		local paid = 0
		while
			paid < count
			and not Act.plans.Waits()
			and CityWords.Missing(CityWords.Cost(state, CityWords.StrokeCost(cost, paid + 1), coins * (paid + 1)))
				== nil
		do
			paid += 1
		end
		local card = table.clone(info.Card)
		card.Cost = CityWords.Cost(state, CityWords.StrokeCost(cost, count), coins * count)
		info.Card, info.Good = card, true
		info.Status = if paid == count
			then `{count} in a row. Let go to build them.`
			elseif paid == 0 then `{count} in a row. Let go to plan them.`
			else `{count} in a row: {paid} built now, {count - paid} planned.`
	elseif fits and Plan.short(state, kind) then
		info.Place, info.Good = "Plan it", true
		info.Status = if Act.plans.Waits() then "It waits with your other plans." else "Built when the goods are there."
	elseif fits and rows and input == "Keys" and not (found and found.Road and not found.Road.Joined) then
		info.Status = "Click where it goes. Drag for a row."
	end
	info.Plan = planner and fits and count <= 1
	info.Row = rows and input == "Touch"
	info.Rowing = see.Rowing
end

-- Lays the thing in hand out where the ghost stands: built if `now` and it can be paid, else planned.
function Plan.planHeld(found: Verdict, state: State, now: boolean)
	local kind = held :: string
	if now and Act.plans.Waits() and #Act.plans.List() == 0 then
		Act.plans.SetWait(false) -- nothing is left of what was waiting
	end
	local built, planned, reason = Act.plans.Lay(
		state,
		{ { Kind = kind, Grid = grid, Turn = found.Spot.Turn, Plots = { found.Spot.Plot } } },
		now and not Act.plans.Waits()
	)
	local family = CityConfig[kind].Group
	if built + planned > 0 and family ~= "Homes" and family ~= "Small" then
		hold(nil)
	elseif built + planned == 0 and #Act.plans.List() == 0 then
		Act.plans.SetWait(false)
	end
	Plan.laid(built, planned, reason)
end

-- The Plan key: lays the thing in hand out without building it. With the first plan the plans begin to wait.
function Plan.plan()
	local found, state = judge(), future()
	if held == nil or state == nil or Act.see.Moving then
		return
	elseif found == nil or found.Problem or found.Waits or not found.Spot.Fits then
		refuse(if found and found.Problem then found.Problem else "A plan goes where the thing fits.")
		return
	end
	if #Act.plans.List() == 0 then
		Act.plans.SetWait(true)
	end
	Plan.planHeld(found, state, false)
end

function Plan.openList()
	if #Act.plans.List() == 0 then
		toast("Nothing is planned yet.", "Info")
		return
	end
	release()
	hold(nil)
	inspecting, mapOpen = nil, false
	Act.see.Plan, Act.see.PlanAt, Act.see.List = nil, nil, true
	play("Pick")
	refresh()
end

-- L, or the left stick's click: plans the thing in hand, or shows the plans.
function Plan.planKey()
	local state = mine()
	if held == nil then
		Plan.openList()
	elseif state and CityWords.Most(state) >= CityUiConfig.PlanFrom then
		Plan.plan()
	end
end

-- The Move key of a building's card: it goes into the hand, and stands where it stood until it is put down.
function Plan.move()
	local state = future()
	local building = if state and inspecting then CityWords.Building(state, inspecting) else nil
	if building == nil or building.Id <= 0 then
		return
	end
	play("Pick")
	Feel.Buzz("Tap")
	hold(building.Kind)
	Act.see.Moving, Act.see.Lifted = building.Id, nil
	turn, turned, cursor = building.Turn, true, building.Plot
	forget()
	refresh()
end

function Plan.putDown(found: Verdict, state: State)
	local id = Act.see.Moving :: number
	local building = CityWords.Building(state, id)
	local spot = found.Spot
	if not spot.Fits then
		refuse(spot.Reason or "It only moves to where it fits.")
		return
	elseif building and building.Grid == grid and building.Plot == spot.Plot and building.Turn == spot.Turn then
		hold(nil) -- it stays
		refresh()
		return
	end
	local ok, reason = Act.plans.Move(state, id, grid, spot.Plot, spot.Turn)
	if not ok then
		refuse(reason or "It can't go there.")
		return
	end
	play("Place")
	Feel.Buzz("Place")
	lastStroke = os.clock()
	settled, hover = hover, nil
	hold(nil)
	forget()
	refresh()
end

-- Undo of a building set down by hand: (true) the site is gone, or will be the moment the server answers; (false, why)
-- it can't be; (false) there is none.
function Plan.unbuild(kind: string, id: GridId, plot: number): (boolean?, string?)
	for _, entry in pending do
		if entry.Kind == kind and entry.Grid == id and entry.Plot == plot and not entry.Undone then
			if entry.SentAt then
				-- On its way: off the screen now, and removed when it stands (TownStore.Changed below)
				entry.Undone = true
				controllers.StageController.Patch({ Removed = { entry.Key } })
				forget()
				return true, nil
			end
			dropPending(entry)
			return true, nil
		end
	end
	local state = mine()
	for _, building in if state then state.Buildings else {} do
		if building.Kind == kind and building.Grid == id and building.Plot == plot then
			if building.Progress >= 1 then
				return false, `The {CityConfig[kind].Name} is finished. Tap it to remove it.`
			end
			Remotes.FireServer("Remove", building.Id)
			return true, nil
		end
	end
	return false, nil
end

function Plan.rebuild(kind: string, id: GridId, plot: number, face: number): boolean
	for _, entry in pending do
		if entry.Undone and entry.Kind == kind and entry.Grid == id and entry.Plot == plot and entry.Turn == face then
			dropPending(entry) -- wanted after all: the one on its way is left standing
			Plan.site(kind, id, plot, face)
			pending[#pending].SentAt = entry.SentAt
			return true
		end
	end
	local state = future()
	if state == nil or not KingdomSim.CanBuild(state, kind, id, plot, face) then
		return false
	end
	Plan.site(kind, id, plot, face)
	return true
end

-- A sign for every plan here, and in check mode one for every building. True when these are all the signs there are.
function Plan.signs(state: State): boolean
	local ids: { [number]: boolean } = {}
	for _, seen in Act.plans.List() do
		ids[seen.Id] = seen.Grid == grid and seen.Id ~= Act.see.Plan
	end
	for _, building in if next(ids) then state.Buildings else {} do
		if ids[building.Id] then
			table.insert(marked, { Building = building, Look = "Plan" :: CityMarks.Look })
		end
	end
	if not Act.see.Check or inspecting then
		return false
	end
	for _, sign in CityCheck.Report(state, grid).Signs do
		table.insert(marked, sign)
	end
	return true
end

-- Asks what the place under the thing in hand is worth. True when there is a new answer to show.
function Plan.worth(state: State, kind: string, spot: CityMath.Spot, time: number): boolean
	local see = Act.see
	local config = CityConfig[kind]
	if config.Serves and config.Range then
		local cover, new = Act.check.Cover(state, kind, grid, spot.Plot, spot.Turn, time, see.Moving)
		if new and cover then
			local lit: { Building } = {}
			for _, id in cover.Homes do
				local home = CityWords.Building(state, id)
				if home and #lit < CityUiConfig.HomesLit then
					table.insert(lit, home)
				end
			end
			see.Reach, see.Services, see.Lit = CityCheck.ReachText(cover), nil, lit
			return true
		end
	elseif kind == "House" and #CityCheck.Services(state, {}) > 0 then
		local around, new = Act.check.Around(state, grid, spot.Plot, spot.Turn, time)
		if new and around then
			see.Services = CityCheck.Services(state, around)
			return true
		end
	end
	return false
end

-- A plan whose card is open may have got its own id from the server by now, or be gone.
function Plan.keepPlan()
	local see = Act.see
	local at = see.PlanAt
	local list = Act.plans.List()
	see.List = see.List and #list > 0
	if see.Plan == nil or at == nil then
		see.Plan, see.PlanAt = nil, nil
		return
	end
	see.Plan, see.PlanAt = nil, nil
	for _, seen in list do
		if seen.Kind == at.Kind and seen.Grid == at.Grid and seen.Plot == at.Plot then
			see.Plan, see.PlanAt = seen.Id, seen
		end
	end
end

-- The pages of the panel that planning adds.
function Plan.showPlans(state: State, mode: CityBuildView.Mode)
	local at = Act.see.PlanAt
	local waits = Act.plans.Waits()
	if mode == "Plan" and at then
		local parts = CityWords.KindCost(state, at.Kind)
		local missing = CityWords.Missing(parts)
		view.SetPlan({
			Title = `Planned: {CityConfig[at.Kind].Name}`,
			Text = if waits
				then "Laid out for later. Build it now if you like."
				elseif missing then `{missing} Then it is built.`
				else "Your people start on it very soon.",
			Cost = parts,
			CanBuild = missing == nil,
		})
	elseif mode == "Plans" then
		local goods: { [string]: number }, coins = {}, 0
		local list = Act.plans.List()
		for _, seen in list do
			local cost, price = KingdomSim.CostOf(state, seen.Kind)
			for good, amount in cost do
				goods[good] = (goods[good] or 0) + amount
			end
			coins += price
		end
		local parts = CityWords.Cost(state, goods, coins)
		view.SetPlans({
			Count = #list,
			Waits = waits,
			Cost = parts,
			Text = if waits
				then "Laid out and waiting. Build them when you are ready."
				elseif CityWords.Missing(parts) then "Built one by one, as the goods come in."
				else "Your people build them one by one.",
		})
	elseif mode == "Check" then
		local report = CityCheck.Report(state, grid)
		view.SetCheck({
			Title = `Check: {GridConfig.Grids[grid].Name}`,
			Text = report.Text,
			Problems = report.Problems,
		})
	end
end

function Plan.planUnder(point: Vector2): CityPlans.Seen?
	if not isCave(grid) then
		local there = Act.under(point)
		for _, seen in if there then Act.plans.List() else {} do
			if there and seen.Id == there.Id then
				return seen
			end
		end
		return nil
	end
	local cell = cellUnder(point)
	return if cell then Act.plans.At(grid, cell) else nil
end

function Plan.openPlan(seen: CityPlans.Seen)
	inspecting, mapOpen = nil, false
	Act.see.Plan, Act.see.PlanAt, Act.see.List, Act.see.Tiles = seen.Id, seen, false, false
	Act.see.AsideAt, Act.see.AsideTries = 0, 0
	play("Pick")
	refresh()
end

function Plan.closePlan()
	Act.see.Plan, Act.see.PlanAt, Act.see.List = nil, nil, false
	refresh()
end

function Plan.planBuild()
	local state, id = future(), Act.see.Plan
	if state == nil or id == nil then
		return
	end
	local ok, reason = Act.plans.BuildNow(state, id)
	if ok then
		play("Place")
		Feel.Buzz("Place")
		Act.see.Plan, Act.see.PlanAt = nil, nil
	else
		refuse(reason or "Not yet.")
	end
	forget()
	refresh()
end

function Plan.planCancel()
	local id = Act.see.Plan
	if id == nil then
		return
	end
	local count, reason = Act.plans.Unplan({ id })
	if count > 0 then
		play("Removed")
		Act.see.Plan, Act.see.PlanAt = nil, nil
	else
		refuse(reason or "That plan is gone.")
	end
	forget()
	refresh()
end

-- "Build them", or "Wait".
function Plan.plansGo()
	local wait = not Act.plans.Waits()
	Act.plans.SetWait(wait)
	play(if wait then "Pick" else "Place")
	toast(
		if wait then "They wait. Nothing is built until you say so." else "Your people build them, one by one.",
		"Info"
	)
	forget()
	refresh()
end

function Plan.plansClear()
	local count, reason = Act.plans.Clear()
	if count > 0 then
		play("Removed")
		toast(`{if count == 1 then "1 plan" else `{count} plans`} cleared.`, "Info")
		Act.see.List = false
	else
		refuse(reason or "Nothing is planned.")
	end
	forget()
	refresh()
end

-- Check mode: a sign over every building of this part of the golem, and the worst problems in a line.
function Plan.checkMode()
	local state = mine()
	if state == nil or CityWords.Most(state) < CityUiConfig.CheckFrom then
		return
	end
	release()
	local on = not Act.see.Check
	if on then
		hold(nil)
		tool = "Place"
	end
	mapOpen, inspecting = false, nil
	Act.see.Plan, Act.see.PlanAt, Act.see.List, Act.see.Check = nil, nil, false, on
	play("Pick")
	forget()
	refresh()
end

-- A key of the line of problems: to the building, with its card open.
-- A building without a road: to what is really missing, wherever that is, with the tool for it in hand (Ui/CityGap).
-- The first tap on its sign leads there and says what it is; the next one opens its card like any other.
function Plan.leads(building: Building): boolean
	local state = mine()
	if state == nil or building.Lacks ~= "Road" or building.Progress < 1 or Act.see.Led == building.Id then
		return false
	end
	local gap = Act.gap.Find(state, building)
	if gap == nil then
		return false
	end
	Act.see.Led = building.Id
	release()
	if gap.Grid ~= grid then
		setGrid(gap.Grid)
	end
	held, inspecting, mapOpen, tool = nil, nil, false, gap.Tool
	brushes[gap.Tool] = 1 -- a few marked squares, not a room
	lookFor = gap.Cells[1]
	play("Pick")
	toast(Act.gap.Words(building, gap), "Info")
	forget()
	refresh()
	return true
end

function Plan.showProblem(id: number)
	local state = mine()
	local building = if state then CityWords.Building(state, id) else nil
	if building == nil then
		return
	end
	if measure() then
		controllers.CameraController.Show(CityMath.FromMiddle(grid, building.Plot))
	end
	inspect(building)
end

-- The others of a row: the ghost shows the first, squares on the ground show where the rest will stand.
function Draw.row(kind: string, row: { CityPlans.Spot })
	if #row < 2 then
		return
	end
	local size = math.max(9, Draw.widthOf(row[1].Plot) * 0.8)
	for index = 2, #row do
		for _, cell in Grid.Footprint(grid, kind, row[index].Plot, row[index].Turn) do
			Draw.dot(Draw.middle(cell), size, Theme.Leaf, 0.3, true)
		end
	end
end

function Act.undo()
	release()
	local state = future()
	local done, reason = false, nil :: string?
	if state then
		done, reason = Act.plans.Undo(grid, state)
	end
	if done then
		play("Undo")
		Feel.Buzz("Tap")
		if reason then
			toast(reason, "Info")
		end
	else
		refuse(reason or "Nothing to undo.")
	end
	lastStroke = os.clock()
	forget()
	refresh()
end

function Act.redo()
	release()
	local state = future()
	local done, reason = false, nil :: string?
	if state then
		done, reason = Act.plans.Redo(grid, state)
	end
	if done then
		play("Pick")
		Feel.Buzz("Tap")
	else
		refuse(reason or "Nothing to do again.")
	end
	lastStroke = os.clock()
	forget()
	refresh()
end

function Act.setBrush(brush: CityBuildView.Brush)
	release()
	brushes[tool] = brush
	play("Pick")
	refresh()
end

-- Everywhere: what is not dug yet stays rock. Can be undone, one part of the golem at a time.
function Act.stopDigging()
	release()
	local state = future()
	if state == nil then
		return
	end
	for id, list in state.Marks or {} do
		if id ~= grid and not CityFloors.IsStorey(id) then
			strokes.Carve(id, list, "Unmark", state)
		end
	end
	if not CityFloors.IsStorey(grid) then
		strokes.Carve(grid, (state.Marks and state.Marks[grid]) or {}, "Unmark", state)
	end
	digging = nil
	play("Undo")
	Feel.Buzz("Tap")
	forget()
	refresh()
end

function Act.repair()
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

function Act.rise()
	local state = mine()
	local building = if state and inspecting then CityWords.Building(state, inspecting) else nil
	local info = if state and building then CityWords.Rise(state, building) else nil
	if building == nil or info == nil then
		return
	elseif not info.Can then
		refuse(info.Text)
		return
	elseif info.Roof then
		Act.makeRoom("Roof", building.Kind, info.Roof, building.Plot, building.Turn)
		return
	end
	Remotes.FireServer("Rise", building.Id)
	play("Place")
	Feel.Buzz("Place")
end

function Act.remove()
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

-- Looking ------------------------------------------------------------------------------------------------

-- The room that is left for the view. CameraController fits the grid into it anew when the size changes, so a hair more or
-- less makes it look at CityMath.SetWhole again.
local hair = 0
local function setFree(anew: boolean)
	local current = layout
	if current == nil then
		return
	end
	hair = if anew then 0.02 - hair else hair
	local free = current.Free
	Act.eye.SetScale(mount.Scale)
	controllers.CameraController.SetFree(
		mount.ToScreen(Vector2.new(free.X + free.W / 2, free.Y + free.H / 2)) + GuiService:GetGuiInset(),
		Vector2.new(free.W + hair, free.H) * mount.Scale
	)
end

-- Brings the view so near that cells are easy to hit, with one of them in the middle. The camera has just turned to the
-- grid and stands over its middle.
function Act.comeNear(cell: number)
	local current, camera, eye = layout, workspace.CurrentCamera, controllers.CameraController
	if current == nil or camera == nil then
		return
	elseif not isCave(grid) then
		-- The city view opens aslant over that cell (Ui/CityOrbit)
		Act.eye.LookAt(cell, true)
		return
	end
	local free, cave = current.Free, isCave(grid)
	local middle = mount.ToScreen(Vector2.new(free.X + free.W / 2, free.Y + free.H / 2)) + GuiService:GetGuiInset()
	local perPixel = CityMath.UnitsPerPixel(
		grid,
		camera.ViewportSize.Y,
		middle - camera.ViewportSize / 2,
		Vector2.new(free.W, free.H) * mount.Scale
	)
	local pixels = (
		if cave
			then CityUiConfig.CavePixels
			elseif GridConfig.Grids[grid].Shelf then CityUiConfig.ShelfPixels
			else CityUiConfig.DeckPixels
	) * mount.Scale
	local zoom = math.max(GridConfig.Cell / perPixel / pixels, UiConfig.CaveZoomMin)
	if zoom > CityUiConfig.NearZoomMost then
		-- A big screen: perhaps all of the grid has cells of that size
		local share = if GridConfig.Grids[grid].Shelf then CityUiConfig.ShelfShare else CityUiConfig.NearShare
		if zoom * share >= 1 then
			Act.seeWhole()
			lookedAt = cell
			return
		end
		zoom = CityUiConfig.NearZoomMost
	end
	eye.Zoom(1e-6) -- all the way in, so that the next step counts from there
	eye.Zoom(zoom / UiConfig.CaveZoomMin)
	local way = CityMath.FromMiddle(grid, cell)
	local fov = if cave then UiConfig.CaveFieldOfView else CityUiConfig.DeckFieldOfView
	farthest = perPixel * camera.ViewportSize.Y / 2 / math.tan(math.rad(fov) / 2) * UiConfig.CaveZoomMax * scale
	settledAt = os.clock() + 1.5
	eye.Pan(CityMath.Unslide(grid, way, eye.Yaw(), CityUiConfig.Views[grid].Pitch) / (perPixel * zoom))
end

local function lookAt(cell: number)
	whole, lookFor, farthest = false, cell, math.huge
	CityMath.SetWhole(false)
	setFree(true)
	controllers.CameraController.FocusDistrict(grid)
end

-- All of the grid at once, and back to where the player was.
function Act.seeWhole()
	local state, current = mine(), layout
	if state == nil or current == nil or not measure() then
		return
	end
	if not isCave(grid) then
		-- The city view zooms out by itself, and comes back to where it was
		if Act.eye.IsWhole() then
			Act.eye.LookAt(lookedAt or CityMath.Home(state, grid))
		else
			local seen =
				pointOn(Vector2.new(current.Free.X + current.Free.W / 2, current.Free.Y + current.Free.H / 2), false)
			lookedAt = if seen then CityMath.CellAt(grid, seen) else nil
			Act.eye.Whole()
		end
		return
	elseif whole then
		lookAt(lookedAt or CityMath.Home(state, grid))
		return
	end
	local free = current.Free
	local at = pointOn(Vector2.new(free.X + free.W / 2, free.Y + free.H / 2), false)
	lookedAt = if at then CityMath.CellAt(grid, at) else nil
	whole = true
	CityMath.SetWhole(true)
	setFree(true)
	controllers.CameraController.Zoom(1e6)
end

-- Zoomed out as far as the near view goes, the whole grid comes into view.
function Act.leadOver(time: number)
	local current, camera = layout, workspace.CurrentCamera
	if whole or current == nil or camera == nil or base == nil or time < settledAt or not isCave(grid) then
		return
	end
	local free = current.Free
	local at = pointOn(Vector2.new(free.X + free.W / 2, free.Y + free.H / 2), false)
	if at then
		local cell = CityMath.CellAt(grid, at)
		local there = if cell then Grid.Place(grid, cell) else nil
		if there and isCave(grid) then
			there = Vector3.new(there.X, there.Y, CityMath.Front(grid)) -- the face of the rock, not the room behind
		end
		if there and (camera.CFrame.Position - (base :: CFrame) * (there * scale)).Magnitude > farthest * 0.97 then
			Act.seeWhole()
		end
	end
end

-- Going from part to part ----------------------------------------------------------------------------

-- How many keys for floors this ground may need: 0 where there is only one; nil in a game without floors above each other.
function Act.floorsOf(id: GridId): number?
	if #CityFloors.Of("Chest") == 1 then
		return nil
	end
	local count = #CityFloors.Of(id)
	return if count > 1 then count else 0
end

function relayout()
	if canvas.W <= 0 then
		return
	end
	-- Open land fills the screen; the caves keep their panel beside them
	local new = if isCave(grid)
		then CityLayout.Build(canvas.W, canvas.H)
		else CityLayout.City(canvas.W, canvas.H, if Carve.Is(grid) then CAVERN_KEYS else nil, Act.floorsOf(grid))
	layout = new
	Act.see.LaidFor = Act.floorsOf(grid)
	Act.see.LaidRock = Carve.Is(grid)
	view.Apply(new, canvas.Input)
	marks.Apply(new.Free, canvas.Input, CityMarks.Taken(new))
	if isOpen then
		setFree(false)
	end
	CityController.Relaid:Fire()
end

-- Caverns lie on the hero's stage alone (CAVERNS.md): from a golem's body they can't be planned in, and the camera would
-- have nothing to look at. Says so, and whether that is so for this grid.
function Act.isAway(id: GridId, quiet: boolean?): boolean
	local hero = controllers.InsideController
	-- The stage has the decks as well, under no sky: without walking there on foot they are planned outside
	local under = Inside.On() and not Act.onFoot and hero ~= nil and hero.IsInside()
	if CityMath.IsThere(hostNow(), id) and not (under and GridConfig.Grids[id].Kind == "Deck") then
		return false
	end
	if not quiet then
		toast(`{GridConfig.Grids[id].Name} lies deep inside your golem. Go in to build there!`, "Info")
	end
	return true
end

-- To the other side, in or out of the golem, with the city view open there again; then `next` happens. Going inside is no
-- walk (InsideConfig.OnFoot), so whatever lies there is one tap away. False when that can't be done.
function Act.cross(next: () -> ()): boolean
	local hero = controllers.InsideController
	if not Inside.On() or Act.onFoot or hero == nil or controllers.TownStore.IsFighting() then
		return false
	end
	local inside = hero.IsInside()
	if isOpen then
		Act.close(true) -- inside that asks for the way out as well
	elseif inside then
		hero.Toggle()
	end
	if not inside then
		hero.Toggle()
	end
	Act.see.Crossing = { Next = next, Since = os.clock(), Inside = not inside }
	return true
end

-- What was to happen after crossing, once we are there. Forgotten when it takes too long: the server said no.
function Act.crossed(): (() -> ())?
	local crossing = Act.see.Crossing
	local hero = controllers.InsideController
	if crossing == nil or hero == nil then
		return nil
	elseif os.clock() - crossing.Since > CityUiConfig.CrossSeconds then
		Act.see.Crossing = nil
		return nil
	elseif hero.IsInside() ~= crossing.Inside then
		return nil
	end
	return crossing.Next
end

-- From a cave to open land, and back, the screen is laid out anew.
function Act.fitLayout()
	if
		layout
		and (
			(layout.City == true) == isCave(grid)
			or Act.see.LaidRock ~= Carve.Is(grid)
			or Act.see.LaidFor ~= Act.floorsOf(grid)
		)
	then
		relayout()
	end
end

function setGrid(id: GridId)
	if Act.isAway(id, true) then
		local state = mine()
		id = if state and state.Open[lastDeck] then lastDeck else CityUiConfig.FirstGrid
	end
	release()
	local stays = isOpen
		and grid ~= id
		and CityFloors.Ground(grid) == CityFloors.Ground(id)
		and not CityFloors.IsShelf(id)
	grid = id
	Act.see.Tiles, Act.see.AsideAt, Act.see.AsideTries = false, 0, 0
	Act.fitLayout()
	cursor, inspecting, mapOpen, turned, digging = nil, nil, false, false, nil
	Act.see.Plan, Act.see.List = nil, false
	if GridConfig.Grids[id].Kind == "Deck" then
		lastDeck = id
	end
	local state = mine()
	if state and tool ~= "Place" and not table.find(CityWords.Tools(state, id), tool) then
		-- From rock to open land the brush changes with the ground
		tool = if CityFloors.IsStorey(id) then "Floor" elseif CityLand.IsRock(id) then "Dig" else "Road"
	end
	if held and CityWords.PlaceReason(held, id) then
		held, Act.see.Moving = nil, nil
	end
	marks.Clear()
	forget()
	controllers.StageController.SetFocus(id)
	if state and stays then
		controllers.CameraController.FocusDistrict(id) -- the same place on another floor
	elseif state then
		lookAt(CityMath.Home(state, id))
	end
	refresh()
end

function Act.turnView(direction: number)
	if isCave(grid) then
		Act.stepGrid(direction)
	else
		Act.eye.Eighth(direction)
	end
end

function Act.stepGrid(direction: number)
	local state = mine()
	if state == nil then
		return
	end
	local order = CityWords.GridOrder
	local index = table.find(order, CityFloors.Ground(grid)) or 1
	for _ = 1, #order do
		index = (index - 1 + direction) % #order + 1
		if state.Open[order[index]] and not Act.isAway(order[index], true) then
			break
		end
	end
	play("Pick")
	if order[index] ~= CityFloors.Ground(grid) then
		setGrid(order[index])
	end
end

-- One floor up or down in the same cave
function Act.stepFloor(way: number)
	local state = mine()
	local id = if state then CityFloors.Step(state, grid, way) else nil
	if id then
		play("Pick")
		setGrid(id)
	end
end

-- The stairs don't fit yet: shows where they will stand. Is only the ceiling too low there, a second press has it raised.
function Act.roomForStairs(state: State, id: GridId, floor: CityFloors.Floor)
	local low, way = KingdomSim.LowForStorey(state, id)
	local cavern = CityFloors.Ground(id)
	lookFor = way -- floors above each other count their cells alike
	refresh()
	if #low == 0 then
		refuse(floor.Text)
		return
	elseif CityCarve.Raises(state, cavern, low) then
		toast("They are still raising the ceiling for the stairs.", "Info")
		return
	end
	local now = os.clock()
	if Act.see.LowFloor ~= id or now - Act.see.LowAt > CityUiConfig.FloorAskSeconds then
		Act.see.LowFloor, Act.see.LowAt = id, now
		play("Pick")
		toast(`The ceiling is too low for stairs here. Press the + of floor {floor.Number} again to raise it.`, "Info")
		return
	end
	Act.see.LowFloor = nil
	local count, reason = Act.carve.Draw(cavern, "Raise", CityCarve.Through(cavern, low), 1, state)
	lastStroke = os.clock()
	if count == 0 then
		refuse(reason or "That can't be done here.")
	else
		play("Dig")
		Feel.Buzz("Place")
		Act.see.RaisedFor = id
		toast("Your people raise the ceiling. They tell you when the stairs fit!", "Info")
	end
	refresh()
end

-- The key of a floor that isn't there yet: the server is asked for it, and the view goes there once it is.
function Act.newFloor(id: string)
	local state = mine()
	if state == nil then
		return
	end
	for _, floor in CityFloors.List(state, id :: GridId) do
		if floor.Id == id and floor.Look == "New" then
			local now = os.clock()
			if floor.Can and (Act.see.PricedFloor ~= id or now - Act.see.PricedAt > CityUiConfig.FloorAskSeconds) then
				-- It costs a lot: the first press names the price, the second builds
				Act.see.PricedFloor, Act.see.PricedAt = id, now
				play("Pick")
				toast(
					`Stairs to floor {floor.Number} cost {CityFloors.Price(id :: GridId)}. Press again to build.`,
					"Info"
				)
			elseif floor.Can then
				Act.see.PricedFloor = nil
				play("Place")
				Act.see.NewFloor, Act.see.AskedAt = floor.Id :: GridId, os.clock()
				Remotes.FireServer("OpenStorey", id)
			else
				Act.roomForStairs(state, id :: GridId, floor)
			end
			return
		end
	end
end

-- The floor that was asked for is there: to it, unless the player has gone on to something else.
function Act.meetFloor(state: State)
	local raised: GridId? = Act.see.RaisedFor
	if raised and #(KingdomSim.LowForStorey(state, raised)) == 0 then
		Act.see.RaisedFor = nil
		if state.Open[raised] ~= true then
			toast(
				`The ceiling is high enough now. Press the + of floor {table.find(CityFloors.Of(raised), raised)} for stairs!`,
				"Good"
			)
		end
	end
	local id: GridId? = Act.see.NewFloor
	if id and state.Open[id] == true then
		Act.see.NewFloor = nil
		if isOpen and CityFloors.Ground(id) == CityFloors.Ground(grid) and not pointer and not held then
			setGrid(id)
			if tool ~= "Floor" then
				setTool("Floor")
			end
			lookAt(CityMath.Home(state, id)) -- to its stairs, where the floor begins
		end
	elseif id and os.clock() - Act.see.AskedAt > UiConfig.PendingSeconds then
		Act.see.NewFloor = nil
	end
end

function Act.go(id: string)
	local state = mine()
	if state and not state.Open[id :: GridId] then
		refuse(Grid.Closed(id :: GridId))
	elseif not Act.isAway(id :: GridId, true) then
		play("Pick")
		setGrid(id :: GridId)
	elseif not Act.cross(function()
		setGrid(id :: GridId)
	end) then
		Act.isAway(id :: GridId) -- says where it is
	end
end

-- What a request asks for goes into the hand, wherever that is.
-- In a cavern: brings the rock into view that a first house needs away, where the hand will show it.
function Act.lookAtRock()
	local state = future()
	if state and Carve.Is(grid) then
		local _, _, _, rock = Grid.FindRoom(state, grid, "House")
		if rock and #rock > 0 then
			lookFor = rock[math.ceil(#rock / 2)]
		end
	end
end

local takeUp: (goal: CityWords.Goal) -> ()
function takeUp(goal: CityWords.Goal)
	local state = future()
	local where: GridId = if goal.Grid then goal.Grid else grid
	if state == nil then
		return
	elseif Act.isAway(where, true) then
		if Act.cross(function()
			takeUp(goal)
		end) then
			return
		end
		Act.isAway(where)
		held, tool = nil, "Place"
		setGrid(where)
		return
	end
	local tiles = false
	if goal.Building then
		held, tool, inspecting = nil, "Place", nil
	elseif goal.Tool then
		held, tool = nil, goal.Tool :: Tool
	elseif goal.Kind then
		if CityWords.Blocked(state, goal.Kind) == nil then
			hold(goal.Kind)
		else
			held, tool, tiles = nil, "Place", true
			group = CityConfig[goal.Kind].Group
		end
	end
	setGrid(where)
	if tiles and not isCave(grid) then
		Act.see.Tiles = true -- its tile says what is missing
		refresh()
	end
	if goal.Building then
		inspecting = goal.Building
		refresh()
	end
	local building = if inspecting then CityWords.Building(state, inspecting) else nil
	if goal.Floor then
		lookFor = goal.Cell
		Act.newFloor(goal.Floor)
	elseif goal.Cell then
		lookFor = goal.Cell
		if goal.Way then
			Act.see.Step = goal.Step
			toast(goal.Way, "Info")
		end
	elseif building then
		lookFor = building.Plot
	elseif held then
		local found = judge()
		lookFor = if found then found.Spot.Plot else lookFor
	elseif tool == "Dig" then
		Act.lookAtRock()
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
			if strokes.Busy() or Act.carve.Busy() or #sent >= MAX_CALLS then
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
function Draw.dot(point: Vector2?, size: number, color: Color3, transparency: number, square: boolean?)
	if point == nil or layout == nil or not within(point, layout.Free) then
		return
	end
	local index = #dots + 1
	local entry: CityMarks.Dot = dotPool[index]
	if entry == nil then
		local new: CityMarks.Dot = { Position = point, Size = size, Color = color, Transparency = transparency }
		entry = new
		dotPool[index] = new
	end
	entry.Position, entry.Size, entry.Color, entry.Transparency = point, size, color, transparency
	entry.Square = square
	dots[index] = entry
end

-- The cells the hand shows: a room or a way that was asked for and is not there yet. Until the player has dug a little it
-- shows a room in any case.
function Draw.hintCells(state: State): { number }?
	if pointer or holding or os.clock() - lastStroke < CityUiConfig.HintRestSeconds then
		return nil
	end
	local goal, request = goalNow(), state.Request
	local asked = goal ~= nil and goal.Tool == tool and (goal.Grid == nil or goal.Grid == grid)
	local learning = tool == "Dig" and grid == GridConfig.Heart.Grid and CityLand.IsLearning(state)
	-- What a building lacks to the roads comes first, once the player was led to it
	local led = if Act.see.Led then CityWords.Building(state, Act.see.Led) else nil
	local gap = if led and led.Lacks == "Road" then Act.gap.Find(state, led) else nil
	if gap and gap.Grid == grid and gap.Tool == tool then
		if wayKept and hintFor == -(led :: Building).Id then
			return wayKept
		end
		hintFor = -(led :: Building).Id
		local waiting = if tool == "Dig" then CityLand.Set(state, grid) else {}
		local missing: { number } = {}
		for _, cell in gap.Cells do
			if not waiting[cell] then
				table.insert(missing, cell)
			end
		end
		wayKept = missing
		return missing
	elseif not asked and not learning then
		return nil
	end
	local id = if request then request.Id else 0
	if wayKept and hintFor == id then
		return wayKept
	end
	hintFor = id
	local cells: { number } = {}
	if asked and goal and goal.Cells then
		cells = goal.Cells
	elseif asked and goal and goal.Cell then
		cells = CityMath.WayTo(state, grid, goal.Cell)
	elseif tool == "Dig" then
		local _, _, room, rock = Grid.FindRoom(state, grid, "House")
		room = rock or room -- in a cavern the third is the road to its door
		local waiting = CityLand.Set(state, grid)
		for _, cell in room do
			if not waiting[cell] then
				table.insert(cells, cell)
			end
		end
	end
	wayKept = cells
	return cells
end

-- About how wide a cell is on the screen, near this one.
function Draw.widthOf(cell: number): number
	local column = Grid.At(grid, cell)
	local here, beside = middleOf(cell), middleOf(if column > 1 then cell - 1 else cell + 1)
	return if here and beside then (here - beside).Magnitude else 24
end

-- The rectangle being drawn: a plate over the face of the rock, its rim in dots on open ground.
function Draw.box(corner: Vector2, to: Vector2)
	local box = CityMath.BoxOf(grid, corner, to)
	if box == nil then
		return
	end
	if isCave(grid) then
		local info, cell = GridConfig.Grids[grid], GridConfig.Cell
		local x, y, front = info.Center.X - info.Columns / 2 * cell, info.Center.Y, CityMath.Front(grid)
		local a = project(Vector3.new(x + (box.Left - 1) * cell, y + (box.Bottom - 1) * cell, front))
		local b = project(Vector3.new(x + box.Right * cell, y + box.Top * cell, front))
		if a and b then
			marks.SetFootprint({ Low = a:Min(b), High = a:Max(b), Plate = true, Good = tool ~= "Fill" })
		end
		return
	end
	for row = box.Bottom, box.Top do
		local rim = row == box.Bottom or row == box.Top
		for column = box.Left, box.Right, if rim then 1 else math.max(1, box.Right - box.Left) do
			Draw.dot(middleOf(Grid.Cell(grid, column, row)), 11, Theme.Honey, 0.15)
		end
	end
end

-- The round brush: its rim on the ground under the finger, and what will be rock again.
function Draw.free(at: Pointer?)
	local state = mine()
	if state == nil then
		return
	end
	local place = if at then at.At elseif hover and Screen.Input() == "Keys" then Act.freeOn(hover) else nil
	if place == nil and cursor then
		local column, row = Grid.At(grid, cursor)
		place = Vector2.new(column - 0.5, row - 0.5)
	end
	local config = CityUiConfig.Carve
	local covered = Act.carve.Covered(state)
	local every = math.max(1, math.ceil(#covered / config.CoverDots))
	for index = 1, #covered, every do
		local x, y = Carve.Middle(grid, covered[index])
		Draw.dot(Act.freeSeen(Vector2.new(x, y), state), 9, Theme.Stone, 0.15)
	end
	if place then
		local size = brushes[tool]
		local radius = CarveConfig.Radius[if type(size) == "number" then size else 2] or CarveConfig.Radius[2]
		for index = 1, config.Rim do
			local angle = index / config.Rim * math.pi * 2
			local rim = place + Vector2.new(math.cos(angle), math.sin(angle)) * radius
			Draw.dot(Act.freeSeen(rim, state, place), 7, Theme.Honey, 0.05)
		end
	end
end

function Draw.paint(state: State, time: number)
	local still = GuiService.ReducedMotionEnabled
	local at = pointer
	local handAt: Vector2?, pressed = nil, false
	local handWay: any = nil
	local hintAt: Vector2? = nil
	-- What waits to be dug is chalk on the rock itself (City/CityRenderer, by way of StageController.Patch): no dots for it
	if tool == "Dig" and not Act.isFree() then
		local cells = edge or CityMath.Edge(state, grid)
		edge = cells
		local near = if at then at.Point elseif cursor then middleOf(cursor) else nil
		for _, cell in cells do
			local point = middleOf(cell)
			local far = if near and point then math.clamp((point - near).Magnitude / 90, 0, 1) else 1
			Draw.dot(point, 7 - far * 2, Theme.OnColor, 0.2 + far * 0.4)
		end
	end
	local cells = Draw.hintCells(state)
	if cells and #cells > 0 then
		local breath = if still then 0 else 0.12 * math.sin(time * 4)
		for _, cell in cells do
			Draw.dot(middleOf(cell), 11, Theme.Honey, 0.3 + breath)
		end
		hintAt = middleOf(cells[1])
		if Screen.Input() ~= "Gamepad" then
			-- Down, over the cells and up again
			local along = (time % (UiConfig.HintStrokeSeconds + 0.7)) / UiConfig.HintStrokeSeconds
			pressed = along < 1
			local index = 1 + math.min(along, 1) * (#cells - 1)
			local before, after =
				middleOf(cells[math.floor(index)]), middleOf(cells[math.min(#cells, math.floor(index) + 1)])
			handAt = if before and after then before:Lerp(after, index % 1) else nil
			local points = {}
			for _, cell in cells do
				local point = middleOf(cell)
				if point then
					table.insert(points, point)
				end
			end
			handWay = if #points > 0 then marks.HandWay(points) else nil
		end
	end
	local teaches = hintAt ~= nil and tool == "Dig" and CityLand.IsLearning(state)
	if teaches and not Act.see.Teaches then
		view.OpenHeader(false) -- one thing at a time: the request folds up for the hint
	end
	Act.see.Teaches = teaches
	local card = view.OpenCard()
	if
		card
		and handAt
		and handAt.X > card.X - 20
		and handAt.X < card.X + card.W
		and handAt.Y > card.Y - 20
		and handAt.Y < card.Y + card.H
	then
		handAt = nil
	end
	marks.SetHand(handAt, pressed)
	if teaches then
		local lift = if still then 0 else math.sin(time * 5) * 4
		marks.SetHint(
			"These are your caves. Drag over the rock, and your people dig!",
			hintAt,
			lift,
			card,
			if handAt then handWay else nil
		)
	else
		marks.SetHint(nil, nil, 0)
	end
	-- The ring: around what the brush covers, and wider than the thumb that hides it
	local brush = brushes[tool] or 1
	local across = if type(brush) == "number" then brush else 1
	if Act.isFree() then
		marks.SetRing(nil, 0, Theme.Honey)
		Draw.free(at)
	elseif at and at.Box and at.At then
		marks.SetRing(nil, 0, Theme.Honey)
		Draw.box(at.Box, at.At)
	elseif at and at.Painting and at.Touch then
		marks.SetRing(at.Point, 58, Theme.Honey)
	elseif cursor then
		local here = middleOf(cursor)
		local column, row = Grid.At(grid, cursor)
		if here and across == 2 and Grid.Within(grid, column + 1, row + 1) then
			here = here:Lerp(middleOf(Grid.Cell(grid, column + 1, row + 1)) or here, 0.5)
		end
		local good = holding or at ~= nil or (CityLand.CanPaint(state, grid, cursor, tool :: KingdomTypes.Tool))
		marks.SetRing(
			here,
			math.max(14, Draw.widthOf(cursor) * across * 1.05),
			if good then Theme.Honey else Theme.Stone
		)
	else
		marks.SetRing(nil, 0, Theme.Honey)
	end
end

-- The corners of a building on the screen.
function Draw.cornersOf(kind: string, plot: number, face: number): (Vector2?, Vector2?)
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
			local ground = Grid.Stand(grid, kind, plot, face)
			local deep = (if corner // 2 % 2 == 0 then bounds.Bottom - 0.5 else bounds.Top + 0.5)
				- (bounds.Bottom + bounds.Top) / 2
			local z = ground.Z + deep * cell
			-- From the slope under its corners, base and all, up to its roof
			local y = if corner >= 4
				then ground.Y + CityConfig[kind].Fit.H * cell
				elseif GridConfig.Mountains[grid] then math.min(ground.Y, Grid.Ground(grid, x, z))
				else ground.Y
			point = project(Vector3.new(x, y, z))
		end
		if point then
			low = if low then low:Min(point) else point
			high = if high then high:Max(point) else point
		end
	end
	return low, high
end

-- Dots on the ground all round a building that was chosen in the city view: a ring on the screen would go around half of
-- the street, seen aslant.
function Draw.outline(building: Building)
	local info = GridConfig.Grids[grid]
	local cell = GridConfig.Cell
	local ground = Grid.Place(grid, building.Plot)
	local bounds = CityMath.Bounds(grid, building.Kind, building.Plot, building.Turn)
	local left = info.Center.X + (bounds.Left - 1 - info.Columns / 2) * cell
	local wide = (bounds.Right - bounds.Left + 1) * cell
	local deep = (bounds.Top - bounds.Bottom + 1) * cell
	local function dot(x: number, z: number)
		local at = project(Vector3.new(left + x, ground.Y, ground.Z + z - deep / 2))
		if at then
			Draw.dot(at, 7, Theme.Honey, 0)
		end
	end
	local across, along = math.round(wide / cell * 2), math.round(deep / cell * 2)
	for index = 0, across do
		dot(wide * index / across, 0)
		dot(wide * index / across, deep)
	end
	for index = 1, along - 1 do
		dot(0, deep * index / along)
		dot(wide, deep * index / along)
	end
end

function Draw.hold(state: State, host: Model, time: number)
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
	local row = Act.see.Row
	Draw.row(kind, row)
	if spot.Fits and Plan.worth(Plan.lifted(state), kind, spot, time) then
		showHold(state, kind)
	end
	local config = CityConfig[kind]
	if config.Serves and config.Range then
		local cells: { number } = range or CityMath.Range(state, grid, kind, spot.Plot, spot.Turn, config.Range)
		range = cells
		for index = 1, math.min(#cells, CityUiConfig.RangeDots) do
			Draw.dot(middleOf(cells[index]), 7, Theme.Sky, 0.25)
		end
	end
	-- The road that touches it, or the squares of road that would join it
	local road = if #row <= 1 then found.Road else nil
	if road then
		for _, cell in if road.Joined then road.Touching else road.Missing or {} do
			Draw.dot(
				middleOf(cell),
				math.max(8, Draw.widthOf(cell) * 0.55),
				if road.Joined then Theme.Leaf else Theme.Honey,
				0.2,
				true
			)
		end
	end
	local low, high = Draw.cornersOf(kind, spot.Plot, spot.Turn)
	local help: { Icon: string, Text: string }? = nil
	if found.Problem == nil and not found.Waits and not (pointer and pointer.Moved) then
		help = if spot.Floor
			then { Icon = "Floor", Text = "Put a floor here" }
			elseif spot.Dig then { Icon = "Dig", Text = "Dig it out" }
			elseif road and road.Missing then { Icon = "Road", Text = ROAD_KEY[Screen.Input()] }
			else nil
	end
	if low and high then
		marks.SetFootprint({
			Low = low,
			High = high,
			Plate = isCave(grid),
			Good = good,
			Calm = found.Waits,
			Warn = good and road ~= nil and not road.Joined,
			Text = if good
				then (if #row > 1
					then `{#row} in a row`
					elseif road == nil then nil
					elseif road.Joined then "Road access"
					elseif #road.Touching > 0 then "This road is cut off"
					else "No road access")
				elseif found.Problem then found.Problem
				elseif found.Waits then "They are digging here."
				elseif spot.Floor then NO_FLOOR
				elseif spot.Dig then "Too much rock here."
				else spot.Reason,
			Help = help,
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
function Draw.signs()
	table.clear(signs)
	local current = layout
	if current == nil then
		return
	end
	local city = current.City == true
	local far, across = city and Act.eye.IsFar(), if city then Act.eye.CellPixels() else 0
	local asked = Act.see.Check and inspecting == nil
	local function show(building: Building, look: CityMarks.Look, icon: string?)
		if building.Grid ~= grid or (city and not Act.sight.ShowsSign(look, far, asked)) then
			return
		end
		local ground = Grid.Stand(grid, building.Kind, building.Plot, building.Turn)
		local config = CityConfig[building.Kind]
		local top = if isCave(grid) and config.Hangs
			then 0.5
			elseif isCave(grid) then config.Fit.H - 0.5
			else config.Fit.H
		local point = project(ground + Vector3.new(0, top * GridConfig.Cell, 0))
		if point and not within(point, current.Free) then
			point = project(ground) -- its roof is out of the picture, as on a hill at the upper edge
		end
		if point and within(point, current.Free) then
			local index = #signs + 1
			local sign: CityMarks.Marker = signPool[index] or { Position = point, Look = look, Icon = icon }
			sign.Position, sign.Look, sign.Icon = point, look, icon
			sign.Size = if city then Act.sight.SignSize(look, across, far) else nil
			signPool[index], signs[index] = sign, sign
			Act.see.Signed[sign] = building.Id
		end
	end
	for _, entry in marked do
		show(entry.Building, entry.Look, entry.Icon)
	end
	-- The homes the service in hand would reach
	if modeNow() == "Hold" then
		for _, home in Act.see.Lit do
			show(home, "Focus", nil)
		end
	end
	marks.SetMarkers(signs)
end

-- The grid of the city view: only around the thing or the brush in hand, worked out anew when that moves to another cell.
Draw.grid = { For = "", Of = nil :: State?, Lines = {} :: { any }, Shown = {} :: { CityMarks.Line } }
function Draw.cells(state: State, mode: CityBuildView.Mode)
	local own = Draw.grid
	table.clear(own.Shown)
	local cell: number? = nil
	if not isCave(grid) and Act.eye.CellPixels() >= CityUiConfig.GridFrom then
		if mode == "Hold" then
			local found = judge()
			cell = if found then found.Spot.Plot else nil
		elseif tool ~= "Place" and not inspecting and not Act.isFree() then
			local at = if pointer then pointer.At else nil
			cell = if at then CityMath.CellAt(grid, at) else cursor
		end
	end
	if cell then
		local key = `{grid} {cell}`
		if key ~= own.For or own.Of ~= state then
			local column, row = Grid.At(grid, cell)
			own.For, own.Of = key, state
			own.Lines = Act.sight.Lines(state, grid, column, row, CityUiConfig.Orbit.GridCells)
		end
		for _, line in own.Lines do
			local from, to = project(line.From), project(line.To)
			if from and to then
				table.insert(own.Shown, { From = from, To = to, Pale = line.Pale })
			end
		end
	end
	marks.SetGrid(own.Shown)
end

-- The card of a building never lies over the building: it goes to the other side, and where it would cover it there too
-- the view slides just so far that it comes out. `low` and `high` are the building's corners on the screen.
function Act.showBeside(building: Building, low: Vector2, high: Vector2, mode: CityBuildView.Mode, time: number)
	local current, see = layout, Act.see
	local rooms = if current then current.Rooms else nil
	if current == nil or rooms == nil or (mode ~= "Building" and mode ~= "Plan") then
		return
	elseif pointer or pinching then
		see.AsideTries = 0 -- the player moves the view: what follows is a new view
		return
	elseif not Act.sight.Covers(current.Panel, low, high) then
		-- Near things slide faster than the ground in the middle: one that was slid out of the picture comes back
		if see.AsideTries == 0 or Act.sight.Covers(current.Free, low, high) then
			return
		end
	end
	local right, left = rooms[mode], if mode == "Building" then rooms.BuildingLeft else rooms.PlanLeft
	local onLeft = current.Panel.X == left.X and left.X ~= right.X
	if not Act.sight.Covers(if onLeft then right else left, low, high) then
		view.SetSide(not onLeft)
		return
	elseif time < see.AsideAt or see.AsideTries >= 12 then
		return
	end
	see.AsideAt, see.AsideTries = time + CityUiConfig.AsideSeconds, see.AsideTries + 1
	if see.AsideTries == 1 then
		see.AsideStuck = 0
	elseif (low - see.AsideFrom).Magnitude < 6 then
		see.AsideStuck += 1
	end
	see.AsideFrom = low
	if see.AsideTries == 7 then
		Act.eye.LookAt(building.Plot) -- lost from afar: once more, from as near as a district opens
		see.AsideStuck = 0
		return
	end
	local way = Act.sight.Away(current.Panel, current.Free, low, high, see.AsideStuck)
	if way == nil and Act.sight.Away(if onLeft then right else left, current.Free, low, high) then
		view.SetSide(not onLeft) -- beside the card on the other side there is room for it
		return
	end
	local free = current.Free
	local center = Vector2.new(free.X + free.W / 2, free.Y + free.H / 2)
	if way and see.AsideStuck >= 2 then
		controllers.CameraController.Zoom(1.25) -- at the rim of a mountain the view slides no further: from further away
	elseif way then
		Act.eye.Carry(building.Plot, way * mount.Scale)
	elseif see.AsideTries % 2 == 1 and ((low + high) / 2 - center).Magnitude > 60 then
		Act.eye.LookAt(building.Plot, true) -- near the edge it looks larger than it is
	else
		-- It is too large for what is left
		local by = Act.sight.TooLarge(current.Panel, current.Free, low, high)
		controllers.CameraController.Zoom(math.clamp(by * 1.1, 1.1, 2))
	end
end

-- further down
local pointAt: (point: Vector2) -> ()
local moveCursor: (direction: Vector2) -> ()

-- With a thing or a brush in hand, a mouse that rests at the edge of the screen slides the city view along.
function Act.edgeWay(time: number): Vector2
	local at = hover
	if at == nil or isCave(grid) or Screen.Input() ~= "Keys" or (held == nil and tool == "Place") or pointer then
		Act.see.EdgeSince = nil
		return Vector2.zero
	end
	local way = CityMath.EdgeWay(at, { X = 0, Y = 0, W = canvas.W, H = canvas.H }, CityUiConfig.EdgePixels)
	if way == Vector2.zero then
		Act.see.EdgeSince = nil
		return way
	end
	local since: number = Act.see.EdgeSince or time
	Act.see.EdgeSince = since
	return if time - since > CityUiConfig.Orbit.EdgeSeconds then way else Vector2.zero
end

-- Keys, and a finger that paints at the edge of the picture, move the view along.
function Act.moveView(time: number, dt: number)
	local eye, current = controllers.CameraController, layout
	if current == nil then
		return
	end
	local way = Vector2.zero
	for _, direction in heldKeys do
		way += direction
	end
	local at = pointer
	if at and (at.Painting or (held and at.Moved)) then
		local edgeWay = CityMath.EdgeWay(at.Point, current.Free, CityUiConfig.EdgePixels)
		if edgeWay == Vector2.zero or not at.Moved then
			at.EdgeSince = nil
		else
			local since = at.EdgeSince or time
			at.EdgeSince = since
			if time - since > CityUiConfig.EdgeSeconds then
				way += edgeWay
			end
		end
	end
	way += Act.edgeWay(time)
	if way ~= Vector2.zero then
		eye.Pan(way * -CityUiConfig.PanSpeed * mount.Scale * dt)
		hoverUntil = time + 0.8 -- it glides on a little
	end
	if time > hoverUntil then
		return
	elseif at and at.Painting then
		paintTo(at, at.Point)
	elseif at and held and at.Moved then
		if not Plan.rowDrag(at) then
			pointAt(at.Point)
		end
	elseif hover and Screen.Input() == "Keys" then
		if held then
			Act.lead(hover, pointAt)
		elseif tool ~= "Place" then
			local on = pointOn(hover, false)
			local cell = if on then CityMath.CellAt(grid, on) else nil
			if cell and cell ~= cursor and holding then
				paint({ cell })
			end
			cursor = cell
		end
	end
end

-- How high the ceiling hangs, as a tint on the floor, while that matters.
function Act.showCeilings(on: boolean)
	local renderer: any = controllers.StageController.Renderer
	local show: ((on: boolean) -> ())? = if renderer then renderer.ShowCeilings else nil
	if show and on ~= (Act.see.Ceilings == true) then
		Act.see.Ceilings = on
		show(on)
	end
end

local function step()
	local time = os.clock()
	local dt = math.clamp(time - lastStep, 0, 0.1)
	lastStep = time
	local state, host = future(), hostNow()
	if state == nil or host == nil or not measure() then
		return
	end
	if lookFor then
		local cell = lookFor
		lookFor = nil
		Act.comeNear(cell)
	end
	Act.leadOver(time)
	Act.moveView(time, dt)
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
	if Act.see.RowFrom and Act.see.RowKey and cursor then
		Plan.rowTo(cursor)
	end
	table.clear(dots)
	local mode = modeNow()
	Act.showCeilings(tool == "Raise" or (mode == "Hold" and verdict ~= nil and verdict.Room == "Roof"))
	if mode == "Hold" then
		Draw.hold(state, host, time)
	else
		local renderer = controllers.StageController.Renderer
		if shownGhost and renderer then
			renderer.ClearGhost()
			shownGhost = false
		end
		marks.SetFootprint(nil)
		-- Also while the line of check mode is open: a problem without a road puts the brush for it into the hand
		if mode == "Paint" or (mode == "Check" and tool ~= "Place") then
			Draw.paint(state, time)
		else
			marks.SetHand(nil, false)
			marks.SetHint(nil, nil, 0)
			-- The stick's or the keys' own cursor, to choose a building with
			marks.SetRing(if cursor and Screen.Input() == "Gamepad" then middleOf(cursor) else nil, 30, Theme.Honey)
		end
		local building = if inspecting
			then CityWords.Building(state, inspecting)
			elseif mode == "Plan" and Act.see.Plan then CityWords.Building(state, Act.see.Plan)
			else nil
		if building and building.Grid ~= grid then
			building = nil
		end
		local config = if building then CityConfig[building.Kind] else nil
		if building and config and config.Serves and config.Range and building.Id > 0 then
			local cells = range
				or CityMath.Range(state, grid, building.Kind, building.Plot, building.Turn, config.Range)
			range = cells
			for index = 1, math.min(#cells, CityUiConfig.RangeDots) do
				Draw.dot(middleOf(cells[index]), 7, Theme.Sky, 0.25)
			end
		end
		if building then
			local low, high = Draw.cornersOf(building.Kind, building.Plot, building.Turn)
			if low and high then
				local size = high - low
				if isCave(grid) then
					marks.SetRing((low + high) / 2, math.max(size.X, size.Y) * 1.1, Theme.Honey)
				else
					Draw.outline(building)
				end
				Act.showBeside(building, low, high, mode, time)
			end
		end
	end
	marks.SetDots(dots)
	Draw.cells(state, mode)
	if layout and layout.City then
		view.SetCompass(Act.eye.Heading())
	end
	marks.SetStuck(if mode ~= "Hold" and CityLand.IsRock(grid) then state else nil, grid, middleOf)
	Draw.signs()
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
	PlayerList.Hide("City", not enabled) -- it would lie over Done
end

local function letGo()
	release()
	table.clear(fingers)
	table.clear(heldKeys)
	pinching, hover, rightAt = false, nil, nil
	heldKey, push = nil, Vector2.zero
end

local function close(standUp: boolean)
	if not isOpen then
		return
	end
	letGo()
	isOpen = false
	RunService:UnbindFromRenderStep(STEP_NAME)
	ContextActionService:UnbindAction(KEYS_ACTION)
	ContextActionService:UnbindAction(PAN_ACTION)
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
	Act.see.Plan, Act.see.List, Act.see.Check, Act.see.Moving, Act.see.Rowing = nil, false, false, nil, false
	view.FocusCard(nil)
	if standUp then
		Remotes.FireServer("Sit", false)
		play("Stand")
	end
	CityController.Closed:Fire()
end
Act.close = close

-- further down
local bindKeys: () -> ()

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
	isOpen, visited = true, true
	lastToggle, lastStep = os.clock(), os.clock()
	Remotes.FireServer("Sit", true)
	play("Sit")
	GuiService.SelectedObject = nil
	setWalking(false)
	mount.Root.Visible = true
	tool, held, area, Act.see.Tiles = "Place", nil, "Land", false
	relayout()
	forget()
	local request = state.Request
	followed = if request then request.Id else nil
	-- A hero plans where it stands
	local hero = controllers.InsideController
	grid = if Inside.On() and hero then hero.Grid() or grid else grid
	if start then
		start()
		if not isOpen then
			return true -- on the way through the golem's door: the view opens in there (Act.cross)
		end
	else
		local goal = goalNow()
		local asked: GridId? = if goal then goal.Grid else nil
		if asked and Act.isAway(asked) then
			setGrid(asked) -- said where it is; the ground outside is shown meanwhile
		elseif goal and (goal.Kind or goal.Tool or goal.Building) then
			takeUp(goal :: CityWords.Goal)
		else
			setGrid(if state.Open[grid] then grid else "Chest")
		end
	end
	CityController.Opened:Fire()
	bindKeys()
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
function Act.follow(state: State)
	local request = state.Request
	if request == nil then
		return
	elseif followed == request.Id then
		-- A way into a district goes on by itself: the tunnel is through, now a road
		local shown = Act.see.Step
		local goal = if shown and isOpen and not (pointer or holding or inspecting or held) then goalNow() else nil
		local hud = controllers.HudController
		if shown and goal and goal.Step ~= shown and not (hud and hud.IsSheetOpen()) then
			Act.see.Step = nil
			if goal.Step and goal.Grid and goal.Tool and (tool == "Dig" or tool == "Road" or tool == "Place") then
				takeUp(goal)
				play("Pick")
			end
		end
		return
	end
	followed, Act.see.Step = request.Id, nil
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

-- Straight into the caves, from play or from another part of the body.
function CityController.GoInside()
	-- The hero's game (HERO.md): the way in is a walk through the kingdom, and the same key leads out again
	local hero = controllers.InsideController
	if Inside.On() and hero then
		visited = true
		if isOpen then
			close(true)
		end
		hero.Toggle()
		return
	end
	local home = GridConfig.Heart.Grid
	if Act.isAway(home) then
		return
	end
	local function inside()
		local goal, state = goalNow(), mine()
		if goal and goal.Grid == home and (goal.Kind or goal.Tool or goal.Building) then
			takeUp(goal)
		else
			setGrid(home)
			if (state and CityLand.IsLearning(state)) or (tool ~= "Place" and tool ~= "Dig") then
				setTool("Dig")
			end
		end
	end
	if isOpen then
		if grid ~= home then
			inside()
		end
	else
		open(inside)
	end
end

-- To the shoulders, or the other open ground the player was at last, with everything that can be built in reach. From
-- the first minute on.
function CityController.GoOutside()
	local function outside()
		local goal, state = goalNow(), mine()
		local there = if goal then goal.Grid else nil
		if goal and there and GridConfig.Grids[there].Kind == "Deck" and CityWords.Leads(goal) then
			takeUp(goal)
		else
			held, tool = nil, "Place"
			setGrid(if state and state.Open[lastDeck] then lastDeck else CityUiConfig.FirstGrid)
		end
	end
	local hero = controllers.InsideController
	if isOpen then
		if GridConfig.Grids[grid].Kind ~= "Deck" then
			outside()
		end
	elseif Inside.On() and hero and hero.IsInside() then
		-- For a hero the key says "Plan city": the ground it stands on, seen from above
		open(function()
			local next = Act.crossed()
			if next then
				Act.see.Crossing = nil
				next()
				return
			end
			local goal, here = goalNow(), hero.Grid() or GridConfig.Heart.Grid
			if goal and goal.Grid == here and (goal.Kind or goal.Tool or goal.Building) then
				takeUp(goal)
			else
				setGrid(here)
				local state = mine()
				if state and CityLand.IsLearning(state) and CityLand.IsRock(here) then
					setTool("Dig")
					Act.lookAtRock()
				end
			end
		end)
	else
		open(outside)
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
		local sheet = goal.Sheet
		if isOpen and (sheet == "Battle" or sheet == "Shape") then
			-- These two don't open over the city
			close(true)
			task.delay(UiConfig.LeaveSeconds + 0.2, function()
				controllers.HudController.OpenPlace(sheet)
			end)
		else
			controllers.HudController.OpenPlace(sheet)
		end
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
		if Act.isAway(building.Grid, true) then
			if not Act.cross(function()
				CityController.ShowBuilding(id)
			end) then
				Act.isAway(building.Grid)
				setGrid(building.Grid)
			end
			return
		end
		setGrid(building.Grid)
		inspecting = id
		lookFor = building.Plot
		refresh()
	end
	if isOpen then
		show()
	else
		open(show)
	end
end

-- To what keeps a building from the roads, with the tool for it in hand; to the building itself when nothing does.
function CityController.ShowGap(id: number)
	local function show()
		local state = mine()
		local building = if state then CityWords.Building(state, id) else nil
		Act.see.Led = nil
		if building == nil or not Plan.leads(building) then
			CityController.ShowBuilding(id)
		end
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
	controllers.CameraController.Show(CityMath.FromMiddle(grid, new :: number))
	range = nil
	if modeNow() == "Hold" then
		refresh()
	end
end

-- Through the cards; past the first or the last one comes the next group.
function Act.moveFocus(direction: Vector2)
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

function Act.direct(direction: Vector2, cards: boolean)
	if modeNow() == "Cards" and cards then
		Act.moveFocus(direction)
	else
		moveCursor(direction)
	end
end

-- The stick or a key goes to the cards; in the city view their tiles open first.
function Act.toCards()
	if modeNow() == "Look" then
		Act.see.Tiles = true
		refresh()
	end
	Act.moveFocus(Vector2.zero)
end

function Act.accept()
	local mode = modeNow()
	if mode == "Hold" then
		-- Held down, a key draws a row as a pressed mouse does; let go, it builds
		local found = if Plan.canRow() and Act.see.RowFrom == nil then judge() else nil
		if found and found.Problem == nil and found.Spot.Fits and not found.Waits then
			Act.see.RowFrom, Act.see.RowKey = { Plot = found.Spot.Plot, Turn = found.Spot.Turn }, true
			Act.see.RowTo = cursor
		elseif Act.see.RowFrom == nil then
			place()
		end
	elseif mode == "Plan" then
		Plan.planBuild()
	elseif mode == "Plans" then
		Plan.plansGo()
	elseif mode == "Check" and cursor == nil then
		Plan.checkMode()
	elseif mode == "Paint" then
		if pointer == nil and not holding then
			holding = true
			if cursor == nil then
				moveCursor(Vector2.zero)
			end
			if Act.isFree() then
				Act.beginCarve()
			else
				strokes.Begin(grid, tool)
			end
			paint({ cursor :: number })
		end
	elseif mode == "Building" then
		local state = mine()
		local building = if state and inspecting then CityWords.Building(state, inspecting) else nil
		if state and building and CityFeed.RepairWood(state, building) then
			Act.repair()
		else
			Act.rise()
		end
	elseif mode == "Cards" and area == "Cards" and focused then
		pick(focused)
	elseif (mode == "Cards" or mode == "Check" or mode == "Look") and cursor then
		local state = mine()
		local building = if state then Grid.BuildingAt(grid, state.Buildings, cursor) else nil
		if building then
			inspect(building)
		elseif mode ~= "Check" then
			Act.toCards()
		end
	elseif mode == "Cards" or mode == "Look" then
		Act.toCards()
	else
		mapOpen = false
		refresh()
	end
end

function Act.back()
	if mapOpen then
		mapOpen = false
		refresh()
	elseif inspecting then
		closeInspect()
	elseif Act.see.Plan or Act.see.List then
		Plan.closePlan()
	elseif Act.see.RowFrom then
		Plan.rowDrop()
		refresh()
	elseif held then
		play("Pick")
		Act.see.Tiles = Act.see.Moving == nil and not isCave(grid) -- back to the choice it was taken from
		hold(nil)
		refresh()
	elseif Act.see.Check then
		Plan.checkMode()
	elseif tool ~= "Place" then
		setTool("Place")
		if Act.see.Tiles then
			Act.see.Tiles = false -- a brush was put away, nothing was asked for
			refresh()
		end
	elseif Act.see.Tiles then
		Act.see.Tiles, focused = false, nil
		view.FocusCard(nil)
		play("Pick")
		refresh()
	elseif focused and Screen.Input() == "Keys" then
		focused = nil
		view.FocusCard(nil)
	else
		CityController.Toggle()
	end
end

function Act.openMap()
	release()
	mapOpen = not mapOpen
	play("Pick")
	refresh()
end

function Act.toolAt(index: number)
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
	[Enum.KeyCode.ButtonA] = Act.accept,
	[Enum.KeyCode.Return] = Act.accept,
	[Enum.KeyCode.Space] = Act.accept,
	[Enum.KeyCode.ButtonB] = Act.back,
	[Enum.KeyCode.Backspace] = Act.back,
	-- Q and E turn the city view by an eighth; in a cave, which is not turned, they still lead to the next district,
	-- as the square brackets do everywhere
	[Enum.KeyCode.Q] = function()
		Act.turnView(-1)
	end,
	[Enum.KeyCode.E] = function()
		Act.turnView(1)
	end,
	[Enum.KeyCode.LeftBracket] = function()
		Act.stepGrid(-1)
	end,
	[Enum.KeyCode.RightBracket] = function()
		Act.stepGrid(1)
	end,
	[Enum.KeyCode.PageUp] = function()
		Act.stepFloor(1)
	end,
	[Enum.KeyCode.PageDown] = function()
		Act.stepFloor(-1)
	end,
	[Enum.KeyCode.N] = function()
		Act.eye.FaceNorth()
	end,
	[Enum.KeyCode.Equals] = function()
		controllers.CameraController.Zoom(CityUiConfig.Orbit.KeyZoom)
	end,
	[Enum.KeyCode.Minus] = function()
		controllers.CameraController.Zoom(1 / CityUiConfig.Orbit.KeyZoom)
	end,
	[Enum.KeyCode.ButtonL1] = function()
		Act.stepGrid(-1)
	end,
	[Enum.KeyCode.ButtonR1] = function()
		Act.stepGrid(1)
	end,
	[Enum.KeyCode.ButtonSelect] = Act.openMap,
	[Enum.KeyCode.M] = Act.openMap,
	[Enum.KeyCode.Z] = Act.undo,
	[Enum.KeyCode.Y] = Act.redo,
	[Enum.KeyCode.F] = Act.seeWhole,
	[Enum.KeyCode.ButtonY] = function()
		if not Act.joinRoad() then
			Act.undo()
		end
	end,
	[Enum.KeyCode.J] = function()
		Act.joinRoad()
	end,
	[Enum.KeyCode.R] = function()
		if inspecting then
			Act.repair()
		else
			Act.turnHeld()
		end
	end,
	[Enum.KeyCode.U] = Act.rise,
	[Enum.KeyCode.X] = Act.remove,
	-- City planning: C checks, T takes a building up to move it, L lays the thing in hand out or opens the list of
	-- plans. On a gamepad the right stick's click checks and the left one's does the rest.
	[Enum.KeyCode.C] = Plan.checkMode,
	[Enum.KeyCode.ButtonR3] = Plan.checkMode,
	[Enum.KeyCode.T] = Plan.move,
	[Enum.KeyCode.L] = Plan.planKey,
	[Enum.KeyCode.ButtonL3] = Plan.planKey,
	[Enum.KeyCode.ButtonX] = function()
		if inspecting then
			Act.remove()
		elseif held then
			Act.turnHeld()
		else
			local state = mine()
			local tools = if state then CityWords.Tools(state, grid) else {}
			Act.toolAt(((table.find(tools :: { string }, tool) or 0) + 1) % (#tools + 1) + 1)
		end
	end,
}

local NUMBERS = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
}

-- The building whose sign lies under a point of the view.
function Act.signUnder(point: Vector2): number?
	for _, sign in signs do
		if (sign.Position - point).Magnitude <= math.max(16, (sign.Size or 28) / 2 + 2) then
			return Act.see.Signed[sign]
		end
	end
	return nil
end

-- A finger or the left button went down on the land.
function Act.pointerDown(input: InputObject)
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
			Plan.rowDrop()
			if at and at.Box then
				boxCells = 0
				refresh()
			elseif at and at.Painting then
				local state = future()
				if state and os.clock() - at.Time < UiConfig.PinchSeconds then
					strokes.Cancel(state)
					Act.carve.Cancel()
					forget()
					refresh()
				else
					finish(at)
				end
			end
			return
		end
	end
	if pinching or not measure() then
		return
	end
	view.OpenHeader(false) -- the city is touched: the request folds up again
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
	if tool ~= "Place" and not inspecting then
		new.Sign = Act.signUnder(point)
		if not touch and new.Sign == nil then
			begin(new)
		end
	end
end

function pointAt(point: Vector2)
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

function Act.pointerMoved(input: InputObject, processed: boolean)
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
			if held and at.Moved and not Plan.rowDrag(at) then
				pointAt(point)
			end
		end
	elseif mouse and Screen.Input() == "Keys" and not holding and measure() then
		-- The ring, or the thing in hand, follows the mouse; over a panel it stays where it was
		local rest = settled
		if rest and (layoutPoint(input) - rest).Magnitude <= UiConfig.StrokeWander then
			return
		end
		settled = nil
		hover = if processed then nil else layoutPoint(input)
		if not processed then
			if held then
				Act.lead(layoutPoint(input), pointAt)
			elseif tool ~= "Place" then
				local at2 = pointOn(layoutPoint(input), false)
				cursor = if at2 then CityMath.CellAt(grid, at2) else nil
			end
		elseif not held then
			cursor = nil
		elseif Act.overPanel(layoutPoint(input)) then
			Act.toOffer()
		end
	end
end

function Act.pointerUp(input: InputObject)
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
		local state = mine()
		local signed = if at.Sign
				and state
				and not at.Painting
				and not cancelled
			then CityWords.Building(state, at.Sign)
			else nil
		if signed then
			-- A sign asks to be pressed, whatever is in hand: the brush is put away for the building's card
			setTool("Place")
			inspect(signed)
			return
		end
		if not at.Painting and not cancelled then
			begin(at) -- a quick tap paints one cell
		end
		finish(at)
		if at.Touch then
			cursor = nil
		end
		return
	elseif cancelled or not measure() then
		Plan.rowDrop()
		return
	end
	if held then
		if Plan.rowEnd() then
			return
		elseif at.Touch then
			-- The first tap brings it there, one on the thing itself sets it down
			local before = judge()
			local cell = cellUnder(at.Point)
			local onIt = before ~= nil and not at.Moved and Act.isOn(at.Point, held, before.Spot.Plot, before.Spot.Turn)
			if onIt then
				place()
			elseif cell then
				cursor = cell
				range = nil
				play("Pick", 0.6)
				refresh()
			end
		else
			if Act.overPanel(at.Point) then
				return
			end
			-- What is seen under the mouse is what is built, also where only the sky is behind its walls
			local before = judge()
			if before and not at.Moved and Act.isOn(at.Point, held, before.Spot.Plot, before.Spot.Turn) then
				place()
				return
			end
			Act.lead(at.Point, pointAt)
			if cellUnder(at.Point) then
				place()
			elseif not at.Moved then
				refuse("Click on the ground where it should stand.")
			end
		end
		return
	elseif at.Moved then
		return -- the view was moved
	end
	local planned = Plan.planUnder(at.From)
	local building = if planned then nil else buildingUnder(at.From)
	if planned then
		Plan.openPlan(planned)
	elseif building then
		inspect(building)
	elseif inspecting or mapOpen or Act.see.Plan or Act.see.List then
		mapOpen = false
		Act.see.Plan, Act.see.List = nil, false
		closeInspect()
	elseif not isCave(grid) then
		if Act.see.Tiles then
			Act.see.Tiles = false
			refresh()
		end
	elseif cellUnder(at.From) and not Act.see.Check then
		view.NudgeCards()
	end
end

local function sheetOpen(): boolean
	return controllers.HudController ~= nil and controllers.HudController.IsSheetOpen()
end

-- True when the key meant something here; then nobody else gets to see it.
function Act.keyDown(key: Enum.KeyCode): boolean
	if sheetOpen() or controllers.TownStore.IsFighting() then
		return false
	elseif key == Enum.KeyCode.I then
		-- As B on a deck: the key that opened the view closes it again
		if isOpen and CityWords.IsInside(grid) then
			CityController.Toggle()
		else
			CityController.GoInside()
		end
		return true
	elseif key == Enum.KeyCode.B then
		if isOpen and not isCave(grid) then
			CityController.Toggle()
		else
			CityController.GoOutside()
		end
		return true
	elseif not isOpen then
		return false
	end
	local direction = DIRECTIONS[key]
	if direction then
		local arrow = Screen.Input() == "Keys"
		if arrow and not (direction.Cards and focused and modeNow() == "Cards") then
			heldKeys[key] = direction.Way -- the view moves; what is painted or built follows the mouse
			return true
		elseif not (direction.Cards and modeNow() == "Cards") then
			heldKey, heldDirection = key, direction.Way
			repeatAt = os.clock() + UiConfig.KeyRepeatFirst
		end
		if measure() then
			Act.direct(direction.Way, direction.Cards)
		end
	elseif ACTIONS[key] then
		ACTIONS[key]()
	else
		local number = table.find(NUMBERS, key)
		if number == nil then
			return false
		end
		Act.toolAt(number)
	end
	return true
end

function Act.keyUp(key: Enum.KeyCode)
	heldKeys[key] = nil
	local accepts = key == Enum.KeyCode.ButtonA or key == Enum.KeyCode.Return or key == Enum.KeyCode.Space
	if accepts and Act.see.RowKey then
		if not Plan.rowEnd() then
			place() -- it never left its spot: one, as ever
		end
	end
	if key == heldKey then
		heldKey = nil
	elseif holding and (key == Enum.KeyCode.ButtonA or key == Enum.KeyCode.Return or key == Enum.KeyCode.Space) then
		holding = false
		finish()
	end
end

local down: { [Enum.KeyCode]: boolean } = {} -- pressed here, so letting go belongs here too
function Act.onKey(_: string, inputState: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	local key = input.KeyCode
	if inputState == Enum.UserInputState.Begin then
		if UserInputService:GetFocusedTextBox() == nil and Act.keyDown(key) then
			down[key] = true
			return Enum.ContextActionResult.Sink
		end
	elseif down[key] and inputState ~= Enum.UserInputState.Change then
		down[key] = nil
		Act.keyUp(key)
		return Enum.ContextActionResult.Sink
	end
	return Enum.ContextActionResult.Pass
end

function Act.onRight(_: string, inputState: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if sheetOpen() then
		rightAt = nil
		return Enum.ContextActionResult.Pass
	end
	rightAt = if inputState == Enum.UserInputState.Begin then Vector2.new(input.Position.X, input.Position.Y) else nil
	return Enum.ContextActionResult.Sink
end

function bindKeys()
	local keys: { Enum.KeyCode } = {}
	for key in DIRECTIONS do
		table.insert(keys, key)
	end
	for key in ACTIONS do
		table.insert(keys, key)
	end
	table.move(NUMBERS, 1, #NUMBERS, #keys + 1, keys)
	ContextActionService:BindActionAtPriority(KEYS_ACTION, Act.onKey, false, OVER_ROBLOX, table.unpack(keys))
	-- CameraController turns the view with the right button unless somebody took it
	ContextActionService:BindActionAtPriority(
		PAN_ACTION,
		Act.onRight,
		false,
		OVER_ROBLOX,
		Enum.UserInputType.MouseButton2
	)
end

function Act.onBegan(input: InputObject, processed: boolean)
	if processed or sheetOpen() then
		return
	elseif input.KeyCode == Enum.KeyCode.ButtonY and not isOpen then
		CityController.GoOutside()
		return
	end
	local kind = input.UserInputType
	if isOpen and (kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1) then
		Act.pointerDown(input)
	end
end

function Act.onChanged(input: InputObject, processed: boolean)
	if not isOpen then
		return
	elseif input.KeyCode == Enum.KeyCode.Thumbstick1 then
		local new = Vector2.new(input.Position.X, -input.Position.Y)
		push = if new.Magnitude > 0.5 and not sheetOpen() then new else Vector2.zero
	elseif rightAt and input.UserInputType == Enum.UserInputType.MouseMovement then
		-- Over the land as far as it goes, then around it
		local point = Vector2.new(input.Position.X, input.Position.Y)
		-- The city view turns and tilts with the right button; a cave slides first
		local rest = (if isCave(grid) then controllers.CameraController.Pan(point - rightAt) else point - rightAt)
			* UiConfig.OrbitDegreesPerPixel
		controllers.CameraController.Orbit(rest.X, rest.Y)
		rightAt = point
		hover, hoverUntil = nil, 0
	elseif
		input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement
	then
		Act.pointerMoved(input, processed)
	end
end

function Act.onEnded(input: InputObject)
	if not isOpen then
		return
	end
	local kind, key = input.UserInputType, input.KeyCode
	if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
		Act.pointerUp(input)
	elseif key == Enum.KeyCode.Thumbstick1 then
		push = Vector2.zero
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
			if CityLand.Marks(name, id) then
				store.SetMarks(strokes.Marks())
				stage.Patch({ Marks = strokes.Marks() or {} })
				forget()
				return
			end
			store.SetCells(id, strokes.Cells(id))
			local state = mine()
			if state then
				stage.Patch({ Land = { [id] = state.Land[id] } })
			end
			local host = hostNow()
			if host and stage.Renderer and name == "Fill" then
				stage.Renderer.Crumble(host, id, cells, true)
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
		Kept = function(stroke: CityStrokes.Stroke)
			Act.plans.Stroke(stroke.Grid)
		end,
	})
	Act.carve = CityCarve.new({
		Send = function(id, name, points, radius)
			Remotes.FireServer("Carve", id, name, points, radius)
		end,
		Show = function(id, filled)
			local state = mine()
			if state then
				local seen = Act.carve.Seen(state, id)
				local patch: { [string]: any } =
					{ Marks = seen.Marks or {}, Carving = seen.Carving or {}, Raising = seen.Raising or {} }
				if seen.Land[id] ~= state.Land[id] and seen.Land[id].Rock ~= state.Land[id].Rock then
					patch.Land = { [id] = seen.Land[id] }
				end
				controllers.StageController.Patch(patch)
			end
			local host = hostNow()
			if host and #filled > 0 and controllers.StageController.Renderer then
				controllers.StageController.Renderer.Crumble(host, id, Carve.CellsOf(id, filled), true)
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
		Kept = function(stroke)
			Act.plans.Carved(stroke.Grid)
		end,
	})
	Act.plans = CityPlans.new({
		Send = Remotes.FireServer,
		Patch = function(patch: { [string]: any })
			controllers.StageController.Patch(patch)
		end,
		Host = hostNow,
		Strokes = strokes,
		Carve = Act.carve,
		Unbuild = Plan.unbuild,
		Rebuild = Plan.rebuild,
		Lost = function()
			play("Undo", 0.6)
			forget()
			if isOpen then
				refuse("That didn't go through. Try again.")
				refresh()
			end
		end,
	})
	controllers.TownStore.Predict = strokes.Meet
	controllers.TownStore.Overlay = function(state: State, patch: { [string]: any })
		Act.carve.Meet(state)
		Act.carve.Overlay(state, patch)
	end
	mount = Screen.Mount("KingdomBuild", 6, function(width, height, input, current)
		canvas.W, canvas.H, canvas.Input = width, height, input
		mount = current
		relayout()
		local state = mine()
		if isOpen and state then
			lookAt(CityMath.Home(state, grid)) -- the phone was turned; cells keep their size
		end
		refresh()
	end)
	mount.Root.Visible = false
	marks = CityMarks.new(mount.Root, Act.help)
	view = CityBuildView.new(mount.Root, {
		Done = CityController.Toggle,
		Goods = function()
			controllers.HudController.OpenSheet("Goods")
		end,
		Request = CityController.ShowRequest,
		Map = Act.openMap,
		Go = Act.go,
		NewFloor = Act.newFloor,
		Tool = setTool,
		Undo = Act.undo,
		Redo = Act.redo,
		Whole = function()
			play("Pick")
			Act.seeWhole()
		end,
		North = function()
			play("Pick")
			Act.eye.FaceNorth()
		end,
		Brush = Act.setBrush,
		StopDigging = Act.stopDigging,
		Group = function(name: string)
			group = name :: CityWords.Group
			focused = nil
			play("Pick")
			refresh()
		end,
		Pick = pick,
		Turn = Act.turnHeld,
		Place = place,
		Plan = Plan.plan,
		Row = Plan.toggleRow,
		Move = Plan.move,
		Check = Plan.checkMode,
		Plans = Plan.openList,
		PlanBuild = Plan.planBuild,
		PlanCancel = Plan.planCancel,
		ClosePlan = Plan.closePlan,
		PlansGo = Plan.plansGo,
		PlansClear = Plan.plansClear,
		Problem = Plan.showProblem,
		PutBack = Act.back,
		Repair = Act.repair,
		Rise = Act.rise,
		Remove = Act.remove,
		CloseBuilding = closeInspect,
		Preview = function(kind: string, viewport: ViewportFrame)
			controllers.StageController.Preview(kind, viewport)
		end,
	})
end

function Act.onEvent(townId: number, event: KingdomTypes.KingdomEvent)
	if townId ~= player.UserId then
		return
	elseif controllers.TownStore.IsFighting() and event.Kind ~= "Secret" then
		return -- nobody plans a town in the middle of a battle or in the mine
	elseif event.Kind == "LowRoof" then
		local state = mine()
		local house = if state and event.Building then CityWords.Building(state, event.Building) else nil
		local cavern = if state and house then select(3, CityWords.LowRoof(state, house)) else nil
		toast(
			if cavern or event.Text == nil
				then "A house wants to grow, but the ceiling is too low. Pick it to raise the ceiling."
				else `A house wants to grow. {event.Text}`,
			"Info"
		)
		return
	elseif event.Kind == "PlanLost" then
		local lost = CityConfig[event.Id or ""]
		toast(`A planned {if lost then lost.Name else "building"} has no room any more.`, "Info")
		return
	elseif event.Kind ~= "Secret" then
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

-- The first time the camera goes in by itself: the caves are what this game is about, and nobody should have to look for
-- them. Who has dug already only gets the arrow on the HUD.
function Act.welcome()
	if Inside.On() and controllers.InsideController then
		return -- nobody is made a hero without asking
	end
	task.wait(CityUiConfig.ArriveSeconds)
	local since = os.clock()
	while not visited and os.clock() - since < CityUiConfig.ArriveWithin do
		local state = mine()
		if state and CityLand.Dug(state) > 0 then
			return
		elseif state and not sheetOpen() and hostNow() and layout and not controllers.TownStore.IsFighting() then
			CityController.GoInside()
		end
		task.wait(0.5)
	end
end

function CityController:Start()
	Act.eye.SetTown(mine)
	ContextActionService:BindActionAtPriority(WAY_ACTION, Act.onKey, false, OVER_ROBLOX, Enum.KeyCode.I, Enum.KeyCode.B)
	local welcomed = false
	-- Also after building mode was closed: the last stroke still has to get there
	RunService:BindToRenderStep("KingdomSend", Enum.RenderPriority.Camera.Value + 1, function()
		strokes.Step()
		Act.carve.Step()
		send()
		Act.plans.Step(os.clock(), strokes.Busy())
	end)
	controllers.TownStore.Changed:Connect(function(townId: number, state: State, patch: { [string]: any }?)
		if townId ~= player.UserId then
			return
		end
		if patch == nil or patch.Buildings or patch.Removed then
			Act.eye.TownChanged()
		end
		if not welcomed then
			welcomed = true
			task.spawn(Act.welcome)
		end
		for index = #pending, 1, -1 do
			local entry = pending[index]
			for _, building in state.Buildings do
				if building.Grid == entry.Grid and building.Plot == entry.Plot and building.Kind == entry.Kind then
					dropPending(entry)
					if entry.Undone and building.Progress < 1 then
						Remotes.FireServer("Remove", building.Id)
					end
					break
				end
			end
		end
		Act.plans.Meet(state, patch)
		forget()
		Act.follow(state)
		Act.meetFloor(state)
		refresh()
	end)
	controllers.TownStore.Event:Connect(Act.onEvent)
	local hero: any = controllers.InsideController
	if Inside.On() and hero then
		-- Taken out of the golem while planning in a cavern
		hero.Changed:Connect(function()
			if isOpen and Act.isAway(grid, true) then
				setGrid(grid)
			end
			-- Back outside with something still to do there: as soon as the golem is up. Going in, the city view opens by
			-- itself (InsideController).
			while not hero.IsInside() and not isOpen do
				local next = Act.crossed()
				if next == nil then
					break
				elseif hostNow() and open(next) then
					Act.see.Crossing = nil
					break
				end
				task.wait(0.2)
			end
		end)
	end
	Remotes.OnClientEvent("Notify", function(_: string, tone: string)
		-- The server said no to the oldest thing still waiting. The HUD shows the reason.
		if tone ~= "Bad" then
			return
		end
		play("No")
		local carved: number? = Act.carve.OldestSent()
		local stroke: number? = strokes.OldestSent()
		local planned: number? = Act.plans.OldestSent()
		local oldest = pending[1]
		local built = if oldest then oldest.SentAt else nil
		if
			carved
			and carved <= (stroke or math.huge)
			and carved <= (planned or math.huge)
			and carved <= (built or math.huge)
		then
			Act.carve.Refused()
		elseif planned and planned <= (stroke or math.huge) and planned <= (built or math.huge) then
			Act.plans.Refused()
		elseif oldest and built and (stroke == nil or built <= stroke) then
			dropPending(oldest)
		elseif stroke then
			strokes.Refused()
		end
		forget()
		refresh()
	end)
	local battle = controllers.BattleController
	if battle and battle.Changed then
		local function fought()
			if controllers.TownStore.IsFighting() then
				close(true)
			end
		end
		battle.Changed:Connect(fought)
		if controllers.ModeController then
			controllers.ModeController.Changed:Connect(fought)
		end
	end
	UserInputService.InputBegan:Connect(Act.onBegan)
	UserInputService.InputChanged:Connect(Act.onChanged)
	UserInputService.InputEnded:Connect(Act.onEnded)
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
