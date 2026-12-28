--!strict
-- The field of a raid, drawn on this machine (CARAVANS.md): the road through its middle, the wagons with their oxen, and what falls
-- off them. The core says where each wagon is. One drawer for one raid.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Battlefield = require(Shared.World.Battlefield)
local CaravansConfig = require(Shared.Config.Modes.Caravans)
local Models = require(Shared.Models)

local Ui = script.Parent.Parent.Parent:WaitForChild("Ui")
local Settings = require(Ui.Settings)
local Theme = require(Ui.Theme)

-- What the server says of the raid (Info.Raid in server/Modes/Caravans)
export type Rolling = { Id: number, Body: number?, Gold: number }
export type Sack = { Id: number, X: number, Z: number, Gold: number }

local LOOK = CaravansConfig.Look
local SET = "WorldTrade"
local SCALE = LOOK.Scale
local WHEEL = 0.85 * SCALE -- radius
local HIDDEN = CFrame.new(0, -500, 0)
local EARTH, RUT = Color3.fromRGB(226, 200, 150), Color3.fromRGB(186, 160, 116)
local THICK = 1 -- of the road, nearly all of it under the grass
local SOUTH = CFrame.Angles(0, math.pi, 0) -- the way they go
local JUTE, GOLD = Color3.fromRGB(224, 190, 132), Color3.fromRGB(246, 184, 62)

type Piece = { Name: string, At: Vector3, Rolls: boolean?, Walks: number?, Dyed: boolean?, Extra: boolean? }
-- At: right, up, ahead (minus) of the wagon's middle
local PIECES: { Piece } = {
	{ Name = "Wagon", At = Vector3.zero },
	{ Name = "Cover", At = Vector3.zero },
	{ Name = "Wheels", At = Vector3.new(0, 0.85, -1.6), Rolls = true },
	{ Name = "Wheels", At = Vector3.new(0, 0.85, 1.6), Rolls = true },
	{ Name = "Ox", At = Vector3.new(-0.95, 0, -4.6), Walks = 0 },
	{ Name = "Ox", At = Vector3.new(0.95, 0, -4.6), Walks = 2 },
	{ Name = "Pole", At = Vector3.new(0, 1.4, 2.6) },
	{ Name = "Pennant", At = Vector3.new(0, 5.6, 2.6), Dyed = true },
	{ Name = "Guard", At = Vector3.new(2.2, 0, -2), Walks = 1, Extra = true },
}

type Bit = { Part: BasePart, Offset: CFrame, Middle: CFrame, Piece: Piece }
type Wagon = { Folder: Folder, Parts: { Bit }, Rolled: number, At: Vector3? }

local function newWagon(parent: Instance, color: Color3): Wagon
	local folder = Instance.new("Folder")
	folder.Name = "WarWagon"
	local low = Settings.Level() == "Low"
	local parts: { Bit } = {}
	for _, piece in PIECES do
		if piece.Extra and low then
			continue
		end
		local part = Models.Place(folder, SET, piece.Name, HIDDEN, SCALE, {
			Shadow = not low and (piece.Name == "Cover" or piece.Name == "Ox"),
			Tint = if piece.Dyed then color else nil,
		})
		table.insert(parts, {
			Part = part,
			Offset = CFrame.new(piece.At * SCALE),
			Middle = CFrame.new(Models.Data(SET, piece.Name).At * SCALE),
			Piece = piece,
		})
	end
	folder.Parent = parent
	return { Folder = folder, Parts = parts, Rolled = 0, At = nil }
end

-- Flat over the level ground, then in pieces up and down with the land
local function newRoad(parent: Instance, field: Battlefield.Field, isLow: boolean)
	local road = LOOK.Road
	local function slab(x: number, from: number, to: number, wide: number, lift: number, color: Color3)
		local a = Vector3.new(field.X + x, field.HeightAt(field.X + x, field.Z + from), field.Z + from)
		local b = Vector3.new(field.X + x, field.HeightAt(field.X + x, field.Z + to), field.Z + to)
		local part = Instance.new("Part")
		part.Name = "Road"
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.Material, part.Color = Enum.Material.Ground, color
		part.Size = Vector3.new(wide, THICK, (b - a).Magnitude + 1)
		part.CFrame = CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, lift - THICK / 2, 0)
		part.Parent = parent
	end
	local flat = CaravansConfig.Raid.Flat
	slab(0, -flat, flat, road.Wide, 0.25, EARTH)
	local out = if isLow then flat + road.Step * 2 else road.Out
	for from = flat, out - road.Step, road.Step do
		slab(0, from, from + road.Step, road.Wide, 0.25, EARTH)
		slab(0, -from - road.Step, -from, road.Wide, 0.25, EARTH)
	end
	if not isLow then
		for _, side in { -1, 1 } do
			slab(side * SCALE * 1.4, -flat, flat, road.Rut, 0.32, RUT)
		end
	end
