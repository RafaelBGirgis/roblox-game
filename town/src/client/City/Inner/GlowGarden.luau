--!strict
local InnerTypes = require(script.Parent.InnerTypes)
local Kit = require(script.Parent.Parent.Parent.Town.Kit)

local function draw(_b: Kit.Sketch, _room: InnerTypes.Room) end

return table.freeze({ Draw = draw }) :: InnerTypes.Place
