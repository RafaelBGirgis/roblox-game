--!strict
-- Night hordes on this screen (WAR.md, HORDES.md): the dark, the creatures below and on the golems, the holes they come out
-- of, and what there is to do now. It decides nothing; server/Modes/Hordes tells it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Aboard = require(script.Aboard)
local Beasts = require(script.Beasts)
local BoardingPlaces = require(Client.Boarding.BoardingPlaces)
local BoardingSim = require(Shared.Sim.BoardingSim)
local Body = require(Shared.Body)
local DeepConfig = require(Shared.Config.DeepConfig)
local Effects = require(script.Effects)
local Hordes = require(Shared.Config.Modes.Hordes)
local ModeController = require(Client.Controllers.ModeController)
local Models = require(Shared.Models)
local Pool = require(script.Pool)
local Settings = require(Client.Ui.Settings)
local SoundController = require(Client.Controllers.SoundController)
local TownStore = require(Client.Controllers.TownStore)

type Kit = ModeController.Kit
type Pack = { Kind: string, Beasts: { Beasts.Beast } }
type Hole = { Parts: { { Part: BasePart, At: CFrame, Eye: boolean } }, At: Vector3 }

local LOOK = Hordes.Look
local DUST = Color3.fromRGB(196, 180, 154)
local BOLT = Color3.fromRGB(255, 226, 150)

local ModeHordes = {}

local clock = 0
local field: any = nil -- the battlefield
local packs: { [number]: Pack } = {}
local rams: { [number]: Beasts.Beast } = {}
local holes: { [number]: Hole } = {}
local heard: { [string]: number } = {}

local function sound(name: string, loudness: number, rest: number)
	if clock - (heard[name] or -math.huge) >= rest then
		heard[name] = clock
		SoundController.Play(name, loudness)
	end
end

local function ground(x: number, z: number): Vector3
	return Vector3.new(x, field.HeightAt(x, z), z)
end

-- Holes ---------------------------------------------------------------------------------------------------------------

local function dropHole(index: number)
	local hole = holes[index]
	if hole then
		for _, one in hole.Parts do
			Pool.Give(one.Part)
		end
		holes[index] = nil
	end
end

-- The mine: the head of the sleeping giant, whose mouth is the way down. It looks at the middle of the field.
local function placeMine(kit: Kit)
	local mine = Hordes.Holes[1].At
	local at = ground(field.X + mine.X, field.Z + mine.Z)
	local base = CFrame.lookAt(at, Vector3.new(field.X, at.Y, field.Z)) * CFrame.new(0, 0, LOOK.Mine.Behind)
	Models.Place(kit.Folder, "WorldMarks", "MineMouth", base, LOOK.Mine.Scale, { Shadow = true, Name = "Mine" })
end

-- A dark hole with a rim of torn earth, and eyes in it. The mine has its own mouth: only eyes there.
local function addHole(index: number)
	if holes[index] then
		return
	end
	local spot = Hordes.Holes[index]
	local big = spot.Size
	local hole: Hole = { Parts = {}, At = ground(field.X + spot.At.X, field.Z + spot.At.Z) }
	local function add(shape: Pool.Shape, size: Vector3, at: CFrame, color: Color3, neon: boolean, eye: boolean?)
		local part = Pool.Take(shape, size * big, color, neon)
		if part then
			local place = CFrame.new(at.Position * big) * at.Rotation
			table.insert(hole.Parts, { Part = part, At = place, Eye = eye == true })
		end
	end
	local low = Settings.Level() == "Low"
	local flat = CFrame.Angles(0, 0, math.rad(90))
	if index > 1 then
		add("Cylinder", Vector3.new(0.5, 20, 20), CFrame.new(0, 0.1, 0) * flat, Color3.fromRGB(94, 74, 58), false)
		add("Cylinder", Vector3.new(0.7, 14, 14), CFrame.new(0, 0.12, 0) * flat, Color3.fromRGB(24, 18, 24), false)
		for rock = 1, if low then 0 else 4 do
			local turn = rock * 1.7
			local size = 4 + rock % 3
			add(
				"Block",
				Vector3.new(size, size * 0.8, size * 0.7),
				CFrame.new(math.cos(turn) * 9, size * 0.2, math.sin(turn) * 9) * CFrame.Angles(turn, turn * 2, 0.4),
				Color3.fromRGB(112, 96, 84),
				false
			)
		end
	end
	local glow = DeepConfig.Mobs.Gnawling.Glow
	for eye = 1, if low then 1 else 2 do
		local at = CFrame.new(eye * 4 - 6, 0.9, eye * 2 - 3)
		add("Ellipsoid", Vector3.new(1.9, 0.6, 0.6), at, glow, true, true)
	end
	holes[index] = hole
end

local function stepHoles()
	for index, hole in holes do
		for number, one in hole.Parts do
			-- They blink, each in its own time
			local shut = one.Eye and (clock * 0.45 + index * 0.37 + number * 0.61) % 1 < 0.12
			Pool.Move(one.Part, CFrame.new(hole.At) * one.At * CFrame.new(0, if shut then -6 else 0, 0))
		end
	end
end

