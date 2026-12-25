--!strict
-- Small life and the sounds of the regions, only on this player's screen: asks `client/Life/<Region>` what lives
-- there, picks homes for it on a grid around the golem (always the same ones), and moves the models each frame.
-- A kind whose Build or Move fails is left out; the rest goes on.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local Land = require(Shared.World.Land)
local LifeConfig = require(Shared.Config.LifeConfig)
local LifeRules = require(Shared.LifeRules)
local Meshes = require(Shared.Meshes)
local SoundConfig = require(Shared.Config.SoundConfig)

local Settings = require(script.Parent.Parent:WaitForChild("Ui").Settings)

local LifeController = { Priority = 90 }

type Kind = LifeConfig.Kind
type State = LifeConfig.State

type Body = { Model: Model, Parts: { BasePart }, Offsets: { CFrame } }
type Creature = {
	Key: string,
	Kind: Kind,
	Lives: Lives,
	State: State,
	Body: Body,
	Slot: number,
	Waited: number, -- seconds since its last Move
}
-- One kind of one region
type Lives = {
	Kind: Kind,
	Region: string,
	Salt: number,
	Cell: number,
	Homes: { [number]: Vector3 | boolean },
	Pool: { Body },
	Count: number,
	Broken: boolean,
}
type Loop = { Sound: Sound, Region: string, Base: number, Night: boolean? }
type Single = {
	Def: SoundConfig.SoundDef,
	Volume: number,
	Speed: number,
	Night: boolean?,
	Every: { number },
	Due: number,
}
-- Left: when the golem was last near the region (os.clock), nil while its pools are empty and stay so
type RegionLife = { Lives: { Lives }, Loops: { Loop }, Singles: { Single }, Seen: number, Kept: boolean }

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local folder: Folder = Instance.new("Folder")
local soundFolder: Folder = Instance.new("Folder")
local lifeFolder: Instance? = nil
local regions: { [string]: RegionLife } = {}
local creatures: { [string]: Creature } = {}
local total = 0
local pooled = 0 -- hidden models, all kinds and regions together
local slots = 0
local frame = 0
local sinceScan = math.huge
local heardRegion: string? = nil
local touch = false
local warned = false
local began = os.clock()

local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}

local function hash(x: number, z: number, salt: number): number
	local value = math.sin(x * 127.1 + z * 311.7 + salt * 74.7) * 43758.5453
	return value - math.floor(value)
end

local function between(range: { number }, share: number): number
	local least = range[1] or 0
	return least + ((range[2] or least) - least) * share
end

local function isNight(): boolean
	return workspace:GetAttribute("IsNight") == true
end

local function rightTime(night: boolean?): boolean
	return night == nil or night == isNight()
end

-- A body is built once and kept, so a kind made of meshes waits until they are there.
local function hasMeshes(kind: Kind): boolean
	local set = kind.Meshes
	return set == nil or Meshes.Find(set) ~= nil or os.clock() - began > LifeConfig.MeshPatience
end

local function quality(): { Share: number, Distance: number }
	local level: string = Settings.Level()
	if touch and Settings.GetQuality() ~= "Auto" then -- what was measured on a phone needs no step down
		level = LifeConfig.TouchStep[level] or level
	end
	return LifeConfig.Quality[level] or LifeConfig.Quality.Auto
end

-- Bad numbers from a kind's Move must not reach BulkMoveTo.
local function finite(frameAt: any): boolean
	if typeof(frameAt) ~= "CFrame" then
		return false
	end
	for _, value in { (frameAt :: CFrame):GetComponents() } do
		if value ~= value or math.abs(value) > 1e6 then
			return false
		end
	end
	return true
end

local function give(lives: Lives, what: string, problem: any)
	if not lives.Broken then
		lives.Broken = true
		warn(`[Life] {lives.Region}.{lives.Kind.Name}: {what}: {problem}`)
	end
end

---------------------------------------------------------------------------------------------------------------------
-- Sounds

local function soundDef(key: string): SoundConfig.SoundDef?
	return LifeConfig.Sounds[key] or SoundConfig[key]
end

local function makeSound(name: string, layer: SoundConfig.Layer, volume: number, speed: number): Sound
	local made = Instance.new("Sound")
	made.Name = name
	made.SoundId = `rbxassetid://{layer.Id}`
	made.Volume = layer.Volume * volume
	made.PlaybackSpeed = layer.Speed * speed
	made.Parent = soundFolder
	return made
end

