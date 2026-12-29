--!strict
-- Shows the way through the game (UNLOCKS.md): a moment when something opens, and mist along the edge of land that is
-- still shut, with an unseen wall in it. The line in the HUD's crest and the page "Path" read Shared/Unlocks themselves.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local KingdomTypes = require(Shared.KingdomTypes)
local Land = require(Shared.World.Land)
local MistLine = require(Shared.MistLine)
local UnlockConfig = require(Shared.Config.UnlockConfig)
local Unlocks = require(Shared.Unlocks)

local Settings = require(script.Parent.Parent:WaitForChild("Ui"):WaitForChild("Settings"))

type State = KingdomTypes.KingdomState
type Bank = { Wall: Part, Mist: Part, Piece: MistLine.Piece }

local MIST = UnlockConfig.Mist
local ALL = "OpenAllPlaces"
local LOOK_EVERY = 0.25
local PUFF = "rbxasset://textures/particles/smoke_main.dds" -- ships with Roblox

local UnlockController = { Priority = 58 }

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local folder: Folder
local banks: { [string]: Bank } = {}
local known: { [string]: boolean }? = nil -- what was open when we last looked
local drawnFor = ""
local saidAt = -math.huge

local function mine(): State?
	local store: any = controllers.TownStore
	return if store then store.Mine() else nil
end

-- What a kingdom has when it first arrives here is not news. A fight shows a copy of the town, which says nothing new.
local function look()
	local state = mine()
	if state == nil or controllers.TownStore.IsFighting() then
		return
	end
	local before = known
	local now: { [string]: boolean } = {}
	local any = false
	for _, step in Unlocks.List do
		if Unlocks.IsOpen(state, step.Id) then
			now[step.Id] = true
			if before and not before[step.Id] and not step.Quiet then
				controllers.HudController.Opened(step)
				any = true
			end
		end
	end
	known = now
	local juice: any = controllers.JuiceController
	if any and juice then
		juice.Play("Unlock") -- once, however many opened
	end
end

