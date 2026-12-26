--!strict
-- The tiny people of the kingdom. What they do shows how it is doing: goods in their colours go from the buildings that
-- make them to those that need them, workers work where work is done, homes send shoppers to the market, soldiers drill,
-- expeditions climb down a rope and come back with full packs. Clothes tell the rank. They run and tumble in a quake, wave,
-- cheer and dance as people of this golem always have. Where they walk and why is worked out in Walks.
--
-- Only people where the camera looks are there at all. Whoever goes out of sight, through a door or a tunnel, makes room for
-- somebody else. Near ones are drawn whole, the rest in one or two parts (CityPeopleConfig.Quality).
-- Purely for looks: nothing here is told to the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CityPeopleConfig = require(Shared.Config.CityPeopleConfig)
local Golem = require(Shared.Golem)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local Inside = require(Shared.Inside)
local KingdomTypes = require(Shared.KingdomTypes)
local LandStyle = require(Shared.Config.LandStyle)
local LinkConfig = require(Shared.Config.LinkConfig)
local ResidentConfig = require(Shared.Config.ResidentConfig)
local StyleConfig = require(Shared.Config.StyleConfig)
local WorldConfig = require(Shared.Config.WorldConfig)

local Kit = require(script.Parent.Parent.Town.Kit)
local Meshed = require(script.Parent.Models.Meshed)
local PeopleFigure = require(script.Parent.PeopleFigure)
local StreetProps = require(script.Parent.StreetProps)
local ThoughtBubbles = require(script.Parent.ThoughtBubbles)
local Links = require(script.Parent.Links)
local Walks = require(script.Parent.Walks)

type GridId = KingdomTypes.GridId
type KingdomEvent = KingdomTypes.KingdomEvent
type KingdomState = KingdomTypes.KingdomState
type Wear = PeopleFigure.Wear

type Role = "Rank" | "Child" | "Soldier" | "Traveller" | "Resident"
-- What follows somebody: a cart or a sheep
type Trail = { Figure: PeopleFigure.Figure, X: number, Y: number, Z: number, Lag: number, Yaw: number, Cart: boolean }

type Person = {
	Figure: PeopleFigure.Figure,
	Walker: Walks.Walker,
	Grid: GridId,
	Role: Role,
	Rank: string,
	Resident: string?, -- key of ResidentConfig
	Errand: Walks.Errand?,
	Phase: "Fetch" | "Bring" | "Home" | "Idle",
	Held: Walks.Spot?, -- the place kept for them
	Good: string?, -- in their arms
	Tool: string?, -- the act a tool in their hands is for
	WaitUntil: number, -- behind a door or in a tunnel
	Cross: { Link: string, Share: number }?, -- on a bridge or stairs to where their errand goes on
	Trails: { Trail },
	Seed: number,
	Size: number,
	Middle: number, -- units from the feet to the middle
	Yaw: number,
	ArmsUp: boolean,
	Meshed: boolean, -- drawn with the figure from Blender
	LastX: number,
	LastZ: number,
	PoseY: number, -- the last pose, so that whoever stands still costs nothing
	PoseTilt: number,
	Elapsed: number,
	Score: number, -- how far from where the camera looks
	Party: boolean,
}

type Mount = { Part: BasePart, Offset: CFrame? } -- Offset in body units

type Trip = { Place: Walks.Spot?, Grid: GridId, Hall: number, Back: boolean, Left: number, At: number, Good: string? }

type Crowd = {
	Host: Model,
	State: KingdomState,
	Mine: boolean,
	Town: Walks.Town,
	People: { Person },
	Mounts: { [GridId]: Mount },
	Weights: { [GridId]: number }, -- share of the people each district gets; those out of sight are not in it
	Counts: { [GridId]: number },
	Fresh: { [GridId]: number }, -- until when people there appear in the middle of what they do
	Scale: number,
	ScaledAt: number,
	Limit: number,
	Dirty: boolean, -- the state has changed
	Updated: number, -- when ways were worked out last
	Planned: number,
	PlanVersion: number,
	Sorted: number,
	PanicFrom: number,
	PanicUntil: number,
	WaveUntil: number,
	StillSince: number,
	Dance: string,
	Raining: boolean,
	Elapsed: number,
	Away: { [number]: boolean }, -- expeditions that are out
	Known: boolean, -- those have been read once
	Trips: { Trip },
	Over: { [string]: { At: number, Back: boolean } }, -- when somebody is sent over a link next, and from which end
	Rope: { Handle: Kit.Handle, Trip: Trip }?,
	Ladders: { [string]: { Handle: Kit.Handle, Level: number, Version: Walks.Ladder } },
	LadderVersion: number,
	Bubbles: { ThoughtBubbles.Bubble },
	BubblesAt: number,
	Parties: { [GridId]: { number } },
	Street: StreetProps.Street?, -- what stands about, on the player's own golem
	Focus: Vector3?, -- where the camera looks, in the world
}

local CityPeople = {}

local PEOPLE = CityPeopleConfig
local H = PEOPLE.Height
local CELL = GridConfig.Cell
local ARMS, LOAD = 4, 5 -- slots of a figure, after coat, head and hat
local LEG_L, LEG_R, ARM_L, ARM_R = 2, 3, 4, 6 -- slots of a figure from Blender, after the body
local LIMBS: { [string]: number } = { LegL = LEG_L, LegR = LEG_R, ArmL = ARM_L, ArmR = ARM_R }
local WHITE = Color3.new(1, 1, 1)
local at = Kit.At

local crowds: { [number]: Crowd } = {}
local quality: CityPeopleConfig.Quality = PEOPLE.Quality.High
local qualityName = "High"
local folder: Instance? = nil
local renderer: any = nil -- CityRenderer, if there is one: it knows which districts are drawn at all
local asked: GridId? = nil -- the district the player is building in
local random = Random.new()
local dice: Walks.Dice = random :: any
local frame = 0
local redress = false -- meshes have arrived: those who are drawn with plain parts get dressed again
local restock = false -- somebody has got or lost a part this frame, so the parts are shared out anew
local spares: { PeopleFigure.Figure } = {}

-- Clothes ---------------------------------------------------------------------------------------------------------

local function wear(shape: PeopleFigure.Shape, size: Vector3, place: CFrame, color: Color3, from: number): Wear
	return { Shape = shape, Size = size, At = place, Color = color, From = from }
end

