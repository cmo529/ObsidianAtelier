-- Obsidian Atelier: Window.lua
-- Responsive hardware-console Window chassis with 3 nav modes, live telemetry,
-- cross-tab search overlay, resize grip, minimized pill, and re-execution safety.

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Stats = game:GetService("Stats")

local Janitor = require("core/Janitor")
local Theme = require("core/Theme")
local Icons = require("core/Icons")
local Animator = require("core/Animator")
local Creator = require("core/Creator")
local Environment = require("core/Environment")
local Responsive = require("core/Responsive")
local ConfigManager = require("core/ConfigManager")

local Notifications = require("shell/Notifications")
local Tab = require("shell/Tab")

local Window = {}
Window.__index = Window

local DEFAULT_SIZE = UDim2.fromOffset(680, 460)
local DEFAULT_MIN_SIZE = Vector2.new(300, 260)
local DEFAULT_MAX_SIZE = Vector2.new(980, 720)
local SIDEBAR_WIDTH = 148
local RAIL_WIDTH = 46
local MOBILE_NAV_HEIGHT = 48
local TELEMETRY_INTERVAL = 0.5

local function resolveKeyCode(raw)
	if raw == false or raw == "" then
		return Enum.KeyCode.None
	end
	if typeof(raw) == "EnumItem" and raw.EnumType == Enum.KeyCode then
		return raw
	end
	if type(raw) == "string" then
		if string.lower(raw) == "none" then
			return Enum.KeyCode.None
		end
		local ok, val = pcall(function()
			return Enum.KeyCode[raw]
		end)
		if ok and typeof(val) == "EnumItem" then
			return val
		end
	end
	return Enum.KeyCode.RightShift
end

local function readPingMs()
	local ok, val = pcall(function()
		local net = Stats and Stats.Network
		local items = net and net.ServerStatsItem
		local pingItem = items and items["Data Ping"]
		if pingItem and pingItem.GetValue then
			return pingItem:GetValue()
		end
		return nil
	end)
	if ok and type(val) == "number" then
		return math.max(0, math.floor(val + 0.5))
	end
	return nil
end

local function setLedVisual(ledFrame, on)
	if not ledFrame then
		return
	end
	local isOn = on == true
	local colorToken = isOn and "LedOn" or "LedOff"
	local color = Theme.Get(colorToken)
	pcall(function()
		ledFrame:SetAttribute("On", isOn)
	end)
	local core = ledFrame:FindFirstChild("Core")
	if core and core:IsA("GuiObject") then
		core.BackgroundColor3 = color
	else
		ledFrame.BackgroundColor3 = color
	end
	local halo = ledFrame:FindFirstChild("Halo")
	if halo and halo:IsA("GuiObject") then
		halo.BackgroundColor3 = Theme.Get("LedOn")
		halo.Visible = isOn
		halo.BackgroundTransparency = isOn and 0.68 or 1
	end
end

local function truncateLabel(str, maxLen)
	str = tostring(str or "")
	if #str <= maxLen then
		return str
	end
	return string.sub(str, 1, maxLen - 1) .. "…"
end

function Window.new(lib, opts)
	opts = opts or {}
	local self = setmetatable({}, Window)

	self.Lib = lib
	self.Id = tostring(opts.Id or "ObsidianAtelier_Default")
	self.Title = tostring(opts.Title or "Obsidian Atelier")
	self.Subtitle = opts.Subtitle
	self.Icon = opts.Icon
	self.Folder = opts.Folder or "ObsidianAtelier"
	self.MinSize = opts.MinSize or DEFAULT_MIN_SIZE
	self.MaxSize = opts.MaxSize or DEFAULT_MAX_SIZE
	self._desiredSize = opts.Size or DEFAULT_SIZE
	self._toggleKey = resolveKeyCode(opts.ToggleKey ~= nil and opts.ToggleKey or Enum.KeyCode.RightShift)
	self._telemetryEnabled = opts.Telemetry ~= false
	self._searchEnabled = opts.Search ~= false
	self._autoFlag = opts.AutoFlag == true
	self._minimizedText = tostring(opts.MinimizedText or "OA")

	-- Apply initial Theme / Accent before creating bound UI elements
	if opts.Theme ~= nil then
		Environment.SafeCall(function()
			Theme.SetTheme(opts.Theme)
		end)
	end
	if opts.Accent ~= nil then
		Environment.SafeCall(function()
			Theme.SetAccent(opts.Accent)
		end)
	end

	-- Re-execution safety: cleanly destroy any prior window sharing this Id
	local registry = Environment.GetGlobalRegistry()
	local registryKey = "__ObsidianAtelier_" .. self.Id
	self._registryKey = registryKey
	if registry and registry[registryKey] and registry[registryKey] ~= self then
		local prev = registry[registryKey]
		if type(prev) == "table" and type(prev.Destroy) == "function" then
			Environment.SafeCall(function()
				prev:Destroy()
			end)
		end
	end
	if registry then
		registry[registryKey] = self
	end

	self.Janitor = Janitor.new()
	self.Flags = {}
	self.Values = setmetatable({}, {
		__index = function(_, key)
			local handle = self.Flags[key]
			if type(handle) == "table" and type(handle.Get) == "function" then
				return handle:Get()
			elseif type(handle) == "table" and handle.Value ~= nil then
				return handle.Value
			end
			return handle
		end,
		__newindex = function(_, key, val)
			local handle = self.Flags[key]
			if type(handle) == "table" and type(handle.Set) == "function" then
				handle:Set(val)
			else
				self.Flags[key] = val
				if self.Lib and self.Lib.Flags then
					self.Lib.Flags[key] = val
				end
			end
		end,
	})
	self.Tabs = {}
	self._tabNavEntries = {}
	self._searchables = {}
	self._unloadCallbacks = {}
	self._keybindCapturing = 0
	self._suppressToggleUntil = 0
	self._searchOpen = false
	self._navOrderCounter = 0
	self._activeCount = 0
	self._minimized = false
	self._visible = opts.AutoShow ~= false
	self._selectedTab = nil
	self._destroyed = false
	self._currentBreakpoint = "desktop"
	self._lastBreakpoint = nil

	-- Responsive controller
	self.Responsive = Responsive.new(self.Janitor)

	-- ConfigManager bound to Folder & lib.Flags
	local sharedFlags = (lib and lib.Flags) or self.Flags
	self.Config = ConfigManager.new(self.Folder, sharedFlags)

	-- Root ScreenGui
	local screenGui = Creator.New("ScreenGui", {
		Name = "ObsidianAtelier_" .. self.Id,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		IgnoreGuiInset = true,
		DisplayOrder = 100,
	})
	screenGui.Parent = Environment.GetGuiParent()
	self.ScreenGui = screenGui
	self.Janitor:Add(screenGui, "Destroy")

	-- Overlay layer for dropdown popovers, tooltips, colorpickers, modals
	local overlayLayer = Creator.New("Frame", {
		Name = "OverlayLayer",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = false,
		ZIndex = 120,
	})
	overlayLayer.Parent = screenGui
	self.OverlayLayer = overlayLayer

	-- Notification manager
	self.Notifications = Notifications.new(screenGui, self.Janitor)

	-- Compute initial window size and centered position
	local initialState = self.Responsive:Evaluate()
	local computedSize = self.Responsive:ComputeWindowSize(self._desiredSize, self.MinSize, self.MaxSize)
	local initW = computedSize.X.Offset
	local initH = computedSize.Y.Offset
	local vp = initialState.ViewportSize or Vector2.new(1280, 720)
	local insetY = (initialState.GuiInset and initialState.GuiInset.Y) or 0
	local centeredPos = self.Responsive:ClampPosition(
		UDim2.fromOffset(math.floor((vp.X - initW) * 0.5), math.floor((vp.Y - initH + insetY) * 0.5)),
		Vector2.new(initW, initH)
	)

	-- Hardware chassis MainFrame
	local mainFrame = Creator.New("Frame", {
		Name = "MainFrame",
		Size = computedSize,
		Position = centeredPos,
		BackgroundColor3 = Theme.Get("Chassis"),
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Active = true,
		Visible = self._visible,
		ZIndex = 1,
	})
	mainFrame.Parent = screenGui
	Creator.Corner(mainFrame, 6)
	Creator.Stroke(mainFrame, "Rim", 1, 0)
	Theme.Bind(mainFrame, { BackgroundColor3 = "Chassis" }, self.Janitor)
	self.MainFrame = mainFrame

	-- Build sub-regions
	self:_buildHeader()
	self:_buildNavContainers()
	self:_buildContentArea()
	self:_buildSearchPanel()
	self:_buildResizeGrip()
	self:_buildMinimizedPill()
	self:_buildTooltip()

	-- Dragging on header (mouse + touch, clamped to viewport)
	self.Responsive:MakeDraggable(self._header, mainFrame, self.Janitor)

	-- Live resize grip (dynamically re-evaluates breakpoints!)
	self.Responsive:MakeResizable(
		self._resizeGrip,
		mainFrame,
		self.MinSize,
		self.MaxSize,
		function(newW, newH)
			self:_onWindowResized(newW, newH)
		end,
		self.Janitor
	)

	-- Viewport / rotation / Studio resize listener (re-entrancy guarded)
	self._inResponsiveUpdate = false
	self.Janitor:Add(self.Responsive:OnChanged(function(_newState)
		if self._destroyed or self._inResponsiveUpdate then
			return
		end
		self._inResponsiveUpdate = true
		-- Re-clamp MainFrame to viewport and re-evaluate against current window size
		local resized = self.Responsive:ComputeWindowSize(self._desiredSize, self.MinSize, self.MaxSize)
		local curW = resized.X.Offset
		local curH = resized.Y.Offset
		self.MainFrame.Size = resized
		self.MainFrame.Position = self.Responsive:ClampPosition(self.MainFrame.Position, Vector2.new(curW, curH))
		if self._minimizedPill then
			local pillSize = self._minimizedPill.AbsoluteSize
			self._minimizedPill.Position = self.Responsive:ClampPosition(self._minimizedPill.Position, pillSize)
		end
		local evalState = self.Responsive:Evaluate(curW, curH)
		self:ApplyResponsive(evalState)
		self._inResponsiveUpdate = false
	end), "Disconnect")

	-- ToggleKey global listener
	self.Janitor:Add(UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if self._destroyed then
			return
		end
		local focused = UserInputService:GetFocusedTextBox()
		-- Allow Escape to close search even while searchBox is focused
		if self._searchOpen and input.KeyCode == Enum.KeyCode.Escape and (focused == nil or focused == self._searchBox) then
			self:_setSearchOpen(false)
			return
		end
		if gameProcessed or focused ~= nil then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Keyboard then
			return
		end
		if (self._keybindCapturing or 0) > 0 or os.clock() < (self._suppressToggleUntil or 0) then
			return
		end
		if self._toggleKey ~= Enum.KeyCode.None and input.KeyCode == self._toggleKey then
			self:Toggle()
		end
	end), "Disconnect")

	-- Initial responsive pass
	local startEval = self.Responsive:Evaluate(initW, initH)
	self:ApplyResponsive(startEval, true)

	-- Register single telemetry cleanup hook and sync loop with window visibility
	self.Janitor:Add(function()
		self:_stopTelemetryLoop()
	end)
	self:_syncTelemetryLoop()

	return self
