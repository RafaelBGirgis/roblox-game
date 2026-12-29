--!strict
-- The player's side of a deed: the card, a light where the step is, what the golem carries, and what changes at the
-- place on this screen only (client/Deeds/<Region>). The server tells how the deed goes; nothing is sent back.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeedConfig = require(Shared.Config.DeedConfig)
local Land = require(Shared.World.Land)
local Remotes = require(Shared.Remotes)
local WorldConfig = require(Shared.Config.WorldConfig)

local Client = script.Parent.Parent
local Ui = Client:WaitForChild("Ui")
local DeedView = require(Ui.DeedView)
local Screen = require(Ui.Screen)
local Theme = require(Ui.Theme)
local RuneMarks = require(Client:WaitForChild("RuneMarks"))

local DeedController = { Priority = 56 }

type Shows = (folder: Folder, step: number, share: number, done: boolean) -> ()

local SHOW_EVERY = 0.2
local END_SECONDS = 4 -- the card stays this long after the end
local BEAM_HEIGHT = 260
local HAND_LIFT = 0.9 -- above the hand's middle, in studs at scale 1

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local view: any = nil
local shows: { [string]: Shows } = {}
local carries: { [string]: () -> Model } = {}

local current: string? = nil -- id of the deed going on, or just ended
local step, share, state = 0, 0, "Going"
local deadline = 0 -- os.clock() at which the step is late
local endedAt: number? = nil
local beam: BasePart? = nil
local ring: BasePart? = nil
local carried: Model? = nil
local carriedName: string? = nil
local carriedScale = 0
local sinceShow = 0

local function loadRegions()
	local folder = Client:FindFirstChild("Deeds")
	if folder == nil then
		return
	end
	for _, module in folder:GetChildren() do
		if module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			if ok and type(result) == "table" then
				local region = result :: any
				for id, fn in region.Shows or {} do
					shows[id] = fn
				end
				for name, fn in region.Carries or {} do
					carries[name] = fn
				end
			else
				warn(`[DeedController] Deeds/{module.Name}: {result}`)
			end
		end
	end
end

local function deedFolder(id: string): Folder?
	local island = workspace:FindFirstChild("Island")
	local deeds = if island then island:FindFirstChild("Deeds") else nil
	local folder = if deeds then deeds:FindFirstChild(id) else nil
	return if folder and folder:IsA("Folder") then folder else nil
end

local function show(done: boolean)
	local id = current
	local fn = if id then shows[id] else nil
	local folder = if id then deedFolder(id) else nil
	if fn and folder then
		local ok, problem = pcall(fn, folder, if done or state ~= "Going" then 0 else step, share, done)
		if not ok then
			warn(`[DeedController] showing {id}: {problem}`)
		end
	end
end

local function light(name: string, shape: Enum.PartType): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = Theme.Honey
	part.Parent = workspace
	return part
end

local function dropMarker()
	if beam then
		beam:Destroy()
		beam = nil
	end
	if ring then
		ring:Destroy()
		ring = nil
	end
end

-- A column of light and a flat ring where the step is.
local function placeMarker(x: number, z: number, radius: number)
	local ground = math.max(Land.HeightAt(x, z), WorldConfig.WaterLevel)
	local column = beam or light("DeedBeam", Enum.PartType.Cylinder)
	beam = column
	column.Transparency = 0.6
	column.Size = Vector3.new(BEAM_HEIGHT, 5, 5)
	column.CFrame = CFrame.new(x, ground + BEAM_HEIGHT / 2, z) * CFrame.Angles(0, 0, math.pi / 2)
	local floor = ring or light("DeedRing", Enum.PartType.Cylinder)
	ring = floor
	floor.Transparency = 0.8
	floor.Size = Vector3.new(0.6, radius * 2, radius * 2)
	floor.CFrame = CFrame.new(x, ground + 0.5, z) * CFrame.Angles(0, 0, math.pi / 2)
end

local function dropCarried()
	if carried then
		carried:Destroy()
	end
	carried, carriedName = nil, nil
end

