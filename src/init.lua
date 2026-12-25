-- Obsidian Atelier: init.lua
-- Public library entry point.

local Theme = require("core/Theme")
local Icons = require("core/Icons")
local Environment = require("core/Environment")
local ConfigManager = require("core/ConfigManager")
local Creator = require("core/Creator")
local Window = require("shell/Window")
local Notifications = require("shell/Notifications")

local Obsidian = {
	Version = "1.1.0",
	Flags = {},
	Theme = Theme,
	Icons = Icons,
	_windows = {},
	_activeWindow = nil,
	_standaloneGui = nil,
	_standaloneNotifier = nil,
	_flagWatchers = {},
	_unloadCallbacks = {},
}

-- Live value proxy: read Obsidian.Values.AutoFarm or write Obsidian.Values.AutoFarm = true
Obsidian.Values = setmetatable({}, {
	__index = function(_, key)
		local handle = Obsidian.Flags[key]
		if type(handle) == "table" and type(handle.Get) == "function" then
			return handle:Get()
		elseif type(handle) == "table" and handle.Value ~= nil then
			return handle.Value
		end
		return handle
	end,
	__newindex = function(_, key, val)
		local handle = Obsidian.Flags[key]
		if type(handle) == "table" and type(handle.Set) == "function" then
			handle:Set(val)
		else
			Obsidian.Flags[key] = val
		end
	end,
})

local function makeDisconnectHandle(onDisconnect)
	local handle
	local function disconnect()
		if not handle or not handle.Connected then
			return
		end
		handle.Connected = false
		onDisconnect()
	end
	handle = {
		Connected = true,
		Disconnect = disconnect,
		Destroy = disconnect,
	}
	return handle
end

local function getLiveWindow(self)
	if self._activeWindow and not self._activeWindow._destroyed then
		return self._activeWindow
	end
	for i = #self._windows, 1, -1 do
		local win = self._windows[i]
		if win and not win._destroyed then
			self._activeWindow = win
			return win
		end
	end
	return nil
end

local function ensureStandaloneNotifier(self)
	if self._standaloneNotifier and not self._standaloneNotifier._destroyed then
		return self._standaloneNotifier
	end
	local gui = Creator.New("ScreenGui", {
		Name = "ObsidianAtelier_StandaloneNotifications",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		IgnoreGuiInset = true,
		DisplayOrder = 150,
	})
	gui.Parent = Environment.GetGuiParent()
	self._standaloneGui = gui
	self._standaloneNotifier = Notifications.new(gui)
	return self._standaloneNotifier
end

function Obsidian:CreateWindow(optsOrTitle, extraOpts)
	local opts = {}
	if type(optsOrTitle) == "string" then
		if type(extraOpts) == "table" then
			for k, v in pairs(extraOpts) do
				opts[k] = v
			end
		end
		opts.Title = optsOrTitle
	elseif type(optsOrTitle) == "table" then
		opts = optsOrTitle
	end
	local win = Window.new(self, opts)
	table.insert(self._windows, win)
	self._activeWindow = win
	return win
end

function Obsidian:Notify(optsOrTitle, content, notifyType, duration, icon)
	local opts = optsOrTitle
	if type(optsOrTitle) == "string" then
		opts = {
			Title = optsOrTitle,
			Content = content,
			Type = notifyType,
			Duration = duration,
			Icon = icon,
		}
	end
	local win = getLiveWindow(self)
	if win then
		return win:Notify(opts)
	end
	return ensureStandaloneNotifier(self):Notify(opts)
end

function Obsidian:GetFlag(name, default)
	local val = self.Values[name]
	if val == nil then
		return default
	end
	return val
end

function Obsidian:SetFlag(name, value, silent)
	local handle = self.Flags[name]
	if type(handle) == "table" and type(handle.Set) == "function" then
		handle:Set(value, silent)
		return true
	end
	return false
end

function Obsidian:_notifyFlagRegistered(name, handle)
	local bucket = self._flagWatchers[name]
	if not bucket or type(handle) ~= "table" or type(handle.OnChanged) ~= "function" then
		return
	end
	for i = 1, #bucket do
		local entry = bucket[i]
		if entry and entry.Active then
			local stale = (not entry.Conn) or (entry.Conn.Connected == false) or (entry._handle ~= handle)
			if stale then
				if entry.Conn and entry.Conn.Disconnect then
					pcall(function()
						entry.Conn:Disconnect()
					end)
				end
				entry._handle = handle
				entry.Conn = handle:OnChanged(entry.Fn)
			end
		end
	end
end

function Obsidian:WatchFlag(name, fn)
	if type(name) ~= "string" or name == "" or type(fn) ~= "function" then
		return makeDisconnectHandle(function() end)
	end
	local entry = {
		Fn = fn,
		Active = true,
		Conn = nil,
		_handle = nil,
	}
	local existing = self.Flags[name]
	if type(existing) == "table" and type(existing.OnChanged) == "function" then
		entry._handle = existing
		entry.Conn = existing:OnChanged(fn)
	end
	local bucket = self._flagWatchers[name]
	if not bucket then
		bucket = {}
		self._flagWatchers[name] = bucket
	end
	table.insert(bucket, entry)

	return makeDisconnectHandle(function()
		entry.Active = false
		if entry.Conn and entry.Conn.Disconnect then
			entry.Conn:Disconnect()
			entry.Conn = nil
		end
		local list = self._flagWatchers[name]
		if list then
			for i = #list, 1, -1 do
				if list[i] == entry then
					table.remove(list, i)
					break
				end
			end
			if #list == 0 then
				self._flagWatchers[name] = nil
			end
		end
	end)
end

function Obsidian:OnUnload(fn)
	if type(fn) ~= "function" then
		return makeDisconnectHandle(function() end)
	end
	local entry = { Fn = fn, Active = true }
	table.insert(self._unloadCallbacks, entry)
	return makeDisconnectHandle(function()
		entry.Active = false
		for i = #self._unloadCallbacks, 1, -1 do
			if self._unloadCallbacks[i] == entry then
				table.remove(self._unloadCallbacks, i)
				break
			end
		end
	end)
end

function Obsidian:SetTheme(nameOrTable)
	return Theme.SetTheme(nameOrTable)
end

function Obsidian:SetAccent(color3)
	return Theme.SetAccent(color3)
end

function Obsidian:CreateConfigManager(folder)
	return ConfigManager.new(folder, self.Flags)
end

function Obsidian:DestroyAll()
	-- Run library-level unload callbacks once
	local callbacks = self._unloadCallbacks
	self._unloadCallbacks = {}
	for i = 1, #callbacks do
		local entry = callbacks[i]
		if entry and entry.Active and type(entry.Fn) == "function" then
			entry.Active = false
			Environment.SafeCall(entry.Fn)
		end
	end

	for i = #self._windows, 1, -1 do
		local win = self._windows[i]
		if win and win.Destroy then
			Environment.SafeCall(function()
				win:Destroy()
			end)
		end
	end
	table.clear(self._windows)
	self._activeWindow = nil

	if self._standaloneNotifier then
		Environment.SafeCall(function()
			self._standaloneNotifier:Destroy()
		end)
		self._standaloneNotifier = nil
	end
	if self._standaloneGui then
		Environment.SafeCall(function()
			self._standaloneGui:Destroy()
		end)
		self._standaloneGui = nil
	end
end

return Obsidian
