-- Checks that the land of GridConfig fits the golem's body: every kind, several seeds, the poses of Roblox's animations as
-- the client limits them. Run from the town folder: lune run tests/grid_fit.luau
--   * no stone is in a cave's room or before its opening, once the golem has opened as GridConfig.Shells says
--   * the rock around each room is as big as the limb, and walls are left on all sides
--   * decks lie on the body, and no stone stands on their ground or in the lowest rows of its houses
--   * no two districts share a place, and ways are short
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Rig = require("./preview/golem_rig")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local Grid = Rig.Loader.Require("src/shared/Grid.luau")
local GridConfig = Rig.Loader.Require("src/shared/Config/GridConfig.luau")
local Golem = Rig.Golem
local v = Vector3.new
local CELL = GridConfig.Cell
local ROOFS = 3 * CELL -- the height of most houses

-- How far a stone may reach into a room; it stays in the edge cells
local DEEP = { Rest = 0.03, Idle = 0.03, Sit = 0.03 }
local DEEP_MOVING = 0.05
local DEEP_KNEE = 0.075 -- the corner of a seated golem's shin against his chest: less than a cell
local DEEP_DECK = 0.05
Rig.Shape.Door.Low = GridConfig.DoorLow

local failures = 0
local function check(name, ok, detail)
	if not ok then
		failures += 1
	end
	print(`{if ok then "PASS" else "FAIL"}  {name}  ({detail})`)
end

local function isInside(shape, at): boolean -- at: -0.5..0.5
	if shape == "Cylinder" then
		return at.Y * at.Y + at.Z * at.Z <= 0.25
	elseif shape == "Ball" or shape == "Blob" then
		return at.X * at.X + at.Y * at.Y + at.Z * at.Z <= 0.25
	end
	return true
end

local function shapeOf(part): string
	return if part:FindFirstChildOfClass("SpecialMesh")
		then "Blob"
		elseif part.ClassName == "Part" then part.Shape.Name
		else "Wedge"
end

local STEPS = 8
-- How deep a stone reaches into a box, both seen from the same body part
local function depthIn(low, high, frame, part): number
	local middle, half = (low + high) / 2, (high - low) / 2
	if (frame.Position - middle).Magnitude > half.Magnitude + part.Size.Magnitude / 2 then
		return 0
	end
	local shape = shapeOf(part)
	local deepest = 0
	for x = 0, STEPS do
		for y = 0, STEPS do
			for z = 0, STEPS do
				local at = v(x / STEPS - 0.5, y / STEPS - 0.5, z / STEPS - 0.5)
				if isInside(shape, at) then
					local off = frame * (at * part.Size) - middle
					deepest = math.max(
						deepest,
						math.min(half.X - math.abs(off.X), half.Y - math.abs(off.Y), half.Z - math.abs(off.Z))
					)
				end
			end
		end
	end
	return deepest
end

local function limited(pose)
	local result = table.clone(pose)
	for side, sign in { Left = -1, Right = 1 } do
		local shoulder = Golem.Limit("Shoulder", pose[side .. "Shoulder"] or CFrame.identity, sign)
		result[side .. "Shoulder"] = shoulder
		result[side .. "Elbow"] = Golem.LimitElbow(pose[side .. "Elbow"] or CFrame.identity, shoulder)
		result[side .. "Hip"] = Golem.Limit("Hip", pose[side .. "Hip"] or CFrame.identity, sign)
	end
	return result
end

