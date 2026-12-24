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

type Spot = { Part: string, At: Vector3, Front: number } -- Front: Z direction of a cave's open side, 0 on a deck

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
		spot = { Part = grid.BodyPart, At = at, Front = front }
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

-- A point of the body, in body units from the middle of a part.
function BoardingPlaces.On(host: Model, name: string, at: Vector3): CFrame?
	local part = BoardingPlaces.Part(host, name)
	return if part then part.CFrame * CFrame.new(at * Body.Scale(host)) else nil
end

return BoardingPlaces
