--!strict
-- What the Deep looks and sounds like while things happen: marks that fill up on the ground before a blow lands,
-- spores and falling rocks, dust, numbers, and pieces of ore flying into the bag. Decides nothing. Mobs and veins
-- themselves are drawn by DeepMobs and DeepWorld.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)
local DeepPlace = require(Shared.DeepPlace)
local DeepSim = require(Shared.Sim.DeepSim)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local PartyConfig = require(Shared.Config.PartyConfig)

local Client = script.Parent.Parent
local DeepAreas = require(script.Parent.DeepAreas)
local DeepMobs = require(script.Parent.DeepMobs)
local DeepWorld = require(script.Parent.DeepWorld)
local Feel = require(Client:WaitForChild("Ui").Feel)
local PartPool = require(Client:WaitForChild("Battle").PartPool)
local Poses = require(Client.Battle.Poses)
local Theme = require(Client.Ui.Theme)

type Event = DeepSim.Event
type Thing = { Parts: { BasePart }, Age: number, Mark: number?, Step: (thing: Thing, age: number, dt: number) -> boolean }
type Popup = { Part: Part, Gui: BillboardGui, Label: TextLabel, Until: number, From: Vector3 }

local DeepFx = {}

local MOST = 220 -- parts at once
local WARN, FILL = Color3.fromRGB(255, 120, 70), Color3.fromRGB(255, 62, 48)
local FOUND = Color3.fromRGB(255, 226, 150)
local GRAVITY = 90
local POPUPS, POPUP_SECONDS = 10, 0.8
local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder lying on the ground
local UP = Vector3.yAxis

local things: { Thing } = {}
local popups: { Popup } = {}
local random = Random.new()
local sounds: any = nil
local cameras: any = nil
local hostOf: (id: number?) -> Model?
local me = 0
local level = 0

function DeepFx.Start(controllers: { [string]: any }, userId: number)
	sounds = controllers.SoundController
	cameras = controllers.CameraController
	me = userId
	-- The heroes themselves: the golems sit in the world above
	hostOf = function(id: number?): Model?
		local player = if id then Players:GetPlayerByUserId(id) else nil
		return if player then player.Character else nil
	end
end

local function play(name: string, at: Vector3?)
	local camera = workspace.CurrentCamera
	local loudness = 1
	if at and camera then
		loudness = math.clamp(1 - (camera.CFrame.Position - at).Magnitude / 260, 0, 1)
	end
	if sounds and loudness > 0.05 then
		sounds.Play(name, loudness)
	end
end

local function shake(strength: number)
	if cameras then
		cameras.Shake(strength)
	end
end

local function few(count: number): number
	return if GuiService.ReducedMotionEnabled then math.ceil(count * 0.4) else count
end

local function add(parts: { BasePart }, step: (Thing, number, number) -> boolean, mark: number?): Thing
	local thing: Thing = { Parts = parts, Age = 0, Mark = mark, Step = step }
	table.insert(things, thing)
	return thing
end

local function take(list: { BasePart }, shape: PartPool.Shape, size: Vector3, color: Color3, clear: number): BasePart?
	local part = PartPool.Take(shape, size, color, clear, MOST)
	if part then
		table.insert(list, part)
	end
	return part
end

local function chest(host: Model): Vector3
	local torso = host:FindFirstChild("UpperTorso")
	return if torso and torso:IsA("BasePart") then torso.Position else host:GetPivot().Position
end

-- Bits ---------------------------------------------------------------------------------------------------------------

-- Stones that jump out and fall down.
local function burst(at: Vector3, color: Color3, count: number, size: number, speed: number)
	for _ = 1, few(count) do
		local parts: { BasePart } = {}
		local part = take(parts, "Block", Vector3.one * size * random:NextNumber(0.5, 1.2), color, 0)
		if part == nil then
			return
		end
		local way = random:NextUnitVector()
		local velocity = Vector3.new(way.X, math.abs(way.Y) + 0.5, way.Z) * speed * random:NextNumber(0.6, 1.2)
		local turn = random:NextUnitVector() * 9
		local seconds = random:NextNumber(0.45, 0.75)
		add(parts, function(_, age)
			local place = at + velocity * age - UP * (GRAVITY * age * age / 2)
			PartPool.Move(part, CFrame.new(place) * CFrame.Angles(turn.X * age, turn.Y * age, turn.Z * age))
			return age < seconds
		end)
	end
