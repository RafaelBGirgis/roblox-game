--!strict
-- How the game feels: every moment gets its sound, a shake or push of the camera, a buzz, dust, sparks, confetti, all of it
-- at once and from one place. What belongs to which moment is in Config/JuiceConfig, the sounds are in Config/SoundConfig.
--
-- Others call, always through `controllers.JuiceController` (it may be missing in tests):
--   Play("Unlock")                          a moment without a place, or one that fills the screen
--   Play("Mass", { At = cframe, Size = 6 }) at a place: its ground, looking up, and how wide the thing is in studs
--   AtCell("Place", grid, cell)             at a cell of the player's own golem
-- What the server tells with TownStore.Event is played here already; nobody else has to.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local BodyConfig = require(Shared.Config.BodyConfig)
local CityConfig = require(Shared.Config.CityConfig)
local GridConfig = require(Shared.Config.GridConfig)
local JuiceConfig = require(Shared.Config.JuiceConfig)
local KingdomTypes = require(Shared.KingdomTypes)
local WorldConfig = require(Shared.Config.WorldConfig)

local Client = script.Parent.Parent
local Juice = Client:WaitForChild("Juice")
local Feel = require(Client:WaitForChild("Ui").Feel)
local FootSense = require(Juice.FootSense)
local Heft = require(Juice.Heft)
local Puffs = require(Juice.Puffs)
local Scraps = require(Juice.Scraps)
local Settings = require(Client.Ui.Settings)

local JuiceController = { Priority = 75 }

local HOST_TAG = "TownHost"
local FEET = { "LeftFoot", "RightFoot" }
local TOLD_SECONDS = 3
local STEPS, LANDING = JuiceConfig.Steps, JuiceConfig.Landing

export type Place = { At: CFrame, Size: number }
type Walker = { Feet: { [string]: FootSense.Foot }, Fall: number, InAir: boolean, Scale: number, At: Vector3? }

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local lastShown: { [string]: number } = {}
local walkers: { [Model]: Walker } = {}
local share = 1 -- of what flies
local stands: { [number]: number } = {} -- the level of each own building, 0 while it is being built
local told: { [number]: number } = {} -- buildings whose moment was played, and when; the event comes after it

local function mix(range: { number }, at: number): number
	return range[1] + (range[2] - range[1]) * math.clamp(at, 0, 1)
end

local function eyeDistance(at: Vector3): number
	local camera = workspace.CurrentCamera
	return if camera then (camera.CFrame.Position - at).Magnitude else 0
end

-- Playing ------------------------------------------------------------------------------------------------------------

function JuiceController.Play(name: string, place: Place?, loudness: number?)
	local moment = JuiceConfig.Moments[name]
	if moment == nil then
		warn(`[JuiceController] There is no moment {name}`)
		return
	end
	local loud = loudness or 1
	if place then
		local far = eyeDistance(place.At.Position) / math.max(1, place.Size * JuiceConfig.HearSizes)
		loud *= math.clamp(1.15 - far, JuiceConfig.HearLeast, 1)
	end
	local sounds: any = controllers.SoundController
	if moment.Sound and sounds then
		sounds.Play(moment.Sound, loud)
	end
	local now = os.clock()
	if moment.Rest and now - (lastShown[name] or -math.huge) < moment.Rest then
		return
	end
	lastShown[name] = now
	if moment.Buzz then
		Feel.Buzz(moment.Buzz)
	end
	local camera = controllers.CameraController
	if camera and moment.Shake then
		camera.Shake(moment.Shake)
	end
	if camera and moment.Kick then
		camera.Kick(moment.Kick)
	end
	if place then
		Puffs.Burst(place.At, place.Size, (moment.Dust or 0) * share, (moment.Sparks or 0) * share, nil, moment.Color)
	end
	local map: any, hud: any = controllers.MapController, controllers.HudController
	if (map and map.IsOpen()) or (hud and hud.IsSheetOpen()) then
		return -- paper flying over a page is only in the way
	end
	if moment.Confetti then
		Scraps.Throw(math.ceil(moment.Confetti * share), false)
	end
	if moment.Coins then
		Scraps.Throw(math.ceil(moment.Coins * share), true)
	end
