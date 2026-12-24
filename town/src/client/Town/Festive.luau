--!strict
-- What a festival puts up in a district: poles with strings of flags or lanterns, something to gather around, and
-- confetti. One model per district, welded to the body like the land, taken down in one piece.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared.Body)
local DistrictConfig = require(Shared.Config.DistrictConfig)
local StyleConfig = require(Shared.Config.StyleConfig)
local Types = require(Shared.Types)

local CaveRock = require(script.Parent.CaveRock)
local Kit = require(script.Parent.Kit)

local at = Kit.At
local LAND = StyleConfig.Land
local WHITE = Color3.new(1, 1, 1)

local Festive = {}

-- By level of detail: strings per shoulder, per head and on the back, and what hangs on each
local COUNTS: { [number]: { Shoulder: number, Head: number, Back: number, Hang: number, Long: number, Float: number } } =
	{
		[2] = { Shoulder = 1, Head = 2, Back = 1, Hang = 3, Long = 5, Float = 2 },
		[3] = { Shoulder = 2, Head = 3, Back = 2, Hang = 4, Long = 6, Float = 3 },
		[4] = { Shoulder = 3, Head = 5, Back = 3, Hang = 6, Long = 9, Float = 5 },
	}

local function hang(
	b: Kit.Sketch,
	look: StyleConfig.Festival,
	place: CFrame, -- on the string; Z runs along it
	color: Color3,
	size: number
)
	local kind = look.Hang
	if kind == "Flag" then
		b:Block(0.01, 0.075 * size, 0.075 * size, place * at(0, -0.035, 0, 45), color)
	elseif kind == "Pennant" then
		b:Wedge(0.01, 0.13 * size, 0.075 * size, place * at(0, -0.055, 0, 180), color)
	elseif kind == "Lantern" then
		b:Drum(0.075 * size, 0.085 * size, place * at(0, -0.06, 0), color, { Tag = "Lit" })
	elseif kind == "Drop" then
		b:Blob(0.055 * size, 0.095 * size, 0.055 * size, place * at(0, -0.055, 0), color)
	else
		b:Ball(0.075 * size, place * at(0, -0.045, 0), color)
	end
end

