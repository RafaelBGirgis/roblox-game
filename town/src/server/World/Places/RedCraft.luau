--!strict
-- What the tiny people of the Red Steps and of Frostcrown build alike: ramps a golem can walk up, and stone heaps with
-- a lamp that show the way. Also keeps a list of the ground that is taken.
local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)

export type Spots = {
	Take: (x: number, z: number, radius: number) -> (),
	TakeLine: (from: Vector3, to: Vector3, radius: number) -> (),
	Free: (x: number, z: number, radius: number) -> boolean,
}

export type RampLook = {
	Deck: Color3,
	DeckMaterial: Enum.Material,
	Tread: Color3,
	Stone: Color3,
	Edge: Color3,
	Width: number,
}

export type CairnLook = {
	Stone: Color3,
	Top: Color3?, -- snow on the heap
	Post: Color3,
	Lamp: Color3,
	Flag: Color3,
	Shines: boolean?, -- a real light as well
}

local RedCraft = {}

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

-- A road of slabs from one height to another, on piers where the ground falls away under it.
function RedCraft.Ramp(folder: Instance, from: Vector3, to: Vector3, look: RampLook, dice: Kit.Dice)
	local long = (to - from).Magnitude
	local way = CFrame.lookAt(from, to)
	local wide = look.Width
	Kit.Box(
		folder,
		way * CFrame.new(0, -2.4, -long / 2),
		Vector3.new(wide, 6, long + 10),
		look.Deck,
		{ Name = "Ramp", Material = look.DeckMaterial, Collide = true, Shadow = true }
	)
	Kit.Box(
		folder,
		way * CFrame.new(0, -6.4, -long / 2),
		Vector3.new(wide - 5, 5, long + 4),
		look.Stone,
		{ Name = "RampStone", Material = Enum.Material.Slate, Collide = true, Shadow = true }
	)
	local treads = math.floor(long / 14)
	for index = 1, treads do
		Kit.Box(
			folder,
			way
				* CFrame.new(dice.Range(-1, 1), 0.7, -long * (index - 0.5) / treads)
				* CFrame.Angles(0, dice.Range(-0.05, 0.05), 0),
			Vector3.new(wide - dice.Range(7, 11), 0.7, 2.2),
			look.Tread
		)
	end
	for _, side in { -1, 1 } do
		local at = dice.Range(2, 10)
		while at < long do
			local size = dice.Range(2.6, 5)
			Kit.Box(
				folder,
				way
					* CFrame.new(side * (wide / 2 - 0.6), size * 0.25, -at)
					* CFrame.Angles(dice.Range(-0.2, 0.2), dice.Range(0, 3), dice.Range(-0.2, 0.2)),
				Vector3.new(size, size, size * 1.2),
				look.Edge,
				{ Material = Enum.Material.Slate }
			)
			at += dice.Range(13, 24)
		end
	end
	local piers = math.max(1, math.floor(long / 24))
	local flat = CFrame.lookAt(Vector3.new(from.X, 0, from.Z), Vector3.new(to.X, 0, to.Z)).Rotation
	for index = 1, piers do
		local at = from:Lerp(to, (index - 0.5) / piers)
		local foot = Field.At(at.X, at.Z).Y - 7
		local high = at.Y - 6 - foot
		if high > 9 then
			Kit.Box(
				folder,
				CFrame.new(at.X, foot + high / 2, at.Z) * flat,
				Vector3.new(wide - 9, high, 9),
				Kit.Shade(look.Stone, dice.Range(-0.1, 0.06)),
				{ Name = "Pier", Material = Enum.Material.Slate, Collide = true, Shadow = true }
			)
		end
		if high > 24 then
			Kit.Box(
				folder,
				CFrame.new(at.X, foot + high * 0.25, at.Z) * flat,
				Vector3.new(wide - 4, high * 0.5, 13),
				Kit.Shade(look.Stone, -0.1),
				{ Name = "Pier", Material = Enum.Material.Slate, Collide = true, Shadow = true }
			)
		end
	end
end

-- About 20 studs tall, so that the next one is seen from the last.
function RedCraft.Cairn(folder: Instance, x: number, z: number, look: CairnLook, dice: Kit.Dice)
	local foot = Field.At(x, z)
	local y = -1.5
	for index = 0, 2 do
		local size = 8 - index * 2 + dice.Range(-0.6, 0.6)
		local high = size * 0.62
		Kit.Box(
			folder,
			CFrame.new(foot + Vector3.new(dice.Range(-0.5, 0.5), y + high / 2, dice.Range(-0.5, 0.5)))
				* CFrame.Angles(dice.Range(-0.09, 0.09), dice.Range(0, 3), dice.Range(-0.09, 0.09)),
			Vector3.new(size, high, size * 0.86),
			Kit.Shade(look.Stone, dice.Range(-0.12, 0.08)),
			{ Material = Enum.Material.Slate }
		)
		y += high - 0.2
	end
	if look.Top then
		Kit.Box(
			folder,
			CFrame.new(foot + Vector3.new(0, y + 0.3, 0)) * CFrame.Angles(0, dice.Range(0, 3), 0.05),
			Vector3.new(4.6, 1.1, 4.2),
			look.Top,
			{ Material = Enum.Material.Snow }
		)
	end
	Kit.Beam(folder, foot + Vector3.new(0, y, 0), foot + Vector3.new(0, y + 9, 0), 0.8, look.Post)
	local lamp = Kit.Box(
		folder,
		CFrame.new(foot + Vector3.new(0, y + 4.4, 0)) * CFrame.Angles(0, dice.Range(0, 1.5), 0),
		Vector3.new(2.6, 3.2, 2.6),
		look.Lamp,
		{ Name = "Lamp", Material = Enum.Material.Neon }
	)
	if look.Shines then
		RedCraft.Light(lamp, look.Lamp, 44, 1.4)
	end
	Kit.Box(
		folder,
		CFrame.new(foot + Vector3.new(0, y + 7.6, 0))
			* CFrame.Angles(0, dice.Range(-0.4, 0.4), 0)
			* CFrame.new(2.7, 0, 0),
		Vector3.new(4.8, 2.6, 0.3),
		look.Flag
	)
end

return table.freeze(RedCraft)