end

local function puff(at: Vector3, radius: number, color: Color3)
	for index = 1, few(7) do
		local parts: { BasePart } = {}
		local part = take(parts, "Ball", Vector3.one, color, 0.35)
		if part == nil then
			return
		end
		local angle = index / 7 * math.pi * 2 + random:NextNumber(0, 0.6)
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
		local size = random:NextNumber(0.16, 0.3) * radius + 1.5
		add(parts, function(_, age)
			local share = age / 0.55
			part.Size = Vector3.one * size * (0.6 + share)
			part.Transparency = 0.35 + 0.65 * share
			PartPool.Move(part, CFrame.new(at + out * (0.5 + 0.6 * share) + UP * (2 + 5 * share)))
			return share < 1
		end)
	end
end

-- Numbers ------------------------------------------------------------------------------------------------------------

local function popup(at: Vector3, text: string, color: Color3, size: number)
	local now = os.clock()
	local free: Popup? = nil
	for _, item in popups do
		if free == nil or item.Until < free.Until then
			free = item
		end
	end
	if #popups < POPUPS and (free == nil or free.Until > now) then
		local part = Instance.new("Part")
		part.Name = "DeepNumber"
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
		part.Transparency = 1
		part.Size = Vector3.one
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(120, 44)
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		gui.Parent = part
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.FontFace = Theme.Heading
		label.Parent = gui
		local edge = Instance.new("UIStroke")
		edge.Color = Theme.Ink
		edge.Thickness = 2.5
		edge.Parent = label
		part.Parent = workspace
		free = { Part = part, Gui = gui, Label = label, Until = 0, From = at }
		table.insert(popups, free :: Popup)
	end
	if free then
		free.From = at + Vector3.new(random:NextNumber(-2, 2), 0, random:NextNumber(-2, 2))
		free.Until = now + POPUP_SECONDS
		free.Label.Text = text
		free.Label.TextColor3 = color
		free.Label.TextSize = size
		free.Gui.Enabled = true
		free.Part.Position = free.From
	end
end

local function stepPopups()
	local now = os.clock()
	for _, item in popups do
		if item.Gui.Enabled then
			local left = (item.Until - now) / POPUP_SECONDS
			if left <= 0 then
				item.Gui.Enabled = false
			else
				item.Part.Position = item.From + UP * (1 - left * left) * 7
				item.Label.TextTransparency = math.clamp(1 - left * 3, 0, 1)
			end
		end
	end
end

-- Marks --------------------------------------------------------------------------------------------------------------

local function sound(look: string): string
	if look == "Spit" then
		return "BattleSplash"
	end
	return if look == "Lunge" then "BattleSwing" else "BattleStomp"
end

-- Something shoots up out of the ground and sinks back.
local function spout(at: Vector3, radius: number, high: number, color: Color3, neon: boolean)
	local parts: { BasePart } = {}
	for index, share in { 1, 0.62 } do
		local wide = radius * share * 1.5
		local column =
			take(parts, "Cylinder", Vector3.new(1, wide, wide), color:Lerp(Color3.new(1, 1, 1), index * 0.18), 0.25)
		if column and neon then
			column.Material = Enum.Material.Neon
		end
	end
	add(parts, function(_, age)
		for index, part in parts do
			local tall =
				math.max(0.2, high * (if index == 1 then 0.7 else 1) * math.sin(math.clamp(age / 0.55, 0, 1) * math.pi))
			part.Size = Vector3.new(tall, part.Size.Y, part.Size.Z)
			PartPool.Move(part, CFrame.new(at + UP * tall / 2) * FLAT)
		end
		return age < 0.55
	end)
end