-- On the ground -------------------------------------------------------------------------------------------------------

local function dropPack(id: number)
	local pack = packs[id]
	if pack then
		for _, beast in pack.Beasts do
			Beasts.Drop(beast)
		end
		packs[id] = nil
	end
end

local function stepPacks(kit: Kit)
	for id, squad in kit.War.Squads do
		local kind = Hordes.Kinds[squad.Kind]
		if kind == nil then
			continue
		end
		local pack = packs[id]
		if pack == nil then
			pack = { Kind = squad.Kind, Beasts = {} }
			packs[id] = pack
		end
		local men: { CFrame } = kit.MenAt(id)
		while #pack.Beasts > #men do
			Beasts.Drop(table.remove(pack.Beasts) :: Beasts.Beast)
		end
		while #pack.Beasts < #men do
			table.insert(pack.Beasts, Beasts.Make(squad.Kind, kind.Size))
		end
		-- The war places them for men of one size; bigger ones stand further apart
		local middle = Vector3.zero
		for _, at in men do
			middle += at.Position / #men
		end
		local apart = math.max(1, kind.Size / Hordes.RoomFor)
		for index, at in men do
			local off = (at.Position - middle) * apart
			at = at.Rotation + ground(middle.X + off.X, middle.Z + off.Z)
			local beat = clock * 10 + index * 1.9 + id
			local hop = if squad.Moving then math.abs(math.sin(beat)) * 0.14 * kind.Size else 0
			local rock = if squad.Moving then math.sin(beat) * 0.09 else 0
			local bite = if squad.Fighting then math.max(0, math.sin(beat * 0.8)) else 0
			Beasts.Move(pack.Beasts[index], at * CFrame.new(0, hop, 0) * CFrame.Angles(0, 0, rock), bite)
		end
	end
	for id in packs do
		if kit.War.Squads[id] == nil then
			dropPack(id)
		end
	end
end

local function ramHeight(kind: string): number
	return Hordes.Ram.Size * (if kind == "King" then Hordes.King.Size else 1)
end

local function stepRams(kit: Kit): number
	local used = 0
	for id, body in kit.War.Bodies do
		if body.Kind ~= "Ram" and body.Kind ~= "King" then
			continue
		end
		local at: CFrame? = kit.BodyAt(id)
		if at == nil or body.Down then
			continue
		end
		local beast = rams[id]
		if beast == nil then
			beast = Beasts.Make("Ram", ramHeight(body.Kind))
			rams[id] = beast
		end
		used += #beast.Parts
		-- It looks at the golem that is nearest
		local look = at.LookVector
		local nearest = math.huge
		for _, other in kit.War.Bodies do
			local way = Vector3.new(other.X - at.X, 0, other.Z - at.Z)
			if other.Kind == "Golem" and way.Magnitude < nearest and way.Magnitude > 0.1 then
				look, nearest = way.Unit, way.Magnitude
			end
		end
		local sway = math.sin(clock * 3.4 + id)
		local frame = CFrame.lookAlong(at.Position, look) * CFrame.new(0, math.abs(sway) * 0.4, 0)
		Beasts.Move(beast, frame * CFrame.Angles(0, 0, sway * 0.05), math.max(0, math.sin(clock * 1.75)))
	end
	for id, beast in rams do
		local body = kit.War.Bodies[id]
		if body == nil or body.Down then
			Beasts.Drop(beast)
			rams[id] = nil
		end
	end
	return used
end

-- What happened -------------------------------------------------------------------------------------------------------

local function nodeAt(side: number, node: number?): Vector3?
	local host = TownStore.HostOf(side)
	if host == nil or node == nil then
		return nil
	end
	local scale = Body.Scale(host)
	local frame = BoardingPlaces.Frame(host, node, scale)
	return if frame then frame.Position + Vector3.new(0, 0.3 * scale, 0) else nil
end

local function houseAt(side: number, id: number?): Vector3?
	local state = TownStore.Get(side)
	if state == nil or id == nil then
		return nil
	end
	for _, building in state.Buildings do
		if building.Id == id then
			return nodeAt(side, BoardingSim.Node(building.Grid, building.Plot))
		end
	end
	return nil
end

