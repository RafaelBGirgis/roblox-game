--!strict
-- The hero inside the golem (HERO.md, CAVERNS.md), behind Inside.On(): asks the server to go inside and back
-- out, builds the stage the player's own kingdom is drawn on while inside, keeps solid ground under the hero
-- (Inside/Ground), takes the hero through the doors between the districts, and has the two views of that space:
--
--   "Foot"   Roblox's own camera behind the hero, as in any Roblox game.
--   "Above"  the view over the city (Shared/InsideCamera): slid with a drag, the keys or a finger, turned with Q and E or
--            two fingers, zoomed with the wheel or a pinch. The hero stands still while it is on.
--
-- For the others: IsInside(), Host() (the stage; TownStore.MyHost gives it while inside), Grid() (the grid the hero is
-- in), View(), SetView(view), Toggle() and the signal Changed, fired when any of these is another.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CarveConfig = require(Shared.Config.CarveConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local Inside = require(Shared.Inside)
local InsideCamera = require(Shared.InsideCamera)
local InsideConfig = require(Shared.Config.InsideConfig)
local InsideGround = require(Shared.InsideGround)
local KingdomTypes = require(Shared.KingdomTypes)
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Util.Signal)

local Client = script.Parent.Parent
local CavernLand = require(Client:WaitForChild("City"):WaitForChild("CavernLand"))
local Ground = require(Client:WaitForChild("Inside"):WaitForChild("Ground"))
local HeroPose = require(Client:WaitForChild("Inside"):WaitForChild("HeroPose"))
local InsideHud = require(Client:WaitForChild("Inside"):WaitForChild("InsideHud"))
local InsideLight = require(Client:WaitForChild("Inside"):WaitForChild("InsideLight"))
local NearWall = require(Client:WaitForChild("Inside"):WaitForChild("NearWall"))
local Stage = require(Client:WaitForChild("Inside"):WaitForChild("Stage"))

type GridId = GridConfig.GridId
type State = KingdomTypes.KingdomState
export type View = "Foot" | "Above"

local InsideController = {
	Priority = 75,
	Changed = Signal.new(), -- (): inside or outside, another grid, another view
}

local STEP_NAME = "TownInsideCamera"
local KEY_ACTION = "TownInsideView"
local ABOVE, FOOT = InsideConfig.Above, InsideConfig.Foot
local ASK_REST = 0.5 -- seconds between two askings
local PLAN_REST = 0.5
local ZOOM_HOLD = 0.4 -- seconds Roblox's camera is held at the distance it begins with
local TURN_PER_PIXEL = 0.35 -- degrees, with the right mouse button

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}

local inside = false
local origin = Vector3.zero
local host: Model? = nil
local grid: GridId? = nil
local view: View = "Foot"
local farBack: number = FOOT.ZoomMax -- how far the camera may go behind the hero now
local hud: InsideHud.Hud? = nil
local askedAt = -math.huge
local planned, plannedAt = false, -math.huge -- the city view has opened by itself since coming in
local arrived = false -- the hero has been seen on the stage since coming in
local doorAt = -math.huge
local zoomHeldUntil = 0
local playerControls: any = nil

-- The view from above
local area: InsideCamera.Area? = nil
local aim: InsideCamera.View? = nil -- where it wants to be
local now: InsideCamera.View? = nil
local height = 0 -- of the ground under it, gliding
local scripted = false -- the camera is ours at the moment
local homeFov: number? = nil
local painting = false -- one finger and the left button belong to somebody else
local touches: { [InputObject]: Vector2 } = {}
local mouseDrag: Vector2? = nil
local mouseButton: Enum.UserInputType? = nil

local function myState(): State?
	local store = controllers.TownStore
	return if store then store.Mine() else nil
end

local function heroParts(): (Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return humanoid, if root and root:IsA("BasePart") then root else nil
end

-- Somebody else has the camera: the build screen and its glides
local function cameraTaken(): boolean
	local camera, city = controllers.CameraController, controllers.CityController
	return (camera ~= nil and camera.Focused() ~= nil) or (city ~= nil and city.IsOpen())
end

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
	end)
end

-- Roblox's camera obeys its limits at once. Least must stay below most at every moment.
local function limitZoom(least: number, most: number)
	if most >= player.CameraMinZoomDistance then
		player.CameraMaxZoomDistance = most
		player.CameraMinZoomDistance = least
	else
		player.CameraMinZoomDistance = least
		player.CameraMaxZoomDistance = most
	end