end

function Window:_buildHeader()
	local header = Creator.New("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 42),
		Position = UDim2.fromOffset(0, 0),
		BackgroundColor3 = Theme.Get("Recessed"),
		BorderSizePixel = 0,
		Active = true,
		ZIndex = 10,
	})
	header.Parent = self.MainFrame
	Theme.Bind(header, { BackgroundColor3 = "Recessed" }, self.Janitor)
	self._header = header

	-- Bottom hairline border
	local headerBorder = Creator.New("Frame", {
		Name = "BottomBorder",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Theme.Get("Rim"),
		BorderSizePixel = 0,
		ZIndex = 12,
	})
	headerBorder.Parent = header
	Theme.Bind(headerBorder, { BackgroundColor3 = "Rim" }, self.Janitor)

	-- Left cluster: LED + optional Icon + Title + Subtitle
	local left = Creator.New("Frame", {
		Name = "Left",
		Size = UDim2.new(1, -240, 1, 0),
		Position = UDim2.fromOffset(8, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 11,
	})
	left.Parent = header
	Creator.Padding(left, 0, 0, 0, 5)
	Creator.List(
		left,
		Enum.FillDirection.Horizontal,
		8,
		Enum.HorizontalAlignment.Left,
		Enum.VerticalAlignment.Center,
		Enum.SortOrder.LayoutOrder
	)
	self._headerLeft = left

	local led = Creator.LedDot(8, true, self.Janitor)
	led.LayoutOrder = 1
	led.ZIndex = 12
	led.Parent = left
	self._headerLed = led

	if self.Icon then
		local ok, iconInst = Environment.SafeCall(function()
			return Icons.Create(self.Icon, {
				Size = UDim2.fromOffset(16, 16),
				Color = Theme.Get("Accent"),
				LayoutOrder = 2,
				ZIndex = 12,
			}, left)
		end)
		if ok and iconInst then
			if iconInst.Parent == nil then
				iconInst.Parent = left
			end
			Environment.SafeCall(function()
				Icons.SetColor(iconInst, Theme.Get("Accent"))
			end)
			self.Janitor:Add(Theme.Changed:Connect(function()
				Environment.SafeCall(function()
					Icons.SetColor(iconInst, Theme.Get("Accent"))
				end)
			end), "Disconnect")
		end
	end

	local titleGroup = Creator.New("Frame", {
		Name = "TitleGroup",
		Size = UDim2.new(1, -40, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 3,
		ZIndex = 11,
	})
	titleGroup.Parent = left
	Creator.List(
		titleGroup,
		Enum.FillDirection.Horizontal,
		7,
		Enum.HorizontalAlignment.Left,
		Enum.VerticalAlignment.Center,
		Enum.SortOrder.LayoutOrder
	)

	local titleLabel = Creator.New("TextLabel", {
		Name = "Title",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = self.Title,
		TextSize = 13,
		TextColor3 = Theme.Get("TextPrimary"),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = 1,
		ZIndex = 12,
	})
	titleLabel.Parent = titleGroup
	Theme.Bind(titleLabel, { TextColor3 = "TextPrimary" }, self.Janitor)
	self._titleLabel = titleLabel
	self._titleGroup = titleGroup

	if self.Subtitle and tostring(self.Subtitle) ~= "" then
		local subLabel = Creator.New("TextLabel", {
			Name = "Subtitle",
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			Font = Enum.Font.Gotham,
			Text = tostring(self.Subtitle),
			TextSize = 11,
			TextColor3 = Theme.Get("TextDim"),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			LayoutOrder = 2,
			ZIndex = 12,
		})
		subLabel.Parent = titleGroup
		Theme.Bind(subLabel, { TextColor3 = "TextDim" }, self.Janitor)
		self._subtitleLabel = subLabel
	end

	-- Right cluster: Telemetry pill + Search + Minimize + Close
	local right = Creator.New("Frame", {
		Name = "Right",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -8, 0, 0),
		Size = UDim2.new(0, 260, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 11,
	})
	right.Parent = header
	Creator.List(
		right,
		Enum.FillDirection.Horizontal,
		6,
		Enum.HorizontalAlignment.Right,
		Enum.VerticalAlignment.Center,
		Enum.SortOrder.LayoutOrder
	)
	self._headerRight = right
	-- Dynamically size headerLeft from headerRight width so title never overlaps controls
	local function syncHeaderLeftWidth()
		if self._destroyed or not self._headerLeft or not self._headerRight then
			return
		end
		local reserve = math.max(110, self._headerRight.AbsoluteSize.X + 20)
		self._headerLeft.Size = UDim2.new(1, -reserve, 1, 0)
	end
	self._syncHeaderLeftWidth = syncHeaderLeftWidth
	self.Janitor:Add(right:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncHeaderLeftWidth), "Disconnect")

	-- Live telemetry pill
	local telemetryPill = Creator.New("Frame", {
		Name = "TelemetryPill",
		Size = UDim2.new(0, 0, 0, 24),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Theme.Get("Keycap"),
		BorderSizePixel = 0,
		Visible = self._telemetryEnabled,
		LayoutOrder = 1,
		ZIndex = 12,
	})
	telemetryPill.Parent = right
	Creator.Corner(telemetryPill, 4)
	Creator.Stroke(telemetryPill, "Rim", 1, 0.2)
	Creator.Padding(telemetryPill, 0, 8, 0, 8)
	Theme.Bind(telemetryPill, { BackgroundColor3 = "Keycap" }, self.Janitor)

	local telemetryLabel = Creator.New("TextLabel", {
		Name = "Text",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Font = Enum.Font.Code,
		Text = "60 FPS · 0 ON",
		TextSize = 11,
		TextColor3 = Theme.Get("TextMuted"),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 13,
	})
	telemetryLabel.Parent = telemetryPill
	Theme.Bind(telemetryLabel, { TextColor3 = "TextMuted" }, self.Janitor)
	self._telemetryPill = telemetryPill
	self._telemetryLabel = telemetryLabel

	local function makeHeaderButton(name, iconName, fallbackText, hoverToken, order, onClick)
		local btn = Creator.New("TextButton", {
			Name = name,
			AutoButtonColor = false,
			Text = "",
			Size = UDim2.fromOffset(28, 28),
			BackgroundColor3 = Theme.Get("Keycap"),
			BackgroundTransparency = 0.2,
			BorderSizePixel = 0,
			LayoutOrder = order,
			ZIndex = 12,
		})
		btn.Parent = right
		Creator.Corner(btn, 5)
		local stroke = Creator.Stroke(btn, "Rim", 1, 0.35)
		Theme.Bind(btn, { BackgroundColor3 = "Keycap" }, self.Janitor)

		local ok, iconInst = Environment.SafeCall(function()
			return Icons.Create(iconName, {
				Size = UDim2.fromOffset(14, 14),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Color = Theme.Get("TextMuted"),
				ZIndex = 13,
			}, btn)
		end)
		if ok and iconInst then
			if iconInst.Parent == nil then
				iconInst.Parent = btn
			end
			Environment.SafeCall(function()
				Icons.SetColor(iconInst, Theme.Get("TextMuted"))
			end)
			self.Janitor:Add(Theme.Changed:Connect(function()
				Environment.SafeCall(function()
					Icons.SetColor(iconInst, Theme.Get("TextMuted"))
				end)
			end), "Disconnect")
		else
			local lbl = Creator.New("TextLabel", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamBold,
				Text = fallbackText,
				TextSize = 13,
				TextColor3 = Theme.Get("TextMuted"),
				ZIndex = 13,
			})
			lbl.Parent = btn
			Theme.Bind(lbl, { TextColor3 = "TextMuted" }, self.Janitor)
		end

		self.Janitor:Add(btn.MouseEnter:Connect(function()
			local targetBg = hoverToken and Theme.Get(hoverToken) or Theme.Get("KeycapHover")
			Animator.Tween(btn, Animator.Presets and Animator.Presets.Fast or TweenInfo.new(0.12), {
				BackgroundColor3 = targetBg,
				BackgroundTransparency = 0,
			})
			if ok and iconInst then
				Environment.SafeCall(function()
					Icons.SetColor(iconInst, hoverToken and Color3.new(1, 1, 1) or Theme.Get("TextPrimary"))
				end)
			end
			stroke.Transparency = 0
		end), "Disconnect")

		self.Janitor:Add(btn.MouseLeave:Connect(function()
			Animator.Tween(btn, Animator.Presets and Animator.Presets.Fast or TweenInfo.new(0.12), {
				BackgroundColor3 = Theme.Get("Keycap"),
				BackgroundTransparency = 0.2,
			})
			if ok and iconInst then
				Environment.SafeCall(function()
					Icons.SetColor(iconInst, Theme.Get("TextMuted"))
				end)
			end
			stroke.Transparency = 0.35
		end), "Disconnect")

		self.Janitor:Add(btn.Activated:Connect(onClick), "Disconnect")
		return btn
	end

	self._searchBtn = makeHeaderButton("SearchBtn", "search", "?", nil, 2, function()
		self:_setSearchOpen(not self._searchOpen)
	end)
	self._searchBtn.Visible = self._searchEnabled

	self._minBtn = makeHeaderButton("MinBtn", "minimize", "—", nil, 3, function()
		self:Minimize(true)
	end)

	self._closeBtn = makeHeaderButton("CloseBtn", "close", "×", "Danger", 4, function()
		self:SetVisible(false)
	end)

	self._resetHeaderBtnVisuals = function()
		for _, b in ipairs({ self._minBtn, self._closeBtn }) do
			if b and b.Parent then
				Animator.Cancel(b)
				b.BackgroundColor3 = Theme.Get("Keycap")
				b.BackgroundTransparency = 0.2
				local st = b:FindFirstChildOfClass("UIStroke")
				if st then
					st.Transparency = 0.35
				end
				local ic = b:FindFirstChildWhichIsA("GuiObject")
				if ic and ic.Name:sub(1, 5) == "Icon_" then
					Environment.SafeCall(function()
						Icons.SetColor(ic, Theme.Get("TextMuted"))
					end)
				end
			end
		end
	end
end

