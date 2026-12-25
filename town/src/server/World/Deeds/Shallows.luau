--!strict
-- What stands at the deeds of the Coral Shallows, for everybody. Nothing here is solid.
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
local SET, FOLK = "WorldShallows", "WorldShallowsFolk"
local SILVER = rgb(196, 214, 222)
local DULL_RUNE = rgb(110, 101, 84)
local HERRING = 9

local function surface(x: number, z: number): Vector3
	return Vector3.new(x, SURFACE, z)
end

-- What the client moves as a whole hangs on an invisible part: the meshes are exchanged when they are ready
local function core(parent: Instance, name: string, frame: CFrame): Model
	local made = Instance.new("Model")
	made.Name = name
	made.PrimaryPart = Kit.Box(made, frame, Vector3.one, SILVER, { Name = "Core", Transparency = 1 })
	made.Parent = parent
	return made
end

-- A boat with its water line at `frame`, its bow along the frame's -Z
local function boat(parent: Instance, frame: CFrame, name: string?, hidden: boolean?)
	for _, piece in { "Boat", "Mast" } do
		Models.Place(parent, FOLK, piece, frame * CFrame.new(0, -0.9, 0), 1, {
			Name = name or piece,
			Transparency = if hidden then 1 else 0,
			Shadow = true,
		})
	end
end

local Deeds: { [string]: Builder } = {}

-- A shoal in the deep, and a half ring of nets at the shore that waits for it.
Deeds.ShallowsSplash = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	local from, to = deed.Steps[1], deed.Steps[3]
	local away = Vector3.new(to.X - from.X, 0, to.Z - from.Z).Unit
	for index = 1, HERRING do
		local angle, out = index * 2.4, 3 + index * 1.5
		local home = surface(from.X + math.cos(angle) * out, from.Z + math.sin(angle) * out) - Vector3.new(0, 0.5, 0)
		local frame = CFrame.new(home) * CFrame.Angles(0, angle, 0)
		local made = core(folder, `Fish{index}`, frame)
		Models.Place(made, "WorldHomeFolk", "Fish", frame, dice.Range(0.5, 0.62), { Tint = SILVER })
		local spread = (index - (HERRING + 1) / 2) * 3
		made:SetAttribute("From", home)
		made:SetAttribute("To", surface(to.X - away.Z * spread, to.Z + away.X * spread) - Vector3.new(0, 0.5, 0))
	end
	-- The nets: open to where the shoal comes from
	local back = math.atan2(away.Z, away.X)
	local before: Vector3? = nil
	for index = 0, 5 do
		local angle = back + (index - 2.5) * 0.56
		local x, z = to.X + math.cos(angle) * 20, to.Z + math.sin(angle) * 20
		local top = Vector3.new(x, SURFACE + 4.6, z)
		Models.Place(folder, SET, "NetPost", CFrame.new(x, SURFACE - 0.6, z), 0.62, { Name = "Pole" })
		if before then
			local frame = CFrame.lookAt((top + before) / 2, top) * CFrame.Angles(0, math.pi / 2, 0)
			Models.Place(folder, SET, "Net", frame, Vector3.new((top - before).Magnitude / 13, 0.75, 1))
		end
		before = top
	end
	for index = 1, 6 do
		local angle = back + (index - 3.5) * 0.4
		local at = surface(to.X + math.cos(angle) * 18, to.Z + math.sin(angle) * 18)
		local frame = CFrame.new(at + Vector3.new(0, 0.4 + index % 2 * 1.4, 0))
			* CFrame.Angles(0, -angle, 0.5 - index % 3 * 0.5)
		Models.Place(folder, "WorldHomeFolk", "Fish", frame, 0.55, { Name = "Catch", Tint = SILVER, Transparency = 1 })
	end
end

-- A boat on her side, high on the beach, and her place at the quay between two posts.
Deeds.ShallowsTow = function(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	local from, to = deed.Steps[1], deed.Steps[2]
	local sand = Field.Frame(from.X, from.Z, 0.7, 1) * CFrame.new(1.2, 1.5, 0) * CFrame.Angles(0, 0, 0.5)
	boat(folder, sand, "Wreck")
	local gear = Field.Frame(from.X + 13, from.Z + 4, 2)
	Models.Place(folder, FOLK, "Creels", gear, 1)

	-- Her place in the harbour
	local x, z = to.X - 8, to.Z
	for _, side in { -10, 10 } do
		Models.Place(folder, SET, "NetPost", CFrame.new(x + 1, SURFACE + 0.6, z + side), 0.6, { Name = "Pole" })
	end
	boat(folder, CFrame.new(x, SURFACE, z), "Moored", true)
end

-- Four old stones of which only the heads look out of the sand. "Stone1".. rise (attribute Foot: where they stood once,
-- Low: how deep they have sunk), and "Rune1".. with them.
Deeds.ShallowsShells = function(folder: Folder, deed: Types.Deed, dice: Kit.Dice)
	for index, step in deed.Steps do
		local before = deed.Steps[math.max(1, index - 1)]
		local after = deed.Steps[math.min(#deed.Steps, index + 1)]
		local way = Vector3.new(after.X - before.X, 0, after.Z - before.Z).Unit
		-- Beside the way, its runes to whoever comes down from the land
		local at = Field.At(step.X + way.Z * 14, step.Z - way.X * 14)
		local foot = CFrame.lookAt(at, at - way) * CFrame.Angles(dice.Range(-0.08, 0.04), 0, dice.Range(-0.08, 0.08))
		local size = 1.1 + index * 0.12
		-- In deeper water it has sunk less, or nobody would find it
		local low = math.clamp(at.Y + 14 * size - math.max(at.Y, SURFACE) - 3.2, 2, 11)
		for _, name in { "Stone", "Rune" } do
			local part = Models.Place(folder, SET, `Tide{name}`, foot * CFrame.new(0, -low, 0), size, {
				Name = `{name}{index}`,
				Tint = if name == "Rune" then DULL_RUNE else nil,
				Shadow = name == "Stone",
			})
			part:SetAttribute("Foot", foot)
			part:SetAttribute("Low", low)
		end
	end
end

-- The cold fire ring beside the place to stand, and three boats that wait out at sea.
Deeds.ShallowsBeacon = function(folder: Folder, deed: Types.Deed, _dice: Kit.Dice)
	local step = deed.Steps[1]
	local ring = Field.Frame(step.X + 20, step.Z - 12, 0.4, 0.7)
	Models.Place(folder, SET, "FireRing", ring, 1, { Shadow = true })
	local fire =
		Models.Place(folder, SET, "Fire_glow", ring * CFrame.new(0, 1.2, 0), 1.5, { Name = "Fire", Transparency = 1 })
	local light = Instance.new("PointLight")
	light.Color = rgb(255, 176, 92)
	light.Range = 50
	light.Brightness = 0
	light.Parent = fire
	for index = 1, 3 do
		local angle = math.pi / 2 + (index - 2) * 0.7
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local far, near = surface(step.X, step.Z) + out * (120 + index * 9), surface(step.X, step.Z) + out * 62
		local frame = CFrame.lookAt(far, near) * CFrame.Angles(0, 1.1 * (index - 2) + 0.6, 0)
		local made = core(folder, `Boat{index}`, frame)
		boat(made, frame)
		made:SetAttribute("Out", frame)
		made:SetAttribute("In", near)
	end
end

return Deeds