-- Ground that goes on hurting for a while.
local function puddle(at: Vector3, radius: number, seconds: number, color: Color3)
	local parts: { BasePart } = {}
	local pool = take(parts, "Cylinder", Vector3.new(0.4, radius * 2, radius * 2), color, 0.35)
	if pool then
		pool.Material = Enum.Material.Neon
		PartPool.Move(pool, CFrame.new(at + UP * 0.3) * FLAT)
	end
	add(parts, function(_, age)
		if pool then
			local wide = radius * 2 * (0.96 + 0.04 * math.sin(age * 7))
			pool.Size = Vector3.new(0.4, wide, wide)
			pool.Transparency = 0.35 + 0.6 * math.clamp((age - seconds + 0.6) / 0.6, 0, 1)
		end
		return age < seconds
	end)
end

local function landing(name: string, at: Vector3, radius: number)
	local own, look = DeepAreas.Look(level, name), DeepAreas.Like(name)
	play(if own and own.Sound then own.Sound else sound(look), at)
	if own then
		puff(at, radius, own.Color)
		if own.From == "Below" then
			spout(at, radius, own.Size or 34, own.Color, own.Neon == true)
		elseif own.From == "Above" then
			burst(at + UP * 2, own.Color, 5, 3, 34)
		end
		local body = hostOf(me)
		if body and (chest(body) - at).Magnitude < radius + 40 then
			shake(0.35)
		end
		return
	end
	if look == "Spit" then
		puff(at, radius, Color3.fromRGB(150, 235, 140))
	elseif look == "Lunge" then
		puff(at, radius * 0.6, Color3.fromRGB(150, 134, 116))
	else
		puff(at, radius, Color3.fromRGB(150, 134, 116))
		local host = hostOf(me)
		if host and (chest(host) - at).Magnitude < radius + 60 then
			shake(if look == "Rocks" then 0.35 else 0.6)
		end
		if look == "Rocks" then
			burst(at + UP * 2, Color3.fromRGB(120, 112, 104), 5, 3, 34)
		end
	end
end

-- A circle that fills from its middle; full means now.
local function circle(event: Event, at: Vector3, seconds: number)
	local radius = event.Radius or 10
	local name = event.Name or ""
	local look, own = DeepAreas.Like(name), DeepAreas.Look(level, name)
	local parts: { BasePart } = {}
	local edge = take(parts, "Cylinder", Vector3.new(0.3, radius * 2, radius * 2), WARN, 0.62)
	local fill = take(parts, "Cylinder", Vector3.new(0.3, 1, 1), FILL, 0.4)
	if edge then
		edge.Material = Enum.Material.Neon
		PartPool.Move(edge, CFrame.new(at + UP * 0.25) * FLAT)
	end
	if fill then
		fill.Material = Enum.Material.Neon
		PartPool.Move(fill, CFrame.new(at + UP * 0.4) * FLAT)
	end
	-- What comes flying
	local from: Vector3? = nil
	local missile: BasePart? = nil
	local flight = 0
	if own then
		local size = own.Size or 4.5
		if own.From == "Mob" then
			local mob = if event.Mob then DeepMobs.PlaceOf(event.Mob) else nil
			from = (mob or at) + UP * 12
			missile = take(parts, own.Shape or "Ball", Vector3.one * size, own.Color, 0)
			flight = math.min(0.85, seconds)
		elseif own.From == "Above" then
			from = at + UP * 78
			missile = take(parts, own.Shape or "Block", Vector3.one * size, own.Color, 0)
			flight = math.min(0.5, seconds)
		end
	elseif look == "Spit" then
		local mob = if event.Mob then DeepMobs.PlaceOf(event.Mob) else nil
		from = (mob or at) + UP * 12
		missile = take(parts, "Ball", Vector3.one * 4.5, Color3.fromRGB(150, 255, 150), 0)
		flight = math.min(0.85, seconds)
	elseif look == "Rocks" then
		from = at + UP * 78
		missile = take(parts, "Block", Vector3.one * radius * 0.9, Color3.fromRGB(110, 102, 96), 0)
		flight = math.min(0.5, seconds)
	end
	if missile then
		missile.Transparency = 1
		if (own and own.Neon) or (own == nil and look == "Spit") then
			missile.Material = Enum.Material.Neon
		end
	end
	add(parts, function(_, age)
		local share = math.clamp(age / seconds, 0, 1)
		if fill then
			fill.Size = Vector3.new(0.3, radius * 2 * share, radius * 2 * share)
		end
		if edge then
			edge.Transparency = 0.62 - 0.2 * math.abs(math.sin(age * 9)) * share
		end
		if missile and from and seconds - age <= flight then
			local way = math.clamp(1 - (seconds - age) / flight, 0, 1)
			missile.Transparency = 0
			local above = if own then own.From == "Above" else look == "Rocks"
			local arc = if not above then math.sin(way * math.pi) * 24 else 0
			local place = from:Lerp(at, if above then way * way else way) + UP * arc
			PartPool.Move(missile, CFrame.new(place) * CFrame.Angles(age * 7, age * 5, 0))
		end
		if age >= seconds then
			landing(name, at, radius)
			if event.Stay then
				puddle(at, radius, event.Stay, if own then own.Color else FILL)
			end
			return false
		end
		return true
	end, event.Mark)
