--!strict
-- PlotService: builds WorldService.PlotCount floating islands in a ring around the hub, gives one to each
-- player when their data loads and frees it when they leave. Also rescues players who fall into the
-- void and handles the Home / Hub teleport buttons.
--
-- Island local frame: LookVector points at the hub (local -Z = front). Pedestals sit in the front half,
-- soil tiles in the back half. Island model attributes: PlotIndex, OwnerUserId (0 when free).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Format = require(Shared.Util.Format)
local UpgradeConfig = require(Shared.Config.UpgradeConfig)
local DecorConfig = require(Shared.Config.DecorConfig)
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Util.Signal)
local Build = require(script.Parent.Parent.Util.Build)
local Decor = require(script.Parent.Parent.Util.Decor)

export type Plot = {
	Index: number,
	Model: Model,
	Center: CFrame, -- top surface centre, LookVector toward hub
	Owner: Player?,
	SoilTiles: { BasePart },
	Pedestals: { BasePart },
	Spawn: CFrame,
	SignLabel: TextLabel,
	Dome: BasePart,
	Radius: number, -- IslandRadius plus the owner's Land upgrade
	RimColor: Color3,
}

local PlotService = {
	Priority = 20, -- after WorldService (needs the world folder + layout)
	PlotAssigned = Signal.new(), -- (player, plot)
	PlotReleased = Signal.new(), -- (player, plot) fired after the owner is cleared
	PlayerRescued = Signal.new(), -- (player) fell into the void and was sent home
}

local RIM_COLORS = {
	Color3.fromRGB(255, 120, 120),
	Color3.fromRGB(255, 180, 90),
	Color3.fromRGB(250, 230, 100),
	Color3.fromRGB(130, 220, 120),
	Color3.fromRGB(100, 210, 230),
	Color3.fromRGB(110, 150, 255),
	Color3.fromRGB(180, 120, 255),
	Color3.fromRGB(255, 130, 210),
}

local plots: { Plot } = {}
local plotByPlayer: { [Player]: Plot } = {}
local lastTeleport: { [Player]: number } = {}
local DataService: any
local WorldService: any
local StealService: any

local SOIL_X = { -13.5, -4.5, 4.5, 13.5 }
local SOIL_Z = { 9, 17.5, 26 }
local PEDESTAL_Z = { -10, -17.5 }
local LIKE_POST = Vector3.new(24, 0, 2) -- clear of soil, pedestals, trees and the spawn path

