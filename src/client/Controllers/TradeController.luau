--!strict
-- TradeController: trade invites (a small popup with Accept / Decline) and the Trade panel.
-- The server owns the session; this only renders TradeUpdate snapshots and sends intents.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local SeedConfig = require(Shared.Config.SeedConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local MutationConfig = require(Shared.Config.MutationConfig)
local Economy = require(Shared.Economy)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local UI = require(script.Parent.Parent:WaitForChild("UI"))

local Theme = UI.Theme

type Session = {
	PartnerName: string,
	MyOffer: { Types.SproutRecord },
	TheirOffer: { Types.SproutRecord },
	MyAccepted: boolean,
	TheirAccepted: boolean,
	CountdownEndsAt: number?,
}

local TradeController = {
	Session = nil :: Session?,
}

local PanelController: any
local HudController: any
local invitePopup: Frame? = nil

local function sproutName(record: Types.SproutRecord): string
	local seed = SeedConfig.ById[record.SeedId]
	local name = if seed then seed.DisplayName else record.SeedId
	return if record.Mutation then `{MutationConfig[record.Mutation].DisplayName} {name}` else name
end

local function sproutColor(record: Types.SproutRecord): Color3
	if record.Mutation then
		return MutationConfig[record.Mutation].Color
	end
	local seed = SeedConfig.ById[record.SeedId]
	return if seed then RarityConfig[seed.Rarity].Color else Color3.new(1, 1, 1)
end

local function offerIds(session: Session): { string }
	local ids = {}
	for _, record in session.MyOffer do
		table.insert(ids, record.Id)
	end
	return ids
end

local function sectionLabel(ctx: any, text: string, order: number)
	UI.Label({
		Text = text,
		Size = UDim2.new(1, 0, 0, 30),
		Color = Theme.Heading,
		Align = Enum.TextXAlignment.Left,
		LayoutOrder = order,
		Parent = ctx.List,
	})
end

local function buildPanel(ctx: any)
	local session = TradeController.Session
	if session == nil then
		ctx.Header.Text = "No trade running."
		return
	end
	local now = workspace:GetServerTimeNow()
	if session.CountdownEndsAt then
		ctx.Header.Text = `Both accepted - trading in {math.max(0, math.ceil(session.CountdownEndsAt - now))}...`
	else
		ctx.Header.Text = `Trading with {session.PartnerName}`
			.. (if session.TheirAccepted then " (they accepted)" else "")
	end

	local order = 0
	local function nextOrder(): number
		order += 1
		return order
	end

	sectionLabel(ctx, `Your offer ({#session.MyOffer}/{GameConfig.TradeMaxSlots})`, nextOrder())
	for _, record in session.MyOffer do
		UI.Row({
			Title = sproutName(record),
			Subtitle = `+{Format.Number(Economy.SproutIncome(record))}/s base`,
			SwatchColor = sproutColor(record),
			Sprout = { SeedId = record.SeedId, Mutation = record.Mutation },
			ButtonText = "Remove",
			ButtonColor = Theme.Bad,
			LayoutOrder = nextOrder(),
			OnClick = function()
				local ids = {}
				for _, id in offerIds(session) do
					if id ~= record.Id then
						table.insert(ids, id)
					end
				end
				Remotes.FireServer("TradeOffer", ids)
			end,
			Parent = ctx.List,
		})
	end

	sectionLabel(ctx, `{session.PartnerName}'s offer ({#session.TheirOffer})`, nextOrder())
	if #session.TheirOffer == 0 then
		UI.Label({
			Text = "Nothing yet.",
			Size = UDim2.new(1, 0, 0, 30),
			Color = Theme.SubText,
			Font = Theme.BodyFont,
			LayoutOrder = nextOrder(),
			Parent = ctx.List,
		})
	end
	for _, record in session.TheirOffer do
		UI.Row({
			Title = sproutName(record),
			Subtitle = `+{Format.Number(Economy.SproutIncome(record))}/s base`,
			SwatchColor = sproutColor(record),
			Sprout = { SeedId = record.SeedId, Mutation = record.Mutation },
			LayoutOrder = nextOrder(),
			Parent = ctx.List,
		})
	end

	sectionLabel(ctx, "Add from your bag", nextOrder())
	local offered: { [string]: boolean } = {}
	for _, record in session.MyOffer do
		offered[record.Id] = true
	end
	local full = #session.MyOffer >= GameConfig.TradeMaxSlots
	local shown = 0
	for _, record in ctx.State.Inventory do
		if not offered[record.Id] and shown < 30 then
			shown += 1
			UI.Row({
				Title = sproutName(record),
				Subtitle = `+{Format.Number(Economy.SproutIncome(record))}/s base`,
				SwatchColor = sproutColor(record),
				Sprout = { SeedId = record.SeedId, Mutation = record.Mutation },
				ButtonText = "Add",
				ButtonColor = Theme.Good,
				ButtonEnabled = not full,
				LayoutOrder = nextOrder(),
				OnClick = function()
					local ids = offerIds(session)
					table.insert(ids, record.Id)
					Remotes.FireServer("TradeOffer", ids)
				end,
				Parent = ctx.List,
			})
		end
	end

	UI.Button({
		Text = if session.MyAccepted then "Accepted - tap to undo" else "Accept trade",
		Size = UDim2.fromScale(1, 1),
		Color = if session.MyAccepted then Theme.Blue else Theme.Good,
		OnClick = function()
			Remotes.FireServer("TradeAccept", not session.MyAccepted)
		end,
		Parent = ctx.Footer,
	})
end

local function closeInvite()
	if invitePopup then
		invitePopup:Destroy()
		invitePopup = nil
	end
end

local function showInvite(fromUserId: number, fromName: string)
	closeInvite()
	local popup = UI.new("Frame", {
		Name = "TradeInvite",
		BackgroundColor3 = Theme.Panel,
		Size = UDim2.fromOffset(440, 130),
		Position = UDim2.new(0.5, 0, 0, 230),
		AnchorPoint = Vector2.new(0.5, 0),
		ZIndex = 6,
		Parent = HudController:GetGui(),
	}, { UI.Corner(16), UI.Stroke(Color3.new(0, 0, 0), 3) }) :: Frame
	invitePopup = popup
	UI.Label({
		Text = `{fromName} wants to trade!`,
		Size = UDim2.new(1, -24, 0, 40),
		Position = UDim2.fromOffset(12, 10),
		Parent = popup,
	})
	local function respond(accept: boolean)
		Remotes.FireServer("TradeRespond", fromUserId, accept)
		closeInvite()
	end
	UI.Button({
		Text = "Accept",
		Size = UDim2.new(0.5, -18, 0, 58),
		Position = UDim2.new(0, 12, 1, -12),
		AnchorPoint = Vector2.new(0, 1),
		Color = Theme.Good,
		OnClick = function()
			respond(true)
		end,
		Parent = popup,
	})
	UI.Button({
		Text = "Decline",
		Size = UDim2.new(0.5, -18, 0, 58),
		Position = UDim2.new(1, -12, 1, -12),
		AnchorPoint = Vector2.new(1, 1),
		Color = Theme.Bad,
		OnClick = function()
			respond(false)
		end,
		Parent = popup,
	})
	task.delay(GameConfig.TradeInviteSeconds, function()
		if invitePopup == popup then
			closeInvite()
		end
	end)
end

function TradeController.Init(_self: any, controllers: any)
	PanelController = controllers.PanelController
	HudController = controllers.HudController
end

function TradeController.Start(_self: any)
	PanelController:RegisterPanel("Trade", {
		Title = "Trade",
		Build = buildPanel,
		OnClose = function()
			if TradeController.Session then
				Remotes.FireServer("TradeCancel")
			end
		end,
	})
	Remotes.OnClientEvent("TradeInvite", showInvite)
	Remotes.OnClientEvent("TradeUpdate", function(session: Session?)
		local hadSession = TradeController.Session ~= nil
		TradeController.Session = session
		if session then
			closeInvite()
			if PanelController:OpenName() ~= "Trade" then
				if PanelController:IsOpen() then
					PanelController:Close()
				end
				PanelController:Open("Trade")
			else
				PanelController:Refresh()
			end
		elseif hadSession and PanelController:OpenName() == "Trade" then
			PanelController:Close()
		end
	end)
	-- Keep the countdown text ticking.
	while true do
		task.wait(0.5)
		local session = TradeController.Session
		if session and session.CountdownEndsAt and PanelController:OpenName() == "Trade" then
			PanelController:Refresh()
		end
	end
end

return TradeController
