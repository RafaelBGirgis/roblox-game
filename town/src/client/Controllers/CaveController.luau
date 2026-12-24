--!strict
-- The name other controllers know digging by. All brushes, in rock and on open land, are CityController's now.
local CityController = require(script.Parent.CityController)

local CaveController = {
	Priority = 41,
	Tool = CityController.Tool, -- the brush in use, nil when none is
}

return CaveController
