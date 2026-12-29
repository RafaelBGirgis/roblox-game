--!strict
-- The picture and the hand in a battle seen from above (WAR.md): a camera that is pushed over the field by keys, at the window's
-- edge, with the middle button or a finger, and what a press meant: a click, a frame drawn round squads, an order. Who is chosen and
-- what is ordered, ModeController knows.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ABOVE = require(Shared.Config.FieldConfig).Above
local AboveMath = require(Shared.AboveMath)
local Battlefield = require(Shared.World.Battlefield)

export type Hooks = {
	Pick: (at: Vector2, more: boolean) -> (), -- the left button on somebody or nothing
	Order: (at: Vector2) -> (), -- the right one
	Tap: (at: Vector2) -> (), -- a finger: either of the two
	Box: (from: Vector2, to: Vector2, more: boolean) -> (),
	Free: () -> boolean, -- nothing lies over the field
}

local STEP = "WarAbove"
local PUSH: { [Enum.KeyCode]: { number } } = {
	[Enum.KeyCode.W] = { 0, -1 },
	[Enum.KeyCode.Up] = { 0, -1 },
	[Enum.KeyCode.S] = { 0, 1 },
	[Enum.KeyCode.Down] = { 0, 1 },
	[Enum.KeyCode.A] = { -1, 0 },
	[Enum.KeyCode.Left] = { -1, 0 },
	[Enum.KeyCode.D] = { 1, 0 },
	[Enum.KeyCode.Right] = { 1, 0 },
}

local function firstFar(): number
	local camera = workspace.CurrentCamera :: Camera?
	return if camera then AboveMath.First(camera.ViewportSize.X, camera.ViewportSize.Y) else ABOVE.First
end

local AboveView = {}

local function flat(input: InputObject): Vector2
	-- Counted from under Roblox's own bar; the camera counts from the window's corner
	return Vector2.new(input.Position.X, input.Position.Y) + (GuiService:GetGuiInset())
end

local function more(): boolean
	return UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
end

