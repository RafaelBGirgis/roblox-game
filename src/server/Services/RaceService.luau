--!strict
-- RaceService: the Sky Race, a glide time trial around the hub.
-- * Hold the prompt on the Race post at the hub edge, jump off and glide through RaceRingCount rings in order.
-- * Ring passes are detected on the server from the character's position (no client checkpoint remote);
--   a minimum time per ring stops teleport cheats.
-- * Best time is saved (ProfileData.RaceBest); the first finish each UTC day pays RaceRewardCoins.
-- Clients get RaceUpdate(nextRing, startedAt, best) to draw the timer and highlight the next ring.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local Build = require(script.Parent.Parent.Util.Build)
local Decor = require(script.Parent.Parent.Util.Decor)

local RaceService = {
	BoardSurface = nil :: SurfaceGui?, -- filled by LeaderboardService ("Fastest Racers")
}

local DataService: any
local PlotService: any
local WorldService: any
local AchievementService: any
local FunnelService: any
local QuestService: any

type Race = { StartedAt: number, Next: number, LastPass: number, LastPos: Vector3 }

local rings: { Model } = {}
local courseLength = 0 -- studs from the start post through every ring
local coursePrompt: ProximityPrompt? = nil
local courseFlag: BasePart? = nil
local racing: { [Player]: Race } = {}

local function formatSeconds(seconds: number): string
	return string.format("%.2fs", seconds)
end

local function buildCourse()
	local folder = Instance.new("Folder")
	folder.Name = "SkyRace"
	local hub = WorldService.HubCenter.Position
	local startAngle = math.rad(GameConfig.RaceStartAngle)
	local arc = math.rad(GameConfig.RaceArcDegrees)
	local count = GameConfig.RaceRingCount
	local function at(angle: number, radius: number, y: number): Vector3
		return hub + Vector3.new(math.cos(angle) * radius, y, math.sin(angle) * radius)
	end
	-- Start post at the hub edge, just before the first ring.
	local postAngle = startAngle - math.rad(10)
	local postBase = at(postAngle, GameConfig.HubRadius - 3, 0)
	for i = 1, count do
		local angle = startAngle + arc * (i - 1) / (count - 1)
		local y = GameConfig.RaceFirstRingY - GameConfig.RaceDropPerRing * (i - 1)
		local center = at(angle, GameConfig.RaceRadius, y)
		-- Face along the direction of travel (counter-clockwise tangent of the arc). Racers reach ring 1
		-- flying out from the post, so it's angled halfway between that line and the tangent to ease the turn.
		local tangent = Vector3.new(-math.sin(angle), 0, math.cos(angle))
		local facing = if i == 1
			then (Vector3.new(center.X - postBase.X, 0, center.Z - postBase.Z).Unit + tangent).Unit
			else tangent
		-- The first two rings are a little wider while racers line up with the arc.
		local radius = GameConfig.RaceRingRadius + (if i <= 2 then 2 else 0)
		local ring = Decor.WindRing(center, facing, radius, folder)
		ring.Name = `RaceRing{i}`
		-- Gold so race rings read differently from the blue travel Wind Rings (they still boost the same way).
		for _, part in ring:GetChildren() do
			if part:IsA("BasePart") and part.Name == "Segment" then
				part.Color = if i == count then Color3.fromRGB(255, 120, 150) else Color3.fromRGB(255, 205, 80)
			end
		end
		ring:SetAttribute("RaceIndex", i)
		rings[i] = ring
	end
	local previous = postBase
	for _, ring in rings do
		local position = (ring.PrimaryPart :: BasePart).Position
		courseLength += (Vector3.new(position.X, 0, position.Z) - Vector3.new(previous.X, 0, previous.Z)).Magnitude
		previous = position
	end
	Build.Part({
		Name = "RacePole",
		Size = Vector3.new(0.6, 7, 0.6),
		CFrame = CFrame.new(postBase + Vector3.new(0, 3.5, 0)),
		Color = Color3.fromRGB(240, 240, 245),
		Material = Enum.Material.SmoothPlastic,
		Parent = folder,
	})
	local flag = Build.Part({
		Name = "RaceFlag",
		Size = Vector3.new(0.2, 2.2, 3.2),
		CFrame = CFrame.lookAt(
			postBase + Vector3.new(0, 6, 0),
			postBase + Vector3.new(0, 6, 0) + Vector3.new(-math.sin(postAngle), 0, math.cos(postAngle))
		) * CFrame.new(0, 0, -1.6) * CFrame.Angles(0, math.pi / 2, 0),
		Color = Color3.fromRGB(255, 200, 70),
		Material = Enum.Material.Neon,
		Parent = folder,
	})
	Build.Billboard(flag, "Sky Race", Vector3.new(0, 3, 0), UDim2.fromScale(7, 1.8), flag.Color, 120)
	local prompt = Build.Prompt(flag, {
		Name = "RacePrompt",
		ActionText = "Start Sky Race",
		ObjectText = "Glide through every ring",
		HoldDuration = 0.4,
		MaxActivationDistance = 12,
	})
	-- "Fastest Racers" board on the way to the post, facing the hub and low enough that the post's
	-- "Sky Race" sign shows above it (LeaderboardService fills it).
	local boardBase = at(postAngle, GameConfig.HubRadius - 13, 0)
	local boardCenter = boardBase + Vector3.new(0, 4.5, 0)
	local board = Build.Part({
		Name = "RaceBoard",
		Size = Vector3.new(7, 5, 0.4),
		CFrame = CFrame.lookAt(boardCenter, Vector3.new(hub.X, boardCenter.Y, hub.Z)),
		Color = Color3.fromRGB(40, 50, 70),
		Material = Enum.Material.SmoothPlastic,
		Parent = folder,
	})
	for _, side in { -1, 1 } do
		Build.Part({
			Name = "RaceBoardLeg",
			Size = Vector3.new(0.4, 2, 0.4),
			CFrame = board.CFrame * CFrame.new(side * 3.3, -3.5, 0),
			Color = Color3.fromRGB(240, 240, 245),
			Material = Enum.Material.SmoothPlastic,
			Parent = folder,
		})
	end
	local surface = Instance.new("SurfaceGui")
	surface.Name = "Board"
	surface.Face = Enum.NormalId.Front
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 50
	surface.LightInfluence = 0
	surface.Parent = board
	RaceService.BoardSurface = surface
	folder.Parent = WorldService.WorldFolder
	return prompt, flag