end

-- A lane along which something will rush.
local function lane(event: Event, at: Vector3, seconds: number)
	local radius, length = event.Radius or 5, event.Length or 20
	local way = Vector3.new(event.DX or 0, 0, event.DZ or 1)
	local base = CFrame.lookAt(at, at + way)
	local parts: { BasePart } = {}
	local edge = take(parts, "Block", Vector3.new(radius * 2, 0.3, length), WARN, 0.62)
	local fill = take(parts, "Block", Vector3.new(radius * 2, 0.3, 0.1), FILL, 0.4)
	if edge then
		edge.Material = Enum.Material.Neon
		PartPool.Move(edge, base * CFrame.new(0, 0.25, -length / 2))
	end
	if fill then
		fill.Material = Enum.Material.Neon
	end
	local own = DeepAreas.Look(level, event.Name or "")
	local runner: BasePart? = nil
	if own and own.From == "Along" then
		runner = take(parts, own.Shape or "Block", Vector3.one * (own.Size or radius * 1.6), own.Color, 1)
		if runner and own.Neon then
			runner.Material = Enum.Material.Neon
		end
	end
	local rush = 0.35 -- seconds that it needs to run along, after the blow
	local landed = false
	add(parts, function(_, age)
		if landed or (age >= seconds and runner) then
			if not landed then
				landed = true
				landing(event.Name or "", at + way * length * 0.5, radius)
				for _, part in { edge, fill } :: { BasePart } do
					part.Transparency = 1
				end
			end
			local far = math.clamp((age - seconds) / rush, 0, 1) * length
			if runner then
				runner.Transparency = 0
				PartPool.Move(runner, base * CFrame.new(0, runner.Size.Y / 2, -far) * CFrame.Angles(-far / 6, 0, 0))
			end
			return age < seconds + rush
		end
		local share = math.clamp(age / seconds, 0, 1)
		if fill then
			fill.Size = Vector3.new(radius * 2, 0.3, math.max(0.1, length * share))
			PartPool.Move(fill, base * CFrame.new(0, 0.4, -length * share / 2))
		end
		if age >= seconds then
			landing(event.Name or "", at + way * length * 0.8, radius)
			return false
		end
		return true
	end, event.Mark)
end

-- A wave running outwards: jump through it with a dash.
local function wave(event: Event, at: Vector3, seconds: number)
	local reach, speed = event.Radius or 100, event.Speed or 60
	local count = 30
	local parts: { BasePart } = {}
	for _ = 1, count do
		local part = take(parts, "Block", Vector3.new(4, 6, 3), WARN, 0.25)
		if part then
			part.Material = Enum.Material.Neon
		end
	end
	local core = take(parts, "Cylinder", Vector3.new(0.3, 1, 1), FILL, 0.4)
	local struck = false
	add(parts, function(_, age)
		if age < seconds then
			local size = 26 * age / seconds
			if core then
				core.Size = Vector3.new(0.3, size, size)
				PartPool.Move(core, CFrame.new(at + UP * 0.3) * FLAT)
			end
			return true
		end
		if not struck then
			struck = true
			landing("Slam", at, 24)
			if core then
				core.Transparency = 1
			end
		end
		local far = (age - seconds) * speed
		for index, part in parts do
			if part ~= core then
				local angle = index / count * math.pi * 2
				local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
				local spot = at + out * far
				part.Size = Vector3.new(math.max(2, far * math.pi * 2 / count * 0.9), 5, 3)
				part.Transparency = 0.25 + 0.6 * far / reach
				PartPool.Move(part, CFrame.lookAt(spot + UP * 2, spot + out + UP * 2))
			end
		end
		return far < reach
	end, event.Mark)
