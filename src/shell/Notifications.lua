-- Obsidian Atelier: Notifications.lua
-- Bottom-right animated hardware toast notification stack.

local Workspace = game:GetService("Workspace")

local Janitor = require("core/Janitor")
local Theme = require("core/Theme")
local Icons = require("core/Icons")
local Animator = require("core/Animator")
local Creator = require("core/Creator")
local Environment = require("core/Environment")

local Notifications = {}
Notifications.__index = Notifications

local MAX_TOASTS = 4
local DEFAULT_DURATION = 4
local DESKTOP_WIDTH = 300
local MARGIN = 14
local TOAST_GAP = 8

local TYPE_MAP = {
	Info = { Token = "Accent", Icon = "info" },
	Success = { Token = "LedOn", Icon = "success" },
	Warning = { Token = "Warning", Icon = "warning" },
	Danger = { Token = "Danger", Icon = "danger" },
}

local function normalizeType(rawType)
	if type(rawType) == "string" then
		local lower = string.lower(rawType)
		if lower == "success" then
			return "Success"
		elseif lower == "warning" or lower == "warn" then
			return "Warning"
		elseif lower == "danger" or lower == "error" then
			return "Danger"
		end
	end
	return "Info"
end

local function getViewportWidth()
	local cam = Workspace.CurrentCamera
	if cam then
		local ok, vp = pcall(function()
			return cam.ViewportSize
		end)
		if ok and typeof(vp) == "Vector2" and vp.X > 0 then
			return vp.X
		end
	end
	return 1280
end

function Notifications.new(screenGui, parentJanitor)
	local self = setmetatable({}, Notifications)

	self._janitor = Janitor.new()
	self._toasts = {}
	self._counter = 0
	self._bottomOffset = MARGIN
	self._destroyed = false

	if parentJanitor and parentJanitor.Add then
		parentJanitor:Add(self, "Destroy")
	end

	local container = Creator.New("Frame", {
		Name = "ObsidianNotifications",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -MARGIN, 1, -MARGIN),
		Size = UDim2.new(0, DESKTOP_WIDTH, 1, -(MARGIN * 2)),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = false,
		ZIndex = 200,
		Parent = screenGui,
	})

	Creator.List(
		container,
		Enum.FillDirection.Vertical,
		TOAST_GAP,
		Enum.HorizontalAlignment.Right,
		Enum.VerticalAlignment.Bottom,
		Enum.SortOrder.LayoutOrder
	)

	self._container = container
	self._janitor:Add(container, "Destroy")

	self:_updateLayout()

	local camConn
	local function bindCamera()
		if camConn then
			camConn:Disconnect()
			camConn = nil
		end
		local cam = Workspace.CurrentCamera
		if cam then
			local ok, sig = pcall(function()
				return cam:GetPropertyChangedSignal("ViewportSize")
			end)
			if ok and sig then
				camConn = sig:Connect(function()
					self:_updateLayout()
				end)
			end
		end
	end

	bindCamera()
	local okWs, wsSig = pcall(function()
		return Workspace:GetPropertyChangedSignal("CurrentCamera")
	end)
	if okWs and wsSig then
		self._janitor:Add(wsSig:Connect(function()
			bindCamera()
			self:_updateLayout()
		end), "Disconnect")
	end
	self._janitor:Add(function()
		if camConn then
			camConn:Disconnect()
			camConn = nil
		end
	end)

	return self
end

function Notifications:_updateLayout()
	if self._destroyed or not self._container then
		return
	end
	local vpW = getViewportWidth()
	local isNarrow = vpW < 460
	local sideMargin = isNarrow and 10 or MARGIN
	local width = math.clamp(vpW - (sideMargin * 2), 180, DESKTOP_WIDTH)
	self._container.Size = UDim2.new(0, width, 1, -(sideMargin + self._bottomOffset))
	self._container.Position = UDim2.new(1, -sideMargin, 1, -self._bottomOffset)
end

function Notifications:SetBottomOffset(px)
	self._bottomOffset = math.max(MARGIN, tonumber(px) or MARGIN)
	self:_updateLayout()
end

