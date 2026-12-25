-- ConfigManager: Flag serialization, preset CRUD, autoload, and debounced autosave

local Environment = require("core/Environment")

local ConfigManager = {}
ConfigManager.__index = ConfigManager

local AUTOLOAD_FILE = "_autoload.txt"

local function _sanitizeName(name)
	local clean = tostring(name or ""):gsub("[\\/:*?\"<>|%c]", ""):gsub("^%s+", ""):gsub("%s+$", "")
	if clean:sub(-5):lower() == ".json" then
		clean = clean:sub(1, -6)
	end
	return clean
end

local function _isArray(tbl)
	local count = 0
	for k in pairs(tbl) do
		if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then
			return false
		end
		count += 1
	end
	return count == #tbl
end

local function _disconnectConn(conn)
	if conn == nil then
		return
	end
	if type(conn) == "function" then
		pcall(conn)
	else
		pcall(function()
			conn:Disconnect()
		end)
	end
end

local function _normalizeFolder(path)
	local clean = tostring(path or ""):gsub("\\", "/"):gsub("/+", "/"):gsub("^/+", ""):gsub("/+$", "")
	if clean == "" then
		return "ObsidianAtelier"
	end
	return clean
end

local function _encodeValue(val, seen)
	local t = (type(typeof) == "function") and typeof(val) or type(val)
	if t == "boolean" or t == "string" then
		return val
	elseif t == "number" then
		if val ~= val or val == math.huge or val == -math.huge then
			return nil
		end
		return val
	elseif t == "Color3" then
		return {
			__type = "Color3",
			r = val.R,
			g = val.G,
			b = val.B,
		}
	elseif t == "EnumItem" then
		local ok, isKey = pcall(function()
			return val.EnumType == Enum.KeyCode
		end)
		if ok and isKey then
			return {
				__type = "KeyCode",
				name = val.Name,
			}
		end
		return nil
	elseif t == "Vector2" then
		return {
			__type = "Vector2",
			x = val.X,
			y = val.Y,
		}
	elseif t == "table" then
		seen = seen or {}
		if seen[val] then
			return nil
		end
		seen[val] = true
		local out
		if _isArray(val) then
			out = {}
			for i = 1, #val do
				local encoded = _encodeValue(val[i], seen)
				if encoded ~= nil then
					table.insert(out, encoded)
				end
			end
		else
			out = {}
			for k, v in pairs(val) do
				local encoded = _encodeValue(v, seen)
				if encoded ~= nil then
					out[tostring(k)] = encoded
				end
			end
		end
		seen[val] = nil
		return out
	end
	return nil
end

local function _decodeValue(val)
	if type(val) ~= "table" then
		return val
	end
	local tag = val.__type
	if tag == "Color3" then
		local r = math.clamp(tonumber(val.r) or 1, 0, 1)
		local g = math.clamp(tonumber(val.g) or 1, 0, 1)
		local b = math.clamp(tonumber(val.b) or 1, 0, 1)
		return Color3.new(r, g, b)
	elseif tag == "KeyCode" and type(val.name) == "string" then
		local ok, key = pcall(function()
			return Enum.KeyCode[val.name]
		end)
		if ok and key ~= nil then
			return key
		end
		return nil
	elseif tag == "Vector2" then
		return Vector2.new(tonumber(val.x) or 0, tonumber(val.y) or 0)
	elseif _isArray(val) then
		local arr = {}
		for i = 1, #val do
			arr[i] = _decodeValue(val[i])
		end
		return arr
	else
		local map = {}
		for k, v in pairs(val) do
			map[k] = _decodeValue(v)
		end
		return map
	end
end

local function _isHandle(value)
	return type(value) == "table" and type(value.Get) == "function" and type(value.Set) == "function"
end

local function _readHandleValue(handle)
	if type(handle) ~= "table" then
		return nil
	end
	if type(handle.Get) == "function" then
		local ok, val = pcall(handle.Get, handle)
		if ok then
			return val
		end
	elseif handle.CurrentValue ~= nil then
		return handle.CurrentValue
	elseif handle.Value ~= nil then
		return handle.Value
	end
	return nil
end

local function _writeHandleValue(handle, value)
	if type(handle) ~= "table" then
		return
	end
	if type(handle.Set) == "function" then
		Environment.SafeCall(handle.Set, handle, value)
	elseif type(handle.SetValue) == "function" then
		Environment.SafeCall(handle.SetValue, handle, value)
	elseif handle.Value ~= nil then
		handle.Value = value
	end
