--!strict
-- Puts the kingdoms on their golems: passes every state and every patch from TownStore on to City/CityRenderer (land and
-- buildings) and City/CityPeople, also after a golem got a new body, and chooses how much is drawn.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityConfig = require(Shared.Config.CityConfig)
local GridConfig = require(Shared.Config.GridConfig)
local InsideConfig = require(Shared.Config.InsideConfig)
local KingdomTypes = require(Shared.KingdomTypes)

local Client = script.Parent.Parent
local City = Client:WaitForChild("City")
local Quality = require(Client:WaitForChild("Town").Quality)
local Settings = require(Client:WaitForChild("Ui").Settings)

type KingdomState = KingdomTypes.KingdomState
type GridId = GridConfig.GridId

-- A part of the picture that is missing leaves a gap, not a broken game.
local function load(name: string): any
	local module = City:FindFirstChild(name)
	if module == nil then
		warn(`[StageController] City/{name} is missing`)
		return nil
	end
	return (require :: any)(module)
end

local StageController = {
	Priority = 20,
	Renderer = load("CityRenderer"),
	People = load("CityPeople"),
}

local LOOK_SECONDS = 0.5

local store: any = nil
local hosts: { [number]: Model } = {} -- the body each kingdom was drawn on
local picker: Quality.Picker
local chosen: Settings.Quality = "Auto"
local level: Quality.Name = "Medium" -- drawn now
local focused: GridId? = nil

local function show(townId: number, state: KingdomState)
	local host: Model? = store.HostOf(townId)
	if host == nil then
		return
	end
	hosts[townId] = host
	if StageController.Renderer then
		StageController.Renderer.SetState(host, state)
	end
	if StageController.People then
		StageController.People.SetState(host, state)
	end
end

local function forget(townId: number)
	hosts[townId] = nil
	if StageController.Renderer then
		StageController.Renderer.Remove(townId)
	end
	if StageController.People then
		StageController.People.Remove(townId)
	end
end

local function onChanged(townId: number, state: KingdomState, patch: { [string]: any }?)
	local host = hosts[townId]
	if patch == nil or host == nil or store.HostOf(townId) ~= host then
		show(townId, state)
		return
	end
	StageController.Patch(patch, townId)
	if StageController.People then
		StageController.People.SetState(host, state)
	end
end

-- Rock crumbles where the people have dug a cell ("Painted" with Id "Dig": Grid, Cells), in every kingdom that is drawn, and
-- where somebody else filled one. What this player fills is rock again under the finger (CityController), not when the
-- server has heard of it. The chips need the cave and where its cells are, not the land of the state, so it does not
-- matter whether the patch with the open cells came before the event or comes after it.
local function onEvent(townId: number, event: KingdomTypes.KingdomEvent)
	if StageController.People then
		StageController.People.Event(townId, event)
	end
	local renderer, grid, cells = StageController.Renderer, event.Grid, event.Cells
	if event.Kind ~= "Painted" or renderer == nil or grid == nil or cells == nil or #cells == 0 then
		return
	end
	local fill = event.Id == "Fill"
	if event.Id ~= "Dig" and not (fill and townId ~= (Players.LocalPlayer :: Player).UserId) then
		return
	end
	-- Only on the body the kingdom is drawn on now: none yet, or one that is gone, shows nothing
	local host = hosts[townId]
	if host and store.HostOf(townId) == host then
		renderer.Crumble(host, grid, cells, fill)
	end
end

-- Draws a change; without `townId` one of the player's own that the server has not confirmed yet.
function StageController.Patch(patch: { [string]: any }, townId: number?)
	local host = hosts[townId or (Players.LocalPlayer :: Player).UserId]
	if host and StageController.Renderer then
		StageController.Renderer.Patch(host, patch)
	end
end

