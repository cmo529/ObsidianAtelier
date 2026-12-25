-- Signal: Pure Luau Bindable-free event signal

local _unpack = table.unpack or unpack

local function _warnError(err)
	if type(warn) == "function" then
		warn("[ObsidianAtelier][Signal] " .. tostring(err))
	end
end

local function _resumeThread(thread, args, count)
	if coroutine.status(thread) ~= "suspended" then
		return
	end
	if type(task) == "table" and type(task.spawn) == "function" then
		task.spawn(thread, _unpack(args, 1, count))
	else
		local ok, err = coroutine.resume(thread, _unpack(args, 1, count))
		if not ok then
			_warnError(err)
		end
	end
end

local Connection = {}
Connection.__index = Connection

function Connection.new(signal, callback, once)
	return setmetatable({
		Connected = true,
		_signal = signal,
		_callback = callback,
		_once = once == true,
	}, Connection)
end

function Connection:Disconnect()
	if not self.Connected then
		return
	end
	self.Connected = false
	local signal = self._signal
	self._signal = nil
	self._callback = nil
	if signal and signal._connections then
		local list = signal._connections
		for i = #list, 1, -1 do
			if list[i] == self then
				table.remove(list, i)
				break
			end
		end
	end
end

function Connection:Destroy()
	self:Disconnect()
end

local Signal = {}
Signal.__index = Signal

function Signal.new()
	return setmetatable({
		_connections = {},
		_waiters = {},
		_destroyed = false,
	}, Signal)
end

function Signal.IsSignal(value)
	return type(value) == "table" and getmetatable(value) == Signal
end

function Signal:Connect(callback)
	if self._destroyed then
		local dummy = Connection.new(nil, nil, false)
		dummy.Connected = false
		return dummy
	end
	assert(type(callback) == "function", "Signal:Connect expects a function")
	local conn = Connection.new(self, callback, false)
	table.insert(self._connections, conn)
	return conn
end

function Signal:Once(callback)
	if self._destroyed then
		local dummy = Connection.new(nil, nil, true)
		dummy.Connected = false
		return dummy
	end
	assert(type(callback) == "function", "Signal:Once expects a function")
	local conn = Connection.new(self, callback, true)
	table.insert(self._connections, conn)
	return conn
end

function Signal:Fire(...)
	if self._destroyed then
		return
	end

	local list = self._connections
	local waiters = self._waiters
	local connCount = #list
	local waiterCount = #waiters
	if connCount == 0 and waiterCount == 0 then
		return
	end

	-- Clear waiters before invoking listeners to stay safe under re-entrant Fire/Wait/Destroy
	if waiterCount > 0 then
		self._waiters = {}
	end

	-- Allocation-free fast path for the common single-listener case
	if connCount == 1 and waiterCount == 0 then
		local conn = list[1]
		if conn and conn.Connected then
			local fn = conn._callback
			if conn._once then
				conn:Disconnect()
			end
			if type(fn) == "function" then
				local ok, err = pcall(fn, ...)
				if not ok then
					_warnError(err)
				end
			end
		end
		return
	end

	local argCount = select("#", ...)
	local args = { ... }

	-- Snapshot connections so re-entrant Connect/Disconnect calls stay safe
	local snapshot = {}
	for i = 1, connCount do
		snapshot[i] = list[i]
	end

	for i = 1, connCount do
		local conn = snapshot[i]
		if conn.Connected then
			local fn = conn._callback
			if conn._once then
				conn:Disconnect()
			end
			if type(fn) == "function" then
				local ok, err = pcall(fn, _unpack(args, 1, argCount))
				if not ok then
					_warnError(err)
				end
			end
		end
	end

	-- Resume captured waiting coroutines unless signal was destroyed during dispatch
	if waiterCount > 0 and not self._destroyed then
		for i = 1, waiterCount do
			_resumeThread(waiters[i], args, argCount)
		end
	end
end

function Signal:Wait()
	if self._destroyed then
		return nil
	end
	local thread = coroutine.running()
	if not thread then
		error("Signal:Wait() must be called from a coroutine", 2)
	end
	table.insert(self._waiters, thread)
	return coroutine.yield()
end

function Signal:DisconnectAll()
	local list = self._connections
	self._connections = {}
	for i = 1, #list do
		local conn = list[i]
		conn.Connected = false
		conn._signal = nil
		conn._callback = nil
	end
	local waiters = self._waiters
	self._waiters = {}
	for i = 1, #waiters do
		_resumeThread(waiters[i], {}, 0)
	end
end

function Signal:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true
	self:DisconnectAll()
end

return Signal