end

function ConfigManager.new(folder, flagsTable)
	local self = setmetatable({
		_folder = _normalizeFolder(folder),
		_flags = (type(flagsTable) == "table") and flagsTable or {},
		_handles = {},
		_autoSaveConns = {},
		_autoSaveName = nil,
		_autoSaveDebounce = 0.5,
		_autoSaveToken = 0,
		_autoSaveSession = 0,
		_isLoading = false,
	}, ConfigManager)
	return self
end

function ConfigManager:_configPath(name)
	local clean = _sanitizeName(name)
	if clean == "" then
		return nil, nil
	end
	return self._folder .. "/" .. clean .. ".json", clean
end

function ConfigManager:_autoLoadPath()
	return self._folder .. "/" .. AUTOLOAD_FILE
end

function ConfigManager:SetFolder(path)
	if type(path) == "string" then
		self._folder = _normalizeFolder(path)
	end
	return self
end

function ConfigManager:BindFlags(flagsTable)
	if type(flagsTable) == "table" then
		self._flags = flagsTable
	end
	return self
end

function ConfigManager:RegisterFlag(name, handle)
	if type(name) ~= "string" or name == "" then
		return self
	end
	self._handles[name] = handle
	if self._autoSaveName then
		self:_hookHandleAutoSave(name, handle)
	end
	return self
end

function ConfigManager:Serialize()
	local data = {}
	local seenHandles = {}
	for name, handle in pairs(self._handles) do
		seenHandles[name] = true
		local val = _readHandleValue(handle)
		if val == nil then
			data[name] = { __type = "Nil" }
		else
			local encoded = _encodeValue(val)
			if encoded ~= nil then
				data[name] = encoded
			end
		end
	end
	for name, val in pairs(self._flags) do
		if not seenHandles[name] and data[name] == nil then
			local raw = _isHandle(val) and _readHandleValue(val) or val
			local encoded = _encodeValue(raw)
			if encoded ~= nil then
				data[name] = encoded
			end
		end
	end
	return data
end

function ConfigManager:Deserialize(data)
	if type(data) ~= "table" then
		return false, "Deserialize expects a table"
	end
	local prevLoading = self._isLoading
	self._isLoading = true
	local ok, err = pcall(function()
		for name, rawVal in pairs(data) do
			local decoded
			if type(rawVal) == "table" and rawVal.__type == "Nil" then
				decoded = nil
			else
				decoded = _decodeValue(rawVal)
			end
			local existingFlag = self._flags[name]
			local handle = self._handles[name] or (_isHandle(existingFlag) and existingFlag or nil)
			if handle ~= nil then
				_writeHandleValue(handle, decoded)
			end
			if not _isHandle(existingFlag) then
				self._flags[name] = decoded
			end
		end
	end)
	self._isLoading = prevLoading
	if not ok then
		return false, err
	end
	return true
end

function ConfigManager:Save(name)
	local filePath, clean = self:_configPath(name)
	if not filePath then
		return false, "Invalid config name"
	end
	if not Environment.IsFolder(self._folder) then
		Environment.MakeFolder(self._folder)
	end
	local payload = {
		__meta = {
			version = "1.0.0",
			name = clean,
			savedAt = os.time and os.time() or 0,
		},
		flags = self:Serialize(),
	}
	local encoded, encErr = Environment.JsonEncode(payload)
	if not encoded then
		return false, encErr or "JSON encode failed"
	end
	return Environment.WriteFile(filePath, encoded)
end

function ConfigManager:Load(name)
	local filePath = self:_configPath(name)
	if not filePath then
		return false, "Invalid config name"
	end
	local raw, readErr = Environment.ReadFile(filePath)
	if not raw then
		return false, readErr or "Config file not found"
	end
	local decoded, decErr = Environment.JsonDecode(raw)
	if type(decoded) ~= "table" then
		return false, decErr or "Invalid config JSON"
	end
	local flags = (type(decoded.flags) == "table") and decoded.flags or decoded
	return self:Deserialize(flags)
end

function ConfigManager:Delete(name)
	local filePath = self:_configPath(name)
	if not filePath then
		return false, "Invalid config name"
	end
	if self:GetAutoLoad() == _sanitizeName(name) then
		self:SetAutoLoad(nil)
	end
	return Environment.DeleteFile(filePath)
end

function ConfigManager:Exists(name)
	local filePath = self:_configPath(name)
	if not filePath then
		return false
	end
	return Environment.IsFile(filePath)
