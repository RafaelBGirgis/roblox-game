--!strict
-- Draws every town on its giant: land, buildings, damage, flood water, and lights at night.
--
-- All parts live on this client only, in workspace.Towns (not in the character: changing parts under a Humanoid is
-- expensive), and are welded to the body so they follow every animation. The state is compared with what stands there
-- and only the differences are built, a limited number of parts per frame. Growing bodies are followed in place.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local DistrictConfig = require(Shared.Config.DistrictConfig)
local StyleConfig = require(Shared.Config.StyleConfig)
local TownConfig = require(Shared.Config.TownConfig)
local TownSim = require(Shared.Sim.TownSim)
local Types = require(Shared.Types)

local Town = script.Parent.Parent.Town
local BuildingModels = require(Town.BuildingModels)
local Deck = require(Town.Deck)
local Kit = require(Town.Kit)

type DistrictId = Types.DistrictId
type TownState = Types.TownState

type Land = { Handle: Kit.Handle, Flood: Kit.Handle?, Level: number }
type Placed = { Handle: Kit.Handle, Signature: string, Kind: string, LightsAt: number }
type Rendered = {
	TownId: number,
	Mine: boolean,
	Host: Model?,
	DeadHost: Model?, -- its joints are gone; wait for the next body
	Connections: { RBXScriptConnection },
	Folder: Folder?,
	Scale: number,
	Level: number,
	Epoch: number, -- goes up whenever everything was taken down
	Dirty: boolean,
	Lands: { [DistrictId]: Land },
	Placed: { [number]: Placed },
	Pops: { [number]: number }, -- building id → when it popped up
	Shakes: { [number]: number },
	Lights: { [BasePart]: PointLight },
	Hidden: { [Instance]: number }, -- accessory parts and decals → their own transparency
	Flood: number, -- units of water shown
	MillAngle: number,
}

local TownRenderer = { Priority = 20 }

local DETAIL = StyleConfig.Detail
local POP_SECONDS = 0.55
local SHAKE_SECONDS = 0.6

local towns: { [number]: Rendered } = {}
local root: Folder
local store: any
local budget = 0

local function isNight(): boolean
	return workspace:GetAttribute("IsNight") == true
end

-- Taking down -----------------------------------------------------------------------------------------------------

local function clear(town: Rendered)
	for _, connection in town.Connections do
		connection:Disconnect()
	end
	for thing, transparency in town.Hidden do
		(thing :: any).Transparency = transparency
	end
	if town.Folder then
		town.Folder:Destroy()
	end
	town.Connections = {}
	town.Hidden = {}
	town.Lands = {}
	town.Placed = {}
	town.Pops = {}
	town.Shakes = {}
	town.Lights = {}
	town.Folder = nil
	town.Host = nil
	town.Flood = 0
	town.Epoch += 1
	town.Dirty = true
end

-- Building --------------------------------------------------------------------------------------------------------

local function conditionOf(building: Types.Building): BuildingModels.Condition
	if building.Health < TownConfig.BrokenBelow then
		return "Broken"
	elseif building.Health < StyleConfig.DamagedBelow then
		return "Damaged"
	end
	return "Good"
end

-- How far a building under construction shows itself, in steps
local function stageOf(building: Types.Building): number
	if building.Progress >= 1 then
		return 1
	end
	return math.floor(building.Progress * StyleConfig.BuildStages) / StyleConfig.BuildStages
end

-- A building is drawn again only when this changes
local function signature(state: TownState, building: Types.Building, level: number): string
	return table.concat({
		building.Kind,
		building.District,
		tostring(building.Plot),
		tostring(stageOf(building)),
		conditionOf(building),
		TownSim.MainCulture(state) or "Young",
		tostring(level),
	}, "|")
end

local function lookOf(state: TownState, building: Types.Building, level: number): BuildingModels.Look
	return {
		Culture = TownSim.MainCulture(state),
		Variant = building.Id,
		Progress = stageOf(building),
		Condition = conditionOf(building),
		Level = level,
	}
end