-- What the ground costs: in the meadow it is three quarters of all triangles, its blades of grass half of all shadows.
-- In the mine DeepLight keeps shadows off and puts this back afterwards.
local function light()
	local indoors = focused ~= nil and GridConfig.Grids[focused].Kind == "Cave" -- nothing outside can be seen
	Lighting.GlobalShadows = level ~= "Low" and not indoors
	-- Off in the place file, so that it stays off if Roblox should not let a client switch it
	pcall(function()
		(workspace.Terrain :: any).Decoration = level == "High"
	end)
end

-- Where the player builds, nil when nowhere: that part of the golem is drawn in full.
function StageController.SetFocus(id: GridId?)
	focused = id
	light()
	if StageController.Renderer then
		StageController.Renderer.SetFocus(id)
	end
	if StageController.People then
		StageController.People.SetFocus(id)
	end
end

local function useQuality(name: Quality.Name)
	level = name
	light()
	if StageController.Renderer then
		StageController.Renderer.SetQuality(name)
	end
	if StageController.People then
		StageController.People.SetQuality(name)
	end
end

function StageController.SetQuality(wanted: Settings.Quality)
	chosen = wanted
	useQuality(if wanted == "Auto" then Quality.Name(picker) else wanted)
end

-- A building's model in a viewport, seen from its front corner. Cards and the town book use it.
function StageController.Preview(kind: string, viewport: ViewportFrame)
	local config = CityConfig[kind]
	local module = City:FindFirstChild("Models")
	if config == nil or module == nil then
		return
	end
	local models = (require :: any)(module)
	local ok, model = pcall(models.Build, kind, 1, "Full", 1, 1, if config.Place == "Cave" then "Cave" else "Deck")
	if not ok then
		warn(`[StageController] No picture of {kind}: {model}`)
		return
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
		end
	end
	model.Parent = viewport
	local box, size = model:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = 30
	local distance = size.Magnitude / 2 / math.sin(math.rad(15)) * 0.92
	camera.CFrame = CFrame.lookAt(box.Position + Vector3.new(0.56, 0.55, -0.83).Unit * distance, box.Position)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

function StageController:Init(controllers: { [string]: any })
	store = controllers.TownStore
	-- High is only for who picks it: a computer at a steady 60 may have nothing to spare for it, and we can't measure that
	picker = Quality.new("Medium", "Medium")
	local folder = Instance.new("Folder")
	folder.Name = "Kingdoms"
	folder.Parent = workspace
	if StageController.Renderer then
		StageController.Renderer.Start(folder)
	end
	if StageController.People then
		StageController.People.Start(StageController.Renderer, folder)
	end
	Settings.SetMeasured(Quality.Name(picker))
	useQuality(Settings.Level())
	store.Changed:Connect(onChanged)
	store.Removed:Connect(forget)
	store.Event:Connect(onEvent)
end

-- Draws every kingdom whose body is gone, or is another one now, on the body it has. The hero's game calls this when the
-- player's own kingdom moves to the stage inside the golem and back (HERO.md); otherwise it runs twice a second.
function StageController.Rehost()
	for townId, state in store.All() do
		local host = hosts[townId]
		if
			host == nil
			or not host:IsDescendantOf(workspace)
			or (InsideConfig.Enabled and store.HostOf(townId) ~= host)
		then
			show(townId, state)
		end
	end
end

function StageController:Start()
	local broken = false
	RunService.RenderStepped:Connect(function(dt: number)
		if chosen == "Auto" and Quality.Step(picker, dt) then
			Settings.SetMeasured(Quality.Name(picker))
			useQuality(Quality.Name(picker))
		end
		if StageController.People and not broken then
			local ok, problem = pcall(StageController.People.Step, dt)
			if not ok then
				broken = true
				warn("[StageController] " .. tostring(problem))
			end
		end
	end)
	-- Bodies come and go without a word from the server
	while true do
		task.wait(LOOK_SECONDS)
		StageController.Rehost()
	end
end

return StageController