end

local function areaOf(id: GridId): InsideCamera.Area
	local low, high = Inside.Room(id)
	local wall, out = InsideGround.Wall(id)
	return { Low = low, High = high, Wall = wall, Out = out }
end

-- The camera is Roblox's again, on the hero
local function handBack()
	if not scripted then
		return
	end
	scripted = false
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	if homeFov then
		camera.FieldOfView = homeFov
		homeFov = nil
	end
	if not cameraTaken() then
		local humanoid = heroParts()
		if humanoid then
			camera.CameraSubject = humanoid
		end
		camera.CameraType = Enum.CameraType.Custom
	end
end

-- Without walking on foot (InsideConfig.OnFoot) the city view is all there is inside. Tried until it has opened once.
local function plan()
	local city = controllers.CityController
	if InsideConfig.OnFoot or planned or not arrived or city == nil or os.clock() - plannedAt < PLAN_REST then
		return
	end
	plannedAt = os.clock()
	if not city.IsOpen() then
		city.GoOutside() -- its key says "Plan city" in here
	end
	planned = city.IsOpen()
end

-- The roof is there on foot only: the build screen looks down through it too, whatever the hero's own view is
local function showRoof()
	local wanted: View = if inside and view == "Foot" and not cameraTaken() then "Foot" else "Above"
	local stage = controllers.StageController
	if stage and stage.Renderer then
		stage.Renderer.SetView(wanted) -- and with the roof the floors above each other (STOREYS.md)
	else
		CavernLand.SetView(wanted)
	end
end

-- The hero walks or stands still, as the view asks
local function applyView()
	local humanoid = heroParts()
	local above = inside and view == "Above"
	if humanoid and inside then
		humanoid.WalkSpeed = if above then 0 else InsideConfig.Hero.WalkSpeed
		humanoid.JumpHeight = if above then 0 else InsideConfig.Hero.JumpHeight
	end
	if not cameraTaken() then
		setWalking(not above)
	end
	if not above then
		handBack()
		table.clear(touches)
		mouseDrag, mouseButton = nil, nil
	end
	if hud then
		hud.SetView(above)
	end
	showRoof()
end

-- Roblox's camera behind the hero, looking the way the hero looks and a little down
local function behindHero()
	local camera = workspace.CurrentCamera
	local humanoid, root = heroParts()
	if camera == nil or humanoid == nil or root == nil then
		return
	end
	humanoid.CameraOffset = Vector3.zero
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
	local direction = (flat - Vector3.new(0, FOOT.Down, 0)).Unit
	local head = root.Position + Vector3.new(0, 1.5, 0)
	camera.CameraSubject = humanoid
	camera.CameraType = Enum.CameraType.Custom
	camera.CFrame = CFrame.lookAt(head - direction * FOOT.Zoom, head)
	limitZoom(FOOT.Zoom, FOOT.Zoom)
	zoomHeldUntil = os.clock() + ZOOM_HOLD
end

local function refreshGround()
	local state, id = myState(), grid
	if inside and state and id then
		Ground.Set(state, id)
		-- Rock filled in or a house begun where the hero stands: beside it, before the new blocks push the body about
		local humanoid, root = heroParts()
		local free = if arrived and root then Inside.Unstick(state, id, root.Position - origin) else nil
		if free and humanoid and root then
			local stand = humanoid.HipHeight + root.Size.Y / 2 + 0.3
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = root.CFrame.Rotation + (origin + free + Vector3.new(0, stand, 0))
		end
	end
end

local function setGrid(id: GridId)
	if id == grid then
		return
	end
	grid = id
	NearWall.Clear()
	refreshGround()
	local stage = controllers.StageController
	if stage and not cameraTaken() then
		stage.SetFocus(id) -- drawn in full where the hero is
	end
	if view == "Above" then
		area, aim, now = nil, nil, nil -- over the new grid from the start
	end
	InsideController.Changed:Fire()
end

-- Inside and outside ---------------------------------------------------------------------------------------------

