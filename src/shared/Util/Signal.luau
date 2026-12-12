--!strict
-- Minimal signal. Handlers run in their own thread (task.spawn) so one yielding handler never blocks others.
local Signal = {}
Signal.__index = Signal

export type Connection = { Disconnect: () -> () }

type Handler = { Fn: (...any) -> (), Connected: boolean }

export type Signal = typeof(setmetatable({} :: { _handlers: { Handler } }, Signal))

function Signal.new(): Signal
	return setmetatable({ _handlers = {} }, Signal)
end

function Signal.Connect(self: Signal, fn: (...any) -> ()): Connection
	local handlers = self._handlers
	local handler: Handler = { Fn = fn, Connected = true }
	table.insert(handlers, handler)
	return {
		Disconnect = function()
			handler.Connected = false
			local index = table.find(handlers, handler)
			if index then
				table.remove(handlers, index)
			end
		end,
	}
end

function Signal.Fire(self: Signal, ...: any)
	for _, handler in table.clone(self._handlers) do
		if handler.Connected then
			task.spawn(handler.Fn, ...)
		end
	end
end

return Signal
