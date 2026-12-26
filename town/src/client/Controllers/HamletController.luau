--!strict
-- The hamlets: the tiny village of each region, as far as this player has made it grow by deeds there
-- (KingdomState.Helped, Shared/HamletRules). Built by `client/Hamlets/<Region>` into a local folder when the golem is
-- near, built anew with a little party when its stage grows, taken away when far, in a fight or in the Deep.
-- Moves what is named "Spin" and "Bob", lights what is named "Light" at night, and lets the people say a line to a
-- golem that comes near. A region whose module or Build fails has no hamlet; the rest goes on.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HamletConfig = require(Shared.Config.HamletConfig)
local HamletRules = require(Shared.HamletRules)
local Meshes = require(Shared.Meshes)
local MeshConfig = require(Shared.Config.MeshConfig)
local RegionConfig = require(Shared.Config.RegionConfig)

local HamletKit = require(script.Parent.Parent:WaitForChild("HamletKit"))

local HamletController = { Priority = 92 }

type Module = {
	Build: (stage: number, folder: Folder, base: CFrame, dice: HamletKit.Dice) -> (),
	Lines: { [number]: { string } },
}
-- Something that moves: its parts, where they stood when built, and the frame they move about
type Mover = { Parts: { BasePart }, Offsets: { CFrame }, Pivot: CFrame, Phase: number }
type Lit = { Part: BasePart, Material: Enum.Material, Lamp: PointLight? }
type Shown = {
	Region: string,
	Stage: number,
	Folder: Folder,
	Base: CFrame,
	Spins: { Mover },
	Bobs: { Mover },
	Folk: { Mover }, -- hop only while there is a party
	Lights: { Lit },
	Night: boolean?,
	PartyUntil: number,
	Bubble: BillboardGui?,
	BubbleUntil: number,
}

local SCAN_SECONDS = 0.5
local MOVE_WITHIN = 420 -- studs: nearer than this its things move each frame
local TALK_EVERY = 12 -- seconds between two lines, of all hamlets together
local TALK_SECONDS = 5.5
local PARTY_SECONDS = 4
local SPIN_SPEED = 1.6 -- radians a second
local BOB_SPEED = 2.4
local BOB_HEIGHT = 0.3
local HOP_HEIGHT = 0.9
local STAGE_WORDS = { "The first homes stand", "It is a village now", "It is a proud little town now" }

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local folder: Folder = Instance.new("Folder")
local modulesFolder: Instance? = nil
local modules: { [string]: Module | boolean } = {} -- false: broken or missing, not asked again
local shown: { [string]: Shown } = {}
local sinceScan = math.huge
local clock = 0
local lastTalk = -math.huge
local lineAt: { [string]: number } = {}
local warned = false

