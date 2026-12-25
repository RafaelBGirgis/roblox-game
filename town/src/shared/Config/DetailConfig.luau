--!strict
-- What DetailController leaves out of the picture: scenery that looks tiny from where the camera is (see OVERWORLD.md).
return {
	-- A part is left out when it looks smaller than this many degrees, by Ui/Settings.GetQuality():
	-- further away than its longest side / tan(degrees). Phones are one step lower.
	Degrees = { Auto = 1, High = 1, Medium = 1.5, Low = 2.2 } :: { [string]: number },
	TouchStep = { Auto = "Medium", High = "Medium", Medium = "Low", Low = "Low" } :: { [string]: string },
	Hysteresis = 0.12, -- it goes this share further out than where it comes back, so nothing flickers

	CellStuds = 64, -- parts are grouped in squares of this size
	MoveStuds = 8, -- the camera moves this far before anything is looked at again
	PartsPerFrame = 300, -- parts looked at in one frame
	CellsPerFrame = 120, -- squares looked at in one frame (most need no look at their parts)

	-- Never left out
	Folders = { "Gathers", "Discoveries", "Deeds" }, -- of workspace.Island, besides the regions' folders
	DeedsFolder = "Deeds", -- the folder of the deed that is going on is left alone
	SolidStuds = 12, -- parts with collision whose longest side is more than this
}