local function newBank(piece: MistLine.Piece): Bank
	local a, b = Vector3.new(piece.AX, 0, piece.AZ), Vector3.new(piece.BX, 0, piece.BZ)
	local middle, along = (a + b) / 2, b - a
	local length = along.Magnitude
	local way = if length > 0.01 then along.Unit else Vector3.xAxis
	local wall = Instance.new("Part")
	wall.Name = "MistWall"
	wall.Anchored = true
	wall.CanQuery = false
	wall.CanTouch = false
	wall.CastShadow = false
	wall.Transparency = 1
	-- Every piece reaches a little into its neighbours, so that there is no gap at a bend
	wall.Size = Vector3.new(MIST.Thick, MIST.Top - MIST.Bottom, length + MIST.Thick)
	local center = middle + Vector3.new(0, (MIST.Top + MIST.Bottom) / 2, 0)
	wall.CFrame = CFrame.lookAt(center, center + way)

	local mist = Instance.new("Part")
	mist.Name = "Mist"
	mist.Anchored = true
	mist.CanCollide = false
	mist.CanQuery = false
	mist.CanTouch = false
	mist.CastShadow = false
	mist.Transparency = 1
	mist.Size = Vector3.new(MIST.Thick, MIST.Height, math.max(1, length))
	local ground = middle + Vector3.new(0, math.max(0, Land.HeightAt(middle.X, middle.Z)) + MIST.Height / 2, 0)
	mist.CFrame = CFrame.lookAt(ground, ground + way)
	local puffs = Instance.new("ParticleEmitter")
	puffs.Texture = PUFF
	puffs.Color = ColorSequence.new(MIST.Color)
	puffs.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, MIST.Size * 0.7),
		NumberSequenceKeypoint.new(1, MIST.Size),
	})
	puffs.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.45),
		NumberSequenceKeypoint.new(0.75, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	puffs.Shape = Enum.ParticleEmitterShape.Box
	puffs.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	puffs.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	puffs.Lifetime = NumberRange.new(MIST.Lifetime * 0.8, MIST.Lifetime * 1.2)
	puffs.Rate = MIST.Rate * Settings.Particles()
	puffs.Speed = NumberRange.new(0.5, 2)
	puffs.SpreadAngle = Vector2.new(180, 180)
	puffs.Rotation = NumberRange.new(0, 360)
	puffs.RotSpeed = NumberRange.new(-6, 6)
	puffs.LightInfluence = 0.8
	puffs.Parent = mist
	wall.Parent = folder
	mist.Parent = folder
	return { Wall = wall, Mist = mist, Piece = piece }
end

local function clear()
	for key, bank in banks do
		bank.Wall:Destroy()
		bank.Mist:Destroy()
		banks[key] = nil
	end
	drawnFor = ""
end

-- The golem on the overworld's ground, or nil while the player is anywhere else
local function golemAt(): (Vector3?, number)
	local store = controllers.TownStore
	local deep, inside = controllers.DeepController, controllers.InsideController
	local character = player.Character
	local root = if character then character.PrimaryPart else nil
	if
		character == nil
		or root == nil
		or store.IsFighting()
		or (deep and deep.IsDeep())
		or (inside and inside.IsInside())
	then
		return nil, 0
	end
	local at = root.Position
	return if at.Y > MIST.Top then nil else at, Body.Scale(character)
end

local function step()
	local state = mine()
	local at, scale = golemAt()
	if state == nil or at == nil then
		clear()
		return
	end
	local shut: { [string]: boolean } = {}
	local names = ""
	for _, entry in Unlocks.List do
		if entry.Region and not Unlocks.IsOpen(state, entry.Id) then
			shut[entry.Region] = true
			names ..= " " .. entry.Region
		end
	end
	local here = `{math.floor(at.X / MIST.Cell)} {math.floor(at.Z / MIST.Cell)}{names}`
	if here ~= drawnFor then
		local function isShut(x: number, z: number): boolean
			local region = Land.RegionAt(x, z)
			return region ~= nil and shut[region] == true
		end
		local now: { [string]: boolean } = {}
		if next(shut) then
			for _, piece in MistLine.Around(isShut, at.X, at.Z, MIST.Cell, MIST.Reach) do
				-- With what is shut: the same place may get another line when a region opens
				local key = piece.Key .. names
				now[key] = true
				banks[key] = banks[key] or newBank(piece)
			end
		end
		for key, bank in banks do
			if not now[key] then
				bank.Wall:Destroy()
				bank.Mist:Destroy()
				banks[key] = nil
			end
		end
		drawnFor = here
	end
	if os.clock() - saidAt < MIST.SayEvery then
		return
	end
	local nearest: MistLine.Piece? = nil
	local distance = MIST.SayWithin + scale * 2
	for _, bank in banks do
		local far = MistLine.Distance(bank.Piece, at.X, at.Z)
		if far < distance then
			nearest, distance = bank.Piece, far
		end
	end
	if nearest then
		local region = Land.RegionAt(nearest.ShutX, nearest.ShutZ)
		local entry = if region then Unlocks.OfRegion(region) else nil
		local words = if entry then Unlocks.Refusal(state, entry.Id) else nil
		if words then
			saidAt = os.clock()
			controllers.HudController.Toast(words, "Info")
		end
	end
end

function UnlockController:Init(loaded: { [string]: any })
	controllers = loaded
	folder = Instance.new("Folder")
	folder.Name = "Mist"
	folder.Parent = workspace
end

function UnlockController:Start()
	local function read()
		Unlocks.SetAll(workspace:GetAttribute(ALL) == true)
		known = nil
		look()
	end
	workspace:GetAttributeChangedSignal(ALL):Connect(read)
	read()
	controllers.TownStore.Changed:Connect(function(townId: number)
		if townId == player.UserId then
			look()
		end
	end)
	Settings.Changed:Connect(function(name: string)
		if name == "Level" then
			for _, thing in folder:GetDescendants() do
				if thing:IsA("ParticleEmitter") then
					thing.Rate = MIST.Rate * Settings.Particles()
				end
			end
		end
	end)
	local waited = 0
	RunService.Heartbeat:Connect(function(dt: number)
		waited += dt
		if waited >= LOOK_EVERY then
			waited = 0
			step()
		end
	end)
end

return UnlockController
