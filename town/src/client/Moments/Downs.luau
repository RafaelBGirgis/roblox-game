--!strict
-- The Long Gust of the Windy Downs: three long waves of wind roll over the hills the way WeatherConfig.WindWay blows.
-- Each is a front some 460 studs broad that hugs the ground: a pale streak of wind, leaves tumbling before it, the hats
-- of Hatsoff bowling along, and kites that got away sailing above. Now and then the mayor's hat comes by, big as a barn.
-- Everything is laid out in the world (along and across the wind) and wraps round the golem, so it never runs out.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local WeatherConfig = require(ReplicatedStorage.Shared.Config.WeatherConfig)

local rgb = Color3.fromRGB
local WIND = WeatherConfig.WindWay.Unit
local ACROSS = Vector3.new(-WIND.Z, 0, WIND.X)
local UP = Vector3.yAxis

local WAVES = 3
local LONG = 900 -- studs along the wind before a wave comes round again
local BROAD = 460 -- across the wind
local SPEED = 96 -- studs a second: a little faster than most golems run
local WATER = -6
local LOOK = 4 -- frames between two looks at the ground under one thing

local LEAVES = { rgb(244, 178, 62), rgb(226, 108, 62), rgb(170, 196, 84), rgb(250, 214, 110) }
local HATS = { rgb(226, 92, 80), rgb(74, 150, 206), rgb(250, 190, 66), rgb(150, 110, 200), rgb(86, 176, 122) }
local PALE = rgb(255, 255, 246)

type Thing = {
	Part: BasePart,
	Kind: "Leaf" | "Hat" | "Kite" | "Tail" | "Streak" | "Dust" | "Great",
	Along: number, -- studs before (+) or behind its wave
	Side: number, -- across the wind, 0..BROAD
	High: number,
	Seed: number,
	Wave: number,
	Size: Vector3,
	See: number, -- transparency when fully there
	Ground: number,
	Next: number,
}

local things: { Thing } = {}
local emitters: { ParticleEmitter } = {}
local passed: { [number]: number } = {}
local sound: ((key: string, at: Vector3) -> ())?
local frame = 0

