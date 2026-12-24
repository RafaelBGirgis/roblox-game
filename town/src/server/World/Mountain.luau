--!strict
-- The snow mountain: a double spiral of broad, low steps. See Layout.MountainStep.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Kit = require(script.Parent.Kit)
local Layout = require(script.Parent.Layout)
local Palette = require(script.Parent.Palette)
local Trees = require(script.Parent.Trees)
local Config = ReplicatedStorage.Shared.Config
local IslandConfig = require(Config.IslandConfig)
local WorldConfig = require(Config.WorldConfig)

local FOOT = -4 -- the blocks reach into the ground

local Mountain = {}

-- A slab of rock leaning on a cliff. `foot` is at the bottom of the cliff, `angle` points away from the mountain.
local function buttress(folder: Instance, foot: Vector3, angle: number, height: number, dice: Kit.Dice, snowy: boolean)
	local width, depth = dice.Range(9, 17), dice.Range(9, 13)
	local frame = CFrame.new(foot)
		* CFrame.Angles(0, -angle + dice.Range(-0.2, 0.2), 0)
		* CFrame.Angles(0, 0, dice.Range(0.06, 0.16))
	local color = if snowy then Palette.RockHigh else Palette.RockWarm:Lerp(Palette.Rock, dice.Range(0, 1))
	local props: Kit.Props = { Name = "Buttress", Material = Enum.Material.Slate, Collide = true, Shadow = true }
	Kit.Box(
		folder,
		frame * CFrame.new(-depth / 2, height / 2 - 2, 0),
		Vector3.new(depth, height + 4, width),
		color,
		props
	)
	Kit.Box(
		folder,
		frame * CFrame.new(-depth / 2, height + 0.6, 0),
		Vector3.new(depth + 1.2, 1.6, width + 1.2),
		if snowy then Palette.Snow else Palette.Hill,
		{ Material = if snowy then Enum.Material.Snow else Enum.Material.Grass }
	)
end

local function capColor(top: number): Color3
	local snowFrom = IslandConfig.Mountain.SnowFrom
	if top >= snowFrom then
		return Palette.Snow
	elseif top >= snowFrom - 22 then
		return Palette.Gravel
	end
	return Palette.HillTop:Lerp(Palette.Grass, top / snowFrom)
end

