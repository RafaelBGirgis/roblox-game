--!strict
-- The war wagons and what falls off them, drawn on this machine (CARAVANS.md): the nearest first, and no more than the mode's
-- share of parts. The core says where each wagon is; here it gets its oxen, and turns with the road and the slope.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Caravans = require(Shared.Sim.War.Caravans)
local CaravansConfig = require(Shared.Config.Modes.Caravans)
local Land = require(Shared.World.Land)
local Models = require(Shared.Models)
local TradeRoute = require(Shared.World.TradeRoute)

local Ui = script.Parent.Parent.Parent:WaitForChild("Ui")
local Settings = require(Ui.Settings)
local Theme = require(Ui.Theme)

-- What the server says of the war (Info in server/Modes/Caravans)
export type Convoy = {
	Id: number,
	Side: number,
	Realm: string,
	Leg: Caravans.Leg,
	Studs: number,
	Held: boolean,
	Gold: number,
	Wagons: { { Id: number, Body: number? } },
}
export type Sack = { Id: number, X: number, Z: number, Gold: number, From: number }
export type Side = { Id: number, X: number, Z: number }

local LOOK = CaravansConfig.Look
local SET = "WorldTrade"
local SCALE = LOOK.Scale
local WHEEL = 0.85 * SCALE -- radius
local HALF = 3 * SCALE -- from a wagon's middle to where its height is measured, ahead and behind
local HIDDEN = CFrame.new(0, -500, 0)
local JUTE, GOLD = Color3.fromRGB(176, 142, 92), Color3.fromRGB(246, 184, 62)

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

local function newSack(parent: Instance, sack: Sack): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Sack"
	local ground = Vector3.new(sack.X, (Land.TravelAt(sack.X, sack.Z)), sack.Z)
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
	lump(Vector3.one * 4.4, Vector3.new(0, 1.6, 0), JUTE, Enum.Material.Fabric)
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

type Near = { Id: number, Far: number, Convoy: Convoy, Index: number, Body: number }

local Wagons = {}

-- `bodyAt` and `colorOf` are the core's: where a body is drawn now, and the colour of a side.
function Wagons.new(parent: Instance, bodyAt: (number) -> CFrame?, colorOf: (number) -> Color3)
	local drawer = {}
	local convoys: { Convoy } = {}
	local depots: { [number]: Side } = {}
	local wagons: { [number]: Wagon } = {}
	local sacks: { [number]: Folder } = {}
	local wanted: { [number]: { Convoy: Convoy, Index: number, Body: number } } = {}

	local function drop(id: number)
		wagons[id].Folder:Destroy()
		wagons[id] = nil
	end

	-- What the server says now
	function drawer.Update(sides: { Side }, now: { Convoy }, lying: { Sack })
		convoys = now
		table.clear(depots)
		for _, side in sides do
			depots[side.Id] = side
		end
		local seen: { [number]: boolean } = {}
		for index, sack in lying do
			if index > LOOK.Sacks then
				break
			end
			seen[sack.Id] = true
			sacks[sack.Id] = sacks[sack.Id] or newSack(parent, sack)
		end
		for id, folder in sacks do
			if not seen[id] then
				folder:Destroy()
				sacks[id] = nil
			end
		end
		drawer.Pick()
	end

	-- Which wagons are near enough to be drawn
	function drawer.Pick()
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		local near: { Near } = {}
		for _, convoy in convoys do
			for index, wagon in convoy.Wagons do
				local at = if wagon.Body then bodyAt(wagon.Body) else nil
				if at and wagon.Body then
					local far = (at.Position - eye).Magnitude
					if far < LOOK.Within then
						table.insert(
							near,
							{ Id = wagon.Id, Far = far, Convoy = convoy, Index = index, Body = wagon.Body }
						)
					end
				end
			end
		end
		table.sort(near, function(a: Near, b: Near): boolean
			return a.Far < b.Far
		end)
		table.clear(wanted)
		for index, one in near do
			if index > LOOK.Wagons[Settings.Level()] then
				break
			end
			wanted[one.Id] = { Convoy = one.Convoy, Index = one.Index, Body = one.Body }
		end
		for id in table.clone(wagons) do
			if wanted[id] == nil then
				drop(id)
			end
		end
		for id, one in wanted do
			wagons[id] = wagons[id] or newWagon(parent, colorOf(one.Convoy.Side))
		end
	end

	local parts: { BasePart } = {}
	local frames: { CFrame } = {}

	-- The way it looks: along its road, up and down with the ground
	local function frameOf(convoy: Convoy, index: number, at: Vector3): CFrame
		local depot = depots[convoy.Side]
		local dx, dz = 0, -1
		if depot then
			local route = Caravans.Route(depot.X, depot.Z, convoy.Realm)
			local studs = Caravans.StudsOf(convoy.Leg, convoy.Studs, index, route.Length)
			local _, _, x, z = TradeRoute.At(route, studs)
			local sign = if convoy.Leg == "Out" then -1 else 1
			if x * x + z * z > 0.01 then
				dx, dz = x * sign, z * sign
			end
		end
		local ahead = Vector3.new(dx, 0, dz).Unit * HALF
		local front, back = at + ahead, at - ahead
		front = Vector3.new(front.X, (Land.TravelAt(front.X, front.Z)), front.Z)
		back = Vector3.new(back.X, (Land.TravelAt(back.X, back.Z)), back.Z)
		local middle = (front + back) / 2
		return CFrame.lookAt(middle, middle + (front - back))
	end

	-- Every frame
	function drawer.Step(dt: number)
		table.clear(parts)
		table.clear(frames)
		local clock = os.clock()
		for id, wagon in wagons do
			local one = wanted[id]
			local body = if one then bodyAt(one.Body) else nil
			if body == nil then
				continue
			end
			local at = body.Position
			local goal = frameOf(one.Convoy, one.Index, at)
			local before = wagon.Parts[1].Part.CFrame * wagon.Parts[1].Middle:Inverse()
			-- Round a bend it turns, it does not snap
			local frame = if wagon.At
				then CFrame.new(goal.Position) * before.Rotation:Lerp(goal.Rotation, math.min(1, dt * 5))
				else goal
			local moved = if wagon.At then ((at - wagon.At) * Vector3.new(1, 0, 1)).Magnitude else 0
			wagon.At = at
			wagon.Rolled += moved
			local isWalking = moved > 0.02
			for _, part in wagon.Parts do
				local place = frame * part.Offset
				local walks = part.Piece.Walks
				if part.Piece.Rolls then
					place *= CFrame.Angles(-wagon.Rolled / WHEEL, 0, 0)
				elseif walks and isWalking then
					local step = clock * 7 + walks + one.Index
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
		for id in table.clone(wagons) do
			drop(id)
		end
		drawer.Pick()
	end

	return drawer
end

return Wagons
