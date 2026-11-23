--!strict
-- StateController: the client's read-only copy of its own player state and the Seed Stall stock.
-- Changed fires on every full PlayerState snapshot or coin change; StockChanged on shop restocks.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local Signal = require(Shared.Util.Signal)
local Types = require(Shared.Types)

local StateController = {
	State = nil :: Types.PlayerState?,
	Stock = nil :: Types.ShopStock?,
	Changed = Signal.new(), -- full snapshot arrived
	CoinsChanged = Signal.new(), -- only the coin balance changed (every income tick)
	StockChanged = Signal.new(),
}

local player = Players.LocalPlayer

-- Yields until the first state snapshot arrives.
function StateController.Wait(_self: any): Types.PlayerState
	while StateController.State == nil do
		task.wait(0.1)
	end
	return StateController.State :: Types.PlayerState
end

function StateController.Init(_self: any)
	Remotes.OnClientEvent("PlayerState", function(state: Types.PlayerState)
		local coins = player:GetAttribute("Coins")
		if typeof(coins) == "number" then
			state.Coins = coins
		end
		StateController.State = state
		StateController.Changed:Fire()
	end)
	Remotes.OnClientEvent("ShopStock", function(stock: Types.ShopStock)
		StateController.Stock = stock
		StateController.StockChanged:Fire()
	end)
	player:GetAttributeChangedSignal("Coins"):Connect(function()
		local state = StateController.State
		local coins = player:GetAttribute("Coins")
		if state and typeof(coins) == "number" then
			state.Coins = coins
			StateController.CoinsChanged:Fire()
		end
	end)
end

function StateController.Start(_self: any)
	Remotes.FireServer("RequestState")
end

return StateController