function Window:_buildNavContainers()
	-- 1. Desktop 148px left sidebar
	local sidebar = Creator.New("Frame", {
		Name = "Sidebar",
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(0, SIDEBAR_WIDTH, 1, -42),
		BackgroundColor3 = Theme.Get("Recessed"),
		BorderSizePixel = 0,
		ZIndex = 5,
	})
	sidebar.Parent = self.MainFrame
	Theme.Bind(sidebar, { BackgroundColor3 = "Recessed" }, self.Janitor)
	self._sidebar = sidebar

	local sidebarBorder = Creator.New("Frame", {
		Name = "RightBorder",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 1, 1, 0),
		BackgroundColor3 = Theme.Get("Rim"),
		BorderSizePixel = 0,
		ZIndex = 6,
	})
	sidebarBorder.Parent = sidebar
	Theme.Bind(sidebarBorder, { BackgroundColor3 = "Rim" }, self.Janitor)

	local sidebarScroll = Creator.New("ScrollingFrame", {
		Name = "TabList",
		Size = UDim2.new(1, -1, 1, 0),
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 2,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		ScrollBarImageColor3 = Theme.Get("Rim"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 6,
	})
	sidebarScroll.Parent = sidebar
	local sidebarInner = Creator.New("Frame", {
		Name = "SidebarInner",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 6,
	})
	sidebarInner.Parent = sidebarScroll
	Creator.Padding(sidebarInner, 8, 8, 8, 8)
	Creator.List(
		sidebarInner,
		Enum.FillDirection.Vertical,
		4,
		Enum.HorizontalAlignment.Left,
		Enum.VerticalAlignment.Top,
		Enum.SortOrder.LayoutOrder
	)
	Theme.Bind(sidebarScroll, { ScrollBarImageColor3 = "Rim" }, self.Janitor)
	self._sidebarScroll = sidebarInner

	-- 2. Compact / Landscape 46px left icon-only rail
	local rail = Creator.New("Frame", {
		Name = "CompactRail",
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(0, RAIL_WIDTH, 1, -42),
		BackgroundColor3 = Theme.Get("Recessed"),
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 5,
	})
	rail.Parent = self.MainFrame
	Theme.Bind(rail, { BackgroundColor3 = "Recessed" }, self.Janitor)
	self._rail = rail

	local railBorder = Creator.New("Frame", {
		Name = "RightBorder",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 1, 1, 0),
		BackgroundColor3 = Theme.Get("Rim"),
		BorderSizePixel = 0,
		ZIndex = 6,
	})
	railBorder.Parent = rail
	Theme.Bind(railBorder, { BackgroundColor3 = "Rim" }, self.Janitor)

	local railScroll = Creator.New("ScrollingFrame", {
		Name = "IconList",
		Size = UDim2.new(1, -1, 1, 0),
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 0,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 6,
	})
	railScroll.Parent = rail
	local railInner = Creator.New("Frame", {
		Name = "RailInner",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 6,
	})
	railInner.Parent = railScroll
	Creator.Padding(railInner, 6, 4, 6, 4)
	Creator.List(
		railInner,
		Enum.FillDirection.Vertical,
		4,
		Enum.HorizontalAlignment.Center,
		Enum.VerticalAlignment.Top,
		Enum.SortOrder.LayoutOrder
	)
	self._railScroll = railInner

	-- 3. Mobile 48px bottom thumb-zone tab bar
	local bottomBar = Creator.New("Frame", {
		Name = "MobileBottomBar",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0, MOBILE_NAV_HEIGHT),
		BackgroundColor3 = Theme.Get("Recessed"),
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 8,
	})
	bottomBar.Parent = self.MainFrame
	Theme.Bind(bottomBar, { BackgroundColor3 = "Recessed" }, self.Janitor)
	self._bottomBar = bottomBar

	local bottomBorder = Creator.New("Frame", {
		Name = "TopBorder",
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Theme.Get("Rim"),
		BorderSizePixel = 0,
		ZIndex = 9,
	})
	bottomBorder.Parent = bottomBar
	Theme.Bind(bottomBorder, { BackgroundColor3 = "Rim" }, self.Janitor)

	local bottomScroll = Creator.New("ScrollingFrame", {
		Name = "BottomTabList",
		Position = UDim2.fromOffset(0, 1),
		Size = UDim2.new(1, 0, 1, -1),
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollBarThickness = 0,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollingDirection = Enum.ScrollingDirection.X,
		ZIndex = 9,
	})
	bottomScroll.Parent = bottomBar
	local bottomInner = Creator.New("Frame", {
		Name = "BottomInner",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 9,
	})
	bottomInner.Parent = bottomScroll
	Creator.Padding(bottomInner, 2, 4, 2, 4)
	Creator.List(
		bottomInner,
		Enum.FillDirection.Horizontal,
		4,
		Enum.HorizontalAlignment.Left,
		Enum.VerticalAlignment.Center,
		Enum.SortOrder.LayoutOrder
	)
	self._bottomScroll = bottomInner
end

function Window:_buildContentArea()
	local content = Creator.New("Frame", {
		Name = "ContentContainer",
		Position = UDim2.fromOffset(SIDEBAR_WIDTH, 42),
		Size = UDim2.new(1, -SIDEBAR_WIDTH, 1, -42),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 2,
	})
	content.Parent = self.MainFrame
	self._contentContainer = content
end

function Window:_buildSearchPanel()
	local overlay = Creator.New("Frame", {
		Name = "SearchOverlay",
		Position = UDim2.fromOffset(0, 42),
		Size = UDim2.new(1, 0, 1, -42),
		BackgroundColor3 = Theme.Get("Recessed"),
		BackgroundTransparency = 0.06,
		BorderSizePixel = 0,
		Visible = false,
		Active = true,
		ZIndex = 40,
	})
	overlay.Parent = self.MainFrame
	Theme.Bind(overlay, { BackgroundColor3 = "Recessed" }, self.Janitor)
	self._searchOverlay = overlay

	local inner = Creator.New("Frame", {
		Name = "Inner",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 41,
	})
	inner.Parent = overlay
	Creator.Padding(inner, 12, 12, 12, 12)
	Creator.List(
		inner,
		Enum.FillDirection.Vertical,
		8,
		Enum.HorizontalAlignment.Left,
		Enum.VerticalAlignment.Top,
		Enum.SortOrder.LayoutOrder
	)

	-- Search input well
	local inputWell = Creator.New("Frame", {
		Name = "SearchWell",
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundColor3 = Theme.Get("Chassis"),
		BorderSizePixel = 0,
		LayoutOrder = 1,
		ZIndex = 42,
	})
	inputWell.Parent = inner
	Creator.Corner(inputWell, 6)
	local wellStroke = Creator.Stroke(inputWell, "Rim", 1, 0)
	Theme.Bind(inputWell, { BackgroundColor3 = "Chassis" }, self.Janitor)

	local okIcon, sIcon = Environment.SafeCall(function()
		return Icons.Create("search", {
			Size = UDim2.fromOffset(14, 14),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 10, 0.5, 0),
			Color = Theme.Get("TextDim"),
			ZIndex = 43,
		}, inputWell)
	end)
	if okIcon and sIcon then
		if sIcon.Parent == nil then
			sIcon.Parent = inputWell
		end
		Environment.SafeCall(function()
			Icons.SetColor(sIcon, Theme.Get("TextDim"))
		end)
		self.Janitor:Add(Theme.Changed:Connect(function()
			Environment.SafeCall(function()
				Icons.SetColor(sIcon, Theme.Get("TextDim"))
			end)
		end), "Disconnect")
	end

	local searchBox = Creator.New("TextBox", {
		Name = "SearchInput",
		Position = UDim2.fromOffset(32, 0),
		Size = UDim2.new(1, -68, 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		PlaceholderText = "Search controls across all tabs...",
		PlaceholderColor3 = Theme.Get("TextDim"),
		Text = "",
		TextSize = 13,
		TextColor3 = Theme.Get("TextPrimary"),
		TextXAlignment = Enum.TextXAlignment.Left,
		ClearTextOnFocus = false,
		ZIndex = 43,
	})
	searchBox.Parent = inputWell
	Theme.Bind(searchBox, {
		TextColor3 = "TextPrimary",
		PlaceholderColor3 = "TextDim",
	}, self.Janitor)
	self._searchBox = searchBox

	local closeSearchBtn = Creator.New("TextButton", {
		Name = "CloseSearch",
		AutoButtonColor = false,
		Text = "×",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(24, 24),
		BackgroundColor3 = Theme.Get("Keycap"),
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextColor3 = Theme.Get("TextMuted"),
		BorderSizePixel = 0,
		ZIndex = 43,
	})
	closeSearchBtn.Parent = inputWell
	Creator.Corner(closeSearchBtn, 4)
	Theme.Bind(closeSearchBtn, {
		BackgroundColor3 = "Keycap",
		TextColor3 = "TextMuted",
	}, self.Janitor)

	self.Janitor:Add(closeSearchBtn.Activated:Connect(function()
		self:_setSearchOpen(false)
	end), "Disconnect")

	self.Janitor:Add(searchBox.Focused:Connect(function()
		wellStroke.Color = Theme.Get("Accent")
	end), "Disconnect")

	self.Janitor:Add(searchBox.FocusLost:Connect(function()
		wellStroke.Color = Theme.Get("Rim")
	end), "Disconnect")

	-- Scrolling results list
	local resultsFrame = Creator.New("ScrollingFrame", {
		Name = "Results",
		Size = UDim2.new(1, 0, 1, -44),
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		ScrollBarImageColor3 = Theme.Get("Rim"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		LayoutOrder = 2,
		ZIndex = 42,
	})
	resultsFrame.Parent = inner
	local resultsInner = Creator.New("Frame", {
		Name = "ResultsInner",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 42,
	})
	resultsInner.Parent = resultsFrame
	Creator.Padding(resultsInner, 2, 2, 2, 2)
	Creator.List(
		resultsInner,
		Enum.FillDirection.Vertical,
		6,
		Enum.HorizontalAlignment.Left,
		Enum.VerticalAlignment.Top,
		Enum.SortOrder.LayoutOrder
	)
	Theme.Bind(resultsFrame, { ScrollBarImageColor3 = "Rim" }, self.Janitor)
	self._searchResults = resultsInner

	self.Janitor:Add(searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		if self._searchOpen then
			self:_refreshSearchResults(searchBox.Text)
		end
	end), "Disconnect")
end

function Window:_setSearchOpen(open)
	if self._destroyed or not self._searchEnabled then
		return
	end
	self._searchOpen = open == true
	self._searchOverlay.Visible = self._searchOpen
	if self._searchOpen then
		self:_refreshSearchResults(self._searchBox.Text)
		task.defer(function()
			if not self._destroyed and self._searchOpen and self._searchBox and self._searchBox.Parent then
				self._searchBox:CaptureFocus()
			end
		end)
	elseif self._searchBox and self._searchBox:IsFocused() then
		self._searchBox:ReleaseFocus()
	end
end

function Window:_refreshSearchResults(query)
	local container = self._searchResults
	if not container then
		return
	end
	for _, child in ipairs(container:GetChildren()) do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end

	local trimmed = string.lower((tostring(query or "")):gsub("^%s+", ""):gsub("%s+$", ""))
	local matches = {}

	for _, entry in ipairs(self._searchables) do
		local tabAlive = (not entry or not entry.Tab) or (not entry.Tab._destroyed and entry.Tab.Visible)
		local handleInst = entry and entry.Handle and entry.Handle.Instance
		local instLive = (not entry or not entry.Handle) or (handleInst ~= nil and handleInst.Parent ~= nil and handleInst.Visible)
		if entry and tabAlive and instLive then
			local title = tostring(entry.Title or "")
			local desc = tostring(entry.Desc or "")
			-- Read live title/desc labels when available (reflects SetTitle / SetDesc)
			if handleInst then
				local liveTitle = handleInst:FindFirstChild("Title", true)
				if liveTitle and liveTitle:IsA("TextLabel") and liveTitle.Text ~= "" then
					title = liveTitle.Text
				end
				local liveDesc = handleInst:FindFirstChild("Desc", true)
				if liveDesc and liveDesc:IsA("TextLabel") then
					desc = liveDesc.Visible and liveDesc.Text or ""
				end
			end
			local tabTitle = (entry.Tab and entry.Tab.Title) and tostring(entry.Tab.Title) or ""
			if trimmed == "" then
				table.insert(matches, { Entry = entry, Title = title, Desc = desc })
			else
				local hay = string.lower(title .. " " .. desc .. " " .. tabTitle)
				if string.find(hay, trimmed, 1, true) then
					table.insert(matches, { Entry = entry, Title = title, Desc = desc })
				end
			end
		end
		if #matches >= 40 then
			break
		end
	end

	if #matches == 0 then
		local emptyLbl = Creator.New("TextLabel", {
			Size = UDim2.new(1, 0, 0, 44),
			BackgroundTransparency = 1,
			Font = Enum.Font.Gotham,
			Text = trimmed == "" and "No searchable controls registered yet." or ("No controls match \"" .. query .. "\""),
			TextSize = 12,
			TextColor3 = Theme.Get("TextDim"),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			ZIndex = 43,
		})
		emptyLbl.Parent = container
		return
	end

	for idx, match in ipairs(matches) do
		local entry = match.Entry
		local row = Creator.New("TextButton", {
			Name = "Result_" .. tostring(idx),
			AutoButtonColor = false,
			Text = "",
			Size = UDim2.new(1, 0, 0, 46),
			BackgroundColor3 = Theme.Get("Keycap"),
			BorderSizePixel = 0,
			LayoutOrder = idx,
			ZIndex = 43,
		})
		row.Parent = container
		Creator.Corner(row, 6)
		local rowStroke = Creator.Stroke(row, Theme.Get("Rim"), 1, 0.25)

		local textCol = Creator.New("Frame", {
			Position = UDim2.fromOffset(10, 0),
			Size = UDim2.new(1, -110, 1, 0),
			BackgroundTransparency = 1,
			ZIndex = 44,
		})
		textCol.Parent = row
		Creator.List(
			textCol,
			Enum.FillDirection.Vertical,
			2,
			Enum.HorizontalAlignment.Left,
			Enum.VerticalAlignment.Center,
			Enum.SortOrder.LayoutOrder
		)

		local titleLbl = Creator.New("TextLabel", {
			Size = UDim2.new(1, 0, 0, 16),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamSemibold,
			Text = tostring(match.Title or "Control"),
			TextSize = 12,
			TextColor3 = Theme.Get("TextPrimary"),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			LayoutOrder = 1,
			ZIndex = 44,
		})
		titleLbl.Parent = textCol

		if match.Desc and tostring(match.Desc) ~= "" then
			local descLbl = Creator.New("TextLabel", {
				Size = UDim2.new(1, 0, 0, 14),
				BackgroundTransparency = 1,
				Font = Enum.Font.Gotham,
				Text = tostring(match.Desc),
				TextSize = 11,
				TextColor3 = Theme.Get("TextMuted"),
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				LayoutOrder = 2,
				ZIndex = 44,
			})
			descLbl.Parent = textCol
		end

		if entry.Tab then
			local chip = Creator.New("Frame", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.new(0, 0, 0, 22),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundColor3 = Theme.Get("Recessed"),
				BorderSizePixel = 0,
				ZIndex = 44,
			})
			chip.Parent = row
			Creator.Corner(chip, 4)
			Creator.Stroke(chip, Theme.Get("Rim"), 1, 0.2)
			Creator.Padding(chip, 0, 8, 0, 8)

			local chipLbl = Creator.New("TextLabel", {
				Size = UDim2.new(0, 0, 1, 0),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				Font = Enum.Font.GothamSemibold,
				Text = tostring(entry.Tab.Title),
				TextSize = 10,
				TextColor3 = Theme.Get("Accent"),
				ZIndex = 45,
			})
			chipLbl.Parent = chip
		end

		row.MouseEnter:Connect(function()
			Animator.Tween(row, Animator.Presets and Animator.Presets.Fast or TweenInfo.new(0.1), {
				BackgroundColor3 = Theme.Get("KeycapHover"),
			})
			rowStroke.Color = Theme.Get("Accent")
			rowStroke.Transparency = 0
		end)
		row.MouseLeave:Connect(function()
			Animator.Tween(row, Animator.Presets and Animator.Presets.Fast or TweenInfo.new(0.1), {
				BackgroundColor3 = Theme.Get("Keycap"),
			})
			rowStroke.Color = Theme.Get("Rim")
			rowStroke.Transparency = 0.25
		end)
		row.Activated:Connect(function()
			self:_setSearchOpen(false)
			if entry.Tab and (entry.Tab._destroyed or not entry.Tab.Visible) then
				return
			end
			if entry.Tab then
				self:SelectTab(entry.Tab)
				if entry.Handle and entry.Tab.ScrollToComponent then
					entry.Tab:ScrollToComponent(entry.Handle)
				end
			end
			-- Brief cyan highlight pulse inset so ClipsDescendants never clips the stroke
			if entry.Handle and entry.Handle.Instance and entry.Handle.Instance:IsA("GuiObject") then
				local targetInst = entry.Handle.Instance
				local pulse = Creator.New("Frame", {
					Name = "SearchPulse",
					Position = UDim2.fromOffset(2, 2),
					Size = UDim2.new(1, -4, 1, -4),
					BackgroundTransparency = 1,
					BorderSizePixel = 0,
					ZIndex = 50,
				})
				Creator.Corner(pulse, 4)
				local ps = Creator.Stroke(pulse, Theme.Get("Accent"), 2, 0)
				pulse.Parent = targetInst
				Animator.Tween(ps, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
					Transparency = 1,
				}, function()
					if pulse and pulse.Parent then
						pulse:Destroy()
					end
				end)
			end
		end)
	end
