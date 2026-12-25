-- Obsidian Atelier :: Slider Component
-- Recessed track with Signal Cyan fill bar, circular top-lit thumb, tabular readout badge.

local UserInputService = game:GetService("UserInputService")

local Signal = require("core/Signal")
local Janitor = require("core/Janitor")
local Environment = require("core/Environment")
local Theme = require("core/Theme")
local Icons = require("core/Icons")
local Animator = require("core/Animator")
local Creator = require("core/Creator")

local Slider = {}

local function inferPrecision(step)
	local s = tostring(step or 1)
	local exp = string.match(s, "[eE]%-(%d+)")
	if exp then
		return tonumber(exp) or 0
	end
	local dot = string.find(s, ".", 1, true)
	if not dot then
		return 0
	end
	local frac = string.sub(s, dot + 1)
	frac = string.match(frac, "^(%d+)") or ""
	return #frac
end

local function createLockOverlay(parent, janitor)
	local overlay = Creator.New("TextButton", {
		Name = "LockOverlay",
		BackgroundColor3 = Theme.Get("Chassis"),
		BackgroundTransparency = 0.42,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		AutoButtonColor = false,
		Visible = false,
		ZIndex = 20,
		Parent = parent,
	})
	Creator.Corner(overlay, 6)
	Theme.Bind(overlay, { BackgroundColor3 = "Chassis" }, janitor)

	local badge = Creator.New("Frame", {
		Name = "LockBadge",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 20),
		BackgroundColor3 = Theme.Get("Recessed"),
		BorderSizePixel = 0,
		ZIndex = 21,
		Parent = overlay,
	})
	Creator.Corner(badge, 4)
	Creator.Stroke(badge, "Rim", 1, 0)
	Creator.Padding(badge, 0, 6, 0, 6)
	Creator.List(badge, Enum.FillDirection.Horizontal, 4, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
	Theme.Bind(badge, { BackgroundColor3 = "Recessed" }, janitor)

	local lockIcon = Icons.Create("lock", {
		Size = UDim2.fromOffset(11, 11),
		ZIndex = 22,
	}, badge)
	Icons.SetColor(lockIcon, Theme.Get("Warning"))
	janitor:Add(Theme.Changed:Connect(function()
		Icons.SetColor(lockIcon, Theme.Get("Warning"))
	end))

	local lockLabel = Creator.New("TextLabel", {
		Name = "Reason",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 14),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		Text = "Locked",
		TextSize = 10,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = Theme.Get("Warning"),
		ZIndex = 22,
		Parent = badge,
	})
	Theme.Bind(lockLabel, { TextColor3 = "Warning" }, janitor)
	local sizeCap = Creator.New("UISizeConstraint", {
		MaxSize = Vector2.new(220, 20),
		Parent = badge,
	})
	janitor:Add(overlay:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		sizeCap.MaxSize = Vector2.new(math.max(80, overlay.AbsoluteSize.X - 20), 20)
	end))

	return overlay, lockLabel
end