end

local function cancel(mark: number?)
	for index = #things, 1, -1 do
		if mark and things[index].Mark == mark then
			for _, part in things[index].Parts do
				PartPool.Give(part)
			end
			table.remove(things, index)
		end
	end
end

-- Light that somebody lit, as wide as it keeps mobs away.
local function glow(at: Vector3, radius: number, seconds: number)
	local parts: { BasePart } = {}
	local pool = take(parts, "Cylinder", Vector3.new(0.3, radius * 2, radius * 2), Color3.fromRGB(255, 220, 140), 0.7)
	if pool then
		pool.Material = Enum.Material.Neon
		PartPool.Move(pool, CFrame.new(at + UP * 0.2) * FLAT)
	end
	add(parts, function(_, age)
		if pool then
			-- It flickers before it goes out
			local late = age > seconds - 2.5
			pool.Transparency = if late then 0.7 + 0.2 * math.abs(math.sin(age * 8)) else 0.7
		end
		return age < seconds
	end)
end

-- A hero's rune: a ring of light runs out over the ground, and what lasts leaves a circle that fades with it.
local function rune(event: Event, at: Vector3)
	local hero = PartyConfig.Heroes[event.Name or ""]
	if hero == nil then
		return
	end
	local skill = hero.Skill
	local radius, color = event.Radius or skill.Radius, skill.Color
	for ring = 1, 2 do
		local parts: { BasePart } = {}
		local disc = take(parts, "Cylinder", Vector3.new(0.3, 2, 2), color, 0.35)
		if disc == nil then
			return
		end
		disc.Material = Enum.Material.Neon
		local wait = (ring - 1) * 0.14
		add(parts, function(_, age)
			local share = math.clamp((age - wait) / 0.5, 0, 1)
			local wide = radius * 2 * (1 - (1 - share) ^ 3)
			disc.Size = Vector3.new(0.3, math.max(2, wide), math.max(2, wide))
			disc.Transparency = 0.45 + 0.55 * share
			PartPool.Move(disc, CFrame.new(at + UP * (0.3 + ring * 0.15)) * FLAT)
			return share < 1
		end)
	end
	-- Sparks that rise in a circle
	local sparks = few(12)
	for index = 1, sparks do
		local parts: { BasePart } = {}
		local spark = take(parts, "Block", Vector3.new(0.9, 3.4, 0.9), color, 0)
		if spark == nil then
			return
		end
		spark.Material = Enum.Material.Neon
		local angle = index / sparks * math.pi * 2
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		add(parts, function(_, age)
			local share = age / 0.8
			spark.Transparency = share * share
			PartPool.Move(spark, CFrame.new(at + out * radius * (0.2 + 0.6 * share) + UP * (3 + 16 * share)))
			return share < 1
		end)
	end
	local seconds = event.Seconds
	if seconds then
		local parts: { BasePart } = {}
		local pool = take(parts, "Cylinder", Vector3.new(0.3, radius * 2, radius * 2), color, 1)
		if pool then
			pool.Material = Enum.Material.Neon
			PartPool.Move(pool, CFrame.new(at + UP * 0.2) * FLAT)
			add(parts, function(_, age)
				pool.Transparency = 0.86 + 0.14 * math.clamp(age / seconds, 0, 1) ^ 4
				return age < seconds
			end)
		end
	end
end

-- Pieces that fly into the bag ---------------------------------------------------------------------------------------