-- The thing in the golem's right hand, as big as the golem needs it.
local function carry(name: string?)
	local store: any = controllers.TownStore
	local character: Model? = if store then store.Golem() else player.Character
	local hand = if character then character:FindFirstChild("RightHand") else nil
	local scaleNow = if character then character:GetAttribute("BodyScale") else nil
	local scale: number = if type(scaleNow) == "number" then scaleNow else 1
	if name == nil or carries[name] == nil or not (hand and hand:IsA("BasePart")) then
		dropCarried()
		return
	elseif carried and carried.Parent and carriedName == name and carriedScale == scale then
		return
	end
	dropCarried()
	local ok, model = pcall(carries[name])
	if not ok or typeof(model) ~= "Instance" or not model:IsA("Model") then
		warn(`[DeedController] carrying {name}: {model}`)
		return
	end
	local made = model :: Model
	for _, part in made:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.Massless = true
			part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		end
	end
	local primary = made.PrimaryPart or made:FindFirstChildWhichIsA("BasePart", true)
	if primary == nil then
		made:Destroy()
		return
	end
	made.PrimaryPart = primary
	made:ScaleTo(scale)
	made:PivotTo(hand.CFrame * CFrame.new(0, HAND_LIFT * scale, 0))
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = primary
	weld.Parent = primary
	made.Name = "DeedCarried"
	made.Parent = workspace
	carried, carriedName, carriedScale = made, name, scale
end

local function isHidden(): boolean
	local store: any, build: any, city: any =
		controllers.TownStore, controllers.BuildController, controllers.CityController
	return (store ~= nil and store.IsFighting()) or (build ~= nil and build.IsOpen()) or (city ~= nil and city.IsOpen())
end

local function finish()
	show(state == "Done")
	current, endedAt = nil, nil
	dropMarker()
	dropCarried()
	if view then
		view.Set(nil)
	end
end

local function refresh()
	local id = current
	local deed = if id then DeedConfig.Deeds[id] else nil
	if id == nil or deed == nil or view == nil then
		return
	end
	local now = os.clock()
	if endedAt and now - endedAt > END_SECONDS then
		current, endedAt = nil, nil
		view.Set(nil)
		return
	end
	local hidden = isHidden()
	local at = deed.Steps[step]
	if state == "Going" and at then
		if hidden or at.Kind == "Rain" then
			dropMarker()
		else
			placeMarker(at.X, at.Z, at.Radius)
		end
		carry(at.Carry)
	end
	if hidden then
		view.Set(nil)
		return
	end
	view.Set({
		Name = deed.Name,
		Text = if state == "Done"
			then deed.Done
			elseif state == "Dropped" then "Not this time."
			elseif at and at.Kind == "Sit" then `{at.Text} (press Build)`
			elseif at then at.Text
			else "",
		Share = if state == "Done" then 1 else share,
		Seconds = deadline - now,
		Tone = state :: any,
	})
end

local function onDeed(id: unknown, newStep: unknown, newShare: unknown, newState: unknown, seconds: unknown)
	if type(id) ~= "string" or DeedConfig.Deeds[id] == nil or type(newStep) ~= "number" then
		return
	end
	-- Only the map cares which deeds still rest
	if newState == "Resting" then
		return
	elseif newState == "Passed" then
		if current == id then
			state = "Dropped"
			finish()
		end
		return
	end
	if current and current ~= id then
		finish()
	end
	current = id
	step = newStep
	share = if type(newShare) == "number" then math.clamp(newShare, 0, 1) else 0
	state = if newState == "Done" or newState == "Dropped" then newState else "Going"
	deadline = os.clock() + (if type(seconds) == "number" then seconds else 0)
	if state == "Going" then
		endedAt = nil
		show(false)
	else
		-- Once more for the end; the card stays a moment
		show(state == "Done")
		endedAt = os.clock()
		dropMarker()
		dropCarried()
	end
	refresh()
end

function DeedController.Current(): string?
	return if endedAt then nil else current
end

function DeedController:Init(loaded: { [string]: any })
	controllers = loaded
end

function DeedController:Start()
	loadRegions()
	RuneMarks.Start()
	local mount = Screen.Mount("Deed", 6, function(width: number, height: number, input: Screen.Input)
		if view then
			view.Apply(width, height, input == "Touch")
		end
	end)
	view = DeedView.new(mount.Root)
	Remotes.OnClientEvent("Deed", onDeed)
	RunService.Heartbeat:Connect(function(dt: number)
		sinceShow += dt
		if sinceShow < SHOW_EVERY then
			return
		end
		sinceShow = 0
		if current == nil then
			return
		end
		if endedAt == nil then
			show(false)
		end
		refresh()
	end)
end

return DeedController