local function golemPosition(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function isNight(): boolean
	return workspace:GetAttribute("IsNight") == true
end

local function moduleOf(region: string): Module?
	local known = modules[region]
	if known ~= nil then
		return if type(known) == "table" then known else nil
	end
	modules[region] = false
	local source = if modulesFolder then modulesFolder:FindFirstChild(region) else nil
	if source and source:IsA("ModuleScript") then
		local ok, result = pcall(require, source)
		if ok and type(result) == "table" and type((result :: any).Build) == "function" then
			modules[region] = result :: any
			return result :: any
		end
		warn(`[Hamlet] {region}: {if ok then "no Build" else result}`)
	end
	return nil
end

local function mover(item: Instance): Mover?
	local parts: { BasePart } = {}
	local pivot: CFrame
	if item:IsA("BasePart") then
		parts[1] = item
		pivot = item.CFrame
	elseif item:IsA("Model") then
		for _, part in item:GetDescendants() do
			if part:IsA("BasePart") then
				table.insert(parts, part)
			end
		end
		local main: BasePart? = item.PrimaryPart or parts[1]
		if not main then
			return nil
		end
		pivot = main.CFrame
	else
		return nil
	end
	local offsets: { CFrame } = {}
	for index, part in parts do
		offsets[index] = pivot:ToObjectSpace(part.CFrame)
	end
	return { Parts = parts, Offsets = offsets, Pivot = pivot, Phase = (pivot.X * 0.37 + pivot.Z * 0.61) % (math.pi * 2) }
end

local function insideMover(item: Instance, root: Instance): boolean
	local over = item.Parent
	while over and over ~= root do
		if over.Name == "Spin" or over.Name == "Bob" or over.Name == "Folk" then
			return true
		end
		over = over.Parent
	end
	return false
end

local function remove(region: string)
	local hamlet = shown[region]
	if hamlet then
		shown[region] = nil
		hamlet.Folder:Destroy()
	end
end

local function removeAll()
	for region in shown do
		remove(region)
	end
end

local function light(hamlet: Shown, night: boolean)
	if hamlet.Night == night then
		return
	end
	hamlet.Night = night
	for _, lit in hamlet.Lights do
		lit.Part.Material = if night then Enum.Material.Neon else lit.Material
		if lit.Lamp then
			lit.Lamp.Enabled = night
		end
	end
end

local function build(region: string, stage: number): Shown?
	local module = moduleOf(region)
	local base = HamletKit.Base(region)
	if module == nil or base == nil then
		return nil
	end
	local made = Instance.new("Folder")
	made.Name = region
	local ok, problem = pcall(module.Build, stage, made, base, HamletKit.DiceFor(region, stage))
	if not ok then
		made:Destroy()
		modules[region] = false
		warn(`[Hamlet] {region}, stage {stage}: {problem}`)
		return nil
	end
	local hamlet: Shown = {
		Region = region,
		Stage = stage,
		Folder = made,
		Base = base,
		Spins = {},
		Bobs = {},
		Folk = {},
		Lights = {},
		Night = nil,
		PartyUntil = 0,
		Bubble = nil,
		BubbleUntil = 0,
	}
	local count = 0
	for _, item in made:GetDescendants() do
		if item:IsA("BasePart") then
			count += 1
			-- Whatever the region's builder forgot: a hamlet is only to look at
			item.Anchored = true
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
			if item.Name == "Light" then
				table.insert(hamlet.Lights, {
					Part = item,
					Material = item.Material,
					Lamp = item:FindFirstChildOfClass("PointLight"),
				})
			end
		end
		local name = item.Name
		if (name == "Spin" or name == "Bob" or name == "Folk") and not insideMover(item, made) then
			local moving = mover(item)
			if moving then
				table.insert(
					if name == "Spin" then hamlet.Spins elseif name == "Bob" then hamlet.Bobs else hamlet.Folk,
					moving
				)
			end
		end
	end
	if count > HamletConfig.MostParts then
		warn(`[Hamlet] {region}, stage {stage}: {count} parts, more than {HamletConfig.MostParts}`)
	end
	light(hamlet, isNight())
	made.Parent = folder
	return hamlet
end

-- Bits of colour thrown up over the hamlet, and its people hop
local function party(hamlet: Shown)
	hamlet.PartyUntil = clock + PARTY_SECONDS
	local at = Instance.new("Attachment")
	at.Name = "Party"
	at.WorldCFrame = hamlet.Base * CFrame.new(0, 6, 0)
	local burst = Instance.new("ParticleEmitter")
	burst.Enabled = false
	burst.Rate = 0
	burst.Lifetime = NumberRange.new(1.6, 2.8)
	burst.Speed = NumberRange.new(22, 40)
	burst.SpreadAngle = Vector2.new(50, 50)
	burst.EmissionDirection = Enum.NormalId.Top
	burst.Acceleration = Vector3.new(0, -26, 0)
	burst.Drag = 1.2
	burst.Rotation = NumberRange.new(0, 360)
	burst.RotSpeed = NumberRange.new(-240, 240)
	burst.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.1),
		NumberSequenceKeypoint.new(0.8, 0.9),
		NumberSequenceKeypoint.new(1, 0),
	})
	burst.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 92)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 128, 150)),
		ColorSequenceKeypoint.new(0.7, Color3.fromRGB(120, 210, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 235, 140)),
	})
	burst.LightEmission = 0.4
	burst.Parent = at
	-- An Attachment needs a part: one unseen block that goes with the folder
	local holder = HamletKit.Box(hamlet.Folder, hamlet.Base, Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1), {
		Name = "PartyHolder",
		Transparency = 1,
	})
	at.Parent = holder
	burst:Emit(46)
	task.delay(0.5, function()
		if burst.Parent then
			burst:Emit(30)
		end
	end)
	local sound: any = controllers.SoundController
	local play: ((name: string) -> ())? = if sound then sound.Play else nil
	if play then
		pcall(play, if hamlet.Stage >= HamletRules.TopStage then "BigCheer" else "Cheer")
	end