-- Hats, hair, wings and shoulder pets that a district would grow through go away on this screen.
local function hideAccessories(town: Rendered, state: TownState)
	local host = town.Host
	if host == nil then
		return
	end
	for _, accessory in host:GetChildren() do
		local handle = if accessory:IsA("Accessory") then accessory:FindFirstChild("Handle") else nil
		-- Layered clothing hugs the body and stays under the moss
		if
			handle == nil
			or not handle:IsA("BasePart")
			or town.Hidden[handle]
			or handle:FindFirstChildOfClass("WrapLayer")
		then
			continue
		end
		for districtId, district in DistrictConfig do
			local bodyPart = if state.Unlocked[districtId] then Body.Part(host, districtId) else nil
			if bodyPart == nil then
				continue
			end
			local at = bodyPart.CFrame:ToObjectSpace(handle.CFrame)
			local size = handle.Size / 2
			local half = (at.RightVector:Abs() * size.X + at.UpVector:Abs() * size.Y + at.LookVector:Abs() * size.Z)
				/ town.Scale
			local middle = at.Position / town.Scale - district.Deck
			local low, high = -0.12, 0.8
			if districtId == "Back" then
				low, high = -1.1, 0.8
			end
			local overlapX = district.Size.X / 2 + half.X - math.abs(middle.X)
			local overlapZ = district.Size.Y / 2 + half.Z - math.abs(middle.Z)
			local overlapY = math.min(high, middle.Y + half.Y) - math.max(low, middle.Y - half.Y)
			if math.min(overlapX, overlapY, overlapZ) > 0.08 then
				for _, thing in { handle :: Instance, table.unpack(handle:GetDescendants()) } do
					if thing:IsA("BasePart") or thing:IsA("Decal") then
						town.Hidden[thing] = thing.Transparency
						thing.Transparency = 1
					end
				end
				break
			end
		end
	end
end

-- A few real lights, on the player's own town only: lantern towers first, then one lamp per district
local function placeLights(town: Rendered)
	if not town.Mine then
		return
	end
	local wanted: { [BasePart]: boolean } = {}
	local count = 0
	local function want(handle: Kit.Handle)
		for _, item in handle.Items do
			if item.Spec.Tag == "Glow" and count < StyleConfig.Lamp.MaxPerTown then
				wanted[item.Part] = true
				count += 1
				return
			end
		end
	end
	local lanterns = 0
	for _, placed in town.Placed do
		if placed.Kind == "Lantern" and lanterns < 2 then
			lanterns += 1
			want(placed.Handle)
		end
	end
	for _, land in town.Lands do
		want(land.Handle)
	end
	for part, light in town.Lights do
		if not wanted[part] then
			light:Destroy()
			town.Lights[part] = nil
		end
	end
	for part in wanted do
		local light = town.Lights[part]
		if light == nil then
			light = Instance.new("PointLight")
			light.Color = StyleConfig.Lamp.Color
			light.Brightness = StyleConfig.Lamp.Brightness
			light.Shadows = false
			light.Parent = part
			town.Lights[part] = light
		end
		light.Range = StyleConfig.Lamp.RangeUnits * town.Scale
		light.Enabled = isNight()
	end
end

