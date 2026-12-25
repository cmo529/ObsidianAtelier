-- Obsidian Atelier :: Keybind Component
-- Recessed keycap badge supporting Toggle, Hold, and Always modes.

local UserInputService = game:GetService("UserInputService")

local Signal = require("core/Signal")
local Janitor = require("core/Janitor")
local Environment = require("core/Environment")
local Theme = require("core/Theme")
local Icons = require("core/Icons")
local Animator = require("core/Animator")
local Creator = require("core/Creator")

local Keybind = {}

local function normalizeKeyCode(val)
	if typeof(val) == "EnumItem" and val.EnumType == Enum.KeyCode then
		return val
	end
	if type(val) == "string" then
		if val == "" or string.lower(val) == "none" then
			return Enum.KeyCode.None
		end
		local ok, item = pcall(function()
			return Enum.KeyCode[val]
		end)
		if ok and typeof(item) == "EnumItem" then
			return item
		end
	end
	return Enum.KeyCode.None
end

local function formatKeyName(keyCode)
	if not keyCode or keyCode == Enum.KeyCode.None then
		return "None"
	end
	local name = keyCode.Name
	local aliases = {
		RightShift = "RShift",
		LeftShift = "LShift",
		RightControl = "RCtrl",
		LeftControl = "LCtrl",
		RightAlt = "RAlt",
		LeftAlt = "LAlt",
		Backspace = "Bksp",
		CapsLock = "Caps",
		Return = "Enter",
	}
	return aliases[name] or name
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

