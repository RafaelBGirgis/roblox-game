--!strict
-- How the golem's stone draws back from the caves in arms, legs and skull, and grows over them again: the ChestDoor idea for
-- stones that also make up the other side of the limb. Which stones are in the way, what stays of them, and which neighbours have to
-- make room is worked out by Grid.Hides, Grid.Cut and GridConfig.Shells.
--
-- GolemController keeps one of these for each cave and golem:
--     local doors = LimbDoors.new(host, "LeftArm", scale)   when it starts to open; nil while the shell is arriving
--     LimbDoors.Set(doors, scale, open, seated)             0 shut .. 1 open; only sizes and welds change. The body's own
--                                                           stones fade only while he sits: standing, he is looked at
--     LimbDoors.Destroy(doors)                              once it is shut: everything is as Golem.Dress made it
-- It may only open while the cave is drawn (CityRenderer.DoorGoal), because the ring of stone round it belongs to the cave.
-- Make a new one when the shell was replaced (LimbDoors.Holds is false then).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Golem = require(Shared.Golem)
local GolemConfig = require(Shared.Config.GolemConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)

type GridId = GridConfig.GridId
type Stone = {
	Part: BasePart,
	Weld: Weld,
	ShutAt: CFrame,
	ShutSize: Vector3,
	OpenAt: CFrame,
	OpenSize: Vector3,
	Gone: boolean, -- out of sight once it is open
}
export type Doors = {
	Id: GridId,
	Shell: Instance,
	Stones: { Stone },
	Pieces: { Stone }, -- what stays of the stones on the other side
	Veiled: { BasePart }, -- stones of the chest's own doors: Golem.SetDoors sizes and places them, here they only fade
	Scale: number,
	Open: number,
	Veil: number, -- how far these doors fade the veiled stones
}

local LimbDoors = {}

-- Several caves can lie behind the same stone: it fades as far as the most open of them asks for. Each notes its wish on it
local function veil(doors: Doors, share: number)
	doors.Veil = share
	for _, part in doors.Veiled do
		part:SetAttribute("Veil" .. doors.Id, if share > 0 then share else nil)
		local most = 0
		for id in GridConfig.Shells do
			local asked = part:GetAttribute("Veil" .. id)
			if typeof(asked) == "number" then
				most = math.max(most, asked)
			end
		end
		part.LocalTransparencyModifier = most
	end
end

local SHRUNK = 0.15 -- of its size, when a stone is about to vanish

local function scaled(at: CFrame, scale: number): CFrame
	return at.Rotation + at.Position * scale
end

local function shapeOf(part: BasePart): string
	if part:FindFirstChildOfClass("SpecialMesh") then
		return "Blob"
	elseif part:IsA("Part") then
		return if part.Shape == Enum.PartType.Cylinder
			then "Cylinder"
			elseif part.Shape == Enum.PartType.Ball then "Ball"
			else "Block"
	end
	return "Wedge"
end

-- The part that holds a grid or a stone, and where the R15 part of that name would be from its centre
local function carrierOf(host: Instance, name: string): (BasePart?, CFrame)
	local part = host:FindFirstChild(name)
	if part and part:IsA("BasePart") then
		return part, CFrame.identity
	end
	local side = if string.sub(name, 1, 4) == "Left" then "Left" else "Right"
	local limb = if string.find(name, "Arm") or string.find(name, "Hand")
		then side .. "Arm"
		elseif string.find(name, "Leg") or string.find(name, "Foot") then side .. "Leg"
		else nil
	local whole = if limb then host:FindFirstChild(limb) else nil
	if limb and whole and whole:IsA("BasePart") then
		return whole, Golem.InLimb(limb, name)
	end
	return nil, CFrame.identity
end

