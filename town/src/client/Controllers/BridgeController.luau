--!strict
-- Draws the bridges the server has opened, from the nearest shoulder of one body to the nearest of the other.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local DistrictConfig = require(Shared.Config.DistrictConfig)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)

local BridgeModel = require(script.Parent.Parent.Weather.BridgeModel)
local TownStore = require(script.Parent.TownStore)

local UNROLL_SECONDS = 1.4
local ROLL_UP_SECONDS = 0.6
local FAR = 450 -- bridges further from the camera than this are left as they are
local CHOOSE_SECONDS = 0.5
local SWITCH_BELOW = 0.8 -- another pair of shoulders must be this much nearer to be worth moving the bridge

type Bridge = {
	A: number,
	B: number,
	Open: boolean,
	Out: number, -- 0 rolled up .. 1 rolled out
	Model: BridgeModel.BridgeModel?,
	ShoulderA: Types.DistrictId,
	ShoulderB: Types.DistrictId,
	ChooseAt: number,
}

local SHOULDERS: { Types.DistrictId } = { "LeftShoulder", "RightShoulder" }

local BridgeController = { Priority = 45 }

local bridges: { [string]: Bridge } = {}
local folder: Folder

local function keyOf(a: number, b: number): string
	return `{math.min(a, b)}:{math.max(a, b)}`
end

-- Where the edge of a shoulder's ground is nearest to a place
local function edge(host: Model, shoulder: Types.DistrictId, toward: Vector3): Vector3?
	local deck = Body.DeckCFrame(host, shoulder)
	if deck == nil then
		return nil
	end
	local half = DistrictConfig[shoulder].Size / 2 * Body.Scale(host)
	local look = deck:PointToObjectSpace(toward)
	local stretch = math.max(math.abs(look.X) / half.X, math.abs(look.Z) / half.Y, 1e-3)
	return deck * Vector3.new(look.X / stretch, 0, look.Z / stretch)
end

local function ends(bridge: Bridge, a: Model, b: Model): (Vector3?, Vector3?)
	local deckA, deckB = Body.DeckCFrame(a, bridge.ShoulderA), Body.DeckCFrame(b, bridge.ShoulderB)
	if deckA == nil or deckB == nil then
		return nil, nil
	end
	return edge(a, bridge.ShoulderA, deckB.Position), edge(b, bridge.ShoulderB, deckA.Position)
end

local function isUnlocked(townId: number, shoulder: Types.DistrictId): boolean
	local state = TownStore.Get(townId)
	return shoulder == "LeftShoulder" or (state ~= nil and state.Unlocked[shoulder] == true)
end

local function chooseShoulders(bridge: Bridge, a: Model, b: Model)
	local best, bestA, bestB = math.huge, bridge.ShoulderA, bridge.ShoulderB
	for _, sideA in SHOULDERS do
		for _, sideB in SHOULDERS do
			local deckA, deckB = Body.DeckCFrame(a, sideA), Body.DeckCFrame(b, sideB)
			if deckA and deckB and isUnlocked(bridge.A, sideA) and isUnlocked(bridge.B, sideB) then
				local distance = (deckA.Position - deckB.Position).Magnitude
				if sideA == bridge.ShoulderA and sideB == bridge.ShoulderB and bridge.Out > 0 then
					distance *= SWITCH_BELOW
				end
				if distance < best then
					best, bestA, bestB = distance, sideA, sideB
				end
			end
		end
	end
	bridge.ShoulderA, bridge.ShoulderB = bestA, bestB
end

local function drop(key: string, bridge: Bridge)
	if bridge.Model then
		bridge.Model:Destroy()
		bridge.Model = nil
	end
	bridges[key] = nil
end

local function onBridge(a: number, b: number, open: boolean)
	local key = keyOf(a, b)
	local bridge = bridges[key]
	if bridge then
		bridge.Open = open
	elseif open then
		bridges[key] = {
			A = a,
			B = b,
			Open = true,
			Out = 0,
			Model = nil,
			ShoulderA = "LeftShoulder",
			ShoulderB = "LeftShoulder",
			ChooseAt = 0,
		}
	end
end

local function hide(bridge: Bridge)
	if bridge.Model then
		bridge.Model:Destroy()
		bridge.Model = nil
	end
end

local function step(dt: number)
	local clock = os.clock()
	local camera = workspace.CurrentCamera
	for key, bridge in bridges do
		if bridge.Open then
			bridge.Out = math.min(1, bridge.Out + dt / UNROLL_SECONDS)
		else
			bridge.Out -= dt / ROLL_UP_SECONDS
			if bridge.Out <= 0 then
				drop(key, bridge)
				continue
			end
		end
		local a, b = TownStore.HostOf(bridge.A), TownStore.HostOf(bridge.B)
		if a == nil or b == nil then
			hide(bridge) -- comes back if the body does
			continue
		end
		if clock >= bridge.ChooseAt then
			bridge.ChooseAt = clock + CHOOSE_SECONDS
			chooseShoulders(bridge, a, b)
		end
		local from, to = ends(bridge, a, b)
		if from == nil or to == nil then
			hide(bridge)
			continue
		end
		if camera and bridge.Model and (camera.CFrame.Position - from).Magnitude > FAR then
			continue
		end
		local model = bridge.Model
		if model == nil then
			model = BridgeModel.new(folder, math.min(Body.Scale(a), Body.Scale(b)))
			bridge.Model = model
		end
		-- Rolls out quickly at first and settles softly
		local out = 1 - (1 - math.clamp(bridge.Out, 0, 1)) ^ 2
		local shown = model :: BridgeModel.BridgeModel
		shown:Update(from, to, out, clock)
	end
end

function BridgeController:Init(_controllers: { [string]: any })
	folder = Instance.new("Folder")
	folder.Name = "Bridges"
	folder.Parent = workspace
	Remotes.OnClientEvent("Bridge", onBridge)
	TownStore.Removed:Connect(function(townId: number)
		for key, bridge in table.clone(bridges) do
			if bridge.A == townId or bridge.B == townId then
				drop(key, bridge)
			end
		end
	end)
end

function BridgeController:Start()
	RunService.RenderStepped:Connect(step)
end

return BridgeController
