--!strict
-- A cover over the whole screen at the start, until the golem is of stone, the cave has its rock and the meadow stands
-- around it. Without it a new player looks at a ladder and a crystal floating in the air.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Golem = require(Shared.Golem)
local LoadingConfig = require(Shared.Config.LoadingConfig)
local MeshConfig = require(Shared.Config.MeshConfig)
local Meshes = require(Shared.Meshes)

local Client = script.Parent.Parent
local CityRenderer = require(Client:WaitForChild("City"):WaitForChild("CityRenderer"))
local Reveal = require(Client:WaitForChild("Town"):WaitForChild("Reveal"))
local Kit = require(Client:WaitForChild("Ui"):WaitForChild("Kit"))
local Theme = require(Client.Ui:WaitForChild("Theme"))

local LOOK_EVERY = 0.1
local ORDER = 100 -- over every other screen

local LoadingController = { Priority = 1, Open = true }

local player = Players.LocalPlayer :: Player
local controllers: { [string]: any } = {}
local cover: CanvasGroup
local words: TextLabel
local bar: Kit.Bar

-- Of the golem and its cave, and of the world around: how much is there, and how much there will be
local function own(): (number, number)
	local store = controllers.TownStore
	local state = store.Mine()
	local body = store.Golem()
	local shell = if body then body:FindFirstChild(Golem.Folder) else nil
	local there = 0
	if state then
		there += 1
		if CityRenderer.IsDrawn(state.TownId, "Chest") then
			there += 1
		end
	end
	if shell and shell:GetAttribute(Golem.Sculpted) then
		there += 1
	end
	return there, 3
end

local function world(): (number, number)
	local there = 0
	for _, set in LoadingConfig.Sets do
		if Meshes.Find(set) then
			there += 1
		end
	end
	return there, #LoadingConfig.Sets
end

function LoadingController.Init(_, loaded: { [string]: any })
	controllers = loaded
	local gui: ScreenGui = Kit.new("ScreenGui", {
		Name = "Loading",
		DisplayOrder = ORDER,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
	})
	cover = Kit.new("CanvasGroup", {
		Name = "Cover",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Paper,
		BorderSizePixel = 0,
		Active = true, -- nothing behind it is tapped by mistake
		Parent = gui,
	})
	Kit.Label({
		Name = "Title",
		Heading = true,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0.5, -16),
		Size = UDim2.new(0.9, 0, 0, 56),
		Text = "You Are the Town",
		TextSize = 44,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = cover,
	})
	words = Kit.Label({
		Name = "Words",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, 20),
		Size = UDim2.new(0.9, 0, 0, 26),
		Text = LoadingConfig.Words[1],
		TextColor3 = Theme.InkSoft,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Center,
		Parent = cover,
	})
	bar = Kit.Bar({
		Name = "Bar",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, 260, 0, 12),
		Parent = cover,
	}, Theme.Leaf)
	bar.Set(0)
	gui.Parent = player:WaitForChild("PlayerGui")
end

function LoadingController.Start()
	local began = os.clock()
	local warm: { string } = {}
	for _, set in LoadingConfig.Warm do
		local known = MeshConfig.Sets[set]
		if known and not known.Lazy then
			table.insert(warm, set)
		end
	end
	task.spawn(Reveal.Warm, warm)
	local since: number? = nil -- when everything was there
	while true do
		local passed = os.clock() - began
		local mine, mineOf = own()
		local around, aroundOf = world()
		local seen, seenOf = Reveal.Warmed()
		bar.Set((mine + around + seen) / (mineOf + aroundOf + seenOf))
		local word = math.floor(passed / LoadingConfig.WordSeconds) % #LoadingConfig.Words + 1
		words.Text = LoadingConfig.Words[word]

		local ready = mine == mineOf
			and ((around == aroundOf and seen == seenOf) or passed > LoadingConfig.MostForWorld)
		since = if ready then since or passed else nil
		if passed > LoadingConfig.Most then
			break
		elseif since and passed > LoadingConfig.Least and passed - since > LoadingConfig.Settle then
			break
		end
		task.wait(LOOK_EVERY)
	end
	LoadingController.Open = false
	bar.Set(1)
	Kit.Tween(cover, LoadingConfig.Fade, { GroupTransparency = 1 })
	task.wait(LoadingConfig.Fade)
	local gui = cover.Parent
	if gui then
		gui:Destroy()
	end
end

return LoadingController