function Keybind.new(ctx, options)
	options = options or {}
	local janitor = Janitor.new()
	local changedSignal = Signal.new()
	janitor:Add(changedSignal)

	local titleText = tostring(options.Title or "Keybind")
	local descText = options.Desc and tostring(options.Desc) or nil
	local mode = options.Mode or "Toggle"
	local callback = options.Callback
	local changedCallback = options.ChangedCallback
	local flag = type(options.Flag) == "string" and options.Flag or nil

	local initialRaw = options.Default
	if initialRaw == nil then
		initialRaw = options.Value
	end
	local boundKey = normalizeKeyCode(initialRaw)
	local activeState = false
	local listening = false
	local locked = false
	local currentBp = "desktop"

	if ctx and ctx.Window and ctx.Window.Responsive and ctx.Window.Responsive.GetState then
		local rState = ctx.Window.Responsive:GetState()
		if rState and rState.Breakpoint then
			currentBp = rState.Breakpoint
		end
	end

	local root = Creator.Keycap({
		Name = "Keybind_" .. titleText,
		Size = UDim2.new(1, 0, 0, descText and 48 or 38),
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
	local padding = Creator.Padding(content, 8, 12, 8, 12)

	local textCol = Creator.New("Frame", {
		Name = "TextColumn",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -110, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = content,
	})
	Creator.List(textCol, Enum.FillDirection.Vertical, 2, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	local titleLabel = Creator.New("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		Font = Enum.Font.GothamMedium,
		Text = titleText,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = Theme.Get("TextPrimary"),
		LayoutOrder = 1,
		Parent = textCol,
	})
	Theme.Bind(titleLabel, { TextColor3 = "TextPrimary" }, janitor)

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
		Parent = textCol,
	})
	Theme.Bind(descLabel, { TextColor3 = "TextMuted" }, janitor)

	local keyBadge = Creator.Recessed({
		Name = "KeyBadge",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(48, 24),
		ZIndex = 3,
	}, nil, janitor)
	keyBadge.Parent = content
	local badgeStroke = keyBadge:FindFirstChildOfClass("UIStroke")

	local keyInner = Creator.New("Frame", {
		Name = "KeyInner",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromScale(0, 1),
		ZIndex = 4,
		Parent = keyBadge,
	})
	Creator.Padding(keyInner, 0, 9, 0, 9)

	local keyLabel = Creator.New("TextLabel", {
		Name = "KeyText",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 24),
		BackgroundTransparency = 1,
		Font = Enum.Font.RobotoMono,
		Text = formatKeyName(boundKey),
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.Get("TextPrimary"),
		ZIndex = 4,
		Parent = keyInner,
	})

	local badgeBtn = Creator.New("TextButton", {
		Name = "BadgeHitbox",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		AutoButtonColor = false,
		ZIndex = 5,
		Parent = keyBadge,
	})

	local lockOverlay, lockLabel = createLockOverlay(root, janitor)

	local function setWindowCapturing(active)
		local win = ctx and ctx.Window
		if not win then
			return
		end
		if active then
			win._keybindCapturing = (win._keybindCapturing or 0) + 1
		else
			task.defer(function()
				if win._keybindCapturing and win._keybindCapturing > 0 then
					win._keybindCapturing = win._keybindCapturing - 1
				end
			end)
		end
	end

	local function setListening(nextState)
		if listening == nextState then
			return
		end
		listening = nextState
		setWindowCapturing(listening)
	end

	local function refreshVisuals()
		if listening then
			keyLabel.Text = "Press key..."
			keyLabel.TextColor3 = Theme.Get("Accent")
			if badgeStroke then
				Animator.Tween(badgeStroke, Animator.Presets.Fast, { Color = Theme.Get("Accent") })
			end
		else
			keyLabel.Text = formatKeyName(boundKey)
			keyLabel.TextColor3 = boundKey == Enum.KeyCode.None and Theme.Get("TextDim") or Theme.Get("TextPrimary")
			if badgeStroke then
				local rimColor = activeState and Theme.Get("RimActive") or Theme.Get("Rim")
				Animator.Tween(badgeStroke, Animator.Presets.Fast, { Color = rimColor })
			end
		end
	end

	local function releaseHold()
		if mode == "Hold" and activeState then
			activeState = false
			refreshVisuals()
			if callback then
				Environment.SafeCall(callback, false)
			end
		end
	end

	Theme.Bind(keyLabel, {
		TextColor3 = function(t)
			if listening then
				return t.Accent
			end
			return boundKey == Enum.KeyCode.None and t.TextDim or t.TextPrimary
		end,
	}, janitor)
	if badgeStroke then
		Theme.Bind(badgeStroke, {
			Color = function(t)
				if listening then
					return t.Accent
				end
				return activeState and t.RimActive or t.Rim
			end,
		}, janitor)
	end

	local handle = {
		Type = "Keybind",
		Instance = root,
		Flag = flag,
		Value = boundKey,
	}

	function handle:Get()
		return boundKey
	end

	function handle:GetState()
		return activeState
	end

	function handle:Set(val, silent)
		releaseHold()
		boundKey = normalizeKeyCode(val)
		handle.Value = boundKey
		setListening(false)
		refreshVisuals()
		if not silent then
			changedSignal:Fire(boundKey)
			if changedCallback then
				Environment.SafeCall(changedCallback, boundKey)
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
		root.Name = "Keybind_" .. titleText
		return handle
	end

	function handle:SetDesc(str)
		descText = (str and str ~= "") and tostring(str) or nil
		descLabel.Text = descText or ""
		descLabel.Visible = descText ~= nil
		handle:ApplyResponsive(currentBp)
		return handle
	end

	function handle:SetVisible(bool)
		root.Visible = bool == true
		if not bool then
			releaseHold()
			setListening(false)
			refreshVisuals()
		end
		return handle
	end

	function handle:Lock(reason)
		locked = true
		releaseHold()
		setListening(false)
		refreshVisuals()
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
			padding.PaddingBottom = UDim.new(0, 10)
			padding.PaddingLeft = UDim.new(0, 12)
			padding.PaddingRight = UDim.new(0, 12)
			keyBadge.Size = UDim2.fromOffset(56, 30)
			keyLabel.Size = UDim2.fromOffset(0, 30)
			root.Size = UDim2.new(1, 0, 0, 44)
		elseif currentBp == "compact" then
			padding.PaddingTop = UDim.new(0, 8)
			padding.PaddingBottom = UDim.new(0, 8)
			padding.PaddingLeft = UDim.new(0, 10)
			padding.PaddingRight = UDim.new(0, 10)
			keyBadge.Size = UDim2.fromOffset(48, 24)
			keyLabel.Size = UDim2.fromOffset(0, 24)
			root.Size = UDim2.new(1, 0, 0, descText and 46 or 38)
		else
			padding.PaddingTop = UDim.new(0, 8)
			padding.PaddingBottom = UDim.new(0, 8)
			padding.PaddingLeft = UDim.new(0, 12)
			padding.PaddingRight = UDim.new(0, 12)
			keyBadge.Size = UDim2.fromOffset(48, 24)
			keyLabel.Size = UDim2.fromOffset(0, 24)
			root.Size = UDim2.new(1, 0, 0, descText and 48 or 38)
		end
		return handle
	end

	function handle:Destroy()
		releaseHold()
		if listening then
			listening = false
			local win = ctx and ctx.Window
			if win and win._keybindCapturing and win._keybindCapturing > 0 then
				win._keybindCapturing = win._keybindCapturing - 1
			end
		end
		janitor:Destroy()
	end

	janitor:Add(badgeBtn.Activated:Connect(function()
		if locked then
			return
		end
		if not listening then
			releaseHold()
		end
		setListening(not listening)
		refreshVisuals()
	end))

	janitor:Add(UserInputService.WindowFocusReleased:Connect(function()
		releaseHold()
	end))

	janitor:Add(UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if locked then
			return
		end
		if listening then
			if input.UserInputType == Enum.UserInputType.Keyboard then
				local kc = input.KeyCode
				if kc == Enum.KeyCode.Escape or kc == Enum.KeyCode.Backspace then
					handle:Set(Enum.KeyCode.None, false)
				elseif kc ~= Enum.KeyCode.Unknown then
					handle:Set(kc, false)
				end
			end
			return
		end

		if gameProcessed or UserInputService:GetFocusedTextBox() then
			return
		end
		if boundKey ~= Enum.KeyCode.None and input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == boundKey then
			if mode == "Toggle" then
				activeState = not activeState
				refreshVisuals()
				if callback then
					Environment.SafeCall(callback, activeState)
				end
			elseif mode == "Hold" then
				activeState = true
				refreshVisuals()
				if callback then
					Environment.SafeCall(callback, true)
				end
			elseif mode == "Always" then
				if callback then
					Environment.SafeCall(callback, true)
				end
			end
		end
	end))

	janitor:Add(UserInputService.InputEnded:Connect(function(input)
		if locked or listening then
			return
		end
		if mode == "Hold" and boundKey ~= Enum.KeyCode.None and input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == boundKey then
			releaseHold()
		end
	end))

	refreshVisuals()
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

return Keybind