end

local function notice(region: string, stage: number)
	local hamlet = (HamletConfig.Hamlets :: { [string]: HamletConfig.Hamlet })[region]
	local land = (RegionConfig.Regions :: { [string]: any })[region]
	local hud: any = controllers.HudController
	local toast: ((text: string, tone: string) -> ())? = if hud then hud.Toast else nil
	if hamlet == nil or toast == nil then
		return
	end
	local more = math.floor(stage * HamletConfig.GatherPerStage * 100 + 0.5)
	local where = if land and land.Name then land.Name else "this land"
	local words = STAGE_WORDS[stage] or "It grew"
	pcall(toast, `{hamlet.Name} has grown! {words}. Gathering in {where} brings {more}% more.`, "Good")
end

local function say(hamlet: Shown)
	local module = moduleOf(hamlet.Region)
	local lines = if module and type(module.Lines) == "table" then module.Lines[hamlet.Stage] else nil
	if type(lines) ~= "table" or #lines == 0 then
		return
	end
	local index = (lineAt[hamlet.Region] or (math.floor(os.clock()) % #lines)) % #lines + 1
	lineAt[hamlet.Region] = index
	local text = lines[index]
	if type(text) ~= "string" or text == "" then
		return
	end
	if hamlet.Bubble then
		hamlet.Bubble:Destroy()
	end
	-- Over one of its people, when it has any
	local over = hamlet.Base * CFrame.new(0, 5, 0)
	if #hamlet.Folk + #hamlet.Bobs > 0 then
		local pick = (index - 1) % (#hamlet.Folk + #hamlet.Bobs) + 1
		local who = hamlet.Folk[pick] or hamlet.Bobs[pick - #hamlet.Folk]
		over = CFrame.new(who.Pivot.Position + Vector3.new(0, 3.5, 0))
	end
	local holder = HamletKit.Box(hamlet.Folder, over, Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1), {
		Name = "BubbleHolder",
		Transparency = 1,
	})
	local gui = Instance.new("BillboardGui")
	gui.Name = "Bubble"
	gui.Size = UDim2.fromOffset(math.clamp(#text * 9 + 40, 150, 380), 46)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 520
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Color3.fromRGB(255, 252, 240)
	label.BackgroundTransparency = 0.05
	label.BorderSizePixel = 0
	label.Text = text
	label.TextColor3 = Color3.fromRGB(64, 46, 34)
	label.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Heavy)
	label.TextScaled = true
	label.TextWrapped = true
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.4, 0)
	corner.Parent = label
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft, pad.PaddingRight = UDim.new(0, 12), UDim.new(0, 12)
	pad.PaddingTop, pad.PaddingBottom = UDim.new(0, 7), UDim.new(0, 7)
	pad.Parent = label
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 22
	limit.MinTextSize = 11
	limit.Parent = label
	label.Parent = gui
	gui.Parent = holder
	hamlet.Bubble = gui
	hamlet.BubbleUntil = clock + TALK_SECONDS
	lastTalk = clock
end

local function scan(golem: Vector3, helped: { [string]: number }?)
	for region, place in HamletConfig.Hamlets :: { [string]: HamletConfig.Hamlet } do
		local distance = math.sqrt((place.X - golem.X) ^ 2 + (place.Z - golem.Z) ^ 2)
		local hamlet = shown[region]
		local stage = HamletRules.StageOf(helped, region)
		if hamlet == nil then
			if distance <= HamletConfig.ShowWithin and modules[region] ~= false then
				local made = build(region, stage)
				if made then
					shown[region] = made
				end
			end
		elseif distance > HamletConfig.HideBeyond then
			remove(region)
		elseif hamlet.Stage ~= stage then
			local grew = stage > hamlet.Stage
			remove(region)
			local made = build(region, stage)
			if made then
				shown[region] = made
				if grew then
					party(made)
					notice(region, stage)
				end
			end
		end
	end
end

local function place(parts: { BasePart }, frames: { CFrame }, list: { Mover }, motion: (moving: Mover) -> CFrame)
	for _, moving in list do
		local pivot = moving.Pivot * motion(moving)
		for index, part in moving.Parts do
			table.insert(parts, part)
			table.insert(frames, pivot * moving.Offsets[index])
		end
	end
end

local function animate(hamlet: Shown)
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	place(parts, frames, hamlet.Spins, function(moving: Mover): CFrame
		return CFrame.Angles(clock * SPIN_SPEED + moving.Phase, 0, 0)
	end)
	place(parts, frames, hamlet.Bobs, function(moving: Mover): CFrame
		return CFrame.new(0, (math.sin(clock * BOB_SPEED + moving.Phase) + 1) * BOB_HEIGHT, 0)
	end)
	if hamlet.PartyUntil > 0 then
		local left = hamlet.PartyUntil - clock
		place(parts, frames, hamlet.Folk, function(moving: Mover): CFrame
			local hop = if left > 0 then math.abs(math.sin(clock * 7 + moving.Phase)) * HOP_HEIGHT else 0
			return CFrame.new(0, hop * math.min(1, left), 0)
		end)
		if left <= 0 then
			hamlet.PartyUntil = 0
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function step(dt: number)
	clock += dt
	local golem = golemPosition()
	local store: any = controllers.TownStore
	local state: any = if store then store.Mine() else nil
	if golem == nil or state == nil or store.IsFighting() == true then
		if next(shown) then
			removeAll()
		end
		sinceScan = math.huge
		return
	end
	sinceScan += dt
	if sinceScan >= SCAN_SECONDS then
		sinceScan = 0
		scan(golem, state.Helped)
	end
	local night = isNight()
	for _, hamlet in shown do
		local at = hamlet.Base.Position
		local distance = math.sqrt((at.X - golem.X) ^ 2 + (at.Z - golem.Z) ^ 2)
		light(hamlet, night)
		if distance <= MOVE_WITHIN then
			animate(hamlet)
		end
		if hamlet.Bubble and clock >= hamlet.BubbleUntil then
			local holder = hamlet.Bubble.Parent
			hamlet.Bubble = nil
			if holder then
				holder:Destroy()
			end
		end
		if distance <= HamletConfig.TalkWithin and clock - lastTalk >= TALK_EVERY then
			say(hamlet)
		end
	end
end

-- For other controllers (the map, say): the stage of a region's hamlet as this player has it, 0 without a state
function HamletController.StageOf(region: string): number
	local store: any = controllers.TownStore
	local state: any = if store then store.Mine() else nil
	return HamletRules.StageOf(if state then state.Helped else nil, region)
end

function HamletController:Init(all: { [string]: any })
	controllers = all
	modulesFolder = script.Parent.Parent:FindFirstChild("Hamlets")
	folder.Name = "Hamlets"
	folder.Parent = workspace
end

function HamletController:Start()
	-- Built before the models came, a hamlet stands there in plain shapes: build what is shown once more
	for _, set in MeshConfig.Folk do
		Meshes.When(set, function()
			for region, hamlet in table.clone(shown) do
				if set == "WorldHomeFolk" or set == `World{region}Folk` then
					local stage = hamlet.Stage
					remove(region)
					shown[region] = build(region, stage)
				end
			end
		end)
	end
	RunService.RenderStepped:Connect(function(dt: number)
		local ok, problem = pcall(step, dt)
		if not ok and not warned then
			warned = true
			warn(`[Hamlet] {problem}`)
		end
	end)
end

return HamletController