-- Opens every cave: hides and moves stones. Returns the bounds of each limb's own stones as they were.
local function openAll(model, kind)
	local limbs = {}
	for id, shell in GridConfig.Shells do
		local holder = model:FindFirstChild(Grid.Of(id).BodyPart)
		local left = string.sub(id, 1, 4) == "Left"
		local low, high = v(9, 9, 9), v(-9, -9, -9)
		for _, part in model.Golem:GetChildren() do
			local weld = part:FindFirstChild("Hold")
			if weld and weld.Part0 == holder then
				local half = part.Size / 2
				if part.CastShadow then
					for i = 0, 7 do
						local corner = weld.C0
							* v(
								if i % 2 == 0 then half.X else -half.X,
								if i % 4 < 2 then half.Y else -half.Y,
								if i < 4 then half.Z else -half.Z
							)
						low, high = low:Min(corner), high:Max(corner)
					end
				end
				if Grid.Hides(id, weld.C0, part.Size) then
					part.Transparency = 1
					for _, piece in Grid.Cut(id, weld.C0, part.Size, shapeOf(part)) do
						local left = roblox.Instance.new("Part")
						left.Name = "Cut"
						left.Size = piece.Size
						local hold = roblox.Instance.new("Weld")
						hold.C0, hold.Part0 = piece.At, holder
						hold.Parent = left
						left.Parent = model
					end
				end
			end
		end
		limbs[id] = { Low = low, High = high }
		for _, move in shell.Moves do
			if move.Kind and move.Kind ~= kind then
				continue
			end
			local on = if left then string.gsub(move.On, "Right", "Left") else move.On
			local found = false
			local suffix = if move.On == "UpperTorso" then "" elseif left then "Left" else "Right"
			local mirror = if suffix == "Left" then -1 else 1
			for _, part in model.Golem:GetChildren() do
				local weld = part:FindFirstChild("Hold")
				if part.Name ~= move.Name .. suffix or weld.Part0.Name ~= on then
					continue
				elseif move.From and (weld.C0.Position - move.From).Magnitude > 0.01 then
					continue
				end
				found = true
				if move.Size then
					part.Size = move.Size
					weld.C0 = CFrame.new(v(move.At.X * mirror, move.At.Y, move.At.Z)) * weld.C0.Rotation
				else
					part.Transparency = 1
				end
			end
			if not found then
				check(`{kind}: {move.Name} of {id} exists`, false, "not found")
			end
		end
	end
	return limbs
end

-- The ground of a deck, step by step, `up` body units high
local function steps(id, up)
	local config = Grid.Of(id)
	local boxes = {}
	local long = if config.Shelf then config.Shelf.Rows else config.Rows
	for first = 1, config.Rows, long do
		local a = Grid.Place(id, Grid.Cell(id, 1, first))
		local b = Grid.Place(id, Grid.Cell(id, config.Columns, math.min(config.Rows, first + long - 1)))
		local edge = if config.Round then 0.15 else 0 -- corners without ground
		table.insert(boxes, {
			Low = v(a.X - CELL / 2 + edge, a.Y, a.Z - CELL / 2 + edge),
			High = v(b.X + CELL / 2 - edge, a.Y + up, b.Z + CELL / 2 - edge),
		})
	end
	-- On a mountain the same over every terrace: the cells that lie at least that high, four rows together, as wide as
	-- the widest of them
	local mountain = GridConfig.Mountains[id]
	for tier, step in (if mountain then mountain.Tiers else {}) :: { any } do
		for bottom = 1, config.Rows, 4 do
			local first, last, low, high
			for row = bottom, math.min(config.Rows, bottom + 3) do
				for column = 1, config.Columns do
					if Grid.Tier(id, Grid.Cell(id, column, row)) >= tier then
						first, last = math.min(first or column, column), math.max(last or column, column)
						low, high = low or row, row
					end
				end
			end
			if first then
				local a = Grid.Place(id, Grid.Cell(id, first, low))
				local b = Grid.Place(id, Grid.Cell(id, last, high))
				table.insert(boxes, {
					Low = v(a.X - CELL / 2, config.Center.Y + step.Up, a.Z - CELL / 2),
					High = v(b.X + CELL / 2, config.Center.Y + step.Up + up, b.Z + CELL / 2),
				})
			end
		end
	end
	return boxes
end

-- Walls and size --------------------------------------------------------------------------------------------------

for id, shell in GridConfig.Shells do
	local low, high = Grid.Room(id)
	local back = Grid.Of(id).Faces == "Back"
	local a, b = low - shell.Low, shell.High - high
	local least = math.min(a.X, b.X, a.Y, b.Y, if back then a.Z else b.Z)
	check(`{id}: rock on every side`, least >= 0.035, string.format("%.3f at least", least))
	local open = if back then b.Z else a.Z
	check(`{id}: opens at the surface`, open >= 0 and open < 0.05, string.format("%.3f", open))
	check(
		`{id}: room for 5 x 3 and people before it`,
		high.X - low.X >= 7 * CELL and high.Y - low.Y >= 5 * CELL and high.Z - low.Z >= 4 * CELL,
		`{Grid.Of(id).Columns} x {Grid.Of(id).Rows}`
	)
end

-- Every kind in every pose --------------------------------------------------------------------------------------