end

local function sendState(player: Player)
	local race = racing[player]
	local data: Types.ProfileData? = DataService:GetData(player)
	local best = if data then data.RaceBest else 0
	if race then
		Remotes.FireClient("RaceUpdate", player, race.Next, race.StartedAt, best)
	else
		Remotes.FireClient("RaceUpdate", player, 0, 0, best)
	end
end

local function stop(player: Player, message: string?)
	if racing[player] == nil then
		return
	end
	racing[player] = nil
	if message and player.Parent then
		Remotes.FireClient("Notify", player, message, "Bad")
	end
	if player.Parent then
		sendState(player)
	end
end

local function finish(player: Player, race: Race)
	racing[player] = nil
	local data: Types.ProfileData? = DataService:GetData(player)
	if data == nil then
		return
	end
	local time = workspace:GetServerTimeNow() - race.StartedAt
	if time < courseLength / GameConfig.RaceFastestLegitSpeed then
		Remotes.FireClient("Notify", player, "Race cancelled.", "Bad")
		sendState(player)
		return
	end
	local message = `Sky Race finished in {formatSeconds(time)}!`
	if data.RaceBest <= 0 or time < data.RaceBest then
		if data.RaceBest > 0 then
			message ..= ` New best (was {formatSeconds(data.RaceBest)})!`
		end
		data.RaceBest = time
	end
	local today = os.time() // 86400
	if data.RaceRewardDay ~= today then
		data.RaceRewardDay = today
		DataService:AddCoins(player, GameConfig.RaceRewardCoins)
		if FunnelService then
			FunnelService:Economy(player, "Source", GameConfig.RaceRewardCoins, "Gameplay", "SkyRace")
		end
		message ..= ` +{Format.Number(GameConfig.RaceRewardCoins)} coins (daily).`
	end
	if AchievementService then
		AchievementService:Track(player, "Races", 1)
	end
	if QuestService then
		QuestService:Add(player, "Race", 1)
	end
	DataService:MarkDirty(player)
	Remotes.FireClient("Notify", player, message, "Good")
	Remotes.FireClient("Effect", player, "LevelUp")
	sendState(player)
