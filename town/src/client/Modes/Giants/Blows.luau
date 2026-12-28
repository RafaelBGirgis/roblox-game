--!strict
-- The ground that shows where a blow will come down, and what is seen when it does. Few parts, used again (Battle/PartPool).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GiantsConfig = require(Shared.Config.Modes.Giants)
local Land = require(Shared.World.Land)

local Client = script.Parent.Parent.Parent
local PartPool = require(Client:WaitForChild("Battle"):WaitForChild("PartPool"))
local Puffs = require(Client:WaitForChild("Juice"):WaitForChild("Puffs"))
local Settings = require(Client:WaitForChild("Ui"):WaitForChild("Settings"))

type Ring = { Disc: BasePart?, Fill: BasePart?, Frame: CFrame, Radius: number, From: number, At: number, Look: string }
type Bit = {
	Part: BasePart,
	Began: number,
	Life: number,
	Clear: number,
	Place: (seconds: number, share: number) -> CFrame,
}

local COLORS: { [string]: Color3 } = GiantsConfig.Colors :: any
local MOST_PARTS: { [string]: number } = GiantsConfig.Show.Parts :: any
local SHOW = GiantsConfig.Show
local V = Vector3.new
local FALL_SECONDS = 1.1 -- what comes out of the sky is seen this long
local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- a Cylinder lies along X

export type Blows = {
	Show: (spots: { { any } }) -> (),
	Step: (now: number) -> (),
	OnLand: ((at: Vector3, radius: number, look: string) -> ())?,
	Destroy: () -> (),
}

local Blows = {}

local function height(x: number, z: number): number
	return (Land.TravelAt(x, z))
end

-- A disc of this radius on the slope there
local function lie(x: number, z: number, radius: number): CFrame
	local out = radius * 0.7
	local east, west = height(x + out, z), height(x - out, z)
	local south, north = height(x, z + out), height(x, z - out)
	local y = (east + west + south + north) / 4
	local up = V(west - east, 2 * out, north - south).Unit
	local right = (Vector3.xAxis - up * up.X).Unit
	return CFrame.fromMatrix(V(x, math.max(y, height(x, z)), z), right, up)
end

