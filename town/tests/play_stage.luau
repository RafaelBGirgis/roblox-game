-- The stage that ui_play.luau plays on, for others: the real controllers on a golem of parts, a camera, fingers, a mouse
-- and keys. It is everything of that file up to where it begins to play.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local modules = {
	["@lune/process"] = require("@lune/process"),
	["@lune/roblox"] = require("@lune/roblox"),
	["@lune/task"] = require("@lune/task"),
	["./pictures"] = require("./pictures"),
	["./ui_stub"] = require("./ui_stub"),
	["./ui_state"] = require("./ui_state"),
}
local source = fs.readFile("tests/ui_play.luau")
local ends = assert(string.find(source, "\n-- Playing ---", 1, true), "ui_play.luau has no part called Playing")
return luau.load(
	string.sub(source, 1, ends)
		.. "\nreturn { Host = host, Camera = camera, Player = player, Renderer = renderer, Fire = fire, Frames = frames,"
		.. " Find = find, Press = press, Key = key, Pixel = pixel, Event = event, Input = input, Gui = gui,"
		.. " Preferred = preferred, City = City, Controllers = controllers, Enum = Enum, Services = services }",
	{
		debugName = "ui_play",
		environment = setmetatable({
			require = function(path)
				return modules[path] or error(`ui_play.luau asks for {path}: add it to play_stage.luau`)
			end,
		}, { __index = getfenv() }),
		injectGlobals = true,
	}
)()
