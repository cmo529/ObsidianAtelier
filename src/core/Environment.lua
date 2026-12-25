-- Environment: Executor-safe platform, GUI parent, JSON, and filesystem helpers

local Environment = {}

local _serviceCache = {}
local _globalCache = {}
local _globalMissing = {}
local _memFolders = {}
local _memFiles = {}

local function _getGlobal(name)
	local cached = _globalCache[name]
	if cached ~= nil then
		return cached
	end
	if _globalMissing[name] then
		return nil
	end
	local ok, val = pcall(function()
		if type(getgenv) == "function" then
			local env = getgenv()
			if type(env) == "table" and env[name] ~= nil then
				return env[name]
			end
		end
		if type(_G) == "table" and _G[name] ~= nil then
			return _G[name]
		end
		if type(getfenv) == "function" then
			local fenv = getfenv(0)
			if type(fenv) == "table" and fenv[name] ~= nil then
				return fenv[name]
			end
		end
		return nil
	end)
	if ok and val ~= nil then
		_globalCache[name] = val
		return val
	end
	_globalMissing[name] = true
	return nil
end

local function _normalizePath(path)
	local p = tostring(path or "")
	p = p:gsub("\\", "/")
	p = p:gsub("^%./", "")
	p = p:gsub("/+", "/")
	p = p:gsub("^/+", "")
	if #p > 1 then
		p = p:gsub("/+$", "")
	end
	return p
end

local function _ensureMemParents(path)
	local parts = {}
	for part in path:gmatch("[^/]+") do
		table.insert(parts, part)
	end
	local acc = ""
	for i = 1, #parts - 1 do
		acc = (acc == "") and parts[i] or (acc .. "/" .. parts[i])
		_memFolders[acc] = true
	end
end

function Environment.GetService(serviceName)
	if _serviceCache[serviceName] ~= nil then
		return _serviceCache[serviceName]
	end
	local ok, svc = pcall(function()
		if typeof(game) == "Instance" then
			return game:GetService(serviceName)
		end
		return nil
	end)
	if ok and svc ~= nil then
		_serviceCache[serviceName] = svc
		return svc
	end
	return nil
end

function Environment.SafeCall(fn, ...)
	if type(fn) ~= "function" then
		return false, "SafeCall expected a function"
	end
	local ok, result = pcall(fn, ...)
	if not ok then
		if type(warn) == "function" then
			warn("[ObsidianAtelier] " .. tostring(result))
		end
	end
	return ok, result
end

function Environment.GetGlobalRegistry()
	local ok, genv = pcall(function()
		if type(getgenv) == "function" then
			local env = getgenv()
			if type(env) == "table" then
				return env
			end
		end
		return nil
	end)
	if ok and type(genv) == "table" then
		return genv
	end
	local okShared, sharedTbl = pcall(function()
		return shared
	end)
	if okShared and type(sharedTbl) == "table" then
		return sharedTbl
	end
	return _G
end

function Environment.GetLocalPlayer()
	local players = Environment.GetService("Players")
	if not players then
		return nil
	end
	local ok, lp = pcall(function()
		return players.LocalPlayer
	end)
	return ok and lp or nil
end

function Environment.GetCamera()
	local ws = Environment.GetService("Workspace") or workspace
	if not ws then
		return nil
	end
	local ok, cam = pcall(function()
		return ws.CurrentCamera
	end)
	return ok and cam or nil
end

function Environment.GetGuiParent()
	-- 1. Executor hidden UI container (gethui)
	local gethuiFn = _getGlobal("gethui")
	if type(gethuiFn) == "function" then
		local ok, hui = pcall(gethuiFn)
		if ok and hui ~= nil then
			local okType, isInst = pcall(function()
				return typeof(hui) == "Instance"
			end)
			if okType and isInst then
				return hui
			end
		end
	end

	-- 2. CoreGui (with optional cloneref and writeability probe for Studio safety)
	local coreGui = Environment.GetService("CoreGui")
	if coreGui then
		local clonerefFn = _getGlobal("cloneref")
		if type(clonerefFn) == "function" then
			local okRef, ref = pcall(clonerefFn, coreGui)
			if okRef and ref ~= nil then
				coreGui = ref
			end
		end
		local canParent = pcall(function()
			local probe = Instance.new("Folder")
			probe.Name = "__ObsidianAtelierProbe"
			probe.Parent = coreGui
			probe:Destroy()
		end)
		if canParent then
			return coreGui
		end
	end

	-- 3. LocalPlayer PlayerGui fallback (Roblox Studio / restricted clients)
	local lp = Environment.GetLocalPlayer()
	if lp then
		local okExisting, pg = pcall(function()
			return lp:FindFirstChildOfClass("PlayerGui")
		end)
		if okExisting and pg then
			return pg
		end
		local okWait, waited = pcall(function()
			return lp:WaitForChild("PlayerGui", 5)
		end)
		if okWait and waited then
			return waited
		end
	end

	return nil
end

function Environment.HasFileSystem()
	return type(_getGlobal("isfolder")) == "function"
		and type(_getGlobal("makefolder")) == "function"
		and type(_getGlobal("writefile")) == "function"
		and type(_getGlobal("readfile")) == "function"
		and type(_getGlobal("isfile")) == "function"
end

