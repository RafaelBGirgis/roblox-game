--!strict
-- Building with a thumb. Tap Build: the giant sits and the camera glides to a district. Tap a card, then anywhere
-- near a glowing plot. The building stands at once as a ghost and the server is asked; if it says no, the ghost
-- goes away again and the HUD shows why. Mouse, keys and gamepads do the same through one focus.
-- Inside the golem there are no plots but rock to dig in: CaveController takes over there, see its Hooks.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local BuildingConfig = require(Shared.Config.BuildingConfig)
local Cave = require(Shared.Cave)
local DistrictConfig = require(Shared.Config.DistrictConfig)
local RemoteConfig = require(Shared.Config.RemoteConfig)
local Remotes = require(Shared.Remotes)
local RequestConfig = require(Shared.Config.RequestConfig)
local Signal = require(Shared.Util.Signal)
local TownConfig = require(Shared.Config.TownConfig)
local TownSim = require(Shared.Sim.TownSim)
local Types = require(Shared.Types)
local UiConfig = require(Shared.Config.UiConfig)

local Ui = script.Parent.Parent:WaitForChild("Ui")
local BuildView = require(Ui.BuildView)
local Feel = require(Ui.Feel)
local Layout = require(Ui.Layout)
local Screen = require(Ui.Screen)
local Theme = require(Ui.Theme)
local ViewMath = require(Ui.ViewMath)

type DistrictId = Types.DistrictId
type TownState = Types.TownState

local BuildController = {
	Priority = 40,
	Opened = Signal.new(),
	Closed = Signal.new(),
	Relaid = Signal.new(), -- the screen while building looks different now, see Layout
}

type Pending = {
	Kind: string,
	District: DistrictId,
	Plot: number,
	Model: Model,
	Born: number,
	SentAt: number?,
}

local STEP_NAME = "TownBuild"
local RESOURCES: { Types.ResourceId } = { "Water", "Food", "Wood", "Ore" }
local WINDOW = (RemoteConfig.Build.WindowSeconds or 2) + 0.2
local MAX_CALLS = RemoteConfig.Build.MaxCalls or 6
local TOGGLE_REST = 0.5 -- keeps Sit well inside its rate limit

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local view: any = nil
local mount: Screen.Mount
local layout: Layout.Build? = nil
local cave: any = nil -- CaveController
local canvas = { W = 0, H = 0, Input = "Touch" :: Screen.Input }

local isOpen = false
local lastToggle = -math.huge
local district: DistrictId = "LeftShoulder"
local picked: string? = nil
local waitingPlot: number? = nil -- a plot tapped before any building was picked
local plot: number? = nil -- where the ghost stands: under the mouse, chosen by stick, or simply the best free one
local area: "Cards" | "Plots" | "Inspect" = "Cards" -- what the stick moves
local inspecting: number? = nil -- building id
local inspectFocus = 1
local confirmUntil = 0

local group: BuildView.Group = "Build" -- the cards shown in a cave
local followed: { Id: number, Dig: boolean }? = nil -- the request last seen
local ahead: { State: TownState, Buildings: { Types.Building } }? = nil -- see buildingsAhead

local pending: { Pending } = {}
local sent: { number } = {} -- times of the last Build calls
local ghost: { Kind: string, Model: Model }? = nil
local folder: Folder
local pads: { [number]: BasePart } = {}
local outline: Highlight
local points: { ViewMath.Point } = {} -- plots on screen, in layout pixels, refreshed every frame
local playerControls: any = nil
local spin = 0
local taps: { [InputObject]: { At: Vector2, Time: number } } = {}
local down: { [InputObject]: boolean } = {}

local function play(name: string)
	if controllers.SoundController then
		controllers.SoundController.Play(name)
	end
end

local function toast(text: string, tone: string)
	if controllers.HudController then
		controllers.HudController.Toast(text, tone)
	end
end

local function mine(): TownState?
	return controllers.TownStore and controllers.TownStore.Mine()
end

local function host(): Model?
	return controllers.TownStore and controllers.TownStore.MyHost()
end

local function usesFocus(): boolean
	return Screen.Input() ~= "Touch"
end

-- State ------------------------------------------------------------------------------------------

local function buildingAt(state: TownState, where: DistrictId, at: number): Types.Building?
	for _, building in state.Buildings do
		if building.District == where and building.Plot == at then
			return building
		end
	end
	return nil
end

local function buildingById(state: TownState, id: number): Types.Building?
	for _, building in state.Buildings do
		if building.Id == id then
			return building
		end
	end
	return nil
end

local function pendingAt(where: DistrictId, at: number): Pending?
	for _, entry in pending do
		if entry.District == where and entry.Plot == at then
			return entry
		end
	end
	return nil
end

-- The town as it will be once everything still on its way has arrived.
local function expected(state: TownState): TownState
	local copy = table.clone(state)
	copy.Resources = table.clone(state.Resources)
	copy.Buildings = table.clone(state.Buildings)
	for index, entry in pending do
		for resource, amount in BuildingConfig[entry.Kind].Cost do
			copy.Resources[resource] -= amount
		end
		table.insert(copy.Buildings, {
			Id = -index,
			Kind = entry.Kind,
			District = entry.District,
			Plot = entry.Plot,
			Health = 1,
			Progress = 0,
		})
	end
	return copy
end

