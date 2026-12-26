-- Bridges and stairs on Old Moss without Roblox Studio: they are drawn between their ends in few parts, a bridge follows
-- the head, people walk over all of them in plain sight without a jump, and nothing is left behind.
-- Run from the town folder: lune run tests/link_walk.luau
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Rig = require("./preview/golem_rig")

local Loader = Rig.Loader
local CFrame, Vector3, Instance = roblox.CFrame, roblox.Vector3, roblox.Instance
local SCALE = 5

local failed, passed = 0, 0
local function check(name, ok, detail)
	if ok then
		passed += 1
	else
		failed += 1
	end
	print(`{if ok then "PASS" else "FAIL"}  {name}  ({detail or ""})`)
end

local clock = 100
Loader.Environment.os = setmetatable({
	clock = function()
		return clock
	end,
}, { __index = os })
local camera = { CFrame = CFrame.new() }
Loader.Environment.workspace = {
	BulkMoveTo = function(_, parts, places)
		for index, part in parts do
			part.CFrame = places[index]
		end
	end,
	GetAttribute = function() end,
	CurrentCamera = camera,
}
local real = Loader.Environment.game.GetService
Loader.Environment.game = {
	GetService = function(self, name)
		return if name == "Players" then { LocalPlayer = { UserId = 7 } } else real(self, name)
	end,
}
math.randomseed(5)
Loader.Environment.Random = {
	new = function()
		return {
			NextNumber = function(_, a, b)
				return if a then a + math.random() * (b - a) else math.random()
			end,
			NextInteger = function(_, a, b)
				return math.random(a, b)
			end,
		}
	end,
}

local Grid = Loader.Require("src/shared/Grid.luau")
local LinkConfig = Loader.Require("src/shared/Config/LinkConfig.luau")
local People = Loader.Require("src/shared/Config/CityPeopleConfig.luau")
local CityPeople = Loader.Require("src/client/City/CityPeople.luau")
local Links = Loader.Require("src/client/City/Links.luau")
local LandStyle = Loader.Require("src/shared/Config/LandStyle.luau")
local moss = Loader.Require("src/shared/Sim/KingdomMaker.luau").OldMoss(7, "Old Moss", 5)

local host = Rig.Body(SCALE, Rig.Poses.Idle, CFrame.new())
host:SetAttribute("BodyScale", SCALE)
host:SetAttribute("ChestDoor", 0)
host.UpperTorso.AssemblyLinearVelocity = Vector3.zero

-- What is drawn ------------------------------------------------------------------------------------------------------
local function carrier(id)
	return host:FindFirstChild(Grid.Of(id).BodyPart)
end
local folder = Instance.new("Folder")
local set = {}
local total = 0
for _, config in LinkConfig.Links do
	total += if config.Look == "Gate" then 0 else 1 -- doors in the rock are part of the land
end
for detail = 0, 3 do
	for level = 1, #LinkConfig.Levels do
		local built = {}
		for link in LinkConfig.Links do
			built[link] = level
		end
		local calls = 0
		while Links.Update(set, built, detail, SCALE, folder, carrier) do
			calls += 1
			assert(calls <= total, "it never ends")
		end
		local most = ({ [0] = 24, 140, 270, 600 })[detail] -- with the steps to nine shelves
		check(
			`level {level} at detail {detail}`,
			Links.Count(set) <= most and calls == total,
			`{Links.Count(set)} parts`
		)
	end
end

-- The head nods: every bridge to it still ends where people step off
local function gaps()
	local worst = 0
	for link, drawn in set do
		local _, b = Grid.LinkEnds(link)
		local goal = carrier(b.Grid).CFrame * (Grid.Place(b.Grid, b.Cell) * SCALE)
		-- Its last plank or step is the one nearest to the goal
		local nearest = math.huge
		for _, item in drawn.Handle.Items do
			local at = drawn.Handle.Root.Weld.Part0.CFrame
				* drawn.Handle.Root.Weld.C0
				* (if item == drawn.Handle.Root then CFrame.new() else item.Weld.C0)
			nearest = math.min(nearest, (at.Position - goal).Magnitude / SCALE)
		end
		worst = math.max(worst, nearest)
	end
	return worst
end
-- How far the planks of the bridges to the head are apart at most, end to end
local function torn()
	local most = 0
	for link, drawn in set do
		if string.find(link, "Crown") then
			local last = nil
			for _, item in drawn.Handle.Items do
				local size, own = item.Part.Size / SCALE, item.Spec.Size
				if math.abs(own.Y - 0.008) < 1e-6 and own.X > LandStyle.Links.Wide * 0.9 then
					local at = drawn.Handle.Root.Weld.C0
						* (if item == drawn.Handle.Root then CFrame.new() else item.Weld.C0)
					local half = CFrame.new(0, 0, size.Z * SCALE / 2)
					local ends = { (at * half).Position, (at * half:Inverse()).Position }
					if last then
						local gap = math.huge
						for _, a in last do
							for _, b in ends do
								gap = math.min(gap, (a - b).Magnitude / SCALE)
							end
						end
						most = math.max(most, gap)
					end
					last = ends
				end
			end
		end
	end
	return most