local function collect(at: Vector3, goods: { [string]: number }, id: number)
	local order = 0
	for good, amount in goods do
		for _ = 1, math.min(amount, few(if id == me then 5 else 2)) do
			local parts: { BasePart } = {}
			local color = if GoodsConfig[good] then GoodsConfig[good].Color else WARN
			local part = take(parts, "Block", Vector3.one * random:NextNumber(1.6, 2.4), color, 0)
			if part == nil then
				return
			end
			if good == "Gems" then
				part.Material = Enum.Material.Neon
			end
			order += 1
			local out = random:NextUnitVector()
			local rest = at + Vector3.new(out.X * 9, 3 + math.abs(out.Y) * 9, out.Z * 9)
			local wait = 0.3 + order * 0.04
			add(parts, function(_, age)
				local turn = CFrame.Angles(age * 6, age * 8, 0)
				if age < wait then
					PartPool.Move(part, CFrame.new(at:Lerp(rest, 1 - (1 - age / wait) ^ 2)) * turn)
					return true
				end
				local host = hostOf(id)
				local share = (age - wait) / 0.32
				if host == nil or share >= 1 then
					if id == me then
						play("Pick")
					end
					return false
				end
				PartPool.Move(part, CFrame.new(rest:Lerp(chest(host), share * share)) * turn)
				return true
			end)
		end
	end
end

-- Blows of golems ----------------------------------------------------------------------------------------------------

function DeepFx.Swing(id: number, combo: number)
	local host = hostOf(id)
	if host then
		local big = combo == DeepConfig.Rules.Combo.Every
		Poses.Play(host, if big then "Shove" else "Throw", if big then 0.36 else 0.28)
		play(if big then "BattleDash" else "BattleSwing", chest(host))
	end
end

local function placeOf(event: Event): Vector3
	return DeepPlace.ToWorld(level, event.X or 0, event.Z or 0)
end

