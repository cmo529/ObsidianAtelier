-- Obsidian Atelier :: Input Component
-- Recessed TextBox well with Accent focus highlight and optional numeric filtering.

local Signal = require("core/Signal")
local Janitor = require("core/Janitor")
local Environment = require("core/Environment")
local Theme = require("core/Theme")
local Icons = require("core/Icons")
local Animator = require("core/Animator")
local Creator = require("core/Creator")

local Input = {}

local function sanitizeNumeric(str)
	local out = {}
	local hasDot = false
	local hasMinus = false
	for i = 1, #str do
		local ch = string.sub(str, i, i)
		if ch >= "0" and ch <= "9" then
			table.insert(out, ch)
		elseif ch == "-" and #out == 0 and not hasMinus then
			hasMinus = true
			table.insert(out, ch)
		elseif ch == "." and not hasDot then
			hasDot = true
			table.insert(out, ch)
		end
	end
	return table.concat(out)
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

function Input.new(ctx, options)
	options = options or {}
	local janitor = Janitor.new()
	local changedSignal = Signal.new()
	janitor:Add(changedSignal)

	local titleText = tostring(options.Title or "Input")
	local descText = options.Desc and tostring(options.Desc) or nil
	local placeholder = tostring(options.Placeholder or "Type here...")
	local isNumeric = options.Numeric == true
	local fireOnFinished = options.Finished ~= false
	local clearOnFocus = options.ClearOnFocus == true
	local callback = options.Callback
	local flag = type(options.Flag) == "string" and options.Flag or nil

	local initialRaw = options.Default
	if initialRaw == nil then
		initialRaw = options.Value
	end
	if initialRaw == nil then
		initialRaw = isNumeric and 0 or ""
	end

	local currentValue
	if isNumeric then
		currentValue = tonumber(initialRaw) or 0
	else
		currentValue = tostring(initialRaw)
	end

	local focused = false
	local locked = false
	local lastAppliedText = tostring(currentValue)
	local ignoreFocusClear = false
	local currentBp = "desktop"

	if ctx and ctx.Window and ctx.Window.Responsive and ctx.Window.Responsive.GetState then
		local rState = ctx.Window.Responsive:GetState()
		if rState and rState.Breakpoint then
			currentBp = rState.Breakpoint
		end
	end

	local root = Creator.Keycap({
		Name = "Input_" .. titleText,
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

	local labelGroup = Creator.New("Frame", {
		Name = "LabelGroup",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 1,
		Parent = content,
	})
	Creator.List(labelGroup, Enum.FillDirection.Vertical, 2, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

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
		Parent = labelGroup,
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
		Parent = labelGroup,
	})
	Theme.Bind(descLabel, { TextColor3 = "TextMuted" }, janitor)

	local well = Creator.Recessed({
		Name = "InputWell",
		Size = UDim2.new(1, 0, 0, 32),
		LayoutOrder = 2,
	}, nil, janitor)
	well.Parent = content
	local wellStroke = well:FindFirstChildOfClass("UIStroke")
	if wellStroke then
		Theme.Bind(wellStroke, {
			Color = function(t)
				return focused and t.Accent or t.Rim
			end,
		}, janitor)
	end

	local box = Creator.New("TextBox", {
		Name = "TextBox",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(1, -20, 1, 0),
		Font = isNumeric and Enum.Font.RobotoMono or Enum.Font.Gotham,
		PlaceholderText = placeholder,
		PlaceholderColor3 = Theme.Get("TextDim"),
		Text = tostring(currentValue),
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.Get("TextPrimary"),
		ClearTextOnFocus = clearOnFocus,
		ClipsDescendants = true,
		Parent = well,
	})
	Theme.Bind(box, {
		TextColor3 = "TextPrimary",
		PlaceholderColor3 = "TextDim",
	}, janitor)

	local lockOverlay, lockLabel = createLockOverlay(root, janitor)

	local handle = {
		Type = "Input",
		Instance = root,
		Flag = flag,
		Value = currentValue,
	}

	local function parseAndStore(rawText)
		if isNumeric then
			local cleaned = sanitizeNumeric(tostring(rawText or ""))
			local parsed = tonumber(cleaned)
			if parsed == nil then
				parsed = currentValue
			end
			currentValue = parsed
			handle.Value = currentValue
			return currentValue
		end
		currentValue = tostring(rawText or "")
		handle.Value = currentValue
		return currentValue
	end

	function handle:Get()
		return currentValue
	end

	function handle:Set(val, silent)
		local formatted
		if isNumeric then
			local n = tonumber(val)
			currentValue = (n and n == n and n ~= math.huge and n ~= -math.huge) and n or 0
			formatted = tostring(currentValue)
		else
			currentValue = tostring(val == nil and "" or val)
			formatted = currentValue
		end
		lastAppliedText = formatted
		box.Text = formatted
		handle.Value = currentValue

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
		root.Name = "Input_" .. titleText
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
		return handle
	end

	function handle:Lock(reason)
		locked = true
		focused = false
		box.TextEditable = false
		if box:IsFocused() then
			box:ReleaseFocus()
		end
		if wellStroke then
			Animator.Tween(wellStroke, Animator.Presets.Fast, { Color = Theme.Get("Rim") })
		end
		lockLabel.Text = (reason and tostring(reason) ~= "") and tostring(reason) or "Locked"
		lockOverlay.Visible = true
		return handle
	end

	function handle:Unlock()
		locked = false
		box.TextEditable = true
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
			well.Size = UDim2.new(1, 0, 0, 44)
		elseif currentBp == "compact" then
			padding.PaddingTop = UDim.new(0, 8)
			padding.PaddingBottom = UDim.new(0, 8)
			padding.PaddingLeft = UDim.new(0, 10)
			padding.PaddingRight = UDim.new(0, 10)
			well.Size = UDim2.new(1, 0, 0, 34)
		else
			padding.PaddingTop = UDim.new(0, 8)
			padding.PaddingBottom = UDim.new(0, 8)
			padding.PaddingLeft = UDim.new(0, 12)
			padding.PaddingRight = UDim.new(0, 12)
			well.Size = UDim2.new(1, 0, 0, 32)
		end
		return handle
	end

	function handle:Destroy()
		janitor:Destroy()
	end

	janitor:Add(box.Focused:Connect(function()
		if locked then
			box:ReleaseFocus()
			return
		end
		focused = true
		if clearOnFocus then
			ignoreFocusClear = true
		end
		if wellStroke then
			Animator.Tween(wellStroke, Animator.Presets.Fast, { Color = Theme.Get("Accent") })
		end
	end))

	janitor:Add(box:GetPropertyChangedSignal("Text"):Connect(function()
		if locked then
			return
		end
		local text = box.Text
		-- Safe under Deferred SignalBehavior: skip programmatic text updates
		if text == lastAppliedText then
			return
		end
		if ignoreFocusClear and text == "" then
			ignoreFocusClear = false
			lastAppliedText = ""
			return
		end
		ignoreFocusClear = false
		if isNumeric then
			local cleaned = sanitizeNumeric(text)
			if cleaned ~= text then
				lastAppliedText = cleaned
				box.Text = cleaned
				text = cleaned
			end
		end
		lastAppliedText = text
		if not fireOnFinished then
			if isNumeric then
				local parsed = tonumber(text)
				if parsed == nil or parsed ~= parsed or parsed == math.huge or parsed == -math.huge then
					return
				end
				if parsed == currentValue then
					return
				end
				currentValue = parsed
				handle.Value = currentValue
				changedSignal:Fire(currentValue)
				if callback then
					Environment.SafeCall(callback, currentValue)
				end
			else
				local val = parseAndStore(text)
				changedSignal:Fire(val)
				if callback then
					Environment.SafeCall(callback, val)
				end
			end
		end
	end))

	janitor:Add(box.FocusLost:Connect(function(_enterPressed)
		focused = false
		ignoreFocusClear = false
		if wellStroke then
			Animator.Tween(wellStroke, Animator.Presets.Fast, { Color = Theme.Get("Rim") })
		end
		if locked then
			return
		end
		if fireOnFinished then
			local val = parseAndStore(box.Text)
			if isNumeric then
				local formatted = tostring(val)
				lastAppliedText = formatted
				box.Text = formatted
			end
			changedSignal:Fire(val)
			if callback then
				Environment.SafeCall(callback, val)
			end
		elseif isNumeric then
			local formatted = tostring(currentValue)
			lastAppliedText = formatted
			box.Text = formatted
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

return Input
