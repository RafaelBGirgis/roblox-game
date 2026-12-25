--!strict
-- What the tiny people of the Red Steps and of Frostcrown build alike: ramps a golem can walk up, and stone heaps with
-- a lamp that show the way. Also keeps a list of the ground that is taken.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)

export type Spots = {
	Take: (x: number, z: number, radius: number) -> (),
	TakeLine: (from: Vector3, to: Vector3, radius: number) -> (),
	Free: (x: number, z: number, radius: number) -> boolean,
}

export type RampLook = {
	Deck: Color3,
	DeckMaterial: Enum.Material?,
	Tread: Color3?,
	Stone: Color3,
	Edge: Color3?,
	Width: number,
}

export type CairnLook = {
	Stone: Color3,
	Top: Color3?, -- snow on the heap
	Post: Color3?,
	Lamp: Color3,
	Flag: Color3?,
	Shines: boolean?, -- a real light as well
}

local SET = "WorldRedSteps"
local SOLID: Kit.Props = { Name = "Solid", Collide = true, Transparency = 1 }

local RedCraft = {}

-- What the models look like is no obstacle; this is. A plain part nobody sees.
function RedCraft.Solid(folder: Instance, frame: CFrame, size: Vector3, name: string?): Part
	local part = Kit.Box(folder, frame, size, Color3.new(1, 1, 1), SOLID)
	part.Name = name or "Solid"
	return part
end

function RedCraft.Spots(): Spots
	local taken: { { X: number, Z: number, Radius: number } } = {}
	local function take(x: number, z: number, radius: number)
		table.insert(taken, { X = x, Z = z, Radius = radius })
	end
	return {
		Take = take,
		TakeLine = function(from: Vector3, to: Vector3, radius: number)
			local count = math.ceil((to - from).Magnitude / radius)
			for index = 0, count do
				local at = from:Lerp(to, index / count)
				take(at.X, at.Z, radius)
			end
		end,
		Free = function(x: number, z: number, radius: number): boolean
			for _, spot in taken do
				if (spot.X - x) ^ 2 + (spot.Z - z) ^ 2 < (spot.Radius + radius) ^ 2 then
					return false
				end
			end
			return Field.IsFree(x, z, radius)
		end,
	}
end

function RedCraft.Light(part: BasePart, color: Color3, range: number, brightness: number)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Parent = part
end

-- The same on what glows on a placed model
function RedCraft.Shine(part: BasePart, color: Color3, range: number, brightness: number)
	local glow = part:FindFirstChild("Glow")
	RedCraft.Light(if glow and glow:IsA("BasePart") then glow else part, color, range, brightness)
end

-- A road of slabs from one height to another, on piers where the ground falls away under it.
function RedCraft.Ramp(folder: Instance, from: Vector3, to: Vector3, look: RampLook, dice: Kit.Dice)
	local long = (to - from).Magnitude
	local way = CFrame.lookAt(from, to)
	local wide = look.Width
	RedCraft.Solid(folder, way * CFrame.new(0, -2.4, -long / 2), Vector3.new(wide, 6, long + 10), "Ramp")
	RedCraft.Solid(folder, way * CFrame.new(0, -6.4, -long / 2), Vector3.new(wide - 5, 5, long + 4), "RampStone")
	local pieces = math.max(1, math.floor((long + 10) / 60 + 0.5))
	local each = (long + 10) / pieces
	for index = 0, pieces - 1 do
		Models.Place(
			folder,
			SET,
			"Ramp",
			way * CFrame.new(0, 0, 5 - index * each),
			Vector3.new(wide / 36, 1, each / 60),
			{ Tint = look.Deck, Shadow = true }
		)
	end
	local piers = math.max(1, math.floor(long / 24))
	local flat = CFrame.lookAt(Vector3.new(from.X, 0, from.Z), Vector3.new(to.X, 0, to.Z)).Rotation
	for index = 1, piers do
		local at = from:Lerp(to, (index - 0.5) / piers)
		local foot = Field.At(at.X, at.Z).Y - 7
		local high = at.Y - 6 - foot
		if high > 9 then
			local frame = CFrame.new(at.X, foot, at.Z) * flat
			RedCraft.Solid(folder, frame + Vector3.new(0, high / 2, 0), Vector3.new(wide - 9, high, 9), "Pier")
			Models.Place(folder, SET, "Pier", frame, Vector3.new((wide - 9) / 27, high / 30, dice.Range(1, 1.2)), {
				Tint = Kit.Shade(look.Stone, 0.35),
				Shadow = true,
			})
		end
	end
end

-- About 20 studs tall, so that the next one is seen from the last.
function RedCraft.Cairn(folder: Instance, x: number, z: number, look: CairnLook, dice: Kit.Dice)
	local frame = CFrame.new(Field.At(x, z)) * CFrame.Angles(0, dice.Range(0, 6), 0)
	local size = dice.Range(0.95, 1.12)
	local heap = Models.Place(folder, SET, "Cairn", frame, size, { Tint = Kit.Shade(look.Stone, 0.4), Shadow = true })
	if look.Top then
		Models.Place(folder, SET, "Patch", frame * CFrame.new(0, 3.4, 0), 0.24 * size, { Tint = look.Top })
	end
	if look.Shines then
		RedCraft.Shine(heap, look.Lamp, 44, 1.4)
	end
end

return table.freeze(RedCraft)
