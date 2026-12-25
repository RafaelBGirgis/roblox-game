-- Pictures of the caves: writes scenes for page.html, drawn by cave.mjs. Also prints how many parts the rock takes.
--   lune run tests/preview/cave.luau /tmp/cave-preview
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Rig = require("./golem_rig")
local Maps = require("./cave_maps")

local CFrame = roblox.CFrame
local Loader, Golem = Rig.Loader, Rig.Golem
local out = process.args[1] or "/tmp/cave-preview"
local Body = Loader.Require("src/shared/Body.luau")
local BuildingConfig = Loader.Require("src/shared/Config/BuildingConfig.luau")
local Cave = Loader.Require("src/shared/Cave.luau")
-- All five kinds of treasure, wherever the player's own number would have put them
Cave = table.clone(Cave)
Cave.Secret = function(_, _, cell)
	local dice = math.sin(cell * 12.9898) * 43758.5453 % 1
	return if dice < 0.22
		then ({ "Ore", "Spring", "Timber", "Crystal", "Fossil", "Ore" })[math.floor(dice * 22 / 0.22 % 6) + 1]
		else nil
end
Loader.Replace("src/shared/Cave.luau", Cave)
local CaveRock = Loader.Require("src/client/Town/CaveRock.luau")
local Kit = Loader.Require("src/client/Town/Kit.luau")
local Deck = Loader.Require("src/client/Town/Deck.luau")
local BuildingModels = Loader.Require("src/client/Town/BuildingModels.luau")

local SCALE = 4
local GROUND = -15.3 -- of page.html
local SHAPE = Cave.Shape("Chest")

local function write(list, part, at, body)
	local c = part.Color
	table.insert(list, {
		shape = if part:IsA("WedgePart")
			then "Wedge"
			elseif part:FindFirstChildOfClass("SpecialMesh") then "Ellipsoid"
			else part.Shape.Name,
		size = { part.Size.X, part.Size.Y, part.Size.Z },
		cf = { at:GetComponents() },
		color = { c.R, c.G, c.B },
		material = part.Material.Name,
		transparency = part.Transparency,
		shadow = part.CastShadow,
		heart = part.Name == "Heart" or nil,
		body = body,
	})
end

local OUTSIDE = {
	LeftShoulder = { "Hut", "RainBarrel", "Farm", "Cottage", "Hut", "Storehouse" },
	RightShoulder = { "Windmill", "Hut", "Square", "Dock", "Cottage", "Springs" },
	Head = { "Lantern", "Windmill", "Hut", "Cottage", "Farm" },
}

local function scene(options)
	local list, counts = {}, {}
	local level = options.Level or 4
	local map = Maps[options.Map or "home"]
	local pose = options.Pose or Rig.Poses.Idle
	local model = Rig.Body(SCALE, pose, CFrame.new(0, GROUND + 3 * SCALE, 0))
	Golem.Dress(model, SCALE, options.Kind or "Fieldstone", options.Seed or 7)
	Golem.SetDoors(Golem.Doors(model.Golem), SCALE, options.Door or 1)
	for _, item in Rig.Solve(model) do
		write(list, item.Part, item.At, true)
	end
	local function origin(id, offset)
		local part = Body.Part(model, id).CFrame
		return (part.Rotation + part.Position / SCALE) * offset
	end
	local function put(handle, key, lit)
		Kit.SetNight(handle, lit)
		counts[key] = (counts[key] or 0) + #handle.Items
		for _, item in handle.Items do
			write(list, item.Part, item.Part.CFrame)
		end
	end
	if options.Door == nil or options.Door > 0.1 then
		local dug = Maps.Dug(map.Rock)
		local taken, standing = {}, {}
		for _, entry in map.Town do
			local plot = Cave.Cell(SHAPE, entry[2], entry[3])
			local fits, why = Cave.Fits(SHAPE, dug, standing, "Chest", entry[1], plot)
			assert(fits, `{options.Map}: {entry[1]} at {entry[2]}, {entry[3]}: {why}`)
			table.insert(standing, { Kind = entry[1], District = "Chest", Plot = plot })
			local left, right, bottom, top = Cave.Footprint(SHAPE, entry[1], plot)
			for column = left, right do
				for row = bottom, top do
					taken[Cave.Cell(SHAPE, column, row)] = true
				end
			end
		end
		local look = { Golem = options.Kind or "Fieldstone", TownId = 7, Dug = dug, Taken = taken }
		local deck = origin("Chest", Body.DeckOffset("Chest", 1))
		put(Deck.Build("Chest", SCALE, options.RockLevel or level, nil, deck, look), "rock", true)
		if options.Flood then
			local b = Kit.Sketch()
			CaveRock.Water(b, "Chest", dug, options.Flood)
			put(Kit.Build(b, "Flood", SCALE, deck, nil), "water", true)
		end
		for i, entry in map.Town do
			local handle = BuildingModels.Build(entry[1], {
				Variant = i,
				Level = level,
				Inside = true,
				Culture = options.Culture,
				Condition = options.Condition and options.Condition(i),
			}, SCALE, origin("Chest", Body.PlotOffset("Chest", Cave.Cell(SHAPE, entry[2], entry[3]), 1)), nil)
			put(handle, if BuildingConfig[entry[1]].Decor then "decor" else "houses", true)
		end
	end
	for id, plan in if options.Outside then OUTSIDE else {} do
		put(Deck.Build(id, SCALE, level, nil, origin(id, Body.DeckOffset(id, 1))), "outside", options.Night)
		for plot, kind in plan do
			put(
				BuildingModels.Build(
					kind,
					{ Variant = plot, Level = level },
					SCALE,
					origin(id, Body.PlotOffset(id, plot, 1)),
					nil
				),
				"outside",
				options.Night
			)
		end
	end
	return { parts = list, counts = counts }
end

local scenes = {
	new = scene({ Map = "new" }),
	home = scene({ Outside = true }),
	homeNight = scene({ Outside = true, Night = true }),
	homeMedium = scene({ Level = 3 }),
	homeLow = scene({ Level = 2 }),
	homeBlocks = scene({ Level = 1 }),
	tunnels = scene({ Map = "tunnels" }),
	hollow = scene({ Map = "hollow" }),
	hollowMedium = scene({ Map = "hollow", Level = 3 }),
	decor = scene({ Map = "decor" }),
	decorLow = scene({ Map = "decor", Level = 2 }),
	flood = scene({ Flood = 0.3 }),
	walking = scene({ Outside = true, Pose = Rig.Poses.Walk }),
	closing = scene({ Outside = true, Door = 0.5 }),
	fight = scene({ Outside = true, Door = 0, Pose = Rig.Poses.Run }),
}
for kind in Rig.Config.Kinds do
	scenes[kind] = scene({ Kind = kind, Outside = true })
	scenes[kind .. "Shut"] = scene({ Kind = kind, Door = 0 })
end

fs.writeDir(out)
fs.writeFile(out .. "/scenes.json", serde.encode("json", scenes))
local names = {}
for name in scenes do
	table.insert(names, name)
end
table.sort(names)
for _, name in names do
	local line = {}
	for key, count in scenes[name].counts do
		table.insert(line, `{key} {count}`)
	end
	table.sort(line)
	print(name, table.concat(line, ", "))
end