local function show(event: any)
	local kind, side = event.Kind, event.Side or 0
	if kind == "Bolt" or kind == "Shot" then
		local from = nodeAt(side, event.Node)
		local to = if kind == "Shot" then Aboard.At(side, event.Id) else ground(event.X, event.Z) + Vector3.new(0, 3, 0)
		if from and to then
			local far = (to - from).Magnitude
			Effects.Fly(from, to, BOLT, Vector3.new(0.35, 0.35, 3), math.clamp(far / 170, 0.12, 0.5), far * 0.06)
			sound("BattleSwing", 0.35, 0.4)
		end
	elseif kind == "Spit" then
		local to = houseAt(side, event.BuildingId)
		if to then
			local from = ground(event.X, event.Z) + Vector3.new(0, Hordes.Kinds.Spitter.Size, 0)
			Effects.Fly(from, to, DeepConfig.Mobs.Spitcap.Glow, Vector3.new(1.6, 1.6, 1.6), 0.9, 12)
			sound("BattleSplash", 0.4, 0.6)
		end
	elseif kind == "Ram" then
		local to = houseAt(side, event.BuildingId)
		if to then
			Effects.Puff(to, 6, DUST, 0.9)
		end
		sound("BattleStomp", 0.8, 0.5)
	elseif kind == "Broken" then
		local at = houseAt(side, event.BuildingId)
		if at then
			Effects.Puff(at, 7, DUST, 1.1)
		end
		sound("Broken", 0.7, 0.4)
	elseif kind == "Gone" then
		local at = Aboard.At(side, event.Id)
		if at then
			Effects.Puff(at, 3.4, DUST, 0.6)
			sound("DeepDown", 0.35, 0.3)
		end
	elseif kind == "Out" then
		Effects.Puff(ground(event.X, event.Z) + Vector3.new(0, 2, 0), 9, DUST, 0.8)
	elseif kind == "Open" then
		addHole(event.Count)
		Effects.Puff(ground(event.X, event.Z), 24, DUST, 1.4)
		sound("DeepWakes", 1, 1)
	elseif kind == "Shut" then
		dropHole(event.Count)
		sound("Built", 0.8, 1)
	elseif kind == "Wave" then
		sound("DeepWakes", 0.9, 1)
	elseif kind == "Calm" then
		for index in holes do
			if index > 1 then
				dropHole(index)
			end
		end
		sound("Cheer", 0.7, 1)
	elseif kind == "Held" and side == TownStore.Mine().TownId then
		sound("DeepWarn", 1, 1)
	elseif kind == "Dawn" or kind == "Lost" then
		for index in holes do
			dropHole(index)
		end
		if kind == "Dawn" then
			sound("BigCheer", 1, 1)
		end
	end
end

-- For the core --------------------------------------------------------------------------------------------------------

function ModeHordes.Start(kit: Kit)
	clock = 0
	table.clear(heard)
	Pool.Start(kit.Folder)
	field = kit.Field
	placeMine(kit)
	addHole(1)
end

local function goal(kit: Kit)
	local info = kit.Info
	local seconds: number? = nil
	local grips: { [string]: number } = info.Grips or {}
	local grip: number? = grips[tostring(kit.Me)]
	if info.Phase == "Dusk" then
		kit.Goal(`Night {info.Level}. Turn your walls and towers to the mine, and place your squads.`)
		seconds = info.Seconds
	elseif info.Phase == "Calm" then
		kit.Goal(`Wave {info.Wave} of {info.Waves} is beaten. Your people mend what broke.`)
		seconds = info.Seconds
	elseif info.Phase == "Wave" then
		if grip then
			kit.Goal(if grip >= 1 then "Your gemstone is gone." else "They have your gemstone! Stomp!", 1 - grip)
		else
			local up = Aboard.Count(TownStore.Mine().TownId)
			local where = if up > 0 then `{up} on your golem, {info.Left} left.` else `{info.Left} left.`
			kit.Goal(`Wave {info.Wave} of {info.Waves}. Keep them from your gemstone: {where}`)
		end
	elseif info.Phase == "Dawn" then
		kit.Goal("Dawn. Your town has held.")
	elseif info.Phase == "Lost" then
		kit.Goal("The horde has the gemstone.")
	end
	kit.Clock(seconds)
end

function ModeHordes.Update(kit: Kit)
	local info = kit.Info
	if info == nil or info.Phase == nil then
		return
	end
	goal(kit)
	local over = info.Phase == "Dawn" or info.Phase == "Lost"
	local marks: { ModeController.Mark } = {}
	for index, spot in Hordes.Holes do
		local place = kit.War.Places[`Burrow{index}`]
		local wild = place ~= nil and place.Owner < 0
		-- For those who join in the middle of a night
		if index > 1 and wild and not over then
			addHole(index)
		end
		if not over and (index == 1 or wild) then
			table.insert(marks, {
				Id = `Hole{index}`,
				X = field.X + spot.At.X,
				Z = field.Z + spot.At.Z,
				Icon = "Alert",
				Color = LOOK.Color,
				Text = if index == 1 then "The mine" else "Hold it to shut it",
			})
		end
	end
	kit.Marks(marks)
end

function ModeHordes.Told(_kit: Kit, told: any)
	-- First the events: whoever is gone is not in the new list any more
	for _, event in told.Events do
		show(event)
	end
	for _, town in told.Towns do
		Aboard.Read(town.Side, town.On)
	end
end

function ModeHordes.Step(kit: Kit, dt: number)
	clock += dt
	stepHoles()
	stepPacks(kit)
	local used = stepRams(kit) + LOOK.Effects[Settings.Level()]
	for _, hole in holes do
		used += #hole.Parts
	end
	Aboard.Step(dt, LOOK.Parts[Settings.Level()] - used)
	Effects.Step(dt)
	Pool.Flush()
end

function ModeHordes.Stop(_kit: Kit)
	for id in packs do
		dropPack(id)
	end
	Effects.Stop()
	Aboard.Stop()
	table.clear(rams)
	table.clear(holes)
	Pool.Stop()
end

return ModeHordes
