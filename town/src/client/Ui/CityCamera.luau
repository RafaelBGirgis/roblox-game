--!strict
-- The city view in the world: runs Ui/CityOrbit for the open district in view, on whatever host carries it, and gives
-- it fingers, mouse and wheel. CameraController hands over to this while a deck is focused: its step asks for the
-- camera's place, and its calls (Orbit, Zoom, Pan, Show, Yaw) arrive here with their old meaning. Everything new
-- (north, the eight headings, all of the district, the roofs the eye stays over) is asked for directly.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CavernStyle = require(Shared.Config.CavernStyle)
local CityConfig = require(Shared.Config.CityConfig)
local CityUiConfig = require(Shared.Config.CityUiConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local Inside = require(Shared.Inside)
local KingdomTypes = require(Shared.KingdomTypes)
local UiConfig = require(Shared.Config.UiConfig)

local CityFloors = require(script.Parent.CityFloors)
local CityMath = require(script.Parent.CityMath)
local CityOrbit = require(script.Parent.CityOrbit)

type GridId = GridConfig.GridId
type State = KingdomTypes.KingdomState

local CityCamera = {}

local RULES = CityUiConfig.Orbit
local CELL = GridConfig.Cell
local ROCK_HIGH = CavernStyle.WallHigh * CELL

local orbit: CityOrbit.Orbit? = nil
local freeCenter: Vector2? = nil -- viewport pixels
local freeSize = Vector2.zero
local layoutScale = 1
local painting = false -- one finger and the left button belong to somebody else
local opened = false -- nobody has said yet whether something is in hand in the district that just opened
local town: (() -> State?)? = nil

-- Fingers and the mouse
local touches: { [InputObject]: Vector2 } = {}
local fingers: CityOrbit.Fingers? = nil
local mouseDrag: Vector2? = nil
local mouseButton: Enum.UserInputType? = nil

-- The roofs of the town in view, looked up once for each change of its buildings
local roofsOf: any = nil
local roofs: { [number]: number } = {}
local shapes: { [number]: number } = {} -- the same with lower eaves, as a roof looks

-- `seen`: what a pointer meets there. Without it the whole box, which the eye stays over.
local function roofAt(id: GridId, x: number, z: number, seen: boolean): number
	local state = if town then town() else nil
	if state == nil then
		return 0
	end
	if roofsOf ~= state.Buildings then
		roofsOf = state.Buildings
		table.clear(roofs)
		table.clear(shapes)
		local owner = Grid.Owner(id, state.Buildings)
		local columns = GridConfig.Grids[id].Columns
		for cell, building in owner do
			local config = CityConfig[building.Kind]
			local high = if config then config.Fit.H else 0
			roofs[cell] = high * CELL
			-- One looks past the upper corners of a large building's box: nothing is drawn there
			local rim = config ~= nil
				and math.min(config.Fit.W, config.Fit.D) >= RULES.EavesFrom
				and not (
					owner[cell - 1] == building
					and owner[cell + 1] == building
					and owner[cell - columns] == building
					and owner[cell + columns] == building
				)
			shapes[cell] = (if rim then math.max(high - RULES.EavesLower, high / 2) else high) * CELL
		end
	end
	local cell = Grid.CellAt(id, Vector3.new(x, 0, z))
	local staged = Grid.Storeys(id)[1] -- of a storey the rock around it is its cavern's
	if Inside.IsStaged(id) and (cell == nil or not Grid.IsDug(state.Land[staged].Cells, cell)) then
		return ROCK_HIGH - Grid.HighOf(id) * CELL -- the rock around a cavern
	end
	return if cell then (if seen then shapes else roofs)[cell] or 0 else 0
end

local function screenOf(viewport: Vector2): CityOrbit.Screen
	local center = freeCenter
	return {
		Size = viewport,
		Center = center or viewport / 2,
		Free = if center then freeSize else viewport * 0.7,
		Scale = layoutScale,
	}
end

local function sameScreen(a: CityOrbit.Screen, b: CityOrbit.Screen): boolean
	return a.Size == b.Size and a.Center == b.Center and a.Free == b.Free and a.Scale == b.Scale
end

local function viewport(): Vector2
	local camera = workspace.CurrentCamera
	return if camera then camera.ViewportSize else Vector2.new(1280, 720)
end

-- The orbit with the screen as it is now.
local function current(): CityOrbit.Orbit?
	local own = orbit
	if own then
		local screen = screenOf(viewport())
		if not sameScreen(own.Screen, screen) then
			CityOrbit.SetScreen(own, screen)
		end
	end
	return own
end

-- From InputObject.Position to the camera's pixels.
local function pixelOf(point: Vector2): Vector2
	return point + GuiService:GetGuiInset()
end

-- Opening and closing --------------------------------------------------------------------------------------------------

-- Takes over for an open district; nil, or a cave, gives the camera back to CameraController.
function CityCamera.Open(id: GridId?)
	local own = orbit
	if id == nil or GridConfig.Grids[id] == nil or GridConfig.Grids[id].Kind == "Cave" then
		orbit, fingers, mouseDrag, mouseButton = nil, nil, nil, nil
		table.clear(touches)
		return
	elseif own and own.Id == id then
		return
	end
	local new = CityOrbit.new(id, screenOf(viewport()))
	if own and CityFloors.Ground(own.Id) == CityFloors.Ground(id) and not CityFloors.IsShelf(id) then
		-- Another floor of the same cave: the same place, a floor higher or lower
		new.Goal, new.Now = table.clone(own.Goal), table.clone(own.Now)
	end
	new.Roof = function(x: number, z: number): number
		return roofAt(id, x, z, false)
	end
	new.Shape = function(x: number, z: number): number
		return roofAt(id, x, z, true)
	end
	roofsOf = nil
	orbit, fingers, mouseDrag, mouseButton = new, nil, nil, nil
	table.clear(touches)
	opened = true
end

function CityCamera.Active(): boolean
	return orbit ~= nil
end

-- The part of the screen that panels leave free, in the camera's pixels; and how many of them a layout pixel is.
function CityCamera.SetFree(center: Vector2?, size: Vector2?)
	freeCenter = center
	freeSize = size or Vector2.zero
end

function CityCamera.SetScale(scale: number)
	layoutScale = scale
end

-- Whose roofs the eye stays over, and whose houses stay under the pointer while it zooms.
function CityCamera.SetTown(state: (() -> State?)?)
	town = state
	roofsOf = nil
end

-- Its houses changed: patches change the list itself, so the list alone doesn't tell.
function CityCamera.TownChanged()
	roofsOf = nil
end

-- How high a house stands at a place of the open district, in body units; 0 without one.
function CityCamera.RoofAt(x: number, z: number): number
	return if orbit then roofAt(orbit.Id, x, z, false) else 0
end

-- `finger`: a finger points, which needs bigger cells than a mouse; the view comes nearer once, as it takes something up
-- or brings it to another district.
function CityCamera.SetPainting(on: boolean, finger: boolean?)
	local taken = on and (not painting or opened)
	painting, opened = on, false
	local own = if taken and finger then current() else nil
	if own then
		CityOrbit.Near(own, RULES.HandPixels)
	end
	if on and mouseButton == Enum.UserInputType.MouseButton1 then
		mouseDrag, mouseButton = nil, nil
	end
end

-- Each frame --------------------------------------------------------------------------------------------------------------

-- Glides on, and says where the camera stands in the world and what it looks at. `base` is the CFrame of the body
-- part that carries the grid (CityMath.Base), `scale` the host's size; `size`, if not the same, the size the camera
-- keeps its distance for: a body grows in steps, and the camera glides back after it.
function CityCamera.Step(base: CFrame, scale: number, dt: number, size: number?): (CFrame?, Vector3?)
	local own = current()
	if own == nil then
		return nil, nil
	end
	local share = if GuiService.ReducedMotionEnabled then 1 else 1 - math.exp(-dt * UiConfig.CameraSpeed)
	CityOrbit.Step(own, share)
	local frame = CityOrbit.Frame(own)
	local target = CityOrbit.Looked(own)
	local away = (frame.Position - target) * (size or scale)
	return base * (frame.Rotation + target * scale + away), base * (target * scale)
end

CityCamera.FieldOfView = CityOrbit.FieldOfView

-- CameraController's calls --------------------------------------------------------------------------------------------------

function CityCamera.Orbit(yaw: number, pitch: number)
	local own = current()
	if own then
		CityOrbit.Turn(own, yaw, pitch)
	end
end

-- `at`: a point as InputObject.Position gives it.
function CityCamera.Zoom(factor: number, at: Vector2?)
	local own = current()
	if own then
		CityOrbit.Zoom(own, factor, if at then pixelOf(at) else nil)
	end
end

function CityCamera.Pan(delta: Vector2): Vector2
	local own = current()
	return if own then CityOrbit.Pan(own, delta) else delta
end

function CityCamera.Yaw(): number
	local own = orbit
	return if own then own.Goal.Yaw else 0
end

function CityCamera.Show(place: Vector2)
	local own = current()
	if own then
		CityOrbit.Show(own, place, UiConfig.CursorEdge)
	end
end

-- What is new ------------------------------------------------------------------------------------------------------------

-- How far the view is turned from north, in degrees: for the needle of the compass key.
function CityCamera.Heading(): number
	local own = orbit
	return if own then CityOrbit.Heading(own, own.Now) else 0
end

function CityCamera.FaceNorth()
	local own = current()
	if own then
		CityOrbit.FaceNorth(own)
	end
end

-- To the next of the eight headings: 1 to the right, -1 to the left.
function CityCamera.Eighth(direction: number)
	local own = current()
	if own then
		CityOrbit.Eighth(own, direction)
	end
end

-- All of the district; true when it is in view now.
function CityCamera.Whole()
	local own = current()
	if own then
		CityOrbit.Whole(own)
	end
end

function CityCamera.IsWhole(): boolean
	local own = orbit
	return own ~= nil and CityOrbit.IsWhole(own)
end

-- Looks at a cell, near enough to put something there unless `keep` the distance.
function CityCamera.LookAt(cell: number, keep: boolean?)
	local own = current()
	if own then
		CityOrbit.LookAt(own, CityMath.FromMiddle(own.Id, cell))
		if not keep then
			CityOrbit.Near(own, RULES.HandPixels)
		end
	end
end

-- Slides the view until a cell is seen `way` camera pixels from where it is now.
function CityCamera.Carry(cell: number, way: Vector2)
	local own = current()
	if own then
		CityOrbit.Carry(own, CityMath.FromMiddle(own.Id, cell), way)
	end
end

-- How wide a cell in the middle of the view is, in layout pixels: signs and the grid of cells thin out by it.
function CityCamera.CellPixels(): number
	local own = orbit
	return if own then CityOrbit.CellPixels(own, own.Now) / own.Screen.Scale else 0
end

-- True when signs should be few: the city is seen from far away.
function CityCamera.IsFar(): boolean
	local own = orbit
	return own ~= nil and CityOrbit.CellPixels(own, own.Now) / own.Screen.Scale < RULES.SignsFrom
end

-- Fingers, mouse and wheel -----------------------------------------------------------------------------------------------------

local function flat(input: InputObject): Vector2
	return Vector2.new(input.Position.X, input.Position.Y)
end

function CityCamera.Began(input: InputObject, processed: boolean)
	if orbit == nil or processed then
		return
	end
	local kind = input.UserInputType
	if kind == Enum.UserInputType.Touch then
		touches[input] = flat(input)
		fingers = nil
	elseif
		(kind == Enum.UserInputType.MouseButton1 and not painting)
		or kind == Enum.UserInputType.MouseButton2
		or kind == Enum.UserInputType.MouseButton3
	then
		mouseDrag, mouseButton = flat(input), kind
	end
end

function CityCamera.Changed(input: InputObject, processed: boolean)
	local own = current()
	if own == nil then
		return
	end
	local kind = input.UserInputType
	if kind == Enum.UserInputType.Touch then
		local before = touches[input]
		if before == nil then
			return
		end
		local position = flat(input)
		local other: Vector2? = nil
		for touch, place in touches do
			if touch ~= input then
				other = place
			end
		end
		touches[input] = position
		if other then
			-- Two fingers slide, pinch and twist, whatever is in hand
			local held = fingers or CityOrbit.Fingers()
			fingers = held
			CityOrbit.Pinch(own, held, pixelOf(before), pixelOf(other), pixelOf(position), pixelOf(other))
		elseif not painting then
			CityOrbit.Drag(own, pixelOf(before), pixelOf(position))
		end
	elseif kind == Enum.UserInputType.MouseMovement then
		local before = mouseDrag
		if before then
			local position = flat(input)
			mouseDrag = position
			if mouseButton == Enum.UserInputType.MouseButton1 then
				CityOrbit.Drag(own, pixelOf(before), pixelOf(position))
			else
				local turn = (position - before) * UiConfig.OrbitDegreesPerPixel
				CityOrbit.Turn(own, turn.X, turn.Y)
			end
		end
	elseif kind == Enum.UserInputType.MouseWheel and not processed then
		CityOrbit.Zoom(
			own,
			if input.Position.Z > 0 then UiConfig.WheelZoom else 1 / UiConfig.WheelZoom,
			UserInputService:GetMouseLocation()
		)
	end
end

function CityCamera.Ended(input: InputObject)
	touches[input] = nil
	fingers = nil
	if input.UserInputType == mouseButton then
		mouseDrag, mouseButton = nil, nil
	end
end

-- The window lost its focus: nothing is held any more.
function CityCamera.Dropped()
	mouseDrag, mouseButton, fingers = nil, nil, nil
	table.clear(touches)
end

return CityCamera