local function buildIsland(index: number): Plot
	local angle = (index - 1) / WorldService.PlotCount * math.pi * 2
	local position = Vector3.new(math.cos(angle), 0, math.sin(angle)) * WorldService.RingRadius
		+ Vector3.new(0, GameConfig.WorldHeight, 0)
	local hub = WorldService.HubCenter.Position
	local center = CFrame.lookAt(position, Vector3.new(hub.X, position.Y, hub.Z))
	local diameter = GameConfig.IslandRadius * 2
	local rimColor = RIM_COLORS[(index - 1) % #RIM_COLORS + 1]

	local model = Instance.new("Model")
	model.Name = `Island{index}`
	model:SetAttribute("PlotIndex", index)
	model:SetAttribute("OwnerUserId", 0)

	-- Same seed per island index: every island looks different, but identical across server restarts.
	local rng = Random.new(index * 7_919)
	Decor.IslandTop(center, diameter, rimColor, model)
	Decor.RockyUnderside(center, diameter, rng, model)
	Decor.SkyBits(center, diameter, rng, model)
	Decor.GardenFrame(center, Vector2.new(-18, 4.5), Vector2.new(18, 30.5), model)
	Build.Disc(
		"SpawnPad",
		center * CFrame.new(0, 0.05, 2),
		7,
		0.1,
		Color3.fromRGB(205, 198, 185),
		Enum.Material.Slate,
		model
	).CanQuery =
		false

	-- Soil tiles (back half)
	local soilFolder = Instance.new("Folder")
	soilFolder.Name = "Soil"
	soilFolder.Parent = model
	local soilTiles: { BasePart } = {}
	for row, z in SOIL_Z do
		for col, x in SOIL_X do
			local tileIndex = (row - 1) * #SOIL_X + col
			local tile = Build.Part({
				Name = `Soil{tileIndex}`,
				Size = Vector3.new(7.5, 0.6, 7.5),
				CFrame = center * CFrame.new(x, 0.3, z),
				Color = Color3.fromRGB(110, 75, 50),
				Material = Enum.Material.Ground,
				Parent = soilFolder,
			})
			tile:SetAttribute("TileIndex", tileIndex)
			Build.Prompt(tile, {
				Name = "SoilPrompt",
				ActionText = "Plant",
				ObjectText = "Soil",
				MaxActivationDistance = 9,
				Audience = "Owner",
			})
			soilTiles[tileIndex] = tile
		end
	end
	assert(#soilTiles == UpgradeConfig.TotalSoil, "soil layout must match UpgradeConfig.TotalSoil")

	-- Pedestals (front half, two rows of 8)
	local pedestalFolder = Instance.new("Folder")
	pedestalFolder.Name = "Pedestals"
	pedestalFolder.Parent = model
	local pedestals: { BasePart } = {}
	local perRow = UpgradeConfig.TotalPedestals // #PEDESTAL_Z
	for row, z in PEDESTAL_Z do
		for col = 1, perRow do
			local pedestalIndex = (row - 1) * perRow + col
			local x = -19.25 + (col - 1) * 5.5
			local column = Build.Disc(
				`Pedestal{pedestalIndex}`,
				center * CFrame.new(x, 1.2, z),
				3.4,
				2.4,
				Color3.fromRGB(235, 230, 220),
				Enum.Material.Marble,
				pedestalFolder
			)
			column:SetAttribute("PedestalIndex", pedestalIndex)
			local plate = Build.Disc(
				"Plate",
				center * CFrame.new(x, 2.6, z),
				4.2,
				0.4,
				rimColor,
				Enum.Material.SmoothPlastic,
				column
			)
			plate.CanQuery = false
			Decor.PedestalTrim(column, center, Vector3.new(x, 0, z), column)
			Build.Prompt(column, {
				Name = "OwnerPrompt",
				ActionText = "Place Sprout",
				ObjectText = "Pedestal",
				MaxActivationDistance = 8,
				Audience = "Owner",
			})
			Build.Prompt(column, {
				Name = "SnarePrompt",
				ActionText = `Set Snare ({Format.Number(GameConfig.SnareCost)})`,
				ObjectText = "Thornvine",
				HoldDuration = 0.8,
				MaxActivationDistance = 8,
				KeyCode = Enum.KeyCode.R,
				Audience = "Owner",
			})
			Build.Prompt(column, {
				Name = "StealPrompt",
				ActionText = "Steal",
				ObjectText = "Sprout",
				HoldDuration = 1.2,
				MaxActivationDistance = 8,
				KeyCode = Enum.KeyCode.F,
				Audience = "Others",
			})
			pedestals[pedestalIndex] = column
		end
	end

	-- Decoration
	local treeSpots =
		{ Vector3.new(-30, 0, 14), Vector3.new(30, 0, 14), Vector3.new(-24, 0, 28), Vector3.new(24, 0, 28) }
	for _, offset in treeSpots do
		Decor.Tree(center * CFrame.new(offset), 6 + rng:NextNumber() * 2.5, rng, model)
	end
	Decor.Path(center, {
		Vector3.new(0, 0, -3.5),
		Vector3.new(0.4, 0, -6.4),
		Vector3.new(-0.3, 0, -13.75),
		Vector3.new(0.3, 0, -21.6),
		Vector3.new(-0.4, 0, -24.6),
		Vector3.new(0.2, 0, -27.6),
	}, rng, model)
	-- Flowers anywhere that isn't a play area.
	local function blocked(p: Vector3): boolean
		if p.X > -19.5 and p.X < 19.5 and p.Z > 3 and p.Z < 32 then
			return true -- garden bed
		end
		if p.X > -22.5 and p.X < 22.5 and p.Z > -21 and p.Z < -6.5 then
			return true -- pedestals
		end
		if math.abs(p.X) < 2.5 and p.Z < 6 then
			return true -- path / spawn / updraft
		end
		if
			Vector2.new(p.X, p.Z - 2).Magnitude < 5
			or Vector2.new(p.X, p.Z + (GameConfig.IslandRadius - 6)).Magnitude < 5
		then
			return true
		end
		if Vector2.new(p.X - LIKE_POST.X, p.Z - LIKE_POST.Z).Magnitude < 3 then
			return true
		end
		for _, spot in treeSpots do
			if (Vector3.new(p.X, 0, p.Z) - spot).Magnitude < 3 then
				return true
			end
		end
		return Vector2.new(p.X, p.Z).Magnitude > GameConfig.IslandRadius - 2
	end
	Decor.Flowers(center, GameConfig.IslandRadius - 2, 16, rng, blocked, model)

	-- Like post: visitors hold E to like the island (LikeService handles it).
	local postCFrame = center * CFrame.new(LIKE_POST)
	Build.Part({
		Name = "LikePole",
		Size = Vector3.new(0.6, 5, 0.6),
		CFrame = postCFrame * CFrame.new(0, 2.5, 0),
		Color = Color3.fromRGB(120, 85, 55),
		Material = Enum.Material.Wood,
		Parent = model,
	})
	local likeHeart = Build.Part({
		Name = "LikePost",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2.4, 2.4, 2.4),
		CFrame = postCFrame * CFrame.new(0, 5.6, 0),
		Color = Color3.fromRGB(255, 110, 140),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = model,
	})
	local likePrompt = Build.Prompt(likeHeart, {
		Name = "LikePrompt",
		ActionText = "Like island",
		ObjectText = "Island",
		HoldDuration = 0.5,
		MaxActivationDistance = 10,
		Audience = "Others",
	})
	likePrompt:SetAttribute("Active", true) -- PromptController still hides it from the owner / free islands
	Build.Billboard(likeHeart, "♥ Like", Vector3.new(0, 2.4, 0), UDim2.fromScale(5, 1.4), likeHeart.Color, 40)

	-- Owner sign floating above the middle of the island
	local signAnchor = Build.Part({
		Name = "SignAnchor",
		Size = Vector3.new(1, 1, 1),
		CFrame = center * CFrame.new(0, 18, 2),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		Parent = model,
	})
	local signLabel = Build.Billboard(signAnchor, "Free Island", Vector3.zero, UDim2.fromScale(13, 2.6), rimColor, 450)
	-- Only claimed islands show a sign; world-scaled so distant signs shrink instead of cluttering the sky.
	local signGui = signLabel.Parent :: BillboardGui
	signGui.Enabled = false

	-- Shield dome (hidden until a shield is up)
	local dome = Build.Part({
		Name = "ShieldDome",
		Shape = Enum.PartType.Ball,
		Size = Vector3.one * (diameter + 10),
		CFrame = center,
		Color = Color3.fromRGB(140, 210, 255),
		Material = Enum.Material.ForceField,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Parent = model,
	})

	WorldService:BuildUpdraft(model, center * CFrame.new(0, 0, -(GameConfig.IslandRadius - 6)))

	model.WorldPivot = center
	model.Parent = (WorldService.WorldFolder :: Folder):FindFirstChild("Islands")

	return {
		Index = index,
		Model = model,
		Center = center,
		Owner = nil,
		SoilTiles = soilTiles,
		Pedestals = pedestals,
		Spawn = center * CFrame.new(0, 3.5, 3.5) * CFrame.Angles(0, math.pi, 0), -- on the pad, facing the soil
		Radius = GameConfig.IslandRadius,
		RimColor = rimColor,
		SignLabel = signLabel,
		Dome = dome,
		LikePost = likeHeart,
	}
end

local function teleportCharacter(player: Player, target: CFrame)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if character and root then
		root.AssemblyLinearVelocity = Vector3.zero
		character:PivotTo(target)
		Remotes.FireClient("Facing", player, target.LookVector)
	end
end

-- The hub landing spot, facing the Seed Stall: buying seeds is why most players go there.
local function hubLanding(): CFrame?
	local spawnPoint: SpawnLocation? = WorldService.HubSpawn
	if spawnPoint == nil then
		return nil
	end
	local position = spawnPoint.Position + Vector3.new(0, 3, 0)
	local stall: BasePart? = WorldService.Stations.SeedStall
	return if stall
		then CFrame.lookAt(position, Vector3.new(stall.Position.X, position.Y, stall.Position.Z))
		else CFrame.new(position)
end

-- Bigger Island upgrade: rebuilds the island's outer terrace for a Land level (0 removes it).
local function setLand(plot: Plot, level: number)
	local old = plot.Model:FindFirstChild("Expansion")
	if old then
		old:Destroy()
	end
	plot.Radius = GameConfig.IslandRadius + level * DecorConfig.LandStudsPerLevel
	plot.Model:SetAttribute("Land", level)
	plot.Dome.Size = Vector3.one * (plot.Radius * 2 + 10)
	if level <= 0 then
		return
	end
	local expansion = Instance.new("Model")
	expansion.Name = "Expansion"
	local diameter = plot.Radius * 2
	-- A wider copy of the island top, a hair lower so the original lawn sits on it without flicker.
	Decor.IslandTop(plot.Center * CFrame.new(0, -0.04, 0), diameter, plot.RimColor, expansion)
	Build.Disc(
		"Rock",
		plot.Center * CFrame.new(0, -8, 0),
		diameter * 0.9,
		5,
		Color3.fromRGB(120, 112, 108),
		Enum.Material.Rock,
		expansion
	).CanQuery =
		false
	-- Marker stones around the new edge.
	local stones = 18 + level * 4
	for i = 1, stones do
		local angle = (i - 1) / stones * math.pi * 2
		local stone = Build.Part({
			Name = "EdgeStone",
			Shape = Enum.PartType.Ball,
			Size = Vector3.one * (1.1 + (i % 3) * 0.25),
			CFrame = plot.Center * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0.25, -(plot.Radius - 1.2)),
			Color = Color3.fromRGB(205, 198, 185),
			Material = Enum.Material.Slate,
			Parent = expansion,
		})
		stone.CanCollide = false
		stone.CanQuery = false
	end
	expansion.Parent = plot.Model