-- The buildings of `expected`, worked out once for each state and each change of what is on its way.
local function buildingsAhead(): { Types.Building }
	local state = mine()
	if state == nil then
		return {}
	end
	local known = ahead
	if known == nil or known.State ~= state then
		known = { State = state, Buildings = expected(state).Buildings }
		ahead = known
	end
	return (known :: any).Buildings
end

local function isFree(state: TownState, at: number): boolean
	return buildingAt(state, district, at) == nil and pendingAt(district, at) == nil
end

local function wantedKind(state: TownState): string?
	local request = state.Request
	local config = request and RequestConfig[request.Kind]
	return if config then string.match(config.Goal, "^Build:(%w+)$") else nil
end

local function wantsDigging(state: TownState): boolean
	local request = state.Request
	local config = request and RequestConfig[request.Kind]
	return config ~= nil and config.Goal == "Dig"
end

-- Whether another building could go there. In a cave there is always more rock to dig.
local function hasRoom(state: TownState, where: DistrictId): boolean
	if Cave.Shape(where) then
		return true
	end
	for index in DistrictConfig[where].Plots do
		if buildingAt(state, where, index) == nil and pendingAt(where, index) == nil then
			return true
		end
	end
	return false
end

-- Where the people would like it, if they said so and there is room.
local function wantedDistrict(state: TownState): DistrictId?
	local request = state.Request
	local config = request and RequestConfig[request.Kind]
	local wish = config and config.District
	return if wish and state.Unlocked[wish] and hasRoom(state, wish) then wish else nil
end

local function districtOrder(): { DistrictId }
	local list: { DistrictId } = {}
	for id in DistrictConfig do
		table.insert(list, id)
	end
	table.sort(list, function(a, b)
		return DistrictConfig[a].Order < DistrictConfig[b].Order
	end)
	return list
end

-- Why a wonder can't be built yet: one of each, and only for a people who have lived that way.
local function wonderReason(state: TownState, kind: string): string?
	local config = BuildingConfig[kind]
	if config.Culture == nil then
		return nil
	elseif controllers.TownStore.Has(state, kind) then
		return `You have a {config.Name}. One is enough!`
	end
	local share = controllers.TownStore.WonderProgress(state, kind)
	if share < 1 then
		return `{math.floor(share * 100)}% there. {UiConfig.Cultures[config.Culture].How}`
	end
	return nil
end

-- Some buildings need the sky, some only work inside the golem. The words for it, or nil when it can stand there.
local function placeReason(kind: string, where: DistrictId): string?
	local config = BuildingConfig[kind]
	local inside = DistrictConfig[where].Inside == true
	if config.Place == "Inside" and not inside then
		return `The {config.Name} only works inside your chest.`
	elseif config.Place == "Outside" and inside then
		return `The {config.Name} only works outside.`
	end
	return nil
end

-- Another place where a building can stand and there is room for it, or nil.
local function placeFor(state: TownState, kind: string): DistrictId?
	for _, id in districtOrder() do
		if state.Unlocked[id] and placeReason(kind, id) == nil and hasRoom(state, id) then
			return id
		end
	end
	return nil
end

-- The first cave there is to live in.
local function caveDistrict(state: TownState): DistrictId?
	for _, id in districtOrder() do
		if Cave.Shape(id) and state.Unlocked[id] then
			return id
		end
	end
	return nil
end

-- What stands in the way of building, or nil. `dug` is what a cave will look like by then.
local function problemWith(state: TownState, kind: string, at: number, dug: string?): string?
	local future = expected(state)
	if dug then
		local caves = table.clone((state :: any).Caves or {})
		caves[district] = { Dug = dug, Found = if caves[district] then caves[district].Found else "" }
		future.Caves = caves
	end
	local ok, reason = TownSim.CanBuild(future, kind, district, at)
	return placeReason(kind, district)
		or wonderReason(future, kind)
		or (if ok then nil else reason or "That doesn't fit there.")
end

-- The free plot nearest to the middle of the view.
local function bestFreePlot(state: TownState): number?
	local best: number?, bestDistance = nil, math.huge
	local free = layout and layout.Free
	local middle = if free then Vector2.new(free.X + free.W / 2, free.Y + free.H / 2) else Vector2.zero
	for _, point in points do
		local distance = (point.Base - middle).Magnitude
		if isFree(state, point.Key) and distance < bestDistance then
			best, bestDistance = point.Key, distance
		end
	end
	if best == nil and #points == 0 then
		for index in DistrictConfig[district].Plots do
			if isFree(state, index) then
				return index
			end
		end
	end
	return best
end

-- Ghosts and pads --------------------------------------------------------------------------------

local function makeModel(kind: string, transparency: number): Model
	local body = host()
	local model: Model = controllers.TownRenderer.PreviewModel(
		kind,
		if body then Body.Scale(body) else 1,
		DistrictConfig[district].Inside == true
	)
	model.WorldPivot = CFrame.identity -- it is built around the plot's ground, not around its own middle
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Transparency = math.max(part.Transparency, transparency)
		end
	end
	model.Parent = folder
	return model
end

local function dropGhost()
	if ghost then
		ghost.Model:Destroy()
		ghost = nil
	end
	outline.Enabled = false
end

local function dropPending(entry: Pending)
	ahead = nil
	local index = table.find(pending, entry)
	if index then
		table.remove(pending, index)
	end
	entry.Model:Destroy()
end

local function clearPads()
	for _, pad in pads do
		pad:Destroy()
	end
	table.clear(pads)
end

-- Showing ----------------------------------------------------------------------------------------

