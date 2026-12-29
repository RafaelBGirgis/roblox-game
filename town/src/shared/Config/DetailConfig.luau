--!strict
-- What DetailController leaves out of the picture: scenery that looks tiny from where the camera is (see OVERWORLD.md).
return {
	-- A part is left out when it looks smaller than this many degrees, by Ui/Settings.GetQuality():
	-- further away than its longest side / tan(degrees). Phones are one step lower.
	Degrees = { Auto = 1, High = 1, Medium = 1.5, Low = 2.2 } :: { [string]: number },
	TouchStep = { Auto = "Medium", High = "Medium", Medium = "Low", Low = "Low" } :: { [string]: string },
	-- Scenery with a longest side under this many studs casts no shadow, by level
	ShadowFrom = { High = 0, Medium = 30, Low = math.huge } :: { [string]: number },
	Hysteresis = 0.25, -- it goes this share further out than where it comes back, so nothing flickers
	-- Bigger things stay longer: from BigFrom studs on up to BigMore further out, all of it from BigTo studs on
	BigFrom = 6,
	BigTo = 40,
	BigMore = 0.5,

	-- Where the camera will be is looked at as well as where it is, so that things are there before a fast zoom shows them
	LeadSeconds = 0.6,
	LeadStuds = 160, -- at most this far ahead
	JumpStuds = 200, -- a camera that moves further than this in one frame was put there: nothing to foresee
	FastStuds = 60, -- studs a second from which on twice as much is looked at in one frame

	-- Every other one of these models is left out on Low and on touch devices
	Blades = {
		["WorldNature/Grass"] = true,
		["WorldNature/Tuft"] = true,
		["WorldRedSteps/DryGrass"] = true,
	} :: { [string]: boolean },

	-- Trees and boulders of which there are many: further from the camera than FarFrom studs for each stud of their longest side they
	-- wear the mesh of the set WorldFar, with a third to a half of the triangles (art/world/far.py reads this list)
	FarShapes = {
		["WorldNature/Oak"] = true,
		["WorldNature/Oak2"] = true,
		["WorldNature/Apple"] = true,
		["WorldNature/Birch"] = true,
		["WorldNature/Pine"] = true,
		["WorldNature/Boulder"] = true,
		["WorldFen/WillowOld"] = true,
		["WorldFen/WillowYoung"] = true,
		["WorldDowns/Poplar"] = true,
		["WorldRest/Yew"] = true,
		["WorldRedSteps/Cypress"] = true,
		["WorldRedSteps/Olive"] = true,
		["WorldShallows/SeaPine"] = true,
	} :: { [string]: boolean },
	FarFrom = { High = 26, Medium = 11, Low = 7 } :: { [string]: number },
	FarSlack = 1.15, -- and come back that much nearer, or they would flicker
	FarPerFrame = 60, -- looked at in one frame
	FarChanges = 3, -- changed in one frame

	-- Studs from a golem: all scenery within DressNear gets its mesh (his camera is up to 360 behind him), nothing beyond
	-- DressFar, which is how far streaming loads
	DressNear = 360,
	DressFar = 1024,

	CellStuds = 64, -- parts are grouped in squares of this size
	MoveStuds = 8, -- the camera moves this far before anything is looked at again
	PartsPerFrame = 300, -- parts looked at in one frame
	CellsPerFrame = 120, -- squares looked at in one frame (most need no look at their parts)

	-- Never left out
	Folders = { "Gathers", "Discoveries", "Deeds", "Realms" }, -- of workspace.Island, besides the regions' folders
	DeedsFolder = "Deeds", -- the folder of the deed that is going on is left alone
	SolidStuds = 12, -- parts with collision whose longest side is more than this
}