local function pick(list: { any }): any
	return list[random:NextInteger(1, #list)]
end

-- One part each. `up` puts something so many body heights over the ground.
local function hatOf(hat: string, h: number, up: (number) -> CFrame, color: Color3): Wear
	if hat == "Straw" or hat == "Wide" then
		return PeopleFigure.Upright(h * 0.62, h * 0.1, up(0.95), color, 3)
	elseif hat == "Cap" then
		return wear("Ball", Vector3.one * h * 0.44, up(0.82) * at(0, 0, h * 0.04), color, 3)
	elseif hat == "Beret" then
		return PeopleFigure.Upright(h * 0.5, h * 0.13, up(0.95) * at(h * 0.04, 0, 0, 0, 0, -12), color, 3)
	elseif hat == "Crown" then
		return PeopleFigure.Upright(h * 0.36, h * 0.17, up(1), color, 3)
	elseif hat == "Tall" then
		return PeopleFigure.Upright(h * 0.36, h * 0.4, up(1.08), color, 3)
	elseif hat == "Flower" then
		return PeopleFigure.Upright(h * 0.6, h * 0.12, up(0.95) * at(0, 0, 0, 10), color, 3)
	end
	-- Hoods and helmets
	return wear("Ball", Vector3.one * h * 0.52, up(0.79) * at(0, 0, h * 0.07), color, 3)
end

-- The wears of a model from Blender, `size` body units to its unit, its ground `down` under the figure's middle.
local function meshWears(key: string, size: number, down: number, turn: CFrame, color: Color3): { [number]: Wear }?
	local pieces = Meshed.Pieces(key)
	if pieces == nil then
		return nil
	end
	local base = CFrame.new(0, -down, 0) * turn
	local wears: { [number]: Wear } = {}
	for index, made in PeopleFigure.FromMeshes(pieces, size, base, color) do
		local slot = if index == 1 then 1 else LIMBS[pieces[index].Piece.Name] or index
		if slot == ARM_L or slot == ARM_R then
			made.From = 3
		end
		wears[slot] = made
	end
	return wears
end

local function figureOf(person: Person, coat: Color3): (string, Color3)
	local figures = PEOPLE.Figures
	local dye = 1 + math.floor(Kit.Hash(person.Seed + 21) * 1000)
	local rank, share = person.Rank, PEOPLE.CoatTint
	if person.Role == "Soldier" then
		return PEOPLE.SoldierFigures[rank], WHITE
	elseif person.Role == "Traveller" then
		rank = "Traveller"
	elseif person.Role == "Resident" and person.Resident then
		local resident = ResidentConfig[person.Resident]
		rank = PEOPLE.ResidentFigures[resident.Hat] or rank
		share = PEOPLE.ResidentTint
	end
	local figure = figures[rank]
	local variant = if person.Role == "Child" then figure.Child else 1 + dye % figure.Grown
	return `{figure.Kind}{variant}`, WHITE:Lerp(coat, share)
end

local function dressMeshed(person: Person, coat: Color3): boolean
	local key, color = figureOf(person, coat)
	-- Children are modelled small already
	local size = if person.Role == "Child" then H else H * person.Size
	local wears = meshWears(key, size, person.Middle, CFrame.identity, color)
	if wears == nil or wears[LEG_L] == nil or wears[LEG_R] == nil or wears[ARM_L] == nil then
		return false
	end
	PeopleFigure.Dress(person.Figure, { wears[1], wears[LEG_L], wears[LEG_R], wears[ARM_L] })
	PeopleFigure.Give(person.Figure, ARM_R, wears[ARM_R])
	return true
end

local function dress(person: Person)
	local h = H * person.Size
	local middle = person.Middle
	local function up(y: number): CFrame
		return CFrame.new(0, h * y - middle, 0)
	end
	local clothes = PEOPLE.Clothes[person.Rank]
	local coat, trim, hat, hatColor = pick(clothes.Coats), clothes.Trim, clothes.Hat :: string, pick(clothes.Hats)
	local wide, long = clothes.Wide, clothes.Long
	if person.Role == "Soldier" then
		coat, trim, hat, hatColor = PEOPLE.Soldier.Coat, PEOPLE.Soldier.Trim, "Helmet", PEOPLE.Soldier.Hat
		wide, long = 0.42, 0.56
	elseif person.Role == "Resident" and person.Resident then
		local resident = ResidentConfig[person.Resident]
		coat = Color3.fromRGB(resident.Color[1], resident.Color[2], resident.Color[3])
		trim = coat:Lerp(WHITE, 0.3)
		hat = resident.Hat
		hatColor = if hat == "Wide"
			then StyleConfig.Straw
			elseif hat == "Crown" then Color3.fromRGB(255, 200, 60)
			elseif hat == "Flower" then Color3.fromRGB(255, 150, 190)
			elseif hat == "Tall" then coat:Lerp(StyleConfig.Dark, 0.65)
			else coat:Lerp(WHITE, 0.25)
		wide, long = 0.48, 0.6
	elseif person.Role == "Child" then
		coat = coat:Lerp(WHITE, 0.25)
	end
	person.ArmsUp = false
	person.Meshed = dressMeshed(person, coat)
	if person.Meshed then
		return
	end
	PeopleFigure.Give(person.Figure, ARM_R, nil)
	PeopleFigure.Dress(person.Figure, {
		PeopleFigure.Upright(h * wide, h * long, up(long / 2), coat, 1),
		wear("Ball", Vector3.one * h * 0.42, up(long + 0.16), pick(PEOPLE.Skins), 2),
		hatOf(hat, h, function(y: number): CFrame
			return up(y + long - 0.58)
		end, hatColor),
		wear("Block", Vector3.new(h * (wide + 0.32), h * 0.13, h * 0.14), up(0.46), trim, 3),
	})
end

-- What they carry, by what the good looks like. On a deck on the head, in a low tunnel in front.
local function loadOf(person: Person, good: string): Wear
	local h = H * person.Size
	local load = PEOPLE.Loads[good] or PEOPLE.Load
	local size = load.Size * h
	local color = GoodsConfig[good].Color
	local small = person.Role == "Rank" and person.Errand ~= nil and person.Errand.Kind == "Shop"
	if small then
		size *= 0.75
	end
	local place: CFrame
	if person.Role == "Traveller" then
		size *= 1.2
		place = CFrame.new(0, h * 0.5 - person.Middle, h * 0.26)
	elseif size.X > h * 0.8 then
		-- Long things on the shoulder
		place = CFrame.new(h * 0.24, h * 0.66 - person.Middle, 0) * CFrame.Angles(0, math.rad(90), 0)
	elseif person.Walker.Graph.Cave or small then
		place = CFrame.new(0, h * 0.42 - person.Middle, -h * 0.34)
	else
		place = CFrame.new(0, h * 1.02 + size.Y / 2 - person.Middle, 0)
	end
	return wear(load.Shape, size, place, color, 1)
end

local TOOLS: { [string]: { Size: Vector3, Color: Color3, From: number } } = {
	Hoe = { Size = Vector3.new(0.09, 0.95, 0.16), Color = Color3.fromRGB(150, 104, 62), From = 3 },
	Pick = { Size = Vector3.new(0.1, 0.85, 0.34), Color = Color3.fromRGB(112, 118, 132), From = 3 },
	Dig = { Size = Vector3.new(0.12, 0.95, 0.16), Color = Color3.fromRGB(150, 158, 172), From = 2 },
	Hammer = { Size = Vector3.new(0.16, 0.6, 0.26), Color = Color3.fromRGB(134, 86, 58), From = 3 },
	Fish = { Size = Vector3.new(0.06, 1.7, 0.06), Color = Color3.fromRGB(176, 120, 74), From = 2 },
	Water = { Size = Vector3.new(0.26, 0.28, 0.4), Color = Color3.fromRGB(92, 150, 190), From = 3 },
	Spear = { Size = Vector3.new(0.09, 1.7, 0.09), Color = Color3.fromRGB(190, 196, 208), From = 2 },
}

-- Fills their hands with what they need right now, and does nothing when it is there already.
local function equip(person: Person, tool: string?, good: string?)
	if person.Tool == tool and person.Good == good then
		return
	end
	person.Tool, person.Good = tool, good
	restock = true
	local h = H * person.Size
	if good then
		PeopleFigure.Give(person.Figure, LOAD, loadOf(person, good))
	elseif tool and not (person.Meshed and tool == "Spear" and person.Role == "Soldier") then
		local made = TOOLS[tool]
		local place = CFrame.new(h * 0.27, h * 0.5 - person.Middle, -h * 0.18)
		PeopleFigure.Give(person.Figure, LOAD, wear("Block", made.Size * h, place, made.Color, made.From))
	elseif person.Role == "Traveller" and not person.Meshed then
		local size = Vector3.new(0.4, 0.42, 0.24) * h
		local place = CFrame.new(0, h * 0.42 - person.Middle, h * 0.26)
		PeopleFigure.Give(person.Figure, LOAD, wear("Block", size, place, PEOPLE.Traveller.Pack, 2))
	else
		-- Nothing to carry, or a figure from Blender, which has its weapon or its pack already
		PeopleFigure.Give(person.Figure, LOAD, nil)
	end
end

local WOOD, WHEEL = Color3.fromRGB(176, 120, 74), Color3.fromRGB(96, 62, 48)
local WOOL, FACE = Color3.fromRGB(250, 246, 236), Color3.fromRGB(70, 58, 60)

-- Kingdoms are drawn on stages that come and go (HERO.md): never without caverns, see Inside.On
local STAGED = GridConfig.Caverns

local function newFigure(): PeopleFigure.Figure
	return table.remove(spares) or PeopleFigure.New()
end

local function dropFigure(figure: PeopleFigure.Figure)
	PeopleFigure.Hide(figure)
	if #spares < 40 then
		local sign = figure.Slots[1] and figure.Slots[1].Part:FindFirstChild("Name")
		if sign then
			sign:Destroy()
		end
		PeopleFigure.Give(figure, LOAD, nil)
		PeopleFigure.Give(figure, ARM_R, nil)
		table.insert(spares, figure)
	else
		PeopleFigure.Destroy(figure)
	end
end

local function dropTrails(person: Person)
	for _, trail in person.Trails do
		dropFigure(trail.Figure)
	end
	table.clear(person.Trails)
end

local function addTrail(person: Person, cart: boolean, good: string?)
	local figure = newFigure()
	local h = H
	local cartWears = if cart then meshWears("Cart_1_1", h, h * 0.45, CFrame.Angles(0, math.pi / 2, 0), WHITE) else nil
	local sheep = PEOPLE.Figures.Sheep
	local sheepWears = if cart
		then nil
		else meshWears(`{sheep.Kind}{random:NextInteger(1, sheep.Grown)}`, h, h * 0.37, CFrame.identity, WHITE)
	if cartWears then
		local color = GoodsConfig[good or "Wood"].Color
		local load = wear("Block", Vector3.new(0.32, 0.24, 0.46) * h, CFrame.new(0, h * 0.02, h * 0.05), color, 1)
		PeopleFigure.Dress(figure, { cartWears[1], load })
	elseif sheepWears then
		PeopleFigure.Dress(figure, { sheepWears[1], sheepWears[2] })
	elseif cart then
		local load = Vector3.new(0.5, 0.34, 0.66) * h
		PeopleFigure.Dress(figure, {
			wear("Block", Vector3.new(h * 0.62, h * 0.14, h * 0.95), CFrame.new(0, -h * 0.1, 0), WOOD, 1),
			wear("Block", load, CFrame.new(0, h * 0.14, h * 0.04), GoodsConfig[good or "Wood"].Color, 1),
			-- One axle with both wheels
			wear("Cylinder", Vector3.new(h * 0.78, h * 0.42, h * 0.42), CFrame.new(0, -h * 0.24, h * 0.08), WHEEL, 3),
			wear("Block", Vector3.new(h * 0.08, h * 0.06, h * 0.6), CFrame.new(0, -h * 0.06, -h * 0.7), WOOD, 3),
		})
	else
		PeopleFigure.Dress(figure, {
			wear("Ball", Vector3.one * h * 0.5, CFrame.new(0, h * 0.04, 0), WOOL, 1),
			wear("Ball", Vector3.one * h * 0.24, CFrame.new(0, h * 0.12, -h * 0.27), FACE, 2),
			PeopleFigure.Upright(h * 0.3, h * 0.24, CFrame.new(0, -h * 0.25, 0), FACE, 3),
		})
	end
	if STAGED then
		-- A figure out of the box still hangs on what it rode last, which may be a stage that is gone
		local owner = person.Figure
		PeopleFigure.Ride(figure, owner.Body, owner.Offset, owner.Scale, owner.Folder)
	end
	local w = person.Walker
	table.insert(person.Trails, {
		Figure = figure,
		X = w.X,
		Y = w.Y,
		Z = w.Z,
		Lag = if cart then PEOPLE.CartLag else PEOPLE.SheepLag,
		Yaw = 0,
		Cart = cart,
	})
end

-- Shown by the engine only while the camera is near
local function addName(person: Person, scale: number)
	local id = person.Resident
	if id == nil then
		return
	end
	local resident = ResidentConfig[id]
	local sign = Instance.new("BillboardGui")
	sign.Name = "Name"
	sign.Size = UDim2.fromOffset(120, 18)
	-- At three heights, so that names in a crowd stay readable
	sign.StudsOffsetWorldSpace = Vector3.new(0, (H * 1.5 + resident.Order % 3 * 0.03) * scale, 0)
	sign.MaxDistance = PEOPLE.NameWithin * scale
	sign.LightInfluence = 0
	sign.ResetOnSpawn = false
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Heavy)
	label.TextSize = 15
	label.Text = resident.Name
	label.TextColor3 = Color3.fromRGB(resident.Color[1], resident.Color[2], resident.Color[3]):Lerp(WHITE, 0.72)
	label.TextStrokeColor3 = StyleConfig.Dark
	label.TextStrokeTransparency = 0
	label.Parent = sign
	sign.Parent = person.Figure.Slots[1].Part
end

-- The golem -------------------------------------------------------------------------------------------------------

-- The part a district rides on. Golems without a player have one part for a whole limb.
-- A cavern and its storeys are only on the hero's stage: on a body nobody is in them.
local function mountOf(host: Instance, id: GridId): Mount?
	local held = GridConfig.Grids[id].BodyPart
	if Inside.IsStaged(id) then
		if host:GetAttribute("Stage") ~= true then
			return nil
		end
		held = Inside.Carrier(id)
	end
	local part = host:FindFirstChild(held)
	if part and part:IsA("BasePart") then
		return { Part = part }
	end
	local side = if string.sub(held, 1, 4) == "Left" then "Left" else "Right"
	local limb = if string.find(held, "Arm")
		then side .. "Arm"
		elseif string.find(held, "Leg") then side .. "Leg"
		else nil
	local whole = if limb then host:FindFirstChild(limb) else nil
	if limb and whole and whole:IsA("BasePart") then
		return { Part = whole, Offset = Golem.InLimb(limb, held) }
	end
	return nil
end

local function scaled(place: CFrame, scale: number): CFrame
	return place.Rotation + place.Position * scale
end

local function ride(crowd: Crowd, figure: PeopleFigure.Figure, id: GridId)
	local mount = crowd.Mounts[id]
	if mount then
		local offset = if mount.Offset then scaled(mount.Offset, crowd.Scale) else nil
		PeopleFigure.Ride(figure, mount.Part, offset, crowd.Scale, folder)
	end
end

-- Carts and sheep go where the one goes who leads them
local function rideTrails(person: Person)
	if STAGED then
		local owner = person.Figure
		for _, trail in person.Trails do
			PeopleFigure.Ride(trail.Figure, owner.Body, owner.Offset, owner.Scale, owner.Folder)
		end
	end
end

local function scaleOf(host: Instance): number
	local scale = host:GetAttribute("BodyScale")
	return if type(scale) == "number" and scale > 0 then scale else 1
end

-- The middle of a district and the way it is open to, for the camera
local MIDDLES: { [GridId]: { At: Vector3, Out: Vector3, Size: number } } = {}
for id, config in GridConfig.Grids do
	local first, last = Grid.Place(id, 1), Grid.Place(id, config.Columns * config.Rows)
	MIDDLES[id] = {
		At = (first + last) / 2,
		Out = if Inside.IsStaged(id) or (config.Kind == "Deck" and config.Shelf == nil)
			then Vector3.yAxis
			elseif config.Shelf then Vector3.new(0, 0.7, 0.7)
			else Vector3.new(0, 0, if config.Faces == "Back" then 1 else -1),
		Size = math.max(config.Columns, config.Rows) * CELL / 2,
	}
end

-- Where the camera looks: shares of the people for each district in sight.
local function lookAround(crowd: Crowd, camera: Camera?, now: number)
	local before = crowd.Weights
	local weights: { [GridId]: number } = {}
	local total = 0
	local door = crowd.Host:GetAttribute("ChestDoor")
	local bestWeight, focus = 0, nil :: Vector3?
	for id in crowd.Town.Graphs do
		local mount = mountOf(crowd.Host, id)
		if mount == nil then
			crowd.Mounts[id] = nil
			continue
		end
		crowd.Mounts[id] = mount
		if renderer and renderer.IsSeen and not renderer.IsSeen(crowd.Host, id) then
			continue
		end
		if id == "Chest" and type(door) == "number" and door < 5 then
			continue
		end
		local weight = 1
		local place = mount.Part.CFrame
		if mount.Offset then
			place *= scaled(mount.Offset, crowd.Scale)
		end
		local middle = MIDDLES[id]
		local world = place:PointToWorldSpace(middle.At * crowd.Scale)
		if camera then
			local eye = camera.CFrame.Position
			local offset = world - eye
			local distance = math.max(0.01, offset.Magnitude)
			-- On the hero's stage (HERO.md) the camera stands in the district itself, behind its middle as often as before it
			local within = crowd.Host:GetAttribute("Stage") == true and distance < middle.Size * crowd.Scale * 1.5
			local facing = if within then 1 else -offset:Dot((place:VectorToWorldSpace(middle.Out))) / distance
			local slack = if before[id] then 0.05 else 0
			if facing < (if GridConfig.Grids[id].Kind == "Cave" then 0.12 else -0.1) - slack then
				continue
			end
			-- As much as it fills of the picture, seen from its open side; less towards the rim
			local share = math.min(1, middle.Size * crowd.Scale / distance)
			local off = math.acos(math.clamp(offset:Dot(camera.CFrame.LookVector) / distance, -1, 1))
			local beyond = off - math.asin(share) * 0.7
			if beyond > PEOPLE.ViewAngle * (1 + slack) and not within then
				continue
			end
			local rim = math.max(0, off / PEOPLE.ViewAngle)
			weight = (share * share * math.max(0.1, facing) / (0.25 + rim * rim)) ^ PEOPLE.FocusPower
		end
		if id == asked and crowd.Mine then
			weight *= 6
		end
		weights[id] = weight
		total += weight
		if weight > bestWeight then
			bestWeight, focus = weight, world
		end
	end
	for id, weight in weights do
		if weight / total < PEOPLE.CastShare then
			weights[id] = nil
		else
			weights[id] = weight / total
			if before[id] == nil then
				crowd.Fresh[id] = now + 0.7
			end
		end
	end
	crowd.Weights = weights
	if camera and focus then
		-- The point in front of the camera as far away as the district it looks at
		local eye = camera.CFrame.Position
		focus = eye + camera.CFrame.LookVector * (focus - eye):Dot(camera.CFrame.LookVector)
	end
	crowd.Focus = focus
end

-- Coming and going ------------------------------------------------------------------------------------------------

local function letGo(person: Person)
	local held = person.Held
	if held then
		held.Busy = false
		person.Held = nil
	end
end

local SHARED_ACTS: { [string]: boolean } =
	{ Door = true, Way = true, Link = true, Rope = true, Idle = true, Heart = true, Party = true }

local function hold(person: Person, spot: Walks.Spot)
	letGo(person)
	if not SHARED_ACTS[spot.Act] then
		spot.Busy = true
		person.Held = spot
	end
end

local function remove(crowd: Crowd, index: number)
	local person = crowd.People[index]
	letGo(person)
	dropTrails(person)
	dropFigure(person.Figure)
	crowd.Counts[person.Grid] = (crowd.Counts[person.Grid] or 1) - 1
	local last = #crowd.People
	crowd.People[index] = crowd.People[last]
	crowd.People[last] = nil
end

local function newPerson(crowd: Crowd, id: GridId, graph: Walks.Graph, role: Role, rank: string, name: string?): Person
	local size = if role == "Child"
		then PEOPLE.ChildSize
		elseif role == "Resident" then PEOPLE.ResidentSize
		else random:NextNumber(0.92, 1.06)
	local person: Person = {
		Figure = newFigure(),
		Walker = Walks.New(graph, graph.Ground[1], random:NextNumber()),
		Grid = id,
		Role = role,
		Rank = rank,
		Resident = name,
		Phase = "Idle",
		WaitUntil = 0,
		Trails = {},
		Seed = random:NextNumber() * 100,
		Size = size,
		Middle = H * size / 2,
		Yaw = 0,
		ArmsUp = false,
		Meshed = false,
		LastX = 0,
		LastZ = 0,
		PoseY = math.huge,
		PoseTilt = 0,
		Elapsed = 0,
		Score = math.huge,
		Party = false,
	}
	dress(person)
	ride(crowd, person.Figure, id)
	if name then
		addName(person, crowd.Scale)
	end
	table.insert(crowd.People, person)
	crowd.Counts[id] = (crowd.Counts[id] or 0) + 1
	return person
end

-- Pulls a cart, if the way is made for it
local function maybeCart(person: Person, errand: Walks.Errand)
	local graph = person.Walker.Graph
	if
		errand.Kind == "Carry"
		and not graph.Cave
		and errand.From
		and errand.Good
		and errand.To.Act ~= "Way"
		and errand.From.Act ~= "Way"
		and errand.To.Act ~= "Link"
		and errand.From.Act ~= "Link"
		and Kit.Hash(person.Seed * 3) < PEOPLE.CartShare
	then
		local level, long = Walks.Level(graph, errand.From.Cell, errand.To.Cell)
		if level and long >= PEOPLE.CartFrom then
			addTrail(person, true, errand.Good)
			equip(person, nil, nil)
		end
	end
end

-- Starts what an errand is about at its From, where they are out of sight
local function setOut(person: Person, errand: Walks.Errand, from: Walks.Spot)
	person.Errand, person.Phase, person.Party = errand, "Bring", false
	dropTrails(person)
	equip(person, nil, if person.Role == "Resident" then nil else errand.Good)
	hold(person, errand.To)
	Walks.Emerge(person.Walker, person.Walker.Graph, from, errand.To)
	person.LastX, person.LastZ = person.Walker.X, person.Walker.Z
	if errand.Kind == "Herd" then
		for _ = 1, PEOPLE.HerdSheep do
			addTrail(person, false)
		end
	end
	maybeCart(person, errand)
	if errand.Kind == "Child" then
		person.Walker.Hurry = PEOPLE.ChildHurry
	end
end

local function roleOf(kind: string): Role
	return if kind == "Child"
		then "Child"
		elseif kind == "Drill" or kind == "Guard" then "Soldier"
		elseif kind == "Depart" or kind == "Return" then "Traveller"
		else "Rank"
end

local function visitShare(crowd: Crowd, id: GridId): number
	return if crowd.Raining and GridConfig.Grids[id].Kind == "Deck" then PEOPLE.RainVisits else 1
end

-- Somebody new in a district, out of a door or a tunnel, or in the middle of it when nobody was looking before.
local function cast(crowd: Crowd, id: GridId, now: number): boolean
	local town = crowd.Town
	local graph = town.Graphs[id]
	if graph == nil or #graph.Ground == 0 or crowd.Mounts[id] == nil then
		return false
	end
	local fresh = now < (crowd.Fresh[id] or 0)
	local errand: Walks.Errand? = nil
	-- Soldiers first, as far as their share goes
	local soldiers = 0
	for _, person in crowd.People do
		soldiers += if person.Role == "Soldier" and person.Grid == id then 1 else 0
	end
	if soldiers < math.ceil(crowd.Limit * (crowd.Weights[id] or 0) * PEOPLE.DrillShare) then
		for _, post in town.Drills[id] or {} do
			if not post.To.Busy then
				errand = post
				break
			end
		end
	end
	for _ = 1, 4 do
		if errand then
			break
		end
		local kind = Walks.PickKind(town, id, visitShare(crowd, id), dice)
		local try = if kind then Walks.Pick(town, id, kind, dice) else nil
		if try and not try.To.Busy then
			errand = try
		end
	end
	if errand == nil then
		-- Nothing is built yet: they look around
		local person = newPerson(crowd, id, graph, "Rank", "Settlers")
		local cell = graph.Ground[random:NextInteger(1, #graph.Ground)]
		Walks.PutAt(person.Walker, graph, Walks.Around(person.Walker, cell, dice), now, dice)
		return true
	end
	local from = errand.From
	if from == nil then
		from = Walks.Entry(town, crowd.State, id, graph.Part[errand.To.Cell], dice)
	end
	local person = newPerson(crowd, id, graph, roleOf(errand.Kind), errand.Rank)
	local w = person.Walker
	if from then
		setOut(person, errand, from)
	else
		person.Errand, person.Phase = errand, "Bring"
		hold(person, errand.To)
	end
	if fresh or from == nil then
		if from == nil or (not SHARED_ACTS[errand.To.Act] and random:NextNumber() < 0.75) then
			Walks.PutAt(w, graph, errand.To, now, dice)
		else
			Walks.PutBetween(w, graph, from, errand.To, dice)
		end
		for _, trail in person.Trails do
			trail.X, trail.Y, trail.Z = w.X, w.Y, w.Z
		end
	end
	person.LastX, person.LastZ = w.X, w.Z
	return true
end

-- Off home, or through a tunnel: whoever gets there is gone.
local function goHome(crowd: Crowd, person: Person): boolean
	local w = person.Walker
	local errand = person.Errand
	local home = if errand
			and errand.From
			and (person.Phase == "Bring")
			and errand.From.Act == "Door"
		then errand.From
		else Walks.Entry(crowd.Town, crowd.State, person.Grid, w.Graph.Part[w.Cell], dice)
	if home == nil then
		return false
	end
	person.Phase = "Home"
	letGo(person)
	Walks.Send(w, home)
	return true
end

-- With a load of rubble away from the rock they were digging
local function haul(crowd: Crowd, person: Person): boolean
	dropTrails(person)
	person.Party = false
	if not goHome(crowd, person) then
		return false
	end
	equip(person, nil, PEOPLE.Rubble)
	return true
end

-- Something else to do from where they stand in sight.
local function anew(crowd: Crowd, person: Person)
	local w = person.Walker
	local graph = w.Graph
	letGo(person)
	person.Party = false
	equip(person, nil, nil)
	dropTrails(person)
	local part = graph.Part[w.Cell]
	if person.Role ~= "Resident" and random:NextNumber() < 0.4 and goHome(crowd, person) then
		person.Errand = nil
		return
	end
	for _ = 1, 4 do
		local kind = if person.Role == "Rank" and random:NextNumber() < 0.6 then "Carry" else "Visit"
		local errand = Walks.Pick(crowd.Town, person.Grid, kind, dice)
		if errand and not errand.To.Busy and graph.Part[errand.To.Cell] == part and errand.To ~= w.At then
			local from = errand.From
			if from == nil then
				person.Errand, person.Phase = errand, "Bring"
				hold(person, errand.To)
				Walks.Send(w, errand.To)
				return
			elseif from.Act == "Door" and errand.Rank == person.Rank then
				person.Errand, person.Phase = errand, "Fetch"
				Walks.Send(w, from)
				return
			end
		end
	end
	person.Errand, person.Phase = nil, "Idle"
	Walks.Stroll(w, dice)
end

-- They have arrived somewhere. Returns false when they are out of sight for good.
local function arrived(crowd: Crowd, person: Person, result: Walks.Result, now: number): boolean
	local w = person.Walker
	local errand = person.Errand
	if result == "Inside" then
		local onward = if errand and person.Phase == "Bring" then errand.Next else nil
		local link = w.At.Link
		if
			onward
			and (link or crowd.Weights[onward.Grid])
			and crowd.Town.Graphs[onward.Grid]
			and crowd.Mounts[onward.Grid]
		then
			if link then
				person.Cross = { Link = link, Share = 0 }
			else
				person.WaitUntil = now + PEOPLE.WaySeconds
			end
			return true
		elseif w.At.Act == "Link" then
			anew(crowd, person) -- the other side is gone: they turn round
			return true
		elseif person.Phase == "Fetch" or (person.Role == "Resident" and w.At.Act == "Door") then
			person.WaitUntil = w.Until
			return true
		end
		return false
	end
	if result == "Lost" then
		anew(crowd, person)
		return true
	end
	-- Done with something in sight
	if errand and errand.Kind == "Dig" and person.Phase == "Bring" then
		if haul(crowd, person) then
			return true
		end
	elseif errand then
		local kind = errand.Kind
		if kind == "Herd" or kind == "Work" or kind == "Drill" or kind == "Guard" then
			if kind == "Drill" or kind == "Guard" then
				-- Nobody leaves a post that is not relieved, but for a rest now and then
				if errand.From == nil or random:NextNumber() < 0.7 then
					w.Until = now + 20
					return true
				end
			end
			if goHome(crowd, person) then
				if kind ~= "Herd" then
					equip(person, if person.Role == "Soldier" then "Spear" else nil, nil)
				end
				return true
			end
		end
	end
	anew(crowd, person)
	return true
end

-- Out again after a while behind a door or in a tunnel
local function reappear(crowd: Crowd, person: Person)
	person.WaitUntil = 0
	local errand = person.Errand
	local w = person.Walker
	if errand and person.Phase == "Fetch" then
		setOut(person, errand, w.At)
		return
	end
	local onward = if errand then errand.Next else nil
	if onward and person.Phase == "Bring" and (w.At.Act == "Way" or w.At.Act == "Link") then
		local graph = crowd.Town.Graphs[onward.Grid]
		if graph and onward.From then
			crowd.Counts[person.Grid] -= 1
			crowd.Counts[onward.Grid] = (crowd.Counts[onward.Grid] or 0) + 1
			person.Grid = onward.Grid
			PeopleFigure.Hide(person.Figure)
			ride(crowd, person.Figure, onward.Grid)
			rideTrails(person)
			w.Graph = graph
			local good, role = person.Good, person.Role
			setOut(person, onward, onward.From)
			if good and role ~= "Resident" then
				person.Good = nil
				equip(person, nil, good) -- on the head or in front, as this place has it
			end
			return
		end
	end
	-- A named one steps out of the house again
	local graph = w.Graph
	local part = graph.Part[w.Cell]
	local visit = Walks.Pick(crowd.Town, person.Grid, "Visit", dice)
	if visit and not visit.To.Busy and graph.Part[visit.To.Cell] == part and visit.To ~= w.At then
		setOut(person, visit, w.At)
	else
		local from = w.At
		person.Errand, person.Phase = nil, "Idle"
		Walks.Emerge(w, graph, from, from)
		Walks.Stroll(w, dice)
	end
end

local function totalPeople(state: KingdomState): number
	local count = 0
	for _, people in state.People do
		count += people
	end
	return math.floor(count)
end

-- Named people first, then as many others as the town has and the picture can hold.
local function fill(crowd: Crowd, now: number)
	local limit = crowd.Limit
	local wanted = math.min(limit, math.max(PEOPLE.Least, math.ceil(totalPeople(crowd.State) / PEOPLE.PerVisible)))
	if limit <= 0 then
		wanted = 0
	end
	local count = #crowd.People
	if count > wanted then
		-- Fewer than before: the furthest go. What is in the hands of a player who drags the quality down goes at once
		for i = count, 1, -1 do
			if #crowd.People > wanted and crowd.People[i].Resident == nil then
				remove(crowd, i)
			end
		end
	end
	if crowd.Mine and limit > 0 then
		local present = 0
		for _, person in crowd.People do
			present += if person.Resident then 1 else 0
		end
		local names = crowd.State.Residents
		for i = 1, #names do
			if present >= quality.Residents then
				break
			end
			local name = names[(i + math.floor(now / 90)) % #names + 1]
			if ResidentConfig[name] == nil then
				continue
			end
			local here = false
			for _, person in crowd.People do
				here = here or person.Resident == name
			end
			if here then
				continue
			end
			-- Where the picture has most room for them
			local best: GridId? = nil
			local most = 0
			for id, weight in crowd.Weights do
				local graph = crowd.Town.Graphs[id]
				local room = weight / ((crowd.Counts[id] or 0) + 1) * (0.5 + Kit.Hash(#name + weight + i))
				if graph and #graph.Ground > 0 and crowd.Mounts[id] and room > most then
					best, most = id, room
				end
			end
			if best then
				local graph = crowd.Town.Graphs[best]
				local person = newPerson(crowd, best, graph, "Resident", "Settlers", name)
				local errand = Walks.Pick(crowd.Town, best, "Visit", dice)
				local cell = graph.Ground[random:NextInteger(1, #graph.Ground)]
				local to = if errand and not errand.To.Busy and errand.To.Act ~= "Door" then errand.To else nil
				local from = Walks.Entry(crowd.Town, crowd.State, best, graph.Part[if to then to.Cell else cell], dice)
				if from and now >= (crowd.Fresh[best] or 0) then
					local w = person.Walker
					Walks.Emerge(w, graph, from, to or Walks.Around(w, cell, dice))
					person.Errand, person.Phase = if to then errand else nil, if to then "Bring" else "Idle"
				else
					local w = person.Walker
					Walks.PutAt(w, graph, to or Walks.Around(w, cell, dice), now, dice)
				end
				if to then
					hold(person, to)
				end
				person.LastX, person.LastZ = person.Walker.X, person.Walker.Z
				present += 1
			end
			break -- one at a time
		end
	end
	local most = 0
	for id in crowd.Weights do
		if now < (crowd.Fresh[id] or 0) then
			most = PEOPLE.CastPerFrame * 6 -- a district that comes into sight is full of life at once
		end
	end
	for _ = 1, math.max(most, PEOPLE.CastPerFrame) do
		if #crowd.People >= wanted then
			break
		end
		local best: GridId? = nil
		local least = 0
		for id, weight in crowd.Weights do
			local graph = crowd.Town.Graphs[id]
			if graph and #graph.Ground > 0 and crowd.Mounts[id] then
				-- No crowd where there is hardly any ground
				local room = math.min(weight * wanted, math.max(PEOPLE.Least, #graph.Ground * PEOPLE.Crowded))
				local missing = (room - (crowd.Counts[id] or 0)) / (weight + 0.05)
				if missing > least then
					best, least = id, missing
				end
			end
		end
		if best == nil or not cast(crowd, best, now) then
			break
		end
	end
end

-- Expeditions -----------------------------------------------------------------------------------------------------

local function followTrips(crowd: Crowd, now: number)
	local state = crowd.State
	local hall: KingdomTypes.Building? = nil
	for _, building in state.Buildings do
		if building.Kind == "WayfarersHall" and Walks.Standing(building) then
			hall = hall or building
		end
	end
	local out: { [number]: boolean } = {}
	for _, expedition in state.Expeditions or {} do
		local away = expedition.Left > 0
		out[expedition.Id] = away
		local before = crowd.Away[expedition.Id]
		if crowd.Known and hall and before ~= away and (away or before) then
			local best, most = nil :: string?, 0
			for good, amount in expedition.Brings do
				if GoodsConfig[good] and amount > most then
					best, most = good, amount
				end
			end
			table.insert(crowd.Trips, {
				Grid = hall.Grid,
				Hall = hall.Id,
				Back = not away,
				Left = math.clamp(expedition.People, 1, PEOPLE.PartyMost),
				At = now,
				Good = best,
			})
		end
	end
	crowd.Away = out
	crowd.Known = true
end

local function runTrips(crowd: Crowd, now: number)
	for i = #crowd.Trips, 1, -1 do
		local trip = crowd.Trips[i]
		local graph = crowd.Town.Graphs[trip.Grid]
		local door = if graph then graph.Doors[trip.Hall] else nil
		if now < trip.At then
			continue
		elseif
			graph == nil
			or door == nil
			or trip.Left <= 0
			or crowd.Weights[trip.Grid] == nil
			or crowd.Mounts[trip.Grid] == nil
		then
			-- All on their way, or nobody is looking
			if trip.Left <= 0 or now - trip.At > 1 then
				table.remove(crowd.Trips, i)
			end
			continue
		end
		local exit = trip.Place or Walks.Exit(graph, door)
		if exit == nil then
			table.remove(crowd.Trips, i)
			continue
		end
		trip.Place = exit
		trip.Left -= 1
		trip.At = now + 1.3 -- one after the other
		local person = newPerson(crowd, trip.Grid, graph, "Traveller", "Settlers")
		local errand: Walks.Errand = {
			Kind = if trip.Back then "Return" else "Depart",
			Grid = trip.Grid,
			From = if trip.Back then exit else door,
			To = if trip.Back then door else exit,
			Good = if trip.Back then trip.Good else nil,
			Rank = "Settlers",
			Weight = 1,
		}
		setOut(person, errand, errand.From :: Walks.Spot)
		if not trip.Back then
			person.Tool = "none"
			equip(person, nil, nil) -- the pack
		end
	end
end

-- Ladders and ropes -----------------------------------------------------------------------------------------------

local LAND = StyleConfig.Land
local RUNG_EVERY = 0.034

local function ladderSketch(height: number, rope: boolean, key: number, level: number): Kit.Sketch
	local b = Kit.Sketch()
	local half = CELL * 0.36
	local tall = height + 0.02 -- something to hold on to when stepping off
	local rail = if rope then StyleConfig.Straw:Lerp(LAND.Wood, 0.45) else LAND.WoodLight
	if level <= 1 then
		b:Block(half * 1.7, tall, 0.008, at(0, tall / 2, 0), rail:Lerp(LAND.Wood, 0.3), { Level = 1 })
		return b
	end
	local thick = if rope then 0.005 else 0.007
	for _, side in { -1, 1 } do
		b:Block(thick, tall, thick, at(side * half, tall / 2, 0), rail, { Level = 1 })
	end
	local every = if level == 2 then RUNG_EVERY * 2 else RUNG_EVERY
	for i = 1, math.floor(height / every) do
		-- A little crooked, as somebody made them in a hurry
		local tilt = (Kit.Hash(key + i) - 0.5) * 9
		b:Block(half * 2 + 0.004, 0.006, 0.008, at(0, (i - 0.4) * every, -0.002, 0, 0, tilt), LAND.Path, { Level = 1 })
	end
	return b
end

local function ladderCost(height: number, level: number): number
	if level <= 1 then
		return 1
	end
	return 2 + math.floor(height / (if level == 2 then RUNG_EVERY * 2 else RUNG_EVERY))
end

local function buildOn(crowd: Crowd, id: GridId, sketch: Kit.Sketch, name: string, origin: CFrame): Kit.Handle?
	local mount = crowd.Mounts[id]
	if mount == nil then
		return nil
	end
	local place = if mount.Offset then mount.Offset * origin else origin
	local handle = Kit.Build(sketch, name, crowd.Scale, place, mount.Part)
	for _, item in handle.Items do
		item.Part.CastShadow = false
	end
	handle.Model.Parent = folder
	return handle
end

-- Every ladder in sight in at least one part, and the ones where the camera looks whole while the budget lasts
local function setLadders(crowd: Crowd)
	local wanted: { { Key: string, Grid: GridId, Ladder: Walks.Ladder, Weight: number, Level: number } } = {}
	for id, weight in crowd.Weights do
		local graph = crowd.Town.Graphs[id]
		for _, ladder in if graph then graph.Ladders else {} do
			table.insert(wanted, {
				Key = id .. ladder.Key,
				Grid = id,
				Ladder = ladder,
				Weight = weight + ladder.Key / 1e7,
				Level = 0,
			})
		end
	end
	table.sort(wanted, function(a: any, b: any): boolean
		return a.Weight > b.Weight
	end)
	local left = if crowd.Mine then quality.Ladders else 0
	for _, entry in wanted do
		if left >= 1 then
			entry.Level = 1
			left -= 1
		end
	end
	for level = 2, 3 do
		for _, entry in wanted do
			local more = ladderCost(entry.Ladder.Height, level) - ladderCost(entry.Ladder.Height, entry.Level)
			if entry.Level == level - 1 and more <= left then
				entry.Level = level
				left -= more
			end
		end
	end
	local keep: { [string]: boolean } = {}
	for _, entry in wanted do
		if entry.Level == 0 then
			continue
		end
		keep[entry.Key] = true
		local built = crowd.Ladders[entry.Key]
		if built and built.Level == entry.Level then
			continue
		elseif built then
			Kit.Destroy(built.Handle)
			crowd.Ladders[entry.Key] = nil
		end
		local ladder = entry.Ladder
		local handle = buildOn(
			crowd,
			entry.Grid,
			ladderSketch(ladder.Height, ladder.Rope, ladder.Key, entry.Level),
			"Ladder",
			CFrame.new(ladder.X, ladder.Y, ladder.Z) * CFrame.Angles(0, ladder.Yaw, 0)
		)
		if handle then
			crowd.Ladders[entry.Key] = { Handle = handle, Level = entry.Level, Version = ladder }
		end
	end
	for key, built in crowd.Ladders do
		if not keep[key] then
			Kit.Destroy(built.Handle)
			crowd.Ladders[key] = nil
		end
	end
end

-- The rope hangs while somebody of the party still needs it
local function keepRope(crowd: Crowd)
	local user: Person? = nil
	for _, person in crowd.People do
		local errand = person.Errand
		if errand and person.Role == "Traveller" and (errand.Kind == "Depart" or person.Walker.At.Act == "Rope") then
			user = person
			break
		end
	end
	local rope = crowd.Rope
	if user == nil then
		if rope and #crowd.Trips == 0 then
			Kit.Destroy(rope.Handle)
			crowd.Rope = nil
		end
		return
	elseif rope then
		return
	end
	local errand = user.Errand :: Walks.Errand
	local place = if errand.Kind == "Depart" then errand.To else user.Walker.At
	local b = ladderSketch(PEOPLE.RopeDeep + 0.02, true, 7, if quality.Full > 5 then 3 else 2)
	-- Hung a finger's breadth before their faces
	local origin = CFrame.new(place.X, place.Y - PEOPLE.RopeDeep - 0.02, place.Z)
		* CFrame.Angles(0, place.Yaw + math.pi, 0)
		* CFrame.new(0, 0, H * 0.32)
	local handle = buildOn(crowd, user.Grid, b, "Rope", origin)
	if handle then
		crowd.Rope = { Handle = handle, Trip = crowd.Trips[1] }
	end
end

-- Bubbles ---------------------------------------------------------------------------------------------------------

local function setBubbles(crowd: Crowd, now: number)
	if now < crowd.BubblesAt then
		return
	end
	crowd.BubblesAt = now + PEOPLE.BubbleSeconds
	local state = crowd.State
	local homes: { { Grid: GridId, Spot: Vector3, Need: string } } = {}
	if crowd.Mine then
		for _, building in state.Buildings do
			if building.Kind == "House" and crowd.Weights[building.Grid] and Walks.Standing(building) then
				local need = if building.Lacks == "Road"
					then "Road"
					else ThoughtBubbles.Missing(state, ThoughtBubbles.RankOf(building.Level))
				if need then
					local ground = Grid.Stand(building.Grid, building.Kind, building.Plot, building.Turn)
					local config = GridConfig.Grids[building.Grid]
					if config.Kind == "Cave" then
						-- Before the upper floor, or the rock over it would hide it
						local out = if config.Faces == "Back" then 1 else -1
						ground += Vector3.new(0, CELL * 2.3, out * CELL * 2.2)
					else
						ground += Vector3.new(0, CELL * 3.4, 0)
					end
					table.insert(homes, { Grid = building.Grid, Spot = ground, Need = need })
				end
			end
		end
	end
	local shown = math.min(quality.Bubbles, #homes)
	for i = 1, shown do
		local j = random:NextInteger(i, #homes)
		homes[i], homes[j] = homes[j], homes[i]
		local home = homes[i]
		local mount = crowd.Mounts[home.Grid]
		if mount then
			local spot = home.Spot * crowd.Scale
			if mount.Offset then
				spot = scaled(mount.Offset, crowd.Scale) * spot
			end
			crowd.Bubbles[i] =
				ThoughtBubbles.Show(crowd.Bubbles[i], home.Need, mount.Part, spot, PEOPLE.BubbleWithin * crowd.Scale)
		end
	end
	for i = shown + 1, #crowd.Bubbles do
		ThoughtBubbles.Hide(crowd.Bubbles[i])
	end
end

-- Poses -----------------------------------------------------------------------------------------------------------

-- What a dancer does on the spot: arms, how far to hop and to lean. As in PeopleController.
local function danceMoves(dance: string, beat: number, now: number, along: number): (CFrame?, number, number)
	if dance == "Sway" then
		return nil, 0, math.sin(beat * 0.4) * 0.16
	elseif dance == "Lift" then
		return CFrame.Angles(0, 0, math.sin(beat * 0.35) * 0.35), math.max(0, math.sin(beat * 0.35)) * 0.15, 0
	elseif dance == "Jump" then
		return CFrame.Angles(math.sin(beat * 1.6) * 0.5, 0, 0), math.abs(math.sin(beat * 0.8)) ^ 0.7 * 0.8, 0
	elseif dance == "Wave" then
		return CFrame.Angles(0, 0, math.sin(beat * 1.6) * 0.6), math.max(0, math.sin(now * 3 - along * 5)) * 0.7, 0
	end
	if math.sin(beat * 0.5) > 0 then
		return CFrame.Angles(0, 0, math.sin(beat) * 0.4), math.abs(math.sin(beat)) * 0.4, math.sin(beat) * 0.12
	end
	return nil, math.abs(math.sin(beat)) * 0.4, math.sin(beat) * 0.12
end

local TAU = 2 * math.pi

-- Arms and legs of a figure from Blender. `arms` is the plain figure's bar over the head: its tilt sideways is what the
-- arms wave. `step`: where they are in their walk, nil when they stand.
local function bendLimbs(person: Person, arms: CFrame?, reach: boolean, swing: number?, step: number?)
	local figure = person.Figure
	if arms == nil and not reach and swing == nil and step == nil then
		-- Whoever stands still costs nothing
		if person.ArmsUp then
			for _, slot in LIMBS do
				PeopleFigure.Bend(figure, slot, nil)
			end
			person.ArmsUp = false
		end
		return
	end
	person.ArmsUp = true
	local stride = if step then math.sin(step) * 0.6 else 0
	PeopleFigure.Bend(figure, LEG_L, CFrame.Angles(stride, 0, 0))
	PeopleFigure.Bend(figure, LEG_R, CFrame.Angles(-stride, 0, 0))
	if figure.Look < 3 then
		return
	end
	local left, right = CFrame.Angles(-stride, 0, 0), CFrame.Angles(stride, 0, 0)
	if arms then
		local _, _, wave = arms:ToEulerAnglesXYZ()
		left = CFrame.Angles(0, 0, wave * 0.6) * CFrame.Angles(2.7, 0, 0)
		right = left
	elseif reach then
		left = CFrame.Angles(1.15, 0, 0)
		right = left
	end
	if person.Role == "Soldier" then
		-- The spear is part of the arm: it stays upright until they thrust
		right = if swing then CFrame.Angles(swing, 0, 0) else CFrame.identity
	elseif swing then
		right = CFrame.Angles(1.15 - swing * 0.5, 0, 0)
	end
	PeopleFigure.Bend(figure, ARM_L, left)
	PeopleFigure.Bend(figure, ARM_R, right)
end

local function pose(crowd: Crowd, person: Person, activity: Walks.Activity, now: number, dt: number)
	local w = person.Walker
	local figure = person.Figure
	local graph = w.Graph
	local whole = figure.Look >= 3
	local h = H * person.Size
	local x, y, z = w.X, w.Y, w.Z
	local movedX, movedZ = x - person.LastX, z - person.LastZ
	person.LastX, person.LastZ = x, z
	local walking = movedX * movedX + movedZ * movedZ > 1e-10
	local beat = now * 7 + person.Seed
	local front = if graph.Out < 0 then 0 else math.pi -- to the viewer of a cave
	local yaw = person.Yaw
	local hop, tilt, lean = 0, 0, 0 -- up (in body heights), forwards and to the side
	local arms: CFrame? = nil -- over the head, turned like this
	local reach = false -- arms out in front
	local swing: number? = nil -- of the tool
	local mode, act = w.Mode, w.At.Act
	local staying = mode == "Stay"

	if mode == "Drop" or mode == "Escape" then
		yaw = front
		arms = CFrame.Angles(0, 0, math.sin(beat * 3) * 0.35)
	elseif w.Climbing then
		-- They look at the rungs and reach for the next one
		yaw = if act == "Rope" and mode ~= "Go" then w.At.Yaw elseif graph.Cave then front + math.pi else 0
		local grip = math.sin(w.Y * 210)
		arms = CFrame.Angles(0, 0, grip * 0.5)
		lean = grip * 0.09
	elseif mode == "Go" and w.Next ~= w.Cell and (w.Kind == "Hop" or w.Kind == "Jump") then
		yaw = if walking then math.atan2(-movedX, -movedZ) else yaw
		arms = CFrame.identity
	elseif activity == "Panic" and not (staying and act == "Sleep") then
		yaw = if walking then math.atan2(-movedX, -movedZ) else yaw
		arms = CFrame.Angles(0, 0, math.sin(beat * 4) * 0.5)
		hop = math.abs(math.sin(beat * 2.2)) * 0.4
		-- Some lose their footing and roll over
		if Kit.Hash(person.Seed + 5) < 0.45 then
			local t = (now - crowd.PanicFrom - Kit.Hash(person.Seed + 9) * 0.7) / 0.8
			if t > 0 and t < 1 then
				tilt = -t * TAU
				hop = math.sin(t * math.pi) * 1.6
			end
		end
	elseif staying and act == "Sleep" then
		-- Across the bed, breathing
		yaw = front
		lean = if w.Taste > 0.5 then math.pi / 2 else -math.pi / 2
		hop = -0.28 + math.sin(now * 1.6 + person.Seed) * 0.02
	elseif activity == "Wave" and person.Role ~= "Soldier" then
		-- Up and out at whoever is watching
		yaw = (if graph.Cave or crowd.Focus == nil then front else math.atan2(-x, -z)) + math.sin(beat * 0.3) * 0.3
		arms = CFrame.Angles(0, 0, math.sin(beat * 1.8) * 0.6)
		hop = math.abs(math.sin(beat)) * 0.5
	elseif now < w.CheerUntil and not (staying and act == "Swing") then
		-- Something moved in the rock over there
		yaw = math.atan2(x - w.CheerX, z - w.CheerZ)
		arms = CFrame.Angles(0, 0, math.sin(beat * 1.6) * 0.4)
		hop = math.abs(math.sin(beat * 1.1)) * 0.6
	elseif not staying then
		if walking then
			yaw = math.atan2(-movedX, -movedZ)
			hop = math.abs(math.sin(beat * 1.3)) * 0.1
		end
		if person.Good and #person.Trails == 0 then
			if graph.Cave or person.Role == "Traveller" then
				reach = person.Role ~= "Traveller"
			else
				arms = CFrame.identity
			end
		elseif #person.Trails > 0 and person.Trails[1].Cart then
			tilt = -0.12
		elseif crowd.Raining and not graph.Cave and person.Role ~= "Soldier" then
			arms = CFrame.identity -- hands over their heads
			tilt = -0.1
		elseif person.Party and crowd.Dance ~= "Turn" and crowd.Dance ~= "Sway" then
			arms = CFrame.identity
		end
	elseif person.Party and act == "Party" then
		local dance = crowd.Dance
		yaw = if dance == "Turn" then now * 2.2 + person.Seed else front + (w.Taste - 0.5) * 1.6
		arms, hop, tilt = danceMoves(dance, beat, now, x)
	elseif act == "Drill" then
		-- All together: attention, forward, thrust, back
		local t = now * 0.8 % 4
		yaw = w.At.Yaw
		if t > 1 and t < 3 then
			local far = if t < 1.25 then (t - 1) * 4 elseif t > 2.75 then (3 - t) * 4 else 1
			local stab = if t > 1.6 and t < 2.4 then math.sin((t - 1.6) / 0.8 * TAU) ^ 2 else 0
			swing = -1.35 * far
			tilt = -0.14 * far - stab * 0.12
			x -= math.sin(yaw) * h * (0.18 * far + stab * 0.25)
			z -= math.cos(yaw) * h * (0.18 * far + stab * 0.25)
			reach = true
		else
			swing = 0
		end
	elseif act == "Guard" then
		yaw = w.At.Yaw + (if now * 0.13 % 1 + w.Taste < 1 then 0 else math.sin(now * 0.8) * 0.5)
		swing = 0
	elseif act == "Hammer" or act == "Pick" or act == "Dig" or act == "Hoe" then
		-- Back slowly, down fast
		yaw = w.At.Yaw
		local t = (now * (if act == "Hoe" then 0.9 else 1.5) + person.Seed) % 1
		local angle = if t < 0.65 then -0.95 + 1.75 * t / 0.65 else 0.8 - 1.75 * (t - 0.65) / 0.35
		swing = angle
		tilt = -0.1 - (0.8 - angle) * 0.1
		reach = true
	elseif act == "Fish" then
		yaw = w.At.Yaw
		swing = -0.9 + math.sin(now * 0.7 + person.Seed) * 0.08
		reach = true
	elseif act == "Water" then
		yaw = w.At.Yaw + math.sin(beat * 0.08) * 0.5
		swing = -0.3 + math.sin(beat * 0.5) * 0.25
		tilt = -0.14
		reach = true
	elseif act == "Swing" then
		yaw = w.At.Yaw
		local far = math.sin(now * 2 + w.At.Id)
		tilt = far * 0.35
		z += far * CELL * 0.5
		hop = far * far * 0.15
		arms = CFrame.identity
	elseif activity == "Cheer" then
		arms = CFrame.identity
		hop = math.max(0, math.sin(beat)) * 0.6
	elseif act == "Heart" then
		-- They warm their hands
		yaw = (if graph.Cavern then w.At.Yaw else front + math.pi) + math.sin(person.Seed) * 0.7
		reach = w.Taste > 0.4
		tilt = math.sin(beat * 0.15) * 0.05
	elseif act == "Read" then
		yaw = w.At.Yaw
		reach = true
		tilt = -0.06 + math.sin(beat * 0.12) * 0.05
	elseif act == "Sit" then
		yaw = w.At.Yaw + (w.Taste - 0.5) * 0.5
		hop = -0.2
		tilt = math.sin(beat * 0.2) * 0.07
	elseif act == "Look" or act == "Party" then
		yaw = w.At.Yaw + math.sin(beat * 0.15) * 0.3
		tilt = 0.08
	elseif act == "Idle" then
		yaw = w.At.Yaw
	end

	-- Smoothly, the short way round
	local difference = (yaw - person.Yaw + math.pi) % TAU - math.pi
	if math.abs(difference) < 0.002 then
		difference = 0
	end
	person.Yaw += difference * math.min(1, dt * PEOPLE.TurnSpeed)

	-- They swim with their heads above water, and big hats bow in low tunnels
	local lift = 0
	local flood = crowd.State.Flood or 0
	if graph.Cave then
		local spare = Walks.Headroom(w)
		if flood > 0.02 then
			lift = math.clamp(graph.Y[1] + flood * PEOPLE.FloodDeep * PEOPLE.FloodInside - h * 0.35 - y, 0, spare)
		end
		if hop * h > spare - lift then
			hop = (spare - lift) / h
		end
		if person.Resident and not w.Climbing and tilt == 0 and lean == 0 then
			local tall = h * PEOPLE.HatRoom
			if H + spare < tall then
				tilt = -math.acos((H + spare) / tall)
			end
		end
	elseif flood > 0.02 then
		lift = math.max(0, flood * PEOPLE.FloodDeep - h * 0.35)
	end

	local poseY = y + lift + hop * h + person.Middle
	if walking or difference ~= 0 or poseY ~= person.PoseY or tilt + lean ~= person.PoseTilt then
		person.PoseY, person.PoseTilt = poseY, tilt + lean
		PeopleFigure.Move(figure, x, poseY, z, tilt, person.Yaw, lean)
	end
	if person.Meshed then
		if figure.Look >= 2 then
			bendLimbs(person, arms, reach, swing, if walking then beat * 1.3 else nil)
		end
	elseif whole then
		if arms then
			PeopleFigure.Turn(figure, ARMS, CFrame.new(0, h * 0.86 - person.Middle, 0) * arms)
			person.ArmsUp = true
		elseif reach then
			PeopleFigure.Turn(figure, ARMS, CFrame.new(0, h * 0.5 - person.Middle, -h * 0.2))
			person.ArmsUp = true
		elseif person.ArmsUp then
			PeopleFigure.Turn(figure, ARMS, nil)
			person.ArmsUp = false
		end
	end
	if swing and person.Tool then
		-- The hand holds it a little under the middle
		PeopleFigure.Turn(
			figure,
			LOAD,
			CFrame.new(h * 0.27, h * 0.42 - person.Middle, -h * 0.2)
				* CFrame.Angles(swing, 0, 0)
				* CFrame.new(0, h * 0.2, 0)
		)
	end
end

local function pull(person: Person, dt: number)
	local x, y, z = person.Walker.X, person.Walker.Y, person.Walker.Z
	local graph = person.Walker.Graph
	-- On a mountain every one of them is on the ground where it is, as high over it as the first on road or bridge
	local lift = if graph.Slope
		then math.clamp(y - Grid.Ground(graph.Id, x, z), LandStyle.RoadTop, LandStyle.BridgeTop)
		else 0
	for index, trail in person.Trails do
		local dx, dz = x - trail.X, z - trail.Z
		local far = math.sqrt(dx * dx + dz * dz)
		if far > trail.Lag then
			local by = (far - trail.Lag) / far
			trail.X += dx * by
			trail.Z += dz * by
			local difference = (math.atan2(-dx, -dz) - trail.Yaw + math.pi) % TAU - math.pi
			trail.Yaw += difference * math.min(1, dt * PEOPLE.TurnSpeed)
			local tilt = 0
			if graph.Slope then
				local ground = Grid.Ground(graph.Id, trail.X, trail.Z)
				trail.Y = ground + lift
				if trail.Cart then
					local ahead = Grid.Ground(graph.Id, trail.X + dx / far * CELL / 2, trail.Z + dz / far * CELL / 2)
					tilt = math.atan2(ahead - ground, CELL / 2)
				end
			else
				trail.Y += (y - trail.Y) * math.min(1, dt * 8)
			end
			local up = H * 0.45 - (if trail.Cart then 0 else H * 0.08)
			if not trail.Cart then
				up += math.abs(math.sin((trail.X + trail.Z) * 60 + index)) * H * 0.12
			end
			PeopleFigure.Move(trail.Figure, trail.X, trail.Y + up, trail.Z, tilt, trail.Yaw, 0)
		end
		x, y, z = trail.X, trail.Y, trail.Z
	end
end

-- How much of each ----------------------------------------------------------------------------------------------

local function nearer(a: Person, b: Person): boolean
	return a.Score < b.Score
end

-- Whole ones near where the camera looks, two parts for the next, one for the rest. Returns the parts left over.
local function shareParts(crowd: Crowd, parts: number, fullMost: number): number
	table.sort(crowd.People, nearer)
	local people = crowd.People
	local spent = 0
	-- Everybody in one part first, two if they carry something, as long as that goes
	for _, person in people do
		local figure = person.Figure
		local cost = PeopleFigure.Cost(figure, 1)
		for _, trail in person.Trails do
			cost += PeopleFigure.Cost(trail.Figure, 1)
		end
		local hidden = person.WaitUntil > 0 or spent + cost > parts
		person.Score = if hidden then 0 else 1 -- the look they get, from here on
		spent += if hidden then 0 else cost
	end
	for level = 2, 3 do
		local count = 0
		for _, person in people do
			if person.Score ~= level - 1 then
				continue
			end
			local more = PeopleFigure.Cost(person.Figure, level) - PeopleFigure.Cost(person.Figure, level - 1)
			for _, trail in person.Trails do
				more += PeopleFigure.Cost(trail.Figure, level) - PeopleFigure.Cost(trail.Figure, level - 1)
			end
			count += 1
			if level == 3 and count > fullMost then
				break
			elseif spent + more <= parts then
				person.Score = level
				spent += more
			end
		end
	end
	for _, person in people do
		if person.Figure.Look > person.Score then
			PeopleFigure.SetLook(person.Figure, person.Score)
		end
	end
	for _, person in people do
		PeopleFigure.SetLook(person.Figure, person.Score)
		for _, trail in person.Trails do
			PeopleFigure.SetLook(trail.Figure, person.Score)
		end
	end
	return parts - spent
end

-- Where the camera looks, seen from every district in sight
local function eyesOf(crowd: Crowd): { [GridId]: Vector3 }
	local focus = crowd.Focus
	local places: { [GridId]: Vector3 } = {}
	for id, mount in crowd.Mounts do
		if focus then
			local place = mount.Part.CFrame
			if mount.Offset then
				place *= scaled(mount.Offset, crowd.Scale)
			end
			places[id] = place:PointToObjectSpace(focus) / crowd.Scale
		end
	end
	return places
end

local function measure(crowd: Crowd)
	local places = eyesOf(crowd)
	for _, person in crowd.People do
		local place = places[person.Grid]
		local w = person.Walker
		if place then
			local score = (w.X - place.X) ^ 2 + (w.Y - place.Y) ^ 2 + (w.Z - place.Z) ^ 2
			if person.Figure.Look >= 3 then
				score *= PEOPLE.KeepShare
			end
			person.Score = if person.Resident then score * 0.5 else score
		else
			person.Score = 100
		end
	end
end

-- Every frame -----------------------------------------------------------------------------------------------------

local function near(position: Vector3, places: { Vector3 }): boolean
	for _, place in places do
		local x, z = position.X - place.X, position.Z - place.Z
		if x * x + z * z < WorldConfig.GatherRadius ^ 2 then
			return true
		end
	end
	return false
end

local function clear(crowd: Crowd)
	for i = #crowd.People, 1, -1 do
		remove(crowd, i)
	end
	for _, built in crowd.Ladders do
		Kit.Destroy(built.Handle)
	end
	crowd.Ladders = {}
	crowd.LadderVersion = -1
	if crowd.Rope then
		Kit.Destroy(crowd.Rope.Handle)
		crowd.Rope = nil
	end
	for _, bubble in crowd.Bubbles do
		ThoughtBubbles.Destroy(bubble)
	end
	crowd.Bubbles = {}
	crowd.BubblesAt = 0
	if crowd.Street then
		StreetProps.Clear(crowd.Street)
	end
	crowd.Counts, crowd.Weights, crowd.Mounts, crowd.Fresh = {}, {}, {}, {}
end

-- The ways in some districts are not what they were: everybody finds their feet again, and those near by come to look.
local function changed(crowd: Crowd, changes: { [GridId]: Walks.Graph | false }, now: number)
	for id, before in changes do
		local graph = crowd.Town.Graphs[id]
		crowd.Parties[id] = nil
		local walkers: { Walks.Walker } = {}
		local owners: { [Walks.Walker]: Person } = {}
		for i = #crowd.People, 1, -1 do
			local person = crowd.People[i]
			if person.Grid ~= id then
				continue
			elseif graph == nil or #graph.Ground == 0 then
				remove(crowd, i)
				continue
			end
			local w = person.Walker
			if person.WaitUntil > 0 or person.Cross then
				-- Behind a door that may be gone, or on a bridge
				if graph.Links[w.Cell] == nil then
					remove(crowd, i)
				else
					w.Graph = graph
				end
				continue
			end
			if not Walks.Adapt(w, graph) then
				local errand = person.Errand
				local digger = errand ~= nil and errand.Kind == "Dig" and person.Phase == "Bring"
				local loaded = digger and w.Mode == "Stay" and random:NextNumber() < PEOPLE.HaulShare
				if digger and not loaded then
					letGo(person)
					person.Errand, person.Phase = nil, "Idle"
					Walks.Stroll(w, dice) -- until they get their next rock
				elseif not loaded or not haul(crowd, person) then
					anew(crowd, person)
				end
			end
			table.insert(walkers, w)
			owners[w] = person
		end
		if before and graph and crowd.Mine and #walkers > 0 then
			local cells: { number } = {}
			local opened = 0
			for cell = 1, #graph.Cells do
				local new = string.byte(graph.Cells, cell)
				if new ~= string.byte(before.Cells, cell) then
					table.insert(cells, cell)
					opened += if new ~= 48 then 1 else -1
				end
			end
			if #cells > 0 and #cells <= PEOPLE.NewCaveCells then
				-- Where there are marks the diggers have come already
				local marked = (crowd.State.Marks or {})[id] ~= nil
				Walks.Notice(walkers, graph, cells, opened > 0 and not marked, now, dice, function(w: Walks.Walker)
					local person = owners[w]
					letGo(person)
					dropTrails(person)
					person.Errand, person.Phase, person.Party = nil, "Idle", false
					equip(person, "Pick", nil)
				end)
			end
		end
	end
end

local function raining(position: Vector3): boolean
	local cloud = workspace:GetAttribute("RainCloudPosition")
	return typeof(cloud) == "Vector3"
		and (cloud.X - position.X) ^ 2 + (cloud.Z - position.Z) ^ 2 < WorldConfig.RainValley.CloudRadius ^ 2
end

local function dances(crowd: Crowd, person: Person, activity: Walks.Activity): boolean
	if activity ~= "Dance" or person.Role == "Soldier" or person.Role == "Traveller" then
		return false
	end
	-- He only rests: work goes on, and some of the strollers dance
	local errand = person.Errand
	return (errand == nil or errand.Kind == "Visit") and Kit.Hash(person.Seed + 3) < PEOPLE.RestDance
end

-- Over a bridge or stairs, in plain sight; false when there is nothing on the other side any more.
local function cross(crowd: Crowd, person: Person, pace: number, now: number, dt: number): boolean
	local over = person.Cross :: { Link: string, Share: number }
	local errand = person.Errand
	local onward = if errand then errand.Next else nil
	local near = crowd.Mounts[person.Grid]
	local far = if onward then crowd.Mounts[onward.Grid] else nil
	local level = (crowd.State.Links or {})[over.Link]
	if onward == nil or near == nil or far == nil or level == nil or crowd.Town.Graphs[onward.Grid] == nil then
		return false
	end
	local w = person.Walker
	local place, long = Links.Walk(over.Link, level, person.Grid, over.Share, near.Part, far.Part, crowd.Scale)
	if Links.IsConcealed(crowd.State.TownId, over.Link) then
		-- The steps are out of sight, so they are too, for as long as the rest of the way takes; or for good, if there is
		-- nothing to be seen on the other side
		if crowd.Weights[onward.Grid] == nil then
			return false
		end
		person.Cross = nil
		person.WaitUntil = now + (1 - over.Share) * long / math.max(pace, 1e-3)
		return true
	end
	w.X, w.Y, w.Z = place.X, place.Y, place.Z
	over.Share += pace * dt / long
	if over.Share >= 1 then
		person.Cross = nil
		reappear(crowd, person)
	end
	return true
end

-- Moves one person on; false when they are gone.
local function live(crowd: Crowd, person: Person, activity: Walks.Activity, now: number, dt: number): boolean
	local w = person.Walker
	if person.WaitUntil > 0 then
		if now >= person.WaitUntil then
			reappear(crowd, person)
		end
		return true
	end
	local pace = PEOPLE.Walk * (0.85 + 0.3 * w.Taste)
	if person.Cross then
		return cross(crowd, person, if activity == "Panic" then pace * PEOPLE.PanicSpeedup else pace, now, dt)
	end
	if activity == "Panic" then
		pace *= PEOPLE.PanicSpeedup
		if w.Mode == "Stay" and w.At.Act ~= "Sleep" then
			-- No plan, just away
			letGo(person)
			person.Errand, person.Phase, person.Party = nil, "Idle", false
			equip(person, nil, nil)
			dropTrails(person)
			Walks.Stroll(w, dice)
		end
	elseif dances(crowd, person, activity) then
		if not person.Party and w.Mode ~= "Drop" and w.Mode ~= "Escape" then
			local cells = crowd.Parties[person.Grid]
			if cells == nil then
				cells = Walks.PartyCells(crowd.State, w.Graph)
				crowd.Parties[person.Grid] = cells
			end
			local cell = if #cells > 0 then cells[random:NextInteger(1, #cells)] else 0
			if cell > 0 and w.Graph.Part[cell] == w.Graph.Part[w.Cell] then
				letGo(person)
				dropTrails(person)
				equip(person, nil, nil)
				local own = Walks.Around(w, cell, dice)
				own.Act = "Party"
				Walks.Send(w, own)
				w.Hurry = PEOPLE.Hurry
			end
			person.Errand, person.Phase, person.Party = nil, "Idle", true
		elseif w.Mode == "Stay" and w.At.Act == "Party" then
			w.Until = now + 1 -- until the music stops
		end
	elseif person.Party then
		person.Party = false -- the party is over
		if w.Mode == "Stay" then
			w.Until = math.min(w.Until, now)
		end
	end
	if #person.Trails > 0 then
		pace *= PEOPLE.CartSlow
	elseif person.Good then
		pace *= PEOPLE.LoadSlow
	end
	if crowd.Raining and not w.Graph.Cave and person.Role ~= "Soldier" then
		pace *= PEOPLE.RainHurry
	end
	-- Whoever digs, hoes or fishes has the tool in hand only there
	if w.Mode == "Stay" and person.Good == nil then
		local act = w.At.Act
		equip(person, if person.Role == "Soldier" then "Spear" elseif TOOLS[act] then act else nil, nil)
	elseif person.Role == "Soldier" then
		equip(person, "Spear", nil)
	end
	local result = Walks.Step(w, activity, now, dt, pace)
	if result then
		if activity == "Panic" and result ~= "Inside" then
			Walks.Stroll(w, dice)
			return true
		end
		return arrived(crowd, person, result, now)
	end
	return true
end

-- Digging has its own crew, a few people in every cave with marks: the nearest who are free take their picks there,
-- move on with the rock, and now and then one of them carries rubble away
local function sendDiggers(crowd: Crowd)
	for id, marks in (crowd.State.Marks or {}) :: { [GridId]: { number } } do
		local graph = crowd.Town.Graphs[id]
		if #marks == 0 or not graph or crowd.Mounts[id] == nil or crowd.Weights[id] == nil then
			continue
		end
		local places = Walks.DigPlaces(graph, crowd.State)
		local digging = 0
		for _, person in crowd.People do
			local errand = person.Errand
			if person.Grid ~= id or not errand or errand.Kind ~= "Dig" or person.Phase ~= "Bring" then
				continue
			end
			local rock = errand.To.Rock :: number
			-- Rock that is dug by now is left to Walks.Adapt, which gives them the next piece
			if
				string.byte(graph.Cells, rock) == 48
				and string.byte(crowd.State.Land[id].Cells, rock) == 48
				and not table.find(marks, rock)
			then
				anew(crowd, person) -- they have thought better of it
				continue
			end
			digging += 1
			for index, place in places do
				if place.Rock == errand.To.Rock or place.Cell == errand.To.Cell then
					table.remove(places, index)
					break
				end
			end
		end
		-- One to the rock whose turn it is, the others to what comes last, so that it is still there when they are
		for turn = 1, #places do
			if digging >= PEOPLE.Diggers then
				break
			end
			local place = places[if turn == 1 then 1 else #places + 2 - turn]
			local best: Person? = nil
			local least = math.huge
			for _, person in crowd.People do
				local w = person.Walker
				if
					person.Grid ~= id
					or person.Role ~= "Rank"
					or person.Party
					or person.WaitUntil > 0
					or person.Cross ~= nil
					or #person.Trails > 0
					or (person.Phase == "Home" and person.Good ~= nil)
					or (person.Errand ~= nil and person.Errand.Kind == "Dig")
					or (w.Mode ~= "Go" and w.Mode ~= "Stay")
					or graph.Part[w.Cell] ~= graph.Part[place.Cell]
				then
					continue
				end
				-- Whoever has a pick in hand already goes on
				local far = math.abs(w.X - place.X)
					+ (if graph.Cavern then math.abs(w.Z - place.Z) else math.abs(w.Y - place.Y) * 2)
				far -= if person.Tool == "Dig" then 100 else 0
				if far < least then
					least, best = far, person
				end
			end
			if best == nil then
				break
			end
			letGo(best)
			equip(best, "Dig", nil)
			local errand: Walks.Errand = { Kind = "Dig", Grid = id, To = place, Rank = best.Rank :: any, Weight = 1 }
			best.Errand = errand
			best.Phase = "Bring"
			hold(best, place)
			Walks.Send(best.Walker, place)
			best.Walker.Hurry = PEOPLE.DigHurry
			digging += 1
		end
	end
end

-- Whether somebody has nothing in hand or on the way, and can walk to a cell of their district
local function isFree(person: Person, cell: number): boolean
	local w, errand = person.Walker, person.Errand
	if (person.Role ~= "Rank" and person.Role ~= "Child") or person.Party or person.WaitUntil > 0 then
		return false
	elseif person.Cross or #person.Trails > 0 or person.Good then
		return false
	elseif errand and (errand.Kind == "Dig" or errand.Next) then
		return false
	end
	return (w.Mode == "Go" or w.Mode == "Stay") and w.Graph.Part[w.Cell] == w.Graph.Part[cell]
end

-- Bridges and stairs are never empty for long: whoever is free and nearest gets something to do on the other side, now
-- from the one end, now from the other
local function sendOver(crowd: Crowd, now: number)
	local links = crowd.State.Links
	if links == nil or next(links) == nil then
		return
	end
	local under: { [string]: number }, all = {}, 0
	for _, person in crowd.People do
		local errand = person.Errand
		local link = if errand and person.Phase == "Bring" then errand.To.Link else nil
		if link then
			under[link] = (under[link] or 0) + 1
			all += 1
		end
	end
	for link in links do
		local due = crowd.Over[link]
		if due == nil then
			due = { At = now + random:NextNumber(0, PEOPLE.OverSeconds[1]), Back = random:NextNumber() < 0.5 }
			crowd.Over[link] = due
		end
		if now < due.At or (under[link] or 0) >= PEOPLE.OverMost or all >= #crowd.People * PEOPLE.OverShare then
			continue
		end
		local config = LinkConfig.Links[link]
		local sent = false
		for _ = 1, 2 do
			local from = if due.Back then config.B else config.A
			due.Back = not due.Back
			local errand = if crowd.Weights[from] then Walks.Over(crowd.Town, crowd.State, link, from, dice) else nil
			if errand == nil then
				continue
			end
			local best: Person?, least = nil, math.huge
			for _, person in crowd.People do
				local w = person.Walker
				if person.Grid ~= from or not isFree(person, errand.To.Cell) then
					continue
				end
				local far = math.abs(w.X - errand.To.X) + math.abs(w.Z - errand.To.Z)
				if far < least then
					least, best = far, person
				end
			end
			if best then
				letGo(best)
				equip(best, nil, errand.Good)
				best.Errand, best.Phase = errand, "Bring"
				Walks.Send(best.Walker, errand.To)
				all += 1
				sent = true
				break
			end
		end
		due.At = now + (if sent then random:NextNumber(PEOPLE.OverSeconds[1], PEOPLE.OverSeconds[2]) else 1)
	end
end

local function stepCrowd(crowd: Crowd, parts: number, camera: Camera?, now: number, dt: number): number
	local host = crowd.Host
	local chest = host:FindFirstChild("UpperTorso")
	if chest == nil or not chest:IsA("BasePart") or folder == nil then
		if #crowd.People > 0 then
			clear(crowd)
		end
		return parts
	end
	local scale = scaleOf(host)
	if scale ~= crowd.Scale and now - crowd.ScaledAt >= LandStyle.ScaleSeconds then
		-- Grown: everybody appears anew at the right size, together with the town
		clear(crowd)
		crowd.Scale, crowd.ScaledAt = scale, now
	end

	local far = camera ~= nil
		and (camera.CFrame.Position - chest.CFrame.Position).Magnitude > PEOPLE.NearWithin * scale / 4
	crowd.Elapsed += dt
	if far and crowd.Elapsed < 1 / PEOPLE.FarRate then
		return parts
	end
	dt = math.min(crowd.Elapsed, 0.25)
	crowd.Elapsed = 0

	-- What has changed in the kingdom
	if crowd.Dirty and (crowd.Planned == 0 or now - crowd.Updated >= PEOPLE.GraphSeconds) then
		crowd.Dirty = false
		crowd.Updated = now
		followTrips(crowd, now)
		local most = if crowd.Planned == 0 then 10 else PEOPLE.GraphsPerFrame
		local changes, more = Walks.Update(crowd.Town, crowd.State, most, crowd.Weights)
		if next(changes) then
			changed(crowd, changes, now)
		end
		sendDiggers(crowd)
		crowd.Dirty = more
	end
	if now - crowd.Planned > PEOPLE.PlanSeconds or crowd.Planned == 0 then
		local version = Walks.Economy(crowd.State) + crowd.Town.Version
		if version ~= crowd.PlanVersion then
			crowd.PlanVersion = version
			Walks.MakePlan(crowd.Town, crowd.State)
		end
		crowd.Planned = now
	end

	if chest.AssemblyLinearVelocity.Magnitude > WorldConfig.StillSpeed then
		crowd.StillSince = now
	end
	local activity: Walks.Activity = "Live"
	if now < crowd.PanicUntil then
		activity = "Panic"
	elseif now < crowd.WaveUntil then
		activity = "Wave"
	else
		local gathers = near(chest.CFrame.Position, WorldConfig.Groves)
			or near(chest.CFrame.Position, WorldConfig.Outcrops)
		if gathers then
			activity = "Cheer"
		elseif now - crowd.StillSince > StyleConfig.People.RestSeconds then
			activity = "Dance"
		end
	end

	local sorted = false
	if now - crowd.Sorted >= PEOPLE.SortSeconds or now < crowd.Sorted then
		crowd.Sorted = now
		sorted = true
		crowd.Raining = raining(chest.CFrame.Position)
		lookAround(crowd, camera, now)
		for i = #crowd.People, 1, -1 do
			local person = crowd.People[i]
			local onward = if person.Cross and person.Errand then person.Errand.Next else nil
			-- On a bridge they stay as long as one of its ends is in sight
			local seen = crowd.Weights[person.Grid] ~= nil or (onward ~= nil and crowd.Weights[onward.Grid] ~= nil)
			if not seen or crowd.Mounts[person.Grid] == nil then
				remove(crowd, i)
			elseif person.WaitUntil <= 0 then
				ride(crowd, person.Figure, person.Grid) -- the body may have been put together anew
				rideTrails(person)
			end
		end
		sendOver(crowd, now)
		keepRope(crowd)
		setBubbles(crowd, now)
		sendDiggers(crowd)
		local version = crowd.Town.Version
		for id in crowd.Weights do
			version = version * 31 + string.byte(id) * #id
		end
		if version ~= crowd.LadderVersion then
			crowd.LadderVersion = version
			setLadders(crowd)
		end
	end
	if #crowd.Trips > 0 then
		runTrips(crowd, now)
	end
	if crowd.Mine then
		local street = crowd.Street or StreetProps.New()
		crowd.Street = street
		local eyes = eyesOf(crowd)
		for id in eyes do
			if crowd.Weights[id] == nil then
				eyes[id] = nil
			end
		end
		StreetProps.Step(street, crowd.State, qualityName, eyes, function(figure: PeopleFigure.Figure, id: GridId)
			ride(crowd, figure, id)
		end, now)
	end
	local count = #crowd.People
	fill(crowd, now)
	sorted = sorted or #crowd.People ~= count

	for i = #crowd.People, 1, -1 do
		local person = crowd.People[i]
		person.Elapsed += dt
		-- Whoever is drawn small moves in every other frame
		if person.Figure.Look < 3 and (frame + i) % 2 == 0 and person.Elapsed < 0.05 then
			continue
		elseif quality.Rate < 60 and person.Elapsed < 1 / quality.Rate - 0.004 then
			continue
		end
		local elapsed = person.Elapsed
		person.Elapsed = 0
		local waited = person.WaitUntil > 0
		if not live(crowd, person, activity, now, elapsed) then
			remove(crowd, i)
			sorted = true
			continue
		end
		if (person.WaitUntil > 0) ~= waited then
			sorted = true
		end
		if person.WaitUntil <= 0 then
			pose(crowd, person, activity, now, elapsed)
			if #person.Trails > 0 then
				pull(person, elapsed)
			end
		end
	end
	if sorted or restock then
		restock = false
		measure(crowd)
		return shareParts(crowd, parts, if crowd.Mine then quality.Full else 0)
	end
	for _, person in crowd.People do
		parts -= person.Figure.Shown
		for _, trail in person.Trails do
			parts -= trail.Figure.Shown
		end
	end
	return parts
end

-- What others call ------------------------------------------------------------------------------------------------

function CityPeople.Start(cityRenderer: any, parent: Instance)
	renderer = cityRenderer
	folder = parent
end

-- The latest state of a town, and the golem it is on. The state may be the same table with other contents.
function CityPeople.SetState(host: Model, state: KingdomState)
	local crowd = crowds[state.TownId]
	if crowd and crowd.Host ~= host then
		clear(crowd)
		crowd.Host = host
	end
	if crowd == nil then
		local player = Players.LocalPlayer
		local new: Crowd = {
			Host = host,
			State = state,
			Mine = player ~= nil and player.UserId == state.TownId,
			Town = Walks.Town(),
			People = {},
			Mounts = {},
			Weights = {},
			Counts = {},
			Fresh = {},
			Scale = scaleOf(host),
			ScaledAt = 0,
			Limit = 0,
			Dirty = true,
			Updated = 0,
			Planned = 0,
			PlanVersion = -1,
			Sorted = -1,
			PanicFrom = 0,
			PanicUntil = 0,
			WaveUntil = 0,
			StillSince = os.clock(),
			Dance = "Turn",
			Raining = false,
			Elapsed = 0,
			Away = {},
			Known = false,
			Trips = {},
			Over = {},
			Ladders = {},
			LadderVersion = -1,
			Bubbles = {},
			BubblesAt = 0,
			Parties = {},
		}
		crowds[state.TownId] = new
		return
	end
	crowd.State = state
	crowd.Dirty = true
end

function CityPeople.Remove(townId: number)
	local crowd = crowds[townId]
	if crowd then
		clear(crowd)
		crowds[townId] = nil
	end
end

-- Quakes make them run, good news make them wave.
function CityPeople.Event(townId: number, event: KingdomEvent)
	local crowd = crowds[townId]
	if crowd == nil then
		return
	end
	local now = os.clock()
	local kind = event.Kind
	if kind == "Quake" then
		crowd.PanicFrom = now
		crowd.PanicUntil = now + StyleConfig.People.PanicSeconds * math.clamp(0.5 + (event.Amount or 0.5), 0.5, 1.5)
	elseif
		kind == "RequestDone"
		or kind == "TierUp"
		or kind == "DistrictUnlocked"
		or kind == "RankUp"
		or kind == "CastleUp"
	then
		crowd.WaveUntil = now + StyleConfig.People.WaveSeconds
	end
end

-- The district the player builds in: most people are shown there. nil: by the camera alone.
function CityPeople.SetFocus(id: GridId?)
	asked = id
end

-- "High", "Medium" or "Low"
function CityPeople.SetQuality(name: string)
	local wanted = PEOPLE.Quality[name]
	if wanted and wanted ~= quality then
		quality, qualityName = wanted, name
		for _, crowd in crowds do
			crowd.LadderVersion = -1
			crowd.BubblesAt = 0
			crowd.Sorted = -1
		end
	end
end

-- Those who came while the meshes were on their way
local function dressAgain()
	for _, crowd in crowds do
		for _, person in crowd.People do
			if person.Meshed then
				continue
			end
			local tool, good = person.Tool, person.Good
			dress(person)
			if person.Meshed then
				person.Tool, person.Good = nil, nil
				PeopleFigure.Give(person.Figure, LOAD, nil)
				equip(person, tool, good)
				restock = true
			end
		end
	end
end
Meshed.Arrived(function()
	redress = true
end)

function CityPeople.Step(dt: number)
	local now = os.clock()
	if redress then
		redress = false
		dressAgain()
	end
	local camera = workspace.CurrentCamera
	frame += 1
	local parts = quality.Parts
	-- The player's own golem first, then the nearest others with what is left
	local others = quality.OtherTowns
	local mine: Crowd? = nil
	for _, crowd in crowds do
		if crowd.Mine then
			mine = crowd
		end
	end
	if mine then
		local several = false
		for _, crowd in crowds do
			several = several or not crowd.Mine
		end
		mine.Limit = quality.People
		local spare = if others > 0 and several then quality.Others * 2 else 0
		parts = stepCrowd(mine, parts - spare, camera, now, dt) + spare
	end
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	for _, crowd in crowds do
		if crowd.Mine then
			continue
		end
		-- How many others are nearer
		local rank = 1
		local chest = crowd.Host:FindFirstChild("UpperTorso")
		local distance = if chest and chest:IsA("BasePart") then (chest.CFrame.Position - eye).Magnitude else math.huge
		for _, other in crowds do
			local body = if other ~= crowd and not other.Mine then other.Host:FindFirstChild("UpperTorso") else nil
			if body and body:IsA("BasePart") and (body.CFrame.Position - eye).Magnitude < distance then
				rank += 1
			end
		end
		crowd.Limit = if rank <= others then quality.Others else 0
		if crowd.Limit == 0 then
			if #crowd.People > 0 then
				clear(crowd)
			end
			continue
		end
		parts = stepCrowd(crowd, math.max(0, parts), camera, now, dt)
	end
	PeopleFigure.Place()
end

-- The shares of the people each district gets, and what they are up to: for tests
function CityPeople.Look(townId: number): ({ [string]: number }, { [string]: number }, { [string]: number })
	local crowd = crowds[townId]
	local kinds: { [string]: number } = {}
	local counts: { [string]: number } = {}
	if crowd == nil then
		return {}, counts, kinds
	end
	for _, person in crowd.People do
		local errand = person.Errand
		local kind = if person.WaitUntil > 0
			then "Indoors"
			elseif errand and errand.Kind == "Dig" and person.Walker.Mode == "Stay" then "Digging"
			elseif errand then `{errand.Kind} {person.Phase}`
			else person.Phase
		kinds[kind] = (kinds[kind] or 0) + 1
		counts[person.Grid] = (counts[person.Grid] or 0) + 1
	end
	return crowd.Weights :: any, counts, kinds
end

-- Who is on a bridge or stairs now, on which, and where in the world their feet are: for tests
function CityPeople.Crossing(townId: number): () -> (any, string, Vector3)
	return coroutine.wrap(function()
		local crowd = crowds[townId]
		for _, person in if crowd then crowd.People else {} do
			local mount = crowd.Mounts[person.Grid]
			if person.Cross and mount then
				local w = person.Walker
				local place = mount.Part.CFrame:PointToWorldSpace(Vector3.new(w.X, w.Y, w.Z) * crowd.Scale)
				coroutine.yield(person, person.Cross.Link, place)
			end
		end
		return nil :: any, nil :: any, nil :: any
	end) :: any
end

-- What stands about on a town: how many things, and their parts
function CityPeople.Street(townId: number): (number, number)
	local crowd = crowds[townId]
	local things, parts = 0, 0
	if crowd and crowd.Street then
		for _, drawn in crowd.Street.Drawn do
			things += 1
			parts += drawn.Figure.Shown
		end
	end
	return things, parts
end

-- How many figures and parts there are right now, for tests and for the curious
function CityPeople.Count(): (number, number, number)
	local people, parts, ladders = 0, 0, 0
	for _, crowd in crowds do
		for _, person in crowd.People do
			people += if person.Figure.Shown > 0 then 1 else 0
			parts += person.Figure.Shown
			for _, trail in person.Trails do
				parts += trail.Figure.Shown
			end
		end
		for _, built in crowd.Ladders do
			ladders += #built.Handle.Items
		end
	end
	return people, parts, ladders
end

return table.freeze(CityPeople)
