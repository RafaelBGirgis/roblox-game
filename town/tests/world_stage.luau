-- Builds the whole overworld outside Roblox: the parts of World/*, and Terrain as a stand-in that keeps its voxels.
local roblox = require("@lune/roblox")
local Loader = require("./roblox_loader")

local Stage = {}

-- { Root, Voxels = { [x * 100000 + z] = { Bottom, Channels } }, Water = number of blocks }
function Stage.Build(only: { [string]: boolean }?, ground: boolean?)
	local world = { Root = roblox.Instance.new("Folder"), Squares = {}, Blocks = 0 }
	local RegionConfig = Loader.Require("src/shared/Config/RegionConfig.luau")
	local WorldConfig = Loader.Require("src/shared/Config/WorldConfig.luau")
	local Kit = Loader.Require("src/server/World/Kit.luau")
	local terrain = {
		SetMaterialColor = function() end,
		FillBlock = function()
			world.Blocks += 1
		end,
		WriteVoxelChannels = function(_, region, _, channels)
			table.insert(world.Squares, { Region = region, Channels = channels })
		end,
	}
	if ground then
		local Ground = Loader.Require("src/server/World/Ground.luau")
		Ground.Finish(terrain, Ground.Build(world.Root, terrain))
	end
	local builders = {}
	for id, region in RegionConfig.Regions do
		local module = Loader.Require(`src/server/World/Regions/{id}.luau`)
		if only == nil or only[id] then
			module.Build(Kit.Folder(world.Root, id), Kit.Dice(7 + region.Order))
			Loader.Require("src/server/World/Outcrops.luau")
				.Build(world.Root:FindFirstChild(id), id, Kit.Dice(507 + region.Order))
		end
		for place, build in module.Discoveries do
			builders[place] = build
		end
	end
	local gathers = Kit.Folder(world.Root, "Gathers")
	for index, gather in WorldConfig.Gathers do
		Loader.Require(`src/server/World/Gather/{gather.Good}.luau`)(
			Kit.Folder(gathers, gather.Good),
			gather.At,
			Kit.Dice(107 + index)
		)
	end
	Loader.Require("src/server/World/Discoveries.luau").Build(world.Root, builders)
	local deeds = Kit.Folder(world.Root, "Deeds")
	local DeedConfig = Loader.Require("src/shared/Config/DeedConfig.luau")
	for index, deed in DeedConfig.List do
		local module = Loader.Require(`src/server/World/Deeds/{DeedConfig.RegionOf[deed.Id]}.luau`)
		module[deed.Id](Kit.Folder(deeds, deed.Id), deed, Kit.Dice(507 + index))
	end
	Loader.Require("src/server/World/Moss.luau").Build(world.Root)
	Loader.Require("src/server/World/DeepDoor.luau").Build(world.Root)
	Loader.Require("src/server/World/Realms.luau").Build(Kit.Folder(world.Root, "Realms"))
	return world
end

return Stage
