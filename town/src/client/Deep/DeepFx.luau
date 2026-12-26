--!strict
-- What the Deep looks and sounds like while things happen: marks that fill up on the ground before a blow lands,
-- spores and falling rocks, dust, numbers, and pieces of ore flying into the bag. Decides nothing. Mobs and veins
-- themselves are drawn by DeepMobs and DeepWorld.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DeepConfig = require(Shared.Config.DeepConfig)
local DeepPlace = require(Shared.DeepPlace)
local DeepSim = require(Shared.Sim.DeepSim)
local Feel = require(Shared.Config.Deep.Feel)
local GoodsConfig = require(Shared.Config.GoodsConfig)
local HeroLook = require(Shared.HeroLook)
local PartyConfig = require(Shared.Config.PartyConfig)

local Client = script.Parent.Parent
local DeepAreas = require(script.Parent.DeepAreas)
local DeepBits = require(script.Parent.DeepBits)
local DeepCamera = require(script.Parent.DeepCamera)
local DeepMobs = require(script.Parent.DeepMobs)
local DeepParty = require(script.Parent.DeepParty)
local DeepRunes = require(script.Parent.DeepRunes)
local DeepWorld = require(script.Parent.DeepWorld)
local Touch = require(Client:WaitForChild("Ui").Feel)
local HeroPose = require(Client:WaitForChild("Inside").HeroPose)
local PartPool = require(Client:WaitForChild("Battle").PartPool)
local Poses = require(Client.Battle.Poses)
local Theme = require(Client.Ui.Theme)

type Event = DeepSim.Event

local DeepFx = {}

local WARN, FILL = Color3.fromRGB(255, 120, 70), Color3.fromRGB(255, 62, 48)
local BED = Color3.fromRGB(74, 12, 16) -- under every mark, so that it stands out on light ground as well as on dark
local HOT, LAST = Color3.fromRGB(255, 214, 160), 0.16 -- a mark flares up so many seconds before the blow
local RIM = 0.9 -- studs of bright edge round a mark
local FOUND = Color3.fromRGB(255, 226, 150)
local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder lying on the ground
local UP = Vector3.yAxis

local add, take, few, burst, puff, popup =
	DeepBits.Add, DeepBits.Take, DeepBits.Few, DeepBits.Burst, DeepBits.Puff, DeepBits.Popup
local random = DeepBits.Random

local sounds: any = nil
local hostOf: (id: number?) -> Model?
local me = 0
local level = 0

function DeepFx.Start(controllers: { [string]: any }, userId: number)
	sounds = controllers.SoundController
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

local shake = DeepCamera.Shake

local function chest(host: Model): Vector3
	local torso = host:FindFirstChild("UpperTorso")
	return if torso and torso:IsA("BasePart") then torso.Position else host:GetPivot().Position
end