local function begin(slot: number)
	local state = myState()
	local first = not inside
	origin = Inside.Origin(slot)
	if first then
		inside = true
		view = if InsideConfig.OnFoot then "Foot" else "Above"
		arrived = false
		planned, plannedAt = false, -math.huge
		grid = nil
		host = Stage.Build(origin, player.UserId)
		Ground.Start(origin)
		local stage = controllers.StageController
		if stage then
			stage.Rehost() -- the own kingdom is drawn on the stage from now on
		end
	end
	-- The ground at the start first: the server lets go of the hero when it hears of it
	if state then
		local startGrid = Inside.Start(state)
		grid = nil
		setGrid(startGrid)
	end
	if hud then
		hud.SetShown(InsideConfig.OnFoot)
	end
	applyView()
	if first then
		InsideController.Changed:Fire()
	end
	if state then
		Remotes.FireServer("InsideReady")
	end
end

local function finish()
	if not inside then
		return
	end
	inside = false
	view = "Foot"
	handBack()
	NearWall.Clear()
	InsideLight.Leave()
	area, aim, now = nil, nil, nil
	table.clear(touches)
	mouseDrag, mouseButton = nil, nil
	Ground.Clear()
	local stage = controllers.StageController
	if host then
		host:Destroy()
		host = nil
	end
	grid = nil
	if stage then
		if not cameraTaken() then
			stage.SetFocus(nil)
		end
		stage.Rehost()
	end
	-- As the server knows them: its own change of speed arrives over these
	local humanoid = heroParts()
	if humanoid then
		humanoid.WalkSpeed = InsideConfig.Hero.WalkSpeed
		humanoid.JumpHeight = InsideConfig.Hero.JumpHeight
	end
	if not cameraTaken() then
		setWalking(true)
	end
	if hud then
		hud.SetShown(false)
	end
	InsideController.Changed:Fire()
end

local function onState(state: unknown)
	if type(state) ~= "table" then
		return
	end
	local said = state :: { Inside: unknown, Slot: unknown }
	local slot = said.Slot
	if said.Inside == true and type(slot) == "number" and slot >= 0 and slot < InsideConfig.Slots then
		begin(math.floor(slot))
	else
		finish()
	end
end

-- Every frame ----------------------------------------------------------------------------------------------------

-- Where the hero is on the stage, the door it stands in, and the ground that is still to be built
local function stepHero()
	local humanoid, root = heroParts()
	if humanoid == nil or root == nil then
		return
	end
	local at = root.Position - origin
	local state = myState()
	if grid == nil and state then
		-- The kingdom came after the word that the player is inside
		setGrid((Inside.Start(state)))
		Remotes.FireServer("InsideReady")
	end
	if math.abs(at.X) > 4000 or math.abs(at.Y) > 4000 or math.abs(at.Z) > 4000 then
		return -- the body is still on its way to the stage
	end
	if not arrived then
		arrived = true
		if view == "Foot" then
			behindHero()
		end
	end
	if not humanoid.CameraOffset:FuzzyEq(Vector3.zero, 1e-3) then
		humanoid.CameraOffset = Vector3.zero
	end
	if zoomHeldUntil > 0 and os.clock() >= zoomHeldUntil then
		zoomHeldUntil = 0
		farBack = FOOT.ZoomMax
		limitZoom(FOOT.ZoomMin, farBack)
	end
	Ground.Step()

	local here = Inside.GridAt(at, state, grid)
	if here and state and state.Open[here] and Ground.Has(here) then
		setGrid(here)
	end
	local id = grid
	if id == nil or root.Anchored or view == "Above" or os.clock() - doorAt < InsideConfig.DoorRest then
		return
	end
	local door = InsideGround.DoorAt(Ground.Doors(id), at)
	if door and state and state.Open[door.To.Grid] then
		doorAt = os.clock()
		-- The ground there before the hero
		setGrid(door.To.Grid)
		local stand = humanoid.HipHeight + root.Size.Y / 2 + 0.3
		local to = origin + door.Arrive + Vector3.new(0, stand, 0)
		root.AssemblyLinearVelocity = Vector3.zero
		local face = door.Face
		if face then
			-- Into the cavern, away from its mouth, and the camera behind the hero: else it would look at the rock
			root.CFrame = CFrame.lookAt(to, to + face)
			if not cameraTaken() then
				behindHero()
			end
		else
			root.CFrame = root.CFrame.Rotation + to
		end
	end
end