end

local function renderer(): any
	local stage: any = controllers.StageController
	return if stage then stage.Renderer else nil
end

local function cellPlace(grid: any, cell: number): Place?
	local draw, host = renderer(), controllers.TownStore.MyHost()
	if draw == nil or host == nil or not draw.IsSeen(host, grid) then
		return nil
	end
	local at = draw.CellCFrame(host, grid, cell)
	return if at then { At = at, Size = GridConfig.Cell * Body.Scale(host) * 2 } else nil
end

function JuiceController.AtCell(name: string, grid: any, cell: number)
	JuiceController.Play(name, cellPlace(grid, cell))
end

-- What the server tells ------------------------------------------------------------------------------------------------

local function buildingOf(id: number?): KingdomTypes.Building?
	local state = controllers.TownStore.Mine()
	for _, building in if state and id then state.Buildings else {} do
		if building.Id == id then
			return building
		end
	end
	return nil
end

local function isBig(building: KingdomTypes.Building?): boolean
	local config = if building then CityConfig[building.Kind] else nil
	return config ~= nil and (config.Culture ~= nil or config.Group == "Kingdom")
end

-- Something happened to a building: at the building if it can be seen, else from afar.
local function atBuilding(name: string, id: number)
	local building = buildingOf(id)
	if name == "Built" and isBig(building) then
		name = "BuiltBig"
	end
	local draw = renderer()
	local model: Model? = if draw then draw.BuildingModel(player.UserId, id) else nil
	if model and building then
		local fit = CityConfig[building.Kind].Fit
		local host = controllers.TownStore.MyHost()
		local size = math.max(fit.W, fit.D) * GridConfig.Cell * (if host then Body.Scale(host) else 1)
		JuiceController.Play(name, { At = model:GetPivot(), Size = size })
		if JuiceConfig.Moments[name].Pop then
			draw.Pop(player.UserId, id)
		end
	else
		JuiceController.Play(name, nil, JuiceConfig.OutOfSight)
	end
end

-- A finished or raised building is drawn as soon as its state comes, and the event that tells of it comes up to a step of
-- the town later: it would stand there, and only then spring into place. So these two are read from the state.
local function onChanged(townId: number, state: KingdomTypes.KingdomState, patch: { [string]: any }?)
	if townId ~= player.UserId then
		return
	end
	if patch == nil then
		table.clear(stands)
	end
	for _, building in if patch then patch.Buildings or {} else state.Buildings do
		local level = if building.Progress >= 1 then building.Level else 0
		local before = stands[building.Id]
		stands[building.Id] = level
		if patch and before and level > before then
			told[building.Id] = os.clock()
			atBuilding(if before == 0 then "Built" else "Rose", building.Id)
		end
	end
end

local function onEvent(townId: number, event: KingdomTypes.KingdomEvent)
	if townId ~= player.UserId then
		return
	end
	if event.Kind == "Quake" then
		-- The landing itself was felt at once (stepBody); this is what it does to the town
		if controllers.SoundController then
			controllers.SoundController.Play("Quake", 0.35 + 0.65 * math.clamp(event.Amount or 0.5, 0, 1))
		end
		Feel.Buzz("Quake")
		return
	elseif event.Kind == "Painted" then
		local cells = event.Cells
		if event.Id == "Dig" and event.Grid and cells and cells[1] then
			local place = cellPlace(event.Grid, cells[1])
			JuiceController.Play("DigOut", place, if place then 0.75 else JuiceConfig.OutOfSight * 0.5)
		end
		return
	end
	local name = JuiceConfig.Events[event.Kind]
	if name == nil then
		return
	end
	if event.BuildingId then
		local at = told[event.BuildingId]
		if (name == "Built" or name == "Rose") and at and os.clock() - at < TOLD_SECONDS then
			return
		end
		atBuilding(name, event.BuildingId)
	elseif event.Grid and event.Amount and (event.Kind == "Secret" or event.Kind == "Found") then
		JuiceController.AtCell(name, event.Grid, event.Amount)
	else
		JuiceController.Play(name)
	end
