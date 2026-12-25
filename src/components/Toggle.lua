-- Obsidian Atelier :: Toggle Component
-- Tactile mechanical rocker switch with glowing mint micro-LED indicator.

local UserInputService = game:GetService("UserInputService")

local Signal = require("core/Signal")
local Janitor = require("core/Janitor")
local Environment = require("core/Environment")
local Theme = require("core/Theme")
local Icons = require("core/Icons")
local Animator = require("core/Animator")
local Creator = require("core/Creator")

local Toggle = {}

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

function Toggle.new(ctx, options)
	options = options or {}
	local janitor = Janitor.new()
	local changedSignal = Signal.new()
	janitor:Add(changedSignal)

	local titleText = tostring(options.Title or "Toggle")
	local descText = options.Desc and tostring(options.Desc) or nil
	local callback = options.Callback
	local flag = type(options.Flag) == "string" and options.Flag or nil

	local initialVal = options.Default
	if initialVal == nil then
		initialVal = options.Value
	end
	local state = initialVal == true
	local locked = false
	local hovered = false
	local currentBp = "desktop"
	local loopFn = type(options.Loop) == "function" and options.Loop or nil
	local loopInterval = (type(options.Interval) == "number" or type(options.Interval) == "function") and options.Interval or 0.1
	local loopGen = 0
	local destroyed = false

	if ctx and ctx.Window and ctx.Window.Responsive and ctx.Window.Responsive.GetState then
		local rState = ctx.Window.Responsive:GetState()
		if rState and rState.Breakpoint then
			currentBp = rState.Breakpoint
		end
	end

	local root = Creator.Keycap({
		Name = "Toggle_" .. titleText,
		Size = UDim2.new(1, 0, 0, descText and 48 or 38),
		AutomaticSize = Enum.AutomaticSize.Y,
		ClipsDescendants = true,
		Parent = ctx and ctx.Parent or nil,
	}, nil, janitor)
	janitor:Add(root)

	local rootStroke = root:FindFirstChildOfClass("UIStroke")
	if not rootStroke then
		rootStroke = Creator.Stroke(root, "Rim", 1, 0)
	end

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
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, -52, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = content,
	})
	Creator.List(textCol, Enum.FillDirection.Vertical, 2, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	local titleRow = Creator.New("Frame", {
		Name = "TitleRow",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		Parent = textCol,
	})
	Creator.List(titleRow, Enum.FillDirection.Horizontal, 7, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	local led = Creator.LedDot(6, state, janitor)
	led.Name = "StatusLed"
	led.LayoutOrder = 1
	led.Parent = titleRow

	local titleLabel = Creator.New("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -16, 1, 0),
		Font = Enum.Font.GothamMedium,
		Text = titleText,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = Theme.Get("TextPrimary"),
		LayoutOrder = 2,
		Parent = titleRow,
	})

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

	-- Mechanical rocker switch inside recessed well
	local switchWell = Creator.Recessed({
		Name = "SwitchWell",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(36, 20),
	}, nil, janitor)
	switchWell.Parent = content
	local wellCorner = switchWell:FindFirstChildOfClass("UICorner")
	if wellCorner then
		wellCorner.CornerRadius = UDim.new(1, 0)
	end
	local wellStroke = switchWell:FindFirstChildOfClass("UIStroke")

	local thumb = Creator.New("Frame", {
		Name = "Thumb",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Theme.Get("TextMuted"),
		BorderSizePixel = 0,
		Parent = switchWell,
	})
	Creator.Corner(thumb, 999)

	Creator.New("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(210, 215, 224)),
		}),
		Parent = thumb,
	})

	-- Invisible full-row hitbox
	local hitbox = Creator.New("TextButton", {
		Name = "Hitbox",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		AutoButtonColor = false,
		ZIndex = 5,
		Parent = root,
	})

	local lockOverlay, lockLabel = createLockOverlay(root, janitor)

	local handle = {
		Type = "Toggle",
		Instance = root,
		Flag = flag,
		Value = state,
		CountsAsActive = true,
		IsActiveState = state,
	}

	local function getSwitchMetrics()
		if currentBp == "mobile" then
			return 40, 22, 16, 3
		end
		return 36, 20, 14, 3
	end

	local function updateLedVisual(animated)
		led:SetAttribute("On", state)
		local targetColor = state and Theme.Get("LedOn") or Theme.Get("LedOff")
		local core = led:FindFirstChild("Core")
		local halo = led:FindFirstChild("Halo")
		if animated then
			if core and core:IsA("GuiObject") then
				Animator.Tween(core, Animator.Presets.Fast, { BackgroundColor3 = targetColor })
			end
			if halo and halo:IsA("GuiObject") then
				Animator.Tween(halo, Animator.Presets.Fast, {
					BackgroundColor3 = Theme.Get("LedOn"),
					BackgroundTransparency = state and 0.65 or 1,
				})
			end
		else
			if core and core:IsA("GuiObject") then
				core.BackgroundColor3 = targetColor
			end
			if halo and halo:IsA("GuiObject") then
				halo.BackgroundColor3 = Theme.Get("LedOn")
				halo.BackgroundTransparency = state and 0.65 or 1
			end
		end
	end

	local function applyVisuals(animated)
		local w, h, ts, inset = getSwitchMetrics()
		switchWell.Size = UDim2.fromOffset(w, h)
		thumb.Size = UDim2.fromOffset(ts, ts)

		local targetBg = state and Theme.Get("KeycapActive") or (hovered and Theme.Get("KeycapHover") or Theme.Get("Keycap"))
		local targetRim = state and Theme.Get("RimActive") or Theme.Get("Rim")
		local targetWellRim = state and Theme.Get("RimActive") or Theme.Get("Rim")
		local targetThumbPos = state and UDim2.new(0, w - ts - inset, 0.5, 0) or UDim2.new(0, inset, 0.5, 0)
		local targetThumbColor = state and Theme.Get("LedOn") or Theme.Get("TextMuted")

		if animated then
			Animator.Tween(root, Animator.Presets.Fast, { BackgroundColor3 = targetBg })
			Animator.Tween(rootStroke, Animator.Presets.Fast, { Color = targetRim })
			if wellStroke then
				Animator.Tween(wellStroke, Animator.Presets.Fast, { Color = targetWellRim })
			end
			Animator.Tween(thumb, Animator.Presets.Spring, {
				Position = targetThumbPos,
				BackgroundColor3 = targetThumbColor,
			})
		else
			root.BackgroundColor3 = targetBg
			rootStroke.Color = targetRim
			if wellStroke then
				wellStroke.Color = targetWellRim
			end
			thumb.Position = targetThumbPos
			thumb.BackgroundColor3 = targetThumbColor
		end

		updateLedVisual(animated)
	end

	-- Theme re-binding
	Theme.Bind(root, {
		BackgroundColor3 = function(t)
			if state then
				return t.KeycapActive
			end
			return hovered and t.KeycapHover or t.Keycap
		end,
	}, janitor)
	Theme.Bind(rootStroke, {
		Color = function(t)
			return state and t.RimActive or t.Rim
		end,
	}, janitor)
	if wellStroke then
		Theme.Bind(wellStroke, {
			Color = function(t)
				return state and t.RimActive or t.Rim
			end,
		}, janitor)
	end
	Theme.Bind(thumb, {
		BackgroundColor3 = function(t)
			return state and t.LedOn or t.TextMuted
		end,
	}, janitor)
	Theme.Bind(titleLabel, { TextColor3 = "TextPrimary" }, janitor)
	Theme.Bind(descLabel, { TextColor3 = "TextMuted" }, janitor)

	local function notifyActiveCount()
		if ctx and ctx.Window and ctx.Window.UpdateActiveCount then
			ctx.Window:UpdateActiveCount()
		end
	end

	local function stopLoop()
		loopGen = loopGen + 1
	end

	local function startLoop()
		if destroyed or not state or not loopFn then
			return
		end
		loopGen = loopGen + 1
		local myGen = loopGen
		task.spawn(function()
			while not destroyed and state and loopGen == myGen and loopFn do
				local ok, res = Environment.SafeCall(loopFn)
				if ok and res == false then
					if loopGen == myGen and state then
						handle:Set(false, false)
					end
					break
				end
				local delaySec = 0.1
				if type(loopInterval) == "function" then
					local okInt, val = Environment.SafeCall(loopInterval)
					if okInt and type(val) == "number" then
						delaySec = val
					end
				elseif type(loopInterval) == "number" then
					delaySec = loopInterval
				end
				task.wait(math.max(0.03, delaySec))
			end
		end)
	end

	janitor:Add(function()
		destroyed = true
		stopLoop()
	end)

	function handle:BindLoop(intervalOrFn, fn)
		if type(intervalOrFn) == "function" and fn == nil then
			loopFn = intervalOrFn
			loopInterval = 0.1
		else
			if type(intervalOrFn) == "number" or type(intervalOrFn) == "function" then
				loopInterval = intervalOrFn
			end
			if type(fn) == "function" then
				loopFn = fn
			end
		end
		stopLoop()
		if state and loopFn then
			startLoop()
		end
		return handle
	end

	function handle:UnbindLoop()
		loopFn = nil
		stopLoop()
		return handle
	end

	function handle:Get()
		return state
	end

	function handle:Set(val, silent)
		local wasState = state
		local newState = val == true
		state = newState
		handle.Value = state
		handle.IsActiveState = state
		applyVisuals(true)
		notifyActiveCount()

		if state and not wasState then
			startLoop()
		elseif not state then
			stopLoop()
		end

		if not silent then
			changedSignal:Fire(state)
			if callback then
				Environment.SafeCall(callback, state)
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
		root.Name = "Toggle_" .. titleText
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
		return handle
	end

	function handle:Lock(reason)
		locked = true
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
			root.Size = UDim2.new(1, 0, 0, 44)
			textCol.Size = UDim2.new(1, -56, 0, 0)
		elseif currentBp == "compact" then
			padding.PaddingTop = UDim.new(0, 8)
			padding.PaddingBottom = UDim.new(0, 8)
			padding.PaddingLeft = UDim.new(0, 10)
			padding.PaddingRight = UDim.new(0, 10)
			root.Size = UDim2.new(1, 0, 0, descText and 46 or 38)
			textCol.Size = UDim2.new(1, -50, 0, 0)
		else
			padding.PaddingTop = UDim.new(0, 8)
			padding.PaddingBottom = UDim.new(0, 8)
			padding.PaddingLeft = UDim.new(0, 12)
			padding.PaddingRight = UDim.new(0, 12)
			root.Size = UDim2.new(1, 0, 0, descText and 48 or 38)
			textCol.Size = UDim2.new(1, -52, 0, 0)
		end
		applyVisuals(false)
		return handle
	end

	function handle:Destroy()
		destroyed = true
		stopLoop()
		janitor:Destroy()
	end

	-- Input wiring
	janitor:Add(hitbox.MouseEnter:Connect(function()
		if locked or UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
			return
		end
		hovered = true
		if not state then
			Animator.Tween(root, Animator.Presets.Fast, { BackgroundColor3 = Theme.Get("KeycapHover") })
		end
	end))

	janitor:Add(hitbox.MouseLeave:Connect(function()
		hovered = false
		if not state then
			Animator.Tween(root, Animator.Presets.Fast, { BackgroundColor3 = Theme.Get("Keycap") })
		end
	end))

	janitor:Add(hitbox.Activated:Connect(function()
		if locked then
			return
		end
		handle:Set(not state, false)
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
	if state and loopFn then
		task.defer(startLoop)
	end

	return handle
end

return Toggle
