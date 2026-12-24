-- Pictures of the caves: writes scenes for page.html, drawn by cave.mjs.
--   lune run tests/preview/cave.luau /tmp/cave-preview
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local Rig = require("./golem_rig")

local CFrame, Vector3, Color3 = roblox.CFrame, roblox.Vector3, roblox.Color3
local Loader, Golem = Rig.Loader, Rig.Golem
local out = process.args[1] or "/tmp/cave-preview"
local Body = Loader.Require("src/shared/Body.luau")
local Cave = Loader.Require("src/shared/Cave.luau")
local Kit = Loader.Require("src/client/Town/Kit.luau")
local Deck = Loader.Require("src/client/Town/Deck.luau")
local BuildingModels = Loader.Require("src/client/Town/BuildingModels.luau")
local CaveRock = Loader.Require("src/client/Town/CaveRock.luau")

-- Top row first; "." is dug
local MAPS = {
	full = {
		{
			"############",
			"###......###",
			"#..........#",
			"#..........#",
			"#..........#",
			"###.####.###",
			"##..##.....#",
			"#...##.....#",
			"#....#.....#",
			"#.#.....####",
			"#.........##",
			"#.........##",
		},
		{
			{ "Hut", 3, 8 },
			{ "Burrow", 10, 8 },
			{ "HeartForge", 9, 4 },
			{ "MushroomCellar", 9, 1 },
			{ "DripWell", 3, 1 },
		},
	},
	new = {
		{
			"############",
			"####....####",
			"###......###",
			"###......###",
			"####....####",
			"############",
			"############",
			"############",
			"############",
			"############",
			"############",
			"############",
		},
		{},
	},
}

local function write(list, part, at)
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
	})
end

local scenes = {}
for name, map in MAPS do
	for id, kind in Rig.Config.Kinds do
		if name == "new" and id ~= "Fieldstone" then
			continue
		end
		local list, scale = {}, 4
		local model = Rig.Body(scale, Rig.Poses.Idle, CFrame.new(0, -15.3 + 3 * scale, 0))
		Golem.Dress(model, scale, id, 7)
		for _, item in Rig.Solve(model, 125) do
			local at, inDoor = item.Part, false
			while at do
				inDoor = inDoor or string.find(at.Name, "ChestDoor") ~= nil
				at = at.Parent
			end
			if not inDoor and item.Part.Transparency < 1 then
				write(list, item.Part, item.At)
			end
		end
		local dug = {}
		for row = 12, 1, -1 do
			for c in string.gmatch(map[1][row], ".") do
				table.insert(dug, if c == "." then "1" else "0")
			end
		end
		local torso = Body.Part(model, "Chest").CFrame
		local place = (torso.Rotation + torso.Position / scale) * Body.DeckOffset("Chest", 1)
		local b = Kit.Sketch()
		CaveRock.Draw(b, "Chest", table.concat(dug), {
			Stone = kind.Stone, Dark = kind.Dark, Accent = kind.Accent, Glow = kind.Glow, TownId = 7,
		})
		-- Broken rock around the opening
		local n = 0
		for i = 0, 30 do
			local t = i / 31 * 4
			local side, f = t // 1, t % 1
			local x = if side == 0 then -0.97 + f * 1.94 elseif side == 1 then 0.97 elseif side == 2 then 0.97 - f * 1.94 else -0.97
			local y = if side == 0 then -0.03 elseif side == 1 then f * 1.9 elseif side == 2 then 1.9 else 1.9 - f * 1.9
			n += 11
			local s = 0.2 + Kit.Hash(n) * 0.13
			b:Block(s * 1.2, s, 0.3, Kit.At(x, y, -0.7, Kit.Hash(n + 1) * 40 - 20, Kit.Hash(n + 2) * 40 - 20, Kit.Hash(n + 3) * 80 - 40),
				kind.Stone:Lerp(kind.Dark, Kit.Hash(n + 4) * 0.5), { Level = 1 })
		end
		local count = #b.Specs
		for _, item in Kit.Build(b, "Rock", scale, place, nil).Items do
			write(list, item.Part, item.Part.CFrame)
		end
		for _, entry in map[2] do
			local plot = (entry[3] - 1) * 12 + entry[2]
			local at = (torso.Rotation + torso.Position / scale) * Body.PlotOffset("Chest", plot, 1)
			for _, item in BuildingModels.Build(entry[1], { Variant = plot, Level = 4, Inside = true }, scale, at, nil).Items do
				write(list, item.Part, item.Part.CFrame)
			end
		end
		for _, id2 in { "LeftShoulder", "RightShoulder", "Head" } do
			if name == "full" then
				local part = Body.Part(model, id2).CFrame
				for _, item in Deck.Build(id2, scale, 4, nil, (part.Rotation + part.Position / scale) * Body.DeckOffset(id2, 1)).Items do
					write(list, item.Part, item.Part.CFrame)
				end
			end
		end
		print(name, id, count, "rock parts")
		scenes[name .. id] = { parts = list }
	end
end
fs.writeFile(out .. "/scenes.json", serde.encode("json", scenes))
