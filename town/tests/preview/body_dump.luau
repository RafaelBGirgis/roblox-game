-- Writes the golem's rest pose, rooms, decks and today's stones in body units, for tools that shape his body.
-- From the town folder: lune run tests/preview/body_dump.luau out.json
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")
local Rig = require("./golem_rig")
local Grid = Rig.Loader.Require("src/shared/Grid.luau")
local GridConfig = Rig.Loader.Require("src/shared/Config/GridConfig.luau")
local Golem = Rig.Golem

local function vec(v)
	return { v.X, v.Y, v.Z }
end
local function frame(cf)
	return { cf:GetComponents() }
end
local out = { Frames = {}, Poses = {}, Grids = {}, Shells = {}, Stones = {}, Joints = {} }
for name, pose in Rig.Poses do
	local limited = table.clone(pose)
	if name ~= "Sit" then
		for side, sign in { Left = -1, Right = 1 } do
			local shoulder = Golem.Limit("Shoulder", pose[side .. "Shoulder"] or roblox.CFrame.identity, sign)
			limited[side .. "Shoulder"] = shoulder
			limited[side .. "Elbow"] = Golem.LimitElbow(pose[side .. "Elbow"] or roblox.CFrame.identity, shoulder)
			limited[side .. "Hip"] = Golem.Limit("Hip", pose[side .. "Hip"] or roblox.CFrame.identity, sign)
		end
	end
	local frames = {}
	for part, at in Golem.Frames(limited) do
		frames[part] = frame(at)
	end
	out.Poses[name] = frames
end
for _, joint in Rig.Shape.Joints do
	out.Joints[joint.Part] = { Size = vec(joint.Size) }
end
for _, id in Grid.Ids do
	local config = Grid.Of(id)
	local entry = { Part = config.BodyPart, Kind = config.Kind, Faces = config.Faces }
	if config.Kind == "Cave" then
		local low, high = Grid.Room(id)
		entry.Low, entry.High = vec(low), vec(high)
	else
		entry.Steps = {}
		local long = if config.Shelf then config.Shelf.Rows else config.Rows
		for first = 1, config.Rows, long do
			local a = Grid.Place(id, Grid.Cell(id, 1, first))
			local b = Grid.Place(id, Grid.Cell(id, config.Columns, math.min(config.Rows, first + long - 1)))
			local half = GridConfig.Cell / 2
			table.insert(entry.Steps, {
				Low = { a.X - half, a.Y, math.min(a.Z, b.Z) - half },
				High = { b.X + half, a.Y, math.max(a.Z, b.Z) + half },
			})
		end
		entry.Round = config.Round == true
	end
	out.Grids[id] = entry
end
for id, shell in GridConfig.Shells do
	out.Shells[id] = { Low = vec(shell.Low), High = vec(shell.High) }
end
local model = Rig.Body(1, {})
Golem.Dress(model, 1, "Fieldstone", 7919)
for _, item in Rig.Solve(model, 100) do
	table.insert(out.Stones, {
		Name = item.Part.Name,
		On = item.Part:FindFirstChildOfClass("Weld").Part0.Name,
		At = frame(item.At),
		Size = vec(item.Part.Size),
	})
end
fs.writeFile(process.args[1], serde.encode("json", out))
print("written")