end

function Window:_buildResizeGrip()
	local grip = Creator.New("TextButton", {
		Name = "ResizeGrip",
		AutoButtonColor = false,
		Text = "",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -1, 1, -1),
		Size = UDim2.fromOffset(18, 18),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 30,
	})
	grip.Parent = self.MainFrame
	self._resizeGrip = grip

	local ok, gripIcon = Environment.SafeCall(function()
		return Icons.Create("grip", {
			Size = UDim2.fromOffset(12, 12),
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.new(1, -3, 1, -3),
			Color = Theme.Get("TextDim"),
			ZIndex = 31,
		}, grip)
	end)
	if ok and gripIcon then
		if gripIcon.Parent == nil then
			gripIcon.Parent = grip
		end
		Environment.SafeCall(function()
			Icons.SetColor(gripIcon, Theme.Get("TextDim"))
		end)
		self.Janitor:Add(Theme.Changed:Connect(function()
			Environment.SafeCall(function()
				Icons.SetColor(gripIcon, Theme.Get("TextDim"))
			end)
		end), "Disconnect")
		self.Janitor:Add(grip.MouseEnter:Connect(function()
			Environment.SafeCall(function()
				Icons.SetColor(gripIcon, Theme.Get("Accent"))
			end)
		end), "Disconnect")
		self.Janitor:Add(grip.MouseLeave:Connect(function()
			Environment.SafeCall(function()
				Icons.SetColor(gripIcon, Theme.Get("TextDim"))
			end)
		end), "Disconnect")
	else
		-- Crisp native 3-dot diagonal fallback grip
		for i = 0, 2 do
			local dot = Creator.New("Frame", {
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, -(3 + i * 4), 1, -(3 + (2 - i) * 4)),
				Size = UDim2.fromOffset(2, 2),
				BackgroundColor3 = Theme.Get("TextDim"),
				BorderSizePixel = 0,
				ZIndex = 31,
			})
			dot.Parent = grip
			Theme.Bind(dot, { BackgroundColor3 = "TextDim" }, self.Janitor)
		end
	end
end

function Window:_buildMinimizedPill()
	local state = self.Responsive:GetState()
	local insetY = (state and state.GuiInset and state.GuiInset.Y) or 0
	local pill = Creator.New("TextButton", {
		Name = "MinimizedPill",
		AutoButtonColor = false,
		Text = "",
		Position = UDim2.fromOffset(14, math.max(14, insetY + 12)),
		Size = UDim2.new(0, 0, 0, 34),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Theme.Get("Chassis"),
		BorderSizePixel = 0,
		Visible = false,
		Active = true,
		ZIndex = 100,
	})
	pill.Parent = self.ScreenGui
	Creator.Corner(pill, 17)
	local pillStroke = Creator.Stroke(pill, "Rim", 1, 0)
	Creator.Padding(pill, 0, 12, 0, 10)
	Creator.List(
		pill,
		Enum.FillDirection.Horizontal,
		7,
		Enum.HorizontalAlignment.Left,
		Enum.VerticalAlignment.Center,
		Enum.SortOrder.LayoutOrder
	)
	Theme.Bind(pill, { BackgroundColor3 = "Chassis" }, self.Janitor)

	local pillLed = Creator.LedDot(8, true, self.Janitor)
	pillLed.LayoutOrder = 1
	pillLed.ZIndex = 101
	pillLed.Parent = pill
	self._pillLed = pillLed

	local pillText = Creator.New("TextLabel", {
		Name = "Label",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = string.format("%s · %d ON", self._minimizedText, self._activeCount),
		TextSize = 12,
		TextColor3 = Theme.Get("TextPrimary"),
		LayoutOrder = 2,
		ZIndex = 101,
	})
	pillText.Parent = pill
	Theme.Bind(pillText, { TextColor3 = "TextPrimary" }, self.Janitor)
	self._minimizedPill = pill
	self._pillLabel = pillText

	-- Track active pointer drag distance so dragging never accidentally restores
	local pressStartPos = nil
	local activePillInput = nil
	local pillWasDragged = false
	local pillChangedConn = nil
	local pillEndedConn = nil

	local function disconnectPillDrag()
		if pillChangedConn then
			pillChangedConn:Disconnect()
			pillChangedConn = nil
		end
		if pillEndedConn then
			pillEndedConn:Disconnect()
			pillEndedConn = nil
		end
	end

	self.Janitor:Add(disconnectPillDrag)

	self.Janitor:Add(pill.InputBegan:Connect(function(input)
		if activePillInput then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			activePillInput = input
			pressStartPos = input.Position
			pillWasDragged = false
			disconnectPillDrag()
			pillChangedConn = UserInputService.InputChanged:Connect(function(moveInput)
				if not activePillInput then
					return
				end
				if activePillInput.UserInputType == Enum.UserInputType.Touch and moveInput ~= activePillInput then
					return
				end
				if moveInput.UserInputType == Enum.UserInputType.MouseMovement or moveInput.UserInputType == Enum.UserInputType.Touch then
					if (moveInput.Position - pressStartPos).Magnitude >= 6 then
						pillWasDragged = true
					end
				end
			end)
			pillEndedConn = UserInputService.InputEnded:Connect(function(endInput)
				if not activePillInput then
					return
				end
				local match = endInput == activePillInput
					or (endInput.UserInputType == Enum.UserInputType.MouseButton1 and activePillInput.UserInputType == Enum.UserInputType.MouseButton1)
				if match then
					local wasDragged = pillWasDragged
					activePillInput = nil
					pressStartPos = nil
					pillWasDragged = false
					disconnectPillDrag()
					if not wasDragged and self._minimized and self._visible then
						pillStroke.Color = Theme.Get("Rim")
						self:Minimize(false)
					end
				end
			end)
		end
	end), "Disconnect")

	self._pillStroke = pillStroke
	self.Janitor:Add(pill.MouseEnter:Connect(function()
		pillStroke.Color = Theme.Get("Accent")
	end), "Disconnect")
	self.Janitor:Add(pill.MouseLeave:Connect(function()
		pillStroke.Color = Theme.Get("Rim")
	end), "Disconnect")

	self.Responsive:MakeDraggable(pill, pill, self.Janitor)