function Blows.new(): Blows
	local rings: { [string]: Ring } = {}
	local bits: { Bit } = {}
	local mine = 0
	local dice = Random.new()

	local function take(shape: PartPool.Shape, size: Vector3, color: Color3, clear: number): BasePart?
		if mine >= MOST_PARTS[Settings.Level()] then
			return nil
		end
		local part = PartPool.Take(shape, size, color, clear, math.huge)
		if part then
			mine += 1
		end
		return part
	end

	local function disc(size: Vector3, color: Color3, clear: number): BasePart?
		local part = take("Cylinder", size, color, clear)
		if part then
			part.Material = Enum.Material.Neon -- seen at night as well
		end
		return part
	end

	local function give(part: BasePart?)
		if part then
			mine -= 1
			PartPool.Give(part)
		end
	end

	local function add(
		now: number,
		life: number,
		shape: PartPool.Shape,
		size: Vector3,
		color: Color3,
		clear: number,
		material: Enum.Material,
		place: (seconds: number, share: number) -> CFrame
	)
		local part = take(shape, size, color, clear)
		if part then
			part.Material = material
			table.insert(bits, { Part = part, Began = now, Life = life, Clear = clear, Place = place })
		end
	end

	-- Stones, embers or drops that fly off
	local function scatter(
		now: number,
		at: Vector3,
		radius: number,
		many: number,
		color: Color3,
		material: Enum.Material
	)
		for _ = 1, many do
			local angle, size = dice:NextNumber() * math.pi * 2, radius * dice:NextNumber(0.08, 0.2)
			local speed, lift = radius * dice:NextNumber(0.5, 1.1), radius * dice:NextNumber(1.2, 2.2)
			local way, spin = V(math.cos(angle), 0, math.sin(angle)), dice:NextNumber(-5, 5)
			add(now, 1.3, "Block", V(size, size * 0.8, size), color, 0, material, function(seconds)
				local up = lift * seconds - radius * 1.7 * seconds * seconds
				return CFrame.new(at + way * speed * seconds + V(0, up, 0)) * CFrame.Angles(spin * seconds, spin, 0)
			end)
		end
	end

	local function land(ring: Ring, now: number)
		local at, radius, look = ring.Frame.Position, ring.Radius, ring.Look
		local color = COLORS[look] or COLORS.Rock
		local rocky = look == "Blow" or look == "Rock"
		Puffs.Burst(
			CFrame.new(at + V(0, 1, 0)),
			radius,
			14 * Settings.Particles(),
			if look == "Fire" then 20 * Settings.Particles() else 0,
			if rocky then COLORS.Rock else color,
			COLORS.Fire
		)
		if rocky then
			scatter(now, at, radius, 5, COLORS.Rock, Enum.Material.Slate)
		elseif look == "Fire" then
			scatter(now, at, radius, 5, color, Enum.Material.Neon)
			add(now, 1.4, "Ellipsoid", V(1.7, 0.25, 1.7) * radius, color, 0.3, Enum.Material.Neon, function(_, share)
				return CFrame.new(at - V(0, radius * 0.1 * share, 0))
			end)
		elseif look == "Water" then
			local high = radius * 1.3
			add(
				now,
				1.2,
				"Ellipsoid",
				V(radius * 1.8, high, radius * 1.8),
				color,
				0.35,
				Enum.Material.Glass,
				function(_, share)
					return CFrame.new(at + V(0, high * (math.sin(share * math.pi) - 0.75), 0))
				end
			)
			scatter(now, at, radius, 3, Color3.fromRGB(226, 242, 248), Enum.Material.SmoothPlastic)
		elseif look == "Snow" then
			add(now, 2.4, "Ellipsoid", V(1.9, 0.9, 1.9) * radius, color, 0, Enum.Material.Snow, function(_, share)
				return CFrame.new(at - V(0, radius * 0.45 * share * share, 0))
			end)
			scatter(now, at, radius, 4, color, Enum.Material.Snow)
		elseif look == "Wind" then
			for index = 1, 3 do
				local angle, high = index * 2.1, radius * (0.2 + index * 0.18)
				add(
					now,
					0.9,
					"Ellipsoid",
					V(1.5, 0.12, 0.5) * radius,
					color,
					0.45,
					Enum.Material.SmoothPlastic,
					function(seconds)
						return CFrame.new(at + V(0, high, 0))
							* CFrame.Angles(0, angle + seconds * 5, 0)
							* CFrame.new(0, 0, radius * 0.6)
					end
				)
			end
		elseif look == "Root" then
			for index = 1, 5 do
				local angle, long = index * math.pi * 0.4, radius * dice:NextNumber(1.1, 1.7)
				local foot = at + V(math.cos(angle), 0, math.sin(angle)) * radius * 0.5
				local lean = CFrame.Angles(0, -angle, 0) * CFrame.Angles(0, 0, dice:NextNumber(0.2, 0.6))
				add(
					now,
					2,
					"Cylinder",
					V(long, radius * 0.22, radius * 0.22),
					color,
					0,
					Enum.Material.Wood,
					function(seconds, share)
						local out = math.min(1, seconds / 0.18) * (if share > 0.6 then (1 - share) / 0.4 else 1)
						return CFrame.new(foot) * lean * CFrame.new(0, long * (out - 0.6), 0) * FLAT
					end
				)
			end
		end
	end

	-- What comes from above is on its way before it lands
	local function drop(ring: Ring, now: number)
		local look, radius, at = ring.Look, ring.Radius, ring.Frame.Position
		if look ~= "Rock" and look ~= "Fire" and look ~= "Snow" then
			return
		end
		local left = ring.At - now
		local material = if look == "Rock"
			then Enum.Material.Slate
			elseif look == "Fire" then Enum.Material.Neon
			else Enum.Material.Snow
		local size = radius * 0.7
		add(now, left, "Ellipsoid", V(size, size * 0.9, size), COLORS[look], 0, material, function(seconds)
			local share = (left - seconds) / FALL_SECONDS
			return CFrame.new(at + V(radius * 2 * share, radius * 9 * share, 0))
				* CFrame.Angles(seconds * 3, seconds, 0)
		end)
	end

	local dropped: { [string]: boolean } = {}
	local self: Blows
	self = {
		OnLand = nil,
		Show = function(spots: { { any } })
			local there: { [string]: boolean } = {}
			for _, spot in spots do
				local key = `{spot[1]} {spot[2]} {spot[5]}`
				there[key] = true
				if rings[key] then
					continue
				end
				local radius, look = spot[3], spot[6]
				local color = COLORS.Blow -- one colour for every danger: snow on snow would not be seen
				rings[key] = {
					Disc = disc(V(SHOW.Ring.Thick, radius * 2, radius * 2), color, SHOW.Ring.Edge),
					Fill = disc(V(SHOW.Ring.Thick + 0.6, 1, 1), color, SHOW.Ring.Fill),
					Frame = lie(spot[1], spot[2], radius),
					Radius = radius,
					From = spot[4],
					At = spot[5],
					Look = look,
				}
			end
			-- Taken back: he fell to his knees before it came. One that has landed takes itself away
			for key, ring in rings do
				if not there[key] and not dropped[`{key} due`] then
					ring.At = math.huge
				end
			end
		end,
		Step = function(now: number)
			for key, ring in rings do
				if ring.At == math.huge or now >= ring.At then
					rings[key] = nil
					dropped[key], dropped[`{key} due`] = nil, nil
					give(ring.Disc)
					give(ring.Fill)
					if ring.At ~= math.huge then
						land(ring, now)
						local onLand = self.OnLand
						if onLand then
							onLand(ring.Frame.Position, ring.Radius, ring.Look)
						end
					end
					continue
				end
				-- The server says it has landed a moment before we get there
				if ring.At - now < 0.6 then
					dropped[`{key} due`] = true
				end
				if ring.At - now <= FALL_SECONDS and not dropped[key] then
					dropped[key] = true
					drop(ring, now)
				end
				local frame = ring.Frame * FLAT
				if ring.Disc then
					PartPool.Move(ring.Disc, frame)
				end
				if ring.Fill then
					local share = math.clamp((now - ring.From) / math.max(0.1, ring.At - ring.From), 0.05, 1)
					local wide = ring.Radius * 2 * share
					ring.Fill.Size = V(SHOW.Ring.Thick + 0.6, wide, wide)
					PartPool.Move(ring.Fill, frame)
				end
			end
			for index = #bits, 1, -1 do
				local bit = bits[index]
				local seconds = now - bit.Began
				local share = seconds / math.max(0.01, bit.Life)
				if share >= 1 then
					table.remove(bits, index)
					give(bit.Part)
				else
					PartPool.Move(bit.Part, bit.Place(math.max(0, seconds), math.max(0, share)))
					if share > 0.7 and bit.Life > 0.8 then
						bit.Part.Transparency = bit.Clear + (1 - bit.Clear) * (share - 0.7) / 0.3
					end
				end
			end
			PartPool.Flush()
		end,
		Destroy = function()
			for _, ring in rings do
				give(ring.Disc)
				give(ring.Fill)
			end
			for _, bit in bits do
				give(bit.Part)
			end
			table.clear(rings)
			table.clear(bits)
			table.clear(dropped)
			PartPool.Flush()
		end,
	} :: Blows
	return self
end

return Blows
