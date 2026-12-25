--!strict
-- The glowing key on the golem's chest that leads into the caves. And the way to what the people asked for: a column of light in the world, and a pin that sits on the place
-- when it is in view or slides along the edge of the screen, pointing, when it is not.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local CityUiConfig = require(Shared.Config.CityUiConfig)
local DeepConfig = require(Shared.Config.DeepConfig)
local KingdomRequestConfig = require(Shared.Config.KingdomRequestConfig)
local Land = require(Shared.World.Land)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local UiConfig = require(Shared.Config.UiConfig)
local WorldConfig = require(Shared.Config.WorldConfig)

local Ui = script.Parent.Parent:WaitForChild("Ui")
local CityLand = require(Ui.CityLand)
local CityMath = require(Ui.CityMath)
local Icons = require(Ui.Icons)
local Kit = require(Ui.Kit)
local Layout = require(Ui.Layout)
local MapLayout = require(Ui.MapLayout)
local PinView = require(Ui.PinView)
local Screen = require(Ui.Screen)
local Theme = require(Ui.Theme)

local MarkerController = { Priority = 55 }

type Target = { Position: Vector3, Height: number, Icon: string, Beam: boolean, Arrived: boolean }

local STEP_NAME = "TownMarker"
local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local mount: Screen.Mount
local pin: any = nil
local bounds: Layout.Rect? = nil
local beam: BasePart
local chest: Kit.Key? = nil
local halo: Frame

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

-- On the ground there, or on the water. Asked for every frame, and most places never move: the last answer is kept.
local lastX, lastZ, lastY = math.huge, math.huge, 0
local function onGround(at: Vector3): Vector3
	if math.abs(at.X - lastX) + math.abs(at.Z - lastZ) > 2 then
		lastX, lastZ = at.X, at.Z
		lastY = math.max(Land.HeightAt(at.X, at.Z), WorldConfig.WaterLevel)
	end
	return Vector3.new(at.X, lastY, at.Z)
end

local function nearest(places: { Vector3 }, here: Vector3): Vector3
	local best, bestDistance = places[1], math.huge
	for _, place in places do
		local distance = flat(place, here)
		if distance < bestDistance then
			best, bestDistance = place, distance
		end
	end
	return best
end

local function findTarget(place: string, here: Vector3): Target?
	local hide = UiConfig.MarkerHideShare
	local height = UiConfig.MarkerHeight
	if place == "RainValley" then
		local cloud = workspace:GetAttribute("RainCloudPosition")
		local valley = WorldConfig.RainValley
		local at = onGround(if typeof(cloud) == "Vector3" then cloud else valley.Center)
		return {
			Position = at,
			Height = height,
			Icon = "Water",
			Beam = true,
			Arrived = flat(at, here) < valley.CloudRadius * hide,
		}
	elseif place == "Lake" then
		local lake = WorldConfig.Lake
		return {
			Position = onGround(lake.Center),
			Height = height,
			Icon = "Drain",
			Beam = true,
			Arrived = flat(lake.Center, here) < lake.Radius * hide,
		}
	elseif place == "Mountain" then
		local mountain = WorldConfig.Mountain
		return {
			Position = onGround(mountain.Center),
			Height = height,
			Icon = "Up",
			Beam = true,
			Arrived = flat(mountain.Center, here) < mountain.Radius and here.Y > mountain.ColdFrom,
		}
	elseif place == "Grove" or place == "Outcrop" then
		local at = onGround(nearest(if place == "Grove" then WorldConfig.Groves else WorldConfig.Outcrops, here))
		return {
			Position = at,
			Height = height,
			Icon = if place == "Grove" then "Wood" else "Ore",
			Beam = true,
			Arrived = flat(at, here) < WorldConfig.GatherRadius * hide,
		}
	elseif place == "OldMoss" then
		local moss = controllers.TownStore.HostOf(WorldConfig.OldMoss.TownId)
		-- From far away he may not be there yet: then where he always is
		local at = if moss then moss:GetPivot().Position else onGround(WorldConfig.OldMoss.Position)
		local scale = if moss then Body.Scale(moss) else WorldConfig.OldMoss.Scale
		return {
			Position = at,
			Height = 5 * scale,
			Icon = "People",
			Beam = false,
			Arrived = flat(at, here) < WorldConfig.BridgeDistance * hide,
		}
	elseif place == "DeepStair" then
		local door = DeepConfig.Door
		return {
			Position = onGround(door.Position),
			Height = height,
			Icon = "Deep",
			Beam = true,
			Arrived = flat(door.Position, here) < door.Radius,
		}
	elseif place == "Meadow" then
		local meadow = WorldConfig.Meadow
		return {
			Position = onGround(meadow.Center),
			Height = height,
			Icon = "Plus",
			Beam = true,
			Arrived = flat(meadow.Center, here) < meadow.Radius * hide,
		}
	end
	return nil
end

-- The player's golem: while they walk inside as a hero, the one that sleeps in the world
local function golem(): Model?
	local store = controllers.TownStore
	return if store then store.Golem() else player.Character
end

local function isHero(): boolean
	local store = controllers.TownStore
	return store ~= nil and store.IsHero()
end

-- Where a place that requests name is, near the player; for a look at it.
function MarkerController.PlaceOf(place: string): Vector3?
	local character = golem()
	local here = if character then character:GetPivot().Position else Vector3.zero
	local target = findTarget(place, here)
	return if target then target.Position + Vector3.new(0, target.Height * 0.3, 0) else nil
end