function Mountain.Build(parent: Instance)
	local folder = Kit.Folder(parent, "Mountain")
	local shape = IslandConfig.Mountain
	local center = WorldConfig.Mountain.Center
	local dice = Kit.Dice(IslandConfig.Seed + 1)

	for index = 1, shape.Steps do
		local step = Layout.MountainStep(index)
		local snowy = step.Top >= shape.SnowFrom
		local turn = CFrame.new(center) * CFrame.Angles(0, -step.Angle, 0)
		local along = step.Top / WorldConfig.Mountain.Height
		local rock = Palette.RockWarm:Lerp(Palette.RockHigh, along)
		Kit.Box(
			folder,
			turn * CFrame.new(0, (step.Top - 1.6 + FOOT) / 2, 0),
			Vector3.new(step.Radius * 2 - dice.Range(0, 5), step.Top - 1.6 - FOOT, step.Width),
			Kit.Shade(rock, dice.Range(-0.07, 0.07)),
			{ Name = "Rock", Material = Enum.Material.Slate, Collide = true, Shadow = true }
		)
		local thick = if snowy then 6 + (index % 3) * 1.5 else 2.6
		-- The walked surface hangs over the edge a little, like icing.
		Kit.Box(
			folder,
			turn * CFrame.new(0, step.Top - thick / 2, 0),
			Vector3.new(step.Radius * 2 + 2.4, thick, step.Width + 0.4),
			capColor(step.Top),
			{
				Name = "Step",
				Material = if snowy then Enum.Material.Snow else Enum.Material.Grass,
				Collide = true,
			}
		)
	end

	local height = WorldConfig.Mountain.Height
	Kit.Drum(
		folder,
		center + Vector3.new(0, height - 60, 0),
		shape.SummitRadius,
		60,
		Palette.Snow,
		{ Name = "Summit", Material = Enum.Material.Snow, Collide = true, Shadow = true }
	)

	for side = 0, 1 do
		for index = 1, shape.Steps do
			local step = Layout.MountainStep(index)
			-- A worn trail up the middle, a stone marker now and then at the edge, and trees against the cliff.
			local foot = Layout.PathPoint(step, side, 0.55)
			local facing = CFrame.new(foot) * CFrame.Angles(0, -step.Angle, 0)
			if step.Top < shape.SnowFrom then
				Kit.Box(
					folder,
					facing * CFrame.new(dice.Range(-0.5, 0.5), 0.1, 0),
					Vector3.new(6.5, 0.3, step.Width * 0.72),
					Palette.Path,
					{ Material = Enum.Material.Sand }
				)
			end
			if index % 3 == 0 then
				local edge = Layout.PathPoint(step, side, 0.96)
				Kit.Box(
					folder,
					CFrame.new(edge + Vector3.new(0, 1, 0))
						* CFrame.Angles(dice.Range(-0.3, 0.3), dice.Range(0, 3), dice.Range(-0.3, 0.3)),
					Vector3.new(dice.Range(2.4, 4), dice.Range(3, 5), dice.Range(2.4, 4)),
					if step.Top >= shape.SnowFrom then Palette.RockHigh else Palette.Rock,
					{ Material = Enum.Material.Slate }
				)
			end
			-- Leaning slabs break up the cliffs: some on the path's inner wall, some around the mountain's foot.
			local halfTurn = 180 / shape.StepDegrees
			if index % 4 == 2 and index + halfTurn <= shape.Steps then
				local angle = step.Angle + side * math.pi
				local share = dice.Range(0.25, 0.75)
				local wall = Layout.PathPoint(step, side, 0.16)
				buttress(folder, wall, angle, 50 * share, dice, step.Top + 50 * share > shape.SnowFrom)
			end
			if index % 3 == 0 and index > 5 and index <= halfTurn - 3 then
				local angle = step.Angle + side * math.pi
				local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
				buttress(folder, center + out * (step.Radius + 5), angle, step.Top * dice.Range(0.4, 0.8), dice, false)
			end
			if index % 3 == 1 and index > 2 then
				local wall = Layout.PathPoint(step, side, dice.Range(0.1, 0.2))
				Trees.Pine(folder, wall, dice.Range(6, 11), dice, step.Top >= shape.SnowFrom - 12)
			end
		end
	end

	-- A flag of light on the summit, seen from the whole island.
	local top = center + Vector3.new(0, height, 0)
	Kit.Drum(folder, top, 5, 2, Palette.RuinDark, { Material = Enum.Material.Slate })
	Kit.Drum(folder, top + Vector3.new(0, 2, 0), 3.4, 2, Palette.Ruin, { Material = Enum.Material.Slate })
	for index = 0, 3 do
		local angle = index * math.pi / 2
		local at = top + Vector3.new(math.cos(angle) * 2.6, 4, math.sin(angle) * 2.6)
		Kit.Beam(folder, at, at + Vector3.new(0, 9, 0), 0.9, Palette.Ruin)
	end
	Kit.Box(folder, CFrame.new(top + Vector3.new(0, 13.4, 0)), Vector3.new(8, 1, 8), Palette.Ruin)
	local flame = Kit.Ball(
		folder,
		top + Vector3.new(0, 8, 0),
		2.4,
		Palette.Glow,
		{ Name = "Beacon", Material = Enum.Material.Neon }
	)
	local light = Instance.new("PointLight")
	light.Color = Palette.Glow
	light.Range = 60
	light.Brightness = 2
	light.Parent = flame
end

return table.freeze(Mountain)