end

local function newSack(parent: Instance, field: Battlefield.Field, sack: Sack): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Sack"
	local x, z = field.X + sack.X, field.Z + sack.Z
	local ground = Vector3.new(x, field.HeightAt(x, z), z)
	local function lump(size: Vector3, at: Vector3, color: Color3, material: Enum.Material): Part
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Ball
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
		part.Material, part.Color, part.Size = material, color, size * LOOK.Sack
		part.CFrame = CFrame.new(ground + at * LOOK.Sack)
		part.Parent = folder
		return part
	end
	lump(Vector3.one * 4.4, Vector3.new(0, 1.6, 0), JUTE, Enum.Material.SmoothPlastic)
	local coins = lump(Vector3.one * 2.4, Vector3.new(0, 3.6, 0), GOLD, Enum.Material.Metal)
	-- What it is worth, to be seen from the golem's height
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(110, 26)
	gui.StudsOffsetWorldSpace = Vector3.new(0, 9, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = LOOK.SignWithin
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Theme.Heading
	label.TextSize = 18
	label.TextColor3 = GOLD
	label.Text = `{sack.Gold} gold`
	label.Parent = gui
	local edge = Instance.new("UIStroke")
	edge.Color, edge.Thickness = Theme.Shade, 2
	edge.Parent = label
	gui.Parent = coins
	folder.Parent = parent
	return folder
end

local Wagons = {}

-- `bodyAt` is the core's: where a body is drawn now
function Wagons.new(parent: Instance, field: Battlefield.Field, bodyAt: (number) -> CFrame?, color: Color3)
	local drawer = {}
	local folder = Instance.new("Folder")
	folder.Name = "Raid"
	folder.Parent = parent
	local road = Instance.new("Folder")
	road.Name = "TheRoad"
	road.Parent = folder
	newRoad(road, field, Settings.Level() == "Low")
	local rolling: { Rolling } = {}
	local wagons: { [number]: Wagon } = {}
	local sacks: { [number]: Folder } = {}

	-- What the server says now
	function drawer.Update(now: { Rolling }, lying: { Sack })
		rolling = now
		local seen: { [number]: boolean } = {}
		for _, one in now do
			seen[one.Id] = true
			wagons[one.Id] = wagons[one.Id] or newWagon(folder, color)
		end
		for id in table.clone(wagons) do
			if not seen[id] then
				wagons[id].Folder:Destroy()
				wagons[id] = nil
			end
		end
		table.clear(seen)
		for _, sack in lying do
			seen[sack.Id] = true
			sacks[sack.Id] = sacks[sack.Id] or newSack(folder, field, sack)
		end
		for id in table.clone(sacks) do
			if not seen[id] then
				sacks[id]:Destroy()
				sacks[id] = nil
			end
		end
	end

	local parts: { BasePart } = {}
	local frames: { CFrame } = {}

	-- Every frame
	function drawer.Step()
		table.clear(parts)
		table.clear(frames)
		local clock = os.clock()
		for index, one in rolling do
			local wagon = wagons[one.Id]
			local body = if one.Body then bodyAt(one.Body) else nil
			if wagon == nil or body == nil then
				continue
			end
			local at = Vector3.new(body.X, field.HeightAt(body.X, body.Z), body.Z)
			local frame = CFrame.new(at) * SOUTH
			local moved = if wagon.At then (at - wagon.At).Magnitude else 0
			wagon.At = at
			wagon.Rolled += moved
			local isWalking = moved > 0.005
			for _, part in wagon.Parts do
				local place = frame * part.Offset
				local walks = part.Piece.Walks
				if part.Piece.Rolls then
					place *= CFrame.Angles(-wagon.Rolled / WHEEL, 0, 0)
				elseif walks and isWalking then
					local step = clock * 5 + walks + index
					place *= CFrame.new(0, math.abs(math.sin(step)) * 0.16, 0) * CFrame.Angles(
						0,
						0,
						math.sin(step) * 0.03
					)
				end
				table.insert(parts, part.Part)
				table.insert(frames, place * part.Middle)
			end
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end

	-- When the meshes come in or the picture quality changes: all of them anew
	function drawer.Redraw()
		road:ClearAllChildren()
		newRoad(road, field, Settings.Level() == "Low")
		for id, wagon in wagons do
			wagon.Folder:Destroy()
			wagons[id] = newWagon(folder, color)
		end
	end

	function drawer.Destroy()
		folder:Destroy()
	end

	return drawer
end

return Wagons
