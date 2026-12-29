-- Writes where Shared/GolemCliffs puts the pieces of cliff villages, for pictures (art/golem/render.py wants meshes: cliffs.py).
-- From the town folder: lune run tests/preview/cliff_dump.luau out.json Fieldstone 8
-- Every part has rock up to that level, and something on each ledge.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local Loader = require("../roblox_loader")
local Cliffs = Loader.Require("src/shared/Cliffs.luau")
local CliffConfig = Loader.Require("src/shared/Config/CliffConfig.luau")
local GolemCliffs = Loader.Require("src/shared/GolemCliffs.luau")

local file, kind, level = process.args[1], process.args[2] or "Fieldstone", tonumber(process.args[3] or "8") :: number
local ORDER = { "Homes", "Homes", "Garden", "Homes", "Quarry", "Homes", "Homes", "Garden" }
local levels, settled = {}, {}
for part in CliffConfig.LevelsPerLedge do
	levels[part] = level
	settled[part] = {}
	for index = 1, Cliffs.Open(part, level) do
		settled[part][index] = ORDER[index]
	end
end
local out = {}
for name, piece in GolemCliffs.Pieces(kind, levels, settled) do
	out[name] = {
		Set = piece.Set,
		Shape = piece.Shape,
		On = piece.On,
		At = { piece.At:GetComponents() },
		Size = { piece.Size.X, piece.Size.Y, piece.Size.Z },
	}
end
fs.writeFile(file, serde.encode("json", out))