function Slider.new(ctx, options)
	options = options or {}
	local janitor = Janitor.new()
	local changedSignal = Signal.new()
	janitor:Add(changedSignal)

	local titleText = tostring(options.Title or "Slider")
	local descText = options.Desc and tostring(options.Desc) or nil
	local minVal = tonumber(options.Min) or 0
	local maxVal = tonumber(options.Max) or 100
	if maxVal <= minVal then
		maxVal = minVal + 1
	end

	local function isFinite(n)
		return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
	end

	local precision = tonumber(options.Precision)
	if precision ~= nil and not isFinite(precision) then
		precision = nil
	end
	local step = tonumber(options.Step)
	if step ~= nil and (not isFinite(step) or step <= 0) then
		step = nil
	end
	if not step then
		if precision and precision > 0 then
			step = 10 ^ (-math.max(0, math.floor(precision)))
		else
			step = 1
		end
	end
	if not isFinite(step) or step <= 0 then
		step = 1
	end
	if not precision then
		precision = inferPrecision(step)
	end
	precision = math.max(0, math.floor(precision))

	local prefix = tostring(options.Prefix or "")
	local suffix = tostring(options.Suffix or "")
	local callback = options.Callback
	local flag = type(options.Flag) == "string" and options.Flag or nil

	local locked = false
	local dragging = false
	local activeInput = nil
	local activeChangedConn = nil
	local activeEndedConn = nil
	local currentBp = "desktop"

	if ctx and ctx.Window and ctx.Window.Responsive and ctx.Window.Responsive.GetState then
		local rState = ctx.Window.Responsive:GetState()
		if rState and rState.Breakpoint then
			currentBp = rState.Breakpoint
		end
	end

	local function clampAndSnap(raw)
		local n = tonumber(raw)
		if not isFinite(n) then
			n = minVal
		end
		n = math.clamp(n, minVal, maxVal)
		local snapped = math.floor(((n - minVal) / step) + 0.5) * step + minVal
		if not isFinite(snapped) then
			snapped = minVal
		end
		snapped = math.clamp(snapped, minVal, maxVal)
		local mult = 10 ^ precision
		local out = math.floor(snapped * mult + 0.5) / mult
		if out == 0 then
			out = 0
		end
		return out
	end

	local function formatValue(v)
		if not isFinite(v) then
			v = minVal
		end
		if v == 0 then
			v = 0
		end
		if precision > 0 then
			local txt = string.format("%." .. tostring(precision) .. "f", v)
			if txt == ("-" .. string.format("%." .. tostring(precision) .. "f", 0)) then
				txt = string.format("%." .. tostring(precision) .. "f", 0)
			end
			return prefix .. txt .. suffix
		end
		return prefix .. tostring(math.floor(v + 0.5)) .. suffix
	end

	local initialRaw = options.Default
	if initialRaw == nil then
		initialRaw = options.Value
	end
	if initialRaw == nil then
		initialRaw = minVal
	end
	local currentValue = clampAndSnap(initialRaw)

	local root = Creator.Keycap({
		Name = "Slider_" .. titleText,
		Size = UDim2.new(1, 0, 0, 56),
		AutomaticSize = Enum.AutomaticSize.Y,
		ClipsDescendants = true,
		Parent = ctx and ctx.Parent or nil,
	}, nil, janitor)
	janitor:Add(root)

	local content = Creator.New("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = root,
	})
	local padding = Creator.Padding(content, 8, 12, 10, 12)
	Creator.List(content, Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

	-- Header row
	local headerRow = Creator.New("Frame", {
		Name = "Header",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 20),
		LayoutOrder = 1,
		Parent = content,
	})

	local titleLabel = Creator.New("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, -86, 1, 0),
		Font = Enum.Font.GothamMedium,
		Text = titleText,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = Theme.Get("TextPrimary"),
		Parent = headerRow,
	})
	Theme.Bind(titleLabel, { TextColor3 = "TextPrimary" }, janitor)

	local valueBadge = Creator.Recessed({
		Name = "ValueBadge",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(36, 20),
	}, nil, janitor)
	valueBadge.Parent = headerRow
	Creator.Padding(valueBadge, 0, 7, 0, 7)

	local valueLabel = Creator.New("TextLabel", {
		Name = "ValueText",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 20),
		BackgroundTransparency = 1,
		Font = Enum.Font.RobotoMono,
		Text = formatValue(currentValue),
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.Get("Accent"),
		Parent = valueBadge,
	})
	Theme.Bind(valueLabel, { TextColor3 = "Accent" }, janitor)

	local function syncTitleWidth()
		local bw = valueBadge.AbsoluteSize.X
		local reserve = (bw > 0 and (bw + 10) or 86)
		titleLabel.Size = UDim2.new(1, -reserve, 1, 0)
	end
	janitor:Add(valueBadge:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncTitleWidth))

	local descLabel = Creator.New("TextLabel", {
		Name = "Desc",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Enum.Font.Gotham,
		Text = descText or "",
		TextSize = 11,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.Get("TextMuted"),
		Visible = descText ~= nil and descText ~= "",
		LayoutOrder = 2,
		Parent = content,
	})
	Theme.Bind(descLabel, { TextColor3 = "TextMuted" }, janitor)

	-- Track hit area (generous touch height)
	local trackArea = Creator.New("Frame", {
		Name = "TrackArea",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 20),
		LayoutOrder = 3,
		Parent = content,
	})

	local track = Creator.Recessed({
		Name = "Track",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0.5, 0),
		Size = UDim2.new(1, -20, 0, 6),
	}, nil, janitor)
	track.Parent = trackArea
	track.ClipsDescendants = true
	local trackCorner = track:FindFirstChildOfClass("UICorner")
	if trackCorner then
		trackCorner.CornerRadius = UDim.new(1, 0)
	end

	local initialRatio = (currentValue - minVal) / (maxVal - minVal)
	local fill = Creator.New("Frame", {
		Name = "Fill",
		BackgroundColor3 = Theme.Get("Accent"),
		BorderSizePixel = 0,
		Size = UDim2.new(initialRatio, 0, 1, 0),
		Parent = track,
	})
	Creator.Corner(fill, 999)
	Theme.Bind(fill, { BackgroundColor3 = "Accent" }, janitor)

	local thumb = Creator.New("Frame", {
		Name = "Thumb",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(initialRatio, 0, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Theme.Get("TextPrimary"),
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = track,
	})
	track.ClipsDescendants = false
	Creator.Corner(thumb, 999)
	local thumbStroke = Creator.Stroke(thumb, "Accent", 2, 0)
	Theme.Bind(thumb, { BackgroundColor3 = "TextPrimary" }, janitor)
	Theme.Bind(thumbStroke, { Color = "Accent" }, janitor)

	local lockOverlay, lockLabel = createLockOverlay(root, janitor)

	local handle = {
		Type = "Slider",
		Instance = root,
		Flag = flag,
		Value = currentValue,
	}

	local function applyVisuals(animated)
		local ratio = math.clamp((currentValue - minVal) / (maxVal - minVal), 0, 1)
		valueLabel.Text = formatValue(currentValue)
		if animated and not dragging then
			Animator.Tween(fill, Animator.Presets.Fast, { Size = UDim2.new(ratio, 0, 1, 0) })
			Animator.Tween(thumb, Animator.Presets.Fast, { Position = UDim2.new(ratio, 0, 0.5, 0) })
		else
			Animator.Cancel(fill)
			Animator.Cancel(thumb)
			fill.Size = UDim2.new(ratio, 0, 1, 0)
			thumb.Position = UDim2.new(ratio, 0, 0.5, 0)
		end
	end

	local function setFromScreenX(screenX)
		local absPos = track.AbsolutePosition.X
		local absWidth = track.AbsoluteSize.X
		if absWidth <= 0 then
			return
		end
		local ratio = math.clamp((screenX - absPos) / absWidth, 0, 1)
		local rawVal = minVal + (maxVal - minVal) * ratio
		local snapped = clampAndSnap(rawVal)
		if snapped ~= currentValue then
			handle:Set(snapped, false)
		else
			applyVisuals(false)
		end
	end

	function handle:Get()
		return currentValue
	end

	function handle:Set(val, silent)
		local snapped = clampAndSnap(val)
		currentValue = snapped
		handle.Value = currentValue
		applyVisuals(true)
		if not silent then
			changedSignal:Fire(currentValue)
			if callback then
				Environment.SafeCall(callback, currentValue)
			end
		end
		return handle
	end

	function handle:OnChanged(fn)
		return changedSignal:Connect(fn)
	end

	function handle:SetTitle(str)
		titleText = tostring(str or "")
		titleLabel.Text = titleText
		root.Name = "Slider_" .. titleText
		return handle
	end

	function handle:SetDesc(str)
		descText = (str and str ~= "") and tostring(str) or nil
		descLabel.Text = descText or ""
		descLabel.Visible = descText ~= nil
		return handle
	end

	function handle:SetVisible(bool)
		root.Visible = bool == true
		if not bool then
			stopDrag(false)
		end
		return handle
	end

	local function disconnectDrag()
		if activeChangedConn then
			activeChangedConn:Disconnect()
			activeChangedConn = nil
		end
		if activeEndedConn then
			activeEndedConn:Disconnect()
			activeEndedConn = nil
		end
	end

	local function stopDrag(animateThumb)
		if not dragging and not activeChangedConn and not activeEndedConn then
			return
		end
		dragging = false
		activeInput = nil
		disconnectDrag()
		if animateThumb and thumb and thumb.Parent then
			local restSize = currentBp == "mobile" and 18 or 14
			Animator.Tween(thumb, Animator.Presets.Fast, { Size = UDim2.fromOffset(restSize, restSize) })
		end
	end

	janitor:Add(function()
		stopDrag(false)
	end)

	janitor:Add(UserInputService.WindowFocusReleased:Connect(function()
		stopDrag(true)
	end))

	function handle:Lock(reason)
		locked = true
		stopDrag(false)
		lockLabel.Text = (reason and tostring(reason) ~= "") and tostring(reason) or "Locked"
		lockOverlay.Visible = true
		return handle
	end

	function handle:Unlock()
		locked = false
		lockOverlay.Visible = false
		return handle
	end

	function handle:ApplyResponsive(bp, _rState)
		currentBp = bp or "desktop"
		if currentBp == "mobile" then
			padding.PaddingTop = UDim.new(0, 10)
			padding.PaddingBottom = UDim.new(0, 12)
			padding.PaddingLeft = UDim.new(0, 12)
			padding.PaddingRight = UDim.new(0, 12)
			trackArea.Size = UDim2.new(1, 0, 0, 28)
			track.Size = UDim2.new(1, -24, 0, 8)
			track.Position = UDim2.new(0, 12, 0.5, 0)
			thumb.Size = UDim2.fromOffset(18, 18)
			root.Size = UDim2.new(1, 0, 0, 62)
		elseif currentBp == "compact" then
			padding.PaddingTop = UDim.new(0, 8)
			padding.PaddingBottom = UDim.new(0, 10)
			padding.PaddingLeft = UDim.new(0, 10)
			padding.PaddingRight = UDim.new(0, 10)
			trackArea.Size = UDim2.new(1, 0, 0, 22)
			track.Size = UDim2.new(1, -20, 0, 6)
			track.Position = UDim2.new(0, 10, 0.5, 0)
			thumb.Size = UDim2.fromOffset(14, 14)
			root.Size = UDim2.new(1, 0, 0, 56)
		else
			padding.PaddingTop = UDim.new(0, 8)
			padding.PaddingBottom = UDim.new(0, 10)
			padding.PaddingLeft = UDim.new(0, 12)
			padding.PaddingRight = UDim.new(0, 12)
			trackArea.Size = UDim2.new(1, 0, 0, 20)
			track.Size = UDim2.new(1, -20, 0, 6)
			track.Position = UDim2.new(0, 10, 0.5, 0)
			thumb.Size = UDim2.fromOffset(14, 14)
			root.Size = UDim2.new(1, 0, 0, 54)
		end
		applyVisuals(false)
		return handle
	end

	function handle:Destroy()
		stopDrag(false)
		janitor:Destroy()
	end

	-- Mouse & Touch drag handlers (on-demand global listeners: zero idle overhead)
	janitor:Add(trackArea.InputBegan:Connect(function(input)
		if locked then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			dragging = true
			activeInput = input
			setFromScreenX(input.Position.X)
			local targetSize = currentBp == "mobile" and 21 or 17
			Animator.Tween(thumb, Animator.Presets.Fast, { Size = UDim2.fromOffset(targetSize, targetSize) })

			disconnectDrag()
			activeChangedConn = UserInputService.InputChanged:Connect(function(moveInput)
				if not dragging or locked then
					return
				end
				local mt = moveInput.UserInputType
				if mt == Enum.UserInputType.MouseMovement then
					if activeInput and activeInput.UserInputType == Enum.UserInputType.MouseButton1 then
						setFromScreenX(moveInput.Position.X)
					end
				elseif mt == Enum.UserInputType.Touch then
					if activeInput and moveInput == activeInput then
						setFromScreenX(moveInput.Position.X)
					end
				end
			end)

			activeEndedConn = UserInputService.InputEnded:Connect(function(endInput)
				if not dragging then
					return
				end
				local isMouseEnd = endInput.UserInputType == Enum.UserInputType.MouseButton1
					and activeInput and activeInput.UserInputType == Enum.UserInputType.MouseButton1
				local isTouchEnd = endInput == activeInput
				if isMouseEnd or isTouchEnd then
					stopDrag(true)
				end
			end)
		end
	end))

	handle:ApplyResponsive(currentBp)
	if options.Locked then
		handle:Lock(options.LockReason)
	end

	if flag and ctx and ctx.Window and ctx.Window.RegisterFlag then
		ctx.Window:RegisterFlag(flag, handle)
	end
	if ctx and ctx.Window and ctx.Window.RegisterSearchable then
		ctx.Window:RegisterSearchable({
			Title = titleText,
			Desc = descText or "",
			Tab = ctx.Tab,
			Handle = handle,
		})
	end
	if ctx and ctx.Janitor then
		ctx.Janitor:Add(handle)
	end

	return handle
end

return Slider
