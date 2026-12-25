-- Obsidian Atelier :: Display Components
-- Exports Paragraph, Label, and Divider with full contract compliance.

local Signal = require("core/Signal")
local Janitor = require("core/Janitor")
local Theme = require("core/Theme")
local Icons = require("core/Icons")
local Creator = require("core/Creator")

local function resolveVariantColor(theme, variant)
	if variant == "Info" then
		return theme.Accent
	elseif variant == "Success" then
		return theme.LedOn
	elseif variant == "Warning" then
		return theme.Warning
	elseif variant == "Danger" then
		return theme.Danger
	end
	return nil
end

local function Paragraph_new(ctx, options)
	options = options or {}
	local janitor = Janitor.new()
	local changedSignal = Signal.new()
	janitor:Add(changedSignal)

	local titleText = tostring(options.Title or "Note")
	local bodyText = tostring(options.Content or options.Desc or "")
	local variant = options.Variant or "Default"
	local iconOpt = options.Icon
	local flag = type(options.Flag) == "string" and options.Flag or nil
	local currentBp = "desktop"

	if ctx and ctx.Window and ctx.Window.Responsive and ctx.Window.Responsive.GetState then
		local rState = ctx.Window.Responsive:GetState()
		if rState and rState.Breakpoint then
			currentBp = rState.Breakpoint
		end
	end

	local root = Creator.Recessed({
		Name = "Paragraph_" .. titleText,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		ClipsDescendants = true,
		Parent = ctx and ctx.Parent or nil,
	}, nil, janitor)
	janitor:Add(root)

	local hasBar = variant ~= "Default"
	local accentBar = Creator.New("Frame", {
		Name = "VariantBar",
		Size = UDim2.new(0, 3, 1, 0),
		BackgroundColor3 = resolveVariantColor(Theme.Current, variant) or Theme.Get("Rim"),
		BorderSizePixel = 0,
		Visible = hasBar,
		ZIndex = 2,
		Parent = root,
	})
	if hasBar then
		Theme.Bind(accentBar, {
			BackgroundColor3 = function(t)
				return resolveVariantColor(t, variant) or t.Rim
			end,
		}, janitor)
	end

	local content = Creator.New("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = root,
	})
	local padding = Creator.Padding(content, 10, 12, 10, hasBar and 15 or 12)
	Creator.List(content, Enum.FillDirection.Vertical, 4, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

	local headerRow = Creator.New("Frame", {
		Name = "Header",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		LayoutOrder = 1,
		Parent = content,
	})
	Creator.List(headerRow, Enum.FillDirection.Horizontal, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	if iconOpt then
		local iconObj = Icons.Create(iconOpt, {
			Size = UDim2.fromOffset(13, 13),
			LayoutOrder = 1,
		}, headerRow)
		local function updateIconColor(t)
			Icons.SetColor(iconObj, resolveVariantColor(t, variant) or t.Accent)
		end
		updateIconColor(Theme.Current)
		janitor:Add(Theme.Changed:Connect(function(t)
			updateIconColor(t or Theme.Current)
		end))
	end

	local titleLabel = Creator.New("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Size = iconOpt and UDim2.new(1, -20, 1, 0) or UDim2.new(1, 0, 1, 0),
		Font = Enum.Font.GothamBold,
		RichText = true,
		Text = titleText,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextColor3 = Theme.Get("TextPrimary"),
		LayoutOrder = 2,
		Parent = headerRow,
	})
	Theme.Bind(titleLabel, {
		TextColor3 = function(t)
			return resolveVariantColor(t, variant) or t.TextPrimary
		end,
	}, janitor)

	local bodyLabel = Creator.New("TextLabel", {
		Name = "Body",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Enum.Font.Gotham,
		RichText = true,
		Text = bodyText,
		TextSize = 11,
		TextWrapped = true,
		LineHeight = 1.2,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Theme.Get("TextMuted"),
		Visible = bodyText ~= "",
		LayoutOrder = 2,
		Parent = content,
	})
	Theme.Bind(bodyLabel, { TextColor3 = "TextMuted" }, janitor)

	local handle = {
		Type = "Paragraph",
		Instance = root,
		Flag = flag,
		Value = bodyText,
	}

	function handle:Get()
		return bodyText
	end

	function handle:Set(val, silent)
		bodyText = tostring(val == nil and "" or val)
		handle.Value = bodyText
		bodyLabel.Text = bodyText
		bodyLabel.Visible = bodyText ~= ""
		if not silent then
			changedSignal:Fire(bodyText)
		end
		return handle
	end

	handle.SetContent = handle.Set

	function handle:OnChanged(fn)
		return changedSignal:Connect(fn)
	end

	function handle:SetTitle(str)
		titleText = tostring(str or "")
		titleLabel.Text = titleText
		root.Name = "Paragraph_" .. titleText
		return handle
	end

	function handle:SetDesc(str)
		return handle:Set(str, false)
	end

	function handle:SetVisible(bool)
		root.Visible = bool == true
		return handle
	end

	function handle:Lock(_reason)
		return handle
	end

	function handle:Unlock()
		return handle
	end

	function handle:ApplyResponsive(bp, _rState)
		currentBp = bp or "desktop"
		local leftPad = hasBar and 15 or 12
		if currentBp == "mobile" then
			padding.PaddingTop = UDim.new(0, 10)
			padding.PaddingBottom = UDim.new(0, 10)
			padding.PaddingLeft = UDim.new(0, leftPad)
			padding.PaddingRight = UDim.new(0, 12)
		else
			padding.PaddingTop = UDim.new(0, 9)
			padding.PaddingBottom = UDim.new(0, 9)
			padding.PaddingLeft = UDim.new(0, leftPad)
			padding.PaddingRight = UDim.new(0, 12)
		end
		return handle
	end

	function handle:Destroy()
		janitor:Destroy()
	end

	handle:ApplyResponsive(currentBp)

	if flag and ctx and ctx.Window and ctx.Window.RegisterFlag then
		ctx.Window:RegisterFlag(flag, handle)
	end
	if ctx and ctx.Window and ctx.Window.RegisterSearchable then
		ctx.Window:RegisterSearchable({
			Title = titleText,
			Desc = bodyText,
			Tab = ctx.Tab,
			Handle = handle,
		})
	end
	if ctx and ctx.Janitor then
		ctx.Janitor:Add(handle)
	end

	return handle
end

local function Label_new(ctx, options)
	options = options or {}
	local janitor = Janitor.new()
	local changedSignal = Signal.new()
	janitor:Add(changedSignal)

	local textStr = tostring(options.Text or options.Title or "")
	local customColor = options.Color
	local flag = type(options.Flag) == "string" and options.Flag or nil

	local root = Creator.New("Frame", {
		Name = "Label",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = ctx and ctx.Parent or nil,
	})
	janitor:Add(root)
	Creator.Padding(root, 2, 4, 2, 4)

	local label = Creator.New("TextLabel", {
		Name = "Text",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Enum.Font.Gotham,
		RichText = true,
		Text = textStr,
		TextSize = 11,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = typeof(customColor) == "Color3" and customColor or Theme.Get("TextMuted"),
		Parent = root,
	})

	local colorBind = nil
	if customColor == nil then
		colorBind = Theme.Bind(label, { TextColor3 = "TextMuted" }, janitor)
	elseif type(customColor) == "string" then
		colorBind = Theme.Bind(label, { TextColor3 = customColor }, janitor)
	end

	local handle = {
		Type = "Label",
		Instance = root,
		Flag = flag,
		Value = textStr,
	}

	function handle:Get()
		return textStr
	end

	function handle:Set(val, silent)
		textStr = tostring(val == nil and "" or val)
		handle.Value = textStr
		label.Text = textStr
		if not silent then
			changedSignal:Fire(textStr)
		end
		return handle
	end

	function handle:SetText(str)
		return handle:Set(str, false)
	end

	function handle:SetTitle(str)
		return handle:Set(str, false)
	end

	function handle:SetDesc(_str)
		return handle
	end

	function handle:SetColor(color3OrToken)
		if colorBind and colorBind.Disconnect then
			colorBind:Disconnect()
			colorBind = nil
		end
		if typeof(color3OrToken) == "Color3" then
			label.TextColor3 = color3OrToken
		elseif type(color3OrToken) == "string" then
			colorBind = Theme.Bind(label, { TextColor3 = color3OrToken }, janitor)
		end
		return handle
	end

	function handle:OnChanged(fn)
		return changedSignal:Connect(fn)
	end

	function handle:SetVisible(bool)
		root.Visible = bool == true
		return handle
	end

	function handle:Lock(_reason)
		return handle
	end

	function handle:Unlock()
		return handle
	end

	function handle:ApplyResponsive(_bp, _rState)
		return handle
	end

	function handle:Destroy()
		janitor:Destroy()
	end

	if flag and ctx and ctx.Window and ctx.Window.RegisterFlag then
		ctx.Window:RegisterFlag(flag, handle)
	end
	if ctx and ctx.Window and ctx.Window.RegisterSearchable then
		ctx.Window:RegisterSearchable({
			Title = textStr,
			Desc = "",
			Tab = ctx.Tab,
			Handle = handle,
		})
	end
	if ctx and ctx.Janitor then
		ctx.Janitor:Add(handle)
	end

	return handle
end

local function Divider_new(ctx, options)
	options = options or {}
	local janitor = Janitor.new()
	local changedSignal = Signal.new()
	janitor:Add(changedSignal)

	local textStr = (options.Text and tostring(options.Text) ~= "") and tostring(options.Text) or nil

	local root = Creator.New("Frame", {
		Name = "Divider",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, textStr and 18 or 10),
		Parent = ctx and ctx.Parent or nil,
	})
	janitor:Add(root)

	local leftLine = Creator.New("Frame", {
		Name = "LeftRule",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = textStr and UDim2.new(0.5, -36, 0, 1) or UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Theme.Get("Rim"),
		BorderSizePixel = 0,
		Parent = root,
	})
	Theme.Bind(leftLine, { BackgroundColor3 = "Rim" }, janitor)

	local rightLine = Creator.New("Frame", {
		Name = "RightRule",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, 0, 0.5, 0),
		Size = UDim2.new(0.5, -36, 0, 1),
		BackgroundColor3 = Theme.Get("Rim"),
		BorderSizePixel = 0,
		Visible = textStr ~= nil,
		Parent = root,
	})
	Theme.Bind(rightLine, { BackgroundColor3 = "Rim" }, janitor)

	local label = Creator.New("TextLabel", {
		Name = "Label",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 14),
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		Text = textStr or "",
		TextSize = 10,
		TextColor3 = Theme.Get("TextDim"),
		Visible = textStr ~= nil,
		Parent = root,
	})
	Theme.Bind(label, { TextColor3 = "TextDim" }, janitor)

	Creator.Padding(label, 0, 6, 0, 6)
	local function syncRuleWidths()
		if not textStr then
			leftLine.Size = UDim2.new(1, 0, 0, 1)
			rightLine.Visible = false
			return
		end
		rightLine.Visible = true
		local halfContainer = math.floor(root.AbsoluteSize.X * 0.5)
		local halfW = math.floor(label.TextBounds.X * 0.5) + 12
		if halfContainer > 0 then
			local ruleW = math.max(0, halfContainer - halfW)
			leftLine.Size = UDim2.fromOffset(ruleW, 1)
			rightLine.Size = UDim2.fromOffset(ruleW, 1)
		else
			leftLine.Size = UDim2.new(0.5, -halfW, 0, 1)
			rightLine.Size = UDim2.new(0.5, -halfW, 0, 1)
		end
	end
	janitor:Add(label:GetPropertyChangedSignal("TextBounds"):Connect(syncRuleWidths))
	janitor:Add(root:GetPropertyChangedSignal("AbsoluteSize"):Connect(syncRuleWidths))
	task.defer(syncRuleWidths)

	local handle = {
		Type = "Divider",
		Instance = root,
		Flag = nil,
		Value = nil,
	}

	function handle:Get()
		return nil
	end

	function handle:Set(_val, _silent)
		return handle
	end

	function handle:OnChanged(fn)
		return changedSignal:Connect(fn)
	end

	function handle:SetTitle(str)
		textStr = (str and tostring(str) ~= "") and tostring(str) or nil
		label.Text = textStr or ""
		label.Visible = textStr ~= nil
		rightLine.Visible = textStr ~= nil
		root.Size = UDim2.new(1, 0, 0, textStr and 18 or 10)
		syncRuleWidths()
		task.defer(syncRuleWidths)
		return handle
	end

	function handle:SetDesc(_str)
		return handle
	end

	function handle:SetVisible(bool)
		root.Visible = bool == true
		return handle
	end

	function handle:Lock(_reason)
		return handle
	end

	function handle:Unlock()
		return handle
	end

	function handle:ApplyResponsive(_bp, _rState)
		return handle
	end

	function handle:Destroy()
		janitor:Destroy()
	end

	if ctx and ctx.Janitor then
		ctx.Janitor:Add(handle)
	end

	return handle
end

return {
	Paragraph = { new = Paragraph_new },
	Label = { new = Label_new },
	Divider = { new = Divider_new },
}
