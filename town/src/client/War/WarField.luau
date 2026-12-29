--!strict
-- A war in the world (WAR.md): soldiers and their banners, rings round the places one can hold, names and health over golems, and
-- what a stomp and a thrown rock look like. Everything here is only on this machine and nothing of it can be bumped into.
-- The nearest squads get figures, as many as WarConfig.Look allows; each figure stands for one man or more. On a battlefield every
-- man is there, in ranks: who falls out throws up his hands and runs home.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local War = script.Parent
local Client = War.Parent
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Kit = require(Client:WaitForChild("Ui").Kit)
local Battlefield = require(Shared.World.Battlefield)
local Land = require(Shared.World.Land)
local Meshes = require(Shared.Meshes)
local Models = require(Shared.Models)
local Puffs = require(Client:WaitForChild("Juice").Puffs)
local Settings = require(Client.Ui.Settings)
local Theme = require(Client.Ui.Theme)
local WarConfig = require(Shared.Config.WarConfig)
local Behind = require(War.Behind)
local WarIcons = require(War.WarIcons)
local WarView = require(Shared.WarView)

local LOOK = WarConfig.Look
local MOVES = WarConfig.Golem.Moves
local SET, MAN = "WorldTrade", "Guard"
local ARMY = "WorldArmy" -- of a battle seen from above: a man, and his cloth
local SHADE, LIT = Color3.fromRGB(30, 38, 24), Color3.fromRGB(255, 226, 96) -- the spot he stands on, and when he is chosen
local SMOOTH = 7 -- how quickly what is drawn follows what the server says
local JUMP = 70 -- studs: further than that it has been put somewhere else
local BIG = LOOK.Tall / 4.6 -- the sizes below are for a man of 4.6 studs
local GAP = 3.7 * BIG -- studs between two men
local CIRCLE = 40 -- studs across, under the squads one has chosen
local MODE_GAP = 4.4 -- and between two that a mode draws itself
local FLAG = LOOK.Banner * 0.36 -- height of a squad's banner; it is half as wide again
local PICK_EVERY = 0.4 -- seconds between two looks at who is near
local GROUND_EVERY = 0.25 -- seconds between two looks at the ground under a man
local FLEE_SECONDS, FLEE_SPEED = 2.4, 30
local SEGMENTS = 16 -- of a ring
local RING_WITHIN = 1300
local HIDDEN = CFrame.new(0, -900, 0)
local ROCK = Color3.fromRGB(128, 122, 112)

type Figure = {
	Part: BasePart,
	Tool: BasePart?,
	Spot: BasePart?, -- under his feet, seen from above
	Look: string,
	X: number,
	Z: number,
	Y: number,
	YAt: number,
	Phase: number,
	Behind: boolean?, -- something covers him, and he shines through it
	Put: { number }?, -- seen from above: where he was drawn last, so that who stands still costs nothing
}
type Runner = { Figure: Figure, Way: number, Age: number }
type Group = {
	Id: number,
	Look: string,
	Side: number,
	Color: Color3,
	X: number,
	Z: number,
	Turn: number,
	Figures: { Figure },
	Room: number, -- how many figures it may have now
	Seen: number, -- men, when we last looked
	Men: { CFrame }, -- of a kind that the mode draws
	Pole: BasePart,
	Cloth: BasePart,
	Tag: BillboardGui,
	Bar: Frame,
	Y: number,
	Far: number,
	Fighting: boolean,
	Moving: boolean,
	Gap: number, -- times as far apart as in a line; glides after the form
	Shoots: number, -- when its next arrow flies
	Dust: number, -- and when it raises dust again
	Gone: number?, -- seconds since it was beaten: its men run
}
type Ring = {
	Folder: Folder,
	Parts: { BasePart },
	Cloth: BasePart,
	Tag: BillboardGui,
	Name: TextLabel,
	Colors: { Color3 },
}
type Name = { Part: BasePart, Tag: BillboardGui, Label: TextLabel, Bar: Frame, X: number, Z: number }
type Effect = { Step: (age: number) -> boolean, Age: number, End: () -> () }

local WarField = {}

local function newPart(name: string, size: Vector3, color: Color3, parent: Instance, shape: Enum.PartType?): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape or Enum.PartType.Block
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Plaster
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.CFrame = HIDDEN
	part.Parent = parent
	return part
end

