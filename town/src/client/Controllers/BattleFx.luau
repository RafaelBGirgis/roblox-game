--!strict
-- Everything a fight looks and sounds like, drawn from the server's BattleEvents: shots and their arcs, shoves,
-- stomps, planks and tiny people flying off a house and sailing home under a parachute. Decides nothing.
--
-- Each short-lived thing is a list of pooled parts and a function that moves it; one loop runs them all.
local GuiService = game:GetService("GuiService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BattleConfig = require(Shared.Config.BattleConfig)
local BattleFxConfig = require(Shared.Config.BattleFxConfig)
local Body = require(Shared.Body)
local BodyConfig = require(Shared.Config.BodyConfig)
local Grid = require(Shared.Grid)
local GridConfig = require(Shared.Config.GridConfig)
local KingdomSim = require(Shared.Sim.KingdomSim)
local KingdomTypes = require(Shared.KingdomTypes)
local Remotes = require(Shared.Remotes)
local StyleConfig = require(Shared.Config.StyleConfig)
local Types = require(Shared.Types)

local Client = script.Parent.Parent
local Feel = require(Client:WaitForChild("Ui").Feel)
local UiKit = require(Client.Ui.Kit)
local Theme = require(Client.Ui.Theme)
local Battle = Client:WaitForChild("Battle")
local Figures = require(Battle.Figures)
local PartPool = require(Battle.PartPool)
local Poses = require(Battle.Poses)

type BattleEvent = Types.BattleEvent
type KingdomState = KingdomTypes.KingdomState
type Held = { Part: BasePart, Offset: CFrame }
type Thing = {
	Held: { Held },
	Born: number,
	-- Moves the parts; false when it is over.
	Step: (thing: Thing, age: number, dt: number) -> boolean,
	Person: boolean?,
}
type Shot = { From: number?, Look: string, Radius: number, Position: Vector3, Done: boolean, DoneAt: number? }
type Aura = { Bubble: BasePart?, Stars: { BasePart }, Ice: { BasePart } }
type Popup = { Part: Part, Gui: BillboardGui, Label: TextLabel, Until: number, From: Vector3 }

local BattleFx = { Priority = 66 }

local RULES = BattleConfig.Rules
local FX = BattleFxConfig
local COLORS = BattleFxConfig.Colors
local POPUPS = 8
local POPUP_SECONDS = 0.9

local player = Players.LocalPlayer :: Player
local random = Random.new()
local store: any = nil
local battle: any = nil
local cameras: any = nil
local sounds: any = nil
local stage: any = nil

local things: { Thing } = {}
local shots: { Shot } = {}
local auras: { [number]: Aura } = {}
local bracing: { [number]: boolean } = {}
local popups: { Popup } = {}
local predicted: { [string]: number } = {}
local people = 0

-- Small helpers ---------------------------------------------------------------------------------------------------

local function between(low: number, high: number): number
	return random:NextNumber(low, high)
end

local function anywhere(): Vector3
	return random:NextUnitVector()
end

local function anyColor(list: { Color3 }): Color3
	return list[random:NextInteger(1, #list)]
end

local function eyeDistance(position: Vector3): number
	local camera = workspace.CurrentCamera
	return if camera then (camera.CFrame.Position - position).Magnitude else math.huge
end

local function play(name: string, position: Vector3?)
	if sounds == nil then
		return
	end
	local loudness = 1
	if position then
		loudness = math.clamp(1 - eyeDistance(position) / FX.HearStuds, 0, 1)
	end
	if loudness > 0.05 then
		sounds.Play(name, loudness)
	end
end

-- How many of `count` bits of dust to draw here.
local function some(count: number, position: Vector3): number
	if GuiService.ReducedMotionEnabled then
		count *= FX.ReducedShare
	end
	if eyeDistance(position) > FX.FarFrom then
		count *= 0.5
	end
	return math.max(1, math.floor(count + 0.5))
end

local function hostOf(townId: number?): Model?
	return if townId and store then store.HostOf(townId) else nil
end

local function chest(host: Model): Vector3
	local part = host:FindFirstChild("UpperTorso")
	return if part and part:IsA("BasePart") then part.Position else host:GetPivot().Position
end

local function soles(host: Model): Vector3
	local root = host.PrimaryPart or host:FindFirstChild("HumanoidRootPart")
	local middle = if root and root:IsA("BasePart") then root.Position else host:GetPivot().Position
	return middle - Vector3.new(0, BodyConfig.StandUnits * Body.Scale(host), 0)
end

local function facing(host: Model): Vector3
	local look = host:GetPivot().LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
end

-- The isle, without the giants on it.
local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Exclude
local castListed = -math.huge

local function castWorld(from: Vector3, way: Vector3): RaycastResult?
	if os.clock() - castListed > 1 then
		castListed = os.clock()
		castParams.FilterDescendantsInstances = CollectionService:GetTagged("TownHost")
	end
	return workspace:Raycast(from, way, castParams)
end

local function forget(thing: Thing)
	for _, held in thing.Held do
		PartPool.Give(held.Part)
	end
	table.clear(thing.Held)
	if thing.Person then
		people -= 1
	end
end

local function add(held: { Held }, step: (Thing, number, number) -> boolean, isPerson: boolean?)
	table.insert(things, { Held = held, Born = os.clock(), Step = step, Person = isPerson })
end

local function place(thing: Thing, frame: CFrame)
	for _, held in thing.Held do
		PartPool.Move(held.Part, frame * held.Offset)
	end
end

-- All parts of a figure, `size` studs big; nil when the pool is at its limit.
local function figure(pieces: { Figures.Piece }, size: number, limit: number): { Held }?
	local held: { Held } = {}
	for _, piece in pieces do
		local part = PartPool.Take(piece.Shape, piece.Size * size, piece.Color, piece.Transparency or 0, limit)
		if part == nil then
			for _, one in held do
				PartPool.Give(one.Part)
			end
			return nil
		end
		if piece.Neon then
			part.Material = Enum.Material.Neon
		end
		table.insert(held, { Part = part, Offset = piece.At.Rotation + piece.At.Position * size })
	end
	return held
end

-- Dust, planks, rings ---------------------------------------------------------------------------------------------

-- A round puff that swells and fades.
local function puff(position: Vector3, velocity: Vector3, size: number, color: Color3, seconds: number)
	local part = PartPool.Take("Ball", Vector3.one * size * 0.5, color, 0.15, FX.MaxDecorParts)
	if part == nil then
		return
	end
	add({ { Part = part, Offset = CFrame.identity } }, function(thing, age, dt)
		local t = age / seconds
		if t >= 1 then
			return false
		end
		velocity *= math.exp(-dt * 3)
		position += velocity * dt
		part.Size = Vector3.one * size * (0.5 + 0.5 * math.sqrt(t))
		part.Transparency = 0.15 + 0.85 * t * t
		place(thing, CFrame.new(position))
		return true
	end)
end

local function puffs(position: Vector3, count: number, size: number, speed: number, color: Color3)
	for _ = 1, some(count, position) do
		local way = anywhere()
		way = Vector3.new(way.X, math.abs(way.Y), way.Z)
		puff(
			position + way * size * 0.3,
			way * speed * between(0.5, 1),
			size * between(0.7, 1.2),
			color,
			between(0.4, 0.7)
		)
	end
end

type Scrap = { Shape: PartPool.Shape, Size: Vector3, Color: Color3, Neon: boolean?, Gravity: number?, Seconds: number? }

-- A piece that is thrown, tumbles, bounces once or twice and shrinks away.
local function scrap(position: Vector3, velocity: Vector3, look: Scrap, floor: number?)
	local part = PartPool.Take(look.Shape, look.Size, look.Color, 0, FX.MaxDecorParts)
	if part == nil then
		return
	end
	if look.Neon then
		part.Material = Enum.Material.Neon
	end
	local seconds = (look.Seconds or 1.6) * between(0.8, 1.2)
	local gravity = look.Gravity or FX.Gravity
	local axis, speed = anywhere(), between(4, 12)
	local half = look.Size.Magnitude * 0.3
	add({ { Part = part, Offset = CFrame.identity } }, function(thing, age, dt)
		if age >= seconds then
			return false
		end
		velocity -= Vector3.new(0, gravity * dt, 0)
		position += velocity * dt
		if floor and position.Y < floor + half and velocity.Y < 0 then
			position = Vector3.new(position.X, floor + half, position.Z)
			velocity = Vector3.new(velocity.X * 0.5, -velocity.Y * 0.35, velocity.Z * 0.5)
			speed *= 0.5
		end
		local left = (seconds - age) / 0.35
		if left < 1 then
			part.Size = look.Size * math.max(0.05, left)
		end
		place(thing, CFrame.new(position) * CFrame.fromAxisAngle(axis, age * speed))
		return true
	end)
end

-- A flat ring of light running outwards. `up` is the way its flat side looks.
local function ring(position: Vector3, up: Vector3, radius: number, color: Color3, seconds: number)
	local part = PartPool.Take("Cylinder", Vector3.new(0.3, 1, 1), color, 0.4, FX.MaxParts)
	if part == nil then
		return
	end
	part.Material = Enum.Material.Neon
	-- A cylinder's flat side looks along its X
	local side = if math.abs(up.Y) > 0.9 then Vector3.new(1, 0, 0) else Vector3.new(0, 1, 0)
	local frame = CFrame.fromMatrix(position, up, side:Cross(up).Unit)
	add({ { Part = part, Offset = CFrame.identity } }, function(thing, age)
		local t = age / seconds
		if t >= 1 then
			return false
		end
		local wide = math.max(1, radius * 2 * (1 - (1 - t) ^ 2))
		part.Size = Vector3.new(0.3, wide, wide)
		part.Transparency = 0.4 + 0.6 * t
		place(thing, frame)
		return true
	end)
end

-- Somebody's Hit, in stars.
local function stars(position: Vector3, count: number, size: number, color: Color3)
	for _ = 1, some(count, position) do
		scrap(position, anywhere() * between(18, 40), {
			Shape = "Block",
			Size = Vector3.new(size, size, size * 0.4),
			Color = color,
			Neon = true,
			Gravity = 30,
			Seconds = 0.6,
		})
	end
end

-- Tiny people -----------------------------------------------------------------------------------------------------

-- Thrown off a house, down by parachute, a hop and a cheer. Nobody is ever hurt.
local function person(position: Vector3, velocity: Vector3, scale: number)
	if people >= FX.MaxPeople then
		return
	end
	local size = FX.PersonUnits * scale
	local held = figure(Figures.Person(random), size, FX.MaxDecorParts)
	if held == nil then
		return
	end
	people += 1
	local mode: "Air" | "Chute" | "Home" = "Air"
	local floor: number? = nil
	local since = 0
	local yaw = between(0, math.pi * 2)
	local axis = anywhere()
	local chute: Held? = nil
	add(held, function(thing, age, dt)
		since += dt
		if mode == "Air" then
			velocity -= Vector3.new(0, FX.Gravity * dt, 0)
			position += velocity * dt
			place(thing, CFrame.new(position) * CFrame.fromAxisAngle(axis, age * 9))
			if velocity.Y < -FX.ChuteFallSpeed then
				mode, since = "Chute", 0
				local ground = castWorld(position, Vector3.new(0, -400, 0))
				floor = if ground then ground.Position.Y else nil
				local canopy = figure({ Figures.Chute(random) }, size, FX.MaxDecorParts)
				if canopy then
					chute = canopy[1]
					table.insert(thing.Held, canopy[1])
				end
			end
		elseif mode == "Chute" then
			velocity = Vector3.new(velocity.X, 0, velocity.Z) * math.exp(-dt * 1.5)
				- Vector3.new(0, FX.ChuteFallSpeed, 0)
			position += velocity * dt
			local sway = math.sin(since * 3) * 0.3
			place(thing, CFrame.new(position) * CFrame.Angles(0, yaw, sway))
			if floor and position.Y <= floor then
				position = Vector3.new(position.X, floor, position.Z)
				mode, since = "Home", 0
				local canopy = chute
				if canopy then
					local index = table.find(thing.Held, canopy)
					if index then
						table.remove(thing.Held, index)
					end
					PartPool.Give(canopy.Part)
				end
			end
		else
			local hop = math.abs(math.sin(since * 9)) * size * 0.6
			place(thing, CFrame.new(position + Vector3.new(0, hop, 0)) * CFrame.Angles(0, yaw + since * 3, 0))
		end
		local over = (mode == "Home" and since > FX.CheerSeconds) or age > 9 or (floor == nil and age > 5)
		if over then
			puff(position + Vector3.new(0, size / 2, 0), Vector3.zero, size * 1.4, COLORS.Dust, 0.3)
		end
		return not over
	end, true)
end

-- Where a cell's floor is right now: as the city is drawn, or worked out when it is not.
-- With a `kind`: where a building of that kind stands, which on a mountain is as high as its highest cell.
local function groundOf(host: Model, id: GridConfig.GridId, cell: number, turn: number, kind: string?): Vector3?
	local renderer = stage and stage.Renderer
	local drawn: CFrame? = if renderer then renderer.CellCFrame(host, id, cell) else nil
	local frame = drawn or Grid.Mouth(host, id) or Grid.Look(host, id, cell, turn)
	if frame and kind then
		local higher = Grid.Stand(id, kind, cell, turn).Y - Grid.Place(id, cell).Y
		frame *= CFrame.new(0, higher * Body.Scale(host), 0)
	end
	return if frame then frame.Position else nil
end

-- A house, or an empty piece of land, loses planks, roof tiles and some surprised people.
local function townBurst(townId: number, buildingId: number?, grid: string?, at: Vector3?, strength: number)
	local host = hostOf(townId)
	local state = store.Get(townId) :: KingdomState?
	if host == nil then
		return
	end
	local scale = Body.Scale(host)
	local position = at
	if state and buildingId then
		for _, building in state.Buildings do
			if building.Id == buildingId then
				local ground = groundOf(host, building.Grid, building.Plot, building.Turn, building.Kind)
				if ground then
					position = ground + Vector3.new(0, 0.2 * scale, 0)
				end
				break
			end
		end
	elseif grid and position == nil then
		local id = grid :: GridConfig.GridId
		local land = GridConfig.Grids[id]
		if land then
			position = groundOf(host, id, Grid.Cell(id, (land.Columns + 1) // 2, (land.Rows + 1) // 2), 0)
		end
	end
	local from = position or chest(host)
	local culture = if state then KingdomSim.MainCulture(state) else nil
	local paint = if culture then StyleConfig.Cultures[culture :: Types.CultureId] else StyleConfig.Young
	local colors = { COLORS.Plank, paint.Trim, paint.Wall, paint.Roofs[1], paint.Roofs[2] }
	local away = from - chest(host)
	away = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 1, 0)
	local ground = castWorld(from, Vector3.new(0, -200, 0))
	local floor = if ground then ground.Position.Y else nil
	local unit = scale / 4
	for _ = 1, some(3 + strength * 9, from) do
		local size = Vector3.new(between(0.25, 0.45), between(0.12, 0.22), between(0.7, 1.4)) * unit
		local way = away * between(6, 16) + anywhere() * between(6, 14) + Vector3.new(0, between(14, 30), 0)
		scrap(from, way, { Shape = "Block", Size = size, Color = anyColor(colors) }, floor)
	end
	puffs(from, 3 + strength * 3, 1.6 * unit, 8, COLORS.Dust)
	for _ = 1, math.floor(strength * 2 + random:NextNumber()) do
		person(from, away * between(8, 18) + anywhere() * 5 + Vector3.new(0, between(26, 40), 0), scale)
	end
end

-- Shots -----------------------------------------------------------------------------------------------------------

local function splash(look: string, position: Vector3, radius: number)
	local paint = FX.Shots[look] or FX.Shots.Pebble
	local size = math.clamp(radius / 5, 0.8, 3)
	puffs(position, 5, size * 1.6, 12, paint.Third)
	if look == "Firework" or look == "Star" then
		ring(position, anywhere(), radius, paint.Third, 0.35)
		for _ = 1, some(12, position) do
			scrap(position, anywhere() * between(26, 44), {
				Shape = "Ball",
				Size = Vector3.one * size * 0.35,
				Color = if look == "Star" then paint.Second else anyColor(COLORS.Confetti),
				Neon = true,
				Gravity = 25,
				Seconds = 0.7,
			})
		end
		play("BattleBang", position)
		return
	end
	for _ = 1, some(6, position) do
		scrap(position, anywhere() * between(10, 22) + Vector3.new(0, 16, 0), {
			Shape = if look == "Ice" or look == "Crate" then "Block" else "Ellipsoid",
			Size = Vector3.new(0.7, 0.45, 0.55) * size,
			Color = if random:NextNumber() < 0.6 then paint.Main else paint.Second,
			Seconds = 0.8,
		})
	end
	play(if look == "Water" or look == "Fish" then "BattleSplash" else "BattleThud", position)
end

-- What shot this is, from the building that throws it: big ones look big.
local function radiusOf(event: BattleEvent): number
	local state = if event.From then store.Get(event.From) :: KingdomState? else nil
	if state and event.BuildingId then
		for _, building in state.Buildings do
			if building.Id == event.BuildingId then
				local weapon = BattleConfig.Weapons[building.Kind]
				if weapon and weapon.Shot then
					return weapon.Shot.Splash
				end
			end
		end
	end
	return 4
end

local function shoot(event: BattleEvent)
	local start, velocity = event.Start, event.Velocity
	if start == nil or velocity == nil or eyeDistance(start) > FX.DrawWithin then
		return
	end
	local look = if event.Look and FX.Shots[event.Look] then event.Look else "Pebble"
	local paint = FX.Shots[look]
	local host = hostOf(event.From)
	local scale = if host then Body.Scale(host) else 4
	local radius = radiusOf(event)
	local size = FX.ShotUnits * scale * math.clamp(0.6 + radius / 14, 0.8, 1.9)
	local held = figure(Figures.Shot(look), size, FX.MaxParts)
	if held == nil then
		return
	end
	local down = Vector3.new(0, -math.abs(event.Gravity or 0), 0)
	local seconds = event.Seconds or RULES.Volley.Range / math.max(1, velocity.Magnitude)
	local shot: Shot = { From = event.From, Look = look, Radius = radius, Position = start, Done = false }
	table.insert(shots, shot)
	local trail = 0
	puffs(start, 3, size, 10, COLORS.Dust)
	add(held, function(thing, age)
		if shot.Done then
			return false
		end
		local position = start + velocity * age + down * (age * age / 2)
		local step = position - shot.Position
		local ground = if step.Magnitude > 0.01 then castWorld(shot.Position, step) else nil
		if ground then
			shot.Done = true
			splash(look, ground.Position, radius)
			return false
		elseif age >= seconds then
			shot.Done = true
			splash(look, position, radius)
			return false
		end
		shot.Position = position
		local way = velocity + down * age
		local frame = CFrame.lookAlong(position, if way.Magnitude > 0.1 then way.Unit else Vector3.new(0, 0, -1))
		if look == "Fish" then
			frame *= CFrame.Angles(0, math.sin(age * 28) * 0.35, 0)
		elseif look == "Star" or look == "Firework" then
			frame *= CFrame.Angles(0, 0, age * 7)
		elseif look ~= "Water" and look ~= "Kite" then
			frame *= CFrame.Angles(-age * 7, 0, 0)
		end
		place(thing, frame)
		if age > trail then
			trail = age + if GuiService.ReducedMotionEnabled then 0.2 else 0.06
			puff(position, Vector3.zero, size * 0.6, paint.Third, 0.35)
		end
		return true
	end)
end

-- The shot that made this hit, and whether it was still flying: one shot can hit several giants, or burst on the
-- ground here a moment before the news of its hit arrives.
local function takeShot(from: number?, position: Vector3): (Shot?, boolean)
	local best: Shot?, nearest = nil, FX.ShotHitReach
	for _, shot in shots do
		if shot.From == from then
			local distance = (shot.Position - position).Magnitude
			if distance < nearest then
				best, nearest = shot, distance
			end
		end
	end
	if best == nil or best.Done then
		return best, false
	end
	best.Done = true
	best.Position = position
	return best, true
end

-- Numbers ---------------------------------------------------------------------------------------------------------

local function newPopup(): Popup
	local part = Instance.new("Part")
	part.Name = "BattleNumber"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(90, 34)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Parent = part
	local label = UiKit.Label({
		Heading = true,
		TextSize = 26,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = gui,
	})
	UiKit.new("UIStroke", { Color = Theme.Shade, Thickness = 2, Parent = label })
	part.Parent = workspace
	local entry: Popup = { Part = part, Gui = gui, Label = label, Until = 0, From = Vector3.zero }
	table.insert(popups, entry)
	return entry
end

local function popup(position: Vector3, text: string, color: Color3)
	local entry: Popup? = nil
	for _, one in popups do
		if entry == nil or one.Until < entry.Until then
			entry = one
		end
	end
	local used: Popup = if entry and (#popups >= POPUPS or entry.Until <= os.clock()) then entry else newPopup()
	used.Until = os.clock() + POPUP_SECONDS
	used.From = position
	used.Label.Text = text
	used.Label.TextColor3 = color
	used.Part.Position = position
	used.Gui.Enabled = true
end

local function stepPopups(now: number)
	for _, one in popups do
		if one.Gui.Enabled then
			local t = 1 - (one.Until - now) / POPUP_SECONDS
			if t >= 1 then
				one.Gui.Enabled = false
			else
				one.Part.Position = one.From + Vector3.new(0, 7 * math.sqrt(math.max(0, t)), 0)
			end
		end
	end
end

-- Moves -----------------------------------------------------------------------------------------------------------

local function shoveBurst(host: Model, way: Vector3)
	local scale = Body.Scale(host)
	local from = chest(host) + way * scale * 1.2
	task.delay(0.1, function()
		ring(from, way, 1.6 * scale, COLORS.Ring, 0.25)
		for _ = 1, some(6, from) do
			local spread = (way + anywhere() * 0.45).Unit
			puff(from, spread * between(40, 75), scale * 0.35, COLORS.Dust, between(0.3, 0.5))
		end
	end)
	Poses.Play(host, "Shove", 0.4)
	play("BattleSwing", from)
end

local function stompLand(host: Model)
	if host.Parent == nil then
		return
	end
	local scale = Body.Scale(host)
	local at = soles(host) + Vector3.new(0, 0.4, 0)
	local radius = RULES.Stomp.Range * scale
	ring(at, Vector3.new(0, 1, 0), radius, COLORS.Ring, 0.45)
	local count = some(14, at)
	for index = 1, count do
		local angle = index / count * math.pi * 2
		local way = Vector3.new(math.cos(angle), 0.12, math.sin(angle))
		-- A puff slows down to a third of its speed's way: this carries it to the edge of the ring
		puff(at + way * scale, way * radius * 3, scale * 0.6, COLORS.Dust, 0.6)
	end
	play("BattleStomp", at)
	if cameras and eyeDistance(at) < radius + 60 then
		cameras.Shake(FX.ShakeStomp)
	end
end

local function dashTrail(host: Model)
	local scale = Body.Scale(host)
	play("BattleDash", chest(host))
	local nextPuff = 0
	add({}, function(_, age)
		if host.Parent == nil or age > RULES.Dash.Seconds + 0.1 then
			return false
		end
		if age >= nextPuff then
			nextPuff = age + 0.04
			puff(soles(host) + Vector3.new(0, scale * 0.3, 0), anywhere() * 5, scale * 0.6, COLORS.Dust, 0.5)
			local middle = chest(host) + anywhere() * scale * 1.2
			puff(middle, Vector3.zero, scale * 0.25, COLORS.Ring, 0.3)
		end
		return true
	end)
end

local function setBrace(townId: number, on: boolean)
	if bracing[townId] == on then
		return
	end
	bracing[townId] = on
	local host = hostOf(townId)
	if host == nil then
		return
	end
	if on then
		Poses.Play(host, "Brace", RULES.Brace.MaxSeconds + 0.5)
		play("BattleBrace", chest(host))
	else
		Poses.Stop(host, "Brace")
	end
end

-- Draws the start of your own move at once, instead of after the trip to the server and back.
function BattleFx.Predict(move: Types.BattleMove, aim: Vector3)
	local host = hostOf(player.UserId)
	if host == nil then
		return
	end
	predicted[move] = os.clock()
	if move == "Shove" then
		shoveBurst(host, aim)
	elseif move == "Dash" then
		dashTrail(host)
	elseif move == "Stomp" then
		Poses.Play(host, "Stomp", RULES.Stomp.WindUp + 0.2)
	elseif move == "Volley" then
		Poses.Play(host, "Throw", 0.45)
	end
end

-- Did we draw this one already?
local function wasPredicted(event: BattleEvent): boolean
	local time = predicted[event.Kind]
	if event.From == player.UserId and time and os.clock() - time < 1 then
		predicted[event.Kind] = nil
		return true
	end
	return false
end

-- Events ----------------------------------------------------------------------------------------------------------

local handlers: { [string]: (event: BattleEvent) -> () } = {}

function handlers.Shove(event)
	local host = hostOf(event.From)
	if host and not wasPredicted(event) then
		shoveBurst(host, facing(host))
	end
end

function handlers.Stomp(event)
	local host = hostOf(event.From)
	if host == nil then
		return
	end
	-- The event comes at the start of the wind-up
	local wind = event.Seconds or RULES.Stomp.WindUp
	if not wasPredicted(event) then
		Poses.Play(host, "Stomp", wind + 0.2)
	end
	local at = soles(host)
	play("BattleWindUp", at)
	ring(at + Vector3.new(0, 0.3, 0), Vector3.new(0, 1, 0), Body.Scale(host) * 1.6, COLORS.Star, wind)
	task.delay(wind, stompLand, host)
end

function handlers.Dash(event)
	local host = hostOf(event.From)
	if host and not wasPredicted(event) then
		dashTrail(host)
	end
end

function handlers.BraceOn(event)
	if event.From then
		setBrace(event.From, true)
	end
end

function handlers.BraceOff(event)
	if event.From then
		setBrace(event.From, false)
	end
end

handlers.Shot = shoot

function handlers.Hit(event)
	local townId = event.To
	local host = hostOf(townId)
	if townId == nil or host == nil then
		return
	end
	local position = event.Position or chest(host)
	if eyeDistance(position) > FX.DrawWithin then
		return
	end
	local mine = townId == player.UserId
	local amount = event.Amount or 0
	local shot, flying = takeShot(event.From, position)
	local scale = Body.Scale(host)
	if shot then
		if flying then
			splash(shot.Look, position, shot.Radius)
		end
	else
		stars(position, 6, scale * 0.14, COLORS.Star)
		play("BattleHit", position)
	end
	if bracing[townId] then
		ring(position, (position - chest(host)).Unit, scale * 1.2, COLORS.Brace, 0.3)
		play("BattleClank", position)
	elseif amount > 0 then
		townBurst(townId, event.BuildingId, event.Grid, position, math.clamp(amount / 25, 0.1, 1))
	end
	if amount >= 0.5 and (mine or event.From == player.UserId) then
		popup(
			position + Vector3.new(0, scale * 0.5, 0),
			tostring(math.floor(amount + 0.5)),
			if mine then Theme.Berry else Theme.Honey
		)
	end
	if mine and cameras then
		cameras.Shake(math.clamp(amount / FX.ShakeDamage, 0.3, 1) * FX.ShakeHit)
		Feel.Buzz("Quake")
	end
end

function handlers.BuildingBroken(event)
	local host = hostOf(event.To)
	if event.To and host and eyeDistance(chest(host)) < FX.DrawWithin then
		townBurst(event.To, event.BuildingId, nil, nil, 1)
		play("Broken", chest(host))
	end
end

function handlers.Down(event)
	local host = hostOf(event.To)
	if event.To == nil or host == nil or eyeDistance(chest(host)) > FX.DrawWithin then
		return
	end
	local at = chest(host)
	setBrace(event.To, false)
	Poses.Play(host, "Dizzy", RULES.DownSeconds)
	stars(at, 14, Body.Scale(host) * 0.2, COLORS.Star)
	townBurst(event.To, nil, nil, at, 1)
	play("BattleDown", at)
	if event.To == player.UserId and cameras then
		cameras.Shake(1)
	end
end

function handlers.Fell(event)
	local host = hostOf(event.To)
	if event.To == nil or host == nil or eyeDistance(chest(host)) > FX.DrawWithin then
		return
	end
	local at, scale = chest(host), Body.Scale(host)
	puffs(at, 10, scale, 24, Color3.new(1, 1, 1))
	for _ = 1, 3 do
		person(at, anywhere() * 14 + Vector3.new(0, 60, 0), scale)
	end
	play("BattleFall", at)
end

function handlers.Back(event)
	local host = hostOf(event.To)
	if event.To and host and eyeDistance(chest(host)) < FX.DrawWithin then
		Poses.Stop(host, "Dizzy")
		stars(chest(host), 8, Body.Scale(host) * 0.14, COLORS.Safe)
		play("BattleBack", chest(host))
	end
end

function handlers.RoundStart()
	if battle and battle.IsFighting() then
		play("BattleStart")
	end
end

function handlers.RoundEnd(event)
	if not (battle and battle.IsFighting()) then
		return
	end
	play("BattleWin")
	local host = hostOf(event.To)
	if host == nil then
		return
	end
	Poses.Play(host, "Cheer", 3)
	local at, scale = chest(host) + Vector3.new(0, 3 * Body.Scale(host), 0), Body.Scale(host)
	for _ = 1, some(50, at) do
		scrap(at, anywhere() * between(10, 34) + Vector3.new(0, 20, 0), {
			Shape = "Block",
			Size = Vector3.new(0.18, 0.03, 0.26) * scale,
			Color = anyColor(COLORS.Confetti),
			Gravity = 28,
			Seconds = 2.6,
		})
	end
end

local function onEvents(events: { BattleEvent })
	local threw: { [number]: boolean } = {}
	for _, event in events do
		local handler = handlers[event.Kind]
		if handler == nil then
			continue
		end
		local ok, problem = pcall(handler, event)
		if not ok then
			warn(`[BattleFx] {event.Kind}: {problem}`)
		end
		local from = event.From
		if event.Kind == "Shot" and from and not threw[from] then
			threw[from] = true
			local host = hostOf(from)
			if host then
				play("BattleThrow", chest(host))
				if from ~= player.UserId then
					Poses.Play(host, "Throw", 0.45)
				end
			end
		end
	end
end

-- Bubbles, stars and cold feet ------------------------------------------------------------------------------------

local function giveAll(parts: { BasePart })
	for _, part in parts do
		PartPool.Give(part)
	end
	table.clear(parts)
end

local function dropAura(townId: number)
	local aura = auras[townId]
	if aura then
		if aura.Bubble then
			PartPool.Give(aura.Bubble)
		end
		giveAll(aura.Stars)
		giveAll(aura.Ice)
		auras[townId] = nil
	end
end

local function fill(parts: { BasePart }, wanted: number, shape: PartPool.Shape, size: number, color: Color3)
	while #parts > wanted do
		PartPool.Give(table.remove(parts) :: BasePart)
	end
	while #parts < wanted do
		local part = PartPool.Take(shape, Vector3.one * size, color, 0, FX.MaxParts)
		if part == nil then
			return
		end
		table.insert(parts, part)
	end
end

local function stepAura(fighter: Types.Fighter, host: Model, now: number)
	local id = fighter.TownId
	local aura: Aura = auras[id] or { Bubble = nil :: BasePart?, Stars = {}, Ice = {} }
	auras[id] = aura
	local scale = Body.Scale(host)
	local middle = chest(host)

	-- The shield while bracing, and the golden one just after coming in
	local safe = fighter.Status == "Safe"
	local bubble = aura.Bubble
	if safe or bracing[id] then
		if bubble == nil then
			bubble = PartPool.Take("Ellipsoid", Vector3.new(4.2, 6.2, 3.8) * scale, COLORS.Brace, 0.8, FX.MaxParts)
			aura.Bubble = bubble
		end
		if bubble then
			bubble.Color = if safe then COLORS.Safe else COLORS.Brace
			bubble.Transparency = 0.8 + math.sin(now * 6) * 0.04
			PartPool.Move(bubble, CFrame.new(middle - Vector3.new(0, 0.5 * scale, 0)))
		end
	elseif bubble then
		PartPool.Give(bubble)
		aura.Bubble = nil
	end

	fill(aura.Stars, if fighter.Status == "Down" then 4 else 0, "Block", scale * 0.22, COLORS.Star)
	for index, part in aura.Stars do
		local angle = now * 4 + index * math.pi / 2
		local orbit = Vector3.new(math.cos(angle) * 1.1, 2.6 + math.sin(now * 5 + index) * 0.1, math.sin(angle) * 1.1)
		PartPool.Move(part, CFrame.new(middle + orbit * scale) * CFrame.Angles(now * 3, angle, 0.8))
	end

	local slowed = fighter.SlowUntil > workspace:GetServerTimeNow()
	fill(aura.Ice, if slowed then 4 else 0, "Block", scale * 0.6, FX.Shots.Ice.Main)
	if slowed then
		local feet = soles(host)
		for index, part in aura.Ice do
			local angle = index * math.pi / 2 + 0.4
			local spot = Vector3.new(math.cos(angle) * 0.75, 0.15, math.sin(angle) * 0.6) * scale
			PartPool.Move(part, CFrame.new(feet + spot) * CFrame.Angles(0.5 * index, angle, 0.6))
		end
	end
end

local function stepAuras(now: number)
	local state = battle and battle.State() :: Types.BattleState?
	local here: { [number]: boolean } = {}
	if state then
		for _, fighter in state.Fighters do
			local host = hostOf(fighter.TownId)
			if host and eyeDistance(chest(host)) < FX.DrawWithin then
				here[fighter.TownId] = true
				stepAura(fighter, host, now)
			end
		end
	end
	for townId in auras do
		if not here[townId] then
			dropAura(townId)
		end
	end
end

local function step(dt: number)
	local now = os.clock()
	local index = 1
	while index <= #things do
		local thing = things[index]
		local ok, alive = pcall(thing.Step, thing, now - thing.Born, dt)
		if ok and alive then
			index += 1
		else
			if not ok then
				warn(`[BattleFx] {alive}`)
			end
			forget(thing)
			things[index] = things[#things]
			things[#things] = nil
		end
	end
	for shotIndex = #shots, 1, -1 do
		local shot = shots[shotIndex]
		if shot.Done then
			shot.DoneAt = shot.DoneAt or now
			if now - (shot.DoneAt :: number) > FX.ShotMemorySeconds then
				table.remove(shots, shotIndex)
			end
		end
	end
	stepAuras(now)
	stepPopups(now)
	PartPool.Flush()
end

function BattleFx:Init(controllers: { [string]: any })
	store = controllers.TownStore
	battle = controllers.BattleController
	cameras = controllers.CameraController
	sounds = controllers.SoundController
	stage = controllers.StageController
end

function BattleFx:Start()
	Poses.Start()
	Remotes.OnClientEvent("BattleEvents", onEvents)
	battle.StateChanged:Connect(function(state: Types.BattleState?)
		if state == nil then
			table.clear(bracing)
			return
		end
		for _, fighter in state.Fighters do
			setBrace(fighter.TownId, fighter.Bracing)
		end
	end)
	RunService:BindToRenderStep("TownBattleFx", Enum.RenderPriority.Camera.Value + 3, step)
end

return BattleFx