end
local rest = gaps()
Links.Follow(set, SCALE)
local whole = torn()
local neck = host.Head.CFrame
host.Head.CFrame = neck * CFrame.Angles(math.rad(12), math.rad(15), 0)
local loose = gaps()
Links.Follow(set, SCALE)
local followed = gaps()
check(
	"bridges follow the head",
	rest < 0.05 and loose > 0.12 and followed < 0.1,
	string.format("%.3f units off at rest, %.3f when it turns, %.3f after", rest, loose, followed)
)
for _, way in { -55, 55 } do
	host.Head.CFrame = neck * CFrame.Angles(math.rad(8), math.rad(way), 0)
	Links.Follow(set, SCALE)
	local far = gaps()
	check(`and hold on when he looks {way} degrees aside`, far < rest + 0.03, string.format("%.3f units off", far))
	local apart = torn()
	check(
		"in one piece",
		whole > 0 and apart < 0.008, -- less than a plank is thick
		string.format("planks %.4f units apart, %.4f before", apart, whole)
	)
end
host.Head.CFrame = neck
Links.Follow(set, SCALE)
check("and are as before when he looks ahead", math.abs(gaps() - rest) < 0.005 and math.abs(torn() - whole) < 1e-4)

-- One that is drawn while he looks aside already is lifted over the rock like the others
host.Head.CFrame = neck * CFrame.Angles(0, math.rad(51), 0)
local aside = Links.Update(set, { LeftCrown = 1 }, 1, SCALE, folder, carrier)
while Links.Update(set, { LeftCrown = 1 }, 1, SCALE, folder, carrier) do
end
Links.Follow(set, SCALE)
check("and one drawn meanwhile is lifted at once", aside and set.LeftCrown.Lift > 0.05)
host.Head.CFrame = neck
Links.Update(set, {}, 1, SCALE, folder, carrier)
check("nothing is left of them", #folder:GetChildren() == 0 and next(set) == nil)

-- Who walks there ----------------------------------------------------------------------------------------------------
local crowd = Instance.new("Folder")
CityPeople.Start(nil, crowd)
CityPeople.SetState(host, moss)
CityPeople.SetQuality("High")
local middle = host.Head.CFrame.Position
camera.CFrame = Loader.Environment.CFrame.lookAt(middle + Vector3.new(0, 2.5, 2.5) * SCALE, middle)

local crossed, worst, off = {}, 0, 0
local last = {}
for _ = 1, 150 * 60 do
	clock += 1 / 60
	CityPeople.Step(1 / 60)
	local now = {}
	for person, link, place in CityPeople.Crossing(7) do
		crossed[link] = crossed[link] or {}
		crossed[link][person] = true
		now[person] = place
		if last[person] then
			worst = math.max(worst, (place - last[person]).Magnitude / SCALE)
		end
	end
	last = now
end
local list, kinds = {}, 0
for link in LinkConfig.Links do
	local count = 0
	for _ in crossed[link] or {} do
		count += 1
	end
	kinds += if count > 0 then 1 else 0
	table.insert(list, `{link} {count}`)
end
table.sort(list)
check("people walk over bridges and stairs", kinds >= 3, table.concat(list, ", "))
check("without a jump", worst > 0 and worst < People.Walk / 60 * 5, string.format("%.4f units in a frame", worst))
CityPeople.Remove(7)

-- However small the towns, somebody is on a link or right before it most of the time
local KingdomSim = Loader.Require("src/shared/Sim/KingdomSim.luau")
local function busy(state, seconds)
	CityPeople.SetState(host, state)
	local seen, frames, over = 0, 0, {}
	for frame = 1, seconds * 60 do
		clock += 1 / 60
		CityPeople.Step(1 / 60)
		if frame > 60 * 60 then
			frames += 1
			local any = false
			for person, link in CityPeople.Crossing(7) do
				any = true
				over[link] = over[link] or {}
				over[link][person] = true
			end
			seen += if any then 1 else 0
		end
	end
	CityPeople.Remove(7)
	return seen / frames, over
end
local share, over = busy(moss, 240)
local empty = {}
for link, config in LinkConfig.Links do
	if over[link] == nil and not config.Own then -- he has no shelves
		table.insert(empty, link)
	end
end
-- Where the steps are not drawn nobody walks through the air; they set out from the door for a frame or two
do
	local all = {}
	for link in LinkConfig.Links do
		all[link] = true
	end
	Links.Conceal(7, all)
	local seen = busy(moss, 90)
	Links.Conceal(7, nil)
	check("nobody is seen on links that are not drawn", seen < 0.05, `{math.round(seen * 100)}% of the time`)
end
check("on Old Moss every link is used within three minutes", #empty == 0, table.concat(empty, " "))
check("and hardly ever are all empty", share > 0.9, string.format("%.0f%% of the time somebody is on one", share * 100))

-- A new player's towns: stairs, a street at either end and one house on the shoulder
local small = KingdomSim.new(7, "Small")
small.Open.LeftShoulder, small.Open.Back = true, true
for good in small.Goods do
	small.Goods[good] = 60
end
local function road(id, left, bottom, right, top)
	local land = small.Land[id]
	for row = bottom, top do
		for column = left, right do
			land.Cells = Grid.Set(land.Cells, Grid.Cell(id, column, row), "r")
		end
	end
end
road("LeftShoulder", 20, 31, 28, 31)
road("LeftShoulder", 28, 31, 28, 33)
road("Back", 12, 2, 12, 8)
assert(KingdomSim.Build(small, "House", "LeftShoulder", Grid.Cell("LeftShoulder", 24, 33), 2))
small.Buildings[#small.Buildings].Progress = 1
assert(KingdomSim.Link(small, "LeftBack"))
share, over = busy(small, 240)
check(
	"the first stairs of a small town are used",
	over.LeftBack ~= nil and share > 0.3,
	string.format("%.0f%% of the time somebody is on them", share * 100)
)
check("nobody is left behind", #crowd:GetChildren() == 0, `{#crowd:GetChildren()} parts`)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
