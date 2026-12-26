--!strict
-- Small helpers the island is built with. Everything is anchored.
local Kit = {}

export type Props = {
	Name: string?,
	Material: Enum.Material?,
	Collide: boolean?, -- default false: most things are too small for a giant to trip over
	Shadow: boolean?, -- default false
	Transparency: number?,
	Shape: Enum.PartType?,
}

export type Dice = {
	Range: (from: number, to: number) -> number,
	Pick: <T>(list: { T }) -> T,
}

-- Same numbers on every server, so the island always looks the same.
function Kit.Dice(seed: number): Dice
	local state = (seed * 7919 + 104729) % 2147483647
	local function nextNumber(): number
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
	for _ = 1, 4 do
		nextNumber()
	end
	return {
		Range = function(from: number, to: number): number
			return from + (to - from) * nextNumber()
		end,
		Pick = function<T>(list: { T }): T
			return list[math.min(#list, 1 + math.floor(nextNumber() * #list))]
		end,
	}
end

function Kit.Box(parent: Instance, frame: CFrame, size: Vector3, color: Color3, props: Props?): Part
	local given: Props = props or {}
	local part = Instance.new("Part")
	part.Name = given.Name or "Part"
	part.Anchored = true
	part.Shape = given.Shape or Enum.PartType.Block
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = given.Material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Transparency = given.Transparency or 0
	local collide = given.Collide == true
	part.CanCollide = collide
	part.CanQuery = collide
	part.CanTouch = false
	part.CastShadow = given.Shadow == true
	part.Parent = parent
	return part
end

-- An upright cylinder standing on `foot`.
function Kit.Drum(parent: Instance, foot: Vector3, radius: number, height: number, color: Color3, props: Props?): Part
	local part = Kit.Box(
		parent,
		CFrame.new(foot + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Vector3.new(height, radius * 2, radius * 2),
		color,
		props
	)
	part.Shape = Enum.PartType.Cylinder
	return part
end

-- A cylinder with its foot at `frame` and its axis along the frame's Y.
function Kit.Disc(parent: Instance, frame: CFrame, radius: number, height: number, color: Color3, props: Props?): Part
	local part = Kit.Box(
		parent,
		frame * CFrame.new(0, height / 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Vector3.new(height, radius * 2, radius * 2),
		color,
		props
	)
	part.Shape = Enum.PartType.Cylinder
	return part
end

function Kit.Ball(parent: Instance, center: Vector3, radius: number, color: Color3, props: Props?): Part
	local part = Kit.Box(parent, CFrame.new(center), Vector3.one * radius * 2, color, props)
	part.Shape = Enum.PartType.Ball
	return part
end

-- A square post or beam from one point to another.
function Kit.Beam(parent: Instance, from: Vector3, to: Vector3, thick: number, color: Color3, props: Props?): Part
	return Kit.Box(
		parent,
		CFrame.lookAt((from + to) / 2, to, if math.abs((to - from).Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis),
		Vector3.new(thick, thick, (to - from).Magnitude),
		color,
		props
	)
end

function Kit.Folder(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

function Kit.Shade(color: Color3, amount: number): Color3
	return if amount >= 0 then color:Lerp(Color3.new(1, 1, 1), amount) else color:Lerp(Color3.new(0, 0, 0), -amount)
end

-- Makes everything that was built under `folder` bigger, standing where it stood.
function Kit.Grow(folder: Instance, base: Vector3, factor: number)
	for _, item in folder:GetDescendants() do
		if item:IsA("BasePart") then
			item.Size *= factor
			item.CFrame = item.CFrame.Rotation + base + (item.CFrame.Position - base) * factor
		elseif item:IsA("PointLight") or item:IsA("SpotLight") then
			item.Range = math.min(60, item.Range * factor)
		end
	end
end

return table.freeze(Kit)