-- Compares the state with what stands on the body. Returns true when everything is up to date; false when this
-- frame's budget ran out first.
local function reconcile(town: Rendered, state: TownState): boolean
	local host, folder = town.Host, town.Folder
	if host == nil or folder == nil then
		return true
	end
	local night = isNight()
	for districtId in DistrictConfig do
		local land = town.Lands[districtId]
		if not state.Unlocked[districtId] then
			if land then
				Kit.Destroy(land.Handle)
				if land.Flood then
					Kit.Destroy(land.Flood)
				end
				town.Lands[districtId] = nil
			end
		elseif land == nil or land.Level ~= town.Level then
			if budget <= 0 then
				return false
			end
			local bodyPart = Body.Part(host, districtId)
			if bodyPart == nil then
				return false
			end
			local handle = Deck.Build(districtId, town.Scale, town.Level, bodyPart)
			Kit.SetNight(handle, night)
			handle.Model.Parent = folder
			budget -= #handle.Items
			if land then
				Kit.Destroy(land.Handle)
				land.Handle = handle
				land.Level = town.Level
			else
				town.Lands[districtId] = { Handle = handle, Level = town.Level }
			end
		end
	end

	local seen: { [number]: boolean } = {}
	for _, building in state.Buildings do
		seen[building.Id] = true
		local wanted = signature(state, building, town.Level)
		local placed = town.Placed[building.Id]
		if placed and placed.Signature == wanted then
			continue
		end
		if not state.Unlocked[building.District] then
			continue
		end
		if budget <= 0 then
			return false
		end
		local bodyPart = Body.Part(host, building.District)
		if bodyPart == nil then
			return false
		end
		-- A few degrees off straight, so that streets look settled rather than stamped
		local turn = (Kit.Hash(building.Id * 3.7) - 0.5) * 12
		local origin = Body.PlotOffset(building.District, building.Plot, 1) * CFrame.Angles(0, math.rad(turn), 0)
		local handle =
			BuildingModels.Build(building.Kind, lookOf(state, building, town.Level), town.Scale, origin, bodyPart)
		Kit.SetNight(handle, night)
		handle.Model.Parent = folder
		budget -= #handle.Items
		if placed then
			Kit.Destroy(placed.Handle)
		end
		town.Placed[building.Id] = { Handle = handle, Signature = wanted, Kind = building.Kind, LightsAt = 0 }
	end
	for id, placed in town.Placed do
		if not seen[id] then
			Kit.Destroy(placed.Handle)
			town.Placed[id] = nil
		end
	end
	placeLights(town)
	return true
end

-- Keeping up with the body ----------------------------------------------------------------------------------------

local function attach(town: Rendered, host: Model)
	local folder = Instance.new("Folder")
	folder.Name = `Town_{town.TownId}`
	folder.Parent = root
	town.Host = host
	town.Folder = folder
	town.Scale = Body.Scale(host)
	town.Dirty = true
	table.insert(
		town.Connections,
		host.AncestryChanged:Connect(function()
			if town.Host == host and not host:IsDescendantOf(workspace) then
				clear(town)
			end
		end)
	)
	table.insert(
		town.Connections,
		host:GetAttributeChangedSignal("BodyScale"):Connect(function()
			if town.Host ~= host then
				return
			end
			town.Scale = Body.Scale(host)
			for _, land in town.Lands do
				Kit.SetScale(land.Handle, town.Scale)
				if land.Flood then
					Kit.SetScale(land.Flood, town.Scale)
				end
			end
			for _, placed in town.Placed do
				Kit.SetScale(placed.Handle, town.Scale)
			end
			for _, light in town.Lights do
				light.Range = StyleConfig.Lamp.RangeUnits * town.Scale
			end
		end)
	)
	local humanoid = host:FindFirstChildOfClass("Humanoid")
	if humanoid then
		-- Death breaks the body's joints, ours among them
		table.insert(
			town.Connections,
			humanoid.Died:Connect(function()
				town.DeadHost = host
				clear(town)
			end)
		)
	end
end

-- Is everything still welded to the body that is there now?
local function intact(town: Rendered, host: Model): boolean
	for districtId, land in town.Lands do
		local weld = land.Handle.Root.Weld
		if weld == nil or weld.Parent == nil or weld.Part0 ~= Body.Part(host, districtId) then
			return false
		end
	end
	return true
end

local function distanceTo(town: Rendered): number
	local camera = workspace.CurrentCamera
	local part = if town.Host then Body.Part(town.Host, "LeftShoulder") else nil
	if camera == nil or part == nil then
		return math.huge
	end
	return (camera.CFrame.Position - part.Position).Magnitude
end

local function levelFor(town: Rendered): number
	if town.Mine then
		return 3
	end
	-- Closer than the border to gain detail, a little further than it to lose detail
	local distance = distanceTo(town)
	local function within(limit: number, level: number): boolean
		return distance < limit * (if town.Level >= level then 1 + DETAIL.Slack else 1)
	end
	if within(DETAIL.FullWithin, 3) then
		return 3
	elseif within(DETAIL.SimpleWithin, 2) then
		return 2
	end
	return 1
end