end

-- The weight of giants -------------------------------------------------------------------------------------------------

local function groundOf(humanoid: Humanoid, root: BasePart): (string, Color3?)
	local name = humanoid.FloorMaterial.Name
	if
		humanoid:GetState() == Enum.HumanoidStateType.Swimming
		or (name == "Air" and root.Position.Y - root.Size.Y < WorldConfig.WaterLevel)
	then
		name = "Water"
	end
	local color = JuiceConfig.GroundDust[name]
	return if name == "Water" then "StepWater" elseif JuiceConfig.Soft[name] then "StepSoft" else "StepStone", color
end

local groundRay = RaycastParams.new()
groundRay.IgnoreWater = true
groundRay.RespectCanCollide = true

-- Whether a body is off the ground. Measured, because a Humanoid feels the ground from as far away as its hips are high:
-- for a big golem that is higher than it can jump, and it never says that it is in the air.
local function isInAir(host: Model, humanoid: Humanoid, root: BasePart, scale: number, wasInAir: boolean): boolean
	if humanoid:GetState() == Enum.HumanoidStateType.Swimming then
		return false
	end
	local stand = humanoid.HipHeight + root.Size.Y / 2
	local gap = LANDING.Gap[if wasInAir then 1 else 2] * scale
	groundRay.FilterDescendantsInstances = { host }
	groundRay.CollisionGroup = root.CollisionGroup -- giants do not stand on each other
	return workspace:Raycast(root.Position, Vector3.yAxis * -(stand + gap), groundRay) == nil
end

