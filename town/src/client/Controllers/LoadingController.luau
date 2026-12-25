--!strict
-- A cover over the whole screen at the start, until the golem is of stone, the cave has its rock and the meadow stands
-- around it. Without it a new player looks at a ladder and a crystal floating in the air.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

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

-- Of the golem and its cave: how much is there, and how much there will be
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

local function arrived(sets: { string }): number
	local there = 0
	for _, set in sets do
		if Meshes.Find(set) or MeshConfig.Sets[set] == nil then
			there += 1
		end
	end
	return there
end

function LoadingController.Init(_, loaded: { [string]: any })
	controllers = loaded
	Reveal.CountWith(function(): number
		local state = controllers.TownStore.Mine()
		return if state and state.Buildings then #state.Buildings else 0
	end)
	local gui: ScreenGui = Kit.new("ScreenGui", {
		Name = "Loading",
		DisplayOrder = ORDER,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None, -- beside the notch of a phone too
		ResetOnSpawn = false,
	})
	cover = Kit.new("CanvasGroup", {
		Name = "Cover",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.Slate,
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
		TextColor3 = Theme.TextSoft,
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

-- Draws nothing but sky until the returned function is called. The cameras go on from where they were the frame before, so
-- each frame begins with the view they left, and only its drawing is turned.
local function lookAtSky(): () -> ()
	local view: CFrame? = nil
	local function back()
		local camera = workspace.CurrentCamera
		if view and camera then
			camera.CFrame = view
		end
		view = nil
	end
	RunService:BindToRenderStep("LoadingBack", Enum.RenderPriority.First.Value - 1, back)
	RunService:BindToRenderStep("LoadingSky", Enum.RenderPriority.Last.Value + 1, function()
		local camera = workspace.CurrentCamera
		if camera then
			view = camera.CFrame
			camera.CFrame = Reveal.Sky(camera.CFrame)
		end
	end)
	return function()
		RunService:UnbindFromRenderStep("LoadingBack")
		RunService:UnbindFromRenderStep("LoadingSky")
		back()
	end
end

-- Words measured before their font has arrived get the wrong width, so the fonts come in behind the cover.
local function fetchFonts()
	local samples = {}
	for _, font in { Theme.Title, Theme.Heading, Theme.Body } do
		table.insert(samples, Kit.new("TextLabel", { FontFace = font, Text = "Town" }))
	end
	pcall(function()
		ContentProvider:PreloadAsync(samples)
	end)
end

function LoadingController.Start()
	task.spawn(fetchFonts)
	local began = os.clock()
	local lookBack = lookAtSky()
	local full = 0
	local stage = 0 -- making, showing, done
	local sets = #LoadingConfig.Sets + #LoadingConfig.Far
	while true do
		local passed = os.clock() - began
		local mine, mineOf = own()
		local near, far = arrived(LoadingConfig.Sets), arrived(LoadingConfig.Far)
		local seen, seenOf = Reveal.Warmed()
		local looks = if stage == 2 then 1 elseif seenOf == 0 then 0 else seen / seenOf
		full = math.max(full, 0.6 * (mine + near + far) / (mineOf + sets) + 0.4 * looks) -- never back
		bar.Set(full)
		local word = math.floor(passed / LoadingConfig.WordSeconds) % #LoadingConfig.Words + 1
		words.Text = LoadingConfig.Words[word]

		if
			stage == 0
			and mine == mineOf
			and (near == #LoadingConfig.Sets or passed > LoadingConfig.MostForWorld)
			and ((far == #LoadingConfig.Far and Meshes.Placed()) or passed > LoadingConfig.MostForFar)
		then
			stage = 1
			task.spawn(function()
				Reveal.Warm(began + LoadingConfig.MostForLook, LoadingConfig.Soon)
				stage = 2
			end)
		end
		if passed > LoadingConfig.Most or (stage == 2 and passed > LoadingConfig.Least) then
			break
		end
		task.wait(LOOK_EVERY)
	end
	Reveal.Uncover()
	lookBack()
	Reveal.Settle(LoadingConfig.Calm)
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
