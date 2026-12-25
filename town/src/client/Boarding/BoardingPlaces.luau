--!strict
-- Where the cells of a golem are right now, on this screen: a node of BoardingSim as a frame in the world. In caves
-- soldiers walk at the front of the hollow, or nobody outside would see them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BoardingFxConfig = require(Shared.Config.BoardingFxConfig)
local BoardingSim = require(Shared.Sim.BoardingSim)
local Body = require(Shared.Body)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)

-- Front: Z direction of a cave's open side, 0 on a deck. Slope: the grid, if it is a mountain
type Spot = { Part: string, At: Vector3, Front: number, Slope: GridConfig.GridId? }
-- Where somebody is: in a cell, or on the way from there to the next
export type Way = { Node: number, To: number?, Share: number }

local BoardingPlaces = {}

local spots: { [number]: Spot } = {}
local bodies: { [Model]: { [string]: BasePart } } = setmetatable({}, { __mode = "k" }) :: any

function BoardingPlaces.Spot(node: number): Spot
	local spot = spots[node]
	if spot == nil then
		local id, cell = BoardingSim.Place(node)
		local grid = GridConfig.Grids[id]
		local at = Grid.Place(id, cell)
		local front = if grid.Kind ~= "Cave" then 0 elseif grid.Faces == "Back" then 1 else -1
		if front ~= 0 then
			at = Vector3.new(at.X, at.Y, grid.Center.Z + front * (grid.Depth / 2 - BoardingFxConfig.FrontUnits))
		end
		local slope = if GridConfig.Mountains[id] then id else nil
		spot = { Part = grid.BodyPart, At = at, Front = front, Slope = slope }
		spots[node] = spot
	end
	return spot
end

function BoardingPlaces.Part(host: Model, name: string): BasePart?
	local parts = bodies[host]
	if parts == nil then
		parts = {}
		bodies[host] = parts
	end
	local part = parts[name]
	if part == nil or part.Parent ~= host then
		local found = host:FindFirstChild(name)
		if found == nil or not found:IsA("BasePart") then
			return nil
		end
		part = found
		parts[name] = part
	end
	return part
end

-- The middle of the cell's floor; turned like the body part.
function BoardingPlaces.Frame(host: Model, node: number, scale: number): CFrame?
	local spot = BoardingPlaces.Spot(node)
	local part = BoardingPlaces.Part(host, spot.Part)
	return if part then part.CFrame * CFrame.new(spot.At * scale) else nil
end

-- On the way from one cell to the next, `share` 0..1. Between the middles of cells a mountain's ground runs straight, so a
-- straight way lies on it.
function BoardingPlaces.Between(host: Model, node: number, to: number, share: number, scale: number): CFrame?
	local from, there = BoardingPlaces.Frame(host, node, scale), BoardingPlaces.Frame(host, to, scale)
	return if from and there then from:Lerp(there, share) else nil
end

-- Whether two places, and where they lead, are all in one district
function BoardingPlaces.Together(a: Way, b: Way): boolean
	local id = BoardingSim.Place(a.Node)
	return id == BoardingSim.Place(b.Node)
		and id == BoardingSim.Place(a.To or a.Node)
		and id == BoardingSim.Place(b.To or b.Node)
end

-- A frame beside the middle of a node's cell, set down on the slope if the cell lies on one
function BoardingPlaces.Settle(host: Model, node: number, frame: CFrame, scale: number): CFrame
	local spot = BoardingPlaces.Spot(node)
	local part = if spot.Slope then BoardingPlaces.Part(host, spot.Part) else nil
	if spot.Slope == nil or part == nil then
		return frame
	end
	local at = part.CFrame:PointToObjectSpace(frame.Position) / scale
	local ground = Grid.Ground(spot.Slope, at.X, at.Z)
	return frame + part.CFrame.UpVector * ((ground - at.Y) * scale)
end

-- A point of the body, in body units from the middle of a part.
function BoardingPlaces.On(host: Model, name: string, at: Vector3): CFrame?
	local part = BoardingPlaces.Part(host, name)
	return if part then part.CFrame * CFrame.new(at * Body.Scale(host)) else nil
end

return BoardingPlaces