function Notifications:Notify(opts)
	if self._destroyed or not self._container then
		return nil
	end
	opts = opts or {}

	local title = tostring(opts.Title or "Notification")
	local content = opts.Content ~= nil and tostring(opts.Content) or ""
	local duration = tonumber(opts.Duration) or DEFAULT_DURATION
	if duration < 0.25 then
		duration = 0.25
	end
	local toastType = normalizeType(opts.Type)
	local meta = TYPE_MAP[toastType]
	local accentToken = meta.Token
	local iconName = opts.Icon or meta.Icon

	-- Enforce maximum visible toast count by dismissing oldest active toast.
	while #self._toasts >= MAX_TOASTS do
		local oldest = self._toasts[1]
		if oldest and oldest.Dismiss then
			oldest.Dismiss(true)
		else
			table.remove(self._toasts, 1)
		end
	end

	self._counter = self._counter + 1
	local order = self._counter
	local toastKey = "toast_" .. tostring(order)
	local toastJanitor = Janitor.new()
	self._janitor:Add(toastJanitor, "Destroy", toastKey)

	local wrapper = Creator.New("Frame", {
		Name = "Toast_" .. tostring(order),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = false,
		LayoutOrder = order,
		ZIndex = 201,
	})
	wrapper.Parent = self._container
	toastJanitor:Add(wrapper, "Destroy")

	local card = Creator.New("TextButton", {
		Name = "Card",
		AutoButtonColor = false,
		Text = "",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Position = UDim2.new(1, 24, 0, 0),
		BackgroundColor3 = Theme.Get("Chassis"),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 202,
	})
	card.Parent = wrapper
	Creator.Corner(card, 6)
	Creator.Stroke(card, "Rim", 1, 0)
	Theme.Bind(card, {
		BackgroundColor3 = "Chassis",
	}, toastJanitor)

	-- 3px left colored accent bar
	local accentBar = Creator.New("Frame", {
		Name = "AccentBar",
		Size = UDim2.new(0, 3, 1, 0),
		Position = UDim2.new(0, 0, 0, 0),
		BackgroundColor3 = Theme.Get(accentToken),
		BorderSizePixel = 0,
		ZIndex = 204,
	})
	accentBar.Parent = card
	Theme.Bind(accentBar, {
		BackgroundColor3 = accentToken,
	}, toastJanitor)

	-- Content body
	local body = Creator.New("Frame", {
		Name = "Body",
		Size = UDim2.new(1, -3, 0, 0),
		Position = UDim2.new(0, 3, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 203,
	})
	body.Parent = card
	Creator.Padding(body, 10, 12, 12, 10)
	Creator.List(
		body,
		Enum.FillDirection.Horizontal,
		10,
		Enum.HorizontalAlignment.Left,
		Enum.VerticalAlignment.Top,
		Enum.SortOrder.LayoutOrder
	)

	-- Icon slot
	local iconHolder = Creator.New("Frame", {
		Name = "IconHolder",
		Size = UDim2.fromOffset(18, 18),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 1,
		ZIndex = 204,
	})
	iconHolder.Parent = body

	local okIcon, iconInst = Environment.SafeCall(function()
		return Icons.Create(iconName, {
			Size = UDim2.fromOffset(16, 16),
			Position = UDim2.fromOffset(1, 1),
			Color = Theme.Get(accentToken),
			ZIndex = 205,
		}, iconHolder)
	end)
	if okIcon and iconInst then
		if iconInst.Parent == nil then
			iconInst.Parent = iconHolder
		end
		Environment.SafeCall(function()
			Icons.SetColor(iconInst, Theme.Get(accentToken))
		end)
		toastJanitor:Add(Theme.Changed:Connect(function()
			Environment.SafeCall(function()
				Icons.SetColor(iconInst, Theme.Get(accentToken))
			end)
		end), "Disconnect")
	end

	-- Text column
	local textCol = Creator.New("Frame", {
		Name = "TextCol",
		Size = UDim2.new(1, -28, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 2,
		ZIndex = 204,
	})
	textCol.Parent = body
	Creator.List(
		textCol,
		Enum.FillDirection.Vertical,
		3,
		Enum.HorizontalAlignment.Left,
		Enum.VerticalAlignment.Top,
		Enum.SortOrder.LayoutOrder
	)

	local titleLabel = Creator.New("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamSemibold,
		Text = title,
		TextSize = 13,
		TextColor3 = Theme.Get("TextPrimary"),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextWrapped = true,
		LayoutOrder = 1,
		ZIndex = 205,
	})
	titleLabel.Parent = textCol
	Theme.Bind(titleLabel, { TextColor3 = "TextPrimary" }, toastJanitor)

	if content ~= "" then
		local contentLabel = Creator.New("TextLabel", {
			Name = "Content",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			BackgroundTransparency = 1,
			Font = Enum.Font.Gotham,
			Text = content,
			TextSize = 12,
			TextColor3 = Theme.Get("TextMuted"),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			TextWrapped = true,
			LayoutOrder = 2,
			ZIndex = 205,
		})
		contentLabel.Parent = textCol
		Theme.Bind(contentLabel, { TextColor3 = "TextMuted" }, toastJanitor)
	end

	-- Bottom progress bar track & animated fill
	local progressTrack = Creator.New("Frame", {
		Name = "ProgressTrack",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 3, 1, 0),
		Size = UDim2.new(1, -3, 0, 2),
		BackgroundColor3 = Theme.Get("Recessed"),
		BorderSizePixel = 0,
		ZIndex = 204,
	})
	progressTrack.Parent = card
	Theme.Bind(progressTrack, { BackgroundColor3 = "Recessed" }, toastJanitor)

	local progressFill = Creator.New("Frame", {
		Name = "ProgressFill",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundColor3 = Theme.Get(accentToken),
		BorderSizePixel = 0,
		ZIndex = 205,
	})
	progressFill.Parent = progressTrack
	Theme.Bind(progressFill, { BackgroundColor3 = accentToken }, toastJanitor)

	local dismissed = false
	local toastEntry = {}

	local function removeEntry()
		for i = #self._toasts, 1, -1 do
			if self._toasts[i] == toastEntry then
				table.remove(self._toasts, i)
				break
			end
		end
	end

	local function dismiss(immediate)
		if dismissed then
			return
		end
		dismissed = true
		removeEntry()

		Animator.Cancel(progressFill)
		Animator.Cancel(card)

		if immediate or self._destroyed or not card.Parent then
			self._janitor:RemoveNoClean(toastKey)
			toastJanitor:Destroy()
			return
		end

		local tweenInfo = Animator.Presets and Animator.Presets.Fast or TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		Animator.Tween(card, tweenInfo, {
			Position = UDim2.new(1, 24, 0, 0),
			BackgroundTransparency = 0.6,
		}, function()
			self._janitor:RemoveNoClean(toastKey)
			toastJanitor:Destroy()
		end)
	end

	toastEntry.Dismiss = dismiss
	toastEntry.Instance = wrapper
	table.insert(self._toasts, toastEntry)

	-- Hover cue on desktop
	toastJanitor:Add(card.MouseEnter:Connect(function()
		if not dismissed then
			Animator.Tween(card, Animator.Presets and Animator.Presets.Fast or TweenInfo.new(0.12), {
				BackgroundColor3 = Theme.Get("Keycap"),
			})
		end
	end), "Disconnect")

	toastJanitor:Add(card.MouseLeave:Connect(function()
		if not dismissed then
			Animator.Tween(card, Animator.Presets and Animator.Presets.Fast or TweenInfo.new(0.12), {
				BackgroundColor3 = Theme.Get("Chassis"),
			})
		end
	end), "Disconnect")

	-- Click / tap to dismiss
	toastJanitor:Add(card.Activated:Connect(function()
		dismiss(false)
	end), "Disconnect")

	-- Enter slide animation + linear progress bar countdown
	local enterPreset = Animator.Presets and Animator.Presets.Smooth or TweenInfo.new(0.24, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	Animator.Tween(card, enterPreset, {
		Position = UDim2.new(0, 0, 0, 0),
	})

	Animator.Tween(progressFill, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
		Size = UDim2.new(0, 0, 1, 0),
	})

	task.delay(duration, function()
		if not dismissed and not self._destroyed then
			dismiss(false)
		end
	end)

	return {
		Dismiss = function()
			dismiss(false)
		end,
		Instance = wrapper,
	}
end

function Notifications:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true

	for i = #self._toasts, 1, -1 do
		local entry = self._toasts[i]
		if entry and entry.Dismiss then
			entry.Dismiss(true)
		end
	end
	table.clear(self._toasts)

	self._janitor:Destroy()
	self._container = nil
end

return Notifications