-- A string that sags between two points, with `count` things on it
local function garland(
	b: Kit.Sketch,
	look: StyleConfig.Festival,
	from: Vector3,
	to: Vector3,
	count: number,
	level: number
)
	local sag = Vector3.new(0, -0.07, 0)
	local middle = (from + to) / 2 + sag
	local size = if level >= 4 then 1 elseif level == 3 then 1.2 else 1.5
	if level >= 3 then
		for _, ends in { { from, middle }, { middle, to } } do
			local span = ends[2] - ends[1]
			local face = CFrame.lookAt(Vector3.zero, span).Rotation
			b:Block(0.012, 0.012, span.Magnitude, face + (ends[1] + span / 2), WHITE)
		end
	end
	local along = to - from
	local face = CFrame.Angles(0, math.atan2(-along.X, -along.Z), 0)
	for i = 1, count do
		local t = i / (count + 1)
		local place = from + along * t + sag * (1 - math.abs(2 * t - 1))
		hang(b, look, face + place, look.Colors[(i - 1) % #look.Colors + 1], size)
	end
end

local function pole(b: Kit.Sketch, foot: Vector3, height: number, color: Color3, level: number)
	b:Drum(0.024, height, CFrame.new(foot + Vector3.new(0, height / 2, 0)), LAND.WoodLight)
	if level >= 3 then
		b:Ball(0.05, CFrame.new(foot + Vector3.new(0, height + 0.01, 0)), color)
	end
end

-- Lanterns let go into the sky; they bob in TownRenderer
local function floating(b: Kit.Sketch, look: StyleConfig.Festival, middle: Vector3, count: number, seed: number)
	b.Pivots.Float = CFrame.new(middle)
	for i = 1, count do
		local angle = i * 2.4 + seed
		local reach = 0.18 + Kit.Hash(i + seed) * 0.3
		local place = middle + Vector3.new(math.cos(angle) * reach, (i - 1) * 0.11, math.sin(angle) * reach)
		b:Drum(
			0.095,
			0.12,
			CFrame.new(place) * at(0, 0, 0, 6, 0, i * 5 - 12),
			look.Colors[i % #look.Colors + 1],
			{ Tag = "Lit", Joint = "Float" }
		)
	end
end

-- The thing in the middle of it all, about 0.2 wide. `spot` looks the way people see it from.
local centrepieces: { [string]: (b: Kit.Sketch, spot: CFrame, look: StyleConfig.Festival, level: number) -> () } = {}

function centrepieces.QuietFeast(b, spot, look, level)
	b:Block(0.24, 0.02, 0.12, spot * at(0, 0.075, 0), WHITE)
	b:Blob(0.075, 0.05, 0.06, spot * at(-0.06, 0.1, 0), Color3.fromRGB(222, 146, 72))
	b:Drum(0.012, 0.3, spot * at(0, 0.15, 0.03), LAND.Wood)
	b:Drum(0.26, 0.03, spot * at(0, 0.31, 0.03, 6), look.Colors[3])
	if level >= 3 then
		b:Drum(0.15, 0.03, spot * at(0, 0.335, 0.032, 6), look.Colors[1])
		b:Block(0.2, 0.07, 0.08, spot * at(0, 0.03, 0), LAND.Wood)
		b:Ball(0.055, spot * at(0.05, 0.11, -0.02), Color3.fromRGB(232, 72, 72))
	end
end

function centrepieces.RainDance(b, spot, look, level)
	-- An umbrella the wrong way up: they are collecting
	b:Drum(0.016, 0.3, spot * at(0, 0.15, 0, 0, 0, 6), LAND.Wood)
	b:Blob(0.28, 0.14, 0.28, spot * at(-0.02, 0.29, 0, 0, 0, 6), look.Colors[1])
	b:Drum(0.25, 0.02, spot * at(-0.025, 0.345, 0, 0, 0, 6), LAND.Water)
	if level >= 3 then
		b:Drum(0.1, 0.07, spot * at(0.08, 0.035, -0.05), look.Colors[3])
		b:Drum(0.08, 0.01, spot * at(0.08, 0.072, -0.05), LAND.Water)
	end
end

function centrepieces.SnowDay(b, spot, look, level)
	b:Ball(0.15, spot * at(0, 0.065, 0), StyleConfig.Snow)
	b:Ball(0.105, spot * at(0, 0.17, 0), StyleConfig.Snow)
	b:Drum(0.07, 0.07, spot * at(0, 0.24, 0, 0, 0, 8), StyleConfig.Dark)
	if level >= 3 then
		b:Drum(0.12, 0.025, spot * at(0, 0.122, 0), look.Colors[3])
		b:Block(0.018, 0.018, 0.06, spot * at(0, 0.17, -0.07), Color3.fromRGB(255, 142, 50))
		b:Drum(0.105, 0.012, spot * at(0, 0.21, 0, 0, 0, 8), StyleConfig.Dark)
	end
	if level >= 4 then
		b:Ball(0.05, spot * at(0.1, 0.025, -0.03), StyleConfig.Snow)
		b:Ball(0.05, spot * at(0.11, 0.025, 0.03), StyleConfig.Snow)
		b:Ball(0.05, spot * at(0.105, 0.06, 0), StyleConfig.Snow)
	end
end

function centrepieces.Regatta(b, spot, look, level)
	-- A bathtub with a sail, on a puddle
	b:Drum(0.27, 0.014, spot * at(0, 0.007, 0), LAND.Water)
	b:Blob(0.13, 0.13, 0.21, spot * at(0, 0.055, 0), WHITE)
	b:Block(0.014, 0.3, 0.014, spot * at(0, 0.21, 0.01), LAND.Wood)
	b:Wedge(0.012, 0.21, 0.13, spot * at(0, 0.235, 0.08, 0, 180, 0), look.Colors[3])
	if level >= 3 then
		b:Blob(0.095, 0.03, 0.165, spot * at(0, 0.113, 0), LAND.Foam)
		b:Ball(0.045, spot * at(0.0, 0.135, -0.05), look.Colors[1])
	end
end

function centrepieces.TwoTowns(b, spot, look, level)
	-- A market stall
	b:Block(0.23, 0.08, 0.09, spot * at(0, 0.04, 0), LAND.WoodLight)
	b:Block(0.27, 0.018, 0.17, spot * at(0, 0.265, -0.01, -14), look.Colors[1])
	for _, side in { -1, 1 } do
		b:Block(0.016, 0.26, 0.016, spot * at(side * 0.11, 0.13, 0.04), LAND.Wood)
	end
	if level >= 3 then
		b:Block(0.07, 0.022, 0.172, spot * at(0, 0.266, -0.01, -14), WHITE)
		b:Ball(0.05, spot * at(-0.06, 0.1, 0), look.Colors[2])
		b:Ball(0.05, spot * at(0.0, 0.1, 0), Color3.fromRGB(120, 200, 110))
		b:Ball(0.05, spot * at(0.06, 0.1, 0), look.Colors[3])
	end
end

local BACK = DistrictConfig.Back
local BACK_RIM = 0.245 -- from the middle of a shelf's plots, just inside its edge

-- Everything but the confetti
function Festive.Sketch(
	districtId: Types.DistrictId,
	festivalId: string,
	level: number,
	dug: string? -- of a district with a cave
): Kit.Sketch
	local look = StyleConfig.Festivals[festivalId] or StyleConfig.Festivals.QuietFeast
	local counts = COUNTS[math.clamp(level, 2, 4)]
	local color = look.Colors[1]
	local centrepiece = centrepieces[festivalId]
	local b = Kit.Sketch()
	b.Detail = level

	if districtId == "Head" then
		-- Strings from the old tree's crown to the rim, through the gaps between the plots
		local gaps = { 180, 40, -40, 113, -113 }
		for i = 1, counts.Head do
			local foot = (at(0, 0, 0, 0, gaps[i], 0) * at(0, 0, -0.74)).Position
			pole(b, foot, 0.46, color, level)
			garland(
				b,
				look,
				Vector3.new(foot.X * 0.1, 0.98, foot.Z * 0.1),
				foot + Vector3.new(0, 0.46, 0),
				counts.Hang,
				level
			)
		end
	elseif districtId == "Back" then
		for i, plot in { 1, 4, 7 } do
			if i > counts.Back then
				break
			end
			local place = BACK.Plots[plot]
			local left = Vector3.new(-0.95, place.Y, place.Z + BACK_RIM)
			local right = Vector3.new(0.95, place.Y, place.Z + BACK_RIM)
			pole(b, left, 0.5, color, level)
			pole(b, right, 0.5, color, level)
			local lift = Vector3.new(0, 0.5, 0)
			garland(b, look, left + lift, right + lift, counts.Long, level)
		end
		if centrepiece then
			local last = BACK.Plots[8]
			centrepiece(b, at(0.8, last.Y, last.Z + 0.03, 0, 180, 0), look, level)
		end
	elseif DistrictConfig[districtId].Cave then
		-- In the widest cave: strings under its ceiling, and what everyone gathers around in front
		local ground, wide, high = CaveRock.Hall(districtId, dug)
		local reach = Vector3.new(wide / 2 - 0.03, 0, 0)
		for i = 1, math.min(counts.Back, 2) do
			local top = ground
				+ Vector3.new(0, math.min(high, 0.72) - 0.05, CaveRock.Face(ground.Y) + 0.06 + (i - 1) * 0.2)
			garland(
				b,
				look,
				top - reach,
				top + reach,
				math.max(2, math.min(counts.Long, math.floor(wide / 0.13))),
				level
			)
		end
		if centrepiece and wide > 0.4 and high > 0.4 then
			centrepiece(b, at(ground.X, ground.Y, CaveRock.Face(ground.Y) + 0.12), look, level)
		end
	else
		local side = if districtId == "LeftShoulder" then -1 else 1
		local corners = {
			Vector3.new(side * 0.68, 0, -0.66),
			Vector3.new(side * 0.68, 0, 0.71),
			Vector3.new(side * -0.5, 0, 0.77),
			Vector3.new(side * -0.5, 0, -0.74),
		}
		local lift = Vector3.new(0, 0.7, 0)
		-- Outer side first, then the back, which the player looks at most, then the front
		local spans = { { 1, 2 }, { 2, 3 }, { 4, 1 } }
		local standing: { [number]: boolean } = {}
		for i = 1, counts.Shoulder do
			for _, corner in spans[i] do
				if not standing[corner] then
					standing[corner] = true
					pole(b, corners[corner], 0.7, color, level)
				end
			end
			garland(b, look, corners[spans[i][1]] + lift, corners[spans[i][2]] + lift, counts.Hang, level)
		end
		if centrepiece then
			centrepiece(b, at(side * -0.565, 0, -0.55, 0, side * -60, 0), look, level)
		end
	end
	if not DistrictConfig[districtId].Cave and (festivalId == "LanternNight" or festivalId == "TwoTowns") then
		local middle = if districtId == "Back" then Vector3.new(0, 0.35, 0.85) else Vector3.new(0, 1.05, 0)
		floating(b, look, middle, counts.Float, #districtId)
	end
	return b
end

-- `confetti` is particles per second, 0 for none. Without a body part everything stands anchored around `origin`.
function Festive.Build(
	districtId: Types.DistrictId,
	festivalId: string,
	scale: number,
	level: number,
	confetti: number,
	bodyPart: BasePart?,
	origin: CFrame?,
	dug: string?
): Kit.Handle
	local look = StyleConfig.Festivals[festivalId] or StyleConfig.Festivals.QuietFeast
	local b = Festive.Sketch(districtId, festivalId, level, dug)
	if confetti > 0 and not DistrictConfig[districtId].Cave then
		-- An invisible sheet over the district (or on its ground) that the confetti comes from
		local size = DistrictConfig[districtId].Size
		local height = if look.Rises then 0.1 elseif districtId == "Back" then 1.2 else 1.3
		b:Block(size.X, 0.02, size.Y, at(0, height, 0), WHITE, { Transparency = 1, Tag = "Confetti" })
	end
	local handle = Kit.Build(b, "Festival", scale, origin or Body.DeckOffset(districtId, 1), bodyPart)
	for _, item in handle.Items do
		if item.Spec.Tag ~= "Confetti" then
			continue
		end
		for _, color in look.Confetti do
			local emitter = Instance.new("ParticleEmitter")
			emitter.Color = ColorSequence.new(color)
			emitter.Size = NumberSequence.new(0.055 * scale)
			emitter.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.8, 0),
				NumberSequenceKeypoint.new(1, 1),
			})
			emitter.Rate = confetti / #look.Confetti
			emitter.Lifetime = NumberRange.new(3, 4)
			emitter.Speed = NumberRange.new(0.25 * scale, 0.4 * scale)
			emitter.SpreadAngle = Vector2.new(25, 25)
			emitter.Rotation = NumberRange.new(0, 360)
			emitter.RotSpeed = NumberRange.new(-120, 120)
			emitter.LightEmission = if look.Rises then 0.7 else 0
			emitter.LightInfluence = if look.Rises then 0 else 0.6
			emitter.EmissionDirection = if look.Rises then Enum.NormalId.Top else Enum.NormalId.Bottom
			emitter.LockedToPart = true -- the party moves with the giant
			emitter.Parent = item.Part
		end
	end
	return handle
end

return table.freeze(Festive)