local function keySlide(dt: number, seen: InsideCamera.View, over: InsideCamera.Area): InsideCamera.View
	if UserInputService:GetFocusedTextBox() ~= nil then
		return seen
	end
	local function down(a: Enum.KeyCode, b: Enum.KeyCode): number
		return if UserInputService:IsKeyDown(a) or UserInputService:IsKeyDown(b) then 1 else 0
	end
	local right = down(Enum.KeyCode.D, Enum.KeyCode.Right) - down(Enum.KeyCode.A, Enum.KeyCode.Left)
	local ahead = down(Enum.KeyCode.W, Enum.KeyCode.Up) - down(Enum.KeyCode.S, Enum.KeyCode.Down)
	local turn = (if UserInputService:IsKeyDown(Enum.KeyCode.E) then 1 else 0)
		- (if UserInputService:IsKeyDown(Enum.KeyCode.Q) then 1 else 0)
	if right ~= 0 or ahead ~= 0 then
		local far = ABOVE.KeySlide * seen.Zoom * dt
		seen = InsideCamera.Slide(over, seen, right * far, ahead * far)
	end
	if turn ~= 0 then
		seen = InsideCamera.Turn(over, seen, turn * ABOVE.KeyTurn * dt)
	end
	return seen
end

local function stepAbove(dt: number)
	local camera = workspace.CurrentCamera
	local id = grid
	if camera == nil or id == nil or cameraTaken() then
		scripted = false -- whoever has it gives it back to Roblox; then it is taken again here
		return
	end
	local over: InsideCamera.Area = area or areaOf(id)
	area = over
	local wanted: InsideCamera.View, seen: InsideCamera.View
	local asked, shown = aim, now
	if asked and shown then
		wanted, seen = asked, shown
	else
		local _, root = heroParts()
		local at = if root then root.Position - origin else (over.Low + over.High) / 2
		local state = myState()
		local zoom: number? = nil
		if state and Inside.IsStaged(id) then
			local middle, span = Inside.Spread(state, id)
			local size = camera.ViewportSize
			zoom = InsideCamera.ZoomFor(over, span, size.X / math.max(size.Y, 1))
			-- All of a small cavern; of a big one what is round the hero
			at = if span <= ABOVE.SpanMost then middle + Vector3.new(0, 3, span * ABOVE.SpanNear) else at
		end
		wanted = InsideCamera.Start(over, at, zoom)
		seen = table.clone(wanted)
		height = at.Y - 3
	end
	wanted = keySlide(dt, wanted, over)
	seen = InsideCamera.Glide(seen, wanted, dt)
	aim, now = wanted, seen
	if not over.Wall then
		-- The ground under the view, where there is any
		local cell = Inside.CellAt(id, Vector3.new(seen.U, over.High.Y, seen.V))
		if cell then
			local floor = Inside.Place(id, cell).Y
			height += (floor - height) * (1 - math.exp(-dt * ABOVE.Glide))
		end
	end
	local eye, focus = InsideCamera.Pose(over, seen, height)
	if not scripted then
		scripted = true
		homeFov = homeFov or camera.FieldOfView
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = ABOVE.FieldOfView
	camera.CFrame = CFrame.lookAt(origin + eye, origin + focus)
	camera.Focus = CFrame.new(origin + focus)
end

-- Under a low ceiling the camera cannot go as far back as in a high hall: it glides in, so that it does not jump at the end
-- of a tunnel.
local function stayUnder(dt: number, state: State, id: GridId, at: Vector3)
	local most = FOOT.ZoomMax
	local cell = Inside.CellAt(id, at)
	if cell and Inside.IsStaged(id) then
		-- What is over the head is the roof or the next floor: it counts as the highest ceiling that is no higher
		local room, level = Inside.Headroom(state, id, cell), 0
		for index, high in CarveConfig.Ceilings do
			level = if room >= high then index else level
		end
		most = if room == 0 then farBack else FOOT.Under[math.max(level, 1)]
	end
	if math.abs(most - farBack) > 0.05 then
		farBack += (most - farBack) * (1 - math.exp(-dt * FOOT.UnderGlide))
		farBack = if math.abs(most - farBack) <= 0.05 then most else farBack
		limitZoom(FOOT.ZoomMin, farBack)
	end
end

