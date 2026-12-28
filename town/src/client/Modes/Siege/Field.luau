--!strict
-- Everything one sees of a siege: the colossus, its stones, the ropes, the warnings on the ground, computer siegers, and players'
-- golems while they climb. It draws what the server last told, at the clock of the siege.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CONFIG = require(Shared.Config.Modes.Siege)
local Colossus = require(Shared.Colossus)
local Land = require(Shared.World.Land)
local SiegeSim = require(Shared.Sim.War.SiegeSim)
local WAYS = require(Shared.Config.Modes.SiegeRoutes)

local Client = script.Parent.Parent.Parent
local Rig = require(Client:WaitForChild("Colossus").Rig)
local Puffs = require(Client:WaitForChild("Juice").Puffs)
local Settings = require(Client:WaitForChild("Ui").Settings)
local Kit = require(Client.Ui.Kit)
local Theme = require(Client.Ui.Theme)
local Surface = require(script.Parent.Surface)

local SCALE = CONFIG.Scale
local COLORS = CONFIG.Colors
local STONES = { "KneeL", "KneeR", "ShoulderL", "ShoulderR", "Crown" }
local HOLDERS = { RopeNorth = "RightHand", RopeEast = "LowerTorso", RopeSouth = "LeftHand", RopeWest = "UpperTorso" }

local SIDES: { [string]: number } = { Left = 1, Right = -1 }

type Sign = { Gui: BillboardGui, Grip: Kit.Bar, Hearts: TextLabel }
type Climber = {
	Rig: Rig.Rig?, -- of a computer player
	Model: Model?, -- of a player
	Share: number,
	Way: number,
	Frame: CFrame?,
	X: number,
	Z: number,
	Turn: number,
	Walked: number,
	Pace: number,
	Phase: number,
	Fallen: number,
	Sign: Sign?,
	Seen: boolean,
}

export type Field = {
	State: SiegeSim.Packed?,
	Clock: number,
	Frames: Colossus.Frames?, -- of the colossus, in the world
	Read: (state: SiegeSim.Packed) -> (),
	Step: (dt: number) -> (),
	FrameOf: (id: number) -> CFrame?, -- the middle of a climber
	Clear: (from: Vector3, way: Vector3, far: number) -> number, -- how far one sees before the colossus is in the way
	Events: (events: { any }) -> (),
	Mine: { Toward: string?, Way: number?, Until: number }, -- what this player just pressed, before the server knows
	Ropes: (held: { [string]: boolean }) -> (),
	Aim: Vector3?, -- the ring of whoever is the colossus
	Destroy: () -> (),
}

local SIEGER_ROCK = CONFIG.SiegerScale + 3 -- golems greater than this can hide the picture
local AXES = { "X", "Y", "Z" }

local Field = {}

