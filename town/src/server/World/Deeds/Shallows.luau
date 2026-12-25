--!strict
-- What stands at the deeds of the Coral Shallows, for everybody. Nothing here is solid: golems wade through all of it.
-- Parts and models with a name are moved, shown or lit by client/Deeds/Shallows for the player who does the deed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Types = require(ReplicatedStorage.Shared.Config.Deeds.Types)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local rgb = Color3.fromRGB

type Builder = (folder: Folder, deed: Types.Deed, dice: Kit.Dice) -> ()

local SURFACE = WorldConfig.WaterLevel
local RED, WHITE, CREAM, WOOD = rgb(236, 88, 78), rgb(252, 250, 244), rgb(255, 238, 206), rgb(150, 104, 70)
local BLUE, GOLD, WEED, PEARL = rgb(72, 150, 226), rgb(255, 206, 84), rgb(70, 176, 120), rgb(250, 246, 255)
local FISH = { rgb(255, 150, 66), rgb(120, 196, 232), rgb(255, 214, 92), rgb(244, 120, 150) }
local SHELLS = { rgb(255, 150, 170), rgb(255, 212, 96), rgb(128, 214, 168), rgb(190, 156, 240) }
local SILVER = rgb(196, 220, 232)
local CLOTH: Kit.Props = { Material = Enum.Material.Fabric }
local TIMBER: Kit.Props = { Material = Enum.Material.Wood }

local function model(parent: Instance, name: string): Model
	local made = Instance.new("Model")
	made.Name = name
	made.Parent = parent
	return made
end

local function surface(x: number, z: number): Vector3
	return Vector3.new(x, SURFACE, z)
end

-- A toy ship, `long` studs from bow to stern, its keel at `frame` and its bow along the frame's -Z.
local function ship(parent: Instance, frame: CFrame, long: number, name: string, hidden: boolean)
	local props: Kit.Props = { Name = name, Transparency = if hidden then 1 else 0 }
	local cloth: Kit.Props = { Name = name, Transparency = if hidden then 1 else 0, Material = Enum.Material.Fabric }
	local wide, high = long * 0.4, long * 0.22
	Kit.Box(parent, frame * CFrame.new(0, high / 2, 0), Vector3.new(wide, high, long * 0.6), RED, props)
	Kit.Disc(parent, frame * CFrame.new(0, 0, -long * 0.3), wide / 2, high, RED, props)
	Kit.Disc(parent, frame * CFrame.new(0, 0, long * 0.3), wide / 2, high, RED, props)
	Kit.Box(parent, frame * CFrame.new(0, high, 0), Vector3.new(wide * 1.12, high * 0.22, long * 0.66), WHITE, props)
	Kit.Box(
		parent,
		frame * CFrame.new(0, high + long * 0.08, long * 0.2),
		Vector3.new(wide * 0.62, long * 0.16, long * 0.2),
		BLUE,
		props
	)
	Kit.Disc(parent, frame * CFrame.new(0, high, -long * 0.08), long * 0.025, long * 0.62, WOOD, props)
	Kit.Box(
		parent,
		frame * CFrame.new(0, high + long * 0.36, -long * 0.02),
		Vector3.new(long * 0.035, long * 0.4, long * 0.5),
		CREAM,
		cloth
	)
	Kit.Ball(parent, (frame * CFrame.new(0, high + long * 0.64, -long * 0.08)).Position, long * 0.05, GOLD, props)
end

-- A fat toy fish that the client swims about as one: its nose along -Z.
local function fish(parent: Instance, name: string, at: Vector3, turn: number, color: Color3): Model
	local made = model(parent, name)
	local frame = CFrame.new(at) * CFrame.Angles(0, turn, 0)
	made.PrimaryPart = Kit.Box(made, frame, Vector3.new(2.8, 4.4, 8.5), color)
	Kit.Box(made, frame * CFrame.new(0, 0, 5.4) * CFrame.Angles(math.pi / 4, 0, 0), Vector3.new(1.4, 4, 4), color)
	return made
end

-- A post in the water with a striped ball on top
local function post(parent: Instance, x: number, z: number, above: number, color: Color3)
	local foot = Field.At(x, z)
	Kit.Drum(parent, foot, 1.3, SURFACE + above - foot.Y, WOOD, TIMBER)
	Kit.Ball(parent, Vector3.new(x, SURFACE + above + 1.2, z), 2.4, color)
end

local Deeds: { [string]: Builder } = {}