end

function Window:_buildTooltip()
	local tip = Creator.New("Frame", {
		Name = "NavTooltip",
		Size = UDim2.new(0, 0, 0, 26),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Theme.Get("Keycap"),
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 150,
	})
	tip.Parent = self.OverlayLayer
	Creator.Corner(tip, 5)
	Creator.Stroke(tip, "Rim", 1, 0)
	Creator.Padding(tip, 0, 9, 0, 9)
	Theme.Bind(tip, { BackgroundColor3 = "Keycap" }, self.Janitor)

	local tipLabel = Creator.New("TextLabel", {
		Name = "Text",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamSemibold,
		Text = "",
		TextSize = 11,
		TextColor3 = Theme.Get("TextPrimary"),
		ZIndex = 151,
	})
	tipLabel.Parent = tip
	Theme.Bind(tipLabel, { TextColor3 = "TextPrimary" }, self.Janitor)

	self._tooltip = tip
	self._tooltipLabel = tipLabel
end

function Window:_showTooltip(text, anchorObj)
	if not self._tooltip or not anchorObj or self._currentBreakpoint ~= "compact" then
		return
	end
	self._tooltipLabel.Text = tostring(text or "")
	local origin = self.OverlayLayer and self.OverlayLayer.AbsolutePosition or Vector2.new(0, 0)
	local overlaySize = self.OverlayLayer and self.OverlayLayer.AbsoluteSize or Vector2.new(1280, 720)
	local pos = anchorObj.AbsolutePosition
	local size = anchorObj.AbsoluteSize
	local relX = pos.X - origin.X + size.X + 8
	local relY = pos.Y - origin.Y + math.floor((size.Y - 26) * 0.5)
	if overlaySize.X > 0 and overlaySize.Y > 0 then
		relX = math.clamp(relX, 4, math.max(4, overlaySize.X - 120))
		relY = math.clamp(relY, 4, math.max(4, overlaySize.Y - 30))
	end
	self._tooltip.Position = UDim2.fromOffset(relX, relY)
	self._tooltip.Visible = true
end

function Window:_hideTooltip()
	if self._tooltip then
		self._tooltip.Visible = false
	end
end

function Window:_onWindowResized(newW, newH)
	if self._destroyed or self._inResponsiveUpdate then
		return
	end
	if typeof(newW) == "Vector2" then
		newH = newW.Y
		newW = newW.X
	end
	if type(newW) ~= "number" or type(newH) ~= "number" then
		return
	end
	self._inResponsiveUpdate = true
	self._desiredSize = UDim2.fromOffset(math.floor(newW), math.floor(newH))
	local evalState = self.Responsive:Evaluate(newW, newH)
	self:ApplyResponsive(evalState)
	self._inResponsiveUpdate = false
end

function Window:_stopTelemetryLoop()
	if self._telemetryConn then
		self._telemetryConn:Disconnect()
		self._telemetryConn = nil
	end
end

function Window:_syncTelemetryLoop()
	local shouldRun = not self._destroyed and self._visible and not self._minimized and self._telemetryEnabled
	if not shouldRun then
		self:_stopTelemetryLoop()
		return
	end
	if self._telemetryConn then
		return
	end
	local signal = RunService.RenderStepped or RunService.Heartbeat
	if not signal then
		return
	end

	local frames = 0
	local elapsed = 0

	self._telemetryConn = signal:Connect(function(dt)
		if self._destroyed or not self._visible or self._minimized or not self._telemetryEnabled then
			self:_stopTelemetryLoop()
			return
		end
		frames = frames + 1
		elapsed = elapsed + (dt or 0)
		if elapsed >= TELEMETRY_INTERVAL then
			local fps = math.clamp(math.floor((frames / elapsed) + 0.5), 1, 999)
			frames = 0
			elapsed = 0
			self:_renderTelemetry(fps, readPingMs())
		end
	end)
end

function Window:_renderTelemetry(fps, pingMs)
	if not self._telemetryLabel then
		return
	end
	if self._currentBreakpoint == "mobile" then
		self._telemetryLabel.Text = string.format("%d ON", self._activeCount)
		return
	end
	if pingMs ~= nil then
		self._telemetryLabel.Text = string.format("%d FPS · %dms · %d ON", fps or 60, pingMs, self._activeCount)
	else
		self._telemetryLabel.Text = string.format("%d FPS · %d ON", fps or 60, self._activeCount)
	end
end

function Window:_createTabNavButtons(tab)
	self._navOrderCounter = self._navOrderCounter + 1
	local order = self._navOrderCounter
	local entry = { Tab = tab }

	-- 1. Desktop sidebar button (148px wide)
	local sBtn = Creator.New("TextButton", {
		Name = "SideTab_" .. tab.Title,
		AutoButtonColor = false,
		Text = "",
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = Theme.Get("Keycap"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = order,
		ZIndex = 7,
	})
	sBtn.Parent = self._sidebarScroll
	Creator.Corner(sBtn, 5)
	tab.Janitor:Add(sBtn, "Destroy")

	local sBar = Creator.New("Frame", {
		Name = "Indicator",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(0, 3, 0, 18),
		BackgroundColor3 = Theme.Get("Accent"),
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 8,
	})
	sBar.Parent = sBtn
	Creator.Corner(sBar, 2)
	Theme.Bind(sBar, { BackgroundColor3 = "Accent" }, tab.Janitor)

	local sIcon
	local iconOffset = 10
	if tab.Icon then
		local ok, iconInst = Environment.SafeCall(function()
			return Icons.Create(tab.Icon, {
				Size = UDim2.fromOffset(15, 15),
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 10, 0.5, 0),
				Color = Theme.Get("TextMuted"),
				ZIndex = 8,
			}, sBtn)
		end)
		if ok and iconInst then
			sIcon = iconInst
			if sIcon.Parent == nil then
				sIcon.Parent = sBtn
			end
			iconOffset = 31
		end
	end

	local sLabel = Creator.New("TextLabel", {
		Name = "Label",
		Position = UDim2.fromOffset(iconOffset, 0),
		Size = UDim2.new(1, -(iconOffset + 8), 1, 0),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamSemibold,
		Text = tab.Title,
		TextSize = 12,
		TextColor3 = Theme.Get("TextMuted"),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 8,
	})
	sLabel.Parent = sBtn

	local sBadge = Creator.New("Frame", {
		Name = "Badge",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.new(0, 0, 0, 16),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Theme.Get("Accent"),
		BorderSizePixel = 0,
		Visible = tab.Badge ~= nil and tostring(tab.Badge) ~= "",
		ZIndex = 8,
	})
	sBadge.Parent = sBtn
	Creator.Corner(sBadge, 8)
	Creator.Padding(sBadge, 0, 5, 0, 5)
	Theme.Bind(sBadge, { BackgroundColor3 = "Accent" }, tab.Janitor)

	local sBadgeText = Creator.New("TextLabel", {
		Name = "Text",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamBold,
		Text = tab.Badge ~= nil and tostring(tab.Badge) or "",
		TextSize = 9,
		TextColor3 = Theme.Get("AccentContrast"),
		ZIndex = 9,
	})
	sBadgeText.Parent = sBadge
	Theme.Bind(sBadgeText, { TextColor3 = "AccentContrast" }, tab.Janitor)

	tab.Janitor:Add(sBtn.Activated:Connect(function()
		self:SelectTab(tab)
	end), "Disconnect")
	tab.Janitor:Add(sBtn.MouseEnter:Connect(function()
		if not tab.Selected then
			Animator.Tween(sBtn, Animator.Presets and Animator.Presets.Fast or TweenInfo.new(0.1), {
				BackgroundColor3 = Theme.Get("Keycap"),
				BackgroundTransparency = 0.45,
			})
			sLabel.TextColor3 = Theme.Get("TextPrimary")
		end
	end), "Disconnect")
	tab.Janitor:Add(sBtn.MouseLeave:Connect(function()
		if not tab.Selected then
			Animator.Tween(sBtn, Animator.Presets and Animator.Presets.Fast or TweenInfo.new(0.1), {
				BackgroundTransparency = 1,
			})
			sLabel.TextColor3 = Theme.Get("TextMuted")
		end
	end), "Disconnect")

	entry.SideBtn = sBtn
	entry.SideBar = sBar
	entry.SideIcon = sIcon
	entry.SideLabel = sLabel
	entry.SideBadge = sBadge
	entry.SideBadgeText = sBadgeText

	-- 2. Compact icon-only rail button (38x38 inside 46px rail)
	local rBtn = Creator.New("TextButton", {
		Name = "RailTab_" .. tab.Title,
		AutoButtonColor = false,
		Text = "",
		Size = UDim2.fromOffset(36, 36),
		BackgroundColor3 = Theme.Get("Keycap"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = order,
		ZIndex = 7,
	})
	rBtn.Parent = self._railScroll
	Creator.Corner(rBtn, 6)
	tab.Janitor:Add(rBtn, "Destroy")

	local rBar = Creator.New("Frame", {
		Name = "Indicator",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, -4, 0.5, 0),
		Size = UDim2.new(0, 3, 0, 18),
		BackgroundColor3 = Theme.Get("Accent"),
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 8,
	})
	rBar.Parent = rBtn
	Creator.Corner(rBar, 2)
	Theme.Bind(rBar, { BackgroundColor3 = "Accent" }, tab.Janitor)

	local rIcon
	if tab.Icon then
		local ok, iconInst = Environment.SafeCall(function()
			return Icons.Create(tab.Icon, {
				Size = UDim2.fromOffset(17, 17),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Color = Theme.Get("TextMuted"),
				ZIndex = 8,
			}, rBtn)
		end)
		if ok and iconInst then
			rIcon = iconInst
			if rIcon.Parent == nil then
				rIcon.Parent = rBtn
			end
		end
	end
	if not rIcon then
		local rFallback = Creator.New("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Font = Enum.Font.GothamBold,
			Text = string.upper(string.sub(tab.Title, 1, 2)),
			TextSize = 11,
			TextColor3 = Theme.Get("TextMuted"),
			ZIndex = 8,
		})
		rFallback.Parent = rBtn
		entry.RailFallback = rFallback
	end

	tab.Janitor:Add(rBtn.Activated:Connect(function()
		self:SelectTab(tab)
		self:_hideTooltip()
	end), "Disconnect")
	tab.Janitor:Add(rBtn.MouseEnter:Connect(function()
		self:_showTooltip(tab.Title, rBtn)
		if not tab.Selected then
			Animator.Tween(rBtn, Animator.Presets and Animator.Presets.Fast or TweenInfo.new(0.1), {
				BackgroundColor3 = Theme.Get("Keycap"),
				BackgroundTransparency = 0.4,
			})
		end
	end), "Disconnect")
	tab.Janitor:Add(rBtn.MouseLeave:Connect(function()
		self:_hideTooltip()
		if not tab.Selected then
			Animator.Tween(rBtn, Animator.Presets and Animator.Presets.Fast or TweenInfo.new(0.1), {
				BackgroundTransparency = 1,
			})
		end
	end), "Disconnect")

	entry.RailBtn = rBtn
	entry.RailBar = rBar
	entry.RailIcon = rIcon

	-- 3. Mobile bottom thumb-zone button (44px tall touch target)
	local mBtn = Creator.New("TextButton", {
		Name = "MobileTab_" .. tab.Title,
		AutoButtonColor = false,
		Text = "",
		Size = UDim2.fromOffset(68, 44),
		BackgroundColor3 = Theme.Get("Keycap"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = order,
		ZIndex = 10,
	})
	mBtn.Parent = self._bottomScroll
	Creator.Corner(mBtn, 6)
	tab.Janitor:Add(mBtn, "Destroy")

	local mBar = Creator.New("Frame", {
		Name = "Indicator",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.new(0, 24, 0, 2),
		BackgroundColor3 = Theme.Get("Accent"),
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 11,
	})
	mBar.Parent = mBtn
	Creator.Corner(mBar, 2)
	Theme.Bind(mBar, { BackgroundColor3 = "Accent" }, tab.Janitor)

	local mIcon
	if tab.Icon then
		local ok, iconInst = Environment.SafeCall(function()
			return Icons.Create(tab.Icon, {
				Size = UDim2.fromOffset(16, 16),
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 6),
				Color = Theme.Get("TextMuted"),
				ZIndex = 11,
			}, mBtn)
		end)
		if ok and iconInst then
			mIcon = iconInst
			if mIcon.Parent == nil then
				mIcon.Parent = mBtn
			end
		end
	end

	local mLabel = Creator.New("TextLabel", {
		Name = "Label",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -4),
		Size = UDim2.new(1, -4, 0, 14),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamSemibold,
		Text = truncateLabel(tab.Title, 9),
		TextSize = 10,
		TextColor3 = Theme.Get("TextMuted"),
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 11,
	})
	mLabel.Parent = mBtn

	tab.Janitor:Add(mBtn.Activated:Connect(function()
		self:SelectTab(tab)
	end), "Disconnect")

	entry.MobileBtn = mBtn
	entry.MobileBar = mBar
	entry.MobileIcon = mIcon
	entry.MobileLabel = mLabel

	-- Re-apply colors on Theme.Changed
	tab.Janitor:Add(Theme.Changed:Connect(function()
		self:_updateTabVisuals(tab)
	end), "Disconnect")

	self._tabNavEntries[tab] = entry
	self:_updateTabVisuals(tab)
	self:_layoutMobileTabWidths()