local function newTag(adornee: BasePart, width: number, height: number, up: number, within: number): BillboardGui
	return Kit.new("BillboardGui", {
		Name = "Tag",
		Adornee = adornee,
		Size = UDim2.fromOffset(width, height),
		StudsOffsetWorldSpace = Vector3.new(0, up, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		MaxDistance = within,
		Parent = adornee,
	})
end

local function bar(parent: Instance, at: UDim2, size: UDim2): Frame
	local back: Frame = Kit.new("Frame", {
		Name = "Health",
		BackgroundColor3 = Theme.Shade,
		Position = at,
		Size = size,
		Parent = parent,
	})
	Kit.Corner(back, 2)
	local fill: Frame = Kit.new("Frame", {
		Name = "Fill",
		BackgroundColor3 = Theme.Leaf,
		Size = UDim2.fromScale(1, 1),
		Parent = back,
	})
	Kit.Corner(fill, 2)
	return fill
end

local function setBar(fill: Frame, share: number)
	fill.Size = UDim2.fromScale(math.clamp(share, 0, 1), 1)
	fill.BackgroundColor3 = if share < 0.35 then Theme.Berry else Theme.Leaf
end

-- What a man holds besides his spear, and where
local TOOLS: { [string]: { Size: Vector3, At: CFrame, Dyed: boolean? } } = {
	Archers = { Size = Vector3.new(0.18, 3.6, 0.3), At = CFrame.new(-0.9, 2.7, -0.9) * CFrame.Angles(0.2, 0, 0.35) },
	Climbers = { Size = Vector3.new(0.9, 4.6, 0.16), At = CFrame.new(0, 3.4, 0.9) * CFrame.Angles(0.12, 0, 0.3) },
	Shield = { Size = Vector3.new(2, 2.8, 0.25), At = CFrame.new(-0.4, 2.3, -1.1), Dyed = true },
	Hammer = { Size = Vector3.new(1.7, 0.9, 0.9), At = CFrame.new(0.7, 5, -0.2) * CFrame.Angles(0, 0, 0.25) },
}

local function grown(at: CFrame): CFrame
	return at.Rotation + at.Position * BIG
end

function WarField.new(
	hostOf: (townId: number) -> Model?,
	onShake: (strength: number) -> (),
	play: (string, Vector3) -> (),
	battle: Battlefield.Field?
)
	local field = {}
	local folder = Instance.new("Folder")
	folder.Name = "WarField"
	folder.Parent = workspace

	local view: WarView.View = WarView.New()
	local kinds: { [string]: WarConfig.Kind } = {}
	local me = 0
	local chosen: { [number]: boolean } = {}
	local groups: { [number]: Group } = {}
	local rings: { [string]: Ring } = {}
	local names: { [number]: Name } = {}
	local effects: { Effect } = {}
	local circles: { BasePart } = {}
	local free: { [string]: { Figure } } = {}
	local runners: { Runner } = {}
	local arrows = 0
	local pickIn, clock = 0, 0
	local moved: { BasePart }, frames: { CFrame } = {}, {}
	local above = battle ~= nil and battle.Spec.Above == true
	local behind: any = nil -- War/Behind, seen from above
	local behindOf: number? = nil -- the squad whose men were looked at last
	local golemRing: BasePart? = nil
	local ringOn = false
	local aimDisc: BasePart? = nil -- where the next rock would land
	local focus: Vector3? = nil -- what a player looks at who sees it from above
	local staffHigh = if above then LOOK.Above.Banner else LOOK.Banner
	local flag = if above then LOOK.Above.Cloth else FLAG
	local ranks = if above then LOOK.Above.Gap else LOOK.Field.Gap

	local data = Models.Data(SET, MAN)
	local scale = LOOK.Tall / data.Size.Y
	local middle = CFrame.new(data.At * scale)

	local function colorOf(side: number): Color3
		local one = view.Sides[side]
		return (LOOK.Colors :: any)[if one then one.Color else "Grey"]
	end
	field.ColorOf = colorOf
	if above then
		behind = Behind.new(folder, colorOf)
	end

	local function eye(): Vector3
		if focus then
			return focus
		end
		local camera = workspace.CurrentCamera
		return if camera then camera.CFrame.Position else Vector3.zero
	end

	local function groundAt(x: number, z: number): number
		return if battle then battle.HeightAt(x, z) else (Land.TravelAt(x, z))
	end

	-- Figures ------------------------------------------------------------------------------------------------------------

	-- Seen from above: a man of bright, natural colours, his cloth in his side's, and a dark spot under him
	local function newSoldier(look: string, color: Color3, x: number, z: number): Figure
		local name = if look == "Archers"
				or look == "Climbers"
				or look == "Shield"
				or look == "Hammer"
			then look
			else "Spears"
		local size = LOOK.Above.Man
		local spot = newPart("Spot", Vector3.new(0.3, 4.7, 4.7), SHADE, folder, Enum.PartType.Cylinder)
		spot.Transparency = 0.6
		return {
			Part = Models.Place(folder, ARMY, name, HIDDEN, size),
			Tool = Models.Place(folder, ARMY, name .. "Cloth", HIDDEN, size, { Tint = color }),
			Spot = spot,
			Look = look,
			X = x,
			Z = z,
			Y = 0,
			YAt = -1,
			Phase = math.random() * 6,
		}
	end
	local function soldierAt(look: string, cloth: boolean): CFrame
		local name = if look == "Archers"
				or look == "Climbers"
				or look == "Shield"
				or look == "Hammer"
			then look
			else "Spears"
		return CFrame.new(Models.Data(ARMY, if cloth then name .. "Cloth" else name).At * LOOK.Above.Man)
	end
	local soldiers: { [string]: { CFrame } } = {}
	local function atOf(look: string): (CFrame, CFrame)
		local both = soldiers[look]
		if both == nil then
			both = { soldierAt(look, false), soldierAt(look, true) }
			soldiers[look] = both
		end
		return both[1], both[2]
	end

	local function takeFigure(look: string, color: Color3, x: number, z: number): Figure
		local pool = free[look]
		local figure = if pool then table.remove(pool) else nil
		if above then
			local man = figure or newSoldier(look, color, x, z)
			if man.Tool then
				man.Tool.Color = color
			end
			man.X, man.Z, man.YAt = x, z, -1
			return man
		end
		if figure == nil then
			local tool = TOOLS[look]
			local made: Figure = {
				Part = Models.Place(folder, SET, MAN, HIDDEN, scale, { Tint = color }),
				Tool = if tool and Settings.Level() ~= "Low"
					then newPart("Tool", tool.Size * BIG, Theme.Wood, folder)
					else nil,
				Look = look,
				X = x,
				Z = z,
				Y = 0,
				YAt = -1,
				Phase = math.random() * 6,
			}
			figure = made
		end
		local now = figure :: Figure
		-- The side's colour, but one still sees cloth and steel
		now.Part.Color = color:Lerp(Color3.new(1, 1, 1), if battle then 0.5 else 0.3)
		if now.Tool then
			now.Tool.Color = if TOOLS[look].Dyed then color else Theme.Wood
		end
		now.X, now.Z, now.YAt = x, z, -1
		return now
	end

	local function put(part: BasePart, frame: CFrame)
		table.insert(moved, part)
		table.insert(frames, frame)
	end

	local function setBehind(figure: Figure, side: number?)
		local on = side ~= nil
		if behind == nil or (figure.Behind == true) == on then
			return
		end
		figure.Behind = on
		local home: Instance = if side then (behind :: any).Of(side) else folder
		figure.Part.Parent = home
		if figure.Tool then
			figure.Tool.Parent = home
		end
	end

	local function giveBack(figure: Figure)
		setBehind(figure, nil)
		figure.Part.CFrame = HIDDEN
		figure.Put = nil
		if figure.Spot then
			figure.Spot.CFrame = HIDDEN
		end
		if figure.Tool then
			figure.Tool.CFrame = HIDDEN
		end
		local pool = free[figure.Look] or {}
		free[figure.Look] = pool
		table.insert(pool, figure)
	end

	-- The place of a man in his squad: rows, the wide side ahead
	local function seat(index: number, many: number, gap: number): (number, number)
		local columns = if battle
			then math.min(LOOK.Field.Columns, math.max(3, math.ceil(many / 2)))
			else math.max(1, math.ceil(math.sqrt(many * 1.7)))
		local row = math.floor((index - 1) / columns)
		local inRow = math.min(columns, many - row * columns)
		local column = (index - 1) % columns
		local rows = math.ceil(many / columns)
		-- A little out of line, or they look like a fence
		local loose = if battle then 0.07 else 0.14
		local odd = math.sin(index * 12.9) * loose * gap
		return (column - (inRow - 1) / 2) * gap + odd,
			(row - (rows - 1) / 2) * gap + math.cos(index * 7.7) * loose * gap
	end

	local function ground(figure: Figure)
		if clock >= figure.YAt then
			local first = figure.YAt < 0
			figure.YAt = clock + GROUND_EVERY * (0.7 + math.random() * 0.6)
			local y = groundAt(figure.X, figure.Z)
			figure.Y = if first or math.abs(y - figure.Y) > 8 then y else figure.Y + (y - figure.Y) * 0.6
		end
	end

	-- One man where he stands, seen from above. `roll`: from one foot to the other
	local function putSoldier(figure: Figure, lift: number, turn: number, lean: number, roll: number, lit: boolean)
		local was = figure.Put
		local is = { figure.X, figure.Y + lift, figure.Z, turn, lean, roll, if lit then 1 else 0 }
		if was then
			local same = true
			for index, value in is do
				if math.abs(value - was[index]) > 0.015 then
					same = false
					break
				end
			end
			if same then
				return
			end
		end
		figure.Put = is
		local frame = CFrame.new(figure.X, figure.Y + lift, figure.Z)
			* CFrame.Angles(0, turn, 0)
			* CFrame.Angles(lean, 0, roll)
		local man, cloth = atOf(figure.Look)
		put(figure.Part, frame * man)
		if figure.Tool then
			put(figure.Tool, frame * cloth)
		end
		local spot = figure.Spot
		if spot then
			local color = if lit then LIT else SHADE
			if spot.Color ~= color then
				spot.Color = color
				spot.Transparency = if lit then 0.1 else 0.6
				spot.Size = if lit then Vector3.new(0.3, 5.8, 5.8) else Vector3.new(0.3, 4.7, 4.7)
			end
			put(spot, CFrame.new(figure.X, figure.Y + 0.25, figure.Z) * CFrame.Angles(0, 0, math.pi / 2))
		end
	end

	local function drawGroup(group: Group, dt: number)
		local gone = group.Gone
		local cosine, sine = math.cos(group.Turn), math.sin(group.Turn)
		local many = #group.Figures
		local isMode = group.Look == "Mode"
		if isMode then
			table.clear(group.Men)
			many = group.Room
		end
		local gap = if battle then ranks * group.Gap elseif isMode then MODE_GAP else GAP
		local thrust = battle ~= nil and group.Fighting and group.Look ~= "Archers"
		for index = 1, many do
			local sx, sz = seat(index, many, gap)
			local x, z = group.X + sx * cosine + sz * sine, group.Z - sx * sine + sz * cosine
			if isMode then
				table.insert(group.Men, CFrame.new(x, group.Y, z) * CFrame.Angles(0, group.Turn, 0))
				continue
			end
			local figure = group.Figures[index]
			local turn, lift, lean, roll = group.Turn, 0, 0, 0
			if gone then
				-- Every man for himself, hands up, away from the fight
				local way = group.Turn + math.pi + math.sin(figure.Phase) * 0.7
				figure.X -= math.sin(way) * FLEE_SPEED * dt
				figure.Z -= math.cos(way) * FLEE_SPEED * dt
				turn, lift = way, math.abs(math.sin(clock * 13 + figure.Phase)) * 0.7 * BIG
			else
				local follow = 1 - math.exp(-dt * 6)
				if thrust then
					-- They go at them one after the other, and fall back into the rank
					local out = math.max(0, math.sin(clock * 2.6 + figure.Phase * 3)) * 5
					x -= sine * out
					z -= cosine * out
				end
				figure.X += (x - figure.X) * follow
				figure.Z += (z - figure.Z) * follow
				if group.Moving then
					lift = math.abs(math.sin(clock * 9 + figure.Phase)) * 0.45 * BIG
					lean, roll = -0.1, math.sin(clock * 9 + figure.Phase) * 0.12
				elseif group.Fighting then
					local beat = math.sin(clock * 6 + figure.Phase * 2)
					lift, lean = math.max(0, beat) * 0.35 * BIG, -0.28 * math.max(0, beat)
				end
			end
			ground(figure)
			if above then
				putSoldier(figure, lift, turn, lean * 1.4, roll, gone == nil and chosen[group.Id] == true)
				continue
			end
			local frame = CFrame.new(figure.X, figure.Y + lift, figure.Z)
				* CFrame.Angles(0, turn, 0)
				* CFrame.Angles(lean, 0, 0)
			put(figure.Part, frame * middle)
			if figure.Tool then
				put(figure.Tool, frame * grown(TOOLS[figure.Look].At))
			end
		end
	end

	-- Squads -------------------------------------------------------------------------------------------------------------

	local function newGroup(squad: WarView.Squad): Group
		local color = colorOf(squad.Side)
		local kind = kinds[squad.Kind]
		local look = if kind then kind.Look else "Spears"
		local staff = newPart("Pole", Vector3.new(0.8, staffHigh, 0.8), Theme.Wood, folder)
		local cloth = newPart("Banner", Vector3.new(0.3, flag, flag * 1.5), color, folder)
		local tag = newTag(staff, if above then 46 else 40, 30, staffHigh / 2 + 2.5, LOOK.Within)
		local back: Frame = Kit.new("Frame", {
			Name = "Back",
			BackgroundColor3 = color:Lerp(Theme.Shade, 0.25),
			Position = UDim2.fromScale(0.5, 0),
			AnchorPoint = Vector2.new(0.5, 0),
			Size = UDim2.fromOffset(24, 22),
			Parent = tag,
		})
		Kit.Corner(back, 5)
		local edge = Kit.Stroke(back, Theme.Shade, 1.5)
		edge.Name = "Edge"
		WarIcons.Draw(
			Kit.Box({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(18, 18),
				Parent = back,
			}),
			look
		)
		return {
			Id = squad.Id,
			Look = look,
			Side = squad.Side,
			Color = color,
			X = squad.X,
			Z = squad.Z,
			Turn = squad.Turn,
			Figures = {},
			Room = 0,
			Seen = 0,
			Men = {},
			Pole = staff,
			Cloth = cloth,
			Tag = tag,
			Bar = bar(tag, UDim2.new(0, 0, 1, if above then -7 else -5), UDim2.new(1, 0, 0, if above then 7 else 5)),
			Y = groundAt(squad.X, squad.Z),
			Far = 0,
			Gap = 1,
			Shoots = clock + math.random(),
			Dust = clock + math.random(),
			Fighting = false,
			Moving = false,
			Gone = nil,
		}
	end

	local function dropGroup(id: number)
		local group = groups[id]
		if group then
			for _, figure in group.Figures do
				giveBack(figure)
			end
			group.Pole:Destroy()
			group.Cloth:Destroy()
			groups[id] = nil
		end
	end

	-- The nearest squads get their men first
	local function pick()
		local level = Settings.Level()
		local budget: any = if battle then LOOK.Field else LOOK
		local left: number, each: number = budget.Figures[level], budget.PerSquad[level]
		local at = eye()
		local list: { Group } = {}
		for _, group in groups do
			group.Far = math.sqrt((group.X - at.X) ^ 2 + (group.Z - at.Z) ^ 2 + (group.Y - at.Y) ^ 2)
			table.insert(list, group)
		end
		table.sort(list, function(a: Group, b: Group): boolean
			return a.Far < b.Far
		end)
		for _, group in list do
			local squad = view.Squads[group.Id]
			local room = 0
			if group.Gone then
				room = #group.Figures
			elseif squad and group.Far < LOOK.Within then
				local full = if battle then math.min(each, squad.Most) else each
				room = math.min(left, math.clamp(math.ceil(squad.Men / squad.Most * full), 1, squad.Men))
			end
			left -= room
			group.Room = room
			if group.Look == "Mode" then
				continue
			end
			while #group.Figures > room do
				local figure = table.remove(group.Figures) :: Figure
				setBehind(figure, nil)
				if battle and squad and squad.Men < group.Seen and #runners < 40 then
					local way = group.Turn + math.pi + (math.random() - 0.5)
					table.insert(runners, { Figure = figure, Way = way, Age = 0 })
				else
					giveBack(figure)
				end
			end
			group.Seen = if squad then squad.Men else 0
			while #group.Figures < room do
				local sx, sz = seat(#group.Figures + 1, room, GAP)
				table.insert(group.Figures, takeFigure(group.Look, group.Color, group.X + sx, group.Z + sz))
			end
		end
	end

	local function stepRunners(dt: number)
		for index = #runners, 1, -1 do
			local one = runners[index]
			local figure = one.Figure
			one.Age += dt
			if one.Age > FLEE_SECONDS then
				giveBack(figure)
				table.remove(runners, index)
				continue
			end
			figure.X -= math.sin(one.Way) * FLEE_SPEED * dt
			figure.Z -= math.cos(one.Way) * FLEE_SPEED * dt
			ground(figure)
			local lift = math.abs(math.sin(clock * 13 + figure.Phase)) * 0.7 * BIG
			if above then
				putSoldier(figure, lift, one.Way, 0, 0, false)
				continue
			end
			put(figure.Part, CFrame.new(figure.X, figure.Y + lift, figure.Z) * CFrame.Angles(0, one.Way, 0) * middle)
			if figure.Tool then
				put(figure.Tool, HIDDEN) -- he has dropped it
			end
		end
	end

	-- An arrow of a squad that shoots, at whoever is nearest of the enemies it can reach
	local function shoot(group: Group)
		local squad = view.Squads[group.Id]
		local kind = if squad then kinds[squad.Kind] else nil
		if squad == nil or kind == nil or kind.Reach <= WarConfig.Line.Reach or #group.Figures == 0 then
			return
		end
		local to: Vector3?, least = nil, kind.Reach * 1.35
		for id, foe in view.Squads do
			local other = groups[id]
			local far = math.sqrt((foe.X - squad.X) ^ 2 + (foe.Z - squad.Z) ^ 2)
			if other and far < least and WarView.Enemies(view, squad.Side, foe.Side) then
				local man = if #other.Figures > 0 then other.Figures[math.random(#other.Figures)] else nil
				to = if man
					then Vector3.new(man.X, man.Y + LOOK.Tall / 2, man.Z)
					else Vector3.new(foe.X, other.Y + 4, foe.Z)
				least = far
			end
		end
		if to == nil then
			for _, body in view.Bodies do
				local far = math.sqrt((body.X - squad.X) ^ 2 + (body.Z - squad.Z) ^ 2) - body.Radius
				if far < least and not body.Down and WarView.Enemies(view, squad.Side, body.Side) then
					to = Vector3.new(body.X, groundAt(body.X, body.Z) + body.Radius, body.Z)
					least = far
				end
			end
		end
		if to == nil then
			return
		end
		local goal = to :: Vector3
		local man = group.Figures[math.random(#group.Figures)]
		local from = Vector3.new(man.X, man.Y + LOOK.Tall * 0.8, man.Z)
		local long = (goal - from).Magnitude
		local seconds = 0.35 + long / 130
		local part = newPart("Arrow", Vector3.new(0.3, 0.3, 4.4), Theme.Wood, folder)
		arrows += 1
		local function at(share: number): Vector3
			return from:Lerp(goal, share) + Vector3.new(0, math.sin(share * math.pi) * long * 0.2, 0)
		end
		table.insert(effects, {
			Step = function(age: number): boolean
				local share = math.min(1, age / seconds)
				part.CFrame = CFrame.lookAt(at(share), at(share + 0.03))
				return share < 1
			end,
			Age = 0,
			End = function()
				arrows -= 1
				part:Destroy()
			end,
		})
	end

	local function stepGroup(group: Group, dt: number)
		local squad = view.Squads[group.Id]
		local gone = group.Gone
		if gone then
			group.Gone = gone + dt
			if gone + dt > FLEE_SECONDS then
				dropGroup(group.Id)
				return
			end
		elseif squad then
			local dx, dz = squad.X - group.X, squad.Z - group.Z
			local follow = if dx * dx + dz * dz > JUMP * JUMP then 1 else 1 - math.exp(-dt * SMOOTH)
			group.X += dx * follow
			group.Z += dz * follow
			local turn = (squad.Turn - group.Turn + math.pi) % (math.pi * 2) - math.pi
			group.Turn += turn * (1 - math.exp(-dt * 5))
			group.Fighting, group.Moving = squad.Fighting, squad.Moving
			local form = WarConfig.Forms[squad.Form]
			if form then
				group.Gap += (form.Gap - group.Gap) * (1 - math.exp(-dt * 3))
			end
			if battle and group.Fighting and clock >= group.Shoots then
				group.Shoots = clock + 0.25 + math.random() * 0.4
				if arrows < (LOOK.Field.Arrows :: any)[Settings.Level()] then
					shoot(group)
				end
			end
			if above and group.Fighting and clock >= group.Dust and #group.Figures > 0 then
				group.Dust = clock + LOOK.Above.Fight * (0.7 + math.random() * 0.6)
				local man = group.Figures[math.random(#group.Figures)]
				local much = Settings.Particles()
				if group.Look ~= "Archers" then
					Puffs.Burst(CFrame.new(man.X, man.Y + 1, man.Z), 5, 4 * much, 3 * much)
				end
			end
		end
		if group.Far < LOOK.Within * 1.1 then
			local y = groundAt(group.X, group.Z)
			group.Y += (y - group.Y) * math.min(1, dt * 8)
			if gone then
				put(group.Pole, HIDDEN)
				put(group.Cloth, HIDDEN)
			else
				local foot = CFrame.new(group.X, group.Y, group.Z) * CFrame.Angles(0, group.Turn, 0)
				put(group.Pole, foot * CFrame.new(0, staffHigh / 2, 0))
				put(
					group.Cloth,
					foot
						* CFrame.new(0, staffHigh - flag / 2 - 0.4, flag * 0.75 + 0.4)
						* CFrame.Angles(0, math.sin(clock * 2.3 + group.Id) * 0.12, 0)
				)
			end
		end
		drawGroup(group, dt)
	end

	-- Where the men of a squad stand, for a mode that draws them itself
	function field.MenAt(id: number): { CFrame }
		local group = groups[id]
		return if group and not group.Gone then group.Men else {}
	end

	function field.SquadAt(id: number): Vector3?
		local group = groups[id]
		return if group then Vector3.new(group.X, group.Y, group.Z) else nil
	end

	-- Bodies -------------------------------------------------------------------------------------------------------------

	local function golemHost(body: WarView.Body): Model?
		return if body.Kind == "Golem" and type(body.Tag) == "number" then hostOf(body.Tag) else nil
	end

	function field.BodyAt(id: number): CFrame?
		local body, name = view.Bodies[id], names[id]
		if body == nil or name == nil then
			return nil
		end
		return CFrame.new(name.X, groundAt(name.X, name.Z), name.Z)
	end

	local function stepName(id: number, name: Name, dt: number)
		local body = view.Bodies[id]
		if body == nil then
			return
		end
		local dx, dz = body.X - name.X, body.Z - name.Z
		local follow = if dx * dx + dz * dz > JUMP * JUMP then 1 else 1 - math.exp(-dt * SMOOTH)
		name.X += dx * follow
		name.Z += dz * follow
		local host = golemHost(body)
		local head = if host then host:FindFirstChild("Head") else nil
		if head and head:IsA("BasePart") then
			name.X, name.Z = head.Position.X, head.Position.Z
			put(name.Part, CFrame.new(head.Position + Vector3.new(0, body.Radius * 0.9 + 6, 0)))
		else
			put(name.Part, CFrame.new(name.X, groundAt(name.X, name.Z) + body.Radius * 2 + 6, name.Z))
		end
	end

	-- Places -------------------------------------------------------------------------------------------------------------

	local function newRing(place: WarView.Place): Ring
		local own = Instance.new("Folder")
		own.Name = place.Id
		own.Parent = folder
		local parts: { BasePart } = {}
		local long = 2 * math.pi * place.Radius / SEGMENTS * 0.62
		for index = 1, SEGMENTS do
			local turn = index / SEGMENTS * math.pi * 2
			local x, z = place.X + math.sin(turn) * place.Radius, place.Z - math.cos(turn) * place.Radius
			local part = newPart("Ring", Vector3.new(long, 1.4, 1.8), Theme.Stone, own)
			part.CFrame = CFrame.new(x, groundAt(x, z) + 0.4, z) * CFrame.Angles(0, -turn, 0)
			table.insert(parts, part)
		end
		-- The banner of whoever holds it, on the ring's north side
		local x, z = place.X, place.Z - place.Radius
		local foot = CFrame.new(x, groundAt(x, z), z)
		local pole = newPart("Pole", Vector3.new(1, 30, 1), Theme.Wood, own)
		pole.CFrame = foot * CFrame.new(0, 15, 0)
		local cloth = newPart("Banner", Vector3.new(11, 7, 0.4), Theme.Stone, own)
		cloth.CFrame = foot * CFrame.new(5.8, 26, 0)
		local tag = newTag(pole, 150, 34, 20, RING_WITHIN)
		local label = Kit.Label({
			Name = "Name",
			Heading = true,
			TextSize = 15,
			TextColor3 = Theme.OnColor,
			TextXAlignment = Enum.TextXAlignment.Center,
			Size = UDim2.fromScale(1, 1),
			Parent = tag,
		})
		Kit.Outline(label, 2)
		return { Folder = own, Parts = parts, Cloth = cloth, Tag = tag, Name = label, Colors = {} }
	end

	local function paintRing(ring: Ring, place: WarView.Place)
		local owner = colorOf(place.Owner)
		local taker = if place.Taker then colorOf(place.Taker) else owner
		local taken = math.floor(place.Share * SEGMENTS + 0.5)
		for index, part in ring.Parts do
			local color = if index <= taken then taker else owner
			if ring.Colors[index] ~= color then
				ring.Colors[index] = color
				part.Color = color
			end
		end
		ring.Cloth.Color = owner
		ring.Name.Text = if place.Share > 0 then `{place.Name} {math.floor(place.Share * 100)}%` else place.Name
	end

	local function lookAtPlaces()
		local at = eye()
		for id, ring in rings do
			local place = view.Places[id]
			if place == nil or (place.X - at.X) ^ 2 + (place.Z - at.Z) ^ 2 > (RING_WITHIN * 1.1) ^ 2 then
				ring.Folder:Destroy()
				rings[id] = nil
			end
		end
		for id, place in view.Places do
			if (place.X - at.X) ^ 2 + (place.Z - at.Z) ^ 2 < RING_WITHIN ^ 2 then
				local ring = rings[id]
				if ring == nil then
					local made = newRing(place)
					rings[id], ring = made, made
				end
				paintRing(ring :: Ring, place)
			end
		end
	end

	-- Whose men something covers: one squad a frame, that is each of them a few times a second
	local function lookBehind()
		local camera = workspace.CurrentCamera
		if behind == nil or camera == nil then
			return
		end
		local id, group = next(groups, if behindOf and groups[behindOf] then behindOf else nil)
		behindOf = id
		if group == nil or group.Gone then
			return
		end
		local eyeAt = camera.CFrame.Position
		local golems: { Behind.Golem } = {}
		for bodyId, body in view.Bodies do
			local name = names[bodyId]
			if name and body.Kind == "Golem" and not body.Down then
				table.insert(golems, { X = name.X, Y = groundAt(name.X, name.Z), Z = name.Z, Radius = body.Radius })
			end
		end
		local chest = LOOK.Above.Man * 1.5
		local near = (behind :: any).Near(Vector3.new(group.X, group.Y + chest, group.Z), eyeAt, 30)
		for _, figure in group.Figures do
			local at = Vector3.new(figure.X, figure.Y + chest, figure.Z)
			setBehind(figure, if (behind :: any).Covered(at, eyeAt, near, golems) then group.Side else nil)
		end
	end

	-- What happens -------------------------------------------------------------------------------------------------------

	local function addEffect(step: (age: number) -> boolean, ending: () -> ())
		table.insert(effects, { Step = step, Age = 0, End = ending })
	end

	local function disc(x: number, z: number, radius: number, color: Color3, clear: number): BasePart
		local part = newPart("Circle", Vector3.new(0.5, radius * 2, radius * 2), color, folder, Enum.PartType.Cylinder)
		part.Transparency = clear
		part.CFrame = CFrame.new(x, groundAt(x, z) + 0.6, z) * CFrame.Angles(0, 0, math.pi / 2)
		return part
	end

	-- Where an order goes
	function field.Mark(x: number, z: number, color: Color3)
		local part = disc(x, z, 20, color, 0.35)
		addEffect(function(age: number): boolean
			local wide = 40 * (1 - age / 0.7)
			part.Size = Vector3.new(0.5, math.max(1, wide), math.max(1, wide))
			return age < 0.7
		end, function()
			part:Destroy()
		end)
	end

	local function shakeFrom(x: number, z: number, strength: number)
		local at = eye()
		local far = math.sqrt((x - at.X) ^ 2 + (z - at.Z) ^ 2)
		if far < 500 then
			onShake(strength * (1 - far / 500))
		end
	end

	local function wind(event: any, move: any)
		local mine = not WarView.Enemies(view, me, event.Side)
		local part = disc(event.X, event.Z, event.Amount, if mine then Theme.Honey else Theme.Berry, 0.65)
		local rock: BasePart? = nil
		local from = Vector3.zero
		if event.Kind == "WindThrow" then
			local body = view.Bodies[event.Body]
			local host = if body then golemHost(body) else nil
			local hand = if host then host:FindFirstChild("RightHand") else nil
			from = if hand and hand:IsA("BasePart")
				then hand.Position
				elseif body then Vector3.new(body.X, groundAt(body.X, body.Z) + 40, body.Z)
				else Vector3.new(event.X, 60, event.Z)
			rock = newPart("Rock", Vector3.one * 9, ROCK, folder, Enum.PartType.Ball)
		end
		local to = Vector3.new(event.X, groundAt(event.X, event.Z), event.Z)
		addEffect(function(age: number): boolean
			local share = math.min(1, age / move.WindUp)
			part.Transparency = 0.75 - 0.35 * share
			if event.Kind == "WindStomp" then
				local at = field.BodyAt(event.Body)
				if at then
					part.CFrame = at * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.pi / 2)
				end
			elseif rock then
				local flown = math.clamp((share - 0.3) / 0.7, 0, 1)
				local high = math.sin(flown * math.pi) * (20 + (to - from).Magnitude * 0.18)
				rock.CFrame = CFrame.new(from:Lerp(to, flown) + Vector3.new(0, high, 0))
					* CFrame.Angles(age * 5, age * 3, 0)
			end
			return age < move.WindUp + 0.2
		end, function()
			part:Destroy()
			if rock then
				rock:Destroy()
			end
		end)
	end

	function field.Event(event: any)
		local kind = event.Kind
		if kind == "WindStomp" then
			wind(event, MOVES.Stomp)
		elseif kind == "WindThrow" then
			wind(event, MOVES.Throw)
		elseif kind == "Stomp" or kind == "Throw" then
			local at = Vector3.new(event.X, groundAt(event.X, event.Z), event.Z)
			local dust = 26 * Settings.Particles()
			Puffs.Burst(CFrame.new(at), event.Amount * 0.9, dust, dust * 0.3)
			shakeFrom(event.X, event.Z, if kind == "Stomp" then 0.5 else 0.3)
			play(if kind == "Stomp" then "Landed" else "Broken", at)
		elseif kind == "SquadLost" or kind == "SquadFled" then
			local group = groups[event.Squad]
			if group and group.Gone == nil then
				group.Gone = 0
				for _, figure in group.Figures do
					setBehind(figure, nil)
				end
				group.Tag.Enabled = false
			end
		end
	end

	-- All of it ----------------------------------------------------------------------------------------------------------

	function field.Start(newView: WarView.View, newKinds: { [string]: WarConfig.Kind }, newMe: number)
		view, kinds, me = newView, newKinds, newMe
	end

	-- After every state from the server
	function field.Update()
		for id, squad in view.Squads do
			local group = groups[id]
			if group == nil then
				local made = newGroup(squad)
				groups[id], group = made, made
				pickIn = 0
			end
			local now = group :: Group
			setBar(now.Bar, squad.Men / squad.Most)
		end
		for id, group in groups do
			if view.Squads[id] == nil and group.Gone == nil then
				dropGroup(id)
			end
		end
		for id, body in view.Bodies do
			local name = names[id]
			if name == nil then
				local part = newPart("Name", Vector3.one, Theme.Shade, folder)
				part.Transparency = 1
				local tag = newTag(part, 130, 34, 0, 1600)
				local label = Kit.Label({
					Name = "Text",
					Heading = true,
					TextSize = 14,
					TextColor3 = Theme.OnColor,
					TextXAlignment = Enum.TextXAlignment.Center,
					TextTruncate = Enum.TextTruncate.AtEnd,
					Size = UDim2.new(1, 0, 0, 20),
					Parent = tag,
				})
				Kit.Outline(label, 2)
				local made: Name = {
					Part = part,
					Tag = tag,
					Label = label,
					Bar = bar(tag, UDim2.fromOffset(15, 23), UDim2.new(1, -30, 0, 8)),
					X = body.X,
					Z = body.Z,
				}
				names[id], name = made, made
			end
			local now = name :: Name
			now.Label.Text = if body.Down then `{body.Name} is down` else body.Name
			now.Label.TextColor3 = colorOf(body.Side):Lerp(Color3.new(1, 1, 1), 0.55)
			setBar(now.Bar, body.Health / body.Most)
		end
		for id, name in names do
			if view.Bodies[id] == nil then
				name.Part:Destroy()
				names[id] = nil
			end
		end
	end

	-- What the player looks at who sees the field from above
	function field.SetFocus(at: Vector3)
		focus = at
	end

	-- Where the men of a squad are drawn, at their chests; its middle when it is too far away for men
	function field.Stands(id: number): { Vector3 }
		local group = groups[id]
		local list: { Vector3 } = {}
		if group and not group.Gone then
			for _, man in group.Figures do
				table.insert(list, Vector3.new(man.X, man.Y + LOOK.Tall / 2, man.Z))
			end
			if #list == 0 then
				table.insert(list, Vector3.new(group.X, group.Y, group.Z))
			end
		end
		return list
	end

	-- How far a spot is from the nearest man of a squad
	function field.AwayFrom(id: number, x: number, z: number): number
		local group = groups[id]
		local least = math.huge
		if group and not group.Gone then
			least = math.sqrt((group.X - x) ^ 2 + (group.Z - z) ^ 2)
			for _, man in group.Figures do
				least = math.min(least, math.sqrt((man.X - x) ^ 2 + (man.Z - z) ^ 2))
			end
		end
		return least
	end

	-- Where the golem's rock would land if it were thrown now; nil: nowhere
	function field.SetAim(x: number?, z: number?)
		local spot = aimDisc
		if x and z then
			if spot == nil then
				local wide = MOVES.Throw.Radius * 2
				local made = newPart("Aim", Vector3.new(0.4, wide, wide), Theme.Berry, folder, Enum.PartType.Cylinder)
				made.Transparency = 0.6
				aimDisc, spot = made, made
			end
			(spot :: BasePart).CFrame = CFrame.new(x, groundAt(x, z) + 0.45, z) * CFrame.Angles(0, 0, math.pi / 2)
		elseif spot then
			spot.CFrame = HIDDEN
		end
	end

	function field.SetChosen(new: { [number]: boolean }, golem: boolean?)
		chosen, ringOn = new, golem == true
	end

	local function drawCircles()
		if above then
			-- Every man has a spot of his own; the golem a wide one
			local ring = golemRing
			local at: CFrame? = nil
			local wide = 0
			for id, body in view.Bodies do
				if ringOn and body.Side == me and body.Kind == "Golem" and not body.Down then
					at, wide = field.BodyAt(id), body.Radius * 2.5
				end
			end
			if at and ring == nil then
				local made = newPart("Chosen", Vector3.new(0.4, wide, wide), LIT, folder, Enum.PartType.Cylinder)
				made.Transparency = 0.45
				golemRing, ring = made, made
			end
			if ring then
				put(ring, if at then at * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.pi / 2) else HIDDEN)
			end
			return
		end
		local index = 0
		for id in chosen do
			local group = groups[id]
			if group and not group.Gone then
				index += 1
				if index > #circles then
					local new = newPart(
						"Chosen",
						Vector3.new(0.4, CIRCLE, CIRCLE),
						Theme.OnColor,
						folder,
						Enum.PartType.Cylinder
					)
					new.Transparency = if battle then 0.8 else 0.6
					if battle then
						new.Size = Vector3.new(0.4, CIRCLE * 0.85, CIRCLE * 0.85)
					end
					circles[index] = new
				end
				local circle = circles[index]
				put(circle, CFrame.new(group.X, group.Y + 0.4, group.Z) * CFrame.Angles(0, 0, math.pi / 2))
			end
		end
		for other = index + 1, #circles do
			put(circles[other], HIDDEN)
		end
	end

	function field.Step(dt: number)
		clock += dt
		pickIn -= dt
		if pickIn <= 0 then
			pickIn = PICK_EVERY
			pick()
			lookAtPlaces()
		end
		table.clear(moved)
		table.clear(frames)
		for _, group in groups do
			stepGroup(group, dt)
		end
		stepRunners(dt)
		for id, name in names do
			stepName(id, name, dt)
		end
		drawCircles()
		lookBehind()
		if #moved > 0 then
			workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
		for index = #effects, 1, -1 do
			local effect = effects[index]
			effect.Age += dt
			if not effect.Step(effect.Age) then
				effect.End()
				table.remove(effects, index)
			end
		end
	end

	-- When there is another picture quality, or the men's shapes have come
	function field.Rebuild()
		for _, group in groups do
			for _, figure in group.Figures do
				giveBack(figure)
			end
			table.clear(group.Figures)
		end
		for _, one in runners do
			giveBack(one.Figure)
		end
		table.clear(runners)
		for _, pool in free do
			for _, figure in pool do
				figure.Part:Destroy()
				if figure.Tool then
					figure.Tool:Destroy()
				end
				if figure.Spot then
					figure.Spot:Destroy()
				end
			end
		end
		table.clear(free)
		pickIn = 0
	end
	Meshes.When(if above then ARMY else SET, function()
		if folder.Parent then
			field.Rebuild()
		end
	end)

	function field.Destroy()
		table.clear(groups)
		table.clear(effects)
		folder:Destroy()
	end
	return field
end

return WarField