end

local function start(player: Player, flag: BasePart)
	if racing[player] or not PlotService:IsNear(player, flag, 14) then
		return
	end
	local character = player.Character
	if character == nil or character:GetAttribute("Carrying") then
		Remotes.FireClient("Notify", player, "You can't race while carrying a Sprout!", "Bad")
		return
	end
	local root = PlotService:CharacterRoot(player)
	if root == nil then
		return
	end
	local now = workspace:GetServerTimeNow()
	racing[player] = { StartedAt = now, Next = 1, LastPass = now, LastPos = root.Position }
	Remotes.FireClient("Notify", player, "Go! Jump off the edge and glide through the glowing rings!", "Info")
	Remotes.FireClient("Effect", player, "Whoosh")
	sendState(player)
end

local function check()
	local now = workspace:GetServerTimeNow()
	for player, race in racing do
		local root = PlotService:CharacterRoot(player)
		if root == nil then
			stop(player, nil)
			continue
		end
		if now - race.StartedAt > GameConfig.RaceTimeoutSeconds then
			stop(player, "Sky Race timed out - try again from the Race post!")
			continue
		end
		local ring = rings[race.Next]
		local core = ring and ring.PrimaryPart
		if core == nil then
			continue
		end
		local localPos = core.CFrame:PointToObjectSpace(root.Position)
		local inside = math.abs(localPos.Z) < 5
			and Vector2.new(localPos.X, localPos.Y).Magnitude
				< ((ring:GetAttribute("Radius") :: number?) or GameConfig.RaceRingRadius) + 1.5
		if inside then
			-- Average horizontal speed since the last checkpoint must be believable.
			local moved = root.Position - race.LastPos
			local elapsed = math.max(now - race.LastPass, 0.05)
			if Vector2.new(moved.X, moved.Z).Magnitude / elapsed > GameConfig.RaceMaxSpeed then
				stop(player, "Race cancelled.")
				continue
			end
			race.LastPass = now
			race.LastPos = root.Position
			race.Next += 1
			if race.Next > #rings then
				finish(player, race)
			else
				sendState(player)
			end
		end
	end
end

function RaceService.Init(_self: any, services: any)
	DataService = services.DataService
	PlotService = services.PlotService
	WorldService = services.WorldService
	AchievementService = services.AchievementService
	FunnelService = services.FunnelService
	QuestService = services.QuestService
	DataService.ProfileLoaded:Connect(function(player: Player)
		sendState(player)
	end)
	DataService:OnRelease(function(player: Player)
		racing[player] = nil
	end)
	PlotService.PlayerRescued:Connect(function(player: Player)
		stop(player, "You fell out of the Sky Race!")
	end)
	-- Built in Init so LeaderboardService can find the board surface when it starts.
	coursePrompt, courseFlag = buildCourse()
end

function RaceService.Start(_self: any)
	local prompt, flag = coursePrompt :: ProximityPrompt, courseFlag :: BasePart
	prompt.Triggered:Connect(function(player: Player)
		start(player, flag)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		racing[player] = nil
	end)
	local accumulated = 0
	RunService.Heartbeat:Connect(function(dt: number)
		accumulated += dt
		if accumulated >= 0.05 then
			accumulated = 0
			check()
		end
	end)
end

return RaceService