local function playSingle(single: Single)
	local def = single.Def
	local vary = 1 + (math.random() * 2 - 1) * (def.Vary or 0)
	for _, layer in def.Layers do
		local made = makeSound("LifeOnce", layer, single.Volume, single.Speed * vary)
		made.Ended:Once(function()
			made:Destroy()
		end)
		task.delay(20, made.Destroy, made) -- a sound that never loads never ends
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

local function addSounds(region: string, life: RegionLife, list: any)
	if type(list) ~= "table" then
		return
	end
	for index, entry in list do
		local def = if type(entry) == "table" and type(entry.Key) == "string" then soundDef(entry.Key) else nil
		if def == nil or def.Layers[1] == nil then
			warn(`[Life] {region}: sound {index} has no known Key`)
			continue
		end
		local volume = if type(entry.Volume) == "number" then math.clamp(entry.Volume, 0, 3) else 1
		local speed = if type(entry.Speed) == "number" then math.clamp(entry.Speed, 0.1, 4) else 1
		local night = if type(entry.Night) == "boolean" then entry.Night else nil
		local every = entry.Every
		if type(every) == "table" and type(every[1]) == "number" then
			local least = math.max(every[1], 1)
			local most = math.max(if type(every[2]) == "number" then every[2] else least, least)
			local single: Single = {
				Def = def,
				Volume = volume,
				Speed = speed,
				Night = night,
				Every = { least, most },
				Due = math.huge,
			}
			table.insert(life.Singles, single)
		elseif #life.Loops < LifeConfig.MaxLoops then
			local layer = def.Layers[1]
			local made = makeSound(`{region}Loop`, layer, 0, speed)
			made.Looped = true
			local loop: Loop = { Sound = made, Region = region, Base = layer.Volume * volume, Night = night }
			table.insert(life.Loops, loop)
		end
	end
end

local function stepSounds(dt: number, region: string?)
	local on = region ~= nil and Settings.Get(LifeConfig.Setting)
	if region ~= heardRegion then
		heardRegion = region
		local life = region and regions[region]
		if life then
			local now = os.clock()
			for _, single in life.Singles do
				single.Due = now + math.min(between(LifeConfig.FirstWait, math.random()), single.Every[2])
			end
		end
	end
	for id, life in regions do
		for _, loop in life.Loops do
			local goal = if on and id == region and rightTime(loop.Night) then loop.Base else 0
			local playing = loop.Sound
			local volume = playing.Volume
			if volume ~= goal then
				local most = math.max(loop.Base, 0.01) * dt / LifeConfig.FadeSeconds
				volume += math.clamp(goal - volume, -most, most)
				playing.Volume = volume
			end
			if volume > 0 and not playing.IsPlaying then
				playing:Play()
			elseif volume <= 0 and playing.IsPlaying then
				playing:Pause()
			end
		end
	end
	local life = region and regions[region]
	if life then
		local now = os.clock()
		for _, single in life.Singles do
			if now >= single.Due then
				single.Due = now + between(single.Every, math.random())
				if on and rightTime(single.Night) then
					playSingle(single)
				end
			end
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- What lives where

local function regionLife(region: string): RegionLife
	local life = regions[region]
	if life then
		return life
	end
	local made: RegionLife = { Lives = {}, Loops = {}, Singles = {}, Seen = os.clock(), Kept = true }
	regions[region] = made
	local module = lifeFolder and lifeFolder:FindFirstChild(region)
	if module == nil or not module:IsA("ModuleScript") then
		return made
	end
	local ok, result = pcall(require, module)
	if not ok or type(result) ~= "table" then
		warn(`[Life] {region} does not load: {result}`)
		return made
	end
	local salt = 0
	for index = 1, #region do
		salt += region:byte(index) * index
	end
	if type(result.Kinds) == "table" then
		for index, kind in result.Kinds do
			local fine = type(kind) == "table"
				and type(kind.Name) == "string"
				and type(kind.Most) == "number"
				and type(kind.Apart) == "number"
				and (kind.Where == "Ground" or kind.Where == "Water" or kind.Where == "Air")
				and type(kind.Build) == "function"
				and type(kind.Move) == "function"
			if not fine then
				warn(`[Life] {region}: kind {index} is not a Kind`)
				continue
			end
			local lives: Lives = {
				Kind = kind :: any,
				Region = region,
				Salt = salt % 977 + index * 13,
				Cell = math.max(kind.Apart, 4) * 1.5,
				Homes = {},
				Pool = {},
				Count = 0,
				Broken = false,
			}
			table.insert(made.Lives, lives)
		end
	end
	addSounds(region, made, result.Sounds)
	return made
end

