--!strict
-- Minimal pure-Luau signal. Handlers run in their own thread so a yielding or
-- erroring handler never blocks or breaks the code that fired the signal.

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

export type Signal<T...> = {
	Connect: (self: Signal<T...>, handler: (T...) -> ()) -> Connection,
	Once: (self: Signal<T...>, handler: (T...) -> ()) -> Connection,
	Wait: (self: Signal<T...>) -> T...,
	Fire: (self: Signal<T...>, T...) -> (),
	DisconnectAll: (self: Signal<T...>) -> (),
	Destroy: (self: Signal<T...>) -> (),
}

local Signal = {}

function Signal.new<T...>(): Signal<T...>
	local handlers: { [Connection]: (T...) -> () } = {}
	local self = {} :: Signal<T...>

	local function connect(handler: (T...) -> ()): Connection
		local connection = {} :: Connection
		connection.Connected = true
		function connection.Disconnect(conn: Connection)
			conn.Connected = false
			handlers[conn] = nil
		end
		handlers[connection] = handler
		return connection
	end

	function self.Connect(_: Signal<T...>, handler: (T...) -> ()): Connection
		return connect(handler)
	end

	function self.Once(_: Signal<T...>, handler: (T...) -> ()): Connection
		local connection: Connection
		connection = connect(function(...: T...)
			connection:Disconnect()
			handler(...)
		end)
		return connection
	end

	function self.Wait(_: Signal<T...>): T...
		local thread = coroutine.running()
		local connection: Connection
		connection = connect(function(...: T...)
			connection:Disconnect()
			task.spawn(thread, ...)
		end)
		return coroutine.yield()
	end

	function self.Fire(_: Signal<T...>, ...: T...)
		for connection, handler in handlers do
			if connection.Connected then
				task.spawn(handler, ...)
			end
		end
	end

	function self.DisconnectAll(_: Signal<T...>)
		for connection in handlers do
			connection.Connected = false
		end
		table.clear(handlers)
	end

	function self.Destroy(signal: Signal<T...>)
		signal:DisconnectAll()
	end

	return self
end

return Signal
