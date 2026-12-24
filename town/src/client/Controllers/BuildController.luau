--!strict
-- The name other controllers know building mode by (BattleController, the town book). CityController does the work.
local CityController = require(script.Parent.CityController)
local StageController = require(script.Parent.StageController)

local BuildController = {
	Priority = 41,
	Opened = CityController.Opened,
	Closed = CityController.Closed,
	Relaid = CityController.Relaid,
	IsOpen = CityController.IsOpen,
	Toggle = CityController.Toggle,
	GoInside = CityController.GoInside,
	Layout = CityController.Layout,
	Preview = StageController.Preview,
}

return BuildController
