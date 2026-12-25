-- Obsidian Atelier :: Colorpicker Component
-- Compact swatch row expanding into pure-Luau 2D SV pad, Hue spectrum, quick presets, and hex input.

local UserInputService = game:GetService("UserInputService")

local Signal = require("core/Signal")
local Janitor = require("core/Janitor")
local Environment = require("core/Environment")
local Theme = require("core/Theme")
local Icons = require("core/Icons")
local Animator = require("core/Animator")
local Creator = require("core/Creator")

local Colorpicker = {}

local DEFAULT_PRESETS = {
	"#38BDF8",
	"#34D399",
	"#F59E0B",
	"#F43F5E",
	"#A78BFA",
}

local function toColor3(val)
	if typeof(val) == "Color3" then
		return val
	end
	if type(val) == "string" then
		local ok, parsed = pcall(Theme.Hex, val)
		if ok and typeof(parsed) == "Color3" then
			return parsed
		end
	end
	return Color3.fromRGB(56, 189, 248)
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

function Colorpicker.new(ctx, options)
	options = options or {}
	local janitor = Janitor.new()
	local changedSignal = Signal.new()
	janitor:Add(changedSignal)

	local titleText = tostring(options.Title or "Color")
	local descText = options.Desc and tostring(options.Desc) or nil
	local callback = options.Callback
	local flag = type(options.Flag) == "string" and options.Flag or nil
	local presets = type(options.Presets) == "table" and options.Presets or DEFAULT_PRESETS

	local initialRaw = options.Default
	if initialRaw == nil then
		initialRaw = options.Value
	end
	local currentColor = toColor3(initialRaw)
	local hue, sat, val = currentColor:ToHSV()

	local isOpen = false
	local locked = false
	local dragMode = nil -- "sv" | "hue" | nil
	local activeInput = nil
	local activeChangedConn = nil
	local activeEndedConn = nil
	local suppressingHex = false
	local currentBp = "desktop"

	if ctx and ctx.Window and ctx.Window.Responsive and ctx.Window.Responsive.GetState then
		local rState = ctx.Window.Responsive:GetState()
		if rState and rState.Breakpoint then
			currentBp = rState.Breakpoint
		end
	end

	local root = Creator.Keycap({
		Name = "Colorpicker_" .. titleText,
		Size = UDim2.new(1, 0, 0, 0),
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
	Creator.List(content, Enum.FillDirection.Vertical, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

	-- Compact header row (auto-sizes vertically so multi-line Desc never clips)
	local header = Creator.New("Frame", {
		Name = "Header",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 28),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 1,
		Parent = content,
	})

	local textCol = Creator.New("Frame", {
		Name = "TextColumn",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, -112, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = header,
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

	local rightGroup = Creator.New("Frame", {
		Name = "RightGroup",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 24),
		BackgroundTransparency = 1,
		Parent = header,
	})
	Creator.List(rightGroup, Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)

	local hexBadge = Creator.Recessed({
		Name = "HexBadge",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 22),
		LayoutOrder = 1,
	}, nil, janitor)
	hexBadge.Parent = rightGroup
	Creator.Padding(hexBadge, 0, 6, 0, 6)

	local hexReadout = Creator.New("TextLabel", {
		Name = "HexText",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 22),
		BackgroundTransparency = 1,
		Font = Enum.Font.RobotoMono,
		Text = Theme.ToHex(currentColor),
		TextSize = 11,
		TextColor3 = Theme.Get("TextMuted"),
		Parent = hexBadge,
	})
	Theme.Bind(hexReadout, { TextColor3 = "TextMuted" }, janitor)

	local swatchBtn = Creator.New("TextButton", {
		Name = "SwatchButton",
		Size = UDim2.fromOffset(26, 22),
		BackgroundColor3 = currentColor,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = 2,
		Parent = rightGroup,
	})
	Creator.Corner(swatchBtn, 4)
	local swatchStroke = Creator.Stroke(swatchBtn, "Rim", 1, 0)
	Theme.Bind(swatchStroke, {
		Color = function(t)
			return isOpen and t.Accent or t.Rim
		end,
	}, janitor)

	local headerHitbox = Creator.New("TextButton", {
		Name = "HeaderHitbox",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		AutoButtonColor = false,
		ZIndex = 4,
		Parent = header,
	})

	-- Expandable Picker Panel
	local panel = Creator.Recessed({
		Name = "PickerPanel",
		Size = UDim2.new(1, 0, 0, 0),
		Visible = false,
		ClipsDescendants = true,
		LayoutOrder = 2,
	}, nil, janitor)
	panel.Parent = content
	Creator.Padding(panel, 8, 8, 8, 8)
	Creator.List(panel, Enum.FillDirection.Vertical, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

	-- 2D Saturation / Value pad (pure UIGradient layers, zero images)
	local svPad = Creator.New("Frame", {
		Name = "SVPad",
		BackgroundColor3 = Color3.fromHSV(hue, 1, 1),
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 120),
		ClipsDescendants = false,
		LayoutOrder = 1,
		Parent = panel,
	})
	Creator.Corner(svPad, 4)
	Creator.Stroke(svPad, "Rim", 1, 0)

	local whiteLayer = Creator.New("Frame", {
		Name = "WhiteGradient",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		Parent = svPad,
	})
	Creator.Corner(whiteLayer, 4)
	Creator.New("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Rotation = 0,
		Parent = whiteLayer,
	})

	local blackLayer = Creator.New("Frame", {
		Name = "BlackGradient",
		BackgroundColor3 = Color3.new(0, 0, 0),
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
		Parent = svPad,
	})
	Creator.Corner(blackLayer, 4)
	Creator.New("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(1, 0),
		}),
		Rotation = 90,
		Parent = blackLayer,
	})

	local svCursor = Creator.New("Frame", {
		Name = "Cursor",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(sat, 0, 1 - val, 0),
		Size = UDim2.fromOffset(12, 12),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Parent = svPad,
	})
	Creator.Corner(svCursor, 999)
	Creator.Stroke(svCursor, Color3.new(1, 1, 1), 2, 0)

	-- Horizontal Hue Spectrum bar
	local hueBar = Creator.New("Frame", {
		Name = "HueBar",
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 14),
		LayoutOrder = 2,
		Parent = panel,
	})
	Creator.Corner(hueBar, 4)
	Creator.Stroke(hueBar, "Rim", 1, 0)
	Creator.New("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0.00, Color3.fromRGB(255, 0, 0)),
			ColorSequenceKeypoint.new(0.17, Color3.fromRGB(255, 255, 0)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(0, 255, 0)),
			ColorSequenceKeypoint.new(0.50, Color3.fromRGB(0, 255, 255)),
			ColorSequenceKeypoint.new(0.67, Color3.fromRGB(0, 0, 255)),
			ColorSequenceKeypoint.new(0.83, Color3.fromRGB(255, 0, 255)),
			ColorSequenceKeypoint.new(1.00, Color3.fromRGB(255, 0, 0)),
		}),
		Rotation = 0,
		Parent = hueBar,
	})

	local hueThumb = Creator.New("Frame", {
		Name = "HueThumb",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(hue, 0, 0.5, 0),
		Size = UDim2.fromOffset(6, 18),
		BackgroundColor3 = Theme.Get("TextPrimary"),
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = hueBar,
	})
	Creator.Corner(hueThumb, 3)
	Creator.Stroke(hueThumb, "Chassis", 1, 0)
	Theme.Bind(hueThumb, { BackgroundColor3 = "TextPrimary" }, janitor)

	-- Bottom row: 5 quick preset swatches + editable hex input
	local bottomRow = Creator.New("Frame", {
		Name = "BottomRow",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 26),
		LayoutOrder = 3,
		Parent = panel,
	})

	local presetsRow = Creator.New("Frame", {
		Name = "Presets",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, -92, 1, 0),
		ClipsDescendants = true,
		Parent = bottomRow,
	})
	Creator.List(presetsRow, Enum.FillDirection.Horizontal, 4, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	local hexWell = Creator.New("Frame", {
		Name = "HexInputWell",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.fromOffset(84, 24),
		BackgroundColor3 = Theme.Get("Chassis"),
		BorderSizePixel = 0,
		Parent = bottomRow,
	})
	Creator.Corner(hexWell, 4)
	Creator.Stroke(hexWell, "Rim", 1, 0)
	Theme.Bind(hexWell, { BackgroundColor3 = "Chassis" }, janitor)

	local hexInput = Creator.New("TextBox", {
		Name = "HexBox",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(6, 0),
		Size = UDim2.new(1, -12, 1, 0),
		Font = Enum.Font.RobotoMono,
		Text = Theme.ToHex(currentColor),
		PlaceholderText = "#RRGGBB",
		PlaceholderColor3 = Theme.Get("TextDim"),
		TextSize = 11,
		TextColor3 = Theme.Get("TextPrimary"),
		ClearTextOnFocus = false,
		ClipsDescendants = true,
		Parent = hexWell,
	})
	Theme.Bind(hexInput, {
		TextColor3 = "TextPrimary",
		PlaceholderColor3 = "TextDim",
	}, janitor)

	local lockOverlay, lockLabel = createLockOverlay(root, janitor)

	local handle = {
		Type = "Colorpicker",
		Instance = root,
		Flag = flag,
		Value = currentColor,
	}

	local function getPanelHeight()
		local svH = currentBp == "mobile" and 136 or 120
		local hueH = currentBp == "mobile" and 20 or 14
		return 16 + svH + 8 + hueH + 8 + 26
	end

	local function applyVisuals()
		local hexStr = Theme.ToHex(currentColor)
		swatchBtn.BackgroundColor3 = currentColor
		hexReadout.Text = hexStr
		svPad.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
		svCursor.Position = UDim2.new(math.clamp(sat, 0, 1), 0, math.clamp(1 - val, 0, 1), 0)
		hueThumb.Position = UDim2.new(math.clamp(hue, 0, 1), 0, 0.5, 0)
		if not suppressingHex then
			suppressingHex = true
			hexInput.Text = hexStr
			suppressingHex = false
		end
	end

	local function emitColor(c3, silent)
		currentColor = c3
		handle.Value = currentColor
		applyVisuals()
		if not silent then
			changedSignal:Fire(currentColor)
			if callback then
				Environment.SafeCall(callback, currentColor)
			end
		end
	end

	local function updateFromSV(pos)
		local absPos = svPad.AbsolutePosition
		local absSize = svPad.AbsoluteSize
		if absSize.X <= 0 or absSize.Y <= 0 then
			return
		end
		sat = math.clamp((pos.X - absPos.X) / absSize.X, 0, 1)
		val = 1 - math.clamp((pos.Y - absPos.Y) / absSize.Y, 0, 1)
		emitColor(Color3.fromHSV(hue, sat, val), false)
	end

	local function updateFromHue(pos)
		local absPos = hueBar.AbsolutePosition
		local absSize = hueBar.AbsoluteSize
		if absSize.X <= 0 then
			return
		end
		hue = math.clamp((pos.X - absPos.X) / absSize.X, 0, 1)
		emitColor(Color3.fromHSV(hue, sat, val), false)
	end

	-- Preset swatches
	for i = 1, math.min(#presets, 6) do
		local pColor = toColor3(presets[i])
		local chip = Creator.New("TextButton", {
			Name = "Preset_" .. tostring(i),
			Size = UDim2.fromOffset(16, 16),
			BackgroundColor3 = pColor,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			LayoutOrder = i,
			Parent = presetsRow,
		})
		Creator.Corner(chip, 4)
		Creator.Stroke(chip, "Rim", 1, 0)
		janitor:Add(chip.Activated:Connect(function()
			if locked then
				return
			end
			handle:Set(pColor, false)
		end))
	end

	function handle:Open()
		if locked or isOpen then
			return handle
		end
		isOpen = true
		panel.Visible = true
		if swatchStroke then
			Animator.Tween(swatchStroke, Animator.Presets.Fast, { Color = Theme.Get("Accent") })
		end
		Animator.Tween(panel, Animator.Presets.Smooth, { Size = UDim2.new(1, 0, 0, getPanelHeight()) })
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

	local function stopDrag()
		dragMode = nil
		activeInput = nil
		disconnectDrag()
	end

	janitor:Add(stopDrag)
	janitor:Add(UserInputService.WindowFocusReleased:Connect(stopDrag))

	function handle:Close()
		if not isOpen then
			return handle
		end
		isOpen = false
		stopDrag()
		if hexInput:IsFocused() then
			hexInput:ReleaseFocus()
		end
		if swatchStroke then
			Animator.Tween(swatchStroke, Animator.Presets.Fast, { Color = Theme.Get("Rim") })
		end
		Animator.Tween(panel, Animator.Presets.Fast, { Size = UDim2.new(1, 0, 0, 0) }, function()
			if not isOpen then
				panel.Visible = false
			end
		end)
		return handle
	end

	function handle:Get()
		return currentColor
	end

	function handle:Set(c3, silent)
		local parsed = toColor3(c3)
		hue, sat, val = parsed:ToHSV()
		emitColor(parsed, silent == true)
		return handle
	end

	function handle:OnChanged(fn)
		return changedSignal:Connect(fn)
	end

	function handle:SetTitle(str)
		titleText = tostring(str or "")
		titleLabel.Text = titleText
		root.Name = "Colorpicker_" .. titleText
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
			handle:Close()
		end
		return handle
	end

	function handle:Lock(reason)
		locked = true
		stopDrag()
		handle:Close()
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
			header.Size = UDim2.new(1, 0, 0, 32)
			svPad.Size = UDim2.new(1, 0, 0, 136)
			hueBar.Size = UDim2.new(1, 0, 0, 20)
			hueThumb.Size = UDim2.fromOffset(8, 24)
		elseif currentBp == "compact" then
			padding.PaddingTop = UDim.new(0, 8)
			padding.PaddingBottom = UDim.new(0, 8)
			padding.PaddingLeft = UDim.new(0, 10)
			padding.PaddingRight = UDim.new(0, 10)
			header.Size = UDim2.new(1, 0, 0, 28)
			svPad.Size = UDim2.new(1, 0, 0, 120)
			hueBar.Size = UDim2.new(1, 0, 0, 14)
			hueThumb.Size = UDim2.fromOffset(6, 18)
		else
			padding.PaddingTop = UDim.new(0, 8)
			padding.PaddingBottom = UDim.new(0, 8)
			padding.PaddingLeft = UDim.new(0, 12)
			padding.PaddingRight = UDim.new(0, 12)
			header.Size = UDim2.new(1, 0, 0, 28)
			svPad.Size = UDim2.new(1, 0, 0, 120)
			hueBar.Size = UDim2.new(1, 0, 0, 14)
			hueThumb.Size = UDim2.fromOffset(6, 18)
		end
		if isOpen then
			panel.Size = UDim2.new(1, 0, 0, getPanelHeight())
		end
		applyVisuals()
		return handle
	end

	function handle:Destroy()
		stopDrag()
		janitor:Destroy()
	end

	-- Toggle panel on header click
	janitor:Add(headerHitbox.Activated:Connect(function()
		if locked then
			return
		end
		if isOpen then
			handle:Close()
		else
			handle:Open()
		end
	end))

	-- Hex box commit (strictly validate hex so invalid input reverts instead of turning white)
	janitor:Add(hexInput.FocusLost:Connect(function()
		if locked or suppressingHex then
			return
		end
		local clean = tostring(hexInput.Text or ""):gsub("#", ""):gsub("%s+", "")
		local valid = (#clean == 3 or #clean == 6) and clean:match("^[0-9a-fA-F]+$") ~= nil
		if valid then
			handle:Set(Theme.Hex(clean), false)
		else
			applyVisuals()
		end
	end))

	-- Mouse & Touch dragging for SV pad and Hue bar (on-demand global listeners)
	local function startDrag(mode, input)
		dragMode = mode
		activeInput = input
		if mode == "sv" then
			updateFromSV(input.Position)
		else
			updateFromHue(input.Position)
		end

		disconnectDrag()
		activeChangedConn = UserInputService.InputChanged:Connect(function(moveInput)
			if not dragMode or locked then
				return
			end
			local matchesMouse = moveInput.UserInputType == Enum.UserInputType.MouseMovement
				and activeInput and activeInput.UserInputType == Enum.UserInputType.MouseButton1
			local matchesTouch = moveInput.UserInputType == Enum.UserInputType.Touch and moveInput == activeInput
			if matchesMouse or matchesTouch then
				if dragMode == "sv" then
					updateFromSV(moveInput.Position)
				elseif dragMode == "hue" then
					updateFromHue(moveInput.Position)
				end
			end
		end)

		activeEndedConn = UserInputService.InputEnded:Connect(function(endInput)
			if not dragMode then
				return
			end
			local isMouseEnd = endInput.UserInputType == Enum.UserInputType.MouseButton1
				and activeInput and activeInput.UserInputType == Enum.UserInputType.MouseButton1
			local isTouchEnd = endInput == activeInput
			if isMouseEnd or isTouchEnd then
				stopDrag()
			end
		end)
	end

	janitor:Add(svPad.InputBegan:Connect(function(input)
		if locked then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			startDrag("sv", input)
		end
	end))

	janitor:Add(hueBar.InputBegan:Connect(function(input)
		if locked then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			startDrag("hue", input)
		end
	end))

	applyVisuals()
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

return Colorpicker
