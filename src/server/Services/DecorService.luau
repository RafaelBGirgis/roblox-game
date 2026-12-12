--!strict
-- DecorService: island decorations (DecorConfig, Shared.DecorModels).
-- ProfileData.Decor is a list of { Id, Piece, X, Z, Rot, Scale, Color } in island-local coordinates.
-- Remotes: DecorPlace buys and places a piece, DecorUpdate moves / turns / resizes / recolours one,
-- DecorRemove takes one away for a partial refund. Every value is validated here: only the owner can
-- change their island, positions must pass DecorConfig.CanPlace, rotation snaps to RotationStep and
-- scale is clamped to the piece's range.
-- Each island model gets a "Decor" folder; models carry DecorId / Piece / Rot / Scale / Color attributes
-- so the owner's client can pick and edit them without any extra state.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DecorConfig = require(Shared.Config.DecorConfig)
local DecorModels = require(Shared.DecorModels)
local Format = require(Shared.Util.Format)
local Remotes = require(Shared.Remotes)
local Types = require(Shared.Types)
local Validate = require(Shared.Util.Validate)

local DecorService = {}

local DataService: any
local PlotService: any
local FunnelService: any
local AchievementService: any

type Entry = Types.DecorRecord

local function folderOf(plot: any): Folder
	local folder = plot.Model:FindFirstChild("Decor")
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = "Decor"
		folder.Parent = plot.Model
	end
	return folder :: Folder
end

local function build(plot: any, entry: Entry)
	local piece = DecorConfig.ById[entry.Piece]
	if piece == nil then
		return
	end
	local folder = folderOf(plot)
	local old = folder:FindFirstChild(entry.Id)
	if old then
		old:Destroy()
	end
	local color = DecorConfig.Palette[entry.Color] or DecorConfig.Palette[1]
	local model = DecorModels.Build(entry.Piece, color)
	model.Name = entry.Id
	model:ScaleTo(entry.Scale)
	model:PivotTo(plot.Center * CFrame.new(entry.X, 0, entry.Z) * CFrame.Angles(0, math.rad(entry.Rot), 0))
	model:SetAttribute("DecorId", entry.Id)
	model:SetAttribute("Piece", entry.Piece)
	model:SetAttribute("X", entry.X)
	model:SetAttribute("Z", entry.Z)
	model:SetAttribute("Rot", entry.Rot)
	model:SetAttribute("Scale", entry.Scale)
	model:SetAttribute("Color", entry.Color)
	model.Parent = folder
end

local function render(plot: any)
	local folder = folderOf(plot)
	folder:ClearAllChildren()
	local owner = plot.Owner
	local data: Types.ProfileData? = if owner then DataService:GetData(owner) else nil
	if data == nil then
		return
	end
	for i, entry in data.Decor do
		build(plot, entry)
		if i % 10 == 0 then
			task.wait() -- spread a big island over a few frames
		end
	end
end