end

function ConfigManager:List()
	local files = Environment.ListFiles(self._folder)
	local names = {}
	for i = 1, #files do
		local entry = tostring(files[i]):gsub("\\", "/")
		local filename = entry:match("([^/]+)$") or entry
		if filename:sub(-5):lower() == ".json" then
			local base = filename:sub(1, -6)
			if base ~= "" and base ~= "_autoload" then
				table.insert(names, base)
			end
		end
	end
	table.sort(names)
	return names
end

function ConfigManager:SetAutoLoad(nameOrNil)
	local path = self:_autoLoadPath()
	if nameOrNil == nil or nameOrNil == "" then
		if Environment.IsFile(path) then
			local deleted = Environment.DeleteFile(path)
			if not deleted then
				Environment.WriteFile(path, "")
			end
		end
		return true
	end
	local clean = _sanitizeName(nameOrNil)
	if clean == "" then
		return false, "Invalid autoload config name"
	end
	if not Environment.IsFolder(self._folder) then
		Environment.MakeFolder(self._folder)
	end
	return Environment.WriteFile(path, clean)
end

function ConfigManager:GetAutoLoad()
	local path = self:_autoLoadPath()
	if not Environment.IsFile(path) then
		return nil
	end
	local raw = Environment.ReadFile(path)
	if type(raw) ~= "string" then
		return nil
	end
	local clean = _sanitizeName(raw)
	if clean == "" then
		return nil
	end
	return clean
end

function ConfigManager:LoadAuto()
	local name = self:GetAutoLoad()
	if not name then
		return false, "No autoload config configured"
	end
	return self:Load(name)
end

function ConfigManager:RequestAutoSave()
	if self._isLoading then
		return
	end
	local name = self._autoSaveName
	if not name then
		return
	end
	self._autoSaveToken += 1
	local token = self._autoSaveToken
	local delaySec = self._autoSaveDebounce
	if type(task) == "table" and type(task.delay) == "function" then
		task.delay(delaySec, function()
			if self._autoSaveToken == token and self._autoSaveName == name then
				self:Save(name)
			end
		end)
	else
		self:Save(name)
	end
end

function ConfigManager:_hookHandleAutoSave(name, handle)
	if self._autoSaveConns[name] then
		_disconnectConn(self._autoSaveConns[name])
		self._autoSaveConns[name] = nil
	end
	if type(handle) ~= "table" then
		return
	end
	local trigger = function()
		self:RequestAutoSave()
	end
	local conn = nil
	if type(handle.OnChanged) == "function" then
		local ok, c = pcall(handle.OnChanged, handle, trigger)
		if ok then
			conn = c
		end
	elseif type(handle.OnChanged) == "table" and type(handle.OnChanged.Connect) == "function" then
		local ok, c = pcall(handle.OnChanged.Connect, handle.OnChanged, trigger)
		if ok then
			conn = c
		end
	elseif type(handle.Changed) == "table" and type(handle.Changed.Connect) == "function" then
		local ok, c = pcall(handle.Changed.Connect, handle.Changed, trigger)
		if ok then
			conn = c
		end
	end
	if conn ~= nil then
		self._autoSaveConns[name] = conn
	end
end

function ConfigManager:AttachAutoSave(name, debounceSec)
	local clean = _sanitizeName(name)
	if clean == "" then
		return function() end
	end

	-- Cleanly detach any prior autosave session before starting the new one
	self._autoSaveSession = (self._autoSaveSession or 0) + 1
	local session = self._autoSaveSession
	self._autoSaveToken += 1
	for flagName, conn in pairs(self._autoSaveConns) do
		self._autoSaveConns[flagName] = nil
		_disconnectConn(conn)
	end

	self._autoSaveName = clean
	self._autoSaveDebounce = tonumber(debounceSec) or 0.5

	for flagName, handle in pairs(self._handles) do
		self:_hookHandleAutoSave(flagName, handle)
	end
	for flagName, val in pairs(self._flags) do
		if self._autoSaveConns[flagName] == nil and _isHandle(val) then
			self:_hookHandleAutoSave(flagName, val)
		end
	end

	local detached = false
	return function()
		if detached then
			return
		end
		detached = true
		if self._autoSaveSession ~= session then
			return
		end
		self._autoSaveToken += 1
		self._autoSaveName = nil
		for flagName, conn in pairs(self._autoSaveConns) do
			self._autoSaveConns[flagName] = nil
			_disconnectConn(conn)
		end
	end
end

return ConfigManager
