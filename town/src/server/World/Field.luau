--!strict
-- Where things can stand in the overworld. Every region module places what it builds with this.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Config = ReplicatedStorage.Shared.Config
local Land = require(ReplicatedStorage.Shared.World.Land)
local RegionConfig = require(Config.RegionConfig)
local WorldConfig = require(Config.WorldConfig)

export type ScatterRules = {
	Apart: number, -- about this far from one to the next
	Radius: number?, -- room each needs, default 4
	Share: number?, -- of the places that are used, default 1
	Slope: number?, -- steepest ground, rise over run; default 0.5
	From: number?, -- lowest and highest ground
	To: number?,
	InWater: boolean?, -- only in water instead of only on land
	Most: number?,
}

local Field = {}

-- The point on the ground, or on the bed under water.
function Field.At(x: number, z: number): Vector3
	return Vector3.new(x, Land.HeightAt(x, z), z)
end

-- A frame on the ground that leans with it, turned by `angle`. `lean` 0 keeps it upright, 1 follows the slope.
function Field.Frame(x: number, z: number, angle: number, lean: number?): CFrame
	local at = Field.At(x, z)
	local share = lean or 1
	local dx = (Land.HeightAt(x + 4, z) - Land.HeightAt(x - 4, z)) / 8 * share
	local dz = (Land.HeightAt(x, z + 4) - Land.HeightAt(x, z - 4)) / 8 * share
	local up = Vector3.new(-dx, 1, -dz).Unit
	local look = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local right = look:Cross(up).Unit
	return CFrame.fromMatrix(at, right, up)
end

-- True where a thing of this radius is clear of roads and special places.
function Field.IsFree(x: number, z: number, radius: number): boolean
	local road = Land.RoadAt(x, z)
	return (road == nil or road > radius + 2) and Layout.IsFree(Vector3.new(x, 0, z), radius)
end

-- Calls `place` for free spots all over a region, evenly but not in rows. Returns how many there were.
function Field.Scatter(
	id: RegionConfig.RegionId,
	dice: Kit.Dice,
	rules: ScatterRules,
	place: (at: Vector3, slope: number) -> ()
): number
	local region = RegionConfig.Regions[id]
	local reach = region.Radius * 1.7
	local radius, steepest = rules.Radius or 4, rules.Slope or 0.5
	local lowest, highest = rules.From or -math.huge, rules.To or math.huge
	local spots: { Vector3 } = {}
	for gx = region.X - reach, region.X + reach, rules.Apart do
		for gz = region.Z - reach, region.Z + reach, rules.Apart do
			local x = gx + dice.Range(-0.45, 0.45) * rules.Apart
			local z = gz + dice.Range(-0.45, 0.45) * rules.Apart
			if dice.Range(0, 1) > (rules.Share or 1) or Land.RegionAt(x, z) ~= id then
				continue
			end
			local at = Field.At(x, z)
			local wet = at.Y < WorldConfig.WaterLevel + 1.5
			if wet ~= (rules.InWater == true) or at.Y < lowest or at.Y > highest or not Field.IsFree(x, z, radius) then
				continue
			end
			table.insert(spots, at)
		end
	end
	-- When there are too many, leave out some everywhere, not one end of the region
	local most = rules.Most or #spots
	local placed = 0
	for index, at in spots do
		if math.floor(index * most / math.max(most, #spots)) > placed or #spots <= most then
			local slope = Land.SlopeAt(at.X, at.Z)
			if slope <= steepest then
				place(at, slope)
			end
			placed += 1
		end
	end
	return placed
end

-- Points along all roads inside a region, `apart` studs from each other, with the way the road goes.
function Field.AlongRoads(id: RegionConfig.RegionId, apart: number, place: (at: Vector3, way: Vector3) -> ())
	for _, road in Land.Roads do
		local left = apart / 2
		for index = 1, #road - 1 do
			local from = Vector3.new(road[index][1], 0, road[index][2])
			local to = Vector3.new(road[index + 1][1], 0, road[index + 1][2])
			local long = (to - from).Magnitude
			while left < long do
				local at = from:Lerp(to, left / long)
				if Land.RegionAt(at.X, at.Z) == id then
					place(Field.At(at.X, at.Z), (to - from).Unit)
				end
				left += apart
			end
			left -= long
		end
	end
end

-- A model that every player always has, however far away: for the one or two things of a region that show the way.
function Field.Landmark(parent: Instance, name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model.Parent = parent
	return model
end

return table.freeze(Field)