local function stepBody(host: Model, mine: boolean, dt: number)
	local root, humanoid = host:FindFirstChild("HumanoidRootPart"), host:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or root == nil or not root:IsA("BasePart") then
		return
	end
	local scale = Body.Scale(host)
	local walker: Walker = walkers[host] or { Feet = {}, Fall = 0, InAir = false, Scale = scale, At = nil :: Vector3? }
	walkers[host] = walker
	local position, last = root.Position, walker.At
	walker.At = position
	if last and (position - last).Magnitude > 60 * scale * dt + 20 then
		walker.InAir, walker.Fall = false, 0 -- put somewhere else: that is no step and no landing
		return
	end
	if mine and scale > walker.Scale * 1.01 then
		JuiceController.Play("Grown", {
			At = CFrame.new(position - Vector3.yAxis * scale * 3),
			Size = scale * 4,
		})
	end
	if scale ~= walker.Scale then
		walker.Scale, walker.InAir = scale, false -- growing lifts it off the ground for a moment
	end
	if host:GetAttribute("Sitting") == true or root.Anchored then
		walker.InAir, walker.Fall = false, 0
		return
	end

	local size = (scale - STEPS.SmallScale) / (STEPS.BigScale - STEPS.SmallScale)
	local hears = STEPS.Hears * scale / 4
	local loud = if mine then 1 else math.clamp(1 - eyeDistance(position) / hears, 0, 1) * STEPS.OthersShare
	local sounds, camera = controllers.SoundController, controllers.CameraController
	local velocity = root.AssemblyLinearVelocity

	-- Landing
	local air = isInAir(host, humanoid, root, scale, walker.InAir)
	if air then
		walker.InAir = true
		walker.Fall = math.max(walker.Fall, -velocity.Y)
	elseif walker.InAir then
		walker.InAir = false
		-- Bigger bodies jump higher, and their own jump should feel the same (BodyService says it so too)
		local ease = math.sqrt((scale / 4) ^ BodyConfig.SpeedPower)
		local hard = (walker.Fall / ease - LANDING.Soft) / (LANDING.Hard - LANDING.Soft)
		walker.Fall = 0
		if hard > 0 then
			Heft.Land(host, scale, math.min(1, hard))
			local _, color = groundOf(humanoid, root)
			if sounds then
				sounds.Play("Landed", loud * (0.35 + 0.65 * math.min(1, hard)), mix(STEPS.Pitch, size))
			end
			local ground = position - Vector3.yAxis * (humanoid.HipHeight + root.Size.Y / 2)
			Puffs.Burst(CFrame.new(ground), scale * 2.6, mix(LANDING.Dust, hard) * share, 0, color)
			if mine then
				Feel.Buzz("Quake")
				camera.Shake(mix(LANDING.Shake, hard))
				camera.Thud(mix(LANDING.Thud, hard))
				if hard > 0.5 then
					camera.Kick(LANDING.Kick * hard)
				end
			end
			for _, foot in walker.Feet do
				foot.Since = 0
			end
			return
		end
	end

	-- Steps
	local flat = Vector3.new(velocity.X, 0, velocity.Z).Magnitude / scale
	for _, name in FEET do
		local part = host:FindFirstChild(name)
		if part == nil or not part:IsA("BasePart") then
			continue
		end
		local foot = walker.Feet[name] or FootSense.new()
		walker.Feet[name] = foot
		local height = root.CFrame:PointToObjectSpace(part.Position).Y / scale
		local down = FootSense.Step(foot, height, dt, STEPS.LeastRest)
		if down and not air and flat > STEPS.SlowSpeed then
			Heft.Footfall(host, scale, math.clamp(flat / STEPS.RunSpeed, 0.5, 1))
		end
		if down and not air and flat > STEPS.SlowSpeed and loud > 0.03 then
			local sound, color = groundOf(humanoid, root)
			local pace = math.clamp(flat / STEPS.RunSpeed, 0.35, 1)
			if sounds then
				sounds.Play(sound, loud * mix(STEPS.Loud, size) * pace, mix(STEPS.Pitch, size))
			end
			local sole = CFrame.new(part.Position - Vector3.yAxis * part.Size.Y / 2)
			Puffs.Burst(sole, scale * 0.9, STEPS.Dust * pace * share, 0, color)
			if sounds and size > STEPS.CrumbsFrom then
				sounds.Play("StepCrumbs", loud * size * pace, mix(STEPS.Pitch, size))
			end
			-- The ground gives under others as well, the less the further away they are
			local felt = if mine then 1 else loud
			camera.Shake(mix(STEPS.Shake, size) * pace * felt)
			camera.Thud(mix(STEPS.Thud, size) * pace * felt)
		end
	end
end

local function step(dt: number)
	Scraps.Step(dt)
	local hero = controllers.InsideController
	if hero and hero.IsInside() then
		return -- the golem sits outside and nobody hears it
	end
	local mine: Model? = controllers.TownStore.Golem()
	if mine then
		stepBody(mine, true, dt)
	end
	local others = 0
	for _, host in CollectionService:GetTagged(HOST_TAG) do
		if host ~= mine and host:IsA("Model") and others < STEPS.OthersMost then
			local at = host:FindFirstChild("HumanoidRootPart")
			if at and at:IsA("BasePart") and eyeDistance(at.Position) < STEPS.Hears * Body.Scale(host) / 4 then
				others += 1
				stepBody(host, false, dt)
			end
		end
	end
	for host in walkers do
		if host.Parent == nil then
			walkers[host] = nil
		end
	end
end

function JuiceController:Init(loaded: { [string]: any })
	controllers = loaded
	share = Settings.Particles()
	Settings.Changed:Connect(function(name: string)
		if name == "Level" then
			share = Settings.Particles()
		end
	end)
end

function JuiceController:Start()
	controllers.TownStore.Event:Connect(onEvent)
	controllers.TownStore.Changed:Connect(onChanged)
	RunService:BindToRenderStep("TownJuice", Enum.RenderPriority.Camera.Value + 4, step)
end

return JuiceController