local function cards(state: TownState): { BuildView.Card }
	local future = expected(state)
	local people = math.floor(state.Population)
	local wanted = wantedKind(state)
	local kinds = {}
	for kind in BuildingConfig do
		table.insert(kinds, kind)
	end
	table.sort(kinds, function(a, b)
		return BuildingConfig[a].Order < BuildingConfig[b].Order
	end)
	-- What can stand here comes first
	local fitting, others = {}, {}
	local digging = Cave.Shape(district) ~= nil
	for _, kind in kinds do
		local decor = BuildingConfig[kind].Decor == true
		if placeReason(kind, district) == nil then
			if not digging or decor == (group == "Decor") then
				table.insert(fitting, kind)
			end
		elseif not digging and not decor then
			table.insert(others, kind)
		end
	end
	kinds = fitting
	table.move(others, 1, #others, #kinds + 1, kinds)
	local list: { BuildView.Card } = {}
	local locked = 0
	for _, kind in kinds do
		local config = BuildingConfig[kind]
		local open = people >= config.UnlockPopulation
		local wonder = config.Culture ~= nil
		local owned = wonder and controllers.TownStore.Has(future, kind)
		local share = if wonder and not owned then controllers.TownStore.WonderProgress(state, kind) else 1
		if not open and not wonder then
			locked += 1
		end
		local shown = if wonder
			then owned or people >= UiConfig.WondersFromPeople
			else open or locked <= UiConfig.LockedCardsShown
		if shown then
			local costs = {}
			for _, resource in RESOURCES do
				local amount = config.Cost[resource]
				if amount then
					table.insert(costs, {
						Resource = resource :: string,
						Amount = amount,
						Short = future.Resources[resource] < amount,
					})
				end
			end
			table.insert(list, {
				Kind = kind,
				Name = config.Name,
				Description = if share < 1 and config.Culture
					then UiConfig.Cultures[config.Culture].How
					else config.Description,
				Costs = costs,
				Locked = if open then nil else `Needs {config.UnlockPopulation} people`,
				Wanted = kind == wanted,
				Wonder = wonder,
				Owned = owned,
				Progress = if share < 1 then share else nil,
				Place = config.Place,
				Elsewhere = if placeReason(kind, district) and config.Place
					then UiConfig.InsidePlaces[config.Place]
					else nil,
			})
		end
	end
	return list
end

local function showDistrict(state: TownState)
	local config = DistrictConfig[district]
	if not state.Unlocked[district] then
		local people = math.floor(state.Population)
		view.SetDistrict(
			config.Name,
			if config.Inside
				then `An empty cave. {people} of {config.UnlockPopulation} people to move in.`
				else `Not yet: {people} of {config.UnlockPopulation} people.`,
			"No"
		)
		return
	end
	if cave.Tool() then
		local text, tone, share = cave.Text(state)
		view.SetDistrict(config.Name, text, tone, share)
		return
	end
	local kind = picked
	if kind then
		local at = bestFreePlot(state)
		if at == nil then
			view.SetDistrict(config.Name, "No room left here. Try another place.", "No")
			return
		end
		local reason = problemWith(state, kind, at)
		if reason == nil then
			local how = Screen.Input()
			local text = if how == "Gamepad"
				then "Choose a plot, then press A."
				elseif how == "Keys" then "Click a glowing plot."
				else "Tap a glowing plot."
			view.SetDistrict(config.Name, text, "Do")
		else
			view.SetDistrict(config.Name, reason, "No")
		end
	elseif waitingPlot then
		view.SetDistrict(config.Name, "Good spot! Now pick a building.", "Do")
	else
		view.SetDistrict(config.Name, config.Hint, "Hint")
	end
end

local function showInspect(state: TownState)
	local id = inspecting
	local building = id and buildingById(state, id)
	if building == nil then
		inspecting = nil
		view.SetInspect(nil)
		if area == "Inspect" then
			area = "Plots"
		end
		return
	end
	local config = BuildingConfig[building.Kind]
	local cost = TownSim.RepairCost(state, building.Id)
	local text = config.Description
	if building.Progress < 1 then
		text = "Your people are still building this."
	elseif building.Health < TownConfig.BrokenBelow then
		text = "Broken! It does nothing until you repair it."
	elseif building.Health < 0.99 then
		text = "A bit cracked. " .. config.Description
	end
	local back = math.floor((config.Cost.Wood or 0) / 2)
	view.SetInspect({
		Title = config.Name,
		Text = text,
		Health = if config.Decor and config.Fragile == 0 then nil else building.Health,
		Repair = if cost then `Repair\n{cost} wood` else nil,
		CanRepair = cost ~= nil and state.Resources.Wood >= cost,
		Remove = if os.clock() < confirmUntil then "Really?\nTap again" else `Remove\n+{back} wood`,
		Focus = if area == "Inspect" and usesFocus() then inspectFocus else nil,
	})
end

local function refresh()
	local state = mine()
	if not isOpen or state == nil or layout == nil then
		return
	end
	cave.Refresh()
	view.SetGroup(group)
	view.SetTray(cave.Tool() == nil or cave.Tool() == "Place")
	view.SetCards(cards(state))
	view.SetPicked(picked, false)
	showInspect(state)
	showDistrict(state)
end

local function fillPreview(kind: string, viewport: ViewportFrame)
	local model: Model = controllers.TownRenderer.PreviewModel(kind, 1)
	model.Parent = viewport
	local box, size = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	viewport:SetAttribute("Distance", size.Magnitude / 2 / math.sin(math.rad(15)) * 0.92)
	viewport:SetAttribute("Center", box.Position)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

local function aim(viewport: ViewportFrame, angle: number)
	local camera = viewport.CurrentCamera
	if camera == nil then
		return
	end
	local center = viewport:GetAttribute("Center") :: Vector3
	local distance = viewport:GetAttribute("Distance") :: number
	local direction = Vector3.new(math.sin(angle), 0.55, -math.cos(angle)).Unit
	camera.CFrame = CFrame.lookAt(center + direction * distance, center)
end

-- Puts a building's model in a viewport, standing still. The town book uses it.
function BuildController.Preview(kind: string, viewport: ViewportFrame)
	fillPreview(kind, viewport)
	aim(viewport, 0.6)
end

-- Doing ------------------------------------------------------------------------------------------

local function refuse(reason: string)
	toast(reason, "Bad")
	play("No")
end

-- further down
local setDistrict: (id: DistrictId, tool: Layout.Tool?) -> ()
local relayout: () -> ()

local function place(at: number)
	local state, kind = mine(), picked
	if state == nil or kind == nil then
		return
	end
	local reason = problemWith(state, kind, at, if cave.Tool() then cave.Dug() else nil)
	if reason then
		refuse(reason)
		return
	end
	table.insert(pending, {
		Kind = kind,
		District = district,
		Plot = at,
		Model = makeModel(kind, 0.25),
		Born = os.clock(),
	})
	ahead = nil
	play("Place")
	Feel.Buzz("Place")
	plot = if usesFocus() and area == "Plots" and cave.Tool() == nil then at else nil
	if BuildingConfig[kind].Culture then
		picked, plot = nil, nil -- there is only one
	elseif cave.Tool() then
		cave.Refresh()
		local _, another = cave.Ghost()
		if not another then
			picked = nil -- no room for a second one: the hands are free again
		end
	end
	refresh()
end

local function inspect(building: Types.Building)
	inspecting = building.Id
	confirmUntil = 0
	inspectFocus = 1
	if usesFocus() then
		area = "Inspect"
	end
	play("Pick")
	refresh()
end

local function closeInspect()
	inspecting = nil
	if area == "Inspect" then
		area = "Plots"
	end
	refresh()
end

-- A tap, click or A press on a plot.
local function usePlot(at: number)
	local state = mine()
	if state == nil then
		return
	end
	local building = buildingAt(state, district, at)
	if building then
		inspect(building)
	elseif pendingAt(district, at) then
		return
	elseif not state.Unlocked[district] then
		refuse(`We need {DistrictConfig[district].UnlockPopulation} people to settle there.`)
	else
		inspecting = nil
		if picked then
			place(at)
		else
			waitingPlot = at
			plot = at
			play("Pick")
			view.NudgeCards()
			if usesFocus() then
				area = "Cards"
				view.FocusCard(view.Order()[1])
			end
			refresh()
		end
	end
end

local focusedCard: string? = nil

local function pick(kind: string)
	local state = mine()
	if state == nil then
		return
	end
	local config = BuildingConfig[kind]
	local reason = wonderReason(expected(state), kind)
	if reason == nil and math.floor(state.Population) < config.UnlockPopulation then
		reason = `We need {config.UnlockPopulation} people to build that.`
	end
	if reason then
		refuse(reason)
		return
	end
	if placeReason(kind, district) then
		-- It cannot stand here: go where it can, with the building in hand
		local where = placeFor(state, kind)
		if where == nil then
			local chest = DistrictConfig.Chest
			refuse(
				if config.Place == "Inside" and not state.Unlocked.Chest
					then `That goes inside your chest. It opens at {chest.UnlockPopulation} people.`
					else `{placeReason(kind, district)} There is no room left.`
			)
			return
		end
		toast(`{placeReason(kind, district)} Here is a good spot!`, "Info")
		picked, waitingPlot = nil, nil
		setDistrict(where, "Place")
	end
	if cave.Tool() then
		cave.SetTool("Place")
		if picked then
			cave.Unpoint()
		end
	end
	local at = waitingPlot
	waitingPlot = nil
	if picked == kind and at == nil then
		-- A second tap puts the building back.
		if not usesFocus() then
			picked = nil
			dropGhost()
			view.SetPicked(nil, false)
		end
	else
		picked = kind
		view.SetPicked(kind, true)
	end
	play("Pick")
	Feel.Buzz("Tap")
	if at and isFree(state, at) then
		place(at)
	else
		plot = nil
	end
	if usesFocus() then
		area = "Plots"
		view.FocusCard(nil)
	end
	refresh()
end

-- Lays the screen out again for the district and the tool in use.
function relayout()
	if canvas.W > 0 then
		local new = Layout.Build(canvas.W, canvas.H, cave.Tool())
		layout = new
		view.Apply(new, canvas.Input)
		cave.Apply(new, canvas.Input)
		if isOpen then
			local free = new.Free
			controllers.CameraController.SetFree(
				mount.ToScreen(Vector2.new(free.X + free.W / 2, free.Y + free.H / 2)) + GuiService:GetGuiInset(),
				Vector2.new(free.W, free.H) * mount.Scale
			)
		end
		BuildController.Relaid:Fire()
	end
end

function setDistrict(id: DistrictId, tool: Layout.Tool?)
	district = id
	plot, waitingPlot, inspecting = nil, nil, nil
	local state = mine()
	if Cave.Shape(id) and state and state.Unlocked[id] then
		if picked and placeReason(picked, id) then
			picked = nil -- it has no card here
		end
		if area == "Cards" and tool ~= "Place" then
			area = "Plots"
			view.FocusCard(nil)
		end
		cave.Enter(id, tool)
	else
		cave.Leave()
	end
	relayout()
	table.clear(points)
	clearPads()
	dropGhost()
	if area == "Inspect" then
		area = "Plots"
	end
	controllers.CameraController.FocusDistrict(id)
	refresh()
end

local function stepDistrict(direction: number)
	local order = districtOrder()
	local index = (table.find(order, district) or 1) + direction
	play("Pick")
	setDistrict(order[(index - 1) % #order + 1])
end

local function repair()
	local state, id = mine(), inspecting
	if state == nil or id == nil then
		return
	end
	local cost = TownSim.RepairCost(state, id)
	if cost == nil then
		return
	elseif state.Resources.Wood < cost then
		refuse(`We need {math.ceil(cost - state.Resources.Wood)} more wood.`)
		return
	end
	Remotes.FireServer("Repair", id)
	Feel.Buzz("Place")
	play("Repaired")
end

local function remove()
	local id = inspecting
	if id == nil then
		return
	end
	if os.clock() >= confirmUntil then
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

-- Every frame ------------------------------------------------------------------------------------

local function send()
	local time = os.clock()
	while sent[1] and time - sent[1] > WINDOW do
		table.remove(sent, 1)
	end
	for _, entry in table.clone(pending) do
		local at = entry.SentAt
		if at == nil and cave.Busy() then
			return -- its room has to be dug first
		elseif at == nil then
			-- A very fast thumb waits its turn instead of being dropped by the server's rate limit.
			if #sent < MAX_CALLS then
				entry.SentAt = time
				table.insert(sent, time)
				Remotes.FireServer("Build", entry.Kind, entry.District, entry.Plot)
			end
		elseif time - at > UiConfig.PendingSeconds then
			dropPending(entry)
			refuse("That didn't go through. Try again.")
			refresh()
		end
	end
end

local function project(camera: Camera, position: Vector3): Vector2?
	local point = camera:WorldToScreenPoint(position)
	return if point.Z > 0 then mount.ToLayout(Vector2.new(point.X, point.Y)) else nil
end

-- The glow of the free plots, and a ring around those that need something.
local function stepPlots(state: TownState, body: Model, camera: Camera)
	local config = DistrictConfig[district]
	local scale = Body.Scale(body)
	local unlocked = state.Unlocked[district]
	local time = os.clock()
	local free = layout and layout.Free
	table.clear(points)
	local markers: { BuildView.Marker } = {}

	for index in config.Plots do
		local ground = Body.PlotCFrame(body, district, index)
		if ground == nil then
			continue
		end
		local building = buildingAt(state, district, index)
		local empty = building == nil and pendingAt(district, index) == nil
		local base = project(camera, ground.Position)
		local top = project(camera, (ground * CFrame.new(0, UiConfig.BuildingHeight * scale, 0)).Position)
		if base and top then
			table.insert(points, { Key = index, Base = base, Top = if building then top else base })
			local focus = usesFocus() and area == "Plots" and index == plot
			local inFree = free == nil
				or (base.X > free.X and base.X < free.X + free.W and base.Y > free.Y and base.Y < free.Y + free.H)
			local look: "Empty" | "Broken" | "None" = "None"
			local position = base
			if building and building.Progress >= 1 and building.Health < TownConfig.BrokenBelow then
				look, position = "Broken", top
			elseif empty and unlocked and not (picked and index == plot) then
				look = "Empty"
			end
			if inFree then
				table.insert(markers, { Position = position, Look = look, Focus = focus })
			end
		end

		-- The glow on the ground
		local pad = pads[index]
		if empty and unlocked then
			if pad == nil then
				pad = Instance.new("Part")
				pad.Name = "Glow"
				pad.Anchored = true
				pad.CanCollide = false
				pad.CanQuery = false
				pad.CanTouch = false
				pad.CastShadow = false
				pad.Material = Enum.Material.Neon
				pad.Parent = folder
				pads[index] = pad
			end
			local width = config.PlotSize * 0.86 * scale
			pad.Size = Vector3.new(width, 0.03 * scale, width)
			pad.CFrame = ground * CFrame.new(0, 0.02 * scale, 0)
			pad.Color = if index == waitingPlot or index == plot then Theme.Honey else Color3.fromRGB(170, 230, 120)
			pad.Transparency = 0.5 + 0.18 * math.sin(time * 4 + index)
		elseif pad then
			pad:Destroy()
			pads[index] = nil
		end
	end
	view.SetMarkers(markers)
	if plot == nil and picked and unlocked and placeReason(picked, district) == nil then
		plot = bestFreePlot(state)
	end
end

-- The thing in hand, those on their way, and the pictures on the cards.
local function stepThings(state: TownState, body: Model, dt: number)
	local scale, time = Body.Scale(body), os.clock()
	local kind, at = picked, plot
	local ok = false
	if cave.Tool() then
		at, ok = cave.Ghost()
	elseif at and not isFree(state, at) then
		at = nil
	end
	if kind and at and state.Unlocked[district] and placeReason(kind, district) == nil then
		local current = ghost
		if current == nil or current.Kind ~= kind then
			dropGhost()
			current = { Kind = kind, Model = makeModel(kind, 0.4) }
			ghost = current
		end
		local model = (current :: { Kind: string, Model: Model }).Model
		local ground = Body.PlotCFrame(body, district, at)
		if ground then
			model:PivotTo(ground * CFrame.new(0, (0.03 + 0.02 * math.sin(time * 4)) * scale, 0))
		end
		if cave.Tool() == nil then
			ok = problemWith(state, kind, at) == nil
		end
		outline.Adornee = model
		outline.FillColor = if ok then Theme.Leaf else Theme.Berry
		outline.Enabled = true
	elseif ghost then
		dropGhost()
	end

	for _, entry in pending do
		local ground = Body.PlotCFrame(body, entry.District, entry.Plot)
		if ground then
			local grow = math.min(1, (time - entry.Born) / 0.22)
			entry.Model:ScaleTo(0.4 + 0.6 * grow + 0.18 * math.sin(grow * math.pi))
			entry.Model:PivotTo(ground)
		end
	end

	spin += dt
	for _, name in view.Order() do
		local viewport = view.Viewport(name)
		if viewport then
			aim(viewport, if name == picked then 0.6 + spin * 1.2 else 0.6)
		end
	end
end

local function step(dt: number)
	local state, body, camera = mine(), host(), workspace.CurrentCamera
	send()
	if state and body and camera then
		if cave.Tool() then
			cave.Step(state)
			view.SetMarkers(cave.Markers(state))
		else
			stepPlots(state, body, camera)
		end
		stepThings(state, body, dt)
	end
end

-- Opening and closing ----------------------------------------------------------------------------

-- Roblox's own walking controls: off while sitting, so that a stray thumb doesn't stand the giant up.
local function setWalking(enabled: boolean)
	pcall(function()
		if playerControls == nil then
			local module = (player :: any).PlayerScripts:FindFirstChild("PlayerModule")
			playerControls = module and (require(module) :: any):GetControls()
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

local function close(standUp: boolean)
	if not isOpen then
		return
	end
	isOpen = false
	RunService:UnbindFromRenderStep(STEP_NAME)
	table.clear(taps)
	table.clear(down)
	mount.Root.Visible = false
	cave.Leave()
	setWalking(true)
	controllers.CameraController.FocusDistrict(nil)
	controllers.CameraController.SetFree(nil)
	for _, entry in table.clone(pending) do
		dropPending(entry)
	end
	dropGhost()
	clearPads()
	picked, plot, waitingPlot, inspecting, focusedCard = nil, nil, nil, nil, nil
	view.FocusCard(nil)
	view.SetPicked(nil, false)
	view.SetInspect(nil)
	if standUp then
		Remotes.FireServer("Sit", false)
		play("Stand")
	end
	BuildController.Closed:Fire()
end

-- Remembers what the people ask for, and puts it in the player's hand when it follows on what was just dug.
local function follow(state: TownState)
	local request, before = state.Request, followed
	if request == nil or (before and before.Id == request.Id) then
		return
	end
	followed = { Id = request.Id, Dig = wantsDigging(state) }
	local kind = wantedKind(state)
	if isOpen and before and before.Dig and kind and cave.Tool() and placeReason(kind, district) == nil then
		group = if BuildingConfig[kind].Decor then "Decor" else "Build"
		picked = kind
		cave.SetTool("Place")
		cave.Unpoint()
		view.SetPicked(kind, true)
		play("Pick")
	end
end

local function open(where: DistrictId?)
	if controllers.TownStore.IsFighting() then
		return
	end
	local state, body = mine(), host()
	if state == nil or body == nil or layout == nil then
		toast("Your people are still unpacking. One moment!", "Info")
		return
	end
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.Health <= 0 then
		return
	end
	isOpen = true
	Remotes.FireServer("Sit", true)
	play("Sit")
	GuiService.SelectedObject = nil
	setWalking(false)
	mount.Root.Visible = true
	area = "Cards"
	district = where or wantedDistrict(state) or district
	if not state.Unlocked[district] then
		district = "LeftShoulder"
	end
	-- What the people ask for is already in hand: one tap on a plot and it stands.
	picked = wantedKind(state)
	if picked and placeReason(picked, district) then
		if where then
			picked = nil -- the player chose the place, so the building has to wait
		else
			district = placeFor(state, picked) or district
		end
	end
	if picked then
		group = if BuildingConfig[picked].Decor then "Decor" else "Build"
	end
	followed = nil
	follow(state)
	setDistrict(district, if wantsDigging(state) then "Dig" elseif picked then "Place" else nil)
	BuildController.Opened:Fire()
	if picked then
		view.SetPicked(picked, true)
	end
	if usesFocus() then
		focusedCard = picked or view.Order()[1]
		if picked or cave.Tool() then
			area = "Plots"
		elseif Screen.Input() == "Gamepad" then
			view.FocusCard(focusedCard)
		end
	end
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 2, function(dt: number)
		local ok, problem = pcall(step, dt)
		if not ok then
			warn("[BuildController] " .. tostring(problem))
			close(true)
		end
	end)
end

function BuildController.IsOpen(): boolean
	return isOpen
end

function BuildController.Toggle()
	local time = os.clock()
	if time - lastToggle < TOGGLE_REST then
		return
	end
	lastToggle = time
	if isOpen then
		close(true)
	else
		open()
	end
end

-- Straight into the rooms in the golem's chest, from play or from another part of the body.
function BuildController.GoInside()
	local state = mine()
	local where = if state then caveDistrict(state) else nil
	if not isOpen then
		lastToggle = os.clock()
		open(where)
	elseif state and where and district ~= where then
		play("Pick")
		setDistrict(where, if wantsDigging(state) then "Dig" elseif picked then "Place" else nil)
	end
end

-- How the screen is laid out while building, for what the HUD still shows then.
function BuildController.Layout(): Layout.Build?
	return layout
end

-- Input ------------------------------------------------------------------------------------------

local stickRest = 0

local function screenPoint(input: InputObject): Vector2
	return mount.ToLayout(Vector2.new(input.Position.X, input.Position.Y))
end

local function moveFocus(direction: Vector2)
	local state = mine()
	local current = layout
	if state == nil or current == nil then
		return
	end
	if area == "Inspect" then
		inspectFocus = math.clamp(inspectFocus + (if direction.X + direction.Y > 0 then 1 else -1), 1, 3)
		showInspect(state)
	elseif area == "Cards" then
		local along = if current.Side then direction.Y else direction.X
		local leave = if current.Side then direction.X < 0 else direction.Y < 0
		if leave then
			area = "Plots"
			view.FocusCard(nil)
			plot = plot or (if cave.Tool() then nil else bestFreePlot(state) or 1)
		elseif along ~= 0 then
			local order = view.Order()
			local index = (focusedCard and table.find(order, focusedCard) or 1) + along
			focusedCard = order[math.clamp(index, 1, #order)]
			view.FocusCard(focusedCard)
		end
	else
		local following = if plot then ViewMath.Step(points, plot, direction) else bestFreePlot(state)
		local toCards = if current.Side then direction.X > 0 else direction.Y > 0
		if following then
			plot = following
		elseif toCards then
			area = "Cards"
			focusedCard = focusedCard or picked or view.Order()[1]
			view.FocusCard(focusedCard)
		end
	end
end

local function accept()
	if area == "Inspect" then
		if inspectFocus == 1 then
			repair()
		elseif inspectFocus == 2 then
			remove()
		else
			closeInspect()
		end
	elseif area == "Cards" then
		if focusedCard then
			pick(focusedCard)
		end
	elseif cave.Tool() then
		cave.Accept()
	elseif plot then
		usePlot(plot)
	end
end

local function toCards()
	area = "Cards"
	focusedCard = picked or focusedCard
	if focusedCard == nil or table.find(view.Order(), focusedCard) == nil then
		focusedCard = view.Order()[1]
	end
	view.FocusCard(focusedCard)
end

local function back()
	if inspecting then
		closeInspect()
	elseif area == "Plots" and Screen.Input() == "Gamepad" and (cave.Tool() == nil or cave.Tool() == "Place") then
		toCards()
	else
		BuildController.Toggle()
	end
end

local DIRECTIONS: { [Enum.KeyCode]: Vector2 } = {
	[Enum.KeyCode.DPadUp] = Vector2.new(0, -1),
	[Enum.KeyCode.DPadDown] = Vector2.new(0, 1),
	[Enum.KeyCode.DPadLeft] = Vector2.new(-1, 0),
	[Enum.KeyCode.DPadRight] = Vector2.new(1, 0),
	[Enum.KeyCode.Up] = Vector2.new(0, -1),
	[Enum.KeyCode.Down] = Vector2.new(0, 1),
	[Enum.KeyCode.Left] = Vector2.new(-1, 0),
	[Enum.KeyCode.Right] = Vector2.new(1, 0),
	[Enum.KeyCode.W] = Vector2.new(0, -1),
	[Enum.KeyCode.S] = Vector2.new(0, 1),
	[Enum.KeyCode.A] = Vector2.new(-1, 0),
	[Enum.KeyCode.D] = Vector2.new(1, 0),
}

local ACTIONS: { [Enum.KeyCode]: () -> () } = {
	[Enum.KeyCode.ButtonA] = accept,
	[Enum.KeyCode.Return] = accept,
	[Enum.KeyCode.Space] = accept,
	[Enum.KeyCode.ButtonB] = back,
	[Enum.KeyCode.Backspace] = back,
	[Enum.KeyCode.ButtonL1] = function()
		stepDistrict(-1)
	end,
	[Enum.KeyCode.ButtonR1] = function()
		stepDistrict(1)
	end,
	[Enum.KeyCode.Q] = function()
		stepDistrict(-1)
	end,
	[Enum.KeyCode.E] = function()
		stepDistrict(1)
	end,
	[Enum.KeyCode.R] = repair,
	[Enum.KeyCode.X] = remove,
}

local NUMBERS = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
	Enum.KeyCode.Six,
	Enum.KeyCode.Seven,
	Enum.KeyCode.Eight,
	Enum.KeyCode.Nine,
}

local function onBegan(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.B or (input.KeyCode == Enum.KeyCode.ButtonY and not isOpen) then
		BuildController.Toggle()
		return
	end
	if not isOpen then
		return
	end
	local kind = input.UserInputType
	if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then
		if cave.Tool() then
			cave.Began(input)
			return
		end
		local another = next(down) ~= nil and down[input] == nil
		down[input] = true
		if another then
			table.clear(taps) -- a pinch
		else
			taps[input] = { At = screenPoint(input), Time = os.clock() }
		end
		return
	end
	local direction = DIRECTIONS[input.KeyCode]
	if cave.Tool() and cave.Key(input.KeyCode) then
		return
	elseif direction and cave.Tool() and area == "Plots" then
		cave.Direction(input.KeyCode, direction)
	elseif direction then
		moveFocus(direction)
	elseif ACTIONS[input.KeyCode] then
		ACTIONS[input.KeyCode]()
	else
		local number = table.find(NUMBERS, input.KeyCode)
		local card = number and view.Order()[number]
		if card then
			pick(card)
		end
	end
end

local function onChanged(input: InputObject, processed: boolean)
	if not isOpen then
		return
	end
	if cave.Tool() then
		if input.KeyCode ~= Enum.KeyCode.Thumbstick1 then
			cave.Changed(input, processed)
			return
		end
		cave.Stick(if area == "Plots" then Vector2.new(input.Position.X, -input.Position.Y) else Vector2.zero)
		if area == "Plots" then
			return
		end
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		if not processed and picked and Screen.Input() == "Keys" then
			local at = ViewMath.Nearest(points, screenPoint(input), UiConfig.PlotReach)
			if at then
				area = "Plots"
				view.FocusCard(nil)
				plot = at
			end
		end
	elseif input.KeyCode == Enum.KeyCode.Thumbstick1 then
		local push = Vector2.new(input.Position.X, -input.Position.Y)
		if push.Magnitude < 0.35 then
			stickRest = 0
		elseif push.Magnitude > 0.6 and os.clock() > stickRest then
			stickRest = os.clock() + 0.25
			if math.abs(push.X) > math.abs(push.Y) then
				moveFocus(Vector2.new(math.sign(push.X), 0))
			else
				moveFocus(Vector2.new(0, math.sign(push.Y)))
			end
		end
	end
end

local function onEnded(input: InputObject)
	local kind = input.UserInputType
	if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1 then
		if isOpen then
			cave.KeyEnded(input.KeyCode)
		end
		return
	end
	if isOpen and cave.Tool() then
		cave.Ended(input)
	end
	down[input] = nil
	local tap = taps[input]
	taps[input] = nil
	if not isOpen or tap == nil or input.UserInputState == Enum.UserInputState.Cancel then
		return
	end
	local point = screenPoint(input)
	if (point - tap.At).Magnitude > UiConfig.TapSlop or os.clock() - tap.Time > UiConfig.TapSeconds then
		return
	end
	local at = ViewMath.Nearest(points, tap.At, UiConfig.PlotReach)
	if at then
		usePlot(at)
	elseif inspecting then
		closeInspect()
	end
end

function BuildController:Init(loaded: { [string]: any })
	controllers = loaded
	folder = Instance.new("Folder")
	folder.Name = "TownBuilding"
	folder.Parent = workspace
	outline = Instance.new("Highlight")
	outline.Name = "Ghost"
	outline.FillTransparency = 0.65
	outline.OutlineColor = Theme.OnColor
	outline.Enabled = false
	outline.Parent = folder

	cave = controllers.CaveController
	mount = Screen.Mount("TownBuild", 6, function(width, height, input, current)
		canvas.W, canvas.H, canvas.Input = width, height, input
		mount = current
		relayout()
		refresh()
	end)
	mount.Root.Visible = false
	view = BuildView.new(mount.Root, {
		Done = BuildController.Toggle,
		Step = stepDistrict,
		Pick = pick,
		Repair = repair,
		Remove = remove,
		CloseInspect = closeInspect,
		Preview = fillPreview,
		SwipeDistance = UiConfig.SwipeDistance,
		Group = function(name: BuildView.Group)
			group = name
			play("Pick")
			refresh()
		end,
	})
	cave.Attach(mount, {
		Buildings = buildingsAhead,
		Picked = function()
			return picked
		end,
		Problem = function(kind: string, at: number, dug: string): string?
			local state = mine()
			return if state then problemWith(state, kind, at, dug) else "One moment!"
		end,
		Place = place,
		Inspect = function(building: Types.Building)
			if building.Id > 0 then
				inspecting = building.Id
				cave.SetTool("Place")
				inspect(building)
			end
		end,
		Inspecting = function()
			return inspecting ~= nil
		end,
		CloseInspect = closeInspect,
		ToolChanged = function()
			area = "Plots"
			view.FocusCard(nil)
			relayout()
			refresh()
		end,
		ToCards = toCards,
		NudgeCards = function()
			view.NudgeCards()
			if usesFocus() then
				toCards()
			end
		end,
		Refresh = refresh,
		Counted = function()
			local state = mine()
			if state then
				showDistrict(state)
			end
		end,
		Refuse = refuse,
	})
end

function BuildController:Start()
	controllers.TownStore.Changed:Connect(function(townId: number, state: TownState)
		if townId ~= player.UserId then
			return
		end
		for _, entry in table.clone(pending) do
			if buildingAt(state, entry.District, entry.Plot) then
				dropPending(entry)
			end
		end
		follow(state)
		refresh()
	end)
	Remotes.OnClientEvent("Notify", function(_: string, tone: string)
		-- The server said no to the oldest one still waiting. The HUD shows the reason.
		if tone == "Bad" then
			play("No")
			local stroke = cave.OldestSent()
			for _, entry in pending do
				if stroke and (entry.SentAt == nil or stroke < entry.SentAt) then
					break
				elseif entry.SentAt then
					stroke = nil
					dropPending(entry)
					refresh()
					break
				end
			end
			if stroke then
				cave.Refused()
				refresh()
			end
		end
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
	-- Ahead of Roblox's camera, which zooms with I and would keep the key to itself
	ContextActionService:BindActionAtPriority("GoInside", function(_: string, state: Enum.UserInputState)
		if state == Enum.UserInputState.Begin then
			BuildController.GoInside()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.I)
	UserInputService.InputChanged:Connect(onChanged)
	UserInputService.InputEnded:Connect(onEnded)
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

return BuildController