-- Weeds with a school of fish in them, and a half ring of nets that waits for the fish.
Deeds.ShallowsSplash = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local from, to = deed.Steps[1], deed.Steps[3]
	local weeds, nets = Field.At(from.X, from.Z), Field.At(to.X, to.Z)
	for index = 1, 6 do
		local angle = index * 1.05 + dice.Range(-0.2, 0.2)
		local foot = Field.At(weeds.X + math.cos(angle) * 9, weeds.Z + math.sin(angle) * 9)
		local tip = Vector3.new(foot.X + math.cos(angle) * 4, SURFACE + dice.Range(9, 15), foot.Z + math.sin(angle) * 4)
		Kit.Beam(folder, foot, tip, 3, Kit.Shade(WEED, dice.Range(-0.12, 0.12)), CLOTH)
	end
	local away = Vector3.new(nets.X - weeds.X, 0, nets.Z - weeds.Z).Unit
	local back = math.atan2(away.Z, away.X)
	for index = 1, 6 do
		local angle, out = index * 1.05 + 0.5, 13 + index % 3 * 3
		local home = surface(weeds.X + math.cos(angle) * out, weeds.Z + math.sin(angle) * out) - Vector3.new(0, 0.6, 0)
		local made = fish(folder, `Fish{index}`, home, angle, FISH[(index - 1) % #FISH + 1])
		local spread = (index - 3.5) * 5.5
		made:SetAttribute("From", home)
		made:SetAttribute("To", surface(nets.X - away.Z * spread, nets.Z + away.X * spread) - Vector3.new(0, 0.6, 0))
	end
	-- The nets: open to where the fish come from
	local before: Vector3? = nil
	for index = 0, 5 do
		local angle = back - math.pi / 2 + index * math.pi / 5
		local x, z = nets.X + math.cos(angle) * 21, nets.Z + math.sin(angle) * 21
		post(folder, x, z, 8, if index % 2 == 0 then RED else WHITE)
		local top = Vector3.new(x, SURFACE + 3, z)
		if before then
			local size = Vector3.new(0.5, 9, (top - before).Magnitude)
			Kit.Box(
				folder,
				CFrame.lookAt((top + before) / 2, top),
				size,
				CREAM,
				{ Material = Enum.Material.Fabric, Transparency = 0.35 }
			)
		end
		before = top
	end
	for index = 1, 5 do
		local angle = back + (index - 3) * 0.42
		local at =
			Vector3.new(nets.X + math.cos(angle) * 17, SURFACE + 2.5 + index % 2 * 2.4, nets.Z + math.sin(angle) * 17)
		local frame = CFrame.new(at) * CFrame.Angles(0, -angle, 0.5 - index % 3 * 0.5)
		Kit.Box(folder, frame, Vector3.new(1.6, 2.8, 5.4), SILVER, { Name = "Catch", Transparency = 1 })
	end
end

-- A ship on its side on the sand, and far off two mooring posts where it belongs.
Deeds.ShallowsTow = function(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	local from, to = deed.Steps[1], deed.Steps[2]
	local sand = Field.At(from.X, from.Z)
	ship(folder, CFrame.new(sand - Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, 0.7, 0.42), 28, "Wreck", false)
	-- They wave a flag for help
	Kit.Drum(folder, sand + Vector3.new(15, 0, 6), 0.5, 12, WOOD, TIMBER)
	Kit.Box(folder, CFrame.new(sand + Vector3.new(17.6, 10.4, 6)), Vector3.new(5, 3, 0.4), GOLD, CLOTH)

	local z = to.Z - 20
	post(folder, to.X - 21, z, 9, RED)
	post(folder, to.X + 21, z, 9, RED)
	local left, right = Vector3.new(to.X - 21, SURFACE + 8, z), Vector3.new(to.X + 21, SURFACE + 8, z)
	Kit.Beam(folder, left, right, 0.6, CREAM, CLOTH)
	for index = 1, 5 do
		local at = left:Lerp(right, index / 6) - Vector3.new(0, 1.9, 0)
		local color = FISH[(index - 1) % #FISH + 1]
		Kit.Box(
			folder,
			CFrame.new(at),
			Vector3.new(3, 3.2, 0.4),
			color,
			{ Name = "Bunting", Transparency = 1, Material = Enum.Material.Fabric }
		)
	end
	ship(folder, CFrame.new(to.X, SURFACE - 1.6, z) * CFrame.Angles(0, math.pi / 2, 0), 28, "Moored", true)
end

-- Four big shells in a row, each with a pearl under its lid.
Deeds.ShallowsShells = function(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	for index, step in deed.Steps do
		local color = SHELLS[(index - 1) % #SHELLS + 1]
		local bed = Field.At(step.X, step.Z)
		local frame = CFrame.new(step.X, math.max(bed.Y, SURFACE - 2.5), step.Z)
			* CFrame.Angles(0, 0.5 + index * 0.35, 0)
		Kit.Disc(folder, frame, 9.5, 4, Kit.Shade(color, -0.12))
		Kit.Disc(folder, frame * CFrame.new(0, 4, 0), 8, 0.6, CREAM)
		Kit.Ball(folder, (frame * CFrame.new(0, 6.6, 9)).Position, 3.4, Kit.Shade(color, -0.2))
		Kit.Ball(
			folder,
			(frame * CFrame.new(0, 6.4, -1)).Position,
			2.6,
			PEARL,
			{ Name = `Pearl{index}`, Transparency = 1 }
		)
		-- The lid turns about its back edge
		local hinge = frame * CFrame.new(0, 4.6, 9.5)
		local rest = CFrame.new(0, 1.3, -9.5) * CFrame.Angles(0, 0, math.pi / 2)
		local lid = Kit.Box(
			folder,
			hinge * CFrame.Angles(0.1, 0, 0) * rest,
			Vector3.new(2.6, 19, 19),
			color,
			{ Name = `Lid{index}` }
		)
		lid.Shape = Enum.PartType.Cylinder
		lid:SetAttribute("Hinge", hinge)
		lid:SetAttribute("Rest", rest)
	end
end

-- A striped ring on the last sand, buoys with lamps that are out, and three boats that are lost at sea.
Deeds.ShallowsBeacon = function(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	local step = deed.Steps[1]
	local spot = Field.At(step.X, step.Z)
	Kit.Disc(folder, CFrame.new(spot - Vector3.new(0, 0.5, 0)), 17, 1, RED, { Material = Enum.Material.Sand })
	Kit.Disc(folder, CFrame.new(spot - Vector3.new(0, 0.5, 0)), 12, 1.3, WHITE, { Material = Enum.Material.Sand })
	Kit.Disc(
		folder,
		CFrame.new(spot + Vector3.new(0, 0.7, 0)),
		21,
		0.4,
		GOLD,
		{ Name = "Glow", Transparency = 1, Material = Enum.Material.Neon }
	)
	for index = 1, 8 do
		local angle = index * math.pi / 4
		local at = Field.At(spot.X + math.cos(angle) * 22, spot.Z + math.sin(angle) * 22)
		Kit.Ball(folder, at + Vector3.new(0, 0.8, 0), 3.2, if index % 2 == 0 then RED else WHITE)
	end
	for index = 1, 3 do
		local angle = math.pi / 2 + (index - 2) * 0.75
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local buoy = surface(spot.X + out.X * 62, spot.Z + out.Z * 62)
		Kit.Disc(folder, CFrame.new(buoy - Vector3.new(0, 1, 0)), 3.2, 2.4, RED)
		Kit.Drum(folder, buoy + Vector3.new(0, 1.4, 0), 0.8, 4.5, WHITE)
		Kit.Ball(folder, buoy + Vector3.new(0, 7.2, 0), 2, rgb(150, 146, 132), { Name = `Lamp{index}` })

		local sea = surface(spot.X + out.X * 150 + (index - 2) * 25, spot.Z + out.Z * 135)
		local boat = model(folder, `Boat{index}`)
		local frame = CFrame.lookAt(sea, surface(spot.X, spot.Z)) * CFrame.Angles(0, 1.3 * (index - 2) + 0.6, 0)
		boat.PrimaryPart = Kit.Box(boat, frame * CFrame.new(0, 0.6, 0), Vector3.new(7, 3.8, 16), FISH[index])
		Kit.Disc(boat, frame * CFrame.new(0, 2.4, -1.5), 0.55, 14, WOOD, TIMBER)
		Kit.Box(boat, frame * CFrame.new(0, 10.5, 0.8), Vector3.new(0.6, 10, 9.5), CREAM, CLOTH)
		boat:SetAttribute("Out", frame)
		boat:SetAttribute("In", surface(spot.X + out.X * 34, spot.Z + out.Z * 34))
	end
end

return Deeds