end

function Window:_layoutMobileTabWidths()
	local visibleCount = 0
	for _, tab in ipairs(self.Tabs) do
		if tab.Visible and not tab._destroyed then
			visibleCount = visibleCount + 1
		end
	end
	if visibleCount <= 0 then
		return
	end
	local availW = (self.MainFrame and self.MainFrame.AbsoluteSize.X > 0) and self.MainFrame.AbsoluteSize.X or 360
	availW = availW - 8 - ((visibleCount - 1) * 4)
	local targetW = math.clamp(math.floor(availW / visibleCount), 60, 110)

	for _, tab in ipairs(self.Tabs) do
		local entry = self._tabNavEntries[tab]
		if entry and entry.MobileBtn then
			entry.MobileBtn.Size = UDim2.fromOffset(targetW, 42)
		end
	end
end

function Window:_updateTabVisuals(tab)
	local entry = self._tabNavEntries[tab]
	if not entry then
		return
	end

	local selected = tab.Selected == true
	local visible = tab.Visible == true
	local textCol = selected and Theme.Get("TextPrimary") or Theme.Get("TextMuted")
	local iconCol = selected and Theme.Get("Accent") or Theme.Get("TextMuted")
	local bgTransp = selected and 0 or 1
	local bgCol = selected and Theme.Get("KeycapActive") or Theme.Get("Keycap")

	-- Desktop sidebar
	entry.SideBtn.Visible = visible
	entry.SideBtn.BackgroundColor3 = bgCol
	entry.SideBtn.BackgroundTransparency = bgTransp
	entry.SideBar.Visible = selected
	entry.SideLabel.Text = tab.Title
	entry.SideLabel.TextColor3 = textCol
	if entry.SideIcon then
		Environment.SafeCall(function()
			Icons.SetColor(entry.SideIcon, iconCol)
		end)
	end
	local hasBadge = tab.Badge ~= nil and tostring(tab.Badge) ~= ""
	entry.SideBadge.Visible = hasBadge
	entry.SideBadgeText.Text = hasBadge and tostring(tab.Badge) or ""
	local badgeReserve = 8
	if hasBadge then
		local bw = entry.SideBadge.AbsoluteSize.X
		badgeReserve = math.max(38, (bw > 0 and (bw + 12) or 42))
	end
	entry.SideLabel.Size = UDim2.new(1, -((entry.SideIcon and 31 or 10) + badgeReserve), 1, 0)

	-- Compact rail
	entry.RailBtn.Visible = visible
	entry.RailBtn.BackgroundColor3 = bgCol
	entry.RailBtn.BackgroundTransparency = bgTransp
	entry.RailBar.Visible = selected
	if entry.RailIcon then
		Environment.SafeCall(function()
			Icons.SetColor(entry.RailIcon, iconCol)
		end)
	end
	if entry.RailFallback then
		entry.RailFallback.Text = string.upper(string.sub(tab.Title, 1, 2))
		entry.RailFallback.TextColor3 = iconCol
	end

	-- Mobile bottom bar
	entry.MobileBtn.Visible = visible
	entry.MobileBtn.BackgroundColor3 = bgCol
	entry.MobileBtn.BackgroundTransparency = bgTransp
	entry.MobileBar.Visible = selected
	entry.MobileLabel.Text = truncateLabel(tab.Title, 9)
	entry.MobileLabel.TextColor3 = textCol
	if entry.MobileIcon then
		Environment.SafeCall(function()
			Icons.SetColor(entry.MobileIcon, iconCol)
		end)
	end
end

function Window:_selectFirstVisibleTab(excludeTab)
	for _, t in ipairs(self.Tabs) do
		if t ~= excludeTab and t.Visible and not t._destroyed then
			self:SelectTab(t)
			return
		end
	end
	-- No visible tab remains: clear selection and hide every page cleanly
	self._selectedTab = nil
	for _, t in ipairs(self.Tabs) do
		if t and not t._destroyed then
			t.Selected = false
			if t.Page then
				t.Page.Visible = false
			end
			self:_updateTabVisuals(t)
		end
	end
end

function Window:_removeTab(tab)
	if not tab then
		return
	end
	for i = #self.Tabs, 1, -1 do
		if self.Tabs[i] == tab then
			table.remove(self.Tabs, i)
			break
		end
	end
	self._tabNavEntries[tab] = nil
	for i = #self._searchables, 1, -1 do
		local entry = self._searchables[i]
		if entry and entry.Tab == tab then
			table.remove(self._searchables, i)
		end
	end
	self:_layoutMobileTabWidths()
	if self._selectedTab == tab then
		self:_selectFirstVisibleTab(tab)
	end
end

function Window:Tab(optsOrTitle, icon, badge)
	if self._destroyed then
		return nil
	end
	local opts
	if type(optsOrTitle) == "string" then
		opts = {
			Title = optsOrTitle,
			Icon = icon,
			Badge = badge,
		}
	else
		opts = optsOrTitle or {}
	end
	local tab = Tab.new(self, opts)
	table.insert(self.Tabs, tab)
	self:_createTabNavButtons(tab)

	if self._selectedTab == nil and tab.Visible then
		self:SelectTab(tab)
	end

	return tab
end

function Window:Divider()
	self._navOrderCounter = self._navOrderCounter + 1
	local order = self._navOrderCounter

	local sDiv = Creator.New("Frame", {
		Name = "NavDivider",
		Size = UDim2.new(1, 0, 0, 9),
		BackgroundTransparency = 1,
		LayoutOrder = order,
		ZIndex = 7,
	})
	sDiv.Parent = self._sidebarScroll
	local sLine = Creator.New("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 4, 0.5, 0),
		Size = UDim2.new(1, -8, 0, 1),
		BackgroundColor3 = Theme.Get("Rim"),
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		ZIndex = 7,
	})
	sLine.Parent = sDiv
	Theme.Bind(sLine, { BackgroundColor3 = "Rim" }, self.Janitor)

	local rDiv = Creator.New("Frame", {
		Name = "RailDivider",
		Size = UDim2.new(1, 0, 0, 7),
		BackgroundTransparency = 1,
		LayoutOrder = order,
		ZIndex = 7,
	})
	rDiv.Parent = self._railScroll
	local rLine = Creator.New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(0, 22, 0, 1),
		BackgroundColor3 = Theme.Get("Rim"),
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		ZIndex = 7,
	})
	rLine.Parent = rDiv
	Theme.Bind(rLine, { BackgroundColor3 = "Rim" }, self.Janitor)
end

function Window:SelectTab(tabOrIndex)
	if self._destroyed then
		return
	end
	local target = nil
	if type(tabOrIndex) == "number" then
		target = self.Tabs[tabOrIndex]
	elseif type(tabOrIndex) == "table" then
		target = tabOrIndex
	elseif type(tabOrIndex) == "string" then
		for _, t in ipairs(self.Tabs) do
			if t.Title == tabOrIndex then
				target = t
				break
			end
		end
	end

	if not target or target._destroyed or not target.Visible then
		return
	end

	self._selectedTab = target

	for _, t in ipairs(self.Tabs) do
		local isTarget = (t == target)
		t.Selected = isTarget
		if t.Page then
			t.Page.Visible = isTarget
		end
		self:_updateTabVisuals(t)
	end
end

function Window:Notify(optsOrTitle, content, notifyType, duration, icon)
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
	if self.Notifications then
		return self.Notifications:Notify(opts)
	end
	return nil
end

function Window:Minimize(minimized)
	if self._destroyed or not self.MainFrame then
		return
	end
	if minimized == nil then
		minimized = not self._minimized
	end
	minimized = minimized == true
	if self._minimized == minimized then
		return
	end
	self._minimized = minimized

	if self._searchOpen and minimized then
		self:_setSearchOpen(false)
	end
	self:_hideTooltip()
	if self._resetHeaderBtnVisuals then
		self._resetHeaderBtnVisuals()
	end
	if self._pillStroke then
		self._pillStroke.Color = Theme.Get("Rim")
	end

	if minimized then
		self.MainFrame.Visible = false
		if self._minimizedPill then
			self._minimizedPill.Visible = self._visible
			self:UpdateActiveCount()
			if self._visible then
				task.defer(function()
					if not self._destroyed and self._minimizedPill and self._minimizedPill.Visible then
						self._minimizedPill.Position = self.Responsive:ClampPosition(self._minimizedPill.Position, self._minimizedPill.AbsoluteSize)
					end
				end)
			end
		end
	else
		if self._minimizedPill then
			self._minimizedPill.Visible = false
		end
		self.MainFrame.Visible = self._visible
		if self._visible then
			self:UpdateActiveCount()
		end
	end
	self:_syncTelemetryLoop()
end

