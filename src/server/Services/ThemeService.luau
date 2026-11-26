--!strict
-- ThemeService: island themes. Players buy themes once with coins (ProfileData.ThemesOwned) and pick
-- one (ProfileData.Theme). The chosen theme recolours their island's grass, lip, tree leaves and flowers;
-- a released island goes back to the default look.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ThemeConfig = require(Shared.Config.ThemeConfig)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local Validate = require(Shared.Util.Validate)

type Plot = any

local ThemeService = {}

local DataService: any
local PlotService: any
local FunnelService: any

local function apply(plot: Plot, themeId: string)
	local theme = ThemeConfig.ById[themeId] or ThemeConfig.ById[ThemeConfig.Default]
	local leafIndex, flowerIndex = 0, 0
	for _, part in plot.Model:GetDescendants() do
		if part:IsA("BasePart") then
			local name = part.Name
			if name == "Ground" or name == "FloatingGrass" then
				part.Color = theme.Grass
			elseif name == "GrassLip" then
				part.Color = theme.Lip
			elseif name == "Leaves" then
				leafIndex += 1
				part.Color = theme.Leaves[(leafIndex - 1) % #theme.Leaves + 1]
			elseif name == "Bloom" then
				flowerIndex += 1
				part.Color = theme.Flowers[(flowerIndex - 1) % #theme.Flowers + 1]
				part.Material = if theme.GlowFlowers then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
		end
	end
end

local function applyFor(player: Player)
	local plot = PlotService:GetPlot(player)
	local data: Types.ProfileData? = DataService:GetData(player)
	if plot and data then
		apply(plot, data.Theme)
	end
end

local function buy(player: Player, themeId: string)
	local data: Types.ProfileData? = DataService:GetData(player)
	local theme = ThemeConfig.ById[themeId]
	if data == nil or theme == nil then
		return
	end
	if not data.ThemesOwned[themeId] and theme.Price > 0 then
		if not DataService:SpendCoins(player, theme.Price) then
			Remotes.FireClient("Notify", player, `You need {Format.Number(theme.Price)} coins for {theme.Name}.`, "Bad")
			return
		end
		data.ThemesOwned[themeId] = true
		if FunnelService then
			FunnelService:Economy(player, "Sink", theme.Price, "Shop", `Theme_{themeId}`)
		end
		Remotes.FireClient("Notify", player, `Unlocked the {theme.Name} theme!`, "Good")
		Remotes.FireClient("Effect", player, "LevelUp")
	end
	data.Theme = themeId
	applyFor(player)
	DataService:MarkDirty(player)
end

function ThemeService.Init(_self: any, services: any)
	DataService = services.DataService
	PlotService = services.PlotService
	FunnelService = services.FunnelService

	PlotService.PlotAssigned:Connect(function(player: Player)
		applyFor(player)
	end)
	PlotService.PlotReleased:Connect(function(_player: Player, plot: Plot)
		apply(plot, ThemeConfig.Default)
	end)
	services.StateService:AddProvider(function(player: Player, state: { [string]: any })
		local data: Types.ProfileData? = DataService:GetData(player)
		if data then
			state.Theme = data.Theme
			state.ThemesOwned = data.ThemesOwned
		end
	end)
end

function ThemeService.Start(_self: any)
	Remotes.OnServerEvent("SetTheme", function(player: Player, themeId: unknown)
		if Validate.Key(themeId, ThemeConfig.ById) then
			buy(player, themeId :: string)
		end
	end)
end

return ThemeService