local function part(folder: Folder, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local made = Instance.new("Part")
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	made.Material = Enum.Material.SmoothPlastic
	made.Shape = shape or Enum.PartType.Block
	made.Size = size
	made.Color = color
	made.Transparency = 1
	made.Parent = folder
	return made
end

local function add(
	made: BasePart,
	kind: any,
	wave: number,
	along: number,
	side: number,
	high: number,
	see: number
): Thing
	local thing: Thing = {
		Part = made,
		Kind = kind,
		Along = along,
		Side = side % BROAD,
		High = high,
		Seed = (#things * 0.618) % 1,
		Wave = wave,
		Size = made.Size,
		See = see,
		Ground = 0,
		Next = #things % LOOK,
	}
	table.insert(things, thing)
	return thing
end

-- A number in -span/2 .. span/2 that is `value` round a ring of `span`
local function wrap(value: number, span: number): number
	return (value + span / 2) % span - span / 2
end

local function start(folder: Folder, play: (key: string, at: Vector3) -> ())
	table.clear(things)
	table.clear(emitters)
	table.clear(passed)
	sound = play
	frame = 0
	local count = 0
	local function spread(): number
		count += 1
		return (count * 0.381966) % 1
	end
	for wave = 1, WAVES do
		-- The streaks of the front: long, pale, low over the grass
		for index = 1, 3 do
			local streak = part(folder, Vector3.new(BROAD * 0.22, 2.6, 13), PALE)
			streak.Material = Enum.Material.Neon
			add(streak, "Streak", wave, -18 * index, BROAD * (index / 3) + wave * 70, 2 + index * 4, 0.45)
		end
		for _ = 1, 6 do
			local size = 5 + spread() * 3.5
			local leaf = part(folder, Vector3.new(size, 0.3, size * 0.62), LEAVES[1 + count % #LEAVES])
			add(leaf, "Leaf", wave, 4 + spread() * 34, spread() * BROAD, 4 + spread() * 10, 0)
		end
		for index = 1, 3 do
			local wide = 7.5 + spread() * 4
			local hat = part(
				folder,
				Vector3.new(wide * 0.55, wide, wide),
				HATS[1 + (wave + index) % #HATS],
				Enum.PartType.Cylinder
			)
			add(hat, "Hat", wave, -4 - spread() * 30, spread() * BROAD, wide / 2, 0)
		end
		for index = 1, 2 do
			local color = HATS[1 + (wave * 2 + index) % #HATS]
			local side, along, high = spread() * BROAD, -12 - spread() * 44, 40 + spread() * 30
			local kite = add(part(folder, Vector3.new(15, 15, 0.6), color), "Kite", wave, along, side, high, 0)
			local tail = add(part(folder, Vector3.new(1.2, 1.2, 26), PALE), "Tail", wave, along, side, high, 0)
			tail.Seed = kite.Seed
		end
		-- What the front kicks up: one unseen part that rides its middle and throws leaves
		local dust = part(folder, Vector3.new(BROAD * 0.3, 2, 8), PALE)
		add(dust, "Dust", wave, 0, BROAD * 0.5 + wave * 150, 4, 1)
		local emitter = Instance.new("ParticleEmitter")
		emitter.Rate = 0
		emitter.Lifetime = NumberRange.new(1.6, 2.8)
		emitter.Speed = NumberRange.new(26, 44)
		emitter.SpreadAngle = Vector2.new(24, 24)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-260, 260)
		emitter.Acceleration = Vector3.new(0, -9, 0)
		emitter.Color = ColorSequence.new(LEAVES[wave], LEAVES[1 + wave % #LEAVES])
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.2),
			NumberSequenceKeypoint.new(0.5, 2.2),
			NumberSequenceKeypoint.new(1, 0.6),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.15, 0.1),
			NumberSequenceKeypoint.new(0.8, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.LightEmission = 0.2
		emitter.EmissionDirection = Enum.NormalId.Front
		emitter.Parent = dust
		table.insert(emitters, emitter)
	end
	-- The mayor's hat: with the second wave, three parts
	local crown = part(folder, Vector3.new(15, 17, 17), HATS[4], Enum.PartType.Cylinder)
	local brim = part(folder, Vector3.new(2.4, 32, 32), HATS[4], Enum.PartType.Cylinder)
	local band = part(folder, Vector3.new(4, 17.8, 17.8), HATS[3], Enum.PartType.Cylinder)
	for _, made in { crown, brim, band } do
		add(made, "Great", 2, -64, BROAD * 0.5, 16, 0)
	end
end

local function step(_folder: Folder, share: number, clock: number, golem: Vector3)
	frame += 1
	-- Swells up, blows, dies down
	local strength = math.clamp(share / 0.07, 0, 1) * math.clamp((1 - share) / 0.1, 0, 1)
	strength = strength * strength * (3 - 2 * strength)
	local golemAlong, golemSide = golem:Dot(WIND), golem:Dot(ACROSS)
	local fronts: { number } = {}
	for wave = 1, WAVES do
		-- Where the front is, as studs before or behind the golem
		local front = wrap(clock * SPEED + wave * LONG / WAVES + math.sin(wave * 2.4) * 90 - golemAlong, LONG)
		fronts[wave] = front
		local was = passed[wave]
		if
			was ~= nil
			and was < 0
			and front >= 0
			and front < 200
			and strength > 0.3
			and wave < WAVES
			and sound ~= nil
		then
			(sound :: any)("LifeGust", golem)
		end
		passed[wave] = front
		local emitter = emitters[wave]
		if emitter ~= nil then
			emitter.Rate = if math.abs(front) < 380 then 26 * strength else 0
		end
	end

	for _, thing in things do
		local along = wrap(fronts[thing.Wave] + thing.Along, LONG)
		local side = wrap(thing.Side - golemSide, BROAD)
		local kind = thing.Kind
		local seed = thing.Seed
		local time = clock + seed * 40
		if kind == "Leaf" then
			side += math.sin(time * 1.7) * 14
		elseif kind == "Kite" or kind == "Tail" then
			side += math.sin(time * 0.6) * 30
		elseif kind == "Great" then
			side = wrap(thing.Side + math.sin(clock * 0.21) * 120 - golemSide * 0.35, BROAD)
		end
		local x = golem.X + WIND.X * along + ACROSS.X * side
		local z = golem.Z + WIND.Z * along + ACROSS.Z * side
		if frame >= thing.Next or frame <= 1 then
			-- What tumbles along bounces on the grass; what flies counts from the land's own height
			local tumbles = kind == "Leaf" or kind == "Hat" or kind == "Great"
			thing.Ground = math.max(if tumbles then Land.StandAt(x, z) else Land.HeightAt(x, z), WATER)
			thing.Next = frame + LOOK
		end
		-- Fades where the ring closes, far before and far behind, and at its sides
		local edge = math.min(1 - math.abs(along) / (LONG / 2), 1 - math.abs(side) / (BROAD / 2))
		local seen = strength * math.clamp(edge * 6, 0, 1)
		local made = thing.Part
		made.Transparency = 1 - (1 - thing.See) * seen
		if seen <= 0 then
			continue
		end
		local ground = Vector3.new(x, thing.Ground, z)
		if kind == "Streak" or kind == "Dust" then
			local wave = math.sin(time * 2.2) * 1.5
			made.CFrame = CFrame.lookAt(ground + UP * (thing.High + wave), ground + UP * (thing.High + wave) + WIND)
			if kind == "Streak" then
				made.Size = Vector3.new(thing.Size.X * (0.7 + 0.3 * math.sin(time * 0.9)), thing.Size.Y, thing.Size.Z)
			end
		elseif kind == "Leaf" then
			local hop = math.abs(math.sin(time * 2.6)) * thing.High
			made.CFrame = CFrame.new(ground + UP * (1 + hop)) * CFrame.Angles(time * 5.3, time * 3.1, time * 4.2)
		elseif kind == "Hat" then
			-- Bowls along on its brim, with a hop over every bump
			local hop = math.abs(math.sin(time * 1.9)) ^ 2 * 9
			made.CFrame = CFrame.fromMatrix(ground + UP * (thing.High + hop), ACROSS, UP)
				* CFrame.Angles(-time * 7, 0, 0)
				* CFrame.Angles(0, 0.35 * math.sin(time * 1.3), 0)
		elseif kind == "Kite" or kind == "Tail" then
			local high = thing.High + math.sin(time * 1.1) * 7
			local at = ground + UP * high
			local nose = CFrame.lookAt(at, at + WIND + UP * 0.45) * CFrame.Angles(0, 0, math.sin(time * 1.6) * 0.3)
			if kind == "Kite" then
				made.CFrame = nose * CFrame.Angles(0, 0, math.pi / 4)
			else
				made.CFrame = nose
					* CFrame.new(0, 0, 21)
					* CFrame.Angles(math.sin(time * 4) * 0.2, math.cos(time * 3.1) * 0.25, 0)
			end
		else
			-- The mayor's hat tumbles end over end, slow and stately
			local hop = math.abs(math.sin(clock * 0.8)) * 26
			local spin = CFrame.fromMatrix(ground + UP * (thing.High + hop), UP, -WIND)
				* CFrame.Angles(0, 0, -clock * 1.4)
			if thing.Size.X > 10 then
				made.CFrame = spin
			elseif thing.Size.X < 3 then
				made.CFrame = spin * CFrame.new(-8.7, 0, 0)
			else
				made.CFrame = spin * CFrame.new(-5.4, 0, 0)
			end
		end
	end
end

local function stop(_folder: Folder)
	for _, emitter in emitters do
		emitter.Rate = 0
	end
	for _, thing in things do
		thing.Part.Transparency = 1
	end
	table.clear(things)
	table.clear(emitters)
	table.clear(passed)
	sound = nil
end

return { Start = start, Step = step, Stop = stop }