-- The home in one cell of a kind's grid, or false: always the same answer.
local function findHome(lives: Lives, ix: number, iz: number): Vector3 | boolean
	local salt, cell = lives.Salt, lives.Cell
	if hash(ix, iz, salt) > 0.6 then
		return false
	end
	-- A third of a cell of play leaves `Apart` between neighbours.
	local x = (ix + 0.5 + (hash(ix, iz, salt + 1) - 0.5) / 3) * cell
	local z = (iz + 0.5 + (hash(ix, iz, salt + 2) - 0.5) / 3) * cell
	if Land.RegionAt(x, z) ~= lives.Region then
		return false
	end
	local height = Land.HeightAt(x, z)
	local water = Land.WaterAt(x, z)
	local where = lives.Kind.Where
	if where == "Ground" then
		if water ~= nil or Land.SlopeAt(x, z) > LifeConfig.MaxSlope then
			return false
		end
		return Vector3.new(x, Land.StandAt(x, z), z)
	elseif where == "Water" then
		if water == nil or not Land.IsInside(x, z) then
			return false
		end
		return Vector3.new(x, water, z)
	end
	return Vector3.new(x, math.max(height, water or height) + between(LifeConfig.AirHeight, hash(ix, iz, salt + 3)), z)
end

local function build(lives: Lives): Body?
	local waiting = table.remove(lives.Pool)
	if waiting then
		pooled -= 1
		return waiting
	end
	local ok, model = pcall(lives.Kind.Build)
	if not ok or typeof(model) ~= "Instance" or not model:IsA("Model") then
		give(lives, "Build", if ok then "no Model" else model)
		return nil
	end
	local parts: { BasePart } = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			table.insert(parts, part)
		end
	end
	local primary: BasePart? = model.PrimaryPart or parts[1]
	if not primary or #parts > LifeConfig.MaxParts then
		give(lives, "Build", `{#parts} parts, at most {LifeConfig.MaxParts}`)
		model:Destroy()
		return nil
	end
	local offsets: { CFrame } = {}
	for index, part in parts do
		offsets[index] = primary.CFrame:ToObjectSpace(part.CFrame)
	end
	model.Parent = folder
	return { Model = model, Parts = parts, Offsets = offsets }
end

local function put(body: Body, at: CFrame)
	for index, part in body.Parts do
		table.insert(moveParts, part)
		table.insert(moveFrames, at * body.Offsets[index])
	end
end

local function flush()
	if #moveParts > 0 then
		workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(moveParts)
		table.clear(moveFrames)
	end
end

local function drop(creature: Creature)
	if creatures[creature.Key] ~= creature then
		return
	end
	creatures[creature.Key] = nil
	total -= 1
	local lives = creature.Lives
	lives.Count -= 1
	local life = regions[lives.Region]
	if
		lives.Broken
		or not (life and life.Kept)
		or #lives.Pool >= LifeConfig.PoolPerKind
		or pooled >= LifeConfig.PoolTotal
	then
		creature.Body.Model:Destroy()
	else
		pooled += 1
		table.insert(lives.Pool, creature.Body)
		put(creature.Body, LifeConfig.Hidden)
	end
end

-- A region the golem has left keeps nothing: its hidden models go, and what is still drawn of it goes when it drops.
local function forget(life: RegionLife)
	life.Kept = false
	for _, lives in life.Lives do
		for _, body in lives.Pool do
			body.Model:Destroy()
		end
		pooled -= #lives.Pool
		table.clear(lives.Pool)
		table.clear(lives.Homes)
	end
end

local function dropAll()
	for _, creature in creatures do
		drop(creature)
	end
	flush()
end

