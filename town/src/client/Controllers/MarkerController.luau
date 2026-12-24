--!strict
-- Shows the way to what the people asked for: a column of light in the world, and a pin that sits on the place
-- when it is in view or slides along the edge of the screen, pointing, when it is not.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local DeepConfig = require(Shared.Config.DeepConfig)
local KingdomRequestConfig = require(Shared.Config.KingdomRequestConfig)
local UiConfig = require(Shared.Config.UiConfig)
local WorldConfig = require(Shared.Config.WorldConfig)

local Ui = script.Parent.Parent:WaitForChild("Ui")
local CityLayout = require(Ui.CityLayout)
local Icons = require(Ui.Icons)
local Kit = require(Ui.Kit)
local Layout = require(Ui.Layout)
local PinView = require(Ui.PinView)
local Screen = require(Ui.Screen)

local MarkerController = { Priority = 55 }

type Target = { Position: Vector3, Height: number, Icon: string, Beam: boolean, Arrived: boolean }

local STEP_NAME = "TownMarker"
local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local mount: Screen.Mount
local pin: any = nil
local bounds: Layout.Rect? = nil
local beam: BasePart

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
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
		local at = if typeof(cloud) == "Vector3" then Vector3.new(cloud.X, 0, cloud.Z) else valley.Center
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
			Position = lake.Center,
			Height = height,
			Icon = "Drain",
			Beam = true,
			Arrived = flat(lake.Center, here) < lake.Radius * hide,
		}
	elseif place == "Mountain" then
		local mountain = WorldConfig.Mountain
		return {
			Position = mountain.Center,
			Height = mountain.Height + height * 0.5,
			Icon = "Up",
			Beam = true,
			Arrived = flat(mountain.Center, here) < mountain.Radius and here.Y > mountain.ColdFrom,
		}
	elseif place == "Grove" or place == "Outcrop" then
		local at = nearest(if place == "Grove" then WorldConfig.Groves else WorldConfig.Outcrops, here)
		return {
			Position = at,
			Height = height,
			Icon = if place == "Grove" then "Wood" else "Ore",
			Beam = true,
			Arrived = flat(at, here) < WorldConfig.GatherRadius * hide,
		}
	elseif place == "OldMoss" then
		local moss = controllers.TownStore.HostOf(WorldConfig.OldMoss.TownId)
		local at = if moss then moss:GetPivot().Position else WorldConfig.OldMoss.Position
		local scale = if moss then Body.Scale(moss) else 4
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
			Position = door.Position,
			Height = height,
			Icon = "Deep",
			Beam = true,
			Arrived = flat(door.Position, here) < door.Radius,
		}
	elseif place == "Meadow" then
		local meadow = WorldConfig.Meadow
		return {
			Position = meadow.Center,
			Height = height,
			Icon = "Plus",
			Beam = true,
			Arrived = flat(meadow.Center, here) < meadow.Radius * hide,
		}
	end
	return nil
end

-- Where a place that requests name is, near the player; for a look at it.
function MarkerController.PlaceOf(place: string): Vector3?
	local character = player.Character
	local here = if character then character:GetPivot().Position else Vector3.zero
	local target = findTarget(place, here)
	return if target then target.Position + Vector3.new(0, target.Height * 0.3, 0) else nil
end

local function currentTarget(): (Target?, Vector3)
	local character = player.Character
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
	then
		return nil, here
	end
	local target = findTarget(config.Place :: string, here)
	return if target and not target.Arrived then target else nil, here
end

local function step()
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
		bounds = CityLayout.Hud(width, height, input == "Touch", false).Marker
	end)
	pin = PinView.new(mount.Root)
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
			RunService:UnbindFromRenderStep(STEP_NAME)
			warn("[MarkerController] " .. tostring(problem))
		end
	end)
end

return MarkerController