local function check(town: Rendered)
	local host = store.HostOf(town.TownId) :: Model?
	if host and (Body.Part(host, "LeftShoulder") == nil or Body.Part(host, "Head") == nil) then
		host = nil -- still loading
	end
	if town.Host and (town.Host ~= host or not intact(town, town.Host)) then
		clear(town)
	end
	if host == nil or host == town.DeadHost then
		return
	end
	if town.Host == nil then
		attach(town, host)
	end
	local level = levelFor(town)
	if level ~= town.Level then
		town.Level = level
		town.Dirty = true
	end
	local state = store.Get(town.TownId) :: TownState?
	if state then
		hideAccessories(town, state)
	end

	-- Windows light up one house at a time
	local night, now = isNight(), os.clock()
	for id, placed in town.Placed do
		if placed.Handle.Night == night then
			placed.LightsAt = 0
		elseif placed.LightsAt == 0 then
			placed.LightsAt = now + Kit.Hash(id * 1.3) * StyleConfig.Lamp.SwitchSeconds
		elseif now >= placed.LightsAt then
			Kit.SetNight(placed.Handle, night)
		end
	end
	for _, land in town.Lands do
		if land.Handle.Night ~= night then
			Kit.SetNight(land.Handle, night)
		end
	end
	for _, light in town.Lights do
		light.Enabled = night
	end
end

-- Every frame -----------------------------------------------------------------------------------------------------

local function showFlood(town: Rendered, state: TownState, dt: number)
	local goal = state.Flood * StyleConfig.FloodDepthUnits
	if state.Flood < 0.02 then
		goal = -0.03 -- under the grass
	end
	if math.abs(goal - town.Flood) > 0.0005 then
		town.Flood += (goal - town.Flood) * math.min(1, dt * 1.5)
	end
	local wet = town.Flood > -0.012 and town.Level >= 2
	for districtId, land in town.Lands do
		if wet and land.Flood == nil and town.Host then
			local bodyPart = Body.Part(town.Host, districtId)
			if bodyPart then
				local flood = Deck.BuildFlood(districtId, town.Scale, bodyPart)
				flood.Model.Parent = town.Folder
				land.Flood = flood
			end
		elseif not wet and land.Flood then
			Kit.Destroy(land.Flood)
			land.Flood = nil
		end
		if land.Flood then
			local swell = math.sin(os.clock() * 1.7) * 0.003
			Kit.Nudge(land.Flood, CFrame.new(0, (town.Flood + swell) * town.Scale, 0))
		end
	end
end

local function animate(town: Rendered, state: TownState, dt: number)
	local now = os.clock()
	for id, started in town.Pops do
		local placed = town.Placed[id]
		local t = (now - started) / POP_SECONDS
		if placed == nil or t >= 1 then
			town.Pops[id] = nil
			if placed then
				Kit.SetScale(placed.Handle, town.Scale)
			end
		else
			-- Springs past its size and settles
			local grow = 1 - math.cos(t * math.pi * 3.5) * (1 - t) ^ 2 * 0.5
			Kit.SetScale(placed.Handle, town.Scale, grow)
		end
	end
	for id, started in town.Shakes do
		local placed = town.Placed[id]
		local t = (now - started) / SHAKE_SECONDS
		if placed == nil or t >= 1 then
			town.Shakes[id] = nil
			if placed then
				Kit.Nudge(placed.Handle, CFrame.identity)
			end
		else
			local swing = math.sin(t * 34 + id) * (1 - t) * 0.12
			Kit.Nudge(placed.Handle, CFrame.Angles(swing * 0.5, 0, swing))
		end
	end
	showFlood(town, state, dt)

	if town.Level < 2 or (not town.Mine and distanceTo(town) > StyleConfig.MovingBitsWithin) then
		return
	end
	local part = if town.Host then Body.Part(town.Host, "LeftShoulder") else nil
	local speed = if part then math.min(part.AssemblyLinearVelocity.Magnitude, 120) else 0
	local turns = StyleConfig.MillTurnsPerSecond + speed * StyleConfig.MillTurnsPerSpeed
	town.MillAngle = (town.MillAngle + dt * turns * 2 * math.pi) % (2 * math.pi)
	for id, placed in town.Placed do
		local handle = placed.Handle
		if placed.Kind == "Windmill" then
			Kit.Turn(handle, "Sails", CFrame.Angles(0, 0, town.MillAngle + id))
		elseif placed.Kind == "Dock" then
			local wave = now * 1.9 + id
			Kit.Turn(
				handle,
				"Boat",
				CFrame.new(0, math.sin(wave) * 0.006, 0)
					* CFrame.Angles(math.sin(wave * 0.8) * 0.07, 0, math.cos(wave) * 0.1)
			)
		elseif placed.Kind == "Springs" then
			local bounce = 0.004 + math.min(speed, 60) * 0.00025
			for index, joint in { "BobA", "BobB", "BobC" } do
				Kit.Turn(handle, joint, CFrame.new(0, math.sin(now * (5 + index) + id) * bounce, 0))
			end
		end
	end