for kind in Rig.Config.Kinds do
	local trouble, worst = {}, 0
	local hidden, stickOut, shy = {}, 0, 0
	local pokes = {}
	local cuts, backs = 0, 9
	for name, pose in Rig.Poses do
		for seed = 1, 2 do
			local model = Rig.Body(1, if name == "Sit" then pose else limited(pose))
			Golem.Dress(model, 1, kind, seed * 7919)
			local limbs = openAll(model, kind)
			for id, limb in limbs do
				local shell = GridConfig.Shells[id]
				local out = math.max(
					limb.Low.X - shell.Low.X,
					shell.High.X - limb.High.X,
					if Grid.Of(id).Faces == "Back" then shell.High.Z - limb.High.Z else limb.Low.Z - shell.Low.Z
				)
				if out > stickOut then
					stickOut = out
				end
				shy = math.max(shy, shell.Low.X - limb.Low.X)
			end
			for _, part in model.Golem:GetChildren() do
				if part.Transparency == 1 then
					hidden[`{string.gsub(string.gsub(part.Name, "Left$", ""), "Right$", "")}`] = true
				end
			end
			local items = Rig.Solve(model, 100)
			if name == "Rest" then
				-- Something must stay behind eyes and mouth, and at the back of each limb
				for id in GridConfig.Shells do
					local holder = model:FindFirstChild(Grid.Of(id).BodyPart)
					local side = if Grid.Of(id).Faces == "Back" then -1 else 1
					local far = 0
					for _, item in items do
						if item.Part.Name == "Cut" and item.Part:FindFirstChildOfClass("Weld").Part0 == holder then
							cuts += 1
							far = math.max(far, side * (item.At * (v(0, 0, side / 2) * item.Part.Size)).Z)
						end
					end
					backs = math.min(backs, far)
				end
			end
			for _, id in Grid.Ids do
				local config = Grid.Of(id)
				local holder = model:FindFirstChild(config.BodyPart)
				local boxes
				if config.Kind == "Deck" then
					boxes = steps(id, ROOFS)
				else
					local low, high = Grid.Room(id)
					boxes = { { Low = low, High = high } }
					if name == "Rest" and id ~= "Chest" then
						local ahead = v(0, 0, 0.4)
						table.insert(
							boxes,
							if config.Faces == "Back"
								then { Low = v(low.X, low.Y, high.Z), High = high + ahead }
								else { Low = low - ahead, High = v(high.X, high.Y, low.Z) }
						)
					end
				end
				for _, box in boxes do
					for _, item in items do
						if item.Part.Name == "Heart" then
							continue
						end
						local deep = depthIn(box.Low, box.High, holder.CFrame:ToObjectSpace(item.At), item.Part)
						local on = item.Part:FindFirstChildOfClass("Weld").Part0.Name
						local most = DEEP[name] or DEEP_MOVING
						if config.Kind == "Deck" then
							most = DEEP_DECK
						elseif name == "Sit" and string.find(id, "Leg") and on == "UpperTorso" then
							most = DEEP_KNEE
						end
						if deep > most then
							local key = `{item.Part.Name} on {on} in {id}`
							if trouble[key] == nil or deep > trouble[key].Deep then
								trouble[key] = { Deep = deep, Pose = name }
							end
						elseif deep > worst then
							worst = deep
						end
					end
				end
			end
		end
	end
	for key, what in trouble do
		table.insert(pokes, string.format("%s %.2f (%s)", key, what.Deep, what.Pose))
	end
	table.sort(pokes)
	local names = {}
	for name in hidden do
		table.insert(names, name)
	end
	table.sort(names)
	check(
		`{kind}: rooms and decks are free`,
		#pokes == 0,
		if #pokes > 0 then table.concat(pokes, "; ") else string.format("%.3f at most", worst)
	)
	check(
		`{kind}: the other side stays`,
		backs > 0.42,
		string.format("%.2f from the middle, %d pieces", backs, cuts / 2)
	)
	check(
		`{kind}: rock no bigger than the limb`,
		stickOut < 0.06,
		string.format("%.3f out, stones up to %.3f wider; hidden: %s", stickOut, shy, table.concat(names, " "))
	)
end

-- Decks lie on the body -------------------------------------------------------------------------------------------

