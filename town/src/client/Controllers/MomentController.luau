--!strict
-- Moments, only on this player's screen: every few minutes one region has something special going on
-- (Config/MomentConfig; which and when: Shared/MomentRules, from the WeatherClock attribute that the server moves on).
-- While the golem is within MomentRules.Reach of that region's middle, `client/Moments/<Region>` runs: Start once,
-- Step each frame, Stop at the end, all in a folder of workspace that is made and destroyed here. It rests in a fight,
-- in the Deep and while building. A moment that fails is stopped and left alone until the next one.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LifeConfig = require(Shared.Config.LifeConfig)
local MomentConfig = require(Shared.Config.MomentConfig)
local MomentRules = require(Shared.MomentRules)
local RegionConfig = require(Shared.Config.RegionConfig)
local Unlocks = require(Shared.Unlocks)
local SoundConfig = require(Shared.Config.SoundConfig)

local Settings = require(script.Parent.Parent:WaitForChild("Ui").Settings)

-- After the HUD (its Toast) and the small life (90)
local MomentController = { Priority = 95 }

export type Play = (key: string, at: Vector3) -> ()
export type Scene = {
	Start: (folder: Folder, play: Play) -> (),
	Step: (folder: Folder, share: number, clock: number, golem: Vector3) -> (),
	Stop: ((folder: Folder) -> ())?,
}
type Running = {
	Index: number,
	Region: string,
	Scene: Scene,
	Folder: Folder,
	Added: RBXScriptConnection,
	Checked: number,
}

local MAX_PARTS = 60
local MAX_EMITTERS = 4
local MAX_SOUNDS = 10 -- at once
local LEAVE = 80 -- studs past the reach before a running moment stops, so that it does not flicker at the edge
local CHECK_EVERY = 3 -- seconds between two counts of what a moment has built
local TELL_UNTIL = 0.85 -- no notice for a moment that is nearly over
local HEARD = { 70, 1100 } -- studs: full loudness, silence

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local scenesFolder: Instance? = nil
local scenes: { [string]: Scene | boolean } = {}
local soundFolder: Folder = Instance.new("Folder")
local sounds: { Instance } = {} -- what `play` made for the running moment
local lastPlayed: { [string]: number } = {}
local running: Running? = nil
local clock: number? = nil
local toldIndex: number? = nil -- the moment that was looked at for a notice
local greeted: number? = nil -- the moment whose beginning this player was told of, until its end is told too
local failedIndex: number? = nil
local warned: { [string]: boolean } = {}

local function warnOnce(text: string)
	if not warned[text] then
		warned[text] = true
		warn(`[Moment] {text}`)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Sounds, in the way of LifeController: keys of LifeConfig.Sounds or SoundConfig, silenced by the same switch.

local function real(at: any): boolean
	return typeof(at) == "Vector3" and at.X == at.X and at.Y == at.Y and at.Z == at.Z and at.Magnitude < 1e6
end

local function live(): number
	for index = #sounds, 1, -1 do
		if sounds[index].Parent == nil then
			table.remove(sounds, index)
		end
	end
	return #sounds
end

local function play(key: string, at: Vector3)
	local def: SoundConfig.SoundDef? = if type(key) == "string" then LifeConfig.Sounds[key] or SoundConfig[key] else nil
	if def == nil then
		warnOnce(`no sound "{tostring(key)}" in LifeConfig.Sounds or SoundConfig`)
		return
	end
	local now = os.clock()
	if
		running == nil
		or not Settings.Get(LifeConfig.Setting)
		or now - (lastPlayed[key] or -math.huge) < math.max(def.Rest or 0, 0.05)
		or live() + #def.Layers > MAX_SOUNDS
	then
		return
	end
	lastPlayed[key] = now
	-- A place in the world, if it was given one that is real
	local holder: Instance = soundFolder
	if real(at) then
		local point = Instance.new("Attachment")
		point.Name = "MomentSound"
		point.WorldPosition = at
		point.Parent = workspace.Terrain
		holder = point
		table.insert(sounds, point)
		if not def.Looped then
			task.delay(30, point.Destroy, point)
		end
	end
	local vary = 1 + (math.random() * 2 - 1) * (def.Vary or 0)
	local left = #def.Layers
	for _, layer in def.Layers do
		local made = Instance.new("Sound")
		made.Name = key
		made.SoundId = `rbxassetid://{layer.Id}`
		made.Volume = layer.Volume
		made.PlaybackSpeed = layer.Speed * vary
		made.Looped = def.Looped == true
		made.RollOffMode = Enum.RollOffMode.InverseTapered
		made.RollOffMinDistance = HEARD[1]
		made.RollOffMaxDistance = HEARD[2]
		made.Parent = holder
		if holder == soundFolder then
			table.insert(sounds, made)
		end
		if not made.Looped then
			made.Ended:Once(function()
				made:Destroy()
				left -= 1
				if left <= 0 and holder ~= soundFolder then
					holder:Destroy()
				end
			end)
			task.delay(25, made.Destroy, made) -- a sound that never loads never ends
		end
		if layer.Delay then
			task.delay(layer.Delay, function()
				if made.Parent then
					made:Play()
				end
			end)
		else
			made:Play()
		end
	end
