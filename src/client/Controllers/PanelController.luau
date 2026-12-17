--!strict
-- PanelController: the modal panels (Seed Stall, Sell, Bag, Upgrades, Rebirth, Store, Settings, and the
-- Plant/Place pickers). One panel is open at a time; it rebuilds whenever state changes while open.
-- Opened by the server (OpenPanel / OpenPicker remotes) or by HUD buttons.
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local SeedConfig = require(Shared.Config.SeedConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local MutationConfig = require(Shared.Config.MutationConfig)
local UpgradeConfig = require(Shared.Config.UpgradeConfig)
local DecorConfig = require(Shared.Config.DecorConfig)
local MonetizationConfig = require(Shared.Config.MonetizationConfig)
local RewardConfig = require(Shared.Config.RewardConfig)
local AchievementConfig = require(Shared.Config.AchievementConfig)
local ThemeConfig = require(Shared.Config.ThemeConfig)
local GliderConfig = require(Shared.Config.GliderConfig)
local PerkConfig = require(Shared.Config.PerkConfig)
local Economy = require(Shared.Economy)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local UI = require(script.Parent.Parent:WaitForChild("UI"))

local Theme = UI.Theme
local player = Players.LocalPlayer

type BuildContext = {
	List: ScrollingFrame,
	Footer: Frame,
	Header: TextLabel,
	State: Types.PlayerState,
	Close: () -> (),
}

type PanelDef = {
	Title: string,
	Build: (ctx: BuildContext) -> (),
	OnClose: (() -> ())?, -- runs when the panel closes (e.g. cancel a trade)
}

local PanelController = {}

local StateController: any
local HudController: any
local root: Frame
local titleLabel: TextLabel
local headerLabel: TextLabel
local list: ScrollingFrame
local footer: Frame
local band: Frame
local bandSquare: Frame
local iconLabel: TextLabel
local openScale: UIScale
local openName: string? = nil
local openContext: number = 0
local confirmRebirth = false
local panels: { [string]: PanelDef } = {}
local FOOTER_HEIGHT = if UI.Touch then 78 else 60

-- Panel size in pre-UIScale units: as big as the design size, but never taller/wider than the screen.
-- Header band icon and colour for each panel.
local PANEL_STYLE: { [string]: { Icon: string, Color: Color3 } } = {
	Shop = { Icon = "🌻", Color = Theme.Good },
	Sell = { Icon = "💰", Color = Theme.Gold },
	Bag = { Icon = "🎒", Color = Theme.Accent },
	Plant = { Icon = "🌻", Color = Theme.Good },
	Place = { Icon = "🌼", Color = Theme.Accent },
	Upgrades = { Icon = "⚡", Color = Theme.Blue },
	Daily = { Icon = "🎁", Color = Theme.Purple },
	Index = { Icon = "📖", Color = Theme.Good },
	Awards = { Icon = "🏆", Color = Color3.fromRGB(246, 160, 64) },
	Rebirth = { Icon = "🌟", Color = Theme.Pink },
	Store = { Icon = "🛒", Color = Theme.Gold },
	Settings = { Icon = "⚙", Color = Color3.fromRGB(132, 140, 166) },
	Trade = { Icon = "🤝", Color = Theme.Blue },
	Help = { Icon = "💡", Color = Theme.Accent },
	Decor = { Icon = "🎨", Color = Theme.Purple },
}
local DEFAULT_STYLE = { Icon = "✨", Color = Theme.Accent }
local BAND_HEIGHT = 62

-- Height the desktop icon dock takes at the bottom of the screen (the panel stays above it).
local DOCK_SPACE = 112
-- Height of the coin card at the top of the screen.
local TOP_SPACE = 82

local function fitToScreen()
	local gui = HudController:GetGui()
	local scaleValue = HudController:GetScale()
	local available = gui.AbsoluteSize / scaleValue
	-- Keep the dock (desktop) visible below the panel, and the coin card above it whenever the screen
	-- is tall enough (desktop, console, tablets). Phones use the full height.
	local dock = if UI.Touch then 0 else DOCK_SPACE
	local wanted = if UI.Touch then 560 else 540
	local top = if available.Y - dock - TOP_SPACE >= math.min(wanted, 480) then TOP_SPACE else 0
	local room = available.Y - dock - top
	root.Size = UDim2.fromOffset(
		math.min(if UI.Touch then 640 else 600, available.X * 0.96),
		math.min(wanted, if top > 0 then room - 8 else room * 0.95)
	)
	root.Position = UDim2.new(0.5, 0, 0.5, (top - dock) / 2)
end

-- Helpers ---------------------------------------------------------------------------------------

local function sproutTitle(seedId: string, mutation: string?): string
	local seed = SeedConfig.ById[seedId]
	local name = if seed then seed.DisplayName else seedId
	return if mutation then `{MutationConfig[mutation].DisplayName} {name}` else name
end

local function sproutColor(seedId: string, mutation: string?): Color3
	if mutation then
		return MutationConfig[mutation].Color
	end
	local seed = SeedConfig.ById[seedId]
	return if seed then RarityConfig[seed.Rarity].Color else Color3.new(1, 1, 1)
end

type Group = { SeedId: string, Mutation: string?, Ids: { string }, Income: number }

-- Groups identical Sprouts (same seed + mutation), best income first.
local function groupInventory(inventory: { Types.SproutRecord }): { Group }
	local groups: { [string]: Group } = {}
	local ordered: { Group } = {}
	for _, record in inventory do
		local key = record.SeedId .. "|" .. (record.Mutation or "")
		local group = groups[key]
		if group == nil then
			group =
				{ SeedId = record.SeedId, Mutation = record.Mutation, Ids = {}, Income = Economy.SproutIncome(record) }
			groups[key] = group
			table.insert(ordered, group)
		end
		table.insert(group.Ids, record.Id)
	end
	table.sort(ordered, function(a, b)
		return a.Income > b.Income
	end)
	return ordered
end

local function footerButton(ctx: BuildContext, text: string, color: Color3?, enabled: boolean?, onClick: () -> ())
	UI.Button({
		Text = text,
		Size = UDim2.fromScale(1, 1),
		Color = color,
		Enabled = enabled,
		OnClick = onClick,
		Parent = ctx.Footer,
	})
end

local function emptyRow(ctx: BuildContext, text: string)
	UI.Label({
		Text = text,
		Size = UDim2.new(1, 0, 0, 60),
		Color = Theme.SubText,
		Font = Theme.BodyFont,
		Parent = ctx.List,
	})
end

-- Panel definitions -----------------------------------------------------------------------------

panels.Shop = {
	Title = "Seed Stall",
	Build = function(ctx: BuildContext)
		local stock = StateController.Stock
		if stock == nil then
			emptyRow(ctx, "Loading stock...")
			return
		end
		ctx.Header.Text = `Sky Merchant returns in {Format.Time(stock.NextRestockAt - workspace:GetServerTimeNow())}`
		local bought = if ctx.State.RestockId == stock.RestockId then ctx.State.ShopBought else {}
		for i, item in stock.Items do
			local seed = SeedConfig.ById[item.SeedId]
			local left = item.Stock - (bought[item.SeedId] or 0)
			local owned = ctx.State.Seeds[item.SeedId] or 0
			local affordable = ctx.State.Coins >= seed.Price
			local seasonEnd = Economy.SeasonEndsAt(seed.Id, os.time())
			local limited = if seasonEnd
				then ` • LIMITED {math.max(1, math.ceil((seasonEnd - workspace:GetServerTimeNow()) / 86400))}d left`
				else ""
			UI.Row({
				Title = (if item.Special then "Merchant's Special: " else "")
					.. `{seed.DisplayName}  ({seed.Rarity})`
					.. (if seasonEnd then "  ★" else ""),
				Subtitle = `Grows {Format.Time(Economy.GrowSeconds(seed.Id, ctx.State.Upgrades.Growth))} • +{Format.Number(
					seed.Income
				)}/s • {left} left • own {owned}{limited}`,
				SwatchColor = RarityConfig[seed.Rarity].Color,
				Sprout = { SeedId = seed.Id },
				ButtonText = if left > 0 then Format.Number(seed.Price) else "Sold out",
				ButtonColor = if affordable then Theme.Good else Theme.Bad,
				ButtonEnabled = left > 0,
				LayoutOrder = if item.Special then 0 else i,
				OnClick = function()
					Remotes.FireServer("BuySeed", seed.Id)
				end,
				Parent = ctx.List,
			})
		end
		-- Only shown once the product exists (Id 0 = not created yet); a dead button would just eat rows.
		local restock = MonetizationConfig.Products.SeedRestock
		if restock.Id ~= 0 then
			footerButton(ctx, `Restock now ({restock.PriceLabel})`, Theme.Gold, true, function()
				MarketplaceService:PromptProductPurchase(player, restock.Id)
			end)
		end
	end,
}

panels.Sell = {
	Title = "Sell Booth",
	Build = function(ctx: BuildContext)
		local groups = groupInventory(ctx.State.Inventory)
		if #groups == 0 then
			emptyRow(ctx, "Your bag is empty. Harvest Sprouts to sell them here.")
		end
		local total = 0
		for i, group in groups do
			local price = Economy.SproutSellPrice(
				{ Id = "", SeedId = group.SeedId, Mutation = group.Mutation },
				(ctx.State :: any).Perks
			)
			total += price * #group.Ids
			UI.Row({
				Title = `{sproutTitle(group.SeedId, group.Mutation)}  x{#group.Ids}`,
				Subtitle = `Earns +{Format.Number(group.Income * ctx.State.Multiplier)}/s on a pedestal`,
				SwatchColor = sproutColor(group.SeedId, group.Mutation),
				Sprout = { SeedId = group.SeedId, Mutation = group.Mutation },
				ButtonText = `Sell {Format.Number(price)}`,
				ButtonColor = Theme.Gold,
				LayoutOrder = i,
				OnClick = function()
					Remotes.FireServer("SellSprout", group.Ids[1])
				end,
				Parent = ctx.List,
			})
		end
		footerButton(ctx, `Sell all for {Format.Number(total)}`, Theme.Gold, #groups > 0, function()
			Remotes.FireServer("SellAll")
		end)
	end,
}

panels.Bag = {
	Title = "Your Bag",
	Build = function(ctx: BuildContext)
		local order = 0
		ctx.Header.Text = `{#ctx.State.Inventory}/{GameConfig.MaxInventory} Sprouts`
		for _, seedId in SeedConfig.Order do
			local count = ctx.State.Seeds[seedId] or 0
			if count > 0 then
				order += 1
				local seed = SeedConfig.ById[seedId]
				UI.Row({
					Title = `{seed.DisplayName} Seed  x{count}`,
					Subtitle = "Plant it on your island's soil",
					SwatchColor = RarityConfig[seed.Rarity].Color,
					Sprout = { SeedId = seed.Id },
					LayoutOrder = order,
					Parent = ctx.List,
				})
			end
		end
		for _, group in groupInventory(ctx.State.Inventory) do
			order += 1
			local seedId = group.SeedId
			local canGraft = group.Mutation == nil and #group.Ids >= GameConfig.GraftInputCount
			UI.Row({
				Title = `{sproutTitle(group.SeedId, group.Mutation)}  x{#group.Ids}`,
				Subtitle = `Sprout • +{Format.Number(group.Income * ctx.State.Multiplier)}/s on a pedestal`
					.. (if canGraft then ` • graft {GameConfig.GraftInputCount} into 1 mutated` else ""),
				SwatchColor = sproutColor(group.SeedId, group.Mutation),
				Sprout = { SeedId = group.SeedId, Mutation = group.Mutation },
				ButtonText = if canGraft then "Graft" else nil,
				ButtonColor = Color3.fromRGB(170, 110, 230),
				ButtonEnabled = canGraft,
				OnClick = if canGraft
					then function()
						Remotes.FireServer("Graft", seedId)
					end
					else nil,
				LayoutOrder = order,
				Parent = ctx.List,
			})
		end
		if order == 0 then
			emptyRow(ctx, "Empty! Buy seeds at the Seed Stall in the hub.")
		end
	end,
}

panels.Plant = {
	Title = "Plant a Seed",
	Build = function(ctx: BuildContext)
		local tileIndex = openContext
		local order = 0
		for _, seedId in SeedConfig.Order do
			local count = ctx.State.Seeds[seedId] or 0
			if count > 0 then
				order += 1
				local seed = SeedConfig.ById[seedId]
				UI.Row({
					Title = `{seed.DisplayName}  x{count}`,
					Subtitle = `Grows in {Format.Time(Economy.GrowSeconds(seedId, ctx.State.Upgrades.Growth))} • +{Format.Number(
						seed.Income
					)}/s`,
					SwatchColor = RarityConfig[seed.Rarity].Color,
					Sprout = { SeedId = seed.Id },
					ButtonText = "Plant",
					ButtonColor = Theme.Good,
					LayoutOrder = -seed.Price,
					OnClick = function()
						Remotes.FireServer("PlantSeed", tileIndex, seedId)
						ctx.Close()
					end,
					Parent = ctx.List,
				})
			end
		end
		if order == 0 then
			emptyRow(ctx, "No seeds left - buy more at the Seed Stall in the hub.")
		end
	end,
}

panels.Place = {
	Title = "Place a Sprout",
	Build = function(ctx: BuildContext)
		local pedestalIndex = openContext
		local groups = groupInventory(ctx.State.Inventory)
		for i, group in groups do
			UI.Row({
				Title = `{sproutTitle(group.SeedId, group.Mutation)}  x{#group.Ids}`,
				Subtitle = `+{Format.Number(group.Income * ctx.State.Multiplier)}/s`,
				SwatchColor = sproutColor(group.SeedId, group.Mutation),
				Sprout = { SeedId = group.SeedId, Mutation = group.Mutation },
				ButtonText = "Place",
				ButtonColor = Theme.Good,
				LayoutOrder = i,
				OnClick = function()
					Remotes.FireServer("PlaceSprout", pedestalIndex, group.Ids[1])
					ctx.Close()
				end,
				Parent = ctx.List,
			})
		end
		if #groups == 0 then
			emptyRow(ctx, "No Sprouts in your bag - harvest a grown plant first.")
		end
	end,
}

panels.Upgrades = {
	Title = "Upgrades & Style",
	Build = function(ctx: BuildContext)
		local levels = ctx.State.Upgrades :: any
		for i, upgradeId in UpgradeConfig.Order do
			local def = UpgradeConfig.Upgrades[upgradeId]
			local level: number = levels[upgradeId] or 0
			local cost = Economy.UpgradeCost(upgradeId, level)
			if
				upgradeId == "Soil"
				and Economy.UnlockedSoil(ctx.State.Upgrades, (ctx.State :: any).Perks) >= UpgradeConfig.TotalSoil
			then
				cost = nil -- every tile is already unlocked (Green Start perk)
			end
			local detail = if upgradeId == "Soil"
				then `{Economy.UnlockedSoil(ctx.State.Upgrades, (ctx.State :: any).Perks)}/{UpgradeConfig.TotalSoil} soil tiles`
				elseif upgradeId == "Pedestals" then `{math.min(
					UpgradeConfig.BasePedestals + level,
					UpgradeConfig.TotalPedestals - UpgradeConfig.PassPedestals
				)} pedestals`
				elseif
					upgradeId == "Land"
				then `{GameConfig.IslandRadius + level * DecorConfig.LandStudsPerLevel} studs wide from the centre, {DecorConfig.MaxPiecesFor(
					level
				)} decorations`
				elseif upgradeId == "Sprite" then (if level >= 1 then "working on your island" else "not hired yet")
				elseif upgradeId == "Courier" or upgradeId == "Porter" or upgradeId == "Cart" then (if level
						>= 1
					then "working"
					else "not hired yet")
				else `{math.floor(level * UpgradeConfig.GrowthPercentPerLevel * 100)}% faster`
			UI.Row({
				Title = `{def.DisplayName}  (Lv {level}/{#def.Costs})`,
				Subtitle = `{def.Description} Now: {detail}`,
				SwatchColor = Theme.Blue,
				ButtonText = if cost then Format.Number(cost) else "MAX",
				ButtonColor = if cost and ctx.State.Coins >= cost then Theme.Good else Theme.Bad,
				ButtonEnabled = cost ~= nil,
				LayoutOrder = i,
				OnClick = function()
					Remotes.FireServer("BuyUpgrade", upgradeId)
				end,
				Parent = ctx.List,
			})
		end

		UI.Label({
			Text = "Island themes",
			Size = UDim2.new(1, 0, 0, 30),
			Color = Theme.Heading,
			Align = Enum.TextXAlignment.Left,
			LayoutOrder = 50,
			Parent = ctx.List,
		})
		local state = ctx.State :: any
		local owned = state.ThemesOwned or {}
		for i, theme in ThemeConfig.List do
			local has = owned[theme.Id] == true or theme.Price == 0
			local current = state.Theme == theme.Id
			UI.Row({
				Title = theme.Name .. (if current then "  (current)" else ""),
				Subtitle = theme.Description,
				SwatchColor = theme.Grass,
				ButtonText = if current then "Using" elseif has then "Use" else Format.Number(theme.Price),
				ButtonColor = if has
					then Theme.Blue
					elseif ctx.State.Coins >= theme.Price then Theme.Good
					else Theme.Bad,
				ButtonEnabled = not current,
				LayoutOrder = 50 + i,
				OnClick = function()
					Remotes.FireServer("SetTheme", theme.Id)
				end,
				Parent = ctx.List,
			})
		end

		UI.Label({
			Text = "Gliders",
			Size = UDim2.new(1, 0, 0, 30),
			Color = Theme.Heading,
			Align = Enum.TextXAlignment.Left,
			LayoutOrder = 80,
			Parent = ctx.List,
		})
		local gliders = state.GlidersOwned or {}
		local achievements = state.Achievements or {}
		for i, skin in GliderConfig.List do
			local has = gliders[skin.Id] == true or (skin.Price == 0 and skin.Achievement == nil)
			local earnable = skin.Achievement ~= nil and achievements[skin.Achievement] == true
			local current = state.GliderSkin == skin.Id
			local buttonText = if current
				then "Using"
				elseif has or earnable then "Use"
				elseif skin.Achievement then "Locked"
				else Format.Number(skin.Price)
			UI.Row({
				Title = skin.Name .. (if current then "  (current)" else ""),
				Subtitle = skin.Description,
				SwatchColor = skin.Wing,
				ButtonText = buttonText,
				ButtonColor = if has or earnable
					then Theme.Blue
					elseif ctx.State.Coins >= skin.Price then Theme.Good
					else Theme.Bad,
				ButtonEnabled = not current and (has or earnable or skin.Achievement == nil),
				LayoutOrder = 80 + i,
				OnClick = function()
					Remotes.FireServer("SetGlider", skin.Id)
				end,
				Parent = ctx.List,
			})
		end
	end,
}

local function rewardText(reward: RewardConfig.DailyReward, multiplier: number): string
	local parts = {}
	if reward.Coins then
		table.insert(parts, `{Format.Number(math.floor(reward.Coins * multiplier))} coins`)
	end
	if reward.Seeds then
		for seedId, count in reward.Seeds do
			table.insert(parts, `{count} {SeedConfig.ById[seedId].DisplayName} seed{if count == 1 then "" else "s"}`)
		end
	end
	return table.concat(parts, " + ")
end

panels.Daily = {
	Title = "Daily",
	Build = function(ctx: BuildContext)
		local state = ctx.State :: any
		local nextIndex = state.DailyRewardIndex or 1
		local rebirthMultiplier = Economy.RebirthMultiplier(state.Rebirths)
		ctx.Header.Text =
			`Quests and login rewards reset in {Format.Time(state.NextDailyAt - workspace:GetServerTimeNow())}`

		local function section(text: string, order: number)
			UI.Label({
				Text = text,
				Size = UDim2.new(1, 0, 0, 30),
				Color = Theme.Heading,
				Align = Enum.TextXAlignment.Left,
				LayoutOrder = order,
				Parent = ctx.List,
			})
		end

		local function dayRow(day: number, reward: RewardConfig.DailyReward, order: number)
			local isNext = day == nextIndex
			UI.Row({
				Title = `Day {day}`,
				Subtitle = rewardText(reward, rebirthMultiplier),
				SwatchColor = if isNext then Theme.Gold elseif day < nextIndex then Theme.Good else Theme.Disabled,
				ButtonText = if isNext then (if state.DailyClaimable then "Claim" else "Tomorrow") else nil,
				ButtonColor = Theme.Good,
				ButtonEnabled = isNext and state.DailyClaimable,
				LayoutOrder = order,
				OnClick = function()
					Remotes.FireServer("ClaimDaily")
				end,
				Parent = ctx.List,
			})
		end

		-- The button that opens this says "Daily Reward!", so the reward comes first.
		section(
			if state.DailyClaimable
				then `Login streak: {state.Daily.Streak} day(s) - claim today to keep it going!`
				else `Login streak: {state.Daily.Streak} day(s)`,
			0
		)
		dayRow(nextIndex, RewardConfig.DailyRewards[nextIndex], 1)

		section("Today's quests", 10)
		for i, quest in state.Quests or {} do
			local done = quest.Progress >= quest.Goal
			UI.Row({
				Title = quest.Text,
				Subtitle = `{Format.Number(math.floor(quest.Progress))}/{Format.Number(quest.Goal)} • reward {Format.Number(
					quest.Reward
				)} coins`,
				SwatchColor = if quest.Claimed then Theme.Disabled elseif done then Theme.Good else Theme.Blue,
				Progress = if quest.Claimed then nil else quest.Progress / math.max(quest.Goal, 1),
				ButtonText = if quest.Claimed then "Done" elseif done then "Claim" else "...",
				ButtonColor = Theme.Good,
				ButtonEnabled = done and not quest.Claimed,
				LayoutOrder = 10 + i,
				OnClick = function()
					Remotes.FireServer("ClaimQuest", quest.Id)
				end,
				Parent = ctx.List,
			})
		end

		section("All login rewards", 30)
		for day, reward in RewardConfig.DailyRewards do
			if day ~= nextIndex then
				dayRow(day, reward, 30 + day)
			end
		end

		local rerolls = state.QuestRerollsLeft or 0
		UI.Button({
			Text = if rerolls > 0
				then "Reroll unfinished quests (1 free today)"
				else "Reroll used - new quests tomorrow",
			Size = UDim2.fromScale(1, 1),
			Color = Theme.Blue,
			Enabled = rerolls > 0,
			OnClick = function()
				Remotes.FireServer("RerollQuests")
			end,
			Parent = ctx.Footer,
		})
	end,
}

panels.Index = {
	Title = "Sprout Index",
	Build = function(ctx: BuildContext)
		local index = ctx.State.Index or {}
		local found, total = 0, 0
		for order, seedId in SeedConfig.Order do
			local seed = SeedConfig.ById[seedId]
			local parts = {}
			local any = false
			for _, variant in RewardConfig.IndexVariants do
				total += 1
				local has = index[`{seedId}|{variant}`] == true
				if has then
					found += 1
					any = true
				end
				table.insert(parts, if has then variant else "?")
			end
			-- Best discovered variant of this seed becomes the companion.
			local bestKey: string? = nil
			local bestMutation: string? = nil
			local bestMultiplier = -1
			for _, variant in RewardConfig.IndexVariants do
				local key = `{seedId}|{variant}`
				if index[key] then
					local multiplier = Economy.MutationMultiplier(if variant == "Normal" then nil else variant)
					if multiplier > bestMultiplier then
						bestMultiplier = multiplier
						bestKey = key
						bestMutation = if variant == "Normal" then nil else variant
					end
				end
			end
			local companion = (ctx.State :: any).Companion or ""
			local isPet = bestKey ~= nil and companion == bestKey
			UI.Row({
				Title = (if any then `{seed.DisplayName}  ({seed.Rarity})` else `??? ({seed.Rarity})`)
					.. (if seed.Season then "  - Limited" else ""),
				Subtitle = table.concat(parts, "  •  "),
				SwatchColor = if any then RarityConfig[seed.Rarity].Color else Theme.Disabled,
				Sprout = { SeedId = seedId, Mutation = bestMutation, Silhouette = bestKey == nil },
				ButtonText = if isPet then "Following" elseif bestKey then "Pet" else "?",
				ButtonColor = if isPet then Theme.Blue else Theme.Good,
				ButtonEnabled = bestKey ~= nil,
				LayoutOrder = order,
				OnClick = function()
					Remotes.FireServer("SetCompanion", if isPet then "" else bestKey)
				end,
				Parent = ctx.List,
			})
		end
		ctx.Header.Text = `Discovered {found}/{total} - new ones pay coins; tap Pet to have one follow you`
	end,
}

panels.Awards = {
	Title = "Achievements",
	Build = function(ctx: BuildContext)
		local state = ctx.State :: any
		local unlocked = state.Achievements or {}
		local progress = state.AchievementProgress or {}
		local equipped = state.EquippedTitle or ""
		local done = 0
		for i, achievement in AchievementConfig.List do
			local has = unlocked[achievement.Id] == true
			if has then
				done += 1
			end
			local value = math.min(progress[achievement.Id] or 0, achievement.Goal)
			local isEquipped = equipped == achievement.Id
			UI.Row({
				Title = achievement.Name .. (if has then `  -  "{achievement.Title}"` else ""),
				Subtitle = if has
					then achievement.Description
					else `{achievement.Description} {Format.Number(value)}/{Format.Number(achievement.Goal)}`,
				SwatchColor = if has then Theme.Gold else Theme.Disabled,
				Progress = if has then nil else value / math.max(achievement.Goal, 1),
				ButtonText = if not has then "Locked" elseif isEquipped then "Unequip" else "Equip title",
				ButtonColor = if isEquipped then Theme.Blue else Theme.Good,
				ButtonEnabled = has,
				LayoutOrder = (if has then 0 else 100) + i,
				OnClick = function()
					Remotes.FireServer("EquipTitle", if isEquipped then "" else achievement.Id)
				end,
				Parent = ctx.List,
			})
		end
		ctx.Header.Text = `{done}/{#AchievementConfig.List} unlocked - equip a title to show it above your head`
	end,
}

panels.Rebirth = {
	Title = "Rebirth",
	Build = function(ctx: BuildContext)
		local cost = Economy.RebirthCost(ctx.State.Rebirths)
		local now = Economy.RebirthMultiplier(ctx.State.Rebirths)
		local nextMultiplier = Economy.RebirthMultiplier(ctx.State.Rebirths + 1)
		UI.Row({
			Title = `Rebirth #{ctx.State.Rebirths + 1}`,
			Subtitle = `Income x{now} → x{nextMultiplier} forever`,
			SwatchColor = Color3.fromRGB(255, 120, 200),
			LayoutOrder = 1,
			Parent = ctx.List,
		})
		UI.Label({
			Text = "Resets your coins, seeds, Sprouts (bag and pedestals) and upgrades.",
			Size = UDim2.new(1, 0, 0, 50),
			Color = Theme.SubText,
			Font = Theme.BodyFont,
			LayoutOrder = 2,
			Parent = ctx.List,
		})
		local tokens = (ctx.State :: any).StarTokens or 0
		local perks = (ctx.State :: any).Perks or {}
		UI.Label({
			Text = `Perks - {tokens} Star Token(s) to spend (1 per rebirth, perks are permanent)`,
			Size = UDim2.new(1, 0, 0, 30),
			Color = Theme.Heading,
			Align = Enum.TextXAlignment.Left,
			LayoutOrder = 10,
			Parent = ctx.List,
		})
		for i, perk in PerkConfig.List do
			local level = perks[perk.Id] or 0
			local maxed = level >= perk.MaxLevel
			local nextValue = perk.PerLevel * math.min(level + 1, perk.MaxLevel)
			local shown = if perk.Unit == "%" then `{math.floor(nextValue * 100 + 0.5)}%` else tostring(nextValue)
			UI.Row({
				Title = `{perk.Name}  (Lv {level}/{perk.MaxLevel})`,
				Subtitle = (
					string.gsub(perk.Description, "{value}", function()
						return shown -- function form: "%" in the text isn't treated as a capture
					end)
				),
				SwatchColor = Color3.fromRGB(255, 200, 90),
				ButtonText = if maxed then "MAX" else `{perk.Cost} token{if perk.Cost == 1 then "" else "s"}`,
				ButtonColor = if tokens >= perk.Cost then Theme.Good else Theme.Disabled,
				ButtonEnabled = not maxed and tokens >= perk.Cost,
				LayoutOrder = 10 + i,
				OnClick = function()
					Remotes.FireServer("BuyPerk", perk.Id)
				end,
				Parent = ctx.List,
			})
		end
		local affordable = ctx.State.Coins >= cost
		local text = if not affordable
			then `Need {Format.Number(cost)} coins`
			elseif confirmRebirth then "Tap again to confirm!"
			else `Rebirth for {Format.Number(cost)}`
		footerButton(
			ctx,
			text,
			if confirmRebirth then Theme.Bad else Color3.fromRGB(220, 100, 190),
			affordable,
			function()
				if confirmRebirth then
					confirmRebirth = false
					Remotes.FireServer("Rebirth")
					ctx.Close()
				else
					confirmRebirth = true
					PanelController.Refresh(nil)
				end
			end
		)
	end,
}

panels.Store = {
	Title = "Store",
	Build = function(ctx: BuildContext)
		-- Promo code box
		local codeRow = UI.new("Frame", {
			Name = "CodeRow",
			BackgroundColor3 = Theme.Row,
			Size = UDim2.new(1, 0, 0, if UI.Touch then 96 else 74),
			LayoutOrder = -1,
			Parent = ctx.List,
		}, { UI.Corner(12) })
		local box = UI.new("TextBox", {
			Name = "CodeBox",
			BackgroundColor3 = Theme.Panel,
			Size = UDim2.new(1, -170, 0, if UI.Touch then 70 else 52),
			Position = UDim2.new(0, 10, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			PlaceholderText = "Enter a code",
			Text = "",
			ClearTextOnFocus = false,
			TextColor3 = Theme.Text,
			PlaceholderColor3 = Theme.SubText,
			Font = Theme.BodyFont,
			TextScaled = true,
			Parent = codeRow,
		}, { UI.Corner(10), UI.Padding(6), UI.new("UITextSizeConstraint", { MaxTextSize = 24 }) })
		UI.Button({
			Text = "Redeem",
			Size = UDim2.fromOffset(140, if UI.Touch then 70 else 52),
			Position = UDim2.new(1, -10, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			Color = Theme.Gold,
			OnClick = function()
				if box.Text ~= "" then
					Remotes.FireServer("RedeemCode", string.sub(box.Text, 1, 24))
					box.Text = ""
				end
			end,
			Parent = codeRow,
		})
		local order = 0
		for key, item in MonetizationConfig.GamePasses do
			order += 1
			local has = ctx.State.Passes[key] == true
			UI.Row({
				Title = item.DisplayName,
				Subtitle = item.Description,
				SwatchColor = Theme.Gold,
				ButtonText = if has then "Owned" elseif item.Id == 0 then "Soon" else item.PriceLabel,
				ButtonColor = Theme.Good,
				ButtonEnabled = not has and item.Id ~= 0,
				LayoutOrder = order,
				OnClick = function()
					MarketplaceService:PromptGamePassPurchase(player, item.Id)
				end,
				Parent = ctx.List,
			})
		end
		for _, item in MonetizationConfig.Products do
			order += 1
			UI.Row({
				Title = item.DisplayName,
				Subtitle = item.Description,
				SwatchColor = Theme.Blue,
				ButtonText = if item.Id == 0 then "Soon" else item.PriceLabel,
				ButtonColor = Theme.Good,
				ButtonEnabled = item.Id ~= 0,
				LayoutOrder = order,
				OnClick = function()
					MarketplaceService:PromptProductPurchase(player, item.Id)
				end,
				Parent = ctx.List,
			})
		end
	end,
}

panels.Settings = {
	Title = "Settings",
	Build = function(ctx: BuildContext)
		local settings = ctx.State.Settings :: any
		local order = 0
		local function save(changes: { [string]: any })
			Remotes.FireServer("SaveSettings", changes)
		end
		local function toggleRow(title: string, subtitle: string, key: string)
			order += 1
			local value = settings[key] == true
			UI.Row({
				Title = title,
				Subtitle = subtitle,
				ButtonText = if value then "On" else "Off",
				ButtonColor = if value then Theme.Good else Theme.Bad,
				LayoutOrder = order,
				OnClick = function()
					save({ [key] = not value })
				end,
				Parent = ctx.List,
			})
		end
		local function volumeRow(title: string, key: string)
			order += 1
			local value = settings[key] or 1
			-- Tap to step through 100% -> 75% -> 50% -> 25% -> 100%.
			local nextValue = if value > 0.8 then 0.75 elseif value > 0.6 then 0.5 elseif value > 0.3 then 0.25 else 1
			UI.Row({
				Title = title,
				Subtitle = "Tap to change",
				ButtonText = `{math.floor(value * 100 + 0.5)}%`,
				ButtonColor = Theme.Blue,
				LayoutOrder = order,
				OnClick = function()
					save({ [key] = nextValue })
				end,
				Parent = ctx.List,
			})
		end
		toggleRow("Music", "Background music", "Music")
		volumeRow("Music volume", "MusicVolume")
		toggleRow("Sound effects", "Clicks, coins, harvests", "Sfx")
		volumeRow("Sound effects volume", "SfxVolume")
		order += 1
		local high = settings.Scenery ~= "Low"
		UI.Row({
			Title = "Scenery",
			Subtitle = "Low hides distant islands, birds and motes (faster on older phones)",
			ButtonText = if high then "High" else "Low",
			ButtonColor = if high then Theme.Good else Theme.Disabled,
			LayoutOrder = order,
			OnClick = function()
				save({ Scenery = if high then "Low" else "High" })
			end,
			Parent = ctx.List,
		})
		toggleRow("Player titles", "Show achievement titles above other players", "ShowTitles")
		toggleRow("Reduce motion", "Stop Sprout bobbing and floating coin numbers", "ReduceMotion")
		order += 1
		UI.Row({
			Title = "How to play",
			Subtitle = "A short guide to everything in the game",
			SwatchColor = Theme.Accent,
			ButtonText = "Open",
			ButtonColor = Theme.Accent,
			LayoutOrder = order,
			OnClick = function()
				PanelController.Open(nil, "Help")
			end,
			Parent = ctx.List,
		})
		-- Roblox's own invite prompt (no reward attached).
		order += 1
		UI.Row({
			Title = "Invite friends",
			Subtitle = "Raid, race and trade together",
			SwatchColor = Theme.Blue,
			ButtonText = "Invite",
			ButtonColor = Theme.Blue,
			LayoutOrder = order,
			OnClick = function()
				task.spawn(function()
					local localPlayer = Players.LocalPlayer
					local ok, canInvite = pcall(SocialService.CanSendGameInviteAsync, SocialService, localPlayer)
					if ok and canInvite then
						pcall(SocialService.PromptGameInvite, SocialService, localPlayer)
					end
				end)
			end,
			Parent = ctx.List,
		})
	end,
}

-- A short guide to every system, opened from Settings.
local HELP: { { string } } = {
	{ "🌻", "Buy seeds", "Visit the Seed Stall in the hub. The Sky Merchant restocks it every few minutes." },
	{ "🌱", "Plant and harvest", "Plant seeds on your island's soil, wait, then harvest the Sprout." },
	{ "💰", "Earn coins", "Sprouts on pedestals earn coins every second. Sell spares at the Sell Booth." },
	{ "⛅", "Weather and night", "Rain, snow, gold dust and night can mutate growing Sprouts into pricier ones." },
	{ "🪂", "Glide", "Jump off any island to glide. Updraft pads launch you; Wind Rings speed you up." },
	{ "🥷", "Raid", "Steal a Sprout from another island and glide it home. Get touched and you drop it!" },
	{ "🛡", "Defend", "Raise your Bloom Shield, set Thornvine Snares on pedestals, and tag thieves." },
	{
		"🎯",
		"Bounties",
		"Stealing puts a WANTED price on your head. Gust a wanted gardener to collect it from their coins.",
	},
	{ "💨", "Gust", "Blast others back with Q or the Gust button. It knocks a Sprout out of a thief's hands!" },
	{ "🧬", "Graft", "Three plain Sprouts of one kind graft into one mutated Sprout (Bag menu)." },
	{ "🏁", "Sky Race", "Start at the flag in the hub and glide through every gold ring. Beat your time!" },
	{ "🤝", "Trade and like", "Hold the prompt on a player to trade. Like islands at their heart post." },
	{
		"🎨",
		"Decorate",
		"Buy pieces in Decor and place them on your island. Move, turn, resize and paint them freely.",
	},
	{ "🌟", "Rebirth", "Reset for a permanent income boost and a Star Token to spend on perks." },
	{ "🎁", "Daily", "Login rewards and three quests refresh every day. Events run on weekends and seasons." },
}

panels.Help = {
	Title = "How to play",
	Build = function(ctx: BuildContext)
		ctx.Header.Text = "Everything there is to do in Sky Orchard"
		for i, entry in HELP do
			local row = UI.Row({
				Title = entry[2],
				Subtitle = entry[3],
				SwatchColor = Theme.PanelLight,
				LayoutOrder = i,
				Parent = ctx.List,
			})
			local swatch = row:FindFirstChild("Swatch")
			if swatch then
				local shine = swatch:FindFirstChild("Shine")
				if shine then
					shine:Destroy()
				end
				UI.new("TextLabel", {
					Name = "Emoji",
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(0.76, 0.76),
					Position = UDim2.fromScale(0.5, 0.5),
					AnchorPoint = Vector2.new(0.5, 0.5),
					Text = entry[1],
					TextScaled = true,
					Font = Theme.Font,
					TextColor3 = Theme.Ink,
					Parent = swatch,
				})
			end
			-- Guide text is longer than a normal subtitle: let it wrap onto two lines.
			local subtitle = row:FindFirstChild("Subtitle")
			if subtitle and subtitle:IsA("TextLabel") then
				subtitle.TextWrapped = true
				subtitle.Size = UDim2.new(1, -84, 0, if UI.Touch then 46 else 36)
				subtitle.Position = UDim2.fromOffset(72, if UI.Touch then 46 else 38)
				subtitle.TextYAlignment = Enum.TextYAlignment.Top
			end
		end
	end,
}

-- Framework -------------------------------------------------------------------------------------

local function clear()
	for _, child in list:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
	for _, child in footer:GetChildren() do
		child:Destroy()
	end
end

-- Lets other controllers add panels (e.g. TradeController's "Trade").
function PanelController.RegisterPanel(_self: any, name: string, def: PanelDef)
	panels[name] = def
end

function PanelController.OpenName(_self: any): string?
	return openName
end

function PanelController.Close(_self: any)
	if openName == nil then
		return
	end
	local closing = panels[openName]
	openName = nil
	if UI.Touch then
		HudController:SetMenusVisible(true)
	end
	if closing and closing.OnClose then
		task.spawn(closing.OnClose)
	end
	confirmRebirth = false
	root.Visible = false
	HudController:SetActiveMenu(nil)
	clear()
	ContextActionService:UnbindAction("SkyOrchardClosePanel")
	if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(root) then
		GuiService.SelectedObject = nil
	end
end

function PanelController.Refresh(_self: any)
	local name = openName
	local state = StateController.State
	if name == nil or state == nil then
		return
	end
	local def = panels[name]
	local scroll = list.CanvasPosition
	clear()
	headerLabel.Text = ""
	titleLabel.Text = def.Title
	local style = PANEL_STYLE[name] or DEFAULT_STYLE
	iconLabel.Text = style.Icon
	band.BackgroundColor3 = style.Color
	bandSquare.BackgroundColor3 = style.Color
	def.Build({
		List = list,
		Footer = footer,
		Header = headerLabel,
		State = state,
		Close = function()
			PanelController.Close(nil)
		end,
	})
	footer.Visible = #footer:GetChildren() > 0
	local listTop = BAND_HEIGHT + 38
	list.Size = if footer.Visible
		then UDim2.new(1, -24, 1, -(listTop + 20 + FOOTER_HEIGHT))
		else UDim2.new(1, -24, 1, -(listTop + 12))
	list.CanvasPosition = scroll
	if
		UserInputService.GamepadEnabled
		and (GuiService.SelectedObject == nil or not GuiService.SelectedObject:IsDescendantOf(root))
	then
		for _, descendant in root:GetDescendants() do
			if descendant:IsA("GuiButton") and descendant.Selectable and descendant.Name ~= "Close" then
				GuiService.SelectedObject = descendant
				break
			end
		end
	end
end

function PanelController.Open(self: any, name: string, context: number?)
	if panels[name] == nil then
		return
	end
	if openName ~= name then
		confirmRebirth = false
		list.CanvasPosition = Vector2.zero
	end
	local wasOpen = openName ~= nil
	openName = name
	openContext = context or 0
	fitToScreen()
	root.Visible = true
	HudController:SetActiveMenu(name)
	local state = StateController.State
	if not wasOpen and not (state and state.Settings.ReduceMotion) then
		openScale.Scale = 0.9
		TweenService:Create(openScale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Scale = 1,
		}):Play()
	else
		openScale.Scale = 1
	end
	if UI.Touch then
		HudController:SetMenusVisible(false)
	end
	ContextActionService:BindAction("SkyOrchardClosePanel", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			PanelController.Close(self)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.ButtonB)
	PanelController.Refresh(self)
end

function PanelController.IsOpen(_self: any): boolean
	return openName ~= nil
end

function PanelController.Init(self: any, controllers: any)
	StateController = controllers.StateController
	HudController = controllers.HudController

	local gui = HudController:GetGui()
	root = UI.new("Frame", {
		Name = "Panel",
		BackgroundColor3 = Theme.Panel,
		Size = UDim2.fromOffset(600, 520),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Visible = false,
		ZIndex = 5,
		Parent = gui,
	}, { UI.Corner(22), UI.Stroke(Theme.Ink, 3) })
	openScale = UI.new("UIScale", { Name = "OpenScale", Parent = root })

	-- Coloured header band (rounded on top, squared off below by a filler strip).
	band = UI.new("Frame", {
		Name = "Band",
		BackgroundColor3 = Theme.Accent,
		Size = UDim2.new(1, 0, 0, BAND_HEIGHT),
		Parent = root,
	}, { UI.Corner(22) })
	bandSquare = UI.new("Frame", {
		Name = "BandSquare",
		BackgroundColor3 = Theme.Accent,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 24),
		Position = UDim2.fromOffset(0, BAND_HEIGHT - 24),
		Parent = root,
	})
	UI.new("Frame", {
		Name = "BandLine",
		BackgroundColor3 = Theme.Ink,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 3),
		Position = UDim2.fromOffset(0, BAND_HEIGHT),
		Parent = root,
	})
	iconLabel = UI.new("TextLabel", {
		Name = "Icon",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(44, 44),
		Position = UDim2.fromOffset(16, 9),
		Text = "",
		TextColor3 = Theme.OnColor,
		Font = Theme.Font,
		TextScaled = true,
		ZIndex = 2,
		Parent = root,
	})
	titleLabel = UI.new("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -160, 0, 42),
		Position = UDim2.fromOffset(68, 10),
		Text = "",
		TextColor3 = Theme.OnColor,
		Font = Theme.Font,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 2,
		Parent = root,
	}, { UI.TextStroke(2), UI.new("UITextSizeConstraint", { MaxTextSize = 36 }) })
	headerLabel = UI.Label({
		Name = "Header",
		Text = "",
		Size = UDim2.new(1, -40, 0, 24),
		Position = UDim2.fromOffset(20, BAND_HEIGHT + 9),
		Color = Theme.SubText,
		Font = Theme.BodyFont,
		Align = Enum.TextXAlignment.Left,
		Parent = root,
	})
	local close = UI.Button({
		Name = "Close",
		Text = "X",
		Size = if UI.Touch then UDim2.fromOffset(64, 56) else UDim2.fromOffset(50, 46),
		Position = UDim2.new(1, -10, 0, if UI.Touch then 3 else 8),
		AnchorPoint = Vector2.new(1, 0),
		Color = Theme.Bad,
		OnClick = function()
			PanelController.Close(self)
		end,
		Parent = root,
	})
	close.ZIndex = 3
	list = UI.new("ScrollingFrame", {
		Name = "List",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -24, 1, -180),
		Position = UDim2.fromOffset(12, BAND_HEIGHT + 38),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = Theme.Ink,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = root,
	}, {
		UI.new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		-- Room for the row cards' outlines, which draw outside their frames.
		UI.new("UIPadding", {
			PaddingRight = UDim.new(0, 12),
			PaddingLeft = UDim.new(0, 2),
			PaddingTop = UDim.new(0, 2),
			PaddingBottom = UDim.new(0, 2),
		}),
	})
	footer = UI.new("Frame", {
		Name = "Footer",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -24, 0, FOOTER_HEIGHT),
		Position = UDim2.new(0, 12, 1, -12),
		AnchorPoint = Vector2.new(0, 1),
		Parent = root,
	})

	StateController.Changed:Connect(function()
		PanelController.Refresh(self)
	end)
	-- Coins tick every second; refreshing that often would eat taps, so throttle it.
	local lastCoinRefresh = 0
	StateController.CoinsChanged:Connect(function()
		if openName ~= nil and os.clock() - lastCoinRefresh >= 2 then
			lastCoinRefresh = os.clock()
			PanelController.Refresh(self)
		end
	end)
	StateController.StockChanged:Connect(function()
		if openName == "Shop" then
			PanelController.Refresh(self)
		end
	end)
end

function PanelController.Start(self: any)
	Remotes.OnClientEvent("OpenPanel", function(name: string)
		PanelController.Open(self, name)
	end)
	Remotes.OnClientEvent("OpenPicker", function(kind: string, context: number)
		local state: Types.PlayerState? = StateController.State
		local groups = if kind == "Place" and state then groupInventory(state.Inventory) else {}
		if #groups == 1 then
			Remotes.FireServer("PlaceSprout", context, groups[1].Ids[1]) -- nothing to choose
			return
		end
		PanelController.Open(self, kind, context)
	end)
	-- Keep the Seed Stall restock timer ticking without rebuilding the rows.
	while true do
		task.wait(1)
		local stock = StateController.Stock
		if openName == "Shop" and stock then
			headerLabel.Text =
				`Sky Merchant returns in {Format.Time(stock.NextRestockAt - workspace:GetServerTimeNow())}`
		end
	end
end

return PanelController