-- Returns cleaned placement values, or nil if anything is out of bounds.
local function clean(
	pieceId: string,
	x: unknown,
	z: unknown,
	rot: unknown,
	scale: unknown,
	color: unknown,
	land: number
): (number?, number?, number?, number?, number?)
	local piece = DecorConfig.ById[pieceId]
	if
		piece == nil
		or not Validate.Number(x, -DecorConfig.MaxRadiusFor(land), DecorConfig.MaxRadiusFor(land))
		or not Validate.Number(z, -DecorConfig.MaxRadiusFor(land), DecorConfig.MaxRadiusFor(land))
		or not Validate.Number(rot, -720, 720)
		or not Validate.Number(scale, 0.1, 10)
		or not Validate.Integer(color, 1, #DecorConfig.Palette)
	then
		return nil, nil, nil, nil, nil
	end
	local cleanX = math.round((x :: number) * 10) / 10
	local cleanZ = math.round((z :: number) * 10) / 10
	if not DecorConfig.CanPlace(cleanX, cleanZ, land) then
		return nil, nil, nil, nil, nil
	end
	local step = DecorConfig.RotationStep
	local cleanRot = (math.round((rot :: number) / step) * step) % 360
	local cleanScale = math.clamp(math.round((scale :: number) * 10) / 10, piece.MinScale, piece.MaxScale)
	return cleanX, cleanZ, cleanRot, cleanScale, color :: number
end

local function place(
	player: Player,
	pieceId: string,
	x: unknown,
	z: unknown,
	rot: unknown,
	scale: unknown,
	color: unknown
)
	local data: Types.ProfileData? = DataService:GetData(player)
	local plot = PlotService:GetPlot(player)
	local piece = DecorConfig.ById[pieceId]
	if data == nil or plot == nil or piece == nil then
		return
	end
	local maxPieces = DecorConfig.MaxPiecesFor(data.Upgrades.Land)
	if #data.Decor >= maxPieces then
		Remotes.FireClient(
			"Notify",
			player,
			`Your island is full ({maxPieces} pieces). The Bigger Island upgrade adds room.`,
			"Bad"
		)
		return
	end
	local cleanX, cleanZ, cleanRot, cleanScale, cleanColor =
		clean(pieceId, x, z, rot, scale, color, data.Upgrades.Land or 0)
	if cleanX == nil then
		Remotes.FireClient("Notify", player, "That piece can't go there.", "Bad")
		return
	end
	if not DataService:SpendCoins(player, piece.Price) then
		Remotes.FireClient("Notify", player, `You need {Format.Number(piece.Price)} coins for a {piece.Name}.`, "Bad")
		Remotes.FireClient("Effect", player, "Error")
		return
	end
	local entry: Entry = {
		Id = HttpService:GenerateGUID(false),
		Piece = pieceId,
		X = cleanX,
		Z = cleanZ :: number,
		Rot = cleanRot :: number,
		Scale = cleanScale :: number,
		Color = cleanColor :: number,
	}
	table.insert(data.Decor, entry)
	build(plot, entry)
	DataService:MarkDirty(player)
	Remotes.FireClient("Effect", player, "Pop")
	if FunnelService then
		FunnelService:Economy(player, "Sink", piece.Price, "Shop", `Decor_{pieceId}`)
	end
	if AchievementService then
		AchievementService:Track(player, "Decor", 1)
	end
end

local function find(data: Types.ProfileData, id: string): (number?, Entry?)
	for i, entry in data.Decor do
		if entry.Id == id then
			return i, entry
		end
	end
	return nil, nil
end

local function update(player: Player, id: string, x: unknown, z: unknown, rot: unknown, scale: unknown, color: unknown)
	local data: Types.ProfileData? = DataService:GetData(player)
	local plot = PlotService:GetPlot(player)
	if data == nil or plot == nil then
		return
	end
	local _, entry = find(data, id)
	if entry == nil then
		return
	end
	local cleanX, cleanZ, cleanRot, cleanScale, cleanColor =
		clean(entry.Piece, x, z, rot, scale, color, data.Upgrades.Land or 0)
	if cleanX == nil then
		Remotes.FireClient("Notify", player, "That piece can't go there.", "Bad")
		build(plot, entry) -- snap the owner's view back
		return
	end
	entry.X = cleanX
	entry.Z = cleanZ :: number
	entry.Rot = cleanRot :: number
	entry.Scale = cleanScale :: number
	entry.Color = cleanColor :: number
	build(plot, entry)
	DataService:MarkDirty(player)
end

local function remove(player: Player, id: string)
	local data: Types.ProfileData? = DataService:GetData(player)
	local plot = PlotService:GetPlot(player)
	if data == nil or plot == nil then
		return
	end
	local index, entry = find(data, id)
	if index == nil or entry == nil then
		return
	end
	table.remove(data.Decor, index)
	local model = folderOf(plot):FindFirstChild(id)
	if model then
		model:Destroy()
	end
	local piece = DecorConfig.ById[entry.Piece]
	local refund = if piece then math.floor(piece.Price * DecorConfig.RefundFraction) else 0
	if refund > 0 then
		DataService:AddCoins(player, refund)
	end
	DataService:MarkDirty(player)
	Remotes.FireClient("Notify", player, `Removed - {Format.Number(refund)} coins back.`, "Info")
end

-- Re-renders a player's decorations (BotService uses it after decorating a bot's island).
function DecorService.RefreshPlayer(_self: any, player: Player)
	local plot = PlotService:GetPlot(player)
	if plot then
		render(plot)
	end
end

function DecorService.Init(_self: any, services: any)
	DataService = services.DataService
	PlotService = services.PlotService
	FunnelService = services.FunnelService
	AchievementService = services.AchievementService
	PlotService.PlotAssigned:Connect(function(_player: Player, plot: any)
		render(plot)
	end)
	PlotService.PlotReleased:Connect(function(_player: Player, plot: any)
		folderOf(plot):ClearAllChildren()
	end)
end

function DecorService.Start(_self: any)
	Remotes.OnServerEvent(
		"DecorPlace",
		function(player: Player, pieceId: unknown, x: unknown, z: unknown, rot: unknown, scale: unknown, color: unknown)
			if Validate.Key(pieceId, DecorConfig.ById) then
				place(player, pieceId :: string, x, z, rot, scale, color)
			end
		end
	)
	Remotes.OnServerEvent(
		"DecorUpdate",
		function(player: Player, id: unknown, x: unknown, z: unknown, rot: unknown, scale: unknown, color: unknown)
			if Validate.String(id, 64) then
				update(player, id :: string, x, z, rot, scale, color)
			end
		end
	)
	Remotes.OnServerEvent("DecorRemove", function(player: Player, id: unknown)
		if Validate.String(id, 64) then
			remove(player, id :: string)
		end
	end)
end

return DecorService