function LimbDoors.new(host: Instance, id: GridId, scale: number): Doors?
	local shell = host:FindFirstChild(Golem.Folder)
	local config = GridConfig.Shells[id]
	local carrier, limb = carrierOf(host, GridConfig.Grids[id].BodyPart)
	if shell == nil or config == nil or carrier == nil then
		return nil
	end
	local doors: Doors =
		{ Id = id, Shell = shell, Stones = {}, Pieces = {}, Veiled = {}, Scale = scale, Open = 0, Veil = 0 }
	local kind = host:GetAttribute("GolemKind")
	local side = if string.sub(id, 1, 4) == "Left" then "Left" else "Right"
	local low, high = Grid.Room(id)
	local middle = (low + high) / 2

	for _, part in shell:GetChildren() do
		local weld = part:FindFirstChild("Hold")
		if not (part:IsA("BasePart") and weld and weld:IsA("Weld") and weld.Part0) then
			continue
		end
		local holder = weld.Part0 :: BasePart
		local at, size = weld.C0.Rotation + weld.C0.Position / scale, part.Size / scale
		if part:GetAttribute(Golem.Sculpted) then
			-- A sculpted limb has its cave already; the lid goes, and what hangs between it and the camera
			if part:GetAttribute(Golem.Lid) == id then
				local rest = Vector3.new(if side == "Left" then low.X else high.X, middle.Y, middle.Z)
				table.insert(doors.Stones, {
					Part = part,
					Weld = weld,
					ShutAt = at,
					ShutSize = size,
					OpenAt = limb * CFrame.new(rest),
					OpenSize = size * SHRUNK,
					Gone = true,
				})
			end
			for _, name in GolemConfig.SculptedVeils[id] or {} do
				if string.sub(part.Name, 1, #name) == name then
					table.insert(doors.Veiled, part)
				end
			end
			continue
		end
		if holder == carrier then
			local inLimb = limb:Inverse() * at
			if Grid.Hides(id, inLimb, size) then
				-- It shrinks to the side of the opening it is nearest to
				local aside = if inLimb.Position.X < middle.X then low.X else high.X
				local rest = Vector3.new(aside, math.clamp(inLimb.Position.Y, low.Y, high.Y), middle.Z)
				table.insert(doors.Stones, {
					Part = part,
					Weld = weld,
					ShutAt = at,
					ShutSize = size,
					OpenAt = limb * (inLimb.Rotation + rest),
					OpenSize = size * SHRUNK,
					Gone = true,
				})
				for _, piece in Grid.Cut(id, inLimb, size, shapeOf(part)) do
					local stay = Instance.new("Part")
					stay.Name = "Piece"
					stay.Color, stay.Material = part.Color, part.Material
					stay.TopSurface, stay.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
					stay.CanCollide, stay.CanQuery, stay.CanTouch = false, false, false
					stay.Massless = true
					stay.RootPriority = -127
					stay.CastShadow = part.CastShadow
					stay.Size = piece.Size * scale
					local place = limb * piece.At
					stay.CFrame = carrier.CFrame * scaled(place, scale)
					local hold = Instance.new("Weld")
					hold.Name = "Hold"
					hold.C0 = scaled(place, scale)
					hold.Part0, hold.Part1 = carrier, stay
					hold.Parent = stay
					stay.Parent = shell
					table.insert(doors.Pieces, {
						Part = stay,
						Weld = hold,
						ShutAt = place,
						ShutSize = piece.Size,
						OpenAt = place,
						OpenSize = piece.Size,
						Gone = false,
					})
				end
			end
			continue
		end
		local waits = part:GetAttribute("OpenAt")
		if waits then
			-- A stone of the chest's doors: the one that stays low on this side lies before a leg's opening
			local laid = typeof(waits) == "CFrame" and waits.Position.Y < 0 and part:GetAttribute("OpenGone") ~= true
			if config.Door and laid and string.sub(part.Name, -#side) == side then
				table.insert(doors.Veiled, part)
			end
			continue
		end
		-- Neighbours that would reach into the room
		for _, move in config.Moves do
			if move.Kind and move.Kind ~= kind then
				continue
			end
			local paired = move.On ~= "UpperTorso"
			local name = if paired then move.Name .. side else move.Name
			local on, offset = carrierOf(host, if paired then (move.On:gsub("Right", side)) else move.On)
			if part.Name ~= name or on ~= holder then
				continue
			end
			local inPart = offset:Inverse() * at
			if move.From and (inPart.Position - move.From).Magnitude > 0.12 then
				continue
			end
			local to = move.At or inPart.Position
			if paired and side == "Left" and move.At then
				to = Vector3.new(-to.X, to.Y, to.Z)
			end
			table.insert(doors.Stones, {
				Part = part,
				Weld = weld,
				ShutAt = at,
				ShutSize = size,
				OpenAt = offset * (inPart.Rotation + to),
				OpenSize = move.Size or size * SHRUNK,
				Gone = move.Size == nil,
			})
			break
		end
	end
	return doors
end

-- Does it still belong to the shell this golem wears?
function LimbDoors.Holds(doors: Doors, host: Instance): boolean
	return doors.Shell.Parent == host
end

function LimbDoors.Set(doors: Doors, scale: number, open: number, seated: boolean)
	doors.Open = open
	for _, stone in doors.Stones do
		stone.Part.Transparency = if stone.Gone and open >= 1 then 1 else 0
		stone.Part.Size = stone.ShutSize:Lerp(stone.OpenSize, open) * scale
		stone.Weld.C0 = scaled(stone.ShutAt:Lerp(stone.OpenAt, open), scale)
	end
	local share = if seated or not doors.Shell:GetAttribute(Golem.Sculpted) then open else 0
	if share ~= doors.Veil then
		veil(doors, share)
	end
	if doors.Scale ~= scale then
		doors.Scale = scale
		for _, piece in doors.Pieces do
			piece.Part.Size = piece.ShutSize * scale
			piece.Weld.C0 = scaled(piece.ShutAt, scale)
		end
	end
end

function LimbDoors.Destroy(doors: Doors)
	if doors.Open > 0 then
		LimbDoors.Set(doors, doors.Scale, 0, false)
	end
	for _, piece in doors.Pieces do
		piece.Part:Destroy()
	end
	table.clear(doors.Pieces)
end

return table.freeze(LimbDoors)