function Window:SetVisible(visible)
	if self._destroyed or not self.MainFrame then
		return
	end
	visible = visible == true
	self._visible = visible
	self:_hideTooltip()
	if self._resetHeaderBtnVisuals then
		self._resetHeaderBtnVisuals()
	end
	if self._pillStroke then
		self._pillStroke.Color = Theme.Get("Rim")
	end

	if not visible and self._searchOpen then
		self:_setSearchOpen(false)
	end

	if visible then
		if self._minimized then
			self._minimized = false
		end
		self.MainFrame.Visible = true
		if self._minimizedPill then
			self._minimizedPill.Visible = false
		end
		self:UpdateActiveCount()
	else
		self.MainFrame.Visible = false
		if self._minimizedPill then
			self._minimizedPill.Visible = false
		end
	end
	self:_syncTelemetryLoop()
end

function Window:Toggle()
	if self._destroyed then
		return
	end
	if self._minimized then
		self:Minimize(false)
		self:SetVisible(true)
	else
		self:SetVisible(not self._visible)
	end
end

function Window:SetToggleKey(keyCode)
	self._suppressToggleUntil = os.clock() + 0.08
	self._toggleKey = resolveKeyCode(keyCode)
end

function Window:SetTitle(str)
	self.Title = tostring(str or "")
	if self._titleLabel then
		self._titleLabel.Text = self.Title
	end
end

function Window:RegisterFlag(name, handle)
	if type(name) ~= "string" or name == "" or not handle then
		return
	end
	self.Flags[name] = handle
	if self.Lib and self.Lib.Flags then
		self.Lib.Flags[name] = handle
	end
	if self.Config and self.Config.RegisterFlag then
		Environment.SafeCall(function()
			self.Config:RegisterFlag(name, handle)
		end)
	end
	if self.Lib and type(self.Lib._notifyFlagRegistered) == "function" then
		self.Lib:_notifyFlagRegistered(name, handle)
	end
	self:UpdateActiveCount()
end

function Window:GetFlag(name, default)
	local val = self.Values[name]
	if val == nil then
		return default
	end
	return val
end

function Window:SetFlag(name, value, silent)
	local handle = self.Flags[name]
	if type(handle) == "table" and type(handle.Set) == "function" then
		handle:Set(value, silent)
		return true
	end
	return false
end

function Window:WatchFlag(name, fn)
	if self.Lib and type(self.Lib.WatchFlag) == "function" then
		return self.Lib:WatchFlag(name, fn)
	end
	local handle = self.Flags[name]
	if type(handle) == "table" and type(handle.OnChanged) == "function" then
		return handle:OnChanged(fn)
	end
	return { Connected = false, Disconnect = function() end, Destroy = function() end }
end

function Window:OnUnload(fn)
	if type(fn) ~= "function" then
		return { Connected = false, Disconnect = function() end, Destroy = function() end }
	end
	local entry = { Fn = fn, Active = true }
	table.insert(self._unloadCallbacks, entry)
	local handle
	local function disconnect()
		if not handle or not handle.Connected then
			return
		end
		handle.Connected = false
		entry.Active = false
		for i = #self._unloadCallbacks, 1, -1 do
			if self._unloadCallbacks[i] == entry then
				table.remove(self._unloadCallbacks, i)
				break
			end
		end
	end
	handle = { Connected = true, Disconnect = disconnect, Destroy = disconnect }
	return handle
end

function Window:RegisterSearchable(entry)
	if type(entry) ~= "table" then
		return
	end
	table.insert(self._searchables, entry)
end

function Window:UpdateActiveCount()
	if self._destroyed then
		return 0
	end
	local seen = {}
	local count = 0

	local function checkHandle(h)
		if type(h) ~= "table" or seen[h] then
			return
		end
		seen[h] = true
		if h.Instance and h.Instance.Parent == nil then
			return
		end
		if (h.Type == "Toggle" or h.CountsAsActive == true) and h.Value == true then
			count = count + 1
		end
	end

	for _, handle in pairs(self.Flags) do
		checkHandle(handle)
	end
	for _, entry in ipairs(self._searchables) do
		if entry and entry.Handle then
			checkHandle(entry.Handle)
		end
	end

	self._activeCount = count

	if self._pillLabel then
		self._pillLabel.Text = string.format("%s · %d ON", self._minimizedText, count)
	end
	if self._headerLed then
		setLedVisual(self._headerLed, true)
	end
	if self._pillLed then
		setLedVisual(self._pillLed, true)
	end
	-- Immediately refresh the N ON counter in the telemetry pill label without waiting 0.5s
	if self._telemetryLabel then
		local cur = self._telemetryLabel.Text
		if self._currentBreakpoint == "mobile" then
			self._telemetryLabel.Text = string.format("%d ON", count)
		elseif cur and string.find(cur, "%d+ ON") then
			self._telemetryLabel.Text = (cur:gsub("%d+ ON", tostring(count) .. " ON"))
		else
			self:_renderTelemetry(60, readPingMs())
		end
	end

	return count
end

function Window:ApplyResponsive(state, force)
	if self._destroyed then
		return
	end
	if not state then
		local abs = self.MainFrame and self.MainFrame.AbsoluteSize
		if abs and abs.X > 0 and abs.Y > 0 then
			state = self.Responsive:Evaluate(abs.X, abs.Y)
		else
			state = self.Responsive:GetState()
		end
	end
	if not state then
		return
	end

	local bp = state.Breakpoint or "desktop"
	local bpChanged = (force == true) or (self._lastBreakpoint ~= bp)
	self._currentBreakpoint = bp
	self._lastBreakpoint = bp

	-- Always update lightweight width-dependent chrome
	if self._telemetryPill then
		if not self._telemetryEnabled then
			self._telemetryPill.Visible = false
		elseif bp == "mobile" then
			self._telemetryPill.Visible = (state.Width >= 340)
			if bpChanged then
				self._telemetryLabel.Text = string.format("%d ON", self._activeCount)
			end
		elseif bp == "compact" then
			self._telemetryPill.Visible = (state.Width >= 430)
		else
			self._telemetryPill.Visible = true
		end
	end

	if bp == "mobile" and not bpChanged then
		self:_layoutMobileTabWidths()
	end

	-- Short-circuit full navigation & component broadcast when breakpoint is unchanged
	if not bpChanged then
		return
	end

	self:_hideTooltip()

	local headerH = bp == "mobile" and 46 or 42
	self._header.Size = UDim2.new(1, 0, 0, headerH)

	-- Adapt header button touch targets
	local btnSize = bp == "mobile" and 34 or 28
	self._searchBtn.Size = UDim2.fromOffset(btnSize, btnSize)
	self._minBtn.Size = UDim2.fromOffset(btnSize, btnSize)
	self._closeBtn.Size = UDim2.fromOffset(btnSize, btnSize)

	if self._subtitleLabel then
		self._subtitleLabel.Visible = (bp == "desktop")
	end

	if self._syncHeaderLeftWidth then
		self._syncHeaderLeftWidth()
	else
		local reserveRight = bp == "mobile" and 165 or (bp == "compact" and 195 or 260)
		self._headerLeft.Size = UDim2.new(1, -reserveRight, 1, 0)
	end

	-- Search overlay tracks header height
	self._searchOverlay.Position = UDim2.fromOffset(0, headerH)
	self._searchOverlay.Size = UDim2.new(1, 0, 1, -headerH)

	-- Keep resize grip accessible on desktop even when resized below 400px
	local showGrip = not (state.IsMobileDevice == true or (state.ViewportSize and state.ViewportSize.X < 460))

	-- Switch between the 3 true responsive navigation modes
	if bp == "desktop" then
		self._sidebar.Visible = true
		self._sidebar.Position = UDim2.fromOffset(0, headerH)
		self._sidebar.Size = UDim2.new(0, SIDEBAR_WIDTH, 1, -headerH)
		self._rail.Visible = false
		self._bottomBar.Visible = false

		self._contentContainer.Position = UDim2.fromOffset(SIDEBAR_WIDTH, headerH)
		self._contentContainer.Size = UDim2.new(1, -SIDEBAR_WIDTH, 1, -headerH)
		self._resizeGrip.Position = UDim2.new(1, -1, 1, -1)
		self._resizeGrip.Visible = showGrip
	elseif bp == "compact" then
		self._sidebar.Visible = false
		self._rail.Visible = true
		self._rail.Position = UDim2.fromOffset(0, headerH)
		self._rail.Size = UDim2.new(0, RAIL_WIDTH, 1, -headerH)
		self._bottomBar.Visible = false

		self._contentContainer.Position = UDim2.fromOffset(RAIL_WIDTH, headerH)
		self._contentContainer.Size = UDim2.new(1, -RAIL_WIDTH, 1, -headerH)
		self._resizeGrip.Position = UDim2.new(1, -1, 1, -1)
		self._resizeGrip.Visible = showGrip
	else
		-- mobile portrait: bottom thumb-zone tab bar
		self._sidebar.Visible = false
		self._rail.Visible = false
		self._bottomBar.Visible = true
		self._bottomBar.Size = UDim2.new(1, 0, 0, MOBILE_NAV_HEIGHT)

		self._contentContainer.Position = UDim2.fromOffset(0, headerH)
		self._contentContainer.Size = UDim2.new(1, 0, 1, -(headerH + MOBILE_NAV_HEIGHT))
		self._resizeGrip.Position = UDim2.new(1, -1, 1, -(MOBILE_NAV_HEIGHT + 1))
		self._resizeGrip.Visible = showGrip
		self:_layoutMobileTabWidths()
	end

	-- Forward responsive update to all tabs & their sections/components
	for _, tab in ipairs(self.Tabs) do
		if tab and tab.ApplyResponsive then
			Environment.SafeCall(function()
				tab:ApplyResponsive(bp, state)
			end)
		end
	end
end