local function groundUnder(host: Model): Vector3
	local at = host:GetPivot().Position
	return Vector3.new(at.X, DeepPlace.ToWorld(level, 0, 0).Y, at.Z)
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
	local edge = take(parts, "Cylinder", Vector3.new(0.3, radius * 2, radius * 2), WARN, 0)
	local inner = math.max(1, radius - RIM) * 2
	local bed = take(parts, "Cylinder", Vector3.new(0.3, inner, inner), BED, 0.12)
	local fill = take(parts, "Cylinder", Vector3.new(0.3, 1, 1), FILL, 0.1)
	if edge then
		edge.Material = Enum.Material.Neon
		PartPool.Move(edge, CFrame.new(at + UP * Feel.MarkHigh) * FLAT)
	end
	if bed then
		PartPool.Move(bed, CFrame.new(at + UP * (Feel.MarkHigh + 0.13)) * FLAT)
	end
	if fill then
		fill.Material = Enum.Material.Neon
		PartPool.Move(fill, CFrame.new(at + UP * (Feel.MarkHigh + 0.25)) * FLAT)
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
			fill.Size = Vector3.new(0.3, inner * share, inner * share)
		end
		if fill and seconds - age < LAST and fill.Color ~= HOT then
			fill.Color, fill.Transparency = HOT, 0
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
	local edge = take(parts, "Block", Vector3.new(radius * 2, 0.3, length), WARN, 0)
	local wide = math.max(1, radius - RIM) * 2
	local bed = take(parts, "Block", Vector3.new(wide, 0.3, math.max(1, length - RIM * 2)), BED, 0.12)
	local fill = take(parts, "Block", Vector3.new(wide, 0.3, 0.1), FILL, 0.1)
	if edge then
		edge.Material = Enum.Material.Neon
		PartPool.Move(edge, base * CFrame.new(0, Feel.MarkHigh, -length / 2))
	end
	if bed then
		PartPool.Move(bed, base * CFrame.new(0, Feel.MarkHigh + 0.13, -length / 2))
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
				for _, part in { edge, bed, fill } :: { BasePart } do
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
			local far = math.max(0.1, (length - RIM * 2) * share)
			fill.Size = Vector3.new(wide, 0.3, far)
			PartPool.Move(fill, base * CFrame.new(0, Feel.MarkHigh + 0.25, -RIM - far / 2))
			if seconds - age < LAST and fill.Color ~= HOT then
				fill.Color, fill.Transparency = HOT, 0
			end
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
	local core = take(parts, "Cylinder", Vector3.new(0.3, 1, 1), FILL, 0.1)
	local struck = false
	add(parts, function(_, age)
		if age < seconds then
			local size = 26 * age / seconds
			if core then
				core.Size = Vector3.new(0.3, size, size)
				PartPool.Move(core, CFrame.new(at + UP * (Feel.MarkHigh + 0.25)) * FLAT)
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

local function colorOf(host: Model): Color3
	local kit = host:FindFirstChild(HeroLook.Folder)
	local hero = PartyConfig.Heroes[tostring(if kit then kit:GetAttribute("Kind") else nil)]
	return if hero then hero.Skill.Color else FOUND
end

-- The way of a blow through the air, drawn a piece at a time from one side of the hero to the other
local function arc(host: Model, way: Vector3, blow: Feel.Blow, big: boolean, color: Color3)
	local parts: { BasePart } = {}
	local count = few(if big then 14 else 9)
	for _ = 1, count do
		local part = take(parts, "Block", Vector3.one, color:Lerp(Color3.new(1, 1, 1), 0.55), 1)
		if part then
			part.Material = Enum.Material.Neon
		end
	end
	local from, to, reach = blow.Arc.From, blow.Arc.To, blow.Arc.Reach
	local long = math.rad(math.abs(to - from)) * reach / count * 1.15
	local begins, runs, stays = blow.Lands * 0.7, blow.Lands * 0.75, if big then 0.2 else 0.14
	local feet = host:GetPivot().Position
	add(parts, function(_, age)
		local at = if host.Parent then host:GetPivot().Position else feet
		feet = at
		for index, part in parts do
			local share = (index - 0.5) / count
			local since = age - begins - runs * share
			local left = 1 - since / stays
			local shows = since >= 0 and left > 0
			part.Transparency = if shows then 1 - 0.85 * left else 1
			if shows then
				local turn = math.rad(from + (to - from) * share)
				local out = CFrame.fromAxisAngle(UP, -turn):VectorToWorldSpace(way)
				-- Thick in the middle, thin at its ends
				local thick = math.sin(share * math.pi) * (if big then 4.4 else 3) * left + 0.3
				part.Size = Vector3.new(long, 0.4, thick)
				local spot = at + out * (reach - thick / 2) + UP * (blow.Arc.High - 7 + (share - 0.5) * 3)
				PartPool.Move(part, CFrame.lookAt(spot, spot + out))
			end
		end
		return age < begins + runs + stays
	end)
end

-- `way`: flat and of length 1; nil is where the hero looks.
function DeepFx.Swing(id: number, combo: number, way: Vector3?)
	local host = hostOf(id)
	if host == nil then
		return
	end
	local big = combo == DeepConfig.Rules.Combo.Every
	local look = way or host:GetPivot().LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
	local color = colorOf(host)
	local blow = Feel.Blows[combo] or Feel.Blows[1]
	HeroPose.Strike(host, combo, color)
	arc(host, flat, blow, big, color)
	play(if big then "DeepSwingBig" else "DeepSwing", chest(host))
	if big then
		-- It comes down on the ground, whether it meets anybody or not
		add({}, function(_, age)
			if age < blow.Lands * 1.3 then
				return true
			end
			local at = groundUnder(host) + flat * 11
			puff(at, 7, Color3.fromRGB(170, 158, 140))
			DeepBits.Ring(at, color, 3, 15, 0.26, 2.4, 16)
			if id == me then
				shake(0.3)
			end
			return false
		end)
	end
end

local function placeOf(event: Event): Vector3
	return DeepPlace.ToWorld(level, event.X or 0, event.Z or 0)
end

-- One's own hero stands where something will land: that is worth a sound.
local function warnOf(event: Event, at: Vector3)
	local host = hostOf(me)
	if host == nil or event.Mob == nil then
		return
	end
	local off = (host:GetPivot().Position - at) * Vector3.new(1, 0, 1)
	local along = math.clamp(off:Dot(Vector3.new(event.DX or 0, 0, event.DZ or 0)), 0, event.Length or 0)
	local aside = (off - Vector3.new(event.DX or 0, 0, event.DZ or 0) * along).Magnitude
	if aside < (event.Radius or 10) + 2 then
		play("DeepWarn")
	end
end

-- A blow that met a creature.
local function mobHit(event: Event)
	local id, own = event.Mob, event.Id == me and event.Mate == nil
	local at = (if id then DeepMobs.PlaceOf(id) else nil) or placeOf(event) + UP * 6
	local host = if event.Mate == nil then hostOf(event.Id) else nil
	local big = event.Big == true
	if event.Mate or host == nil then
		burst(at, FOUND, 2, 1, 30)
		play("BattleHit", at)
		if event.Id == me then
			-- A hero's own blows are the big numbers, those of their people the small ones
			popup(at + UP * 6, tostring(event.Amount or 0), Theme.OnColor, 15)
		end
		return
	end
	local color = colorOf(host)
	local off = at - chest(host)
	local flat = Vector3.new(off.X, 0, off.Z)
	local way = if flat.Magnitude > 0.1 then flat.Unit else Vector3.new(0, 0, -1)
	local config = if event.Name then DeepConfig.Mobs[event.Name] else nil
	local met = at - way * (if config then config.Radius * 0.7 else 3)
	if id then
		DeepMobs.Struck(id, way, big)
	end
	DeepBits.Flash(met, color, if big then 7 else 3.6)
	DeepBits.Streaks(met, way, color:Lerp(Color3.new(1, 1, 1), 0.5), if big then 9 else 5, if big then 24 else 14)
	if big then
		burst(met, Color3.fromRGB(150, 140, 130), 5, 1.8, 48)
	end
	play(if big then "DeepHitBig" else "DeepHit", at)
	if own then
		HeroPose.Stop(host, if big then Feel.Stop.Big else Feel.Stop.Small)
		shake(if big then 0.55 else 0.16)
		popup(
			at + UP * 7,
			tostring(event.Amount or 0),
			if big then Theme.Accent else Theme.OnColor,
			if big then 40 else 26
		)
		Touch.Buzz(if big then "Quake" else "Tap")
	end
end

-- A guardian wakes, or has had enough: a wave of dust and light, and everybody looks.
local function roar(at: Vector3, color: Color3, furious: boolean)
	DeepBits.Ring(at, color, 8, if furious then 80 else 60, 0.9, if furious then 12 else 7, 40)
	puff(at, 26, Color3.fromRGB(150, 134, 116))
	burst(at + UP * 4, Color3.fromRGB(130, 118, 104), 14, 3, 60)
	play(if furious then "DeepFury" else "DeepWakes", at)
	DeepCamera.Show(at + UP * 12)
	shake(1)
end

-- It breaks three times over before it is still.
local function guardianDown(at: Vector3, color: Color3)
	DeepCamera.Show(at + UP * 8)
	for index = 0, 2 do
		local beat = index
		add({}, function(_, age)
			if age < beat * 0.28 then
				return true
			end
			local spot = at
				+ Vector3.new(random:NextNumber(-8, 8), 0, random:NextNumber(-8, 8)) * (if beat == 2 then 0 else 1)
			DeepBits.Flash(spot + UP * 10, color, 9 + beat * 5)
			DeepBits.Ring(spot, color, 5, 34 + beat * 24, 0.6, 5 + beat * 3, 30)
			burst(spot + UP * 8, if beat == 2 then FOUND else color, 10 + beat * 5, 2.2, 56 + beat * 10)
			puff(spot, 16 + beat * 5, Color3.fromRGB(190, 172, 150))
			shake(0.6 + beat * 0.2)
			play(if beat == 2 then "BattleDown" else "DeepHitBig", at)
			return false
		end)
	end
end

local function callRune(event: Event, at: Vector3)
	local hero = PartyConfig.Heroes[event.Name or ""]
	if hero == nil then
		return
	end
	local host = hostOf(event.Id)
	local radius = event.Radius or hero.Skill.Radius
	local friends = DeepParty.Near(at, radius)
	table.insert(friends, at)
	if host then
		HeroPose.Strike(host, 3, hero.Skill.Color, 1.5)
	end
	DeepRunes.Call(event.Name or "", {
		At = at,
		Radius = radius,
		Seconds = event.Seconds,
		Color = hero.Skill.Color,
		Feet = function(): Vector3?
			return if host and host.Parent then groundUnder(host) else nil
		end,
		Friends = friends,
		Foes = DeepMobs.Near(at, radius),
	})
	play(`DeepRune{hero.Skill.Kind}`, at)
	if event.Id == me then
		shake(if hero.Skill.Kind == "Blast" or hero.Skill.Kind == "Wall" then 0.9 else 0.35)
		Touch.Buzz("Quake")
	end
end

-- Events of the level the player is on.
function DeepFx.Event(event: Event)
	local kind = event.Kind
	if kind == "Mark" then
		local at, seconds = placeOf(event), math.max(0.05, event.Seconds or 1)
		warnOf(event, at)
		if event.Speed then
			wave(event, at, seconds)
		elseif event.Length then
			lane(event, at, seconds)
		else
			circle(event, at, seconds)
		end
	elseif kind == "Cancel" then
		DeepBits.Cancel(event.Mark)
	elseif kind == "Swing" and event.Id ~= me then
		-- One's own was shown at once
		DeepFx.Swing(event.Id or 0, event.Amount or 1, Vector3.new(event.DX or 0, 0, event.DZ or 1))
	elseif kind == "VeinHit" and event.Vein then
		local at = DeepWorld.VeinPlace(event.Vein) or placeOf(event)
		burst(at, Color3.fromRGB(168, 158, 146), 3, 1.5, 30)
		play("Dig", at)
		if event.Id == me then
			Touch.Buzz("Dig")
		end
	elseif kind == "VeinBroken" and event.Vein then
		local at = DeepWorld.VeinPlace(event.Vein) or placeOf(event)
		burst(at, Color3.fromRGB(150, 140, 130), 9, 2.6, 44)
		play("Broken", at)
		if event.Id == me then
			shake(0.25)
			Touch.Buzz("Tap")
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
			Touch.Buzz(if used then "Tap" else "Dig")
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
		popup(placeOf(event) + UP * 10, "Thief!", Theme.Bad, 26)
		play("No")
	elseif kind == "Loot" and event.Goods and event.Id then
		collect(placeOf(event) + UP * 5, event.Goods, event.Id)
	elseif kind == "MobHit" then
		mobHit(event)
	elseif kind == "MobDown" then
		local at = placeOf(event)
		local config = DeepConfig.Mobs[event.Name or ""]
		if config and config.Boss then
			guardianDown(at, config.Glow)
		else
			puff(at, if config then config.Radius * 2 else 9, Color3.fromRGB(190, 172, 150))
			burst(at + UP * 6, if config then config.Glow else FOUND, 5, 1.3, 46)
			play("DeepDown", at)
		end
	elseif kind == "Rise" then
		local at = placeOf(event)
		puff(at, 7, Color3.fromRGB(130, 116, 100))
		play("BattleThud", at)
	elseif kind == "Woke" or kind == "Fury" then
		local config = DeepConfig.Mobs[event.Name or ""]
		if config and config.Boss then
			roar(placeOf(event), config.Glow, kind == "Fury")
		else
			play("BattleWindUp", placeOf(event))
		end
	elseif kind == "Roar" then
		play("BattleWindUp", if event.Mob then DeepMobs.PlaceOf(event.Mob) else nil)
	elseif kind == "Hurt" and event.Id then
		local host = hostOf(event.Id)
		if host then
			popup(chest(host) + UP * 8, `-{event.Amount or 0}`, Theme.Bad, 26)
			burst(chest(host), Color3.fromRGB(140, 136, 130), 5, 1.8, 34)
			play("BattleClank", chest(host))
		end
		if event.Id == me then
			shake(math.clamp((event.Amount or 10) / 40, 0.3, 1))
			Touch.Buzz("Quake")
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
			popup(at + UP * 12, "Hurt!", Theme.Bad, 20)
		end
	elseif kind == "Skill" then
		callRune(event, placeOf(event))
	elseif kind == "LevelUp" and event.Id then
		local host = hostOf(event.Id)
		if host then
			burst(chest(host), FOUND, 16, 1.8, 48)
			popup(chest(host) + UP * 9, `Level {event.Amount or 1}!`, Theme.Accent, 30)
			play("BigCheer", chest(host))
		end
	elseif kind == "Dodge" and event.Id then
		local host = hostOf(event.Id)
		if host then
			popup(chest(host) + UP * 8, "Dodged!", Theme.Accent, 22)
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
			DeepBits.Flash(chest(host), Theme.Bad, 9)
			play("BattleFall", chest(host))
		end
	end
end

function DeepFx.Enter(number: number)
	DeepFx.Clear()
	level = number
end

function DeepFx.Clear()
	DeepBits.Clear()
end

function DeepFx.Step(dt: number)
	DeepBits.Step(dt)
end

return DeepFx
