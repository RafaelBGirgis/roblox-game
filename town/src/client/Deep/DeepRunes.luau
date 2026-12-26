--!strict
-- What the heroes' runes look like in the mine, one of its own for each (PartyConfig.Heroes[..].Skill.Kind). Decides nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Feel = require(Shared.Config.Deep.Feel)
local PartyConfig = require(Shared.Config.PartyConfig)

local DeepBits = require(script.Parent.DeepBits)
local PartPool = require(script.Parent.Parent:WaitForChild("Battle").PartPool)

local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- a cylinder lying on the ground
local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)

-- Where it is called, where the hero is from then on, and where those are whom it reaches
export type Call = {
	At: Vector3, -- on the ground
	Radius: number,
	Seconds: number?,
	Color: Color3,
	Feet: () -> Vector3?,
	Friends: { Vector3 },
	Foes: { Vector3 },
}

local DeepRunes = {}

local add, take, few, random = DeepBits.Add, DeepBits.Take, DeepBits.Few, DeepBits.Random

local function round(index: number, count: number, turn: number?): Vector3
	local angle = index / count * math.pi * 2 + (turn or 0)
	return Vector3.new(math.cos(angle), 0, math.sin(angle))
end

local function neon(part: BasePart?): BasePart?
	if part then
		part.Material = Enum.Material.Neon
	end
	return part
end

-- A carved sign that lights up under the hero: a circle, and four strokes that make a diamond in it.
local function sign(call: Call, size: number, seconds: number)
	local parts: { BasePart } = {}
	local disc = neon(take(parts, "Cylinder", Vector3.new(0.25, 1, 1), call.Color, 0.55))
	local strokes: { BasePart } = {}
	for _ = 1, 4 do
		local stroke = neon(take(parts, "Block", Vector3.one, call.Color:Lerp(WHITE, 0.6), 0))
		if stroke then
			table.insert(strokes, stroke)
		end
	end
	add(parts, function(_, age)
		local open = 1 - (1 - math.min(1, age / 0.22)) ^ 3
		local gone = math.clamp((age - seconds + 0.5) / 0.5, 0, 1)
		if disc then
			disc.Size = Vector3.new(0.25, size * 2 * open + 0.1, size * 2 * open + 0.1)
			disc.Transparency = 0.62 + 0.38 * gone
			PartPool.Move(disc, CFrame.new(call.At + UP * 0.35) * FLAT)
		end
		local reach = size * 0.82 * open
		for index, stroke in strokes do
			local a, b = round(index, 4, age * 0.5) * reach, round(index + 1, 4, age * 0.5) * reach
			stroke.Size = Vector3.new(0.9, 0.3, math.max(0.1, (a - b).Magnitude))
			stroke.Transparency = gone
			local middle = call.At + (a + b) / 2 + UP * 0.55
			PartPool.Move(stroke, CFrame.lookAt(middle, middle + (b - a) + UP * 1e-3))
		end
		return age < seconds
	end)
end

-- Bram: slabs of rock leap out of the ground and circle the hero for as long as they hold.
local function wall(call: Call)
	local seconds, count = call.Seconds or 5, 9
	local parts: { BasePart } = {}
	for _ = 1, count do
		take(parts, "Block", Vector3.new(6.4, 9, 1.8), Color3.fromRGB(150, 158, 146), 0)
	end
	local edges: { BasePart } = {}
	for _ = 1, #parts do
		local edge = neon(take(parts, "Block", Vector3.new(4.4, 0.8, 2.2), call.Color, 0.1))
		if edge then
			table.insert(edges, edge)
		end
	end
	local slabs = #parts - #edges
	add(parts, function(_, age)
		local feet = call.Feet() or call.At
		local up = 1 - (1 - math.min(1, age / 0.3)) ^ 3
		local down = math.clamp((age - seconds + 0.35) / 0.35, 0, 1)
		for index = 1, slabs do
			local out = round(index, slabs, age * 0.9)
			local high = -6 + 11.5 * up - 13 * down + math.sin(age * 2.4 + index) * 0.5
			local spot = feet + out * (13 + 5 * (1 - up)) + UP * high
			local frame = CFrame.lookAt(spot, spot + out) * CFrame.Angles(math.rad(-8), 0, 0)
			PartPool.Move(parts[index], frame)
			local edge = edges[index]
			if edge then
				PartPool.Move(edge, frame * CFrame.new(0, 1.6, 0))
			end
		end
		return age < seconds
	end)
	DeepBits.Ring(call.At, call.Color, 6, 30, 0.45, 7, 24)
	DeepBits.Burst(call.At + UP * 2, Color3.fromRGB(150, 158, 146), 10, 2.2, 46)
end

-- Odile: a warm light goes out from her, and stands over everybody whose wounds it closes.
local function mend(call: Call)
	DeepBits.Ring(call.At, call.Color, 4, call.Radius * 0.55, 0.8, 5, 30)
	for _, friend in call.Friends do
		local parts: { BasePart } = {}
		local pillar = neon(take(parts, "Cylinder", Vector3.new(26, 5, 5), call.Color:Lerp(WHITE, 0.35), 0.5))
		add(parts, function(_, age)
			local share = math.min(1, age / 0.9)
			if pillar then
				local wide = 6 * (1 - share * share)
				pillar.Size = Vector3.new(26, wide + 0.1, wide + 0.1)
				pillar.Transparency = 0.45 + 0.55 * share
				PartPool.Move(pillar, CFrame.new(friend + UP * 13) * FLAT)
			end
			return share < 1
		end)
		for index = 1, few(4) do
			local bits: { BasePart } = {}
			local mote = neon(take(bits, "Ball", Vector3.one * 1.3, call.Color:Lerp(WHITE, 0.5), 0))
			local out = round(index, 4, random:NextNumber(0, 6)) * 4
			local wait = random:NextNumber(0, 0.25)
			add(bits, function(_, age)
				local share = math.clamp((age - wait) / 0.9, 0, 1)
				if mote then
					mote.Transparency = share * share
					PartPool.Move(mote, CFrame.new(friend + out * (1 - share * 0.5) + UP * (2 + 18 * share)))
				end
				return share < 1
			end)
		end
	end