local function flat(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

local function scan(golem: Vector3)
	local grade = quality()
	local camera, character = workspace.CurrentCamera, player.Character
	local eye = if camera then camera.CFrame.Position else golem
	local look = if camera then camera.CFrame.LookVector else Vector3.zero
	local far = grade.Distance
		* LifeRules.Stretch(if character then Body.Scale(character) else 1, (eye - golem).Magnitude)
	local reach, away = LifeConfig.SpawnDistance * far, LifeConfig.DropDistance * far

	for _, creature in creatures do
		local lives = creature.Lives
		local home = creature.State.Home
		local seen = (creature.State.At.Position - eye):Dot(look) > 0
		if
			lives.Broken
			or not rightTime(creature.Kind.Night)
			or not LifeRules.Keeps(flat(home, golem), reach, away, seen)
		then
			drop(creature)
		end
	end

	-- The regions in sight: where the golem stands, and a little way off each way
	local near: { [string]: boolean } = {}
	local wanted = 0
	local list: { Lives } = {}
	for _, offset in { { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
		local region = Land.RegionAt(golem.X + offset[1] * reach * 0.6, golem.Z + offset[2] * reach * 0.6)
		if region and not near[region] then
			near[region] = true
			for _, lives in regionLife(region).Lives do
				if not lives.Broken and rightTime(lives.Kind.Night) and hasMeshes(lives.Kind) then
					table.insert(list, lives)
					wanted += math.max(lives.Kind.Most, 0)
				end
			end
		end
	end
	local now = os.clock()
	for id, life in regions do
		if near[id] then
			life.Seen, life.Kept = now, true
		elseif life.Kept and now - life.Seen > LifeConfig.PoolGraceSeconds then
			forget(life)
		end
	end
	local room = math.max(1, math.floor(LifeConfig.Creatures * grade.Share))
	local share = grade.Share * math.min(1, LifeConfig.Creatures / math.max(wanted, 1))
	local cells, builds = LifeConfig.CellsPerScan, LifeConfig.BuildsPerScan

	for _, lives in list do
		local most = math.max(1, math.floor(lives.Kind.Most * share + 0.5))
		local cell = lives.Cell
		local cx, cz = math.floor(golem.X / cell), math.floor(golem.Z / cell)
		local rings = math.min(math.ceil(reach / cell), LifeConfig.Rings)
		for ring = 0, rings do
			for dx = -ring, ring do
				local edge = math.abs(dx) == ring
				for dz = -ring, ring, if edge then 1 else math.max(ring * 2, 1) do
					if lives.Count >= most or total >= room or builds <= 0 or lives.Broken then
						break
					end
					local ix, iz = cx + dx, cz + dz
					local cellKey = ix * 65536 + iz
					local home = lives.Homes[cellKey]
					if home == nil then
						if cells <= 0 then
							continue
						end
						cells -= 1
						home = findHome(lives, ix, iz)
						lives.Homes[cellKey] = home
					end
					if typeof(home) ~= "Vector3" or flat(home, golem) > reach then
						continue
					end
					local key = `{lives.Region}.{lives.Salt}.{cellKey}`
					if creatures[key] then
						continue
					end
					local body = build(lives)
					if body == nil then
						break
					end
					builds -= 1
					slots += 1
					local state: State = {
						Home = home,
						At = CFrame.new(home),
						Clock = 0,
						Seed = hash(ix, iz, lives.Salt + 4),
						Memory = {},
					}
					creatures[key] = {
						Key = key,
						Kind = lives.Kind,
						Lives = lives,
						State = state,
						Body = body,
						Slot = slots,
						Waited = -1, -- moved in the next frame, wherever it is
					}
					lives.Count += 1
					total += 1
				end
			end
		end
	end
end

local function golemPosition(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root.Position else nil
end

local function step(dt: number)
	frame += 1
	local golem = golemPosition()
	local store, building = controllers.TownStore, controllers.BuildController
	local away = golem == nil or (store ~= nil and store.IsFighting() == true) -- in a fight, or in the Deep
	local region = if golem and not away then Land.RegionAt(golem.X, golem.Z) else nil
	if region then
		regionLife(region)
	end
	stepSounds(dt, region)

	if golem == nil or away or (building ~= nil and building.IsOpen() == true) then
		if total > 0 then
			dropAll()
		end
		sinceScan = math.huge
		return
	end

	sinceScan += dt
	if sinceScan >= LifeConfig.ScanSeconds then
		sinceScan = 0
		scan(golem)
	end

	local nearby, every = LifeConfig.NearDistance * quality().Distance, LifeConfig.FarEvery
	for _, creature in creatures do
		local state = creature.State
		local first = creature.Waited < 0
		local waited = math.max(creature.Waited, 0) + dt
		if not first and (frame + creature.Slot) % every ~= 0 and flat(state.At.Position, golem) > nearby then
			creature.Waited = waited
			continue
		end
		creature.Waited = 0
		state.Clock += waited
		local ok, at = pcall(creature.Kind.Move, state, waited, golem)
		if ok and finite(at) then
			state.At = at
			put(creature.Body, at)
		else
			give(creature.Lives, "Move", if ok then "no CFrame, or not a number in it" else at)
			drop(creature)
		end
	end
	flush()
end

function LifeController:Init(all: { [string]: any })
	controllers = all
	touch = UserInputService.TouchEnabled
	lifeFolder = script.Parent.Parent:FindFirstChild("Life")
	folder.Name = "Life"
	folder.Parent = workspace
	soundFolder.Name = "LifeSounds"
	soundFolder.Parent = SoundService
end

function LifeController:Start()
	RunService.RenderStepped:Connect(function(dt: number)
		local ok, problem = pcall(step, dt)
		if not ok and not warned then
			warned = true
			warn(`[Life] {problem}`)
		end
	end)
end

return LifeController