function AboveView.new(field: Battlefield.Field, start: { X: number, Z: number }, hooks: Hooks)
	local view = {}
	local goal: AboveMath.Aim = AboveMath.Clamp({ X = start.X, Z = start.Z, Far = firstFar() }, field.X, field.Z)
	local now: AboveMath.Aim = table.clone(goal)
	local height = field.HeightAt(goal.X, goal.Z)
	local lens: number? = nil -- Roblox's own
	local connections: { RBXScriptConnection } = {}

	local gui = Instance.new("ScreenGui")
	gui.Name = "TownWarFrame"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 7
	local box = Instance.new("Frame")
	box.Name = "Box"
	box.Visible = false
	box.BackgroundColor3 = Color3.new(1, 1, 1)
	box.BackgroundTransparency = 0.88
	box.BorderSizePixel = 0
	local edge = Instance.new("UIStroke")
	edge.Color = Color3.new(1, 1, 1)
	edge.Thickness = 2
	edge.Parent = box
	box.Parent = gui
	gui.Parent = (Players.LocalPlayer :: any):WaitForChild("PlayerGui")

	local function high(): number
		local camera = workspace.CurrentCamera :: Camera?
		return if camera then camera.ViewportSize.Y else 720
	end

	local function push(right: number, down: number, atOnce: boolean?)
		local x, z = AboveMath.Ground(right, down, goal.Far, high())
		goal = AboveMath.Clamp({ X = goal.X + x, Z = goal.Z + z, Far = goal.Far }, field.X, field.Z)
		if atOnce then
			now = table.clone(goal)
		end
	end

	-- What lies under a point of the picture, as if the land were level
	function view.GroundAt(at: Vector2): (number, number)
		local camera = workspace.CurrentCamera :: Camera
		local ray = camera:ViewportPointToRay(at.X, at.Y)
		local down = math.min(-0.05, ray.Direction.Y)
		local x, z = 0, 0
		local level = height
		for _ = 1, 3 do -- hills: a little nearer each time
			local long = (level - ray.Origin.Y) / down
			x, z = ray.Origin.X + ray.Direction.X * long, ray.Origin.Z + ray.Direction.Z * long
			level = field.HeightAt(x, z)
		end
		return x, z
	end

	local function zoom(times: number, at: Vector2)
		local x, z = view.GroundAt(at)
		goal = AboveMath.Clamp(AboveMath.Zoom(goal, times, x, z), field.X, field.Z)
	end

	function view.LookAt(x: number, z: number)
		goal = AboveMath.Clamp({ X = x, Z = z, Far = goal.Far }, field.X, field.Z)
	end

	function view.Aim(): AboveMath.Aim
		return now
	end

	function view.Focus(): Vector3
		return Vector3.new(now.X, height, now.Z)
	end

	-- The hand ------------------------------------------------------------------------------------

	local pressed: Vector2?, framing = nil, false -- the left button
	local dragging: Vector2? = nil -- the middle one
	type Finger = { From: Vector2, At: Vector2, Since: number, Moved: boolean }
	local fingers: { [InputObject]: Finger } = {}
	local pinched = false -- until every finger is gone

	local function showBox(from: Vector2, to: Vector2)
		box.Visible = true
		box.Position = UDim2.fromOffset(math.min(from.X, to.X), math.min(from.Y, to.Y))
		box.Size = UDim2.fromOffset(math.abs(from.X - to.X), math.abs(from.Y - to.Y))
	end

	local function countFingers(): number
		local many = 0
		for _ in fingers do
			many += 1
		end
		return many
	end

	local function drop()
		pressed, framing, dragging, pinched = nil, false, nil, false
		table.clear(fingers)
		box.Visible = false
	end

	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if processed or not hooks.Free() then
				return
			end
			local kind, at = input.UserInputType, flat(input)
			if kind == Enum.UserInputType.MouseButton1 then
				pressed, framing = at, false
			elseif kind == Enum.UserInputType.MouseButton2 then
				hooks.Order(at)
			elseif kind == Enum.UserInputType.MouseButton3 then
				dragging = at
			elseif kind == Enum.UserInputType.Touch then
				fingers[input] = { From = at, At = at, Since = os.clock(), Moved = false }
				if countFingers() > 1 then
					pinched, framing, box.Visible = true, false, false
				end
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
			local kind = input.UserInputType
			if kind == Enum.UserInputType.MouseWheel then
				if not processed and hooks.Free() then
					zoom(if input.Position.Z > 0 then 1 / ABOVE.Wheel else ABOVE.Wheel, flat(input))
				end
			elseif kind == Enum.UserInputType.MouseMovement then
				local at, from = flat(input), pressed
				if from and (framing or (at - from).Magnitude > ABOVE.Drag) then
					framing = true
					showBox(from, at)
				end
				local before = dragging
				if before then
					push(before.X - at.X, before.Y - at.Y, true)
					dragging = at
				end
			elseif kind == Enum.UserInputType.Touch then
				local finger = fingers[input]
				if finger == nil then
					return
				end
				local at, before = flat(input), finger.At
				finger.At = at
				if pinched then
					for other, second in fingers do
						if other ~= input then
							local was, is = (before - second.At).Magnitude, (at - second.At).Magnitude
							if was > 10 and is > 10 then
								zoom(was / is, (at + second.At) / 2)
							end
							push((before.X - at.X) / 2, (before.Y - at.Y) / 2, true)
							break
						end
					end
				elseif framing then
					showBox(finger.From, at)
				elseif finger.Moved then
					push(before.X - at.X, before.Y - at.Y, true)
				elseif (at - finger.From).Magnitude > ABOVE.Drag * 1.5 then
					finger.Moved = true
				end
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input: InputObject)
			local kind, at = input.UserInputType, flat(input)
			if kind == Enum.UserInputType.MouseButton1 then
				local from, framed = pressed, framing
				pressed, framing, box.Visible = nil, false, false
				if from and framed then
					hooks.Box(from, at, more())
				elseif from then
					hooks.Pick(at, more())
				end
			elseif kind == Enum.UserInputType.MouseButton3 then
				dragging = nil
			elseif kind == Enum.UserInputType.Touch then
				local finger = fingers[input]
				fingers[input] = nil
				if finger == nil then
					return
				elseif pinched then
					pinched = countFingers() > 0
				elseif framing then
					framing, box.Visible = false, false
					hooks.Box(finger.From, at, false)
				elseif not finger.Moved then
					hooks.Tap(at)
				end
			end
		end)
	)
	table.insert(connections, UserInputService.WindowFocusReleased:Connect(drop))

	-- Each frame ----------------------------------------------------------------------------------

	local function pushKeys(dt: number)
		if not hooks.Free() or UserInputService:GetFocusedTextBox() then
			return
		end
		local right, down = 0, 0
		for key, way in PUSH do
			if UserInputService:IsKeyDown(key) then
				right, down = right + way[1], down + way[2]
			end
		end
		local camera = workspace.CurrentCamera :: Camera
		if UserInputService.MouseEnabled and not UserInputService.TouchEnabled and pressed == nil then
			local at, size = UserInputService:GetMouseLocation(), camera.ViewportSize
			-- Outside of the window it is on its way to something else
			if at.X >= 0 and at.Y >= 0 and at.X <= size.X and at.Y <= size.Y then
				right += if at.X < ABOVE.Edge then -1 elseif at.X > size.X - ABOVE.Edge then 1 else 0
				down += if at.Y < ABOVE.Edge then -1 elseif at.Y > size.Y - ABOVE.Edge then 1 else 0
			end
		end
		if right ~= 0 or down ~= 0 then
			local long = math.sqrt(right * right + down * down)
			local fast = ABOVE.Keys * high() * dt / long
			push(right * fast, down * fast)
		end
	end

	RunService:BindToRenderStep(STEP, Enum.RenderPriority.Camera.Value + 6, function(dt: number)
		local camera = workspace.CurrentCamera :: Camera?
		if camera == nil then
			return
		end
		pushKeys(dt)
		-- A finger that rests draws a frame from there
		if not pinched and not framing then
			for _, finger in fingers do
				if not finger.Moved and os.clock() - finger.Since > ABOVE.Hold then
					framing = true
					showBox(finger.From, finger.At)
				end
			end
		end
		local share = 1 - math.exp(-dt * ABOVE.Glide)
		now.X += (goal.X - now.X) * share
		now.Z += (goal.Z - now.Z) * share
		now.Far += (goal.Far - now.Far) * share
		height += (math.min(30, field.HeightAt(now.X, now.Z)) - height) * math.min(1, dt * 4)
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Scriptable
		end
		lens = lens or camera.FieldOfView
		camera.FieldOfView = ABOVE.Lens
		camera.CFrame = AboveMath.Frame(now, height)
		camera.Focus = CFrame.new(now.X, height, now.Z)
	end)

	function view.Destroy()
		RunService:UnbindFromRenderStep(STEP)
		for _, connection in connections do
			connection:Disconnect()
		end
		gui:Destroy()
		local camera = workspace.CurrentCamera :: Camera?
		if camera then
			camera.FieldOfView = lens or 70
			camera.CameraType = Enum.CameraType.Custom
		end
	end
	return view
end

return table.freeze(AboveView)