end

local function landLevel(player: Player): number
	local data = DataService and DataService:GetData(player)
	local level = data and data.Upgrades and data.Upgrades.Land
	return if typeof(level) == "number" then math.clamp(math.floor(level), 0, #UpgradeConfig.Upgrades.Land.Costs) else 0
end

local function assign(player: Player)
	if plotByPlayer[player] then
		return
	end
	local free: Plot? = nil
	for _, plot in plots do
		if plot.Owner == nil then
			free = plot
			break
		end
	end
	if free == nil then
		player:Kick("Every island on this server is taken. Please join another server!")
		return
	end
	local plot = free :: Plot
	plot.Owner = player
	plotByPlayer[player] = plot
	plot.Model:SetAttribute("OwnerUserId", player.UserId)
	plot.SignLabel.Text = `{player.DisplayName}'s Island`
	local signGui = plot.SignLabel.Parent :: BillboardGui
	signGui.Enabled = true
	player:SetAttribute("PlotIndex", plot.Index)
	setLand(plot, landLevel(player))
	teleportCharacter(player, plot.Spawn)
	PlotService.PlotAssigned:Fire(player, plot)
end

local function release(player: Player)
	local plot = plotByPlayer[player]
	if plot == nil then
		return
	end
	plotByPlayer[player] = nil
	plot.Owner = nil
	plot.Model:SetAttribute("OwnerUserId", 0)
	plot.SignLabel.Text = "Free Island"
	local signGui = plot.SignLabel.Parent :: BillboardGui
	signGui.Enabled = false
	plot.Dome.Transparency = 1
	setLand(plot, 0)
	PlotService.PlotReleased:Fire(player, plot)
end

-- Public API ------------------------------------------------------------------------------------

-- Frees a bot's island (real players are released on PlayerRemoving).
function PlotService.Release(_self: any, player: Player)
	release(player)
end

-- Rebuilds the owner's island terrace after their Land upgrade changed.
function PlotService.RefreshLand(_self: any, player: Player)
	local plot = plotByPlayer[player]
	if plot then
		setLand(plot, landLevel(player))
	end
end

-- How many islands have no owner.
function PlotService.FreePlotCount(_self: any): number
	local count = 0
	for _, plot in plots do
		if plot.Owner == nil then
			count += 1
		end
	end
	return count
end

function PlotService.GetPlot(_self: any, player: Player): Plot?
	return plotByPlayer[player]
end

function PlotService.GetPlots(_self: any): { Plot }
	return plots
end

-- The plot whose soil tile / pedestal `part` is, or nil.
function PlotService.PlotFromPart(_self: any, part: Instance): Plot?
	for _, plot in plots do
		if part:IsDescendantOf(plot.Model) then
			return plot
		end
	end
	return nil
end

-- True when `position` is standing on (or just above) the plot's island.
function PlotService.IsOnPlot(_self: any, plot: Plot, position: Vector3): boolean
	local localPos = plot.Center:PointToObjectSpace(position)
	local horizontal = Vector2.new(localPos.X, localPos.Z).Magnitude
	return horizontal <= plot.Radius + 1 and localPos.Y > -6 and localPos.Y < 30
end

function PlotService.CharacterRoot(_self: any, player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return nil
	end
	return (character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
end

function PlotService.IsNear(self: any, player: Player, part: BasePart, maxDistance: number?): boolean
	local root = PlotService.CharacterRoot(self, player)
	return root ~= nil and (root.Position - part.Position).Magnitude <= (maxDistance or GameConfig.InteractDistance)
end

function PlotService.SendHome(_self: any, player: Player)
	local plot = plotByPlayer[player]
	if plot then
		teleportCharacter(player, plot.Spawn)
	else
		local landing = hubLanding()
		if landing then
			teleportCharacter(player, landing)
		end
	end
end

-- Lifecycle -------------------------------------------------------------------------------------

function PlotService.Init(_self: any, services: any)
	DataService = services.DataService
	WorldService = services.WorldService
	StealService = services.StealService

	local islands = Instance.new("Folder")
	islands.Name = "Islands"
	islands.Parent = WorldService.WorldFolder
	for index = 1, WorldService.PlotCount do
		plots[index] = buildIsland(index)
	end

	-- Wind Rings along the glide routes: hub -> each island, and between neighbouring islands.
	local rings = Instance.new("Folder")
	rings.Name = "WindRings"
	local hub = WorldService.HubCenter.Position
	for index, plot in plots do
		local islandPos = plot.Center.Position
		local flat = Vector3.new(islandPos.X - hub.X, 0, islandPos.Z - hub.Z)
		local dir = flat.Unit
		local gapStart = GameConfig.HubRadius
		local gapEnd = flat.Magnitude - GameConfig.IslandRadius
		local mid = hub + dir * ((gapStart + gapEnd) / 2) + Vector3.new(0, 30, 0)
		Decor.WindRing(mid, dir, GameConfig.WindRingRadius, rings)

		local nextPlot = plots[index % #plots + 1]
		if nextPlot ~= plot then
			local between = (islandPos + nextPlot.Center.Position) / 2 + Vector3.new(0, 14, 0)
			local along = (nextPlot.Center.Position - islandPos)
			Decor.WindRing(between, Vector3.new(along.X, 0, along.Z).Unit, GameConfig.WindRingRadius, rings)
		end
	end
	rings.Parent = WorldService.WorldFolder

	DataService.ProfileLoaded:Connect(function(player: Player)
		assign(player)
	end)
	-- Runs before the final save, after other services have written runtime state back.
	Players.PlayerRemoving:Connect(function(player: Player)
		lastTeleport[player] = nil
		task.defer(release, player)
	end)
end

function PlotService.Start(self: any)
	local function onCharacter(player: Player, character: Model)
		-- Spawn on your own island instead of the hub once you have one.
		local plot = plotByPlayer[player]
		if plot then
			character:WaitForChild("HumanoidRootPart", 5)
			task.wait()
			teleportCharacter(player, plot.Spawn)
		end
	end
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end

	Remotes.OnServerEvent("Teleport", function(player: Player, destination: unknown)
		if destination ~= "Home" and destination ~= "Hub" then
			return
		end
		if StealService and StealService:IsCarrying(player) then
			Remotes.FireClient("Notify", player, "You can't teleport while carrying a Sprout!", "Bad")
			return
		end
		local now = os.clock()
		if now - (lastTeleport[player] or 0) < GameConfig.TeleportCooldownSeconds then
			return
		end
		lastTeleport[player] = now
		if destination == "Home" then
			PlotService.SendHome(self, player)
		else
			local landing = hubLanding()
			if landing then
				teleportCharacter(player, landing)
			end
		end
		Remotes.FireClient("Effect", player, "Whoosh")
	end)

	-- Void rescue
	local voidY = GameConfig.WorldHeight - GameConfig.VoidDepth
	while true do
		task.wait(0.4)
		for _, player in Players:GetPlayers() do
			local root = PlotService.CharacterRoot(self, player)
			if root and root.Position.Y < voidY then
				PlotService.PlayerRescued:Fire(player)
				PlotService.SendHome(self, player)
			end
		end
	end
end

return PlotService
