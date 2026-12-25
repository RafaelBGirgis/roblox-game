--!strict
-- What stands at the deeds of the Coral Shallows, for everybody. Nothing here is solid: golems wade through all of it.
-- Parts and models with a name are moved, shown or lit by client/Deeds/Shallows for the player who does the deed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local World = script.Parent.Parent
local Field = require(World.Field)
local Kit = require(World.Kit)
local Models = require(ReplicatedStorage.Shared.Models)
local Types = require(ReplicatedStorage.Shared.Config.Deeds.Types)
local WorldConfig = require(ReplicatedStorage.Shared.Config.WorldConfig)
local rgb = Color3.fromRGB

type Builder = (folder: Folder, deed: Types.Deed, dice: Kit.Dice) -> ()

local SURFACE = WorldConfig.WaterLevel
local SET = "WorldShallows"
local RED, WHITE, GOLD, PEARL = rgb(255, 110, 96), rgb(255, 252, 244), rgb(255, 216, 100), rgb(255, 250, 255)
local FISH = { rgb(255, 190, 110), rgb(150, 226, 255), rgb(255, 236, 130), rgb(255, 166, 196) }
local SHELLS = { rgb(255, 166, 184), rgb(255, 220, 116), rgb(140, 232, 200), rgb(206, 176, 255) }
local SILVER = rgb(224, 244, 255)

local function model(parent: Instance, name: string): Model
	local made = Instance.new("Model")
	made.Name = name
	made.Parent = parent
	return made
end

local function surface(x: number, z: number): Vector3
	return Vector3.new(x, SURFACE, z)
end

-- One of their ships, `long` studs from bow to stern, its keel at `frame` and its bow along the frame's -Z.
local function ship(parent: Instance, frame: CFrame, long: number, name: string, hidden: boolean)
	Models.Place(parent, SET, "Ship", frame, long / 24, {
		Name = name,
		Transparency = if hidden then 1 else 0,
		Shadow = true,
	})
end

-- What the client moves as a whole hangs on an invisible part: the meshes are exchanged when they are ready
local function core(parent: Model, frame: CFrame)
	parent.PrimaryPart = Kit.Box(parent, frame, Vector3.one, WHITE, { Name = "Core", Transparency = 1 })
end

-- A fat fish that the client swims about: its nose along -Z.
local function fish(parent: Instance, name: string, at: Vector3, turn: number, color: Color3): Model
	local made = model(parent, name)
	local frame = CFrame.new(at) * CFrame.Angles(0, turn, 0)
	core(made, frame)
	Models.Place(made, "WorldMarks", "Fish", frame, 1.7, { Tint = color, Shadow = true })
	return made
end

-- A post in the water with a striped ball on top
local function post(parent: Instance, x: number, z: number, above: number)
	Models.Place(parent, SET, "NetPost", CFrame.new(x, SURFACE + above - 8.2, z), 1, { Shadow = true })
end

-- A rope that sags between two points
local function rope(parent: Instance, from: Vector3, to: Vector3, sag: number)
	Models.Place(parent, SET, "Rope", CFrame.lookAt(from, to), Vector3.new(1, sag, (to - from).Magnitude / 10))
end

local Deeds: { [string]: Builder } = {}

-- Weeds with a school of fish in them, and a half ring of nets that waits for the fish.
Deeds.ShallowsSplash = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local from, to = deed.Steps[1], deed.Steps[3]
	local weeds, nets = Field.At(from.X, from.Z), Field.At(to.X, to.Z)
	for index = 1, 6 do
		local angle = index * 1.05 + dice.Range(-0.2, 0.2)
		local foot = Field.At(weeds.X + math.cos(angle) * 9, weeds.Z + math.sin(angle) * 9)
		local tall = SURFACE + dice.Range(9, 15) - foot.Y
		Models.Place(
			folder,
			SET,
			"Seagrass",
			CFrame.new(foot) * CFrame.Angles(0, index * 1.3, 0),
			Vector3.new(1.5, tall / 10, 1.5),
			{ Name = "Leaves" }
		)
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
		post(folder, x, z, 8)
		local top = Vector3.new(x, SURFACE + 7.5, z)
		if before then
			local frame = CFrame.lookAt((top + before) / 2, top) * CFrame.Angles(0, math.pi / 2, 0)
			Models.Place(folder, SET, "Net", frame, Vector3.new((top - before).Magnitude / 13, 1, 1))
		end
		before = top
	end
	for index = 1, 5 do
		local angle = back + (index - 3) * 0.42
		local at =
			Vector3.new(nets.X + math.cos(angle) * 17, SURFACE + 2.5 + index % 2 * 2.4, nets.Z + math.sin(angle) * 17)
		local frame = CFrame.new(at) * CFrame.Angles(0, -angle, 0.5 - index % 3 * 0.5)
		Models.Place(folder, "WorldMarks", "Fish", frame, 1, { Name = "Catch", Tint = SILVER, Transparency = 1 })
	end
