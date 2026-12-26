--!strict
-- Draws the bridges the server has opened, from the nearest shoulder of one body to the nearest of the other.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local Remotes = require(Shared.Remotes)

local BridgeModel = require(script.Parent.Parent.Weather.BridgeModel)
local TownStore = require(script.Parent.TownStore)

local UNROLL_SECONDS = 1.4
local ROLL_UP_SECONDS = 0.6
local FAR = 60 -- body units; bridges further from the camera than this are left as they are
local CHOOSE_SECONDS = 0.5
local SWITCH_BELOW = 0.8 -- another pair of shoulders must be this much nearer to be worth moving the bridge

type Bridge = {
	A: number,
	B: number,
	Open: boolean,
	Out: number, -- 0 rolled up .. 1 rolled out
	Model: BridgeModel.BridgeModel?,
	ShoulderA: GridConfig.GridId,
	ShoulderB: GridConfig.GridId,
	ChooseAt: number,
}

local SHOULDERS: { GridConfig.GridId } = { "LeftShoulder", "RightShoulder" }

local BridgeController = { Priority = 45 }

local bridges: { [string]: Bridge } = {}
local folder: Folder

local function keyOf(a: number, b: number): string
	return `{math.min(a, b)}:{math.max(a, b)}`
end

-- The middle of a shoulder's flat ground: under its mountain, level with the rim
local function deckOf(host: Model, shoulder: GridConfig.GridId): CFrame?
	local grid = GridConfig.Grids[shoulder]
	local column, row = math.ceil(grid.Columns / 2), math.ceil(grid.Rows / 2)
	local middle = Grid.Look(host, shoulder, Grid.Cell(shoulder, column, row))
	return if middle then middle * CFrame.new(0, -Grid.Rise(shoulder, column, row) * Body.Scale(host), 0) else nil
end

-- Where the edge of a shoulder's ground is nearest to a place; the foot of the mountain rises a little over the flat there
local function edge(host: Model, shoulder: GridConfig.GridId, toward: Vector3): Vector3?
	local deck = deckOf(host, shoulder)
	if deck == nil then
		return nil
	end
	local grid = GridConfig.Grids[shoulder]
	local half = Vector2.new(grid.Columns, grid.Rows) / 2 * GridConfig.Cell * Body.Scale(host)
	local look = deck:PointToObjectSpace(toward)
	local stretch = math.max(math.abs(look.X) / half.X, math.abs(look.Z) / half.Y, 1e-3)
	local x, z, scale = look.X / stretch, look.Z / stretch, Body.Scale(host)
	-- `deck` lies over the middle of the cell that deckOf asks for, half a cell beside the grid's middle
	local over = Grid.Rise(
		shoulder,
		math.ceil(grid.Columns / 2) + x / scale / GridConfig.Cell,
		math.ceil(grid.Rows / 2) + z / scale / GridConfig.Cell
	)
	return deck * Vector3.new(x, over * scale, z)
end

local function ends(bridge: Bridge, a: Model, b: Model): (Vector3?, Vector3?)
	local deckA, deckB = deckOf(a, bridge.ShoulderA), deckOf(b, bridge.ShoulderB)
	if deckA == nil or deckB == nil then
		return nil, nil
	end
	return edge(a, bridge.ShoulderA, deckB.Position), edge(b, bridge.ShoulderB, deckA.Position)
end

local function isUnlocked(townId: number, shoulder: GridConfig.GridId): boolean
	local state = TownStore.Get(townId)
	return shoulder == "LeftShoulder" or (state ~= nil and state.Open[shoulder] == true)
end

local function chooseShoulders(bridge: Bridge, a: Model, b: Model)
	local best, bestA, bestB = math.huge, bridge.ShoulderA, bridge.ShoulderB
	for _, sideA in SHOULDERS do
		for _, sideB in SHOULDERS do
			local deckA, deckB = deckOf(a, sideA), deckOf(b, sideB)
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
		local a, b = TownStore.BodyOf(bridge.A), TownStore.BodyOf(bridge.B)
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
		if camera and bridge.Model and (camera.CFrame.Position - from).Magnitude > FAR * bridge.Model.Scale then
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