end

local function step(dt: number)
	budget = DETAIL.PartsPerFrame
	local mine = store.Mine() :: TownState?
	local first = if mine then towns[mine.TownId] else nil
	if first and mine and first.Dirty then
		first.Dirty = not reconcile(first, mine)
	end
	for townId, town in towns do
		local state = store.Get(townId) :: TownState?
		if state == nil or town.Host == nil then
			continue
		end
		if town.Dirty and town ~= first then
			town.Dirty = not reconcile(town, state)
		end
		animate(town, state, dt)
	end
end

-- Public ----------------------------------------------------------------------------------------------------------

export type View = { Host: Model, Folder: Folder, Scale: number, Level: number, Epoch: number, Flood: number }

-- What the people need to know to live in a town; nil while it is not drawn. `Epoch` changes when it was taken down.
function TownRenderer.GetView(townId: number): View?
	local town = towns[townId]
	if town == nil or town.Host == nil or town.Folder == nil then
		return nil
	end
	return {
		Host = town.Host,
		Folder = town.Folder,
		Scale = town.Scale,
		Level = town.Level,
		Epoch = town.Epoch,
		Flood = town.Flood,
	}
end

function TownRenderer.BuildingModel(townId: number, buildingId: number): Model?
	local town = towns[townId]
	local placed = if town then town.Placed[buildingId] else nil
	return if placed then placed.Handle.Model else nil
end

-- A finished building in the player's own colours: unparented, anchored, pivot at the middle of its ground.
function TownRenderer.PreviewModel(kind: string, scale: number): Model
	local mine = if store then store.Mine() :: TownState? else nil
	local culture = if mine then TownSim.MainCulture(mine) else nil
	return BuildingModels.Build(kind, { Culture = culture }, scale, CFrame.identity).Model
end

function TownRenderer:Init(controllers: { [string]: any })
	store = controllers.TownStore
	root = Instance.new("Folder")
	root.Name = "Towns"
	root.Parent = workspace

	store.Changed:Connect(function(townId: number, state: TownState)
		local town = towns[townId]
		if town then
			town.Dirty = true
			return
		end
		local mine = store.Mine() :: TownState?
		local fresh: Rendered = {
			TownId = townId,
			Mine = mine ~= nil and mine.TownId == state.TownId,
			Host = nil,
			DeadHost = nil,
			Connections = {},
			Folder = nil,
			Scale = 1,
			Level = 1,
			Epoch = 0,
			Dirty = true,
			Lands = {},
			Placed = {},
			Pops = {},
			Shakes = {},
			Lights = {},
			Hidden = {},
			Flood = 0,
			MillAngle = 0,
		}
		towns[townId] = fresh
	end)
	store.Removed:Connect(function(townId: number)
		local town = towns[townId]
		if town then
			clear(town)
			towns[townId] = nil
		end
	end)
	store.Event:Connect(function(townId: number, event: Types.TownEvent)
		local town, id = towns[townId], event.BuildingId
		if town == nil or id == nil or town.Level < 2 then
			return
		end
		if event.Kind == "Built" or event.Kind == "Repaired" then
			town.Pops[id] = os.clock()
		elseif event.Kind == "Damaged" or event.Kind == "Broken" then
			town.Shakes[id] = os.clock()
		end
	end)
end

function TownRenderer:Start()
	RunService.RenderStepped:Connect(step)
	while true do
		for _, town in towns do
			check(town)
		end
		task.wait(DETAIL.CheckSeconds)
	end
end

return TownRenderer