-- What only counts under the stone: its light, and rock that is in the camera's way. The Deep has its own light.
local function stepStone(dt: number)
	local id, camera, state = grid, workspace.CurrentCamera, myState()
	local store, city = controllers.TownStore, controllers.CityController
	if city and city.IsOpen() then
		id = city.Grid() or id -- the build screen may look at another one
	end
	if
		id == nil
		or camera == nil
		or not arrived
		or GridConfig.Grids[id].Kind == "Deck"
		or (store and store.IsFighting())
	then
		InsideLight.Leave()
		NearWall.Clear()
		return
	end
	local taken = cameraTaken()
	local above = view == "Above" or taken
	local low, high = Inside.Room(id)
	local _, root = heroParts()
	local goal = if above or root == nil then nil else root.Position + Vector3.new(0, 1.5, 0)
	InsideLight.Step(
		dt,
		origin + Vector3.new((low.X + high.X) / 2, low.Y, (low.Z + high.Z) / 2),
		above,
		if Inside.IsStaged(id) then goal else nil,
		camera.CFrame.Position
	)
	if goal and state and zoomHeldUntil == 0 then
		stayUnder(dt, state, id, goal - origin)
	end
	local stage = controllers.StageController
	local renderer = stage and stage.Renderer
	if Inside.IsStaged(id) and state and renderer then
		-- The rock, and floors that lie between the camera and the hero
		local lands: { Instance } = {}
		for _, floor in Grid.Storeys(id) do
			local land = renderer.LandModel(player.UserId, floor)
			if land and land.Parent then
				table.insert(lands, land)
			end
		end
		NearWall.Step(dt, lands, state, id, origin, camera.CFrame.Position, goal)
	end
end

local function step(dt: number)
	if not inside then
		return
	end
	stepHero()
	plan()
	showRoof() -- the build screen opens and closes without asking here
	if view == "Above" then
		stepAbove(dt)
	end
	stepStone(dt)
end

-- The view from above: fingers, mouse and wheel -------------------------------------------------------------------------

local function steering(): (InsideCamera.Area?, InsideCamera.View?)
	if not inside or view ~= "Above" or cameraTaken() then
		return nil, nil
	end
	return area, aim
end

local function perPixel(seen: InsideCamera.View): number
	local camera = workspace.CurrentCamera
	local tall = if camera then camera.ViewportSize.Y else 720
	return InsideCamera.PerPixel(seen, ABOVE.FieldOfView, tall)
end

local function flat(input: InputObject): Vector2
	return Vector2.new(input.Position.X, input.Position.Y)
end

local function onBegan(input: InputObject, processed: boolean)
	local over = steering()
	if over == nil or processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.Touch then
		touches[input] = flat(input)
	elseif
		(input.UserInputType == Enum.UserInputType.MouseButton1 and not painting)
		or input.UserInputType == Enum.UserInputType.MouseButton2
		or input.UserInputType == Enum.UserInputType.MouseButton3
	then
		mouseDrag = flat(input)
		mouseButton = input.UserInputType
	end
end

local function onChanged(input: InputObject, processed: boolean)
	local over, seen = steering()
	if over == nil or seen == nil then
		return
	end
	if input.UserInputType == Enum.UserInputType.Touch then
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
			local factor, degrees, right, down =
				InsideCamera.Fingers(before.X, before.Y, other.X, other.Y, position.X, position.Y, other.X, other.Y)
			seen = InsideCamera.Zoom(over, seen, factor)
			seen = InsideCamera.Turn(over, seen, degrees)
			seen = InsideCamera.Drag(over, seen, right, down, perPixel(seen))
		elseif not painting then
			local moved = position - before
			seen = InsideCamera.Drag(over, seen, moved.X, moved.Y, perPixel(seen))
		end
		aim = seen
	elseif input.UserInputType == Enum.UserInputType.MouseMovement then
		local before = mouseDrag
		if before then
			local position = flat(input)
			local moved = position - before
			mouseDrag = position
			if mouseButton == Enum.UserInputType.MouseButton2 then
				aim = InsideCamera.Turn(over, seen, -moved.X * TURN_PER_PIXEL)
			else
				aim = InsideCamera.Drag(over, seen, moved.X, moved.Y, perPixel(seen))
			end
		end
	elseif input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
		aim = InsideCamera.Zoom(over, seen, if input.Position.Z > 0 then ABOVE.WheelZoom else 1 / ABOVE.WheelZoom)
	end
