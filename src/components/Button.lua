-- Obsidian Atelier :: Button Component
-- Top-lit tactile keycap button with Secondary / Primary / Danger variants and press feedback.

local UserInputService = game:GetService("UserInputService")

local Signal = require("core/Signal")
local Janitor = require("core/Janitor")
local Environment = require("core/Environment")
local Theme = require("core/Theme")
local Icons = require("core/Icons")
local Animator = require("core/Animator")
local Creator = require("core/Creator")

local Button = {}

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

function Button.new(ctx, options)
	options = options or {}
	local janitor = Janitor.new()
	local firedSignal = Signal.new()
	janitor:Add(firedSignal)

	local titleText = tostring(options.Title or "Button")
	local descText = options.Desc and tostring(options.Desc) or nil
	local variant = options.Variant or "Secondary"
	local iconOpt = options.Icon
	local callback = options.Callback
	local flag = type(options.Flag) == "string" and options.Flag or nil

	local locked = false
	local hovered = false
	local currentBp = "desktop"

	if ctx and ctx.Window and ctx.Window.Responsive and ctx.Window.Responsive.GetState then
		local rState = ctx.Window.Responsive:GetState()
		if rState and rState.Breakpoint then
			currentBp = rState.Breakpoint
		end
	end

	local root = Creator.Keycap({
		Name = "Button_" .. titleText,
		Size = UDim2.new(1, 0, 0, descText and 46 or 36),
		AutomaticSize = Enum.AutomaticSize.Y,
		ClipsDescendants = true,
		Parent = ctx and ctx.Parent or nil,
	}, nil, janitor)
	janitor:Add(root)

	local rootStroke = root:FindFirstChildOfClass("UIStroke")
	if not rootStroke then
		rootStroke = Creator.Stroke(root, "Rim", 1, 0)
	end

	local uiScale = Creator.New("UIScale", {
		Scale = 1,
		Parent = root,
	})

	local content = Creator.New("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = root,
	})
	local padding = Creator.Padding(content, 8, 12, 8, 12)
	Creator.List(content, Enum.FillDirection.Horizontal, 10, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	local iconObj = nil
	if iconOpt then
		iconObj = Icons.Create(iconOpt, {
			Size = UDim2.fromOffset(15, 15),
			LayoutOrder = 1,
		}, content)
	end

	local textCol = Creator.New("Frame", {
		Name = "TextColumn",
		BackgroundTransparency = 1,
		Size = iconObj and UDim2.new(1, -42, 0, 0) or UDim2.new(1, -18, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 2,
		Parent = content,
	})
	Creator.List(textCol, Enum.FillDirection.Vertical, 2, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	local titleLabel = Creator.New("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		Font = variant == "Primary" and Enum.Font.GothamBold or Enum.Font.GothamMedium,
		Text = titleText,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = Theme.Get("TextPrimary"),
		LayoutOrder = 1,
		Parent = textCol,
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

	local arrow = Icons.Create("chevronRight", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
	}, root)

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

	local function getBgColor(t, isHover)
		if variant == "Primary" then
			return isHover and t.Accent:Lerp(Color3.new(1, 1, 1), 0.14) or t.Accent
		elseif variant == "Danger" then
			local base = t.Keycap:Lerp(t.Danger, 0.16)
			return isHover and base:Lerp(t.Danger, 0.16) or base
		end
		return isHover and t.KeycapHover or t.Keycap
	end

	local function getRimColor(t)
		if variant == "Primary" then
			return t.Accent
		elseif variant == "Danger" then
			return t.Danger:Lerp(t.Rim, 0.25)
		end
		return hovered and t.Rim:Lerp(t.Accent, 0.35) or t.Rim
	end

	local function getTextColor(t)
		if variant == "Primary" then
			return t.AccentContrast
		elseif variant == "Danger" then
			return t.Danger:Lerp(t.TextPrimary, 0.35)
		end
		return t.TextPrimary
	end

	local function getDescColor(t)
		if variant == "Primary" then
			return t.AccentContrast:Lerp(t.Accent, 0.25)
		end
		return t.TextMuted
	end

	Theme.Bind(root, {
		BackgroundColor3 = function(t)
			return getBgColor(t, hovered)
		end,
	}, janitor)
	Theme.Bind(rootStroke, {
		Color = function(t)
			return getRimColor(t)
		end,
	}, janitor)
	Theme.Bind(titleLabel, {
		TextColor3 = function(t)
			return getTextColor(t)
		end,
	}, janitor)
	Theme.Bind(descLabel, {
		TextColor3 = function(t)
			return getDescColor(t)
		end,
	}, janitor)
	local function updateIconColors(t)
		local arrowC = variant == "Primary" and t.AccentContrast or (variant == "Danger" and t.Danger or t.TextDim)
		Icons.SetColor(arrow, arrowC)
		if iconObj then
			local iconC = variant == "Primary" and t.AccentContrast or (variant == "Danger" and t.Danger or t.Accent)
			Icons.SetColor(iconObj, iconC)
		end
	end
	updateIconColors(Theme.Current)
	janitor:Add(Theme.Changed:Connect(function(t)
		updateIconColors(t or Theme.Current)
	end))

	local sheen = root:FindFirstChildOfClass("UIGradient")
	if sheen and variant == "Primary" then
		sheen.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(230, 236, 245)),
		})
	end

	local handle = {
		Type = "Button",
		Instance = root,
		Flag = flag,
		Value = nil,
	}

	function handle:Get()
		return nil
	end

	function handle:Set(_val, _silent)
		return handle
	end

	function handle:Fire()
		if locked then
			return handle
		end
		Animator.Tween(uiScale, Animator.Presets.Fast, { Scale = 0.975 }, function(playbackState)
			if playbackState == Enum.PlaybackState.Completed then
				Animator.Tween(uiScale, Animator.Presets.Spring, { Scale = 1 })
			end
		end)
		firedSignal:Fire()
		if callback then
			Environment.SafeCall(callback)
		end
		return handle
	end

	function handle:OnChanged(fn)
		return firedSignal:Connect(fn)
	end

	function handle:SetTitle(str)
		titleText = tostring(str or "")
		titleLabel.Text = titleText
		root.Name = "Button_" .. titleText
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
			padding.PaddingTop = UDim.new(0, 12)
			padding.PaddingBottom = UDim.new(0, 12)
			padding.PaddingLeft = UDim.new(0, 12)
			padding.PaddingRight = UDim.new(0, 12)
			root.Size = UDim2.new(1, 0, 0, 44)
		elseif currentBp == "compact" then
			padding.PaddingTop = UDim.new(0, 8)
			padding.PaddingBottom = UDim.new(0, 8)
			padding.PaddingLeft = UDim.new(0, 10)
			padding.PaddingRight = UDim.new(0, 10)
			root.Size = UDim2.new(1, 0, 0, descText and 46 or 36)
		else
			padding.PaddingTop = UDim.new(0, 8)
			padding.PaddingBottom = UDim.new(0, 8)
			padding.PaddingLeft = UDim.new(0, 12)
			padding.PaddingRight = UDim.new(0, 12)
			root.Size = UDim2.new(1, 0, 0, descText and 46 or 36)
		end
		return handle
	end

	function handle:Destroy()
		janitor:Destroy()
	end

	janitor:Add(hitbox.MouseEnter:Connect(function()
		if locked or (UserInputService.TouchEnabled and not UserInputService.MouseEnabled) then
			return
		end
		hovered = true
		Animator.Tween(root, Animator.Presets.Fast, { BackgroundColor3 = getBgColor(Theme.Current, true) })
		Animator.Tween(rootStroke, Animator.Presets.Fast, { Color = getRimColor(Theme.Current) })
	end))

	janitor:Add(hitbox.MouseLeave:Connect(function()
		hovered = false
		Animator.Tween(root, Animator.Presets.Fast, { BackgroundColor3 = getBgColor(Theme.Current, false) })
		Animator.Tween(rootStroke, Animator.Presets.Fast, { Color = getRimColor(Theme.Current) })
		Animator.Tween(uiScale, Animator.Presets.Fast, { Scale = 1 })
	end))

	janitor:Add(hitbox.Activated:Connect(function()
		handle:Fire()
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

return Button
