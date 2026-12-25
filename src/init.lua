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
	Version = "1.0.0",
	Flags = {},
	Theme = Theme,
	Icons = Icons,
	_windows = {},
	_activeWindow = nil,
	_standaloneGui = nil,
	_standaloneNotifier = nil,
}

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

function Obsidian:CreateWindow(opts)
	local win = Window.new(self, opts or {})
	table.insert(self._windows, win)
	self._activeWindow = win
	return win
end

function Obsidian:Notify(opts)
	local win = getLiveWindow(self)
	if win then
		return win:Notify(opts)
	end
	return ensureStandaloneNotifier(self):Notify(opts)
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