end

-- Corvin: the word runs out as a cold ring, and a sign stands still over everybody it silenced.
local function still(call: Call)
	local seconds = call.Seconds or 4
	DeepBits.Ring(call.At, call.Color, 4, call.Radius, 0.55, 10, 36)
	for _, foe in call.Foes do
		local parts: { BasePart } = {}
		local stone = neon(take(parts, "Block", Vector3.new(3, 3, 0.8), call.Color:Lerp(WHITE, 0.4), 0))
		local cold = neon(take(parts, "Cylinder", Vector3.new(0.3, 14, 14), call.Color, 0.6))
		if cold then
			PartPool.Move(cold, CFrame.new(foe + UP * 0.3) * FLAT)
		end
		add(parts, function(_, age)
			local gone = math.clamp((age - seconds + 0.4) / 0.4, 0, 1)
			if stone then
				stone.Transparency = gone
				local high = 22 - 6 * (1 - math.min(1, age / 0.2)) + math.sin(age * 3) * 0.6
				PartPool.Move(
					stone,
					CFrame.new(foe + UP * high) * CFrame.Angles(0, age * 1.6, 0) * CFrame.Angles(0, 0, math.pi / 4)
				)
			end
			if cold then
				cold.Transparency = 0.6 + 0.4 * gone
			end
			return age < seconds
		end)
	end
end

-- Hesper: the hammer comes down, and fire stands up out of the ground all around.
local function blast(call: Call)
	DeepBits.Flash(call.At + UP * 4, call.Color, 13)
	DeepBits.Ring(call.At, call.Color, 5, call.Radius, 0.42, 15, 34)
	for circle = 1, 3 do
		local count = few(6 + circle * 3)
		for index = 1, count do
			local parts: { BasePart } = {}
			local tone = if random:NextNumber(0, 1) < 0.4 then Color3.fromRGB(255, 208, 92) else call.Color
			local flame = neon(take(parts, "Block", Vector3.new(2, 1, 2), tone, 0.05))
			local out = round(index, count, circle * 0.7 + random:NextNumber(-0.1, 0.1))
			local spot = call.At + out * call.Radius * (0.12 + circle * 0.26)
			local tall, wait = random:NextNumber(11, 20), circle * 0.07
			local tilt = CFrame.Angles(out.Z * 0.3, index, -out.X * 0.3) * CFrame.Angles(0, 0, 0.1)
			add(parts, function(_, age)
				local share = math.clamp((age - wait) / 0.5, 0, 1)
				local high = math.max(0.1, tall * math.sin(share ^ 0.6 * math.pi))
				if flame then
					local wide = 3.4 * (1 - share * 0.7)
					flame.Size = Vector3.new(wide, high, wide)
					flame.Transparency = 0.05 + 0.75 * share ^ 3
					PartPool.Move(flame, CFrame.new(spot) * tilt * CFrame.new(0, high / 2, 0))
				end
				return share < 1
			end)
		end
	end
	DeepBits.Burst(call.At + UP * 3, Color3.fromRGB(255, 170, 70), 12, 1.6, 62)
end

-- Linnea: crystals grow out of the ground in a spiral, ring once, and break.
local function song(call: Call)
	DeepBits.Ring(call.At, call.Color, 4, call.Radius, 0.7, 6, 30)
	local count = few(22)
	for index = 1, count do
		local parts: { BasePart } = {}
		local share = index / count
		local tone = Feel.Legend.Crystal:Lerp(call.Color, random:NextNumber(0, 0.45)) -- paler ones shine white
		local crystal = neon(take(parts, "Block", Vector3.one, tone, 0.1))
		local out = round(index * 2.4, math.pi * 2)
		local spot = call.At + out * (8 + call.Radius * 0.62 * share)
		local tall, wait = 7 + 9 * share, share * 0.4
		local lean = CFrame.lookAlong(Vector3.zero, out)
			* CFrame.Angles(math.rad(-20), 0, 0)
			* CFrame.Angles(0, math.pi / 4, 0)
		local broke = false
		add(parts, function(_, age)
			local grown = 1 - (1 - math.clamp((age - wait) / 0.14, 0, 1)) ^ 3
			if crystal then
				crystal.Size = Vector3.new(2.6 * grown + 0.1, tall * grown + 0.1, 2.6 * grown + 0.1)
				PartPool.Move(crystal, CFrame.new(spot) * lean * CFrame.new(0, tall * grown / 2 - 0.6, 0))
			end
			if age > 0.75 + wait * 0.4 and not broke then
				broke = true
				DeepBits.Burst(spot + UP * tall * 0.6, tone, 2, 1.6, 34)
			end
			return not broke
		end)
	end
end

local KINDS: { [string]: (Call) -> () } = { Wall = wall, Mend = mend, Sleep = still, Blast = blast, Song = song }

-- `hero`: a key of PartyConfig.Heroes.
function DeepRunes.Call(hero: string, call: Call)
	local config = PartyConfig.Heroes[hero]
	local draw = if config then KINDS[config.Skill.Kind] else nil
	if draw then
		sign(call, 11, 1.4)
		draw(call)
	end
end

return table.freeze(DeepRunes)
