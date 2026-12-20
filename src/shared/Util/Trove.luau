--!strict
-- Trove: collects things that need cleaning up (connections, instances,
-- functions, objects with Destroy/Disconnect) and cleans them all at once.

type Cleanable = RBXScriptConnection | Instance | () -> () | { Destroy: (any) -> () } | { Disconnect: (any) -> () } | thread

export type Trove = {
	Add: <T>(self: Trove, item: T) -> T,
	Connect: (self: Trove, signal: RBXScriptSignal, handler: (...any) -> ()) -> RBXScriptConnection,
	Extend: (self: Trove) -> Trove,
	Clean: (self: Trove) -> (),
	Destroy: (self: Trove) -> (),
}

local function cleanItem(item: any)
	local kind = typeof(item)
	if kind == "RBXScriptConnection" then
		item:Disconnect()
	elseif kind == "Instance" then
		item:Destroy()
	elseif kind == "function" then
		item()
	elseif kind == "thread" then
		if coroutine.status(item) ~= "dead" then
			pcall(task.cancel, item)
		end
	elseif kind == "table" then
		if type(item.Destroy) == "function" then
			item:Destroy()
		elseif type(item.Disconnect) == "function" then
			item:Disconnect()
		end
	end
end

local Trove = {}

function Trove.new(): Trove
	local items: { any } = {}
	local self = {} :: Trove

	function self.Add<T>(_: Trove, item: T): T
		table.insert(items, item)
		return item
	end

	function self.Connect(_: Trove, signal: RBXScriptSignal, handler: (...any) -> ()): RBXScriptConnection
		local connection = signal:Connect(handler)
		table.insert(items, connection)
		return connection
	end

	function self.Extend(_: Trove): Trove
		local child = Trove.new()
		table.insert(items, child)
		return child
	end

	function self.Clean(_: Trove)
		-- Clean in reverse order of addition, so later things go first.
		while #items > 0 do
			local item = table.remove(items)
			cleanItem(item)
		end
	end

	function self.Destroy(trove: Trove)
		trove:Clean()
	end

	return self
end

-- Exported so callers can type-check what they pass in.
export type CleanableItem = Cleanable

return Trove