for _, id in Grid.Ids do
	if Grid.Of(id).Kind == "Deck" then
		local most, least = 0, 9
		for kind in Rig.Config.Kinds do
			local model = Rig.Body(1, {})
			Golem.Dress(model, 1, kind, 1)
			local box = steps(id, 0)[1]
			local holder = model:FindFirstChild(Grid.Of(id).BodyPart)
			-- The highest stone under the ground, or for the back the nearest stone before it
			local top = -9
			for _, item in Rig.Solve(model, 0) do
				local frame, half = holder.CFrame:ToObjectSpace(item.At), item.Part.Size / 2
				for x = -4, 4 do
					for z = -4, 4 do
						for y = -1, 1, 2 do
							local at = frame * v(half.X * x / 4, half.Y * y, half.Z * z / 4)
							if id == "Back" then
								if at.Y > box.Low.Y - 0.6 and at.Y < box.Low.Y and math.abs(at.X) < 0.9 then
									top = math.max(top, at.Z)
								end
							elseif
								at.X > box.Low.X
								and at.X < box.High.X
								and at.Z > box.Low.Z
								and at.Z < box.High.Z
								and at.Y < box.Low.Y + 0.02
							then
								top = math.max(top, at.Y)
							end
						end
					end
				end
			end
			local gap = (if id == "Back" then box.Low.Z else box.Low.Y) - top
			most, least = math.max(most, gap), math.min(least, gap)
		end
		check(
			`{id}: lies on the body`,
			least > -0.13 and most < 0.2,
			string.format("%.3f to %.3f of earth", least, most)
		)
	end
end

-- Districts keep clear of each other ------------------------------------------------------------------------------

