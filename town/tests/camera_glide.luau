-- The camera on its way: from one part of the golem to another it swings around him without a jump, it moves back while
-- he grows, and all of it works on a host that is not the player's own character.
-- From the town folder: lune run tests/camera_glide.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Stub = require("./ui_stub")
local Play = require("./play_stage")
local Loader = Stub.Loader
local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local GridConfig = Loader.Require("src/shared/Config/GridConfig.luau")
local GolemShape = Loader.Require("src/shared/Config/GolemShape.luau")
local CityUiConfig = Loader.Require("src/shared/Config/CityUiConfig.luau")
local CityMath = Loader.Require("src/client/Ui/CityMath.luau")
local State = require("./ui_state")(Loader)
local City, frames, camera = Play.City, Play.Frames, Play.Camera

local passed, failed = 0, 0
local function check(ok, what)
	if ok then
		passed += 1
	else
		failed += 1
		print(`  failed: {what}`)
	end
end

-- A body whose parts are where they belong, `scale` big, at a place
local function shape(host, scale, at)
	local frame = { Root = at }
	for _, joint in GolemShape.Joints do
		frame[joint.Part] = frame[joint.Parent] * CFrame.new((joint.C0 - joint.C1) * scale)
		local part = host:FindFirstChild(joint.Part)
		if part then
			part.CFrame = frame[joint.Part]
		end
	end
	host:SetAttribute("BodyScale", scale)
end
-- Head and trunk, in body units from the middle: what the camera must not fly through
local function inside(place, scale, at)
	local seen = at:PointToObjectSpace(place) / scale
	return math.abs(seen.X) < 1 and seen.Y > -0.9 and seen.Y < 2.2 and math.abs(seen.Z) < 0.75
end

local HERE = CFrame.new(0, 10, 0)
shape(Play.Host, 4, HERE)
local town = State.Kingdom()
town.TownId = 1
Play.Fire("TownState", town)
frames(3)
City.GoOutside()
frames(90)
Play.Services.GuiService.ReducedMotionEnabled = false

-- Where the camera is after each frame
local seen = {}
local far = {} -- and how far from what it looks at
Play.Services.RunService:BindToRenderStep("Recorder", 1e6, function()
	table.insert(seen, camera.CFrame)
	table.insert(far, (camera.CFrame.Position - camera.Focus.Position).Magnitude)
end)

local function go(id)
	Stub.Tap(assert(Play.Find("KingdomBuild", "^/Figure$"), "no key for the golem"))
	Stub.Tap(assert(Play.Find("KingdomBuild", `/Map/{id}$`), `no key for {id}`))
end

-- From every part to every other
local ids = {}
for id, grid in GridConfig.Grids do
	if not grid.Pack then -- the shelves are on the golem cut open only (CityLayout.Cut)
		table.insert(ids, id)
	end