end

-- A ship on its side on the sand, and far off two mooring posts where it belongs.
Deeds.ShallowsTow = function(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	local from, to = deed.Steps[1], deed.Steps[2]
	local sand = Field.At(from.X, from.Z)
	ship(folder, CFrame.new(sand - Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, 0.7, 0.42), 28, "Wreck", false)
	-- They wave a flag for help
	local mast = Field.At(sand.X + 15, sand.Z + 6)
	Models.Place(folder, SET, "Flag", CFrame.new(mast), 1, { Tint = GOLD, Shadow = true })

	local z = to.Z - 20
	post(folder, to.X - 21, z, 9)
	post(folder, to.X + 21, z, 9)
	local left, right = Vector3.new(to.X - 21, SURFACE + 8, z), Vector3.new(to.X + 21, SURFACE + 8, z)
	rope(folder, left, right, 2)
	for index = 1, 5 do
		local share = index / 6
		local at = left:Lerp(right, share) - Vector3.new(0, 8 * share * (1 - share), 0)
		-- A bright starfish hangs from the rope for a flag
		Models.Place(
			folder,
			SET,
			"Starfish",
			CFrame.new(at - Vector3.new(0, 1.9, 0)) * CFrame.Angles(math.pi / 2, 0, 0),
			2,
			{ Name = "Bunting", Transparency = 1, Tint = FISH[(index - 1) % #FISH + 1] }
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
		Models.Place(folder, SET, "Clam", frame, 1, { Tint = Kit.Shade(color, 0.35), Shadow = true })
		Kit.Ball(
			folder,
			(frame * CFrame.new(0, 6.4, -1)).Position,
			2.6,
			PEARL,
			{ Name = `Pearl{index}`, Transparency = 1 }
		)
		-- The lid turns about its back edge
		local hinge = frame * CFrame.new(0, 4.6, 9.5)
		local rest = CFrame.new(Models.Data(SET, "ClamLid").At)
		local lid = Models.Place(folder, SET, "ClamLid", hinge * CFrame.Angles(0.1, 0, 0), 1, {
			Name = `Lid{index}`,
			Tint = color,
			Shadow = true,
		})
		lid:SetAttribute("Hinge", hinge)
		lid:SetAttribute("Rest", rest)
	end
end

-- A striped ring on the last sand, buoys with lamps that are out, and three boats that are lost at sea.
Deeds.ShallowsBeacon = function(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	local step = deed.Steps[1]
	local spot = Field.At(step.X, step.Z)
	Models.Place(folder, SET, "Ring", Field.Frame(spot.X, spot.Z, 0), 1)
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
		Models.Place(
			folder,
			SET,
			"Float",
			CFrame.new(at + Vector3.new(0, 1.6, 0)) * CFrame.Angles(0.3, index, 0.2),
			2.8,
			{ Tint = if index % 2 == 0 then RED else WHITE, Shadow = true }
		)
	end
	for index = 1, 3 do
		local angle = math.pi / 2 + (index - 2) * 0.75
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local buoy = surface(spot.X + out.X * 62, spot.Z + out.Z * 62)
		Models.Place(folder, SET, "Float", CFrame.new(buoy), 3.6, { Tint = RED, Shadow = true })
		Kit.Ball(folder, buoy + Vector3.new(0, 6.6, 0), 1.7, rgb(176, 172, 158), { Name = `Lamp{index}` })

		local sea = surface(spot.X + out.X * 150 + (index - 2) * 25, spot.Z + out.Z * 135)
		local boat = model(folder, `Boat{index}`)
		local frame = CFrame.lookAt(sea, surface(spot.X, spot.Z)) * CFrame.Angles(0, 1.3 * (index - 2) + 0.6, 0)
		core(boat, frame)
		Models.Place(boat, SET, "Ship", frame * CFrame.new(0, -1.6, 0), 16 / 24, { Tint = FISH[index], Shadow = true })
		boat:SetAttribute("Out", frame)
		boat:SetAttribute("In", surface(spot.X + out.X * 34, spot.Z + out.Z * 34))
	end
end

return Deeds
