--!strict
-- The camera. In play it is Roblox's own, set to a distance that suits the size of the body. While building it
-- glides to a district, fits it into the free part of the screen, and turns and zooms by finger, mouse or stick.
-- An open district (a deck) is a city view of its own: there Ui/CityCamera says where the camera stands and takes the
-- fingers, and the calls below pass through to it.
-- Whatever goes wrong, the camera is handed back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ArrivalView = require(Shared.ArrivalView)
local Body = require(Shared.Body)
local BodyConfig = require(Shared.Config.BodyConfig)
local CityUiConfig = require(Shared.Config.CityUiConfig)
local FieldConfig = require(Shared.Config.FieldConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local Inside = require(Shared.Inside)
local UiConfig = require(Shared.Config.UiConfig)

local Ui = script.Parent.Parent:WaitForChild("Ui")
local ClearView = require(Ui.ClearView)
local CityCamera = require(Ui.CityCamera)
local CityMath = require(Ui.CityMath)
local Settings = require(Ui.Settings)
local ViewMath = require(Ui.ViewMath)

type DistrictId = GridConfig.GridId

local CameraController = { Priority = 35 }

local STEP_NAME = "TownCamera"
local player = Players.LocalPlayer :: Player
local townStore: any = nil
local hero: any = nil -- InsideController: while the player walks inside as a hero, the camera is an ordinary one

-- How the camera should stand
type Aim = {
	Yaw: number,
	Pitch: number,
	Zoom: number,
	Pan: Vector2, -- body units from the middle of the grid: X, and Y in a cave or Z on a deck
}

local district: DistrictId? = nil
local aim: Aim = { Yaw = 0, Pitch = 45, Zoom = 1, Pan = Vector2.zero } -- where it wants to be
local now: Aim = { Yaw = 0, Pitch = 45, Zoom = 1, Pan = Vector2.zero }
local untouched = true -- the player has not zoomed yet
-- From the body's middle, in body units, so that a moving or growing body does not smear the view
local nowTarget: Vector3? = nil
local nowLies = 0 -- how much the view goes around a cave that lies down (ViewMath.Facing), and that cave's axes
local nowLain = CFrame.identity
local nowLean = Vector2.zero -- yaw and pitch: how the camera leans with a limb that is propped up
local viewScale: number? = nil -- glides after the host's size, because a body grows in steps
local nowDistance = 1 -- body units, before zoom
local nowOffset = Vector2.zero
local freeCenter: Vector2? = nil -- viewport pixels
local freeSize = Vector2.zero

local from: CFrame? = nil -- the glide in or out starts here
local glide = 1 -- 0..1
local swung: number? = nil -- how far round the body it goes (ViewMath.Swing)
local glideSeconds = UiConfig.EnterSeconds
local walkingFov: number? = nil -- Roblox's own field of view, while it is changed
local leaving = false
local arriving = false -- Roblox's camera rests, because the body has just jumped
local arrivedAt = -math.huge -- when the body last jumped to another place
local bound: Vector3? = nil -- the place it travels to

local shakeStrength, shakeUntil = 0, 0
local kickStrength, kickedAt = 0, -math.huge
local thudStrength, thudAt = 0, -math.huge
local touches: { [InputObject]: Vector2 } = {}
local mouseDrag: Vector2? = nil
local mouseButton: Enum.UserInputType? = nil
local painting = false -- one finger and the left button belong to somebody else
-- As last fitted: body units for a pixel at zoom 1, how much of the grid is in view then, and half its size
local unitsPerPixel = 0
local seenHalf, gridHalf = Vector2.zero, Vector2.zero
local glance: { Position: Vector3, Until: number }? = nil
-- The last fit is good until the grid or the room for it changes
local fitted = {
	Id = nil :: DistrictId?,
	Free = Vector2.zero,
	Offset = Vector2.zero,
	Fov = 0,
	Turn = nil :: CFrame?, -- how the grid was turned from what the camera goes around
	Distance = 1,
}
-- While walking, in body units
local walkUnits = UiConfig.WalkDistance -- the player's own zoom
local fightUnits: number? = nil -- instead of it during a fight
local onField = false -- that fight is on a battlefield
local nearSince: number? = nil -- since when the camera has been nearer than that: a wall, or the player zoomed in
local bodyScale: number? = nil -- as last seen
local walkScale = 1 -- glides after it, because a body grows in steps
local walkFactor = 1 -- further back on a narrow screen
local heldUntil = 0 -- the distance is not the player's to change before this
local lastRoot: Vector3? = nil
local leavingTown = false -- it goes back from a district, whose side of him is anywhere
local away = false -- down in the mine, where DeepCamera has the camera: nothing here touches it or learns from it
local cameOut = false -- the hero has been inside, and the camera has not been put behind the golem yet

local function hostRoot(host: Model): BasePart?
	local root = host:FindFirstChild("HumanoidRootPart") or host.PrimaryPart
	return if root and root:IsA("BasePart") then root else nil
end

-- Studs from the golem while walking, for a distance in body units
local function walkStuds(units: number, scale: number): number
	return units * scale * walkFactor
end

local function handBack()
	district, from, nowTarget, mouseDrag, viewScale = nil, nil, nil, nil, nil
	leaving, leavingTown, glance = false, false, nil
	glide = 1
	heldUntil = os.clock() + UiConfig.WalkHoldSeconds
	table.clear(touches)
	CityCamera.Open(nil)
	local camera = workspace.CurrentCamera
	if camera then
		if walkingFov then
			camera.FieldOfView = walkingFov
			walkingFov = nil
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
		camera.CameraType = Enum.CameraType.Custom
	end
end

local function flatFacing(root: BasePart): CFrame
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 0.05 then CFrame.lookAlong(Vector3.zero, flat.Unit) else CFrame.identity
end

-- Where Roblox's camera will pick up again: behind him, or on the side that a look over his shoulder came from.
local function walkingView(root: BasePart, camera: Camera, scale: number): CFrame
	local look = if leavingTown then root.CFrame.LookVector else camera.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.05 then flat.Unit else root.CFrame.LookVector
	local direction = (flat - Vector3.new(0, 0.35, 0)).Unit
	local head = root.Position + Vector3.new(0, UiConfig.WalkHeight * scale, 0)
	return CFrame.lookAt(head - direction * walkStuds(fightUnits or walkUnits, scale), head)
end

local function readSticks(dt: number)
	if UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad then
		return
	end
	for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then
			local push = Vector2.new(input.Position.X, input.Position.Y)
			if push.Magnitude > 0.2 then
				CameraController.Orbit(push.X * UiConfig.StickOrbitSpeed * dt, -push.Y * UiConfig.StickOrbitSpeed * dt)
			end
		elseif input.KeyCode == Enum.KeyCode.ButtonR2 and input.Position.Z > 0.15 then
			CameraController.Zoom(1 - input.Position.Z * UiConfig.StickZoomSpeed * dt)
		elseif input.KeyCode == Enum.KeyCode.ButtonL2 and input.Position.Z > 0.15 then
			CameraController.Zoom(1 + input.Position.Z * UiConfig.StickZoomSpeed * dt)
		end
	end
end

local function ease(share: number): number
	return TweenService:GetValue(share, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
end

local function clampPan(pan: Vector2, zoom: number): Vector2
	local id = district
	local most = if id and GridConfig.Grids[id].Kind ~= "Cave"
		then gridHalf * math.clamp(1 - zoom * 0.5, 0, 1) -- seen aslant, so only roughly
		else (gridHalf - seenHalf * zoom):Max(Vector2.zero)
	return Vector2.new(math.clamp(pan.X, -most.X, most.X), math.clamp(pan.Y, -most.Y, most.Y))
end

-- On the way to where the camera belongs in a district, around the body that carries it.
local function glided(goal: CFrame, root: BasePart, scale: number, dt: number): CFrame
	local start = from
	if start == nil or glide >= 1 then
		return goal
	elseif (start.Position - goal.Position).Magnitude > CityUiConfig.SwingMost * scale then
		glide = 1 -- another body, or another place
		return goal
	end
	glide = math.min(1, glide + dt / glideSeconds)
	local at, around = ViewMath.Swing(start, goal, root.Position, CityUiConfig.SwingClear * scale, ease(glide), swung)
	swung = around
	return at
end

-- How big the body is that the camera keeps its distance from: after it has grown the camera moves back.
local function stepScale(scale: number, dt: number): number
	local before = viewScale
	local grown = scale
	if before and math.abs(scale - before) <= UiConfig.WalkGrowStep and math.abs(scale - before) > 0.005 then
		grown = before + (scale - before) * (1 - math.exp(-dt * UiConfig.CameraSpeed))
	end
	viewScale = grown
	return grown
end

-- Looks over the golem's shoulder at a place in the world for a moment. True while it does.
local function stepGlance(camera: Camera, root: BasePart, humanoid: Humanoid?, scale: number, dt: number): boolean
	local seen = glance
	if seen == nil then
		return false
	end
	if os.clock() > seen.Until or (humanoid and humanoid.MoveDirection.Magnitude > 0.1) then
		glance = nil
		from, glide, leaving = camera.CFrame, 0, true
		return false
	end
	camera.CameraType = Enum.CameraType.Scriptable
	local head = root.Position + Vector3.new(0, UiConfig.WalkHeight * scale, 0)
	local away = Vector3.new(seen.Position.X - head.X, 0, seen.Position.Z - head.Z)
	away = if away.Magnitude > 1 then away.Unit else root.CFrame.LookVector
	local eye = head - away * CityUiConfig.GlanceBack * scale + Vector3.new(0, CityUiConfig.GlanceUp * scale, 0)
	glide = math.min(1, glide + dt / CityUiConfig.GlanceGlide)
	camera.CFrame = (from or camera.CFrame):Lerp(CFrame.lookAt(eye, seen.Position), ease(glide))
	return true
end

local function stepDistrict(camera: Camera, dt: number)
	local id = district
	if id == nil and not leaving and glance == nil then
		return
	end
	local character = player.Character
	local host = townStore and townStore.MyHost() or character
	local root = host and hostRoot(host)
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if host == nil or root == nil or (humanoid and humanoid.Health <= 0) then
		handBack()
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	local scale = Body.Scale(host)

	if id == nil and character then
		-- Back to the player's own body, whichever one was looked at
		root = hostRoot(character) or root
		scale = Body.Scale(character)
	end
	if id == nil and stepGlance(camera, root, humanoid, scale, dt) then
		return
	end
	if leaving then
		glide = math.min(1, glide + dt / (if leavingTown then CityUiConfig.SwingSeconds else UiConfig.LeaveSeconds))
		local start = from or camera.CFrame
		local goal = walkingView(root, camera, scale)
		if leavingTown and (start.Position - goal.Position).Magnitude <= CityUiConfig.SwingMost * scale then
			-- Around him, not through him
			camera.CFrame, swung =
				ViewMath.Swing(start, goal, root.Position, CityUiConfig.SwingClear * scale, ease(glide), swung)
		else
			camera.CFrame = start:Lerp(goal, ease(glide))
		end
		if walkingFov then
			camera.FieldOfView += (walkingFov - camera.FieldOfView) * glide
		end
		if glide >= 1 then
			handBack()
		end
		return
	end

	if id == nil then
		return
	end
	local base = CityMath.Base(host, id, scale)
	if base == nil then
		if not CityMath.IsThere(host, id) then
			handBack() -- there is no such ground on this host, and there won't be
		end
		return
	end
	readSticks(dt)

	-- Everything drifts to its goal; to another district the whole camera swings around the body (glided).
	local alpha = 1 - math.exp(-dt * UiConfig.CameraSpeed)
	local cave = GridConfig.Grids[id].Kind == "Cave"
	local middle, half = CityMath.Middle(id)
	local goalTarget = (base * (middle * scale) - root.Position) / scale
	local size = stepScale(scale, dt)
	local viewport = camera.ViewportSize
	local home = walkingFov or camera.FieldOfView
	walkingFov = home
	-- Narrow on open land as well: seen aslant with a wide view the far cells would be half the size of the near ones
	local wanted = if cave then UiConfig.CaveFieldOfView else CityCamera.FieldOfView
	local fov = camera.FieldOfView + (wanted - camera.FieldOfView) * alpha
	camera.FieldOfView = if math.abs(fov - wanted) < 0.05 then wanted else fov
	if not cave then
		-- The city view: turned, tilted and slid freely, in the axes of the body part that carries the deck
		local goal, looksAt = CityCamera.Step(base, scale, dt, size)
		if goal and looksAt then
			camera.CFrame = glided(goal, root, scale, dt)
			camera.Focus = CFrame.new(looksAt)
		end
		return
	end
	local center = freeCenter or viewport / 2
	local free = if freeCenter then freeSize else viewport * 0.7
	local goalOffset = center - viewport / 2
	-- What the camera will go around, to fit the grid as it is seen from there
	local around, turn = flatFacing(root).Rotation, CFrame.identity
	local opening = if GridConfig.Grids[id].Faces == "Back" then -base.LookVector else base.LookVector
	-- Sitting, his middle is this far over the ground; standing, further
	local beside = around:VectorToObjectSpace(goalTarget) + Vector3.new(0, BodyConfig.SitUnits, 0)
	local goalLies = 0
	if cave then
		around, goalLies = ViewMath.Facing(around, base, CityUiConfig.LieFrom, CityUiConfig.LieTo)
		turn = around:ToObjectSpace(base.Rotation)
	end
	local fittedTurn = fitted.Turn
	local turnedBy = if fittedTurn then select(2, fittedTurn:ToObjectSpace(turn):ToAxisAngle()) else math.huge
	if
		fitted.Id ~= id
		or fitted.Free ~= free
		or fitted.Offset ~= goalOffset
		or fitted.Fov ~= wanted
		or turnedBy > math.rad(CityUiConfig.RefitDegrees)
	then
		local edge = if cave
			then UiConfig.CaveMargin
			else math.min(UiConfig.FitMargin, free.Y * UiConfig.FitMarginShare)
		local view = CityUiConfig.Views[id]
		local corners = CityMath.Corners(id)
		if cave then
			corners = ViewMath.Turned(corners, CFrame.identity, turn)
		end
		local far = UiConfig.CaveNearest
		for _ = 1, 4 do -- how far the camera leans depends on how far away it is
			local aside, lean = 0, 0
			if cave then
				aside, lean = ViewMath.Lean(view.Pitch, opening, goalLies, beside, far, CityUiConfig.Lean)
			end
			far = ViewMath.FitOrbit(
				corners,
				view.Yaw + aside * CityUiConfig.Lean.FitShare,
				view.Pitch + lean,
				wanted,
				viewport.Y,
				goalOffset,
				free - Vector2.new(edge, edge) * 2,
				UiConfig.CaveNearest
			)
		end
		fitted = { Id = id, Free = free, Offset = goalOffset, Fov = wanted, Turn = turn, Distance = far }
	end
	local fit = fitted.Distance
	unitsPerPixel = fit * math.tan(math.rad(wanted) / 2) / (viewport.Y / 2)
	seenHalf = free / 2 * unitsPerPixel
	gridHalf = half
	if untouched then
		-- Cells no finger can hit are of no use: a small screen starts nearer
		aim.Zoom = math.clamp(GridConfig.Cell / unitsPerPixel / UiConfig.CaveCellPixels, UiConfig.CaveZoomMin, 1)
	end
	aim.Pan = clampPan(aim.Pan, aim.Zoom)
	local fresh = nowTarget == nil
	if nowTarget == nil then
		nowTarget, nowDistance, nowOffset = goalTarget, fit, goalOffset
		now = table.clone(aim)
	end
	local target = (nowTarget :: Vector3):Lerp(goalTarget, alpha)
	nowTarget = target
	nowDistance += (fit - nowDistance) * alpha
	nowOffset = nowOffset:Lerp(goalOffset, alpha)
	now.Yaw += ((aim.Yaw - now.Yaw + 180) % 360 - 180) * alpha
	now.Pitch += (aim.Pitch - now.Pitch) * alpha
	now.Zoom += (aim.Zoom - now.Zoom) * alpha
	now.Pan = now.Pan:Lerp(aim.Pan, alpha)
	local pan = if cave
		then Vector3.new(now.Pan.X, now.Pan.Y, 0)
		else Vector3.new(now.Pan.X, CityMath.Rise(id, now.Pan.Y, now.Pan.X), now.Pan.Y)
	local panned = (target + base.Rotation * pan) * scale
	local distance = nowDistance * size * now.Zoom
	-- A cave in a limb that lies down is looked into along its own axes, not the body's: a seated golem's shins
	local facing, pitch = flatFacing(root).Rotation, now.Pitch
	if cave then
		if goalLies > 0 then
			-- Kept as the body sees it: from one leg to the other, and to a cave that stands, the view swings over
			local lain = facing:ToObjectSpace(base.Rotation)
			nowLain = if nowLies > 1e-3 and not fresh then nowLain:Lerp(lain, alpha) else lain
		end
		local aside, down = ViewMath.Lean(pitch, opening, goalLies, beside, distance / scale, CityUiConfig.Lean)
		local lean = Vector2.new(aside, down)
		nowLean = if fresh then lean else nowLean:Lerp(lean, alpha)
		pitch += nowLean.Y
	end
	nowLies = if fresh then goalLies else nowLies + (goalLies - nowLies) * alpha
	if nowLies > 1e-3 then
		facing = facing:Lerp(facing * nowLain, nowLies)
		pitch = ViewMath.LiePitch(pitch, nowLies, CityUiConfig.LiePitch)
	end
	local goal = ViewMath.Orbit(
		root.Position + panned,
		facing,
		now.Yaw + (if cave then nowLean.X else 0),
		pitch,
		distance,
		camera.FieldOfView,
		viewport.Y,
		nowOffset
	)
	camera.CFrame = glided(goal, root, scale, dt)
	camera.Focus = CFrame.new(root.Position + target * scale)
end

-- How far away the camera is from what it looks at. Shake and push are shares of it, so they are as big on the screen beside
-- a house as behind a giant.
local function viewDistance(camera: Camera): number
	local character = player.Character
	local most = UiConfig.WalkDistanceMax * (if character then Body.Scale(character) else 1)
	return math.min((camera.CFrame.Position - camera.Focus.Position).Magnitude, most)
end

local function stepShake(camera: Camera)
	local left = shakeUntil - os.clock()
	if left <= 0 then
		return
	end
	local fade = left / UiConfig.ShakeSeconds
	local size = UiConfig.ShakeShare * viewDistance(camera) * shakeStrength * fade * fade
	local time = os.clock() * UiConfig.ShakeFrequency
	-- Moves only, never turns: Roblox's camera reads its own direction back every frame.
	camera.CFrame *= CFrame.new(math.noise(time, 0.5) * 2 * size, math.noise(0.5, time) * 2 * size, 0)
end

-- A push towards what happened that springs back
local function stepKick(camera: Camera)
	local share = (os.clock() - kickedAt) / UiConfig.KickSeconds
	if share >= 1 then
		return
	end
	local push = if share < 0.2 then share / 0.2 else ((1 - share) / 0.8) ^ 2
	camera.CFrame *= CFrame.new(0, 0, -UiConfig.KickShare * viewDistance(camera) * kickStrength * push)
end

-- Drops at once and comes back up slowly
local function stepThud(camera: Camera)
	local share = (os.clock() - thudAt) / UiConfig.ThudSeconds
	if share >= 1 then
		return
	end
	local drop = if share < 0.18 then share / 0.18 else ((1 - share) / 0.82) ^ 2
	camera.CFrame += Vector3.yAxis * -(UiConfig.ThudShare * viewDistance(camera) * thudStrength * drop)
end

-- Roblox's camera goes on after an arrival
local function endArrival(camera: Camera)
	if arriving then
		arriving = false
		-- It takes over the distance only while the limits of the zoom are held around it (stepWalking)
		heldUntil = os.clock() + UiConfig.WalkHoldSeconds
		if camera.CameraType == Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Custom
		end
	end
end

-- After a teleport the camera would still look the old way, on Battle Isle often out to sea. It gets behind the body.
-- On touch Roblox's camera keeps a direction of its own and forgets what is written here, so it rests meanwhile
-- (UiConfig.ArriveSeconds), and goes on from there.
local function stepArrival(camera: Camera)
	local character = player.Character
	local root = character and hostRoot(character)
	if away or (hero and hero.IsInside()) then
		lastRoot, cameOut, arriving = nil, true, false
		return
	elseif district ~= nil then
		cameOut = false -- the next thing he saw was his kingdom
	end
	if character == nil or root == nil or district ~= nil or leaving then
		lastRoot, arrivedAt = nil, -math.huge
		if district == nil and not leaving then
			endArrival(camera)
		end
		arriving = false -- else whoever took the camera gives it back
		return
	end
	local before = lastRoot
	lastRoot = root.Position
	-- Out of the golem is as far as any teleport, and the camera still looks the way it did in there
	if cameOut or (before and (root.Position - before).Magnitude >= UiConfig.TeleportStuds) then
		arrivedAt = os.clock()
		if camera.CameraType == Enum.CameraType.Custom then
			arriving = true
			camera.CameraType = Enum.CameraType.Scriptable
		end
	elseif os.clock() - arrivedAt > UiConfig.ArriveSeconds then
		endArrival(camera)
		-- Written on until it has: or the view would jump in and slide out again
		if os.clock() - arrivedAt > UiConfig.ArriveSeconds + UiConfig.WalkHoldSeconds then
			return
		end
	end
	cameOut = false
	local scale = Body.Scale(character)
	local distance = walkStuds(fightUnits or walkUnits, scale)
	local head = root.Position + Vector3.new(0, UiConfig.WalkHeight * scale, 0)
	local place = if bound then bound - head else nil
	local direction = ArrivalView.Direction(
		flatFacing(root).LookVector,
		if onField then nil else place,
		distance,
		walkFactor,
		if onField then FieldConfig.Slope else nil
	)
	camera.CFrame = CFrame.lookAt(head - direction * distance, head)
end

-- Trees and rocks do not stand in the way of building.
local function stepClear(camera: Camera, dt: number)
	local id = district
	local character = player.Character
	local body = character and hostRoot(character)
	if onField and id == nil and character and body then
		-- On a battlefield nothing hides the golem and the soldiers round it: no gatehouse, no tree
		local look = camera.CFrame.LookVector
		local ahead = Vector3.new(look.X, 0, look.Z)
		ahead = if ahead.Magnitude > 0.05 then ahead.Unit * FieldConfig.Sight else Vector3.zero
		local feet = body.Position.Y - UiConfig.WalkRoot * Body.Scale(character)
		ClearView.Step(
			dt,
			camera.CFrame.Position,
			body.Position + ahead,
			FieldConfig.Sight,
			feet + 3,
			workspace:FindFirstChild("Battlefield")
		)
		return
	end
	local host = townStore and townStore.MyHost() or character
	local grid = if id then GridConfig.Grids[id] else nil
	local deck: CFrame? = nil
	if id and host and grid and not Inside.IsStaged(id) then -- nothing of the island stands on the stage
		deck = Grid.Look(host, id, Grid.Cell(id, math.ceil(grid.Columns / 2), math.ceil(grid.Rows / 2)))
	end
	if id == nil or host == nil or grid == nil or deck == nil then
		ClearView.Step(dt, Vector3.zero, nil, 0, 0)
		return
	end
	local scale = Body.Scale(host)
	local half = math.max(grid.Columns, grid.Rows) / 2 * GridConfig.Cell * scale
	local at: Vector3 = (deck :: CFrame).Position
	ClearView.Step(dt, camera.CFrame.Position, at, half, at.Y - (if grid.Kind == "Cave" then half else 0))
end

-- Walking distance -------------------------------------------------------------------------------

-- Roblox's camera has no "set distance", but it obeys the limits at once. Least must stay below most at every moment.
local function limitZoom(least: number, most: number)
	if most >= player.CameraMinZoomDistance then
		player.CameraMaxZoomDistance = most
		player.CameraMinZoomDistance = least
	else
		player.CameraMinZoomDistance = least
		player.CameraMaxZoomDistance = most
	end
end

-- Learns how far away the player likes the camera. A wall behind the body brings it nearer as well, so nearer counts only
-- after a while.
local function learnZoom(camera: Camera, scale: number, time: number)
	local seen = (camera.CFrame.Position - camera.Focus.Position).Magnitude / walkStuds(1, scale)
	seen = math.clamp(seen, UiConfig.WalkDistanceMin, UiConfig.WalkDistanceMax)
	if seen > walkUnits - 0.1 then
		walkUnits, nearSince = math.max(seen, walkUnits), nil
	elseif nearSince == nil then
		nearSince = time
	elseif time - (nearSince :: number) > UiConfig.WalkLearnSeconds then
		walkUnits, nearSince = seen, nil
	end
end

-- Bigger body, further camera, without a jolt. The player's own zoom is kept, in proportion.
local function stepWalking(camera: Camera, dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character == nil or humanoid == nil or character:GetAttribute("BodyScale") == nil then
		return
	end
	if away or (hero and hero.IsInside()) then
		bodyScale = nil -- the golem's distance again, at once, when the player comes out
		return
	end
	local scale, time = Body.Scale(character), os.clock()
	local before = bodyScale
	bodyScale = scale
	if before == nil or math.abs(scale - before) > UiConfig.WalkGrowStep then
		walkScale = scale -- a new body, or another size for another place: no glide
		heldUntil = time + UiConfig.WalkHoldSeconds
	elseif walkScale ~= scale then
		walkScale += (scale - walkScale) * (1 - math.exp(-dt * UiConfig.CameraSpeed))
		if math.abs(scale - walkScale) < 0.01 then
			walkScale = scale
		end
		heldUntil = time + UiConfig.WalkHoldSeconds
	end

	-- Bodies are not scaled by the Humanoid, so Roblox's camera looks at the same few studs above the hips of any giant.
	local lift = Vector3.new(0, UiConfig.WalkHeight * walkScale - UiConfig.RobloxCameraHeight, 0)
	if not humanoid.CameraOffset:FuzzyEq(lift, 1e-3) then
		humanoid.CameraOffset = lift
	end

	local least, most = walkStuds(UiConfig.WalkDistanceMin, walkScale), walkStuds(UiConfig.WalkDistanceMax, walkScale)
	if time < heldUntil then
		nearSince = nil
		least = walkStuds(fightUnits or walkUnits, walkScale)
		most = least
	elseif district == nil and not leaving and glance == nil and fightUnits == nil then
		learnZoom(camera, scale, time)
	end
	if
		math.abs(player.CameraMinZoomDistance - least) > 0.01
		or math.abs(player.CameraMaxZoomDistance - most) > 0.01
	then
		limitZoom(least, most)
	end
end

-- True while something else has the camera (the mine). Afterwards the golem is seen from as far as the player had it.
function CameraController.SetAway(now: boolean)
	local camera = workspace.CurrentCamera
	if now and not away and camera then
		endArrival(camera)
	end
	away = now
end

-- A wider view during a fight, `units` body units away; nil gives the player's own zoom back.
function CameraController.SetFight(units: number?, field: boolean?)
	if field and not onField then
		cameOut = true -- behind the golem, and looking down on the field
	end
	onField = field == true
	if units ~= fightUnits then
		fightUnits = if units then math.clamp(units, UiConfig.WalkDistanceMin, UiConfig.WalkDistanceMax) else nil
		heldUntil = os.clock() + UiConfig.WalkHoldSeconds
	end
end

local function step(dt: number)
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	local factor = ViewMath.WalkFactor(camera.ViewportSize, UiConfig.WalkNarrow, UiConfig.WalkNarrowMost)
	if factor ~= walkFactor then
		walkFactor = factor -- the phone was turned: the player's own zoom stays, in proportion
		heldUntil = os.clock() + UiConfig.WalkHoldSeconds
	end
	local ok, problem = pcall(stepDistrict, camera, dt)
	if not ok then
		warn("[CameraController] " .. tostring(problem))
		handBack()
	end
	stepClear(camera, dt)
	stepArrival(camera)
	stepWalking(camera, dt)
	stepShake(camera)
	stepKick(camera)
	stepThud(camera)
end

-- Glides to a district; nil gives the camera back.
function CameraController.FocusDistrict(id: DistrictId?)
	local camera = workspace.CurrentCamera
	if camera == nil then
		return
	end
	if id == nil then
		if district then
			from = camera.CFrame
			glide, swung = 0, nil
			leaving, leavingTown = true, true
			district = nil
			fitted.Id = nil
			mouseDrag = nil
			table.clear(touches)
			CityCamera.Open(nil)
		end
		return
	end
	if GridConfig.Grids[id] == nil then
		return
	end
	glance = nil
	if district ~= id then
		-- From where the camera is, be it on its way or before another district
		glide = if district and GuiService.ReducedMotionEnabled then 1 else 0
		glideSeconds = if district then CityUiConfig.SwingSeconds else UiConfig.EnterSeconds
		from, swung = camera.CFrame, nil
		nowTarget = nil
	end
	leaving, leavingTown = false, false
	district = id
	CityCamera.Open(id)
	local view = CityUiConfig.Views[id]
	aim = { Yaw = view.Yaw, Pitch = view.Pitch, Zoom = 1, Pan = Vector2.zero }
	untouched = true
end

function CameraController.Focused(): DistrictId?
	return district
end

-- The part of the screen the UI leaves free, in viewport pixels.
function CameraController.SetFree(center: Vector2?, size: Vector2?)
	freeCenter = center
	freeSize = size or Vector2.zero
	CityCamera.SetFree(center, size)
end

function CameraController.Orbit(yaw: number, pitch: number)
	if district == nil then
		return
	elseif CityCamera.Active() then
		CityCamera.Orbit(yaw, pitch)
		return
	end
	local view = CityUiConfig.Views[district :: DistrictId]
	local home, limit = view.Yaw, view.YawLimit
	aim.Yaw = math.clamp(aim.Yaw + yaw, home - limit, home + limit)
	-- Over a cave that lies down the camera leans out the other way: far out it would see the floors from below
	local most = if nowLies > 0.5 then math.min(view.PitchMax, CityUiConfig.LiePitchMost) else view.PitchMax
	aim.Pitch = math.clamp(aim.Pitch + pitch, view.PitchMin, most)
end

-- `at` stays where it is on the screen: a point as InputObject.Position gives it.
function CameraController.Zoom(factor: number, at: Vector2?)
	local id = district
	if id == nil then
		return
	elseif CityCamera.Active() then
		CityCamera.Zoom(factor, at)
		return
	end
	local before = aim.Zoom
	aim.Zoom = math.clamp(before * factor, UiConfig.CaveZoomMin, UiConfig.CaveZoomMax)
	untouched = false
	local center = freeCenter
	if at and center then
		local beside = at + GuiService:GetGuiInset() - center
		aim.Pan -= CityMath.Slide(id, beside, aim.Yaw, aim.Pitch, aim.Pan.Y) * unitsPerPixel * (before - aim.Zoom)
	end
	aim.Pan = clampPan(aim.Pan, aim.Zoom)
end

-- Moves the view over the grid with a drag of so many pixels. Returns the pixels there was no more room for.
function CameraController.Pan(delta: Vector2): Vector2
	if CityCamera.Active() then
		return CityCamera.Pan(delta)
	end
	local id, perPixel = district, unitsPerPixel * aim.Zoom
	if id == nil or perPixel <= 0 then
		return delta
	end
	local way = CityMath.Slide(id, delta, aim.Yaw, aim.Pitch, aim.Pan.Y) * perPixel
	local before = aim.Pan
	aim.Pan = clampPan(before + way, aim.Zoom)
	local share = if way.Magnitude > 1e-6 then math.clamp((aim.Pan - before).Magnitude / way.Magnitude, 0, 1) else 1
	return delta * (1 - share)
end

-- The angle the view is turned to, for keys that move a cursor over the ground.
function CameraController.Yaw(): number
	return if CityCamera.Active() then CityCamera.Yaw() else aim.Yaw
end

-- The golem is about to travel to this place; nil when it stays or has been there for a while. See ArrivePitch.
function CameraController.Bound(place: Vector3?)
	bound = place
end

-- Looks at a place in the world for a moment, then hands the camera back. Walking on ends it at once.
function CameraController.Glance(position: Vector3)
	local camera = workspace.CurrentCamera
	if camera and district == nil and not leaving and not (hero and hero.IsInside()) then
		from, glide = camera.CFrame, 0
		glance = { Position = position, Until = os.clock() + CityUiConfig.GlanceSeconds }
	end
end

-- Moves the view so that a place of the grid is well inside it: body units from its middle, as Aim.Pan.
function CameraController.Show(place: Vector2)
	if CityCamera.Active() then
		CityCamera.Show(place)
		return
	end
	local reach = seenHalf * aim.Zoom * UiConfig.CursorEdge
	if untouched and aim.Zoom < 1 then
		untouched = false -- the player looks closer now; a new layout must not throw the view back
	end
	local pan = aim.Pan
	aim.Pan = clampPan(
		Vector2.new(
			math.clamp(pan.X, place.X - reach.X, place.X + reach.X),
			math.clamp(pan.Y, place.Y - reach.Y, place.Y + reach.Y)
		),
		aim.Zoom
	)
end

-- While digging one finger and the left mouse button paint. Two fingers and the right button still move the camera.
function CameraController.SetPainting(on: boolean, finger: boolean?)
	painting = on
	CityCamera.SetPainting(on, finger)
	if on and mouseButton == Enum.UserInputType.MouseButton1 then
		mouseDrag = nil
	end
end

-- A tiny shake, 0..1.
function CameraController.Shake(strength: number)
	if not Settings.Get("Shake") or GuiService.ReducedMotionEnabled then
		return
	end
	-- A step must not end the shake of a landing
	local left = math.max(0, (shakeUntil - os.clock()) / UiConfig.ShakeSeconds)
	if strength >= shakeStrength * left * left then
		shakeStrength = math.clamp(strength, 0, 1)
		shakeUntil = os.clock() + UiConfig.ShakeSeconds
	end
end

-- A short push forward, 0..1, for something big.
function CameraController.Kick(strength: number)
	if Settings.Get("Shake") and not GuiService.ReducedMotionEnabled then
		kickStrength, kickedAt = math.clamp(strength, 0, 1), os.clock()
	end
end

-- Something heavy came down, 0..1. A step does not cut short the thud of a landing.
function CameraController.Thud(strength: number)
	if not Settings.Get("Shake") or GuiService.ReducedMotionEnabled then
		return
	end
	local left = math.clamp(1 - (os.clock() - thudAt) / UiConfig.ThudSeconds, 0, 1)
	if strength >= thudStrength * left * left then
		thudStrength, thudAt = math.clamp(strength, 0, 1), os.clock()
	end
end

-- Input ------------------------------------------------------------------------------------------

local function drag(delta: Vector2)
	CameraController.Orbit(delta.X * UiConfig.OrbitDegreesPerPixel, delta.Y * UiConfig.OrbitDegreesPerPixel)
end

local function flat(input: InputObject): Vector2
	return Vector2.new(input.Position.X, input.Position.Y)
end

local function onBegan(input: InputObject, processed: boolean)
	if district == nil or processed then
		return
	elseif CityCamera.Active() then
		CityCamera.Began(input, processed)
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
	if district == nil then
		return
	elseif CityCamera.Active() then
		CityCamera.Changed(input, processed)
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
			local was, is = (before - other).Magnitude, (position - other).Magnitude
			if was > 10 and is > 10 then
				CameraController.Zoom(was / is, (position + other) / 2)
			end
			-- Over the land as far as it goes, then around it
			drag(CameraController.Pan((position - before) / 2))
		elseif not painting then
			drag(CameraController.Pan(position - before))
		end
	elseif input.UserInputType == Enum.UserInputType.MouseMovement then
		local before = mouseDrag
		if before then
			local position = flat(input)
			mouseDrag = position
			if mouseButton == Enum.UserInputType.MouseButton3 then
				CameraController.Pan(position - before)
			elseif mouseButton == Enum.UserInputType.MouseButton1 then
				drag(CameraController.Pan(position - before))
			else
				drag(position - before)
			end
		end
	elseif input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
		CameraController.Zoom(
			if input.Position.Z > 0 then UiConfig.WheelZoom else 1 / UiConfig.WheelZoom,
			UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
		)
	end
end

local function onEnded(input: InputObject)
	CityCamera.Ended(input)
	touches[input] = nil
	if input.UserInputType == mouseButton then
		mouseDrag, mouseButton = nil, nil
	end
end

local function onCharacter(character: Model)
	handBack()
	bodyScale = nil
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.Died:Connect(handBack)
	end
end

function CameraController:Init(controllers: { [string]: any })
	townStore = controllers.TownStore
	hero = controllers.InsideController
end

function CameraController:Start()
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 1, step)
	UserInputService.InputBegan:Connect(onBegan)
	UserInputService.InputChanged:Connect(onChanged)
	UserInputService.InputEnded:Connect(onEnded)
	UserInputService.WindowFocusReleased:Connect(function()
		mouseDrag = nil
		table.clear(touches)
		CityCamera.Dropped()
	end)
	player.CharacterAdded:Connect(onCharacter)
	player.CharacterRemoving:Connect(handBack)
	if player.Character then
		onCharacter(player.Character)
	end
end

return CameraController