end

local function hush()
	for _, made in sounds do
		made:Destroy()
	end
	table.clear(sounds)
	table.clear(lastPlayed)
end

---------------------------------------------------------------------------------------------------------------------
-- Running one

local function sceneOf(region: string): Scene?
	local known = scenes[region]
	if known ~= nil then
		return if type(known) == "table" then known else nil
	end
	scenes[region] = false
	local module = scenesFolder and scenesFolder:FindFirstChild(region)
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	if not ok or type(result) ~= "table" then
		warnOnce(`{region} does not load: {tostring(result)}`)
		return nil
	end
	local scene = result :: any
	if
		type(scene.Start) ~= "function"
		or type(scene.Step) ~= "function"
		or (scene.Stop ~= nil and type(scene.Stop) ~= "function")
	then
		warnOnce(`{region} is not {"{ Start, Step, Stop? }"}`)
		return nil
	end
	scenes[region] = scene
	return scene
end

-- Nothing of a moment is in anybody's way, falls, or throws a shadow on a phone's frame time.
local function tame(thing: Instance)
	if thing:IsA("BasePart") then
		thing.Anchored = true
		thing.CanCollide = false
		thing.CanQuery = false
		thing.CanTouch = false
		thing.CastShadow = false
	end
end

local function count(run: Running)
	local parts, emitters = 0, 0
	for _, thing in run.Folder:GetDescendants() do
		if thing:IsA("BasePart") then
			parts += 1
		elseif thing:IsA("ParticleEmitter") then
			emitters += 1
		end
	end
	if parts > MAX_PARTS or emitters > MAX_EMITTERS then
		warnOnce(
			`{run.Region}: {parts} parts and {emitters} emitters, at most {MAX_PARTS} and {MAX_EMITTERS} (OVERWORLD.md)`
		)
	end
end

local function stop(problem: string?)
	local run = running
	if run == nil then
		return
	end
	running = nil
	if problem then
		failedIndex = run.Index
		warnOnce(`{run.Region}: {problem}`)
	end
	run.Added:Disconnect()
	if run.Scene.Stop then
		local ok, why = pcall(run.Scene.Stop, run.Folder)
		if not ok then
			warnOnce(`{run.Region}: Stop: {tostring(why)}`)
		end
	end
	run.Folder:Destroy()
	hush()
end

local function start(index: number, region: string, scene: Scene)
	local folder = Instance.new("Folder")
	folder.Name = "Moment"
	folder:SetAttribute("Region", region)
	local added = folder.DescendantAdded:Connect(tame)
	folder.Parent = workspace
	local run: Running =
		{ Index = index, Region = region, Scene = scene, Folder = folder, Added = added, Checked = os.clock() }
	running = run
	local ok, why = pcall(scene.Start, folder, play)
	if not ok then
		stop(`Start: {tostring(why)}`)
		return
	end
	for _, thing in folder:GetDescendants() do
		tame(thing)
	end
	count(run)
end