for name, pose in { Rest = {}, Sit = Rig.Poses.Sit } do
	local frames = Golem.Frames(pose)
	local all = {}
	for _, id in Grid.Ids do
		local boxes
		if Grid.Of(id).Kind == "Cave" then
			local low, high = Grid.Room(id)
			boxes = { { Low = low, High = high } }
		else
			boxes = steps(id, ROOFS)
		end
		for _, box in boxes do
			table.insert(all, { Id = id, Box = box, Frame = frames[Grid.Of(id).BodyPart] })
		end
	end
	local clash = {}
	for _, a in all do
		for _, b in all do
			-- Only boxes that can touch: a mountain has many
			local apart = (a.Frame * ((a.Box.Low + a.Box.High) / 2) - b.Frame * ((b.Box.Low + b.Box.High) / 2)).Magnitude
			local reach = ((a.Box.High - a.Box.Low).Magnitude + (b.Box.High - b.Box.Low).Magnitude) / 2
			if a.Id ~= b.Id and apart <= reach then
				local low, high = a.Box.Low, a.Box.High
				for x = 0, 8 do
					for y = 0, 8 do
						for z = 0, 8 do
							local at =
								b.Frame:PointToObjectSpace(a.Frame * (low + (high - low) * v(x / 8, y / 8, z / 8)))
							local l, h = b.Box.Low + v(0.01, 0.01, 0.01), b.Box.High - v(0.01, 0.01, 0.01)
							if
								at.X > l.X
								and at.X < h.X
								and at.Y > l.Y
								and at.Y < h.Y
								and at.Z > l.Z
								and at.Z < h.Z
							then
								clash[`{a.Id} and {b.Id}`] = true
							end
						end
					end
				end
			end
		end
	end
	local list = {}
	for pair in clash do
		table.insert(list, pair)
	end
	check(`{name}: districts apart`, #list == 0, `{#all} boxes; {table.concat(list, ", ")}`)
end

-- Hills are balls that reach under the ground of their deck: none may come out in a cave's room
for name, pose in { Rest = {}, Sit = Rig.Poses.Sit } do
	local frames = Golem.Frames(pose)
	local pokes, nearest, mounds = {}, math.huge, 0
	for id in GridConfig.Hills do
		local config = Grid.Of(id)
		local frame = frames[config.BodyPart]
		for index, mound in Grid.Mounds(id) do
			mounds += 1
			-- Its middle: the flat ground under the cell it lies in, and how far it is from that cell's middle
			local column = math.clamp(math.round(mound.Column), 1, config.Columns)
			local row = math.clamp(math.round(mound.Row), 1, config.Rows)
			local ground = Grid.Place(id, Grid.Cell(id, column, row)) - v(0, Grid.Rise(id, column, row), 0)
			local middle = ground + v((mound.Column - column) * CELL, mound.Middle, (mound.Row - row) * CELL)
			for _, cave in Grid.Ids do
				if Grid.Of(cave).Kind ~= "Cave" then
					continue
				end
				local low, high = Grid.Room(cave)
				local other = frames[Grid.Of(cave).BodyPart]
				local deepest = -math.huge -- how far inside the room the ball comes, less than 0: stays out
				local apart = (other:PointToObjectSpace(frame * middle) - (low + high) / 2).Magnitude
				if apart > mound.Size.Magnitude / 2 + (high - low).Magnitude / 2 + 0.5 then
					continue -- nowhere near
				end
				for x = -12, 12 do
					for y = -12, 12 do
						for z = -12, 12 do
							local at = v(x / 12, y / 12, z / 12)
							if at.Magnitude <= 1 then
								local point = other:PointToObjectSpace(frame * (middle + at * mound.Size / 2))
								local inside = math.min(
									point.X - low.X,
									high.X - point.X,
									point.Y - low.Y,
									high.Y - point.Y,
									point.Z - low.Z,
									high.Z - point.Z
								)
								deepest = math.max(deepest, inside)
							end
						end
					end
				end
				nearest = math.min(nearest, -deepest)
				if deepest > 0 then
					table.insert(pokes, string.format("%s hill %d in %s by %.3f", id, index, cave, deepest))
				end
			end
		end
	end
	check(
		`{name}: hills stay out of the caves`,
		#pokes == 0 and mounds > 0,
		if #pokes > 0 then table.concat(pokes, "; ") else string.format("%d hills, %.3f away at least", mounds, nearest)
	)
end

local rest = Golem.Frames()
for _, way in GridConfig.Ways do
	local a = rest[Grid.Of(way.A).BodyPart] * Grid.Place(way.A, Grid.Cell(way.A, way.ColumnA, way.RowA))
	local b = rest[Grid.Of(way.B).BodyPart] * Grid.Place(way.B, Grid.Cell(way.B, way.ColumnB, way.RowB))
	local far = (a - b).Magnitude
	check(`way {way.A} to {way.B}`, far < 2.1, string.format("%.2f body units", far))
end

-- Places in the world -----------------------------------------------------------------------------------------------

local stand = CFrame.new(30, 12, -7) * CFrame.Angles(0.1, 0.8, 0)
local host = Rig.Body(4, {}, stand)
host:SetAttribute("BodyScale", 4)
local bent = Golem.Frames({ LeftElbow = CFrame.Angles(0.28, 0, 0), RightElbow = CFrame.Angles(0.28, 0, 0) })
local rival = roblox.Instance.new("Model")
rival:SetAttribute("BodyScale", 4)
for _, limb in { "LeftArm", "RightArm", "LeftLeg", "RightLeg" } do
	local part = roblox.Instance.new("Part")
	part.Name = limb
	part.CFrame = stand * CFrame.new(Golem.LimbCenter(limb) * 4)
	part.Parent = rival
end
local wrong, tried = 0, 0
for _, id in Grid.Ids do
	local part = Grid.Of(id).BodyPart
	for _, cell in { 1, Grid.Count(id) } do
		for turn = 0, 3 do
			local look = Grid.Look(host, id, cell, turn)
			local at = stand * (rest[part].Rotation + rest[part].Position * 4) * (Grid.Place(id, cell) * 4)
			local facing = stand:VectorToWorldSpace(Grid.Facing(id, turn))
			tried += 1
			if look == nil or (look.Position - at).Magnitude > 1e-3 or (look.LookVector - facing).Magnitude > 1e-3 then
				wrong += 1
			end
			if string.find(id, "Arm") or string.find(id, "Leg") then
				local frame = stand * (bent[part].Rotation + bent[part].Position * 4)
				local other = Grid.Look(rival, id, cell, turn)
				if other == nil or (other.Position - frame * (Grid.Place(id, cell) * 4)).Magnitude > 1e-3 then
					wrong += 1
				end
			end
		end
	end
end
check(
	"Look finds every cell, also on rivals",
	wrong == 0 and Grid.Look(rival, "Crown", 5) == nil,
	`{wrong} of {tried} wrong`
)

print(if failures == 0 then "GRID FIT: all fine" else `GRID FIT: {failures} failed`)
process.exit(if failures == 0 then 0 else 1)