function Environment.IsFolder(path)
	local norm = _normalizePath(path)
	if norm == "" then
		return false
	end
	if Environment.HasFileSystem() then
		local fn = _getGlobal("isfolder")
		local ok, res = pcall(fn, norm)
		return ok and res == true
	end
	return _memFolders[norm] == true
end

function Environment.MakeFolder(path)
	local norm = _normalizePath(path)
	if norm == "" then
		return false, "Invalid folder path"
	end
	if Environment.HasFileSystem() then
		local isfolderFn = _getGlobal("isfolder")
		local makefolderFn = _getGlobal("makefolder")
		local parts = {}
		for part in norm:gmatch("[^/]+") do
			table.insert(parts, part)
		end
		local acc = ""
		for i = 1, #parts do
			acc = (acc == "") and parts[i] or (acc .. "/" .. parts[i])
			local okExists, exists = pcall(isfolderFn, acc)
			if not (okExists and exists) then
				local okMk, err = pcall(makefolderFn, acc)
				if not okMk then
					return false, tostring(err)
				end
			end
		end
		return true
	end
	local parts = {}
	for part in norm:gmatch("[^/]+") do
		table.insert(parts, part)
	end
	local acc = ""
	for i = 1, #parts do
		acc = (acc == "") and parts[i] or (acc .. "/" .. parts[i])
		_memFolders[acc] = true
	end
	return true
end

function Environment.IsFile(path)
	local norm = _normalizePath(path)
	if norm == "" then
		return false
	end
	if Environment.HasFileSystem() then
		local fn = _getGlobal("isfile")
		local ok, res = pcall(fn, norm)
		return ok and res == true
	end
	return _memFiles[norm] ~= nil
end

function Environment.WriteFile(path, content)
	local norm = _normalizePath(path)
	if norm == "" then
		return false, "Invalid file path"
	end
	local data = tostring(content or "")
	if Environment.HasFileSystem() then
		local parent = norm:match("^(.+)/[^/]+$")
		if parent and not Environment.IsFolder(parent) then
			Environment.MakeFolder(parent)
		end
		local fn = _getGlobal("writefile")
		local ok, err = pcall(fn, norm, data)
		if not ok then
			return false, tostring(err)
		end
		return true
	end
	_ensureMemParents(norm)
	_memFiles[norm] = data
	return true
end

function Environment.ReadFile(path)
	local norm = _normalizePath(path)
	if norm == "" then
		return nil, "Invalid file path"
	end
	if Environment.HasFileSystem() then
		if not Environment.IsFile(norm) then
			return nil, "File not found"
		end
		local fn = _getGlobal("readfile")
		local ok, res = pcall(fn, norm)
		if ok then
			return res
		end
		return nil, tostring(res)
	end
	local data = _memFiles[norm]
	if data == nil then
		return nil, "File not found"
	end
	return data
end

function Environment.ListFiles(path)
	local norm = _normalizePath(path)
	if norm == "" then
		return {}
	end
	if Environment.HasFileSystem() then
		local listFn = _getGlobal("listfiles")
		if type(listFn) ~= "function" then
			return {}
		end
		if not Environment.IsFolder(norm) then
			return {}
		end
		local ok, res = pcall(listFn, norm)
		if ok and type(res) == "table" then
			local out = {}
			for i = 1, #res do
				table.insert(out, _normalizePath(res[i]))
			end
			table.sort(out)
			return out
		end
		return {}
	end
	local prefix = norm .. "/"
	local out = {}
	for filePath in pairs(_memFiles) do
		if filePath:sub(1, #prefix) == prefix then
			local rest = filePath:sub(#prefix + 1)
			if not rest:find("/", 1, true) then
				table.insert(out, filePath)
			end
		end
	end
	table.sort(out)
	return out
end

function Environment.DeleteFile(path)
	local norm = _normalizePath(path)
	if norm == "" then
		return false, "Invalid file path"
	end
	if Environment.HasFileSystem() then
		local delFn = _getGlobal("delfile")
		if type(delFn) ~= "function" then
			return false, "delfile unavailable"
		end
		if not Environment.IsFile(norm) then
			return false, "File not found"
		end
		local ok, err = pcall(delFn, norm)
		if not ok then
			return false, tostring(err)
		end
		return true
	end
	if _memFiles[norm] == nil then
		return false, "File not found"
	end
	_memFiles[norm] = nil
	return true
end

function Environment.JsonEncode(tbl)
	local http = Environment.GetService("HttpService")
	if not http then
		return nil, "HttpService unavailable"
	end
	local ok, encoded = pcall(function()
		return http:JSONEncode(tbl)
	end)
	if ok then
		return encoded
	end
	return nil, tostring(encoded)
end

function Environment.JsonDecode(str)
	if type(str) ~= "string" then
		return nil, "JsonDecode expects a string"
	end
	local http = Environment.GetService("HttpService")
	if not http then
		return nil, "HttpService unavailable"
	end
	local ok, decoded = pcall(function()
		return http:JSONDecode(str)
	end)
	if ok then
		return decoded
	end
	return nil, tostring(decoded)
end

function Environment.IsMobileDevice()
	local uis = Environment.GetService("UserInputService")
	if not uis then
		return false
	end
	local ok, mobile = pcall(function()
		return uis.TouchEnabled == true and uis.KeyboardEnabled == false
	end)
	return ok and mobile == true
end

return Environment