local function golemPosition(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

-- The server tells the time a few times a second; run on by ourselves between, as WeatherController does.
local function readClock(dt: number): number?
	local told = workspace:GetAttribute("WeatherClock")
	if typeof(told) ~= "number" then
		return clock
	end
	local before = clock
	local now = if before and math.abs(told - before) < 2
		then before + dt + (told - before - dt) * math.min(1, dt)
		else told
	clock = now
	return now
end

local function resting(): boolean
	local store, building = controllers.TownStore, controllers.BuildController
	return (store ~= nil and store.IsFighting() == true) -- in a fight, or in the Deep
		or (building ~= nil and building.IsOpen() == true)
end

local function toast(text: string): boolean
	local hud = controllers.HudController
	if hud == nil or type(hud.Toast) ~= "function" then
		return false
	end
	local show = hud.Toast :: (text: string, tone: string) -> ()
	show(text, "Info")
	return true
end

-- One short line when a moment begins, wherever the golem is: it is a reason to walk there. And one when it has ended,
-- for those who got the first.
local function tell(now: MomentRules.Now)
	local farewell = MomentRules.Farewell(greeted, now)
	if farewell then
		greeted = nil
		toast(farewell)
	end
	local moment, index = now.Moment, now.Index
	if moment == nil or index == nil then
		toldIndex = nil
		return
	end
	if toldIndex == index then
		return
	end
	-- What happens under the mist is no news (UNLOCKS.md). It stays untold: the place may open while it goes on
	local store: any = controllers.TownStore
	local state = if store then store.Mine() else nil
	if state == nil or not Unlocks.IsRegionOpen(state, moment.Region) then
		return
	end
	toldIndex = index
	if now.Share > TELL_UNTIL then
		return
	end
	local pays = MomentRules.Times(MomentConfig.Reward)
	local region = RegionConfig.Regions[moment.Region]
	local where = if region then ` Deeds in the {region.Name} pay {pays}.` else ` Deeds there pay {pays}.`
	if toast(`{moment.Name}: {moment.Text}{if MomentConfig.Reward > 1 then where else ""}`) then
		greeted = index
	end
end

local function step(dt: number)
	local seconds = readClock(dt)
	local golem = golemPosition()
	if seconds == nil or golem == nil or resting() then
		stop()
		return
	end
	local now = MomentRules.At(seconds)
	tell(now)
	local moment, index = now.Moment, now.Index
	if moment == nil or index == nil then
		failedIndex = nil
		stop()
		return
	end
	local region = RegionConfig.Regions[moment.Region]
	local before = running
	if before and before.Index ~= index then
		stop()
	end
	if region == nil or failedIndex == index then
		stop()
		return
	end
	if running == nil then
		local scene = if MomentRules.InReach(golem.X, golem.Z, region.X, region.Z) then sceneOf(moment.Region) else nil
		if scene then
			start(index, moment.Region, scene)
		end
	elseif not MomentRules.InReach(golem.X, golem.Z, region.X, region.Z, MomentRules.Reach + LEAVE) then
		stop()
	end
	local run: Running? = running
	if run == nil then
		return
	end
	local ok, why = pcall(run.Scene.Step, run.Folder, now.Share, seconds, golem)
	if not ok then
		stop(`Step: {tostring(why)}`)
		return
	end
	local time = os.clock()
	if time - run.Checked >= CHECK_EVERY then
		run.Checked = time
		count(run)
	end
end

---------------------------------------------------------------------------------------------------------------------

-- For the map: which moment is on (Moment, Index, Share, Left) and which comes next and when (Next, NextIndex, NextIn),
-- by the same clock as everything else here. Before the server has told the time: nothing on, the first one next.
function MomentController.Now(): MomentRules.Now
	local told = workspace:GetAttribute("WeatherClock")
	return MomentRules.At(clock or (if typeof(told) == "number" then told else nil))
end

-- The region whose moment this player is being shown right now, or nil.
function MomentController.Showing(): string?
	local run = running
	return if run then run.Region else nil
end

function MomentController:Init(all: { [string]: any })
	controllers = all
	scenesFolder = script.Parent.Parent:FindFirstChild("Moments")
	soundFolder.Name = "MomentSounds"
	soundFolder.Parent = SoundService
end

function MomentController:Start()
	RunService.RenderStepped:Connect(function(dt: number)
		local ok, problem = pcall(step, dt)
		if not ok then
			warnOnce(tostring(problem))
			pcall(stop :: any)
		end
	end)
end

return MomentController