end
table.sort(ids)
local most, longest = 0, 0
for _, a in ids do
	for _, b in ids do
		if a == b then
			continue
		end
		if City.Grid() ~= a then
			go(a)
			frames(90)
		end
		local start = camera.CFrame
		go(b)
		local list, through = { start }, 0
		table.clear(seen)
		frames(75)
		for _, at in seen do
			table.insert(list, at)
			through += if inside(at.Position, 4, HERE) then 1 else 0
		end
		check(City.Grid() == b, `{b} is open after {a}`)
		local way, step, turn, tip = 0, 0, 0, 0
		for index = 2, #list do
			local moved = (list[index].Position - list[index - 1].Position).Magnitude
			way += moved
			step = math.max(step, moved)
			turn =
				math.max(turn, math.deg(math.acos(math.min(1, list[index].LookVector:Dot(list[index - 1].LookVector)))))
			tip = math.max(tip, math.abs(list[index].RightVector.Y))
		end
		most, longest = math.max(most, step), math.max(longest, way)
		check(way > 1, `{a} to {b}: it moves`)
		check(
			(list[2].Position - start.Position).Magnitude < math.max(1, way * 0.05),
			`{a} to {b}: it starts where it is, not {(list[2].Position - start.Position).Magnitude} studs from it`
		)
		check(step < math.max(1, way * 0.12), `{a} to {b}: at most {step} studs in a frame, on a way of {way}`)
		check(turn < 14, `{a} to {b}: turns {turn} degrees in a frame`)
		check(tip < 0.01, `{a} to {b}: the horizon stays level: {tip}`)
		check(through == 0, `{a} to {b}: {through} frames inside the golem`)
		check((list[#list].Position - list[#list - 1].Position).Magnitude < 0.02, `{a} to {b}: and it arrives`)
	end
end
print(`  from part to part: {most} studs in a frame at most, on ways up to {longest} studs`)

-- He grows under a camera that looks at a part of him
for _, id in { "LeftShoulder", "Crown", "Chest", "Skull" } do
	shape(Play.Host, 4, HERE)
	go(if id == "Crown" then "Chest" else "Crown")
	frames(5)
	go(id)
	frames(120)
	local before = far[#far]
	shape(Play.Host, 4.4, HERE)
	local last, largest = before, 0
	table.clear(far)
	frames(90)
	for frame, now in table.clone(far) do
		if frame == 1 then
			check(math.abs(now - before) < before * 0.045, `{id}: he grows, and the camera is not thrown back at once`)
		end
		check(now >= last - before * 0.02, `{id}: it only moves back`)
		largest = math.max(largest, math.abs(now - last))
		last = now
	end
	check(math.abs(last / before - 1.1) < 0.01, `{id}: in the end it is as much further away: {last / before}`)
	check(largest < before * 0.045, `{id}: without a jump: {largest} of {before}`)
end

-- Another body: not the player's own, without a HumanoidRootPart, far away
do
	shape(Play.Host, 4, HERE)
	frames(60)
	local stage = Stub.New("Model")
	stage.Name = "Stage"
	for _, part in Play.Host:GetChildren() do
		if part.ClassName == "Part" and part.Name ~= "HumanoidRootPart" then
			local copy = Stub.New("Part")
			copy.Name, copy.Parent = part.Name, stage
		end
	end
	local THERE = CFrame.new(900, 300, -700) * CFrame.Angles(0, math.rad(70), 0)
	shape(stage, 9, THERE)
	-- The stand-in for Roblox takes only real parts here
	Stub.Data[stage].Values.PrimaryPart = stage:FindFirstChild("UpperTorso")
	local store = Play.Controllers.TownStore
	local own = store.MyHost
	store.MyHost = function()
		return stage
	end
	for _, id in { "LeftShoulder", "LeftArm", "Crown", "Chest" } do
		go(if id == "Chest" then "Crown" else "Chest")
		frames(3)
		go(id)
		frames(90)
		local middle = CityMath.Middle(id)
		local place = CityMath.Base(stage, id, 9) * (middle * 9)
		local away = (camera.CFrame.Position - place).Magnitude / 9
		check(away < 4, `{id} of another body is looked at, from {away} body units`)
		local focus = camera.Focus.Position
		check((focus - place).Magnitude < 9, `{id} of another body: a place on it is looked at`)
		local there = camera.CFrame:PointToObjectSpace(focus)
		check(there.Z < 0 and math.abs(there.X / there.Z) < 0.5, `{id} of another body is before the camera: {there}`)
	end
	City.Toggle()
	frames(60)
	check(not City.IsOpen(), "the view closes")
	check(
		(camera.CFrame.Position - HERE.Position).Magnitude < 100,
		`and the camera is back with the player: {camera.CFrame.Position}`
	)
	store.MyHost = own
end
check(CityUiConfig.SwingSeconds > 0.3, "it takes its time")

print(`Glide: {passed} checks passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