local function plain(name: string, shape: Enum.PartType, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Color = color
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- A flat round sign on the ground
local function disc(name: string, color: Color3, parent: Instance): Part
	local part = plain(name, Enum.PartType.Cylinder, color, parent)
	part.Material = Enum.Material.Neon
	part.Transparency = 1
	return part
end

local function lay(part: Part, x: number, z: number, radius: number, height: number)
	part.Size = Vector3.new(1.4, radius * 2, radius * 2)
	part.CFrame = CFrame.new(x, Land.TravelAt(x, z) + height, z) * CFrame.Angles(0, 0, math.pi / 2)
end

local function newSign(parent: Instance, name: string, mine: boolean): Sign
	local gui = Instance.new("BillboardGui")
	gui.Name = "SiegeSign"
	gui.Size = UDim2.fromOffset(112, 40)
	gui.StudsOffsetWorldSpace = Vector3.new(0, CONFIG.SiegerScale * 3.6, 0)
	gui.LightInfluence = 0
	local hearts = Kit.Label({
		Name = "Name",
		Heading = true,
		Text = name,
		TextSize = 13,
		TextColor3 = if mine then Theme.Accent else Theme.OnColor,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Size = UDim2.new(1, 0, 0, 18),
		Parent = gui,
	})
	Kit.Outline(hearts, 1.5)
	local grip = Kit.Bar({
		Name = "Grip",
		Position = UDim2.new(0.5, -46, 0, 22),
		Size = UDim2.fromOffset(92, 10),
		Parent = gui,
	}, Theme.Leaf)
	gui.Parent = parent
	return { Gui = gui, Grip = grip, Hearts = hearts }
end

local function joint(host: Model, part: string, name: string): any
	local limb = host:FindFirstChild(part)
	local found = if limb then limb:FindFirstChild(name) else nil
	return if found and (found:IsA("Motor6D") or found:IsA("AnimationConstraint")) then found else nil
end

local function moveTo(from: number, to: number, share: number): number
	return from + (to - from) * share
end

function Field.new(folder: Folder, play: (sound: string, loud: number?) -> (), shake: (strength: number) -> ()): Field
	local me = (Players.LocalPlayer :: Player).UserId
	local rig = Rig.new(folder, CONFIG.Kind, SCALE, 11)
	local climbers: { [number]: Climber } = {}
	local shown = { X = CONFIG.Home.X, Z = CONFIG.Home.Z, Turn = 0, Walked = 0, Pace = 0, Look = 0, Y = 0 }
	shown.Y = Land.TravelAt(shown.X, shown.Z)
	local field: Field = {} :: any
	field.Clock = 0
	field.Mine = { Until = 0 }

	-- The five stones, sitting in the rock where they are reached
	local stones: { [string]: Part } = {}
	for _, id in STONES do
		local name, at, out = Surface.Hook(id)
		local stone = plain(id, Enum.PartType.Block, COLORS.Stone, folder)
		stone.Size = Vector3.new(0.34, 0.34, 0.34) * SCALE * (if id == "Crown" then 1.5 else 1)
		stone.Material = Enum.Material.Neon
		rig.Wear(
			name,
			stone,
			CFrame.new(at + out * (if id == "Crown" then -0.12 else 0.1))
				* CFrame.Angles(math.rad(45), 0, math.rad(35.3))
		)
		stones[id] = stone
	end

	-- Stakes, and the ropes that go from them to the body
	local ropes: { [string]: Beam } = {}
	for _, rope in CONFIG.Ropes do
		local x, z = CONFIG.Home.X + rope.X, CONFIG.Home.Z + rope.Z
		local stake = plain(rope.Id, Enum.PartType.Cylinder, COLORS.Rope, folder)
		stake.Material = Enum.Material.Wood
		stake.Size = Vector3.new(16, 3.4, 3.4)
		local lean = CFrame.lookAt(Vector3.zero, Vector3.new(rope.X, 0, rope.Z)) * CFrame.Angles(math.rad(-20), 0, 0)
		stake.CFrame = CFrame.new(x, Land.TravelAt(x, z) + 6, z) * lean * CFrame.Angles(0, 0, math.pi / 2)
		local low, high = Instance.new("Attachment"), Instance.new("Attachment")
		low.Position = Vector3.new(6, 0, 0)
		low.Parent = stake
		high.Parent = rig.Parts[(HOLDERS :: any)[rope.Id]]
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = low, high
		beam.Width0, beam.Width1 = 1.6, 1.6
		beam.CurveSize0, beam.CurveSize1 = 0, 0
		beam.Color = ColorSequence.new(COLORS.Rope)
		beam.LightInfluence = 1
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Transparency = NumberSequence.new(0)
		beam.Enabled = false
		beam.Parent = stake
		ropes[rope.Id] = beam
	end

	local edge, fill = disc("Edge", COLORS.Warn, folder), disc("Fill", COLORS.Warn, folder)
	local aim = disc("Aim", COLORS.Aim, folder)
	local hand = plain("Hand", Enum.PartType.Ball, COLORS.Warn, folder)
	hand.Material = Enum.Material.Neon
	hand.Transparency = 1
	hand.Size = Vector3.one * CONFIG.SwatReach * 2 * SCALE

	local function forget(id: number)
		local climber = climbers[id]
		climbers[id] = nil
		if climber then
			if climber.Rig then
				climber.Rig.Destroy()
			end
			if climber.Sign then
				climber.Sign.Gui:Destroy()
			end
		end
	end

	local function newClimber(one: SiegeSim.Shown): Climber
		local made: Climber = {
			Share = one.Share or 0,
			Way = one.Way or 1,
			X = one.X,
			Z = one.Z,
			Turn = 0,
			Walked = 0,
			Pace = 0,
			Phase = 0,
			Fallen = 0,
			Seen = true,
		}
		if one.Bot then
			local kind = CONFIG.Bot.Kinds[-one.Id] or CONFIG.Bot.Kinds[1]
			made.Rig = Rig.new(folder, kind, CONFIG.SiegerScale, -one.Id, true)
		end
		climbers[one.Id] = made
		return made
	end

	-- How the colossus stands now, and what it does
	local function pose(state: SiegeSim.Packed, dt: number)
		local giant = state.Giant
		local share = math.min(1, dt * 7)
		shown.X = moveTo(shown.X, giant.X, share)
		shown.Z = moveTo(shown.Z, giant.Z, share)
		local turn = (giant.Turn - shown.Turn + math.pi) % (math.pi * 2) - math.pi
		shown.Turn += turn * share
		shown.Walked = moveTo(shown.Walked, giant.Walked, share)
		shown.Pace = moveTo(shown.Pace, giant.Pace, math.min(1, dt * 4))
		shown.Y = moveTo(shown.Y, Land.TravelAt(shown.X, shown.Z), math.min(1, dt * 3))
		local where: any = { X = shown.X, Z = shown.Z, Turn = shown.Turn }

		local look = 0
		if giant.Goal and giant.Act == nil then
			local bx, bz = SiegeSim.ToBody(where, giant.Goal.X, giant.Goal.Z)
			look = math.clamp(math.atan2(-bx, -bz), -0.9, 0.9)
		end
		shown.Look = moveTo(shown.Look, look, math.min(1, dt * 2))
		local function since(at: number?, seconds: number): number
			return if at then math.clamp((field.Clock - at) / seconds, 0, 1) else 0
		end
		local base: Colossus.Base = {
			Walked = shown.Walked,
			Pace = shown.Pace,
			Time = field.Clock,
			Look = shown.Look,
			Nod = if giant.Fell then 0 else 0.22,
			Kneel = since(giant.Knelt, Colossus.Seconds.Kneel) * (1 - since(giant.Fell, 1)),
			Fallen = since(giant.Fell, Colossus.Seconds.Fall),
			Limp = {
				Left = since(giant.Limp.Left, 0.9),
				Right = since(giant.Limp.Right, 0.9),
			},
		}
		local act = giant.Act
		local doing: Colossus.Act? = nil
		if act then
			local at: Vector3? = nil
			if act.Spot then
				local quiet = Colossus.Frames(Colossus.Posture(base, nil, 0))
				local spot, out = Surface.At(quiet, act.Spot.Way, act.Spot.Share, 1)
				at = spot + out * 0.35
			elseif act.X and act.Z then
				local bx, bz = SiegeSim.ToBody(where, act.X, act.Z)
				at = Vector3.new(bx, 0, bz)
			end
			doing = { Move = act.Move, Side = act.Side :: any, At = at, Hold = act.Hold }
		end
		local posture = Colossus.Posture(base, doing, if act then field.Clock - act.Began else 0)
		local ground = CFrame.new(shown.X, shown.Y, shown.Z) * CFrame.Angles(0, shown.Turn, 0)
		local frames = Colossus.Place(Colossus.Frames(posture), ground, SCALE)
		field.Frames = frames
		rig.Set(frames)

		local broken = 0
		for _, id in STONES do
			local health = giant.Stones[id]
			local stone = stones[id]
			broken += if health <= 0 then 1 else 0
			local open = health > 0
				and (
					CONFIG.Stones[id].After == 0
					or giant.Stones.KneeL + giant.Stones.KneeR + giant.Stones.ShoulderL + giant.Stones.ShoulderR
						<= 0
				)
			local color = if health <= 0 then COLORS.Broken elseif open then COLORS.Stone else COLORS.Shut
			local pulse = if open then 0.12 + 0.12 * math.sin(field.Clock * 3) else 0
			stone.Transparency = if health <= 0 then 1 else 0 -- broken out
			stone.Color = color:Lerp(Color3.new(1, 1, 1), pulse)
			local material = if open then Enum.Material.Neon else Enum.Material.Slate
			if stone.Material ~= material then
				stone.Material = material
			end
		end
		local shaking = act ~= nil and act.Move == "Shake"
		rig.Eyes(
			if giant.Fell then 1 else 0,
			8 + broken * 4,
			if shaking then COLORS.Angry else COLORS.Eyes:Lerp(COLORS.Angry, broken * 0.12)
		)

		-- Warnings
		local before = act ~= nil and not act.Landed and field.Clock < act.Began + Colossus.LandsAt(act.Move)
		local radius = if act == nil
			then 0
			elseif act.Move == "Slam" then CONFIG.SlamRadius
			elseif act.Move == "Stomp" then CONFIG.StompRadius
			else 0
		if act and before and radius > 0 and act.X and act.Z then
			local near = math.clamp((field.Clock - act.Began) / Colossus.LandsAt(act.Move), 0.02, 1)
			lay(edge, act.X, act.Z, radius, 0.6)
			lay(fill, act.X, act.Z, radius * near, 1)
			edge.Transparency, fill.Transparency = 0.72, 0.45
		else
			edge.Transparency, fill.Transparency = 1, 1
		end
		if act and before and act.Spot then
			hand.Position = Surface.At(frames, act.Spot.Way, act.Spot.Share, SCALE)
			hand.Transparency = 0.62 + 0.12 * math.sin(field.Clock * 14)
		else
			hand.Transparency = 1
		end
		local ring = field.Aim
		if ring then
			lay(aim, ring.X, ring.Z, CONFIG.SlamRadius, 0.8)
			aim.Transparency = 0.68
		else
			aim.Transparency = 1
		end
	end

	-- A climber goes on smoothly between two messages, and at once when it is this player who pressed
	local function along(climber: Climber, one: SiegeSim.Shown, dt: number)
		local way, share, toward = one.Way or climber.Way, one.Share or climber.Share, one.Toward
		local mine = field.Mine
		if one.Id == me and os.clock() < mine.Until then
			toward = mine.Toward
			if mine.Way and mine.Way ~= climber.Way then
				climber.Way = mine.Way
				climber.Share = if WAYS[mine.Way].From == toward then 1 else 0
			end
			way, share = climber.Way, climber.Share
		elseif way ~= climber.Way then
			climber.Way, climber.Share = way, share
		end
		local path = WAYS[way]
		if toward and not one.Held then
			local step = CONFIG.Climb * dt / path.Length
			climber.Share += if toward == path.To then step else -step
			climber.Phase += dt * 5
		end
		if one.Id ~= me or os.clock() >= mine.Until then
			climber.Share = moveTo(climber.Share, share, math.min(1, dt * (if toward then 1.5 else 6)))
		end
		climber.Share = math.clamp(climber.Share, 0, 1)
	end

	local function drawClimber(climber: Climber, one: SiegeSim.Shown, dt: number)
		local size = CONFIG.SiegerScale
		local frames = field.Frames
		local climbs = one.State == "Climb" and one.Way ~= nil and frames ~= nil
		local since = field.Clock - one.Swung
		local blow: number? = if one.Hammering then 1 - math.clamp(since / CONFIG.HammerEvery, 0, 1) else nil
		if climbs and frames then
			along(climber, one, dt)
			local at, out = Surface.At(frames, climber.Way, climber.Share, SCALE)
			local goal = Surface.Cling(at, out, size, frames.UpperTorso.LookVector)
			local frame = climber.Frame
			climber.Frame = if frame and (frame.Position - goal.Position).Magnitude < 60
				then frame:Lerp(goal, math.min(1, dt * 16))
				else goal
		else
			climber.Frame = nil
		end
		local frame = climber.Frame
		local own = climber.Rig
		if own then
			if frame then
				local posture = Colossus.Cling(climber.Phase, if one.Held then 1 else 0, blow)
				own.Set(Colossus.Place(Colossus.Frames(posture), frame * CFrame.new(0, -3 * size, 0), size))
				climber.X, climber.Z, climber.Fallen = one.X, one.Z, 0
			else
				local dx, dz = one.X - climber.X, one.Z - climber.Z
				local away = math.sqrt(dx * dx + dz * dz)
				if away > 90 then
					climber.X, climber.Z = one.X, one.Z
				end
				local share = math.min(1, dt * 6)
				climber.X += dx * share
				climber.Z += dz * share
				local moved = math.min(away, 90) * share
				climber.Walked += moved / size
				climber.Pace = moveTo(climber.Pace, math.clamp(moved / dt / 14, 0, 1), math.min(1, dt * 6))
				local lookX = if moved / dt > 5 then dx else shown.X - climber.X
				local lookZ = if moved / dt > 5 then dz else shown.Z - climber.Z
				local turn = (math.atan2(-lookX, -lookZ) - climber.Turn + math.pi) % (math.pi * 2) - math.pi
				climber.Turn += turn * math.min(1, dt * 5)
				climber.Fallen = moveTo(climber.Fallen, if one.State == "Down" then 1 else 0, math.min(1, dt * 4))
				local base: Colossus.Base = {
					Walked = climber.Walked,
					Pace = climber.Pace,
					Time = field.Clock + one.Id,
					Fallen = climber.Fallen,
				}
				local ground = CFrame.new(climber.X, Land.TravelAt(climber.X, climber.Z), climber.Z)
					* CFrame.Angles(0, climber.Turn, 0)
				own.Set(Colossus.Place(Colossus.Frames(Colossus.Posture(base, nil, 0)), ground, size))
			end
		else
			local player = Players:GetPlayerByUserId(one.Id)
			local model = if player then player.Character else nil
			climber.Model = model
			local root = if model then model.PrimaryPart else nil
			if frame and root and root.Anchored then
				root.CFrame = frame
			end
		end

		local holder: BasePart? = if own
			then own.Parts.UpperTorso
			elseif climber.Model then climber.Model.PrimaryPart
			else nil
		local sign = climber.Sign
		if sign == nil then
			sign = newSign(folder, one.Name, one.Id == me)
			climber.Sign = sign
		end
		if sign then
			sign.Gui.Adornee = holder :: any
			sign.Gui.Enabled = holder ~= nil and one.State ~= "Out"
			sign.Grip.Root.Visible = climbs
			local grip = one.Grip / CONFIG.Grip
			sign.Grip.Set(grip, if grip < 0.3 then Theme.Berry elseif grip < 0.6 then Theme.Honey else Theme.Leaf)
			sign.Hearts.Text = `{one.Name}  {one.Hearts}/{CONFIG.Hearts}`
		end
	end

	-- The arms of players' own golems reach for the rock. After the animation, as in Battle/Poses
	local posing = RunService.Stepped:Connect(function()
		for id, climber in climbers do
			local model, frame = climber.Model, climber.Frame
			if model and frame and id > 0 then
				for side, sign in SIDES do
					local shoulder = joint(model, side .. "UpperArm", side .. "Shoulder")
					local elbow = joint(model, side .. "LowerArm", side .. "Elbow")
					local reach = 42 + 20 * math.sin(climber.Phase) * sign
					if shoulder then
						shoulder.Transform = CFrame.Angles(math.rad(reach), 0, 0)
					end
					if elbow then
						elbow.Transform = CFrame.Angles(math.rad(30), 0, 0)
					end
				end
			end
		end
	end)

	field.Read = function(state: SiegeSim.Packed)
		local before = field.State
		field.State = state
		if before == nil or state.Clock < before.Clock then
			-- The first, or a new siege
			field.Clock = state.Clock
			shown.X, shown.Z, shown.Turn, shown.Walked =
				state.Giant.X, state.Giant.Z, state.Giant.Turn, state.Giant.Walked
		end
		for _, climber in climbers do
			climber.Seen = false
		end
		for _, one in state.Siegers do
			(climbers[one.Id] or newClimber(one)).Seen = true
		end
		for id, climber in table.clone(climbers) do
			if not climber.Seen then
				forget(id)
			end
		end
	end

	field.Step = function(dt: number)
		local state = field.State
		if state == nil then
			return
		end
		field.Clock += dt
		local late = state.Clock - field.Clock
		if math.abs(late) > 0.6 then
			field.Clock = state.Clock
		elseif late > 0 then
			field.Clock += late * math.min(1, dt * 4)
		elseif late < -0.25 then
			field.Clock += (late + 0.25) * math.min(1, dt * 4)
		end
		pose(state, dt)
		for _, one in state.Siegers do
			local climber = climbers[one.Id]
			if climber then
				drawClimber(climber, one, dt)
			end
		end
	end

	field.FrameOf = function(id: number): CFrame?
		local climber = climbers[id]
		return if climber then climber.Frame else nil
	end

	-- Old Moss and other great golems nearby
	local others: { Model } = {}
	local looked = -math.huge
	local function great(): { Model }
		if os.clock() - looked > 2 then
			looked = os.clock()
			table.clear(others)
			for _, model in workspace:GetChildren() do
				local size = model:GetAttribute("BodyScale")
				if model:IsA("Model") and type(size) == "number" and size > SIEGER_ROCK then
					table.insert(others, model)
				end
			end
		end
		return others
	end

	-- The rock can't be asked with rays (it is only a picture), so its limbs count as boxes, a bit smaller than they look
	field.Clear = function(from: Vector3, way: Vector3, far: number): number
		local limbs: { BasePart } = {}
		local function add(host: Instance?)
			local rock = if host then host:FindFirstChild("Golem") else nil
			for name in if rock then rig.Parts else {} do
				local limb = (rock :: Instance):FindFirstChild(name)
				if limb and limb:IsA("BasePart") then
					table.insert(limbs, limb)
				end
			end
		end
		add(rig.Parts.UpperTorso.Parent)
		for _, model in great() do
			add(model)
		end
		local free: number = far
		for _, limb in limbs do
			local start = limb.CFrame:PointToObjectSpace(from)
			local go = limb.CFrame:VectorToObjectSpace(way)
			local half = limb.Size * 0.42
			local enter: number = -math.huge
			local leave: number = math.huge
			for _, axis in AXES do
				local s: number, g: number, h: number = (start :: any)[axis], (go :: any)[axis], (half :: any)[axis]
				if math.abs(g) < 1e-4 then
					if math.abs(s) > h then
						enter = math.huge
					end
				else
					local one: number, two: number = (-h - s) / g, (h - s) / g
					enter = math.max(enter, math.min(one, two))
					leave = math.min(leave, math.max(one, two))
				end
			end
			-- A climber stands half in the box of its own limb: what matters there is where it ends
			if enter < leave and leave > 0 then
				if enter > 0 then
					free = math.min(free, enter)
				elseif leave > 45 then
					free = 0
				end
			end
		end
		return free
	end

	local function burst(at: Vector3, size: number, dust: number, sparks: number, color: Color3?)
		local many = Settings.Particles()
		Puffs.Burst(CFrame.new(at), size, dust * many, sparks * many, nil, color)
	end

	field.Events = function(events: { any })
		for _, event in events do
			local x, z = event.X, event.Z
			local spot = if x and z then Vector3.new(x, Land.TravelAt(x, z) + 1, z) else nil
			if event.Kind == "Act" then
				if event.Move == "Shake" or event.Move == "Roar" then
					play("DeepWakes", 1)
				elseif event.Move == "Slam" or event.Move == "Swat" then
					play("BattleWindUp", 1)
				elseif event.Move == "Stomp" then
					play("StepCrumbs", 1)
				end
			elseif event.Kind == "Landed" and spot and (event.Move == "Slam" or event.Move == "Stomp") then
				play("Quake", 1)
				shake(if event.Move == "Slam" then 1 else 0.8)
				burst(spot, CONFIG.SlamRadius * 1.6, 26, 0)
			elseif event.Kind == "Landed" and event.Move == "Shake" then
				shake(0.5)
			elseif event.Kind == "Hammer" and event.Stone and field.Frames then
				local part = stones[event.Stone]
				play("DeepHitBig", if event.Sieger == me then 1 else 0.4)
				burst(part.Position, 14, 2, 8, COLORS.Stone)
			elseif event.Kind == "Stone" and event.Stone then
				play("BuiltBig", 1)
				play("DeepFury", 1)
				shake(0.9)
				burst(stones[event.Stone].Position, 40, 20, 30, COLORS.Stone)
			elseif (event.Kind == "Hit" or event.Kind == "Fell") and spot then
				play("BattleThud", if event.Sieger == me then 1 else 0.5)
				burst(spot, 26, 12, 0)
			elseif event.Kind == "Shout" then
				play("Trumpets", if event.Sieger == me then 0.8 else 0.35)
			elseif event.Kind == "RopeOut" then
				play("Broken", 1)
			elseif event.Kind == "Won" then
				play("BigCheer", 1)
				task.delay(Colossus.Seconds.Fall, function()
					if folder.Parent then
						play("Quake", 1)
						shake(1)
						burst(Vector3.new(shown.X, shown.Y, shown.Z), 150, 40, 0)
					end
				end)
			end
		end
	end

	-- Which ropes are held, from the places of the war
	field.Ropes = function(held: { [string]: boolean })
		for id, beam in ropes do
			beam.Enabled = held[id] == true
		end
	end

	field.Destroy = function()
		posing:Disconnect()
		for id in table.clone(climbers) do
			forget(id)
		end
		rig.Destroy()
	end
	return field
end

return Field