end

local function onEnded(input: InputObject)
	touches[input] = nil
	if input.UserInputType == mouseButton then
		mouseDrag, mouseButton = nil, nil
	end
end

-- For the others ------------------------------------------------------------------------------------------------------

function InsideController.IsInside(): boolean
	return inside
end

-- The stage: the model the player's own kingdom is drawn on while inside. nil outside.
function InsideController.Host(): Model?
	return if inside then host else nil
end

-- The grid the hero is in; nil outside, and for a moment after coming in
function InsideController.Grid(): GridId?
	return if inside then grid else nil
end

function InsideController.View(): View
	return view
end

function InsideController.SetView(new: View)
	if not inside or new == view or (new ~= "Above" and not (new == "Foot" and InsideConfig.OnFoot)) then
		return
	end
	view = new
	if new == "Above" then
		area, aim, now = nil, nil, nil
	end
	applyView()
	InsideController.Changed:Fire()
end

-- While the player paints in the view from above, one finger and the left button are not the camera's. Two fingers, the
-- right button, the wheel and the keys still are.
function InsideController.SetPainting(on: boolean)
	painting = on
	if on and mouseButton == Enum.UserInputType.MouseButton1 then
		mouseDrag = nil
	end
end

-- Asks the server to go inside, or back outside. It answers with InsideState, or with a word why not.
function InsideController.Toggle()
	if not Inside.On() or os.clock() - askedAt < ASK_REST then
		return
	end
	askedAt = os.clock()
	Remotes.FireServer(if inside then "InsideLeave" else "InsideEnter")
end

function InsideController:Init(loaded: { [string]: any })
	controllers = loaded
end

function InsideController:Start()
	if not Inside.On() then
		return
	end
	hud = InsideHud.new({
		View = function()
			InsideController.SetView(if view == "Above" then "Foot" else "Above")
		end,
	})
	Remotes.OnClientEvent("InsideState", onState)
	local store = controllers.TownStore
	if store then
		store.Changed:Connect(function(townId: number, _state: State, patch: { [string]: any }?)
			-- Only what a body can run into: land, buildings and districts that open
			if
				townId == player.UserId
				and inside
				and (patch == nil or patch.Land or patch.Buildings or patch.Removed or patch.Open)
			then
				refreshGround()
			end
		end)
	end
	local city = controllers.CityController
	if city then
		-- The build screen takes the camera and the walking, and gives both back as for a golem
		city.Closed:Connect(function()
			if inside then
				local stage = controllers.StageController
				if stage and grid then
					stage.SetFocus(grid)
				end
				task.defer(applyView)
				if not InsideConfig.OnFoot then
					InsideController.Toggle() -- out again
				end
			end
		end)
		city.Opened:Connect(function()
			if hud then
				hud.SetShown(false)
			end
		end)
		city.Closed:Connect(function()
			if hud then
				hud.SetShown(inside and InsideConfig.OnFoot)
			end
		end)
	end
	player.CharacterAdded:Connect(function()
		-- A new body is the golem's: whatever the server says next, nothing of the stage may be left
		finish()
	end)
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 2, function(dt: number)
		local ok, problem = pcall(step, dt)
		if not ok then
			warn("[InsideController] " .. tostring(problem))
		end
	end)
	RunService.PreSimulation:Connect(function()
		if inside then
			HeroPose.Step(player.Character)
		end
	end)
	UserInputService.InputBegan:Connect(onBegan)
	UserInputService.InputChanged:Connect(onChanged)
	UserInputService.InputEnded:Connect(onEnded)
	UserInputService.WindowFocusReleased:Connect(function()
		mouseDrag, mouseButton = nil, nil
		table.clear(touches)
	end)
	-- H changes the view while inside; everybody else gets the key otherwise
	ContextActionService:BindAction(
		KEY_ACTION,
		function(_: string, inputState: Enum.UserInputState): Enum.ContextActionResult
			if not inside or cameraTaken() or UserInputService:GetFocusedTextBox() ~= nil then
				return Enum.ContextActionResult.Pass
			elseif inputState == Enum.UserInputState.Begin then
				InsideController.SetView(if view == "Above" then "Foot" else "Above")
			end
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.KeyCode.H
	)
end

return InsideController