-- Events of the level the player is on.
function DeepFx.Event(event: Event)
	local kind = event.Kind
	if kind == "Mark" then
		local at, seconds = placeOf(event), math.max(0.05, event.Seconds or 1)
		if event.Speed then
			wave(event, at, seconds)
		elseif event.Length then
			lane(event, at, seconds)
		else
			circle(event, at, seconds)
		end
	elseif kind == "Cancel" then
		cancel(event.Mark)
	elseif kind == "Swing" and event.Id ~= me then
		DeepFx.Swing(event.Id or 0, event.Amount or 1) -- one's own was shown at once
	elseif kind == "VeinHit" and event.Vein then
		local at = DeepWorld.VeinPlace(event.Vein) or placeOf(event)
		burst(at, Color3.fromRGB(168, 158, 146), 3, 1.5, 30)
		play("Dig", at)
		if event.Id == me then
			Feel.Buzz("Dig")
		end
	elseif kind == "VeinBroken" and event.Vein then
		local at = DeepWorld.VeinPlace(event.Vein) or placeOf(event)
		burst(at, Color3.fromRGB(150, 140, 130), 9, 2.6, 44)
		play("Broken", at)
		if event.Id == me then
			shake(0.25)
			Feel.Buzz("Tap")
		end
	elseif (kind == "SiteHit" or kind == "SiteUsed" or kind == "NookOpen") and event.X then
		local at = placeOf(event) + UP * 8
		local used = kind ~= "SiteHit"
		burst(
			at,
			if used then FOUND else Color3.fromRGB(168, 158, 146),
			if used then 9 else 3,
			if used then 2.4 else 1.5,
			38
		)
		play(if kind == "NookOpen" then "Secret" elseif used then "Broken" else "Dig", at)
		if event.Id == me or kind == "NookOpen" then
			Feel.Buzz(if used then "Tap" else "Dig")
			if used then
				shake(0.3)
			end
		end
	elseif kind == "SitesDone" or kind == "GuardsDown" or kind == "Bless" then
		burst(placeOf(event) + UP * 10, FOUND, 14, 2.4, 52)
		play("Secret", placeOf(event))
	elseif kind == "Lamp" then
		glow(placeOf(event), event.Radius or 30, event.Seconds or 10)
	elseif kind == "Heal" and event.Id then
		local host = hostOf(event.Id)
		if host then
			burst(chest(host), Theme.Leaf, 6, 1.8, 26)
			play("Arrived", chest(host))
		end
	elseif kind == "Blocked" then
		local at = placeOf(event) + UP * 8
		burst(at, Color3.fromRGB(220, 226, 236), 3, 1.2, 30)
		play("BattleClank", at)
		if event.Id == me then
			popup(at + UP * 5, "Blocked", Theme.OnColor, 20)
		end
	elseif kind == "Stolen" and event.Id == me then
		popup(placeOf(event) + UP * 10, "Thief!", Theme.Berry, 26)
		play("No")
	elseif kind == "Loot" and event.Goods and event.Id then
		collect(placeOf(event) + UP * 5, event.Goods, event.Id)
	elseif kind == "MobHit" then
		local at = (if event.Mob then DeepMobs.PlaceOf(event.Mob) else nil) or placeOf(event) + UP * 6
		burst(at, Color3.fromRGB(255, 226, 150), 3, 1.2, 34)
		play("BattleHit", at)
		if event.Id == me then
			-- A hero's own blows are the big numbers, those of their people the small ones
			popup(at + UP * 6, tostring(event.Amount or 0), Theme.OnColor, if event.Mate then 16 else 24)
			if event.Mate == nil then
				Feel.Buzz("Tap")
			end
		end
	elseif kind == "MobDown" then
		local at = placeOf(event)
		puff(at, 9, Color3.fromRGB(190, 172, 150))
		play("BattleDown", at)
	elseif kind == "Rise" then
		local at = placeOf(event)
		puff(at, 7, Color3.fromRGB(130, 116, 100))
		play("BattleThud", at)
	elseif kind == "Woke" or kind == "Roar" then
		play("BattleWindUp", if event.Mob then DeepMobs.PlaceOf(event.Mob) else nil)
	elseif kind == "Hurt" and event.Id then
		local host = hostOf(event.Id)
		if host then
			popup(chest(host) + UP * 8, `-{event.Amount or 0}`, Theme.Berry, 26)
			burst(chest(host), Color3.fromRGB(140, 136, 130), 5, 1.8, 34)
			play("BattleClank", chest(host))
		end
		if event.Id == me then
			shake(math.clamp((event.Amount or 10) / 40, 0.3, 1))
			Feel.Buzz("Quake")
		end
	elseif kind == "MateHurt" then
		local at = placeOf(event) + UP * 7
		burst(at, Color3.fromRGB(140, 136, 130), 2, 1.1, 26)
		play("BattleClank", at)
	elseif kind == "MateDown" then
		local at = placeOf(event)
		puff(at, 6, Color3.fromRGB(190, 172, 150))
		play("BattleFall", at)
		if event.Id == me then
			popup(at + UP * 12, "Hurt!", Theme.Berry, 20)
		end
	elseif kind == "Skill" then
		rune(event, placeOf(event))
		play("Secret", placeOf(event))
		if event.Id == me then
			shake(0.5)
			Feel.Buzz("Quake")
		end
	elseif kind == "LevelUp" and event.Id then
		local host = hostOf(event.Id)
		if host then
			burst(chest(host), FOUND, 16, 1.8, 48)
			popup(chest(host) + UP * 9, `Level {event.Amount or 1}!`, Theme.Honey, 30)
			play("BigCheer", chest(host))
		end
	elseif kind == "Dodge" and event.Id then
		local host = hostOf(event.Id)
		if host then
			popup(chest(host) + UP * 8, "Dodged!", Theme.Honey, 22)
		end
	elseif kind == "Dash" and event.Id then
		local host = hostOf(event.Id)
		if host then
			puff(chest(host) - UP * 8, 6, Color3.fromRGB(170, 158, 140))
			play("BattleDash", chest(host))
		end
	elseif kind == "Down" and event.Id then
		local host = hostOf(event.Id)
		if host then
			Poses.Play(host, "Dizzy", DeepConfig.Rules.DownSeconds)
			play("BattleFall", chest(host))
		end
	end
end

function DeepFx.Enter(number: number)
	DeepFx.Clear()
	level = number
end

function DeepFx.Clear()
	for _, thing in things do
		for _, part in thing.Parts do
			PartPool.Give(part)
		end
	end
	table.clear(things)
	for _, item in popups do
		item.Gui.Enabled = false
	end
end

function DeepFx.Step(dt: number)
	-- Backwards, because things leave the list, and what they add at the end must wait for the next frame
	for index = #things, 1, -1 do
		local thing = things[index]
		thing.Age += dt
		if not thing.Step(thing, thing.Age, dt) then
			for _, part in thing.Parts do
				PartPool.Give(part)
			end
			local at = table.find(things, thing)
			if at then
				table.remove(things, at)
			end
		end
	end
	PartPool.Flush()
	stepPopups()
end

return DeepFx
