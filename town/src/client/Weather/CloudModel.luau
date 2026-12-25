--!strict
-- The rain cloud: one big soft shape with a flat, dark belly the size of the area it rains on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)

export type CloudPart = { Part: Part, Offset: CFrame }

local CloudModel = {}

local LIGHT = Color3.fromRGB(206, 218, 236)
local DARK = Color3.fromRGB(122, 140, 172)

-- Parts and where they sit around the cloud's centre (the belly is at Y = 0).
function CloudModel.Build(parent: Instance): { CloudPart }
	local radius = WorldConfig.RainValley.CloudRadius
	local list: { CloudPart } = {}
	local puff = radius / 55 -- the sizes below are for a cloud of that radius
	local function add(shape: Enum.PartType, size: Vector3, offset: CFrame, color: Color3, transparency: number)
		local part = Instance.new("Part")
		part.Name = "Cloud"
		part.Shape = shape
		part.Size = size
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Transparency = transparency
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Parent = parent
		table.insert(list, { Part = part, Offset = offset })
	end
	for index = 0, 7 do
		local angle = index * math.pi / 4
		local size = 34 + (index * 5) % 11
		add(
			Enum.PartType.Ball,
			Vector3.one * size * puff,
			CFrame.new(math.cos(angle) * radius * 0.7, 9 * puff, math.sin(angle) * radius * 0.7),
			DARK:Lerp(LIGHT, 0.35 + (index % 3) * 0.12),
			0
		)
	end
	for index = 0, 3 do
		local angle = index * math.pi / 2 + 0.4
		add(
			Enum.PartType.Ball,
			Vector3.one * (46 + index * 3) * puff,
			CFrame.new(math.cos(angle) * radius * 0.36, 20 * puff, math.sin(angle) * radius * 0.36),
			LIGHT:Lerp(DARK, (index % 2) * 0.18),
			0
		)
	end
	add(Enum.PartType.Ball, Vector3.one * 44 * puff, CFrame.new(4, 34 * puff, -3), LIGHT, 0)
	add(
		Enum.PartType.Cylinder,
		Vector3.new(8, radius * 1.7, radius * 1.7),
		CFrame.new(0, 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
		DARK,
		0
	)
	return list
end

return table.freeze(CloudModel)