local function currentTarget(): (Target?, Vector3)
	local character = golem()
	local here = if character then character:GetPivot().Position else Vector3.zero
	local state = controllers.TownStore and controllers.TownStore.Mine()
	local request = state and state.Request
	local config = if request then KingdomRequestConfig[request.Kind] else nil
	if
		character == nil
		or config == nil
		or config.Place == nil
		or controllers.BuildController.IsOpen()
		or controllers.TownStore.IsFighting()
		or isHero() -- a pin over the island means nothing in there
	then
		return nil, here
	end
	local target = findTarget(config.Place :: string, here)
	return if target and not target.Arrived then target else nil, here
end

-- The key sits on the chest, for a new player also when the camera stands behind the golem; later only while the chest is
-- in view, or it would always lie in the middle of the screen.
local function stepChest()
	local key, camera, area = chest, workspace.CurrentCamera, bounds
	if key == nil then
		return
	end
	local store = controllers.TownStore
	local state, host = store and store.Mine(), store and store.MyHost()
	local seen: Vector3? = nil
	local hud = controllers.HudController
	if
		state
		and host
		and camera
		and not controllers.CityController.IsOpen()
		and not store.IsFighting()
		and not store.IsHero()
		and not (hud and hud.IsSheetOpen())
	then
		local id = GridConfig.Heart.Grid
		local scale = Body.Scale(host)
		-- A cavern is not on the body: there the key sits on its mouth
		local mouth = Grid.Mouth(host, id)
		local base = mouth or CityMath.Base(host, id, scale)
		if base then
			local cave = GridConfig.Caves[id]
			local middle = if mouth
				then Vector3.new(0, cave.Rows * GridConfig.Cell / 2, -cave.Depth / 2)
				else CityMath.Middle(id)
			local at = base * (middle * scale)
			local facing = (camera.CFrame.Position - at).Unit:Dot(base.LookVector)
			if facing > CityUiConfig.ChestFacing or CityLand.IsLearning(state) then
				seen = camera:WorldToScreenPoint(at)
			end
		end
	end
	local half = CityUiConfig.ChestPixels / 2
	local shown = false
	if seen and seen.Z > 0 and area then
		local at = mount.ToLayout(Vector2.new(seen.X, seen.Y))
		shown = at.X > area.X + half
			and at.X < area.X + area.W - half
			and at.Y > area.Y + half
			and at.Y < area.Y + area.H - half
		key.Root.Position = UDim2.fromOffset(at.X, at.Y)
		local swell = if GuiService.ReducedMotionEnabled then 0.5 else 0.5 + 0.5 * math.sin(os.clock() * 3.5)
		local size = CityUiConfig.ChestPixels + 14 + swell * 16
		halo.Position = key.Root.Position
		halo.Size = UDim2.fromOffset(size, size)
		halo.BackgroundTransparency = 0.45 + swell * 0.35
	end
	key.Root.Visible, halo.Visible = shown, shown
end

local function step()
	stepChest()
	local target, here = currentTarget()
	local camera = workspace.CurrentCamera
	local area = bounds
	if target == nil or camera == nil or area == nil then
		pin.SetVisible(false)
		beam.Transparency = 1
		return
	end
	local time = os.clock()
	if target.Beam then
		local height = target.Height * 1.6
		beam.Size = Vector3.new(height, UiConfig.MarkerBeamWidth, UiConfig.MarkerBeamWidth)
		beam.CFrame = CFrame.new(target.Position + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		beam.Transparency = 0.72 + 0.08 * math.sin(time * 2.5)
	else
		beam.Transparency = 1
	end

	local tip = target.Position + Vector3.new(0, target.Height, 0)
	local seen = camera:WorldToScreenPoint(tip)
	local point = mount.ToLayout(Vector2.new(seen.X, seen.Y))
	local at, direction = PinView.Clamp(point, seen.Z > 0, area)
	local character = player.Character
	local stride = 2.2 * (if character then Body.Scale(character) else 1)
	pin.Set(at, direction, math.floor(flat(target.Position, here) / stride), time)
	Icons.Draw(pin.Icon, target.Icon)
	pin.SetVisible(true)
end

function MarkerController:Init(loaded: { [string]: any })
	controllers = loaded
	mount = Screen.Mount("TownMarker", 3, function(width, height, input)
		bounds = MapLayout.Marker(width, height, input == "Touch")
	end)
	pin = PinView.new(mount.Root)
	local size = CityUiConfig.ChestPixels
	halo = Kit.new("Frame", {
		Name = "Halo",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Theme.Honey,
		Visible = false,
		Parent = mount.Root,
	})
	Kit.new("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = halo })
	local key = Kit.Key({
		Name = "Chest",
		Icon = "Caves",
		IconSize = size - 20,
		Radius = size // 2,
		Color = Theme.Persimmon,
		Size = UDim2.fromOffset(size, size),
	}, function()
		controllers.CityController.GoInside()
	end)
	key.Root.AnchorPoint = Vector2.new(0.5, 0.5)
	key.Root.ZIndex = 2
	key.Root.Visible = false
	key.Root.Parent = mount.Root
	chest = key
	beam = Kit.new("Part", {
		Name = "RequestBeam",
		Shape = Enum.PartType.Cylinder,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Material = Enum.Material.Neon,
		Color = Color3.fromRGB(255, 200, 90),
		Transparency = 1,
		Parent = workspace,
	})
end

function MarkerController:Start()
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 3, function()
		local ok, problem = pcall(step)
		if not ok then
			pin.SetVisible(false)
			if chest then
				chest.Root.Visible, halo.Visible = false, false
			end
			RunService:UnbindFromRenderStep(STEP_NAME)
			warn("[MarkerController] " .. tostring(problem))
		end
	end)
end

return MarkerController