function Window:AddConfigSection(tab, opts)
	opts = opts or {}
	local sec = tab:Section({
		Title = opts.Title or "Config Profiles",
		Icon = opts.Icon or "save",
		Column = opts.Column or 1,
		Collapsible = opts.Collapsible,
		Collapsed = opts.Collapsed,
	})

	local config = self.Config
	if not config then
		sec:Paragraph({
			Title = "Config Unavailable",
			Content = "No ConfigManager instance is attached to this window.",
			Variant = "Warning",
			Icon = "warning",
		})
		return { Section = sec }
	end

	local profileInput = sec:Input({
		Title = "Profile Name",
		Placeholder = "default",
		Default = opts.DefaultProfile or "default",
		Finished = false,
		Flag = false,
	})

	local profilePicker = sec:Dropdown({
		Title = "Saved Profiles",
		Values = config:List(),
		Placeholder = "No saved profiles",
		AllowNone = true,
		Flag = false,
	})

	local function refreshProfiles(selectName)
		local list = config:List()
		profilePicker:SetValues(list)
		if selectName then
			profilePicker:Set(selectName, true)
		elseif #list == 0 then
			profilePicker:Set(nil, true)
		end
	end

	sec:Button({
		Title = "Save Profile",
		Variant = "Primary",
		Icon = "save",
		Callback = function()
			local name = profileInput:Get()
			if not name or name == "" then
				name = profilePicker:Get() or "default"
			end
			local ok, err = config:Save(name)
			refreshProfiles(ok and name or nil)
			self:Notify({
				Title = ok and "Profile Saved" or "Save Failed",
				Content = ok and ("Saved '" .. name .. ".json'.") or tostring(err),
				Type = ok and "Success" or "Danger",
			})
		end,
	})

	sec:Button({
		Title = "Load Selected",
		Variant = "Secondary",
		Icon = "folder",
		Callback = function()
			local name = profilePicker:Get()
			if not name or name == "" then
				return
			end
			local ok, err = config:Load(name)
			self:Notify({
				Title = ok and "Profile Loaded" or "Load Failed",
				Content = ok and ("Loaded '" .. name .. "'.") or tostring(err),
				Type = ok and "Info" or "Danger",
			})
		end,
	})

	sec:Button({
		Title = "Refresh Profiles",
		Variant = "Secondary",
		Icon = "refresh",
		Callback = function()
			refreshProfiles()
			self:Notify({
				Title = "Refreshed",
				Content = "Found " .. tostring(#config:List()) .. " saved profile(s).",
				Type = "Info",
				Duration = 2,
			})
		end,
	})

	sec:Button({
		Title = "Delete Selected",
		Variant = "Danger",
		Icon = "trash",
		Callback = function()
			local name = profilePicker:Get()
			if not name or name == "" then
				return
			end
			local ok, err = config:Delete(name)
			refreshProfiles()
			if autoLoadLabel then
				autoLoadLabel:SetText("Auto-Load: " .. (config:GetAutoLoad() or "None"))
			end
			self:Notify({
				Title = ok and "Profile Deleted" or "Delete Failed",
				Content = ok and ("Removed '" .. name .. "'.") or tostring(err),
				Type = ok and "Warning" or "Danger",
			})
		end,
	})

	sec:Divider({ Text = "Automation" })

	local autoLoadLabel = sec:Label({
		Text = "Auto-Load: " .. (config:GetAutoLoad() or "None"),
	})

	sec:Button({
		Title = "Set Selected as Auto-Load",
		Variant = "Secondary",
		Icon = "star",
		Callback = function()
			local name = profilePicker:Get()
			if not name or name == "" then
				return
			end
			config:SetAutoLoad(name)
			autoLoadLabel:SetText("Auto-Load: " .. (config:GetAutoLoad() or "None"))
			self:Notify({
				Title = "Auto-Load Set",
				Content = "Startup profile: " .. tostring(name),
				Type = "Success",
				Duration = 2.5,
			})
		end,
	})

	sec:Button({
		Title = "Clear Auto-Load",
		Variant = "Secondary",
		Icon = "x",
		Callback = function()
			config:SetAutoLoad(nil)
			autoLoadLabel:SetText("Auto-Load: None")
		end,
	})

	local autoSaveDisconnect = nil
	local autoSaveToggle = sec:Toggle({
		Title = "Auto-Save Active Profile",
		Desc = "Debounces saves (1.5s) whenever any flag changes.",
		Default = false,
		Flag = false,
		Callback = function(enabled)
			if autoSaveDisconnect then
				autoSaveDisconnect()
				autoSaveDisconnect = nil
			end
			if enabled then
				local name = profilePicker:Get() or profileInput:Get() or "default"
				if name == "" then
					name = "default"
				end
				autoSaveDisconnect = config:AttachAutoSave(name, opts.AutoSaveDebounce or 1.5)
				self:Notify({
					Title = "Auto-Save Enabled",
					Content = "Watching flags for '" .. name .. "'.",
					Type = "Info",
					Duration = 2,
				})
			end
		end,
	})

	self.Janitor:Add(function()
		if autoSaveDisconnect then
			autoSaveDisconnect()
			autoSaveDisconnect = nil
		end
	end)

	return {
		Section = sec,
		ProfileInput = profileInput,
		ProfilePicker = profilePicker,
		AutoLoadLabel = autoLoadLabel,
		AutoSaveToggle = autoSaveToggle,
		Refresh = refreshProfiles,
	}
end

function Window:AddThemeSection(tab, opts)
	opts = opts or {}
	local sec = tab:Section({
		Title = opts.Title or "Appearance",
		Icon = opts.Icon or "palette",
		Column = opts.Column or 2,
		Collapsible = opts.Collapsible,
		Collapsed = opts.Collapsed,
	})

	local themeDropdown = sec:Dropdown({
		Title = "Theme Preset",
		Desc = "Switches all bound tokens live with zero rebuild.",
		Values = Theme.GetPresets(),
		Default = Theme.ActiveName or "Obsidian",
		AllowNone = false,
		Flag = false,
		Callback = function(preset)
			if preset then
				Theme.SetTheme(preset)
			end
		end,
	})

	local accentPicker = sec:Colorpicker({
		Title = "Accent Color",
		Desc = "Override the accent token live.",
		Default = Theme.Get("Accent"),
		Flag = false,
		Callback = function(color)
			Theme.SetAccent(color)
		end,
	})

	self.Janitor:Add(Theme.Changed:Connect(function(_cur, activeName)
		if self._destroyed then
			return
		end
		if themeDropdown and activeName and activeName ~= "Custom" and themeDropdown:Get() ~= activeName then
			themeDropdown:Set(activeName, true)
		end
		if accentPicker then
			accentPicker:Set(Theme.Get("Accent"), true)
		end
	end), "Disconnect")

	local toggleKeybind = nil
	local minimizeBtn = nil
	local destroyBtn = nil

	if opts.ShowWindowControls ~= false then
		sec:Divider({ Text = "Window Controls" })

		toggleKeybind = sec:Keybind({
			Title = "Toggle UI Keybind",
			Default = self._toggleKey,
			Mode = "Always",
			Flag = false,
			ChangedCallback = function(newKey)
				self:SetToggleKey(newKey)
			end,
		})

		minimizeBtn = sec:Button({
			Title = "Minimize Window",
			Variant = "Secondary",
			Icon = "minimize",
			Callback = function()
				self:Minimize(true)
			end,
		})

		destroyBtn = sec:Button({
			Title = "Destroy UI",
			Variant = "Danger",
			Icon = "close",
			Callback = function()
				if self.Lib and type(self.Lib.DestroyAll) == "function" then
					self.Lib:DestroyAll()
				else
					self:Destroy()
				end
			end,
		})
	end

	return {
		Section = sec,
		ThemeDropdown = themeDropdown,
		AccentPicker = accentPicker,
		ToggleKeybind = toggleKeybind,
		MinimizeButton = minimizeBtn,
		DestroyButton = destroyBtn,
	}
end

function Window:AddSettingsTab(opts)
	opts = opts or {}
	local tab = self:Tab({
		Title = opts.Title or "Settings",
		Icon = opts.Icon or "settings",
		Badge = opts.Badge,
	})

	local cfg = nil
	local thm = nil
	if opts.ShowConfig ~= false then
		cfg = self:AddConfigSection(tab, {
			Column = 1,
			DefaultProfile = opts.DefaultProfile,
			AutoSaveDebounce = opts.AutoSaveDebounce,
		})
	end
	if opts.ShowTheme ~= false then
		thm = self:AddThemeSection(tab, {
			Column = (opts.ShowConfig ~= false) and 2 or 1,
			ShowWindowControls = opts.ShowWindowControls,
		})
	end

	if opts.AutoLoad ~= false and self.Config then
		Environment.SafeCall(function()
			self.Config:LoadAuto()
		end)
	end

	return {
		Tab = tab,
		Config = cfg,
		Theme = thm,
	}
end

local ALLOWED_BUILD_TYPES = {
	Toggle = true,
	Slider = true,
	Dropdown = true,
	Button = true,
	Input = true,
	Keybind = true,
	Colorpicker = true,
	Paragraph = true,
	Label = true,
	Divider = true,
}

function Window:Build(schema)
	local result = { Tabs = {}, Sections = {}, Controls = {} }
	if type(schema) ~= "table" then
		return result
	end

	local function cloneSpec(src, skipKeys)
		local out = {}
		for k, v in pairs(src) do
			if not (skipKeys and skipKeys[k]) then
				out[k] = v
			end
		end
		return out
	end

	local function buildItems(container, items)
		if type(items) ~= "table" then
			return
		end
		for _, item in ipairs(items) do
			if type(item) == "table" then
				local kind = item.Type
				local ctor = (kind and ALLOWED_BUILD_TYPES[kind]) and container[kind] or nil
				if type(ctor) == "function" then
					local specCopy = cloneSpec(item, { Type = true })
					local handle = ctor(container, specCopy)
					if handle then
						table.insert(result.Controls, handle)
						if handle.Flag and result.Controls[handle.Flag] == nil then
							result.Controls[handle.Flag] = handle
						end
					end
				elseif type(warn) == "function" then
					warn("[ObsidianAtelier][Build] Unknown control Type: " .. tostring(kind))
				end
			end
		end
	end

	for _, tabSpec in ipairs(schema) do
		if type(tabSpec) == "table" then
			local tabCopy = cloneSpec(tabSpec, { Items = true, Sections = true })
			local tab = self:Tab(tabCopy)
			result.Tabs[tab.Title] = tab
			table.insert(result.Tabs, tab)

			if type(tabSpec.Items) == "table" then
				buildItems(tab, tabSpec.Items)
			end
			if type(tabSpec.Sections) == "table" then
				for _, secSpec in ipairs(tabSpec.Sections) do
					if type(secSpec) == "table" then
						local secCopy = cloneSpec(secSpec, { Items = true })
						local sec = tab:Section(secCopy)
						result.Sections[sec.Title] = sec
						table.insert(result.Sections, sec)
						buildItems(sec, secSpec.Items)
					end
				end
			end
		end
	end

	return result
end

function Window:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true

	-- Run window-level unload callbacks once
	local callbacks = self._unloadCallbacks or {}
	self._unloadCallbacks = {}
	for i = 1, #callbacks do
		local entry = callbacks[i]
		if entry and entry.Active and type(entry.Fn) == "function" then
			entry.Active = false
			Environment.SafeCall(entry.Fn)
		end
	end

	local registry = Environment.GetGlobalRegistry()
	if registry and registry[self._registryKey] == self then
		registry[self._registryKey] = nil
	end

	if self.Lib and type(self.Lib._windows) == "table" then
		for i = #self.Lib._windows, 1, -1 do
			if self.Lib._windows[i] == self then
				table.remove(self.Lib._windows, i)
			end
		end
		if self.Lib._activeWindow == self then
			self.Lib._activeWindow = nil
		end
	end

	if self.Notifications then
		Environment.SafeCall(function()
			self.Notifications:Destroy()
		end)
		self.Notifications = nil
	end

	for _, tab in ipairs(self.Tabs) do
		if tab and tab.Destroy then
			Environment.SafeCall(function()
				tab:Destroy()
			end)
		end
	end
	table.clear(self.Tabs)
	table.clear(self._tabNavEntries)
	table.clear(self._searchables)

	-- Clean up flags belonging to this window from Lib.Flags
	if self.Lib and self.Lib.Flags then
		for name, handle in pairs(self.Flags) do
			if self.Lib.Flags[name] == handle then
				self.Lib.Flags[name] = nil
			end
		end
	end
	table.clear(self.Flags)

	if self.Responsive and self.Responsive.Destroy then
		Environment.SafeCall(function()
			self.Responsive:Destroy()
		end)
	end

	self.Janitor:Destroy()
	self.ScreenGui = nil
	self.MainFrame = nil
	self.OverlayLayer = nil
end

return Window
