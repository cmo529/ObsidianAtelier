-- Janitor: Resource lifecycle and cleanup tracker

local function _safeTypeof(value)
	if type(typeof) == "function" then
		return typeof(value)
	end
	return type(value)
end

local function _isCallableMember(obj, key)
	local ok, val = pcall(function()
		return obj[key]
	end)
	return ok and type(val) == "function"
end

local function _detectMethod(obj)
	local t = _safeTypeof(obj)
	if t == "function" then
		return "__call"
	elseif t == "RBXScriptConnection" then
		return "Disconnect"
	elseif t == "thread" then
		return "__cancel"
	elseif t == "Instance" then
		return "Destroy"
	elseif t == "table" then
		if _isCallableMember(obj, "Destroy") then
			return "Destroy"
		elseif _isCallableMember(obj, "Cleanup") then
			return "Cleanup"
		elseif _isCallableMember(obj, "Disconnect") then
			return "Disconnect"
		elseif _isCallableMember(obj, "destroy") then
			return "destroy"
		elseif _isCallableMember(obj, "disconnect") then
			return "disconnect"
		end
	end
	return nil
end

local function _cleanupEntry(obj, method)
	if obj == nil then
		return
	end
	local t = _safeTypeof(obj)
	if method == "__call" or t == "function" then
		pcall(obj)
	elseif method == "__cancel" or t == "thread" then
		if type(task) == "table" and type(task.cancel) == "function" then
			if obj ~= coroutine.running() then
				pcall(task.cancel, obj)
			else
				pcall(task.defer, task.cancel, obj)
			end
		end
	elseif type(method) == "string" then
		pcall(function()
			local fn = obj[method]
			if type(fn) == "function" then
				fn(obj)
			end
		end)
	end
end

local Janitor = {}
Janitor.__index = Janitor

function Janitor.new()
	return setmetatable({
		_items = {},
		_order = {},
		_methods = {},
		_nextId = 0,
		_cleaning = false,
		_destroyed = false,
		_linkConn = nil,
	}, Janitor)
end

function Janitor.IsJanitor(value)
	return type(value) == "table" and getmetatable(value) == Janitor
end

function Janitor:Add(obj, methodNameOrIndex, explicitIndex)
	if obj == nil then
		return nil
	end

	local method = nil
	local key = explicitIndex

	if explicitIndex ~= nil then
		method = methodNameOrIndex
	elseif methodNameOrIndex ~= nil then
		if methodNameOrIndex == "__call" or methodNameOrIndex == "__cancel" then
			method = methodNameOrIndex
		elseif type(methodNameOrIndex) == "string" and _safeTypeof(obj) ~= "function" and _isCallableMember(obj, methodNameOrIndex) then
			method = methodNameOrIndex
		else
			key = methodNameOrIndex
		end
	end

	if method == nil then
		method = _detectMethod(obj)
	end

	if self._destroyed then
		_cleanupEntry(obj, method)
		return obj
	end

	if key == nil then
		repeat
			self._nextId += 1
		until self._items[self._nextId] == nil
		key = self._nextId
	elseif self._items[key] ~= nil and self._items[key] ~= obj then
		self:Remove(key)
	end

	if self._items[key] == nil then
		table.insert(self._order, key)
	end

	self._items[key] = obj
	self._methods[key] = method
	return obj
end

function Janitor:Remove(index)
	local obj = self._items[index]
	if obj == nil then
		return self
	end
	local method = self._methods[index]
	self._items[index] = nil
	self._methods[index] = nil
	for i = #self._order, 1, -1 do
		if self._order[i] == index then
			table.remove(self._order, i)
			break
		end
	end
	_cleanupEntry(obj, method)
	return self
end

function Janitor:RemoveNoClean(index)
	if self._items[index] == nil then
		return nil
	end
	local obj = self._items[index]
	self._items[index] = nil
	self._methods[index] = nil
	for i = #self._order, 1, -1 do
		if self._order[i] == index then
			table.remove(self._order, i)
			break
		end
	end
	return obj
end

function Janitor:Cleanup()
	if self._cleaning then
		return self
	end
	self._cleaning = true

	repeat
		local items = self._items
		local methods = self._methods
		local order = self._order

		self._items = {}
		self._methods = {}
		self._order = {}

		-- Clean up in reverse insertion order (LIFO)
		for i = #order, 1, -1 do
			local key = order[i]
			local obj = items[key]
			if obj ~= nil then
				_cleanupEntry(obj, methods[key])
			end
		end
	until not self._destroyed or #self._order == 0

	self._cleaning = false
	return self
end

function Janitor:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true
	if self._linkConn then
		pcall(function()
			self._linkConn:Disconnect()
		end)
		self._linkConn = nil
	end
	self:Cleanup()
end

function Janitor:LinkToInstance(inst)
	if inst == nil or self._destroyed then
		return nil
	end

	if self._linkConn then
		pcall(function()
			self._linkConn:Disconnect()
		end)
		self._linkConn = nil
	end

	local conn = nil
	local okDestroying = pcall(function()
		conn = inst.Destroying:Connect(function()
			self:Destroy()
		end)
	end)

	if not okDestroying or conn == nil then
		local hadParent = false
		pcall(function()
			hadParent = inst.Parent ~= nil
		end)
		pcall(function()
			conn = inst.AncestryChanged:Connect(function(_, newParent)
				if newParent ~= nil then
					hadParent = true
				elseif hadParent then
					self:Destroy()
				end
			end)
		end)
	end

	self._linkConn = conn
	return conn
end

return Janitor
